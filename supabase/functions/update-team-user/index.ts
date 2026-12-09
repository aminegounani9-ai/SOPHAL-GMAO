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
const rank: Record<string, number> = {"owner":100,"admin":100,"director":90,"manager":80,"supervisor":70,"warehouse_manager":65,"production_supervisor":65,"shift_leader":60,"maintenance_planner":45,"reliability_engineer":45,"technician":40,"warehouse":40,"storekeeper":35,"stock_controller":35,"procurement_officer":35,"quality_officer":35,"project_responsible":35,"civil_work_technician":30,"helper":20,"viewer_auditor":10,"viewer":10,"staff":10,"sales":10,"document_controller":10};
const rolesByManager: Record<string, string[]> = {"director":["manager","supervisor","warehouse_manager","production_supervisor","shift_leader","project_responsible","storekeeper","warehouse","technician","helper","civil_work_technician","maintenance_planner","reliability_engineer","stock_controller","procurement_officer","quality_officer","viewer_auditor","document_controller","viewer","staff","sales"],"manager":["supervisor","warehouse_manager","production_supervisor","shift_leader","project_responsible","storekeeper","warehouse","technician","helper","civil_work_technician","maintenance_planner","reliability_engineer","stock_controller","procurement_officer","quality_officer","viewer_auditor","document_controller","viewer","staff","sales"],"supervisor":["shift_leader","technician","helper","civil_work_technician","maintenance_planner","reliability_engineer","warehouse_manager","storekeeper","warehouse","stock_controller","procurement_officer","quality_officer","viewer_auditor","document_controller","project_responsible","viewer","staff"],"shift_leader":["technician","helper","civil_work_technician","storekeeper","warehouse","viewer_auditor","document_controller","viewer","staff"],"warehouse_manager":["storekeeper","stock_controller","helper","viewer_auditor","document_controller","viewer","staff"],"production_supervisor":["shift_leader","technician","helper","civil_work_technician","viewer_auditor","document_controller","viewer","staff"]};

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
    const requestedRoles = Array.from(new Set((Array.isArray(body.roles) ? body.roles : [role]).map((value: unknown) => String(value || "").trim()).filter(Boolean)));
    if (!requestedRoles.includes(role)) requestedRoles.unshift(role);
    const hasReportingUpdate = Object.prototype.hasOwnProperty.call(body, "reports_to_user_id");
    const reportsToUserId = body.reports_to_user_id ? String(body.reports_to_user_id) : null;
    const password = typeof body.password === "string" ? body.password : "";
    if (companyId !== SOPHAL_COMPANY_ID) return json({ error: "SOPHAL SPA est le seul espace autorisé." }, 403);
    if (!userId || userId === caller.id || !fullName || fullName.length > 160 || jobTitle.length > 160 || !Object.prototype.hasOwnProperty.call(rank, role) || requestedRoles.some((key: string) => !Object.prototype.hasOwnProperty.call(rank, key)) || requestedRoles.includes("owner") || (requestedRoles.includes("admin") && role !== "admin") || password.length > 128) {
      return json({ error: "Données utilisateur invalides." }, 400);
    }
    const { data: callerMember, error: callerError } = await admin.from("company_members").select("role,is_active").eq("company_id", companyId).eq("user_id", caller.id).maybeSingle();
    if (callerError) throw callerError;
    if (!callerMember?.is_active) return json({ error: "Votre compte SOPHAL n'est pas actif." }, 403);
    const isAdmin = ["owner", "admin"].includes(callerMember.role);
    const { data: callerRoleRows, error: callerRoleError } = await admin.from("user_role_assignments").select("role_key").eq("company_id", companyId).eq("user_id", caller.id);
    if (callerRoleError) throw callerRoleError;
    const callerRoleKeys = Array.from(new Set([callerMember.role, ...(callerRoleRows || []).map((row: any) => row.role_key)]));
    const callerRank = Math.max(...callerRoleKeys.map((key: string) => rank[key] ?? 0));
    const allowedByCaller = new Set(callerRoleKeys.flatMap((key: string) => rolesByManager[key] || []));
    if (password && (!isAdmin || password.length < 8)) return json({ error: "Seuls les administrateurs peuvent définir un mot de passe (8 caractères minimum)." }, 403);
    const { data: target, error: targetError } = await admin.from("company_members")
      .select("role,is_active,reports_to_user_id").eq("company_id", companyId).eq("user_id", userId).maybeSingle();
    if (targetError) throw targetError;
    if (!target || target.role === "owner") return json({ error: "Ce compte ne peut pas être modifié." }, 403);
    const { data: targetRoleRows, error: targetRoleError } = await admin.from("user_role_assignments").select("role_key").eq("company_id", companyId).eq("user_id", userId);
    if (targetRoleError) throw targetRoleError;
    const targetRoleKeys = Array.from(new Set([target.role, ...(targetRoleRows || []).map((row: any) => row.role_key)]));
    const targetRank = Math.max(...targetRoleKeys.map((key: string) => rank[key] ?? 0));
    if (!isAdmin) {
      if (target.reports_to_user_id !== caller.id || targetRank >= callerRank || requestedRoles.some((key: string) => !allowedByCaller.has(key) || (rank[key] ?? 0) >= callerRank)) {
        return json({ error: "Vous ne pouvez modifier que vos collaborateurs directs et leur attribuer des rôles de niveau inférieur." }, 403);
      }
      if (password || hasReportingUpdate) return json({ error: "Seul l'administrateur peut modifier le mot de passe ou le responsable direct." }, 403);
    }
    const effectiveParentId = hasReportingUpdate ? reportsToUserId : (target.reports_to_user_id || null);
    if (effectiveParentId) {
      if (effectiveParentId === userId) return json({ error: "Un utilisateur ne peut pas être son propre responsable." }, 400);
      const { data: parent, error: parentError } = await admin.from("company_members").select("role,is_active")
        .eq("company_id", companyId).eq("user_id", effectiveParentId).maybeSingle();
      if (parentError) throw parentError;
      const { data: parentRoleRows, error: parentRoleError } = await admin.from("user_role_assignments").select("role_key").eq("company_id", companyId).eq("user_id", effectiveParentId);
      if (parentRoleError) throw parentRoleError;
      const parentRank = Math.max(...[parent?.role || "", ...(parentRoleRows || []).map((row: any) => row.role_key)].map((key: string) => rank[key] ?? 0));
      const requestedRank = Math.max(...requestedRoles.map((key: string) => rank[key] ?? 0));
      if (!parent?.is_active || parentRank <= requestedRank) {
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
    const requestedSet = new Set(requestedRoles);
    const removedRoles = (targetRoleRows || []).map((row: any) => row.role_key).filter((key: string) => !requestedSet.has(key));
    if (removedRoles.length) {
      const { error: removeRolesError } = await admin.from("user_role_assignments").delete().eq("company_id", companyId).eq("user_id", userId).in("role_key", removedRoles);
      if (removeRolesError) throw removeRolesError;
    }
    const { error: demoteRolesError } = await admin.from("user_role_assignments").update({ is_primary: false }).eq("company_id", companyId).eq("user_id", userId).neq("role_key", role);
    if (demoteRolesError) throw demoteRolesError;
    const roleRows = requestedRoles.map((role_key: string) => ({ company_id: companyId, user_id: userId, role_key, is_primary: role_key === role, assigned_by: caller.id }));
    const { error: saveRolesError } = await admin.from("user_role_assignments").upsert(roleRows, { onConflict: "company_id,user_id,role_key" });
    if (saveRolesError) throw saveRolesError;
    const { error: jobError } = await admin.from("user_scope_assignments").update({ job_title: jobTitle || null }).eq("company_id", companyId).eq("user_id", userId);
    if (jobError) throw jobError;
    return json({ success: true, user_id: userId, role, roles: requestedRoles, reports_to_user_id: hasReportingUpdate ? reportsToUserId : target.reports_to_user_id || null });
  } catch (error) {
    console.error("update-team-user failed:", error instanceof Error ? error.message : "unknown");
    return json({ error: error instanceof Error ? error.message : "Erreur interne." }, 400);
  }
});
