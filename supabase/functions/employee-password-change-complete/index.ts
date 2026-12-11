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

    const raw = await req.json().catch(() => null);
    if (!raw || typeof raw !== "object" || Array.isArray(raw)) return json({ error: "Requête invalide." }, 400);
    const newPassword = typeof (raw as Record<string, unknown>).new_password === "string"
      ? String((raw as Record<string, unknown>).new_password)
      : "";
    if (newPassword.length < 8 || newPassword.length > 128) {
      return json({ error: "Le nouveau mot de passe doit contenir entre 8 et 128 caractères." }, 400);
    }

    const { data: authUser, error: authUserError } = await admin.auth.admin.getUserById(caller.id);
    if (authUserError || !authUser.user) return json({ error: "Compte introuvable." }, 404);
    const appMetadata = authUser.user.app_metadata || {};
    if (appMetadata.must_change_password !== true) {
      return json({ error: "Aucun changement initial de mot de passe n'est en attente." }, 409);
    }
    const companyId="496c6d2b-df22-4859-af96-48196b0a39c3";
    const {data:link,error:linkError}=await admin.from("iam_user_personnel_links").select("personnel_id").eq("company_id",companyId).eq("user_id",caller.id).maybeSingle();
    if(linkError)return json({error:"Vérification du lien Personnel impossible."},503);
    const employeeId=String(appMetadata.employee_id||link?.personnel_id||"");
    if(employeeId){
      if(appMetadata.employee_id&&link?.personnel_id!==appMetadata.employee_id)return json({error:"Le lien entre le compte et le dossier Personnel est incohérent."},403);
      const {data:employee,error:employeeError}=await admin.from("iam_personnel").select("employee_number,employment_status").eq("company_id",companyId).eq("id",employeeId).maybeSingle();
      if(employeeError)return json({error:"Vérification du dossier Personnel impossible."},503);
      if(!employee||employee.employment_status!=="active")return json({error:"Ce dossier Personnel n'est plus actif."},403);
      if(newPassword===String(employee.employee_number||"").trim())return json({error:"Choisissez un mot de passe personnel différent du matricule temporaire."},400);
    }

    const { error: updateError } = await admin.auth.admin.updateUserById(caller.id, {
      password: newPassword,
      app_metadata: { ...appMetadata, must_change_password: false },
    });
    if (updateError) return json({ error: "Impossible d'enregistrer le nouveau mot de passe." }, 503);
    return json({ success: true, must_change_password: false });
  } catch (error) {
    console.error("employee-password-change-complete failed", error instanceof Error ? error.name : "unknown");
    return json({ error: "Confirmation momentanément indisponible." }, 500);
  }
});
