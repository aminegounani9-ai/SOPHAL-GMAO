import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2.57.4";

const SOPHAL_COMPANY_ID = "496c6d2b-df22-4859-af96-48196b0a39c3";
const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Cache-Control": "no-store, max-age=0",
  "Pragma": "no-cache",
  "Vary": "Origin",
};

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json; charset=utf-8" },
  });
}

async function writeAudit(
  admin: ReturnType<typeof createClient>,
  actorId: string,
  targetId: string,
  action: "disable" | "enable",
  companyCount: number,
) {
  const { error } = await admin.from("platform_audit_logs").insert({
    company_id: SOPHAL_COMPANY_ID,
    actor_user_id: actorId,
    event_type: "account_management",
    action,
    module: "users",
    entity_id: targetId,
    description: action === "disable"
      ? "Account access disabled by the SOPHAL Owner."
      : "Account access re-enabled by the SOPHAL Owner.",
    severity: action === "disable" ? "warning" : "info",
    source: "owner-user-admin",
    metadata: { target_user_id: targetId, affected_company_count: companyCount },
  });
  if (error) throw new Error("Account audit event could not be recorded.");
}

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders });
  if (request.method !== "POST") return json({ error: "Method not allowed." }, 405);

  const authorization = request.headers.get("Authorization") || "";
  const token = authorization.match(/^Bearer\s+(.+)$/i)?.[1]?.trim();
  if (!token) return json({ error: "Authentication required." }, 401);

  const url = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !serviceRoleKey) return json({ error: "Server configuration unavailable." }, 503);

  const admin = createClient(url, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
  });

  try {
    const { data: authData, error: authError } = await admin.auth.getUser(token);
    const caller = authData?.user;
    if (authError || !caller) return json({ error: "Invalid session." }, 401);

    const { data: ownerMembership, error: membershipError } = await admin
      .from("company_members")
      .select("role,is_active")
      .eq("company_id", SOPHAL_COMPANY_ID)
      .eq("user_id", caller.id)
      .maybeSingle();

    if (membershipError) {
      console.error("owner-user-admin membership check failed", membershipError.code);
      return json({ error: "Owner authorization could not be verified." }, 503);
    }
    if (!ownerMembership?.is_active || ownerMembership.role !== "owner") {
      return json({ error: "Owner access required." }, 403);
    }

    const body = await request.json().catch(() => ({}));
    const action = typeof body?.action === "string" ? body.action : "";

    if (action === "list") {
      const authUsers: any[] = [];
      for (let page = 1; page <= 100; page += 1) {
        const { data, error } = await admin.auth.admin.listUsers({ page, perPage: 1000 });
        if (error) {
          console.error("owner-user-admin list failed", error.message);
          return json({ error: "Unable to load platform accounts." }, 503);
        }
        const batch = data?.users || [];
        authUsers.push(...batch);
        if (batch.length < 1000) break;
      }

      const [{ data: membershipRows, error: membershipsError }, { data: companies, error: companiesError }] = await Promise.all([
        admin.from("company_members").select("user_id,company_id,role,is_active"),
        admin.from("companies").select("id,name"),
      ]);
      if (membershipsError || companiesError) {
        console.error("owner-user-admin membership listing failed", membershipsError?.code || companiesError?.code);
        return json({ error: "Unable to load account memberships." }, 503);
      }

      const companyNames = new Map((companies || []).map((company: any) => [company.id, company.name]));
      const membershipsByUser = new Map<string, any[]>();
      for (const row of membershipRows || []) {
        const current = membershipsByUser.get(row.user_id) || [];
        current.push({
          company_id: row.company_id,
          company_name: companyNames.get(row.company_id) || "SOPHAL",
          role: row.role,
          is_active: row.is_active,
        });
        membershipsByUser.set(row.user_id, current);
      }

      const users = authUsers.map((user: any) => {
        const bannedUntil = user.banned_until || null;
        return {
          id: user.id,
          email: user.email || "",
          full_name: user.user_metadata?.full_name || user.user_metadata?.name || user.email || "",
          created_at: user.created_at,
          last_sign_in_at: user.last_sign_in_at || null,
          banned_until: bannedUntil,
          is_disabled: Boolean(bannedUntil && new Date(bannedUntil).getTime() > Date.now()),
          memberships: membershipsByUser.get(user.id) || [],
        };
      }).sort((a: any, b: any) => a.email.localeCompare(b.email));

      return json({ users });
    }

    if (action === "disable" || action === "enable") {
      const targetId = typeof body?.user_id === "string" ? body.user_id.trim() : "";
      if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(targetId)) {
        return json({ error: "Invalid user identifier." }, 400);
      }
      if (targetId === caller.id) return json({ error: "The current Owner account cannot be disabled." }, 403);

      const { data: targetMemberships, error: targetMembershipError } = await admin
        .from("company_members")
        .select("company_id,role,is_active")
        .eq("user_id", targetId);
      if (targetMembershipError) return json({ error: "Unable to verify target account protection." }, 503);
      if ((targetMemberships || []).some((row: any) => row.role === "owner")) {
        return json({ error: "Owner accounts are protected and cannot be disabled here." }, 403);
      }

      const { data: existingControl, error: controlReadError } = await admin
        .from("platform_user_account_controls")
        .select("previous_active_company_ids")
        .eq("user_id", targetId)
        .maybeSingle();
      if (controlReadError) return json({ error: "Unable to load the account restoration snapshot." }, 503);

      if (action === "disable") {
        const previousActiveCompanyIds: string[] = existingControl?.previous_active_company_ids ||
          (targetMemberships || []).filter((row: any) => row.is_active).map((row: any) => row.company_id);

        const { error: snapshotError } = await admin
          .from("platform_user_account_controls")
          .upsert({
            user_id: targetId,
            disabled_by: caller.id,
            disabled_at: new Date().toISOString(),
            previous_active_company_ids: previousActiveCompanyIds,
            updated_at: new Date().toISOString(),
          }, { onConflict: "user_id" });
        if (snapshotError) return json({ error: "Unable to save the account restoration snapshot." }, 503);

        const { error: banError } = await admin.auth.admin.updateUserById(targetId, { ban_duration: "876000h" });
        if (banError) {
          console.error("owner-user-admin account ban failed", banError.message);
          if (!existingControl) await admin.from("platform_user_account_controls").delete().eq("user_id", targetId);
          return json({ error: "Unable to disable the authentication account." }, 503);
        }

        const { error: membershipUpdateError } = await admin
          .from("company_members")
          .update({ is_active: false })
          .eq("user_id", targetId)
          .eq("is_active", true);
        if (membershipUpdateError) {
          await admin.auth.admin.updateUserById(targetId, { ban_duration: "none" });
          if (!existingControl) await admin.from("platform_user_account_controls").delete().eq("user_id", targetId);
          return json({ error: "Account was not fully disabled; membership access update failed." }, 503);
        }

        try {
          await writeAudit(admin, caller.id, targetId, "disable", previousActiveCompanyIds.length);
        } catch {
          for (const companyId of previousActiveCompanyIds) {
            await admin.from("company_members").update({ is_active: true }).eq("user_id", targetId).eq("company_id", companyId);
          }
          await admin.auth.admin.updateUserById(targetId, { ban_duration: "none" });
          if (!existingControl) await admin.from("platform_user_account_controls").delete().eq("user_id", targetId);
          return json({ error: "Disable action was rolled back because the audit event could not be recorded." }, 503);
        }

        return json({ success: true, action, user_id: targetId, affected_company_count: previousActiveCompanyIds.length });
      }

      const previousActiveCompanyIds: string[] = existingControl?.previous_active_company_ids || [];
      for (const companyId of previousActiveCompanyIds) {
        const { error: restoreError } = await admin
          .from("company_members")
          .update({ is_active: true })
          .eq("user_id", targetId)
          .eq("company_id", companyId);
        if (restoreError) return json({ error: "Membership restoration failed; authentication remains disabled." }, 503);
      }

      const { error: unbanError } = await admin.auth.admin.updateUserById(targetId, { ban_duration: "none" });
      if (unbanError) {
        for (const companyId of previousActiveCompanyIds) {
          await admin.from("company_members").update({ is_active: false }).eq("user_id", targetId).eq("company_id", companyId);
        }
        console.error("owner-user-admin account unban failed", unbanError.message);
        return json({ error: "Unable to re-enable the authentication account." }, 503);
      }

      try {
        await writeAudit(admin, caller.id, targetId, "enable", previousActiveCompanyIds.length);
      } catch {
        for (const companyId of previousActiveCompanyIds) {
          await admin.from("company_members").update({ is_active: false }).eq("user_id", targetId).eq("company_id", companyId);
        }
        await admin.auth.admin.updateUserById(targetId, { ban_duration: "876000h" });
        return json({ error: "Enable action was rolled back because the audit event could not be recorded." }, 503);
      }

      if (existingControl) {
        const { error: cleanupError } = await admin
          .from("platform_user_account_controls")
          .delete()
          .eq("user_id", targetId);
        if (cleanupError) return json({ error: "Account was re-enabled but the restoration snapshot remains; notify the Owner." }, 503);
      }

      return json({ success: true, action, user_id: targetId, restored_company_count: previousActiveCompanyIds.length });
    }

    if (action === "delete") {
      return json({ error: "Permanent account deletion is disabled to preserve user identity and maintenance history. Disable the account instead." }, 403);
    }

    return json({ error: "Unsupported action." }, 400);
  } catch (error) {
    console.error("owner-user-admin request failed", error instanceof Error ? error.message : "unknown_error");
    return json({ error: "Owner account administration failed." }, 500);
  }
});
