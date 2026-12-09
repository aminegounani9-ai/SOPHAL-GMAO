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

const roleRank: Record<string, number> = {"owner":100,"admin":100,"director":90,"manager":80,"supervisor":70,"warehouse_manager":65,"production_supervisor":65,"shift_leader":60,"maintenance_planner":45,"reliability_engineer":45,"technician":40,"warehouse":40,"storekeeper":35,"stock_controller":35,"procurement_officer":35,"quality_officer":35,"project_responsible":35,"civil_work_technician":30,"helper":20,"viewer_auditor":10,"viewer":10,"staff":10,"sales":10,"document_controller":10};
const rolesByManager: Record<string, string[]> = {"director":["manager","supervisor","warehouse_manager","production_supervisor","shift_leader","project_responsible","storekeeper","warehouse","technician","helper","civil_work_technician","maintenance_planner","reliability_engineer","stock_controller","procurement_officer","quality_officer","viewer_auditor","document_controller","viewer","staff","sales"],"manager":["supervisor","warehouse_manager","production_supervisor","shift_leader","project_responsible","storekeeper","warehouse","technician","helper","civil_work_technician","maintenance_planner","reliability_engineer","stock_controller","procurement_officer","quality_officer","viewer_auditor","document_controller","viewer","staff","sales"],"supervisor":["shift_leader","technician","helper","civil_work_technician","maintenance_planner","reliability_engineer","warehouse_manager","storekeeper","warehouse","stock_controller","procurement_officer","quality_officer","viewer_auditor","document_controller","project_responsible","viewer","staff"],"shift_leader":["technician","helper","civil_work_technician","storekeeper","warehouse","viewer_auditor","document_controller","viewer","staff"],"warehouse_manager":["storekeeper","stock_controller","helper","viewer_auditor","document_controller","viewer","staff"],"production_supervisor":["shift_leader","technician","helper","civil_work_technician","viewer_auditor","document_controller","viewer","staff"]};
const allAssignableRoles = ["admin","director","manager","supervisor","shift_leader","technician","warehouse_manager","storekeeper","helper","civil_work_technician","maintenance_planner","reliability_engineer","stock_controller","procurement_officer","quality_officer","production_supervisor","viewer_auditor","document_controller","project_responsible","warehouse","viewer","staff","sales"];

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
    const email = String(body.email || "").trim().toLowerCase();
    const password = String(body.password || "");
    const fullName = String(body.full_name || "").trim();
    const jobTitle = String(body.job_title || "").trim();
    const role = String(body.role || "");
    const requestedRoles = Array.from(new Set((Array.isArray(body.roles) ? body.roles : [role]).map((value: unknown) => String(value || "").trim()).filter(Boolean)));
    if (!requestedRoles.includes(role)) requestedRoles.unshift(role);
    const scopeType = String(body.scope_type || "");
    const scopeId = String(body.scope_id || "");
    if (companyId !== SOPHAL_COMPANY_ID) return json({ error: "SOPHAL SPA est le seul espace autorisé." }, 403);
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || password.length < 8 || password.length > 128 || !fullName || fullName.length > 160 || jobTitle.length > 160) {
      return json({ error: "Vérifiez le nom, l'e-mail et le mot de passe (8 à 128 caractères)." }, 400);
    }
    const allowedScopes: Record<string, string> = { site: "org_sites", service: "org_services", unit: "org_units", department: "org_departments", warehouse: "warehouses", equipment: "org_equipment" };
    if (!allAssignableRoles.includes(role) || requestedRoles.some((key: string) => !allAssignableRoles.includes(key)) || requestedRoles.includes("owner") || (requestedRoles.includes("admin") && role !== "admin") || (role !== "admin" && !allowedScopes[scopeType])) return json({ error: "Rôle ou type d'affectation non autorisé." }, 400);
    const { data: callerMember, error: memberError } = await admin.from("company_members").select("role,is_active").eq("company_id", companyId).eq("user_id", caller.id).maybeSingle();
    if (memberError) throw memberError;
    if (!callerMember?.is_active) return json({ error: "Votre compte SOPHAL n'est pas actif." }, 403);
    const isAdmin = ["owner", "admin"].includes(callerMember.role);
    const { data: callerRoleRows, error: callerRoleError } = await admin.from("user_role_assignments").select("role_key").eq("company_id", companyId).eq("user_id", caller.id);
    if (callerRoleError) throw callerRoleError;
    const callerRoleKeys = Array.from(new Set([callerMember.role, ...(callerRoleRows || []).map((row: any) => row.role_key)]));
    const allowedByCaller = new Set(callerRoleKeys.flatMap((key: string) => rolesByManager[key] || []));
    const callerRank = Math.max(...callerRoleKeys.map((key: string) => roleRank[key] ?? 0));
    if (!isAdmin && (requestedRoles.some((key: string) => !allowedByCaller.has(key)) || requestedRoles.some((key: string) => (roleRank[key] ?? 0) >= callerRank))) return json({ error: "Votre rôle ne permet pas d'attribuer tous ces rôles." }, 403);
    let scope: any = null;
    if (role !== "admin") {
      const { data, error } = await admin.from(allowedScopes[scopeType]).select("*").eq("id", scopeId).eq("company_id", companyId).eq("is_active", true).maybeSingle();
      if (error) throw error;
      scope = data;
      if (!scope) return json({ error: "L'affectation sélectionnée n'existe pas ou n'est pas active." }, 400);
    }
    if (!isAdmin && role !== "admin") {
      const { data: ownScopes, error } = await admin.from("user_scope_assignments")
        .select("scope_type,scope_id,can_view").eq("company_id", companyId).eq("user_id", caller.id).eq("can_view", true);
      if (error) throw error;
      const own = ownScopes || [];
      const has = (type: string, id: string | null | undefined) => !!id && own.some((x: any) => x.scope_type === type && x.scope_id === id);
      let allowed = has(scopeType, scopeId);
      const siteIds = new Set<string>(own.filter((x: any) => x.scope_type === "site").map((x: any) => x.scope_id));
      const managementIds = own.filter((x: any) => x.scope_type === "management").map((x: any) => x.scope_id);
      if (managementIds.length) {
        const { data, error: e } = await admin.from("org_sites").select("id").eq("company_id", companyId).in("management_id", managementIds);
        if (e) throw e; (data || []).forEach((x: any) => siteIds.add(x.id));
      }
      const serviceIds = new Set<string>(own.filter((x: any) => x.scope_type === "service").map((x: any) => x.scope_id));
      if (siteIds.size) {
        const { data, error: e } = await admin.from("org_services").select("id").eq("company_id", companyId).in("site_id", [...siteIds]);
        if (e) throw e; (data || []).forEach((x: any) => serviceIds.add(x.id));
      }
      const departmentIds = new Set<string>(own.filter((x: any) => x.scope_type === "department").map((x: any) => x.scope_id));
      if (serviceIds.size) {
        const { data, error: e } = await admin.from("org_departments").select("id").eq("company_id", companyId).in("service_id", [...serviceIds]);
        if (e) throw e; (data || []).forEach((x: any) => departmentIds.add(x.id));
      }
      const unitIds = new Set<string>(own.filter((x: any) => x.scope_type === "unit").map((x: any) => x.scope_id));
      if (departmentIds.size) {
        const { data, error: e } = await admin.from("org_units").select("id").eq("company_id", companyId).in("department_id", [...departmentIds]);
        if (e) throw e; (data || []).forEach((x: any) => unitIds.add(x.id));
      }
      const equipmentIds = new Set<string>(own.filter((x: any) => x.scope_type === "equipment").map((x: any) => x.scope_id));
      const warehouseIds = new Set<string>(own.filter((x: any) => x.scope_type === "warehouse").map((x: any) => x.scope_id));
      allowed = allowed ||
        (scopeType === "site" && siteIds.has(scopeId)) ||
        (scopeType === "service" && serviceIds.has(scopeId)) ||
        (scopeType === "department" && departmentIds.has(scopeId)) ||
        (scopeType === "unit" && unitIds.has(scopeId)) ||
        (scopeType === "equipment" && (equipmentIds.has(scopeId) || unitIds.has(scope.unit_id) || departmentIds.has(scope.department_id) || serviceIds.has(scope.service_id) || siteIds.has(scope.site_id))) ||
        (scopeType === "warehouse" && (warehouseIds.has(scopeId) || unitIds.has(scope.unit_id) || departmentIds.has(scope.department_id) || serviceIds.has(scope.service_id) || siteIds.has(scope.site_id) || equipmentIds.has(scope.equipment_id)));
      if (!allowed) return json({ error: "Vous ne pouvez créer un compte que dans votre périmètre autorisé." }, 403);
    }
    const { data: created, error: createError } = await admin.auth.admin.createUser({
      email, password, email_confirm: true, user_metadata: { full_name: fullName, job_title: jobTitle },
    });
    if (createError) return json({ error: createError.message || "Création du compte impossible." }, 409);
    if (!created.user) throw new Error("Supabase n'a pas retourné le compte créé.");
    const userId = created.user.id;
    try {
      const { error: insertMemberError } = await admin.from("company_members").insert({
        company_id: companyId, user_id: userId, role, is_active: false,
        created_by: caller.id, reports_to_user_id: isAdmin ? null : caller.id,
      });
      if (insertMemberError) throw insertMemberError;
      const roleRows = requestedRoles.map((role_key: string) => ({ company_id: companyId, user_id: userId, role_key, is_primary: role_key === role, assigned_by: caller.id }));
      const { error: roleInsertError } = await admin.from("user_role_assignments").insert(roleRows);
      if (roleInsertError) throw roleInsertError;
      if (role !== "admin") {
        const { error: scopeError } = await admin.from("user_scope_assignments").insert({
          company_id: companyId, user_id: userId, job_title: jobTitle || null,
          scope_type: scopeType, scope_id: scopeId, can_view: true,
          can_create: false, can_edit: false, can_delete: false, can_approve: false,
          can_issue: false, can_receive: false, can_transfer: false, can_inventory: false,
        });
        if (scopeError) throw scopeError;
      }
    } catch (error) {
      await admin.from("user_scope_assignments").delete().eq("company_id", companyId).eq("user_id", userId);
      await admin.from("user_role_assignments").delete().eq("company_id", companyId).eq("user_id", userId);
      await admin.from("company_members").delete().eq("company_id", companyId).eq("user_id", userId);
      await admin.auth.admin.deleteUser(userId);
      throw error;
    }
    return json({ success: true, user_id: userId, is_active: false, role, roles: requestedRoles, reports_to_user_id: isAdmin ? null : caller.id });
  } catch (error) {
    console.error("create-team-user failed:", error instanceof Error ? error.message : "unknown");
    return json({ error: error instanceof Error ? error.message : "Erreur interne." }, 400);
  }
});
