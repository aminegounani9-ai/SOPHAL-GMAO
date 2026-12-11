import { createClient } from "npm:@supabase/supabase-js@2.57.4";

const SOPHAL_COMPANY_ID = "496c6d2b-df22-4859-af96-48196b0a39c3";
const headers = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Cache-Control": "no-store, max-age=0",
  "Vary": "Origin",
};
const json = (body: Record<string, unknown>, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...headers, "Content-Type": "application/json; charset=utf-8" } });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers });
  if (req.method !== "POST") return json({ error: "Method not allowed." }, 405);
  try {
    const token = (req.headers.get("Authorization") || "").replace(/^Bearer\s+/i, "");
    if (!token) return json({ error: "Authentification requise." }, 401);
    const url = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !anonKey || !serviceKey) return json({ error: "Service indisponible." }, 503);
    const callerClient = createClient(url, anonKey, { global: { headers: { Authorization: "Bearer " + token } }, auth: { persistSession: false, autoRefreshToken: false } });
    const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: authData, error: authError } = await callerClient.auth.getUser();
    if (authError || !authData.user) return json({ error: "Session invalide." }, 401);
    const body = await req.json().catch(() => null);
    const companyId = String(body?.company_id || "");
    if (companyId !== SOPHAL_COMPANY_ID) return json({ error: "Entreprise non autorisée." }, 403);
    const { data: caller, error: callerError } = await admin.from("company_members").select("role,is_active")
      .eq("company_id", companyId).eq("user_id", authData.user.id).maybeSingle();
    if (callerError) throw callerError;
    if (!caller?.is_active || !["owner", "admin"].includes(caller.role)) return json({ error: "Seul Owner/Admin peut consulter l'état de préparation des comptes." }, 403);

    const { data: targets, error: targetError } = await admin.from("company_members")
      .select("user_id,role,is_active").eq("company_id", companyId).eq("is_active", false);
    if (targetError) throw targetError;
    const ids = (targets || []).map((x: any) => String(x.user_id));
    if (!ids.length) return json({ success: true, accounts: [] });

    const [scopesResult, modulesResult, linksResult] = await Promise.all([
      admin.from("user_scope_assignments").select("user_id,can_view").eq("company_id", companyId).in("user_id", ids).eq("can_view", true),
      admin.from("user_module_permissions").select("user_id,can_view").eq("company_id", companyId).in("user_id", ids).eq("can_view", true),
      admin.from("effectif_user_links").select("user_id,effectif_id").eq("company_id", companyId).in("user_id", ids),
    ]);
    if (scopesResult.error) throw scopesResult.error;
    if (modulesResult.error) throw modulesResult.error;
    if (linksResult.error) throw linksResult.error;

    const scopeCounts = new Map<string, number>();
    const moduleCounts = new Map<string, number>();
    (scopesResult.data || []).forEach((x: any) => scopeCounts.set(x.user_id, (scopeCounts.get(x.user_id) || 0) + 1));
    (modulesResult.data || []).forEach((x: any) => moduleCounts.set(x.user_id, (moduleCounts.get(x.user_id) || 0) + 1));
    const linkByUser = new Map<string, string>();
    (linksResult.data || []).forEach((x: any) => linkByUser.set(x.user_id, x.effectif_id));
    const effectifIds = Array.from(new Set((linksResult.data || []).map((x: any) => String(x.effectif_id))));
    const employeeActive = new Map<string, boolean>();
    if (effectifIds.length) {
      const { data, error } = await admin.from("effectif").select("id,actif").eq("company_id", companyId).in("id", effectifIds);
      if (error) throw error;
      (data || []).forEach((x: any) => employeeActive.set(x.id, x.actif === true));
    }

    const authState = new Map<string, { employeeId: string | null; mustChangePassword: boolean; verified: boolean }>();
    for (let i = 0; i < ids.length; i += 10) {
      await Promise.all(ids.slice(i, i + 10).map(async (id) => {
        const { data, error } = await admin.auth.admin.getUserById(id);
        if (error || !data.user) {
          // One stale or inaccessible Auth identity must not hide readiness for every other account.
          console.error("account-approval-readiness: Auth lookup unavailable for one pending membership:", error?.status || "not_found", error?.code || "unknown");
          authState.set(id, { employeeId: null, mustChangePassword: false, verified: false });
          return;
        }
        const employeeId = data.user.app_metadata?.employee_id ? String(data.user.app_metadata.employee_id) : null;
        authState.set(id, { employeeId, mustChangePassword: data.user.app_metadata?.must_change_password === true, verified: true });
      }));
    }

    const accounts = (targets || []).map((target: any) => {
      const id = String(target.user_id);
      const scopeCount = scopeCounts.get(id) || 0;
      const moduleCount = moduleCounts.get(id) || 0;
      const auth = authState.get(id) || { employeeId: null, mustChangePassword: false, verified: false };
      const linkedEffectifId = linkByUser.get(id) || null;
      const employeeLinkOk = !auth.employeeId || linkedEffectifId === auth.employeeId;
      const employeeActiveOk = !auth.employeeId || (linkedEffectifId === auth.employeeId && employeeActive.get(auth.employeeId) === true);
      const reasons: string[] = [];
      if (!auth.verified) reasons.push("auth_account_unavailable");
      if (target.role !== "admin" && scopeCount === 0) reasons.push("missing_scope");
      if (moduleCount === 0) reasons.push("missing_permissions");
      if (auth.employeeId && !employeeLinkOk) reasons.push("missing_personnel_link");
      if (auth.employeeId && !employeeActiveOk) reasons.push("inactive_personnel_record");
      if (auth.mustChangePassword) reasons.push("temporary_password_not_changed");
      return { user_id: id, role: target.role, scope_count: scopeCount, module_count: moduleCount, auth_verified: auth.verified, status: auth.verified ? (reasons.length ? "blocked" : "ready") : "unknown",
        has_employee_link: employeeLinkOk, employee_active: employeeActiveOk,
        must_change_password: auth.mustChangePassword, ready: reasons.length === 0, reasons };
    });
    return json({ success: true, accounts });
  } catch (error) {
    console.error("account-approval-readiness failed:", error instanceof Error ? error.message : "unknown");
    return json({ error: error instanceof Error ? error.message : "Erreur interne." }, 400);
  }
});
