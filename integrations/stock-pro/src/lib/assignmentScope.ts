export type AssignmentScopeData = {
  sites: any[];
  services: any[];
  units: any[];
  equipment: any[];
  warehouses: any[];
  orgNodes?: any[];
};

const scopeRank: Record<string, number> = {
  direction:0, site:1, department:2, service:3, unit:4, team:5, equipment:6, warehouse:7,
};

export function resolveAssignedContext(scopes: any[], data: AssignmentScopeData) {
  const rows=(scopes||[]).filter(x=>x&&x.can_view===true&&scopeRank[x.scope_type]!==undefined);
  const by=(list:any[],id:string)=>list.find(x=>x.id===id);
  const orgBy=new Map((data.orgNodes||[]).map((x:any)=>[x.id,x]));
  const nodePath=(id:string)=>{
    const values:Record<string,string>={management_id:"",site_id:"",department_id:"",service_id:"",unit_id:"",team_id:""};
    let n:any=orgBy.get(id);const seen=new Set<string>();
    while(n&&!seen.has(n.id)){
      seen.add(n.id);
      if(n.node_type==="direction")values.management_id=n.id;
      if(n.node_type==="site")values.site_id=n.id;
      if(n.node_type==="department")values.department_id=n.id;
      if(n.node_type==="service")values.service_id=n.id;
      if(n.node_type==="unit")values.unit_id=n.id;
      if(n.node_type==="team")values.team_id=n.id;
      if(n.location_node_id&&!values.site_id)values.site_id=n.location_node_id;
      n=n.parent_id?orgBy.get(n.parent_id):null;
    }
    return values;
  };
  const paths=rows.map(scope=>{
    let management_id="",site_id="",service_id="",department_id="",unit_id="",team_id="",equipment_id="",warehouse_id="";
    if(orgBy.has(scope.scope_id)){
      const path=nodePath(scope.scope_id);
      management_id=path.management_id;site_id=path.site_id;department_id=path.department_id;service_id=path.service_id;unit_id=path.unit_id;team_id=path.team_id;
    }
    if(scope.scope_type==="equipment"){
      const equipment=by(data.equipment,scope.scope_id);
      equipment_id=scope.scope_id;
      if(equipment?.org_node_id){const path=nodePath(equipment.org_node_id);management_id=path.management_id;site_id=path.site_id;department_id=path.department_id;service_id=path.service_id;unit_id=path.unit_id;team_id=path.team_id;}
      else{unit_id=equipment?.unit_id||"";service_id=equipment?.service_id||by(data.units,unit_id)?.service_id||"";site_id=equipment?.site_id||by(data.units,unit_id)?.site_id||by(data.services,service_id)?.site_id||"";}
    }
    if(scope.scope_type==="warehouse"){
      const warehouse=by(data.warehouses,scope.scope_id);warehouse_id=scope.scope_id;
      if(warehouse?.org_node_id){const path=nodePath(warehouse.org_node_id);management_id=path.management_id;site_id=path.site_id;department_id=path.department_id;service_id=path.service_id;unit_id=path.unit_id;team_id=path.team_id;}
      else{site_id=warehouse?.site_id||"";service_id=warehouse?.service_id||"";unit_id=warehouse?.unit_id||"";equipment_id=warehouse?.equipment_id||"";}
    }
    if(!orgBy.has(scope.scope_id)&&scope.scope_type==="site"){const site=by(data.sites,scope.scope_id);site_id=scope.scope_id;management_id=site?.management_id||"";}
    if(!orgBy.has(scope.scope_id)&&scope.scope_type==="service"){const service=by(data.services,scope.scope_id);service_id=scope.scope_id;site_id=service?.site_id||"";management_id=service?.management_id||by(data.sites,site_id)?.management_id||"";}
    if(!orgBy.has(scope.scope_id)&&scope.scope_type==="unit"){const unit=by(data.units,scope.scope_id);unit_id=scope.scope_id;service_id=unit?.service_id||"";site_id=unit?.site_id||"";department_id=unit?.department_id||"";}
    return {rank:scopeRank[scope.scope_type],management_id,site_id,service_id,department_id,unit_id,team_id,equipment_id,warehouse_id};
  });
  const fields=["management_id","site_id","department_id","service_id","unit_id","team_id","equipment_id","warehouse_id"];
  const values:Record<string,string>={},locked:Record<string,boolean>={};
  const broadest=paths.length?Math.min(...paths.map(x=>x.rank)):-1;
  const ranks:Record<string,number>={management_id:0,site_id:1,department_id:2,service_id:3,unit_id:4,team_id:5,equipment_id:6,warehouse_id:7};
  for(const field of fields){
    const ids=[...new Set(paths.map(x=>(x as any)[field]).filter(Boolean))];
    locked[field]=ids.length===1&&broadest>=(ranks[field]??Number.POSITIVE_INFINITY);
    values[field]=locked[field]?ids[0]:"";
  }
  return {values,locked,paths};
}

export function applyAssignedScopeFilter(query:any,scopes:any[],_columns:Record<string,string>,emptyColumn="id"){
  const rows=(scopes||[]).filter(x=>x&&x.can_view===true&&scopeRank[x.scope_type]!==undefined);
  if(!rows.length)return query.eq(emptyColumn,"00000000-0000-0000-0000-000000000000");
  return query;
}
