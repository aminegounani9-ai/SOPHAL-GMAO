import { createClient } from "npm:@supabase/supabase-js@2.57.4";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
  "Cache-Control": "no-store, max-age=0",
  "Pragma": "no-cache",
};

const requestBuckets = new Map<string, { startedAt: number; count: number }>();
const WINDOW_MS = 60_000;
const MAX_REQUESTS_PER_IP = 30;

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
    const raw = await req.json().catch(() => null);
    if (!raw || typeof raw !== "object" || Array.isArray(raw)) return json({ suggestions: [] }, 400);
    const prefix = typeof raw.prefix === "string" ? raw.prefix.trim() : "";
    if (prefix.length < 3 || prefix.length > 80 || !/^[\p{L}\p{N} .'-]+$/u.test(prefix)) {
      return json({ suggestions: [] });
    }

    const ip = req.headers.get("cf-connecting-ip") || req.headers.get("x-forwarded-for")?.split(",")[0]?.trim() || "unknown";
    const now = Date.now();
    const bucket = requestBuckets.get(ip);
    if (!bucket || now - bucket.startedAt >= WINDOW_MS) {
      requestBuckets.set(ip, { startedAt: now, count: 1 });
    } else {
      bucket.count += 1;
      if (bucket.count > MAX_REQUESTS_PER_IP) return json({ suggestions: [], throttled: true }, 429);
    }
    if (requestBuckets.size > 5000) {
      for (const [key, value] of requestBuckets) if (now - value.startedAt >= WINDOW_MS) requestBuckets.delete(key);
    }

    const url = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !serviceRoleKey) return json({ suggestions: [] }, 503);

    const admin = createClient(url, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const [employees, aliases] = await Promise.all([
      admin.from("effectif").select("username").eq("actif", true).ilike("username", prefix + "%").order("username", { ascending: true }).limit(8),
      admin.from("account_login_aliases").select("username").eq("is_active", true).ilike("username", prefix + "%").order("username", { ascending: true }).limit(8),
    ]);

    if (employees.error || aliases.error) {
      console.error("employee-suggest lookup failed", employees.error?.code || aliases.error?.code || "database_error");
      return json({ suggestions: [] }, 503);
    }

    const suggestions = [...new Set([
      ...(employees.data || []).map((row: { username: string | null }) => String(row.username || "").trim()),
      ...(aliases.data || []).map((row: { username: string | null }) => String(row.username || "").trim()),
    ].filter((username: string) => username.length > 0))]
      .sort((a, b) => a.localeCompare(b))
      .slice(0, 8);
    return json({ suggestions });
  } catch {
    return json({ suggestions: [] }, 500);
  }
});
