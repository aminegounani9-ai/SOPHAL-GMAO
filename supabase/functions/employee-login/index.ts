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

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed." }, 405);

  const contentLength = Number(req.headers.get("content-length") || "0");
  if (Number.isFinite(contentLength) && contentLength > 4096) return json({ error: "Requête trop volumineuse." }, 413);

  try {
    const rawBody = await req.text();
    if (new TextEncoder().encode(rawBody).byteLength > 4096) return json({ error: "Requête trop volumineuse." }, 413);

    let body: unknown;
    try { body = JSON.parse(rawBody); } catch { return json({ error: "Corps de requête invalide." }, 400); }
    if (!body || typeof body !== "object" || Array.isArray(body)) return json({ error: "Corps de requête invalide." }, 400);

    const input = body as Record<string, unknown>;
    const username = typeof input.username === "string" ? input.username.trim() : "";
    const password = typeof input.password === "string" ? input.password : "";
    if (!username || !password || username.length > 160 || password.length > 128 || ["%", "_", "\\"].some((c) => username.includes(c))) {
      return json({ error: "Nom utilisateur ou mot de passe invalide." }, 400);
    }

    const url = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !anonKey || !serviceRoleKey) {
      console.error("employee-login configuration missing", { url: Boolean(url), anon: Boolean(anonKey), serviceRole: Boolean(serviceRoleKey) });
      return json({ error: "Service de connexion momentanément indisponible." }, 503);
    }

    const admin = createClient(url, serviceRoleKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const publicAuth = createClient(url, anonKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: employee, error: employeeError } = await admin
      .from("effectif").select("id,email,actif,username").ilike("username", username).maybeSingle();

    if (employeeError) {
      console.error("employee-login directory lookup failed", employeeError.code || "database_error");
      return json({ error: "Service de connexion momentanément indisponible." }, 503);
    }
    if (!employee || employee.actif !== true || !employee.email) return json({ error: "Identifiants incorrects ou compte non activé." }, 401);

    const { data, error } = await publicAuth.auth.signInWithPassword({ email: employee.email, password });
    if (error || !data.session) return json({ error: "Identifiants incorrects ou compte non provisionné." }, 401);

    return json({
      access_token: data.session.access_token,
      refresh_token: data.session.refresh_token,
      token_type: data.session.token_type,
      expires_in: data.session.expires_in,
      user: data.user,
    });
  } catch (error) {
    console.error("employee-login unexpected failure", error instanceof Error ? error.name : "unknown");
    return json({ error: "Connexion momentanément indisponible." }, 500);
  }
});
