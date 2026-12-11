import {createClient} from "npm:@supabase/supabase-js@2.57.4";
const COMPANY_ID="496c6d2b-df22-4859-af96-48196b0a39c3";
const H={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS","Cache-Control":"no-store, max-age=0","Vary":"Origin"};
const json=(b:Record<string,unknown>,s=200)=>new Response(JSON.stringify(b),{status:s,headers:{...H,"Content-Type":"application/json; charset=utf-8"}});
function isAncestor(scopeId:string,assignedId:string,parentMap:Map<string,string|null>){let cursor:string|null=assignedId;const seen=new Set<string>();while(cursor&&!seen.has(cursor)){if(cursor===scopeId)return true;seen.add(cursor);cursor=parentMap.get(cursor)||null;}return false;}
async function canApprove(admin:any,companyId:string,userId:string){
 const [u,ur]=await Promise.all([
  admin.from("iam_user_permissions").select("is_allowed").eq("company_id",companyId).eq("user_id",userId).eq("module_key","iam.users").eq("action_key","approve").is("org_node_id",null),
  admin.from("iam_user_roles").select("role_id").eq("company_id",companyId).eq("user_id",userId)
 ]);
 if(u.error)throw u.error;if(ur.error)throw ur.error;
 const ids=(ur.data||[]).map((x:any)=>x.role_id);
 const roles=ids.length?await admin.from("iam_roles").select("id,role_key,is_active").eq("company_id",companyId).in("id",ids):{data:[],error:null};
 if(roles.error)throw roles.error;
 const activeRoles=(roles.data||[]).filter((x:any)=>x.is_active===true);
 if(activeRoles.some((x:any)=>x.role_key==="owner"))return true;
 const activeIds=activeRoles.map((x:any)=>x.id);
 const rp=activeIds.length?await admin.from("iam_role_permissions").select("is_allowed").eq("company_id",companyId).in("role_id",activeIds).eq("module_key","iam.users").eq("action_key","approve").is("org_node_id",null):{data:[],error:null};
 if(rp.error)throw rp.error;
 if((u.data||[]).some((x:any)=>x.is_allowed===false)||(rp.data||[]).some((x:any)=>x.is_allowed===false))return false;
 return (u.data||[]).some((x:any)=>x.is_allowed===true)||(rp.data||[]).some((x:any)=>x.is_allowed===true);
}
async function validateTarget(admin:any,companyId:string,userId:string){
 const {data:authData,error:authError}=await admin.auth.admin.getUserById(userId);
 if(authError||!authData.user)return {ok:false,reason:"Compte Auth introuvable ou non vérifiable."};
 const auth=authData.user,employeeId=auth.app_metadata?.employee_id?String(auth.app_metadata.employee_id):null;
 if(auth.app_metadata?.must_change_password===true)return {ok:false,reason:"Le mot de passe temporaire doit être remplacé."};
 const [userPerms,roleRows,nodes,links,directAssignments]=await Promise.all([
  admin.from("iam_user_permissions").select("module_key,org_node_id,is_allowed").eq("company_id",companyId).eq("user_id",userId).eq("action_key","view"),
  admin.from("iam_user_roles").select("role_id").eq("company_id",companyId).eq("user_id",userId),
  admin.from("iam_org_nodes").select("id,parent_id").eq("company_id",companyId),
  admin.from("iam_user_personnel_links").select("personnel_id").eq("company_id",companyId).eq("user_id",userId).maybeSingle(),
  admin.from("iam_assignments").select("org_node_id,valid_until").eq("company_id",companyId).eq("user_id",userId).eq("is_active",true)
 ]);
 for(const x of [userPerms,roleRows,nodes,links,directAssignments])if(x.error)throw x.error;
 const roleIds=(roleRows.data||[]).map((x:any)=>x.role_id);
 const roles=roleIds.length?await admin.from("iam_roles").select("id,role_key,is_active").eq("company_id",companyId).in("id",roleIds):{data:[],error:null};
 if(roles.error)throw roles.error;
 const activeRoles=(roles.data||[]).filter((x:any)=>x.is_active===true);
 const activeRoleIds=activeRoles.map((x:any)=>x.id);
 if(!activeRoleIds.length)return {ok:false,reason:"Aucun rôle actif n'est attribué."};
 const rolePerms=activeRoleIds.length?await admin.from("iam_role_permissions").select("module_key,org_node_id,is_allowed").eq("company_id",companyId).in("role_id",activeRoleIds).eq("action_key","view"):{data:[],error:null};
 if(rolePerms.error)throw rolePerms.error;
 const linkedPersonnelId=links.data?.personnel_id||null;
 const personnelAssignments=linkedPersonnelId?await admin.from("iam_assignments").select("org_node_id,valid_until").eq("company_id",companyId).eq("personnel_id",linkedPersonnelId).eq("is_active",true):{data:[],error:null};
 if(personnelAssignments.error)throw personnelAssignments.error;
 const today=new Date().toISOString().slice(0,10);
 const active=[
  ...(directAssignments.data||[]),
  ...(personnelAssignments.data||[])
 ].filter((x:any)=>x.valid_until===null||x.valid_until>=today);
 if(!active.length)return {ok:false,reason:"Aucune affectation organisationnelle active."};
 const parentMap=new Map<string,string|null>((nodes.data||[]).map((x:any)=>[x.id,x.parent_id]));
 const allPerms=[...(userPerms.data||[]),...(rolePerms.data||[])];
 const allowed=allPerms.filter((x:any)=>x.is_allowed===true&&(x.org_node_id===null||active.some((a:any)=>isAncestor(x.org_node_id,a.org_node_id,parentMap))));
 const denied=allPerms.filter((x:any)=>x.is_allowed===false);
 const validModules=new Set(allowed.filter((x:any)=>!denied.some((d:any)=>d.module_key===x.module_key&&(d.org_node_id===null||active.some((a:any)=>isAncestor(d.org_node_id,a.org_node_id,parentMap))))).map((x:any)=>x.module_key));
 if(!validModules.size)return {ok:false,reason:"Aucune permission View active n'est attribuée."};
 if(employeeId&&(!linkedPersonnelId||linkedPersonnelId!==employeeId))return {ok:false,reason:"Le lien officiel compte ↔ Personnel est absent."};
 const personnelToCheck=linkedPersonnelId||employeeId;
 if(personnelToCheck){
  const {data:employee,error:employeeError}=await admin.from("iam_personnel").select("employment_status").eq("company_id",companyId).eq("id",personnelToCheck).maybeSingle();
  if(employeeError)throw employeeError;
  if(!employee||employee.employment_status!=="active")return {ok:false,reason:"Le dossier Personnel lié n'est pas actif."};
 }
 return {ok:true,reason:""};
}
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response(null,{status:204,headers:H});
 if(req.method!=="POST")return json({error:"Method not allowed."},405);
 try{
  const token=(req.headers.get("Authorization")||"").replace(/^Bearer\s+/i,"");if(!token)return json({error:"Authentification requise."},401);
  const url=Deno.env.get("SUPABASE_URL"),anon=Deno.env.get("SUPABASE_ANON_KEY"),service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");if(!url||!anon||!service)return json({error:"Service indisponible."},503);
  const callerClient=createClient(url,anon,{global:{headers:{Authorization:"Bearer "+token}},auth:{persistSession:false,autoRefreshToken:false}}),admin=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
  const {data:authData,error:authError}=await callerClient.auth.getUser();if(authError||!authData.user)return json({error:"Session invalide."},401);
  const body=await req.json().catch(()=>null),companyId=String(body?.company_id||""),userId=String(body?.user_id||"");
  if(companyId!==COMPANY_ID||!userId||userId===authData.user.id)return json({error:"Demande invalide."},400);
  const {data:caller,error:callerError}=await admin.from("company_members").select("is_active").eq("company_id",companyId).eq("user_id",authData.user.id).maybeSingle();if(callerError)throw callerError;
  if(!caller?.is_active||!await canApprove(admin,companyId,authData.user.id))return json({error:"Permission iam.users.approve requise."},403);
  const {data:target,error:targetError}=await admin.from("company_members").select("user_id,is_active").eq("company_id",companyId).eq("user_id",userId).maybeSingle();if(targetError)throw targetError;
  if(!target||target.is_active)return json({error:"Compte introuvable ou déjà actif."},409);
  const {data:targetRoleRows,error:targetRoleError}=await admin.from("iam_user_roles").select("role_id").eq("company_id",companyId).eq("user_id",userId);
  if(targetRoleError)throw targetRoleError;
  const targetRoleIds=(targetRoleRows||[]).map((x:any)=>x.role_id);
  const targetRoles=targetRoleIds.length?await admin.from("iam_roles").select("role_key").eq("company_id",companyId).in("id",targetRoleIds):{data:[],error:null};
  if(targetRoles.error)throw targetRoles.error;
  if((targetRoles.data||[]).some((x:any)=>x.role_key==="owner"))return json({error:"Le compte Owner est protégé."},409);
  const readiness=await validateTarget(admin,companyId,userId);if(!readiness.ok)return json({error:readiness.reason},409);
  const {error:activateError}=await admin.from("company_members").update({is_active:true}).eq("company_id",companyId).eq("user_id",userId).eq("is_active",false);
  if(activateError)throw activateError;
  return json({success:true,user_id:userId,is_active:true});
 }catch(e){console.error("iam-approve-user failed:",e instanceof Error?e.message:"unknown");return json({error:e instanceof Error?e.message:"Erreur interne."},400);}
});
