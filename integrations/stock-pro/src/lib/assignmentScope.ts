export type AssignmentScopeData = {
  sites: any[];
  services: any[];
  units: any[];
  equipment: any[];
  warehouses: any[];
};

const scopeRank: Record<string, number> = {
  management: 1, site: 2, service: 3, unit: 4, equipment: 5, warehouse: 6,
};

export function resolveAssignedContext(scopes: any[], data: AssignmentScopeData) {
  // The active hierarchy is Site -> Service -> Unit -> Equipment.
  // Legacy department assignments are intentionally ignored; department_id is
  // returned empty only for compatibility with older form consumers.
  const rows = (scopes || []).filter(x => x && x.can_view === true && scopeRank[x.scope_type] !== undefined);
  const by = (list: any[], id: string) => list.find(x => x.id === id);
  const paths = rows.map(scope => {
    let management_id = "", site_id = "", service_id = "", unit_id = "", equipment_id = "", warehouse_id = "";
    if (scope.scope_type === "management") management_id = scope.scope_id;
    if (scope.scope_type === "site") {
      const site = by(data.sites, scope.scope_id);
      site_id = scope.scope_id; management_id = site?.management_id || "";
    }
    if (scope.scope_type === "service") {
      const service = by(data.services, scope.scope_id);
      service_id = scope.scope_id; site_id = service?.site_id || "";
      const site = by(data.sites, site_id);
      management_id = service?.management_id || site?.management_id || "";
    }
    if (scope.scope_type === "unit") {
      const unit = by(data.units, scope.scope_id);
      unit_id = scope.scope_id; service_id = unit?.service_id || ""; site_id = unit?.site_id || "";
      const service = by(data.services, service_id);
      const site = by(data.sites, site_id || service?.site_id || "");
      management_id = service?.management_id || site?.management_id || "";
    }
    if (scope.scope_type === "equipment") {
      const equipment = by(data.equipment, scope.scope_id);
      equipment_id = scope.scope_id; unit_id = equipment?.unit_id || "";
      service_id = equipment?.service_id || by(data.units, unit_id)?.service_id || "";
      site_id = equipment?.site_id || by(data.units, unit_id)?.site_id || by(data.services, service_id)?.site_id || "";
      const service = by(data.services, service_id);
      const site = by(data.sites, site_id);
      management_id = service?.management_id || site?.management_id || "";
    }
    if (scope.scope_type === "warehouse") {
      const warehouse = by(data.warehouses, scope.scope_id);
      warehouse_id = scope.scope_id; site_id = warehouse?.site_id || "";
      service_id = warehouse?.service_id || ""; unit_id = warehouse?.unit_id || "";
      equipment_id = warehouse?.equipment_id || "";
      if (unit_id) {
        const unit = by(data.units, unit_id);
        service_id = service_id || unit?.service_id || "";
        site_id = site_id || unit?.site_id || "";
      }
      if (equipment_id) {
        const equipment = by(data.equipment, equipment_id);
        unit_id = unit_id || equipment?.unit_id || "";
        service_id = service_id || equipment?.service_id || "";
        site_id = site_id || equipment?.site_id || "";
      }
      const service = by(data.services, service_id);
      const site = by(data.sites, site_id || service?.site_id || "");
      management_id = service?.management_id || site?.management_id || "";
    }
    return { rank: scopeRank[scope.scope_type], management_id, site_id, service_id, department_id: "", unit_id, equipment_id, warehouse_id };
  });
  const fields = ["management_id", "site_id", "service_id", "department_id", "unit_id", "equipment_id", "warehouse_id"];
  const values: Record<string, string> = {}, locked: Record<string, boolean> = {};
  const broadest = paths.length ? Math.min(...paths.map(x => x.rank)) : 0;
  const ranks: Record<string, number> = { management_id: 1, site_id: 2, service_id: 3, unit_id: 4, equipment_id: 5, warehouse_id: 6 };
  for (const field of fields) {
    if (field === "department_id") { values[field] = ""; locked[field] = false; continue; }
    const ids = [...new Set(paths.map(x => (x as any)[field]).filter(Boolean))];
    locked[field] = ids.length === 1 && broadest >= (ranks[field] || Number.POSITIVE_INFINITY);
    values[field] = locked[field] ? ids[0] : "";
  }
  return { values, locked, paths };
}

export function applyAssignedScopeFilter(query: any, scopes: any[], _columns: Record<string, string>, emptyColumn = "id") {
  const rows = (scopes || []).filter(x => x && x.can_view === true && scopeRank[x.scope_type] !== undefined);
  if (!rows.length) return query.eq(emptyColumn, "00000000-0000-0000-0000-000000000000");
  // RLS remains the authorization boundary; this helper only blocks empty scope sets.
  return query;
}
