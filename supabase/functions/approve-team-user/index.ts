import { createClient } from "npm:@supabase/supabase-js@2.57.4";

const SOPHAL_COMPANY_ID = "496c6d2b-df22-4859-af96-48196b0a39c3";
const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
  "Cache-Control": "no-store, max-age=0",
};
const json = (body: Record<string, unknown>, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, "Content-Type": "application/json; charset=utf-8" } });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed." }, 405);
  try {
    const authorization = req.headers.get("Authorization") || "";
    const token = authorization.startsWith("Bearer ") ? authorization.slice(7) : "";
    if (!token) return json({ error: "Authentification requise." }, 401);
    const url = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !anonKey || !serviceKey) return json({ error: "Service indisponible." }, 503);
    const callerClient = createClient(url, anonKey, { global: { headers: { Authorization: "Bearer " + token } }, auth: { persistSession: false, autoRefreshToken: false } });
    const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: authData, error: authError } = await callerClient.auth.getUser();
    if (authError || !authData.user) return json({ error: "Session invalide." }, 401);
    const caller = authData.user;
    const body = await req.json().catch(() => null);
    if (!body || typeof body !== "object" || Array.isArray(body)) return json({ error: "Requête invalide." }, 400);
    const companyId = String(body.company_id || "");
    const userId = String(body.user_id || "");
    if (companyId !== SOPHAL_COMPANY_ID || !userId || userId === caller.id) return json({ error: "Demande d'approbation invalide." }, 400);
    const { data: callerMember, error: callerError } = await admin.from("company_members").select("role,is_active")
      .eq("company_id", companyId).eq("user_id", caller.id).maybeSingle();
    if (callerError) throw callerError;
    if (!callerMember?.is_active || !["owner", "admin"].includes(callerMember.role)) return json({ error: "Seul Owner/Admin peut approuver un compte." }, 403);
    const { data: target, error: targetError } = await admin.from("company_members").select("role,is_active")
      .eq("company_id", companyId).eq("user_id", userId).maybeSingle();
    if (targetError) throw targetError;
    if (!target || target.is_active || target.role === "owner") return json({ error: "Le compte est introuvable, déjà actif ou protégé." }, 409);
    const { data: moduleRows, error: moduleError } = await admin.from("user_module_permissions").select("module_key")
      .eq("company_id", companyId).eq("user_id", userId).eq("can_view", true).limit(1);
    if (moduleError) throw moduleError;
    if (!moduleRows?.length) return json({ error: "Aucune permission de consultation n'a été enregistrée." }, 409);
    if (target.role !== "admin") {
      const { data: scopeRows, error: scopeError } = await admin.from("user_scope_assignments").select("id")
        .eq("company_id", companyId).eq("user_id", userId).eq("can_view", true).limit(1);
      if (scopeError) throw scopeError;
      if (!scopeRows?.length) return json({ error: "Aucune affectation de données active n'a été enregistrée." }, 409);
    }
    const { data: targetAuth, error: authUserError } = await admin.auth.admin.getUserById(userId);
    if (authUserError || !targetAuth.user) return json({ error: "Compte Auth introuvable." }, 404);
    const employeeId = targetAuth.user.app_metadata?.employee_id;
    if (employeeId) {
      if (targetAuth.user.app_metadata?.must_change_password === true) return json({ error: "L'employé doit d'abord remplacer son mot de passe temporaire." }, 409);
      const { data: employee, error: employeeError } = await admin.from("effectif").select("id,actif")
        .eq("id", String(employeeId)).eq("company_id", companyId).maybeSingle();
      if (employeeError) throw employeeError;
      if (!employee || employee.actif !== true) return json({ error: "Cet effectif SOPHAL n'est plus actif." }, 403);
      const { data: employeeLink, error: employeeLinkError } = await admin.from("effectif_user_links")
        .select("id").eq("company_id", companyId).eq("user_id", userId)
        .eq("effectif_id", String(employeeId)).maybeSingle();
      if (employeeLinkError) throw employeeLinkError;
      if (!employeeLink) return json({ error: "Le lien officiel entre ce compte et son dossier Personnel est absent." }, 409);
    }
    const { error: demoteRolesError } = await admin.from("user_role_assignments")
      .update({ is_primary: false }).eq("company_id", companyId).eq("user_id", userId).neq("role_key", target.role);
    if (demoteRolesError) throw demoteRolesError;
    const { error: roleSyncError } = await admin.from("user_role_assignments").upsert({
      company_id: companyId, user_id: userId, role_key: target.role,
      is_primary: true, assigned_by: caller.id,
    }, { onConflict: "company_id,user_id,role_key" });
    if (roleSyncError) throw roleSyncError;
    const { error: activateError } = await admin.from("company_members").update({ is_active: true })
      .eq("company_id", companyId).eq("user_id", userId).eq("is_active", false);
    if (activateError) throw activateError;
    return json({ success: true, user_id: userId, role: target.role, is_active: true });
  } catch (error) {
    console.error("approve-team-user failed:", error instanceof Error ? error.message : "unknown");
    return json({ error: error instanceof Error ? error.message : "Erreur interne." }, 400);
  }
});
