import { createClient } from "npm:@supabase/supabase-js@2.57.4";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
  "Cache-Control": "no-store, max-age=0",
};

function respond(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json; charset=utf-8" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders });
  if (req.method !== "POST") return respond({ error: "Method not allowed." }, 405);

  try {
    const raw = await req.text();
    if (new TextEncoder().encode(raw).byteLength > 8192) return respond({ error: "Payload too large." }, 413);
    let payload: unknown;
    try { payload = JSON.parse(raw); } catch { return respond({ error: "Invalid JSON." }, 400); }
    if (!payload || typeof payload !== "object" || Array.isArray(payload)) return respond({ error: "Invalid payload." }, 400);

    const authorization = req.headers.get("authorization") || "";
    const token = authorization.toLowerCase().startsWith("bearer ") ? authorization.slice(7).trim() : "";
    if (!token) return respond({ error: "Unauthorized." }, 401);

    const url = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !anonKey || !serviceRoleKey) return respond({ error: "Telemetry unavailable." }, 503);

    const authClient = createClient(url, anonKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data, error } = await authClient.auth.getUser(token);
    if (error || !data.user) return respond({ error: "Unauthorized." }, 401);

    const item = payload as Record<string, unknown>;
    if (item.type !== "app_error") return respond({ accepted: true }, 202);

    const admin = createClient(url, serviceRoleKey, { auth: { persistSession: false, autoRefreshToken: false } });
    let companyId: string | null = null;
    if (typeof item.company_id === "string" && /^[0-9a-f-]{36}$/i.test(item.company_id)) {
      const { data: membership, error: membershipError } = await admin
        .from("company_members").select("company_id")
        .eq("company_id", item.company_id).eq("user_id", data.user.id)
        .eq("is_active", true).maybeSingle();
      if (!membershipError && membership) companyId = membership.company_id;
    }

    const message = String(item.message || "Application error")
      .split(String.fromCharCode(13)).join(" ")
      .split(String.fromCharCode(10)).join(" ")
      .split(String.fromCharCode(9)).join(" ")
      .slice(0, 500);

    const event = {
      actor_user_id: data.user.id,
      company_id: companyId,
      event_type: "application_error",
      action: String(item.error_type || "runtime_error").slice(0, 80),
      module: String(item.module || "unknown").slice(0, 80),
      description: message,
      severity: "error",
      source: "web_app",
      metadata: {
        route: String(item.route || "").slice(0, 200),
        browser: String(item.browser || "").slice(0, 300),
      },
    };

    const { error: insertError } = await admin.from("platform_audit_logs").insert(event);
    if (insertError) {
      console.error("platform-telemetry insert failed", insertError.code || "database_error");
      return respond({ error: "Telemetry unavailable." }, 503);
    }
    return respond({ accepted: true });
  } catch (error) {
    console.error("platform-telemetry failed", error instanceof Error ? error.name : "unknown");
    return respond({ error: "Telemetry unavailable." }, 500);
  }
});
