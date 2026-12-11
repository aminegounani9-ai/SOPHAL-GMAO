import { createClient } from "npm:@supabase/supabase-js@2.57.4";

const SOPHAL_COMPANY_ID = "496c6d2b-df22-4859-af96-48196b0a39c3";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
  "Cache-Control": "no-store, max-age=0",
  "Pragma": "no-cache",
};

async function deriveBootstrapPassword(secret: string, employeeId: string, matricule: string) {
  const encoder = new TextEncoder();
  const key = await crypto.subtle.importKey("raw", encoder.encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const signature = new Uint8Array(await crypto.subtle.sign("HMAC", key, encoder.encode("SOPHAL-GMAO:employee-bootstrap:v1:" + employeeId + ":" + matricule)));
  let binary = "";
  for (const byte of signature) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}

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

    const clientIp = req.headers.get("cf-connecting-ip") || req.headers.get("x-forwarded-for")?.split(",")[0]?.trim() || "unknown";
    const makeRateKey = async (value: string) => {
      const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
      return Array.from(new Uint8Array(digest), byte => byte.toString(16).padStart(2, "0")).join("");
    };
    const [ipAccountKey, accountKey] = await Promise.all([
      makeRateKey("employee-login:ip-account:" + clientIp + ":" + username.toLowerCase()),
      makeRateKey("employee-login:account:" + username.toLowerCase()),
    ]);
    const [ipLimit, accountLimit] = await Promise.all([
      admin.rpc("consume_employee_login_attempt", { p_key_hash: ipAccountKey }),
      admin.rpc("consume_employee_login_attempt", { p_key_hash: accountKey }),
    ]);
    if (ipLimit.error || accountLimit.error) {
      console.error("employee-login rate limiter unavailable", ipLimit.error?.code || accountLimit.error?.code || "unknown");
      return json({ error: "Service de connexion momentanément indisponible." }, 503);
    }
    if (ipLimit.data !== true || accountLimit.data !== true) {
      return json({ error: "Trop de tentatives. Réessayez dans 15 minutes." }, 429);
    }

    const { data: employee, error: employeeError } = await admin
      .from("iam_personnel").select("id,employment_status,legacy_username,employee_number").eq("company_id",SOPHAL_COMPANY_ID).eq("employment_status", "active").ilike("legacy_username", username).maybeSingle();

    if (employeeError) {
      console.error("employee-login Personnel lookup failed", employeeError.code || "database_error");
      return json({ error: "Service de connexion momentanément indisponible." }, 503);
    }

    let linkedAuthUser:any=null;
    let loginEmail: string | null = null;
    if(employee?.id){
      const {data:link,error:linkError}=await admin.from("iam_user_personnel_links").select("user_id").eq("company_id",SOPHAL_COMPANY_ID).eq("personnel_id",employee.id).maybeSingle();
      if(linkError)return json({error:"Vérification du lien Personnel impossible."},503);
      if(link?.user_id){
        const {data:membership,error:membershipError}=await admin.from("company_members").select("is_active").eq("company_id",SOPHAL_COMPANY_ID).eq("user_id",link.user_id).maybeSingle();
        if(membershipError)return json({error:"Vérification du compte impossible."},503);
        const {data:authAccountData,error:authAccountError}=await admin.auth.admin.getUserById(link.user_id);
        if(authAccountError||!authAccountData.user)return json({error:"Compte utilisateur introuvable."},401);
        const pendingPasswordChange=authAccountData.user.app_metadata?.must_change_password===true;
        if(membership?.is_active===true||pendingPasswordChange){
          linkedAuthUser=authAccountData.user;
          loginEmail=authAccountData.user.email||null;
        }
      }
    }
    if (!loginEmail) {
      const { data: alias, error: aliasError } = await admin
        .from("account_login_aliases")
        .select("login_email,is_active")
        .ilike("username", username)
        .eq("is_active", true)
        .maybeSingle();
      if (aliasError) {
        console.error("employee-login alias lookup failed", aliasError.code || "database_error");
        return json({ error: "Service de connexion momentanément indisponible." }, 503);
      }
      if (alias?.is_active === true && alias.login_email) loginEmail = alias.login_email;
    }
    if (!loginEmail) return json({ error: "Identifiants incorrects ou compte non activé." }, 401);

    const isTemporaryMatricule = Boolean(employee?.employment_status === "active" && employee.employee_number && linkedAuthUser?.app_metadata?.employee_id===employee.id && linkedAuthUser?.app_metadata?.must_change_password===true) && password === String(employee.employee_number).trim();
    const authPassword = isTemporaryMatricule
      ? await deriveBootstrapPassword(serviceRoleKey, String(employee!.id), String(employee!.employee_number).trim())
      : password;
    const { data, error } = await publicAuth.auth.signInWithPassword({ email: loginEmail, password: authPassword });
    if (error || !data.session) return json({ error: "Identifiants incorrects ou compte non provisionné." }, 401);
    const {data:activeMembership,error:activeMembershipError}=await admin.from("company_members").select("is_active").eq("company_id",SOPHAL_COMPANY_ID).eq("user_id",data.user.id).maybeSingle();
    if(activeMembershipError)return json({error:"Vérification du compte impossible."},503);
    if(activeMembership?.is_active!==true&&data.user.app_metadata?.must_change_password!==true)return json({error:"Compte SOPHAL inactif ou non autorisé."},401);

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
