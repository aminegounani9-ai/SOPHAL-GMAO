import { createClient } from "npm:@supabase/supabase-js@2.57.4";
const COMPANY_ID="496c6d2b-df22-4859-af96-48196b0a39c3";
const headers={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS","Cache-Control":"no-store, max-age=0","Vary":"Origin"};
const json=(body:Record<string,unknown>,status=200)=>new Response(JSON.stringify(body),{status,headers:{...headers,"Content-Type":"application/json; charset=utf-8"}});
const legacyRoles=new Set(["owner","admin","director","manager","supervisor","shift_leader","project_responsible","warehouse","sales","viewer","staff","technician","warehouse_manager","storekeeper","helper","civil_work_technician","maintenance_planner","reliability_engineer","stock_controller","procurement_officer","quality_officer","production_supervisor","viewer_auditor","document_controller"]);
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response(null,{status:204,headers});
 if(req.method!=="POST")return json({error:"Method not allowed."},405);
 let createdUserId:string|null=null;
 try{
  const token=(req.headers.get("Authorization")||"").replace(/^Bearer\s+/i,"");
  if(!token)return json({error:"Authentification requise."},401);
  const url=Deno.env.get("SUPABASE_URL"),anon=Deno.env.get("SUPABASE_ANON_KEY"),service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if(!url||!anon||!service)return json({error:"Service indisponible."},503);
  const callerClient=createClient(url,anon,{global:{headers:{Authorization:"Bearer "+token}},auth:{persistSession:false,autoRefreshToken:false}});
  const admin=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
  const {data:authData,error:authError}=await callerClient.auth.getUser();
  if(authError||!authData.user)return json({error:"Session invalide."},401);
  const caller=authData.user;
  const body=await req.json().catch(()=>null);
  if(!body||typeof body!=="object"||Array.isArray(body))return json({error:"Requête invalide."},400);
  const companyId=String(body.company_id||""),email=String(body.email||"").trim().toLowerCase(),password=String(body.password||""),fullName=String(body.full_name||"").trim(),roleKey=String(body.role_key||"").trim();
  if(companyId!==COMPANY_ID)return json({error:"Entreprise non autorisée."},403);
  if(!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)||password.length<8||password.length>128||fullName.length<2||fullName.length>120)return json({error:"Vérifiez l'e-mail, le nom et le mot de passe (8 caractères minimum)."},400);
  if(!/^[a-z][a-z0-9_]{1,63}$/.test(roleKey)||roleKey==="owner")return json({error:"Rôle initial non autorisé."},400);
  const {data:callerMember,error:callerMemberError}=await admin.from("company_members").select("role,is_active").eq("company_id",companyId).eq("user_id",caller.id).maybeSingle();
  if(callerMemberError)throw callerMemberError;
  if(!callerMember?.is_active)return json({error:"Votre adhésion SOPHAL n'est pas active."},403);
  if(callerMember.role!=="owner"){
    const {data:roleRows,error:roleError}=await admin.from("iam_user_roles").select("role_id").eq("company_id",companyId).eq("user_id",caller.id);
    if(roleError)throw roleError;
    const roleIds=(roleRows||[]).map((x:any)=>x.role_id);
    const [userPerm,rolePerm]=await Promise.all([
      admin.from("iam_user_permissions").select("is_allowed").eq("company_id",companyId).eq("user_id",caller.id).eq("module_key","iam.users").eq("action_key","create").is("org_node_id",null),
      roleIds.length?admin.from("iam_role_permissions").select("is_allowed").eq("company_id",companyId).in("role_id",roleIds).eq("module_key","iam.users").eq("action_key","create").is("org_node_id",null):Promise.resolve({data:[],error:null})
    ]);
    if(userPerm.error)throw userPerm.error;if(rolePerm.error)throw rolePerm.error;
    if((userPerm.data||[]).some((x:any)=>x.is_allowed===false))return json({error:"Permission de création refusée."},403);
    const allowed=(userPerm.data||[]).some((x:any)=>x.is_allowed===true)||(rolePerm.data||[]).some((x:any)=>x.is_allowed===true);
    if(!allowed)return json({error:"Permission IAM users.create requise."},403);
  }
  const {data:role,error:roleLookupError}=await admin.from("iam_roles").select("id,role_key,is_active").eq("company_id",companyId).eq("role_key",roleKey).maybeSingle();
  if(roleLookupError)throw roleLookupError;
  if(!role||!role.is_active)return json({error:"Rôle introuvable ou inactif."},400);
  const {data:created,error:createError}=await admin.auth.admin.createUser({
    email,password,email_confirm:true,user_metadata:{full_name:fullName},
    app_metadata:{must_change_password:true}
  });
  if(createError||!created.user)return json({error:createError?.message||"Création Auth impossible."},409);
  createdUserId=created.user.id;
  const legacyRole=legacyRoles.has(roleKey)?roleKey:(roleKey==="read_only"?"viewer":"staff");
  const {error:memberInsertError}=await admin.from("company_members").insert({company_id:companyId,user_id:createdUserId,role:legacyRole,is_active:false,created_by:caller.id,reports_to_user_id:null});
  if(memberInsertError)throw memberInsertError;
  const {error:profileError}=await admin.from("iam_user_profiles").insert({company_id:companyId,user_id:createdUserId,display_name:fullName});
  if(profileError)throw profileError;
  const {error:iamRoleError}=await admin.from("iam_user_roles").insert({company_id:companyId,user_id:createdUserId,role_id:role.id,is_primary:true,assigned_by:caller.id});
  if(iamRoleError)throw iamRoleError;
  const {data:legacyRoleExists,error:legacyRoleError}=await admin.from("user_role_catalog").select("role_key").eq("role_key",legacyRole).maybeSingle();
  if(legacyRoleError)throw legacyRoleError;
  if(legacyRoleExists){
    const {error:legacyAssignmentError}=await admin.from("user_role_assignments").insert({company_id:companyId,user_id:createdUserId,role_key:legacyRole,is_primary:true,assigned_by:caller.id});
    if(legacyAssignmentError)throw legacyAssignmentError;
  }
  return json({success:true,user_id:createdUserId,is_active:false,role_key:roleKey,assignments_created:0,permissions_created:0});
 }catch(error){
  if(createdUserId){
    const adminUrl=Deno.env.get("SUPABASE_URL"),service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if(adminUrl&&service){
      const admin=createClient(adminUrl,service,{auth:{persistSession:false,autoRefreshToken:false}});
      await admin.from("iam_user_roles").delete().eq("company_id",COMPANY_ID).eq("user_id",createdUserId);
      await admin.from("iam_user_profiles").delete().eq("company_id",COMPANY_ID).eq("user_id",createdUserId);
      await admin.from("user_role_assignments").delete().eq("company_id",COMPANY_ID).eq("user_id",createdUserId);
      await admin.from("company_members").delete().eq("company_id",COMPANY_ID).eq("user_id",createdUserId);
      await admin.auth.admin.deleteUser(createdUserId);
    }
  }
  console.error("iam-create-user failed:",error instanceof Error?error.message:"unknown");
  return json({error:error instanceof Error?error.message:"Erreur interne."},400);
 }
});
