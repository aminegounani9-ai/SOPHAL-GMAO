import { createClient } from "npm:@supabase/supabase-js@2.57.4";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
  "Cache-Control": "no-store, max-age=0",
  "Pragma": "no-cache",
};

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json; charset=utf-8" },
  });
}


async function deriveBootstrapPassword(secret: string, employeeId: string, matricule: string) {
  const encoder = new TextEncoder();
  const key = await crypto.subtle.importKey(
    "raw",
    encoder.encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = new Uint8Array(await crypto.subtle.sign(
    "HMAC",
    key,
    encoder.encode("SOPHAL-GMAO:employee-bootstrap:v1:" + employeeId + ":" + matricule),
  ));
  let binary = "";
  for (const byte of signature) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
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
    if (!url || !anonKey || !serviceRoleKey) return json({ error: "Service de provisionnement indisponible." }, 503);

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
    const mode = body.mode === "provision" ? "provision" : "preview";
    const offset = Number.isInteger(body.offset) && Number(body.offset) >= 0 ? Number(body.offset) : 0;
    const limit = Number.isInteger(body.limit) ? Math.min(20, Math.max(1, Number(body.limit))) : 20;
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(companyId)) {
      return json({ error: "Société invalide." }, 400);
    }

    const { data: callerMembership, error: membershipError } = await admin
      .from("company_members")
      .select("role,is_active")
      .eq("company_id", companyId)
      .eq("user_id", caller.id)
      .maybeSingle();
    if (membershipError) return json({ error: "Vérification des droits impossible." }, 503);
    if (!callerMembership?.is_active || !["owner", "admin"].includes(String(callerMembership.role))) {
      return json({ error: "Seul le propriétaire ou un administrateur actif peut provisionner les comptes." }, 403);
    }

    const { data: employees, error: employeeError } = await admin
      .from("effectif")
      .select("id,company_id,matricule,nom,prenom,username,email,actif")
      .eq("company_id", companyId)
      .eq("actif", true)
      .order("matricule", { ascending: true })
      .order("id", { ascending: true });
    if (employeeError) return json({ error: "Lecture de l'effectif impossible." }, 503);

    const activeEmployees = (employees || []).filter((employee: any) =>
      employee.email && employee.username && /^\d{4}$/.test(String(employee.matricule || "").trim())
    );
    const skippedInvalid = (employees || []).length - activeEmployees.length;
    if (mode === "preview") {
      return json({
        mode,
        total: activeEmployees.length,
        invalid_records: skippedInvalid,
        offset: 0,
        limit,
        note: "Aucun compte n'a été créé. Les comptes provisionnés resteront en attente d'approbation.",
      });
    }

    const page = activeEmployees.slice(offset, offset + limit);
    const { data: authPage, error: authListError } = await admin.auth.admin.listUsers({ page: 1, perPage: 1000 });
    if (authListError) return json({ error: "Lecture des comptes Auth impossible." }, 503);
    const usersByEmail = new Map<string, any>((authPage.users || []).map((user: any) => [String(user.email || "").toLowerCase(), user] as [string, any]));

    let created = 0;
    let existing = 0;
    let membershipsCreated = 0;
    let conflicts = 0;
    const issues: Array<{ employee_id: string; code: string }> = [];

    for (const employee of page as any[]) {
      const email = String(employee.email).trim().toLowerCase();
      const employeeId = String(employee.id);
      const matricule = String(employee.matricule).trim();
      let authUser: any = usersByEmail.get(email);

      if (authUser) {
        const linkedEmployeeId = authUser.app_metadata?.employee_id;
        if (linkedEmployeeId !== employeeId) {
          conflicts++;
          issues.push({ employee_id: employeeId, code: "EMAIL_ALREADY_USED_BY_ANOTHER_ACCOUNT" });
          continue;
        }
        existing++;
      } else {
        const bootstrapPassword = await deriveBootstrapPassword(serviceRoleKey, employeeId, matricule);
        const fullName = (String(employee.nom || "") + " " + String(employee.prenom || "")).trim();
        const { data: createdUser, error: createError } = await admin.auth.admin.createUser({
          email,
          password: bootstrapPassword,
          email_confirm: true,
          user_metadata: {
            full_name: fullName,
            username: String(employee.username),
            employee_id: employeeId,
          },
          app_metadata: {
            employee_id: employeeId,
            must_change_password: true,
          },
        });
        if (createError || !createdUser.user) {
          conflicts++;
          issues.push({ employee_id: employeeId, code: createError?.code || "AUTH_CREATE_FAILED" });
          continue;
        }
        authUser = createdUser.user;
        usersByEmail.set(email, authUser);
        created++;
      }

      const { data: existingMembership, error: memberReadError } = await admin
        .from("company_members")
        .select("id,role")
        .eq("company_id", companyId)
        .eq("user_id", authUser.id)
        .maybeSingle();
      if (memberReadError) {
        issues.push({ employee_id: employeeId, code: "MEMBERSHIP_LOOKUP_FAILED" });
        continue;
      }
      let primaryRole = String(existingMembership?.role || "technician");
      if (!existingMembership) {
        const { error: memberInsertError } = await admin.from("company_members").insert({
          company_id: companyId,
          user_id: authUser.id,
          role: "technician",
          is_active: false,
          created_by: caller.id,
        });
        if (memberInsertError) {
          issues.push({ employee_id: employeeId, code: "MEMBERSHIP_CREATE_FAILED" });
          continue;
        }
        membershipsCreated++;
        primaryRole = "technician";
      }
      const { error: demoteRolesError } = await admin.from("user_role_assignments")
        .update({ is_primary: false }).eq("company_id", companyId).eq("user_id", authUser.id).neq("role_key", primaryRole);
      if (demoteRolesError) {
        issues.push({ employee_id: employeeId, code: "ROLE_ASSIGNMENT_SYNC_FAILED" });
        continue;
      }
      const { error: syncRoleError } = await admin.from("user_role_assignments").upsert({
        company_id: companyId, user_id: authUser.id, role_key: primaryRole,
        is_primary: true, assigned_by: caller.id,
      }, { onConflict: "company_id,user_id,role_key" });
      if (syncRoleError) {
        issues.push({ employee_id: employeeId, code: "ROLE_ASSIGNMENT_SYNC_FAILED" });
        continue;
      }
    }

    const nextOffset = offset + page.length;
    return json({
      mode,
      total: activeEmployees.length,
      processed: page.length,
      next_offset: nextOffset,
      has_more: nextOffset < activeEmployees.length,
      created,
      existing,
      memberships_created: membershipsCreated,
      conflicts,
      invalid_records: skippedInvalid,
      issues,
    });
  } catch (error) {
    console.error("employee-provision failed", error instanceof Error ? error.name : "unknown");
    return json({ error: "Provisionnement momentanément indisponible." }, 500);
  }
});
