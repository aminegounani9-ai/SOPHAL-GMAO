import {createClient} from "npm:@supabase/supabase-js@2.57.4";
const COMPANY_ID="496c6d2b-df22-4859-af96-48196b0a39c3";
const H={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS","Cache-Control":"no-store, max-age=0","Vary":"Origin"};
const json=(b:Record<string,unknown>,s=200)=>new Response(JSON.stringify(b),{status:s,headers:{...H,"Content-Type":"application/json; charset=utf-8"}});
async function canCaller(admin:any,companyId:string,userId:string,action:string){
 const [u,ur]=await Promise.all([
  admin.from("iam_user_permissions").select("is_allowed").eq("company_id",companyId).eq("user_id",userId).eq("module_key","iam.users").eq("action_key",action).is("org_node_id",null),
  admin.from("iam_user_roles").select("role_id").eq("company_id",companyId).eq("user_id",userId)
 ]);
 if(u.error)throw u.error;if(ur.error)throw ur.error;
 const roleIds=(ur.data||[]).map((x:any)=>x.role_id);
 const roleRows=roleIds.length?await admin.from("iam_roles").select("id,role_key,is_active").eq("company_id",companyId).in("id",roleIds):{data:[],error:null};
 if(roleRows.error)throw roleRows.error;
 const activeRoles=(roleRows.data||[]).filter((x:any)=>x.is_active===true);
 if(activeRoles.some((x:any)=>x.role_key==="owner"))return true;
 const activeRoleIds=activeRoles.map((x:any)=>x.id);
 const rp=activeRoleIds.length?await admin.from("iam_role_permissions").select("is_allowed").eq("company_id",companyId).in("role_id",activeRoleIds).eq("module_key","iam.users").eq("action_key",action).is("org_node_id",null):{data:[],error:null};
 if(rp.error)throw rp.error;
 const denied=(u.data||[]).some((x:any)=>x.is_allowed===false)||(rp.data||[]).some((x:any)=>x.is_allowed===false);
 if(denied)return false;
 return (u.data||[]).some((x:any)=>x.is_allowed===true)||(rp.data||[]).some((x:any)=>x.is_allowed===true);
}
function isAncestor(scopeId:string,assignedId:string,parentMap:Map<string,string|null>){
 let cursor:string|null=assignedId;const seen=new Set<string>();
 while(cursor&&!seen.has(cursor)){if(cursor===scopeId)return true;seen.add(cursor);cursor=parentMap.get(cursor)||null;}
 return false;
}
async function inspectAccounts(admin:any,companyId:string,targets:any[]){
 const ids=targets.map(x=>String(x.user_id));
 const [u,ur,n,links]=await Promise.all([
  admin.from("iam_user_permissions").select("user_id,module_key,action_key,org_node_id,is_allowed").eq("company_id",companyId).in("user_id",ids).eq("action_key","view"),
  admin.from("iam_user_roles").select("user_id,role_id,is_primary").eq("company_id",companyId).in("user_id",ids),
  admin.from("iam_org_nodes").select("id,parent_id").eq("company_id",companyId),
  admin.from("iam_user_personnel_links").select("user_id,personnel_id").eq("company_id",companyId).in("user_id",ids)
 ]);
 for(const x of [u,ur,n,links])if(x.error)throw x.error;
 const linkByUser=new Map<string,string>((links.data||[]).map((x:any)=>[x.user_id,x.personnel_id]));
 const personnelIds=Array.from(new Set((links.data||[]).map((x:any)=>String(x.personnel_id))));
 const [directAssignments,personnelAssignments]=await Promise.all([
  admin.from("iam_assignments").select("user_id,org_node_id,valid_until").eq("company_id",companyId).in("user_id",ids).eq("is_active",true),
  personnelIds.length?admin.from("iam_assignments").select("personnel_id,org_node_id,valid_until").eq("company_id",companyId).in("personnel_id",personnelIds).eq("is_active",true):Promise.resolve({data:[],error:null})
 ]);
 if(directAssignments.error)throw directAssignments.error;if(personnelAssignments.error)throw personnelAssignments.error;
 const roleIds=Array.from(new Set((ur.data||[]).map((x:any)=>x.role_id)));
 const roleRows=roleIds.length?await admin.from("iam_roles").select("id,role_key,is_active").eq("company_id",companyId).in("id",roleIds):{data:[],error:null};
 if(roleRows.error)throw roleRows.error;
 const activeRoles=(roleRows.data||[]).filter((x:any)=>x.is_active===true);
 const activeRoleIds=activeRoles.map((x:any)=>x.id);
 const roleKeyById=new Map<string,string>(activeRoles.map((x:any)=>[x.id,x.role_key]));
 const activeUserRoles=(ur.data||[]).filter((x:any)=>activeRoleIds.includes(x.role_id));
 const primaryRoleByUser=new Map<string,string>();
 activeUserRoles.slice().sort((a:any,b:any)=>Number(b.is_primary)-Number(a.is_primary)).forEach((x:any)=>{
  if(!primaryRoleByUser.has(x.user_id))primaryRoleByUser.set(x.user_id,roleKeyById.get(x.role_id)||"read_only");
 });
 const rp=activeRoleIds.length?await admin.from("iam_role_permissions").select("role_id,module_key,action_key,org_node_id,is_allowed").eq("company_id",companyId).in("role_id",activeRoleIds).eq("action_key","view"):{data:[],error:null};
 if(rp.error)throw rp.error;
 const parentMap=new Map<string,string|null>((n.data||[]).map((x:any)=>[x.id,x.parent_id]));
 const authMap=new Map<string,any>();
 // Fetch Auth users in pages instead of issuing one admin API request per membership.
 // This avoids rate limits and request timeouts when the company has a large pending-user list.
 const authUsers:any[]=[];
 for(let page=1;page<=20;page++){
  const {data,error}=await admin.auth.admin.listUsers({page,perPage:1000});
  if(error)throw error;
  authUsers.push(...(data?.users||[]));
  if((data?.users||[]).length<1000)break;
 }
 const authById=new Map<string,any>(authUsers.map((user:any)=>[user.id,user]));
 for(const id of ids){
  const user=authById.get(id);
  if(!user){authMap.set(id,{verified:false,employeeId:null,mustChangePassword:false});continue;}
  authMap.set(id,{verified:true,employeeId:user.app_metadata?.employee_id?String(user.app_metadata.employee_id):null,mustChangePassword:user.app_metadata?.must_change_password===true});
 }
 const employeeIds=Array.from(new Set([
  ...Array.from(authMap.values()).map(x=>x.employeeId).filter(Boolean),
  ...personnelIds
 ]));
 const emp=employeeIds.length?await admin.from("iam_personnel").select("id,employment_status").eq("company_id",companyId).in("id",employeeIds):{data:[],error:null};
 if(emp.error)throw emp.error;
 const empMap=new Map<string,boolean>((emp.data||[]).map((x:any)=>[x.id,x.employment_status==="active"]));
 const today=new Date().toISOString().slice(0,10);
 return targets.map((t:any)=>{
  const id=String(t.user_id),auth=authMap.get(id)||{verified:false,employeeId:null,mustChangePassword:false};
  const linkedPersonnelId=linkByUser.get(id)||null;
  const userAssignments=[
   ...(directAssignments.data||[]).filter((x:any)=>x.user_id===id),
   ...(personnelAssignments.data||[]).filter((x:any)=>x.personnel_id===linkedPersonnelId)
  ].filter((x:any)=>x.valid_until===null||x.valid_until>=today);
  const userRoleRows=activeUserRoles.filter((x:any)=>x.user_id===id);
  const userRoleIds=userRoleRows.map((x:any)=>x.role_id);
  const userPerms=(u.data||[]).filter((x:any)=>x.user_id===id);
  const inherited=(rp.data||[]).filter((x:any)=>userRoleIds.includes(x.role_id));
  const allPerms=[...userPerms,...inherited];
  const denied=allPerms.filter((x:any)=>x.is_allowed===false);
  const allowed=allPerms.filter((x:any)=>x.is_allowed===true&&(x.org_node_id===null||userAssignments.some((as:any)=>isAncestor(x.org_node_id,as.org_node_id,parentMap))));
  const permittedModules=new Set(allowed.filter((p:any)=>!denied.some((d:any)=>d.module_key===p.module_key&&(d.org_node_id===null||userAssignments.some((as:any)=>isAncestor(d.org_node_id,as.org_node_id,parentMap))))).map((p:any)=>p.module_key));
  const reasons:string[]=[];
  if(!auth.verified)reasons.push("auth_account_unavailable");
  else{
   if(userRoleRows.length===0)reasons.push("inactive_role_assignment");
   if(userAssignments.length===0)reasons.push("missing_assignment");
   if(permittedModules.size===0)reasons.push("missing_permissions");
   if(auth.employeeId&&(!linkedPersonnelId||linkedPersonnelId!==auth.employeeId))reasons.push("missing_personnel_link");
   if((linkedPersonnelId&&empMap.get(linkedPersonnelId)!==true)||(auth.employeeId&&empMap.get(auth.employeeId)!==true))reasons.push("inactive_personnel_record");
   if(auth.mustChangePassword)reasons.push("temporary_password_not_changed");
  }
  return {
   user_id:id,
   role:primaryRoleByUser.get(id)||"read_only",
   auth_verified:auth.verified,
   assignment_count:userAssignments.length,
   permission_count:permittedModules.size,
   has_personnel_link:!auth.employeeId||(!!linkedPersonnelId&&linkedPersonnelId===auth.employeeId),
   personnel_active:(!linkedPersonnelId&&!auth.employeeId)||(!!linkedPersonnelId&&empMap.get(linkedPersonnelId)===true),
   must_change_password:auth.mustChangePassword,
   ready:auth.verified&&reasons.length===0,
   status:!auth.verified?"unknown":reasons.length?"blocked":"ready",
   reasons
  };
 });
}
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response(null,{status:204,headers:H});
 if(req.method!=="POST")return json({error:"Method not allowed."},405);
 try{
  const token=(req.headers.get("Authorization")||"").replace(/^Bearer\s+/i,"");if(!token)return json({error:"Authentification requise."},401);
  const url=Deno.env.get("SUPABASE_URL"),anon=Deno.env.get("SUPABASE_ANON_KEY"),service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");if(!url||!anon||!service)return json({error:"Service indisponible."},503);
  const callerClient=createClient(url,anon,{global:{headers:{Authorization:"Bearer "+token}},auth:{persistSession:false,autoRefreshToken:false}}),admin=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
  const {data:authData,error:authError}=await callerClient.auth.getUser();if(authError||!authData.user)return json({error:"Session invalide."},401);
  const body=await req.json().catch(()=>null),companyId=String(body?.company_id||"");if(companyId!==COMPANY_ID)return json({error:"Entreprise non autorisée."},403);
  const {data:caller,error:callerError}=await admin.from("company_members").select("is_active").eq("company_id",companyId).eq("user_id",authData.user.id).maybeSingle();if(callerError)throw callerError;
  if(!caller?.is_active||!await canCaller(admin,companyId,authData.user.id,"view"))return json({error:"Permission iam.users.view requise."},403);
  const {data:targets,error:targetError}=await admin.from("company_members").select("user_id,is_active").eq("company_id",companyId).eq("is_active",false);if(targetError)throw targetError;
  const accounts=await inspectAccounts(admin,companyId,targets||[]);
  return json({success:true,accounts,summary:{total:accounts.length,ready:accounts.filter(x=>x.ready).length,unknown:accounts.filter(x=>x.status==="unknown").length,blocked:accounts.filter(x=>x.status==="blocked").length}});
 }catch(e){console.error("iam-account-readiness failed:",e instanceof Error?e.message:"unknown");return json({error:e instanceof Error?e.message:"Erreur interne."},400);}
});
