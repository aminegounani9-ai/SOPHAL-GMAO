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
const rank: Record<string, number> = { owner: 7, admin: 7, director: 6, manager: 5, supervisor: 4, shift_leader: 3, technician: 2, warehouse: 1, viewer: 1, staff: 1, project_responsible: 1 };
const rolesByManager: Record<string, string[]> = {
  director: ["manager", "supervisor", "shift_leader", "project_responsible", "warehouse", "technician", "viewer", "staff"],
  manager: ["supervisor", "shift_leader", "project_responsible", "warehouse", "technician", "viewer", "staff"],
  supervisor: ["shift_leader", "technician", "viewer", "staff"],
  shift_leader: ["technician", "viewer", "staff"],
};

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
    const fullName = String(body.full_name || "").trim();
    const jobTitle = String(body.job_title || "").trim();
    const role = String(body.role || "");
    const hasReportingUpdate = Object.prototype.hasOwnProperty.call(body, "reports_to_user_id");
    const reportsToUserId = body.reports_to_user_id ? String(body.reports_to_user_id) : null;
    const password = typeof body.password === "string" ? body.password : "";
    if (companyId !== SOPHAL_COMPANY_ID) return json({ error: "SOPHAL SPA est le seul espace autorisé." }, 403);
    if (!userId || userId === caller.id || !fullName || fullName.length > 160 || jobTitle.length > 160 || !Object.prototype.hasOwnProperty.call(rank, role) || password.length > 128) {
      return json({ error: "Données utilisateur invalides." }, 400);
    }
    const { data: callerMember, error: callerError } = await admin.from("company_members").select("role,is_active").eq("company_id", companyId).eq("user_id", caller.id).maybeSingle();
    if (callerError) throw callerError;
    if (!callerMember?.is_active) return json({ error: "Votre compte SOPHAL n'est pas actif." }, 403);
    const isAdmin = ["owner", "admin"].includes(callerMember.role);
    if (password && (!isAdmin || password.length < 8)) return json({ error: "Seuls les administrateurs peuvent définir un mot de passe (8 caractères minimum)." }, 403);
    const { data: target, error: targetError } = await admin.from("company_members")
      .select("role,is_active,reports_to_user_id").eq("company_id", companyId).eq("user_id", userId).maybeSingle();
    if (targetError) throw targetError;
    if (!target || target.role === "owner") return json({ error: "Ce compte ne peut pas être modifié." }, 403);
    if (!isAdmin) {
      const permitted = rolesByManager[callerMember.role] || [];
      if (target.reports_to_user_id !== caller.id || !permitted.includes(target.role) || !permitted.includes(role)) {
        return json({ error: "Vous ne pouvez modifier que vos collaborateurs directs de niveau inférieur." }, 403);
      }
      if (password || hasReportingUpdate) return json({ error: "Seul l'administrateur peut modifier le mot de passe ou le responsable direct." }, 403);
    }
    const effectiveParentId = hasReportingUpdate ? reportsToUserId : (target.reports_to_user_id || null);
    if (effectiveParentId) {
      if (effectiveParentId === userId) return json({ error: "Un utilisateur ne peut pas être son propre responsable." }, 400);
      const { data: parent, error: parentError } = await admin.from("company_members").select("role,is_active")
        .eq("company_id", companyId).eq("user_id", effectiveParentId).maybeSingle();
      if (parentError) throw parentError;
      if (!parent?.is_active || (rank[parent.role] ?? 0) <= (rank[role] ?? 0)) {
        return json({ error: "Le responsable direct doit être actif et de niveau hiérarchique supérieur." }, 400);
      }
      let cursor: string | null = effectiveParentId;
      const seen = new Set<string>();
      for (let depth = 0; cursor && depth < 64; depth++) {
        if (cursor === userId) return json({ error: "Cette affectation créerait une boucle hiérarchique." }, 400);
        if (seen.has(cursor)) return json({ error: "Une boucle existe déjà dans l'organigramme." }, 409);
        seen.add(cursor);
        const { data: ancestor, error: ancestorError } = await admin.from("company_members").select("reports_to_user_id")
          .eq("company_id", companyId).eq("user_id", cursor).maybeSingle();
        if (ancestorError) throw ancestorError;
        cursor = ancestor?.reports_to_user_id || null;
      }
    } else if (hasReportingUpdate && reportsToUserId === null && !isAdmin) {
      return json({ error: "Seul l'administrateur peut retirer le responsable direct." }, 403);
    }
    const { data: targetAuth, error: targetAuthError } = await admin.auth.admin.getUserById(userId);
    if (targetAuthError || !targetAuth.user) return json({ error: "Compte Auth introuvable." }, 404);
    if (String(targetAuth.user.email || "").toLowerCase() === "gnnamine@gmail.com") {
      return json({ error: "Le compte propriétaire de la plateforme est protégé." }, 403);
    }
    const authUpdate: Record<string, unknown> = { user_metadata: { ...(targetAuth.user.user_metadata || {}), full_name: fullName, job_title: jobTitle } };
    if (password) authUpdate.password = password;
    const { error: authUpdateError } = await admin.auth.admin.updateUserById(userId, authUpdate);
    if (authUpdateError) throw authUpdateError;
    const memberUpdate: Record<string, unknown> = { role };
    if (hasReportingUpdate) memberUpdate.reports_to_user_id = reportsToUserId;
    const { error: roleError } = await admin.from("company_members").update(memberUpdate).eq("company_id", companyId).eq("user_id", userId);
    if (roleError) throw roleError;
    const { error: jobError } = await admin.from("user_scope_assignments").update({ job_title: jobTitle || null }).eq("company_id", companyId).eq("user_id", userId);
    if (jobError) throw jobError;
    return json({ success: true, user_id: userId, role, reports_to_user_id: hasReportingUpdate ? reportsToUserId : target.reports_to_user_id || null });
  } catch (error) {
    console.error("update-team-user failed:", error instanceof Error ? error.message : "unknown");
    return json({ error: error instanceof Error ? error.message : "Erreur interne." }, 400);
  }
});
