import { createClient } from "npm:@supabase/supabase-js@2.57.4";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
  "Cache-Control": "no-store, max-age=0",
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
  try {
    const authorization = req.headers.get("Authorization") || "";
    const token = authorization.startsWith("Bearer ") ? authorization.slice(7) : "";
    if (!token) return json({ error: "Authentification requise." }, 401);
    const url = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !anonKey || !serviceRoleKey) return json({ error: "Service indisponible." }, 503);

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

    const { data: authUser, error: authUserError } = await admin.auth.admin.getUserById(caller.id);
    if (authUserError || !authUser.user) return json({ error: "Compte introuvable." }, 404);
    const appMetadata = authUser.user.app_metadata || {};
    if (appMetadata.must_change_password !== true) return json({ success: true, already_completed: true });
    if (!appMetadata.employee_id) return json({ error: "Ce compte n'est pas un compte employé provisionné." }, 403);

    const { error: updateError } = await admin.auth.admin.updateUserById(caller.id, {
      app_metadata: { ...appMetadata, must_change_password: false },
    });
    if (updateError) return json({ error: "Impossible de confirmer le changement du mot de passe." }, 503);
    return json({ success: true, must_change_password: false });
  } catch (error) {
    console.error("employee-password-change-complete failed", error instanceof Error ? error.name : "unknown");
    return json({ error: "Confirmation momentanément indisponible." }, 500);
  }
});
