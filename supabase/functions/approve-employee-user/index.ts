import { createClient } from "npm:@supabase/supabase-js@2.57.4";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
  "Cache-Control": "no-store, max-age=0",
};

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json; charset=utf-8" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed." }, 405);
  try {
    const authorization = req.headers.get("Authorization") || "";
    const token = authorization.startsWith("Bearer ") ? authorization.slice(7) : "";
    if (!token) return json({ error: "Authentification requise." }, 401);
    const url = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !anonKey || !serviceRoleKey) return json({ error: "Service indisponible." }, 503);
    const callerClient = createClient(url, anonKey, {
      global: { headers: { Authorization: "Bearer " + token } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const admin = createClient(url, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: callerData, error: callerError } = await callerClient.auth.getUser();
    const caller = callerData.user;
    if (callerError || !caller) return json({ error: "Session invalide." }, 401);
    const raw = await req.json().catch(() => null);
    if (!raw || typeof raw !== "object" || Array.isArray(raw)) return json({ error: "Requête invalide." }, 400);
    const body = raw as Record<string, unknown>;
    const companyId = typeof body.company_id === "string" ? body.company_id : "";
    const userId = typeof body.user_id === "string" ? body.user_id : "";
    if (!companyId || !userId) return json({ error: "Société ou utilisateur manquant." }, 400);

    const { data: callerMembership, error: callerMembershipError } = await admin
      .from("company_members").select("role,is_active")
      .eq("company_id", companyId).eq("user_id", caller.id).maybeSingle();
    if (callerMembershipError) return json({ error: "Vérification des droits impossible." }, 503);
    if (!callerMembership?.is_active || !["owner", "admin"].includes(String(callerMembership.role))) {
      return json({ error: "Seul le propriétaire ou un administrateur actif peut approuver un compte." }, 403);
    }

    const { data: targetMembership, error: targetMembershipError } = await admin
      .from("company_members").select("id,role,is_active")
      .eq("company_id", companyId).eq("user_id", userId).maybeSingle();
    if (targetMembershipError) return json({ error: "Lecture du compte impossible." }, 503);
    if (!targetMembership) return json({ error: "Compte membre introuvable." }, 404);
    if (targetMembership.is_active === true) return json({ error: "Ce compte est déjà actif." }, 409);
    if (String(targetMembership.role) !== "technician") {
      return json({ error: "Cette fonction active uniquement les comptes employés au rôle technicien initial." }, 403);
    }

    const { data: targetAuth, error: targetAuthError } = await admin.auth.admin.getUserById(userId);
    if (targetAuthError || !targetAuth.user) return json({ error: "Compte Auth introuvable." }, 404);
    const appMetadata = targetAuth.user.app_metadata || {};
    if (!appMetadata.employee_id) return json({ error: "Ce compte n'est pas lié à un effectif SOPHAL." }, 403);
    if (appMetadata.must_change_password === true) {
      return json({ error: "L'employé doit d'abord remplacer son matricule par un mot de passe personnel." }, 409);
    }
    const { data: employee, error: employeeError } = await admin
      .from("effectif").select("id,actif")
      .eq("id", String(appMetadata.employee_id))
      .eq("company_id", companyId)
      .maybeSingle();
    if (employeeError) return json({ error: "Vérification de l'effectif impossible." }, 503);
    if (!employee || employee.actif !== true) return json({ error: "Cet effectif n'est plus actif dans cette société." }, 403);

    const { data: employeeLink, error: employeeLinkError } = await admin
      .from("effectif_user_links").select("id")
      .eq("company_id", companyId).eq("user_id", userId)
      .eq("effectif_id", String(appMetadata.employee_id)).maybeSingle();
    if (employeeLinkError) return json({ error: "Vérification du lien Personnel-compte impossible." }, 503);
    if (!employeeLink) return json({ error: "Le lien officiel entre ce compte et son dossier Personnel est absent." }, 409);

    const { data: scopes, error: scopesError } = await admin
      .from("user_scope_assignments").select("id")
      .eq("company_id", companyId).eq("user_id", userId).eq("can_view", true).limit(1);
    if (scopesError) return json({ error: "Vérification du périmètre impossible." }, 503);
    if (!scopes?.length) return json({ error: "Aucun périmètre de consultation n'a été attribué à ce compte." }, 409);

    const { data: permissions, error: permissionsError } = await admin
      .from("user_module_permissions").select("module_key")
      .eq("company_id", companyId).eq("user_id", userId).eq("can_view", true).limit(1);
    if (permissionsError) return json({ error: "Vérification des permissions impossible." }, 503);
    if (!permissions?.length) return json({ error: "Aucune permission de consultation n'a été enregistrée." }, 409);

    const { error: demoteRolesError } = await admin.from("user_role_assignments")
      .update({ is_primary: false }).eq("company_id", companyId).eq("user_id", userId).neq("role_key", targetMembership.role);
    if (demoteRolesError) return json({ error: "Synchronisation du rôle impossible." }, 503);
    const { error: roleSyncError } = await admin.from("user_role_assignments").upsert({
      company_id: companyId, user_id: userId, role_key: targetMembership.role,
      is_primary: true, assigned_by: caller.id,
    }, { onConflict: "company_id,user_id,role_key" });
    if (roleSyncError) return json({ error: "Synchronisation du rôle impossible." }, 503);

    const { error: activateError } = await admin
      .from("company_members").update({ is_active: true })
      .eq("company_id", companyId).eq("user_id", userId);
    if (activateError) return json({ error: "Activation du compte impossible." }, 503);
    return json({ success: true, user_id: userId, role: targetMembership.role });
  } catch (error) {
    console.error("approve-employee-user failed", error instanceof Error ? error.name : "unknown");
    return json({ error: "Approbation momentanément indisponible." }, 500);
  }
});
