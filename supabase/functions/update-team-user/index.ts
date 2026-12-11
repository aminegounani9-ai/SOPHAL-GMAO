const H={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS","Cache-Control":"no-store, max-age=0","Vary":"Origin"};
Deno.serve(async(req:Request)=>{
 if(req.method==="OPTIONS")return new Response(null,{status:204,headers:H});
 return new Response(JSON.stringify({error:"Endpoint retiré. Utilisez le nouveau module USER & ORGANIZATION MANAGEMENT (IAM V2).",code:"LEGACY_IAM_ENDPOINT_RETIRED"}),{status:410,headers:{...H,"Content-Type":"application/json; charset=utf-8"}});
});
