/**
 * Shared SOPHAL GMAO domain rules.
 *
 * Keep cross-module business semantics here so Engineering, Warehouse and
 * dashboards classify the same work-order states and calculate the same KPIs.
 * This module is intentionally pure: it does not bypass Supabase/RLS or write data.
 */
export type ReliabilityInput = {
  breakdowns: Array<{ statut?: unknown; downtime?: unknown }>;
  operating: Array<{ heures_planifiees?: unknown; heures_marche?: unknown; heures_arret?: unknown }>;
  plannedPmCount: number;
  completedPmCount: number;
};

export type ReliabilityKpis = {
  openBreakdowns: number;
  closedBreakdowns: number;
  runHours: number;
  stopHours: number;
  plannedHours: number;
  totalDowntimeMinutes: number;
  closedDowntimeMinutes: number;
  mttrMinutes: number;
  mtbfHours: number;
  availabilityPercent: number;
  pmCompletionPercent: number;
};

// Only maintenance/work-order closure states belong here. Do not treat
// warehouse fulfillment states such as "issued" or "fulfilled" as closed
// breakdowns: those describe stock requests, not maintenance interventions.
const CLOSED_STATUSES = new Set([
  "closed", "close", "clos", "cloturee", "termine", "terminee",
  "realise", "realisee", "effectue", "effectuee", "acheve", "achevee",
  "resolved", "done", "completed"
]);

export function normalizeGmaoStatus(value: unknown): string {
  return String(value ?? "")
    .trim()
    .toLocaleLowerCase()
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[_-]+/g, " ")
    .replace(/\s+/g, " ");
}

export function isClosedGmaoStatus(value: unknown): boolean {
  return CLOSED_STATUSES.has(normalizeGmaoStatus(value));
}

export function calculateReliabilityKpis(input: ReliabilityInput): ReliabilityKpis {
  const closed = input.breakdowns.filter(row => isClosedGmaoStatus(row.statut));
  const open = input.breakdowns.length - closed.length;
  // pannes.downtime is stored and entered in minutes throughout Engineering.
  const totalDowntimeMinutes = input.breakdowns.reduce((sum, row) => sum + Math.max(0, Number(row.downtime) || 0), 0);
  const closedDowntimeMinutes = closed.reduce((sum, row) => sum + Math.max(0, Number(row.downtime) || 0), 0);
  const runHours = input.operating.reduce((sum, row) => sum + Math.max(0, Number(row.heures_marche) || 0), 0);
  const stopHours = input.operating.reduce((sum, row) => sum + Math.max(0, Number(row.heures_arret) || 0), 0);
  const plannedHours = input.operating.reduce((sum, row) => sum + Math.max(0, Number(row.heures_planifiees) || 0), 0);
  return {
    openBreakdowns: open,
    runHours,
    stopHours,
    plannedHours,
    closedBreakdowns: closed.length,
    totalDowntimeMinutes,
    closedDowntimeMinutes,
    mttrMinutes: closed.length ? closedDowntimeMinutes / closed.length : 0,
    mtbfHours: input.breakdowns.length ? runHours / input.breakdowns.length : 0,
    availabilityPercent: runHours + stopHours > 0 ? runHours / (runHours + stopHours) * 100 : 0,
    pmCompletionPercent: input.plannedPmCount > 0 ? input.completedPmCount / input.plannedPmCount * 100 : 0
  };
}
