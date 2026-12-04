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
    if (!url || !anonKey) return respond({ error: "Telemetry unavailable." }, 503);

    const authClient = createClient(url, anonKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data, error } = await authClient.auth.getUser(token);
    if (error || !data.user) return respond({ error: "Unauthorized." }, 401);

    const item = payload as Record<string, unknown>;
    if (item.type !== "app_error") return respond({ accepted: true }, 202);

    const event = {
      actor_user_id: data.user.id,
      company_id: typeof item.company_id === "string" && /^[0-9a-f-]{36}$/i.test(item.company_id) ? item.company_id : null,
      action: String(item.error_type || "runtime_error").slice(0, 80),
      module: String(item.module || "unknown").slice(0, 80),
      message: String(item.message || "Application error").replaceAll("\r", " ").replaceAll("\n", " ").replaceAll("\t", " ").slice(0, 500),
      route: String(item.route || "").slice(0, 200),
    };

    console.error("platform application error", event);
    return respond({ accepted: true });
  } catch (error) {
    console.error("platform-telemetry failed", error instanceof Error ? error.name : "unknown");
    return respond({ error: "Telemetry unavailable." }, 500);
  }
});
