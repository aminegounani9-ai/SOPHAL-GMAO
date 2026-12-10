import { useMemo, useState } from "react";
import { CalendarDays, ChevronLeft, ChevronRight, Clock3, History, ListFilter } from "lucide-react";

type PmRow = Record<string, any>;
type Language = "fr" | "en" | "ar";
type ViewMode = "month" | "week" | "day" | "list";

type Props = {
  rows: PmRow[];
  historyRows: PmRow[];
  units: string[];
  lang: Language;
  canEdit: boolean;
  onEdit: (row: PmRow) => void;
};

const isoToday = () => {
  const d = new Date();
  return [d.getFullYear(), String(d.getMonth() + 1).padStart(2, "0"), String(d.getDate()).padStart(2, "0")].join("-");
};
const parseIso = (value: string) => {
  const [y, m, d] = value.slice(0, 10).split("-").map(Number);
  return new Date(Date.UTC(y || 2000, (m || 1) - 1, d || 1));
};
const toIso = (d: Date) => [d.getUTCFullYear(), String(d.getUTCMonth() + 1).padStart(2, "0"), String(d.getUTCDate()).padStart(2, "0")].join("-");
const shiftIso = (value: string, days: number) => {
  const d = parseIso(value);
  d.setUTCDate(d.getUTCDate() + days);
  return toIso(d);
};
const mondayOf = (value: string) => {
  const d = parseIso(value);
  d.setUTCDate(d.getUTCDate() - ((d.getUTCDay() + 6) % 7));
  return toIso(d);
};
const monthStart = (value: string) => value.slice(0, 7) + "-01";
const localeFor = (lang: Language) => lang === "ar" ? "ar-DZ" : lang === "en" ? "en-GB" : "fr-FR";
const dateLabel = (value: string, lang: Language, options: Intl.DateTimeFormatOptions = { day: "2-digit", month: "short" }) =>
  new Intl.DateTimeFormat(localeFor(lang), { timeZone: "UTC", ...options }).format(parseIso(value));
const text = (lang: Language, fr: string, en: string, ar: string) => lang === "ar" ? ar : lang === "en" ? en : fr;

function statusClass(status: string) {
  if (status === "Hors tolérance") return "is-overdue";
  if (status === "Fin tolérance proche") return "is-due";
  if (status === "Dans la tolérance") return "is-window";
  if (status === "Réalisée") return "is-done";
  if (status === "Annulée") return "is-cancelled";
  return "is-upcoming";
}

function statusLabel(status: string, lang: Language) {
  const labels: Record<string, [string, string, string]> = {
    "À venir": ["À venir", "Upcoming", "قادمة"],
    "Dans la tolérance": ["Dans la tolérance", "Within tolerance", "ضمن فترة السماح"],
    "Fin tolérance proche": ["Fin tolérance proche", "Tolerance ending soon", "اقتراب نهاية السماح"],
    "Hors tolérance": ["Hors tolérance", "Overdue", "خارج فترة السماح"],
    "Réalisée": ["Réalisée", "Completed", "منفذة"],
    "Annulée": ["Annulée", "Cancelled", "ملغاة"]
  };
  const value = labels[status];
  return value ? value[lang === "ar" ? 2 : lang === "en" ? 1 : 0] : status;
}

export default function EngineeringPmCalendar({ rows, historyRows, units, lang, canEdit, onEdit }: Props) {
  const [view, setView] = useState<ViewMode>("month");
  const [anchor, setAnchor] = useState(isoToday);
  const [unit, setUnit] = useState("");
  const [responsible, setResponsible] = useState("");
  const [status, setStatus] = useState("");
  const today = isoToday();

  const responsibles = useMemo(() => Array.from(new Set(rows.map(row => String(row.responsable || "").trim()).filter(Boolean))).sort((a, b) => a.localeCompare(b)), [rows]);
  const filtered = useMemo(() => rows.filter(row =>
    (!unit || String(row.unite || "") === unit) &&
    (!responsible || String(row.responsable || "") === responsible) &&
    (!status || String(row.timing?.status || "") === status)
  ), [rows, unit, responsible, status]);

  const days = useMemo(() => {
    if (view === "day") return [anchor];
    if (view === "week") return Array.from({ length: 7 }, (_, i) => shiftIso(mondayOf(anchor), i));
    const first = mondayOf(monthStart(anchor));
    return Array.from({ length: 42 }, (_, i) => shiftIso(first, i));
  }, [anchor, view]);

  const rangeLabel = view === "day"
    ? dateLabel(anchor, lang, { weekday: "long", day: "2-digit", month: "long", year: "numeric" })
    : view === "week"
      ? dateLabel(days[0], lang) + " – " + dateLabel(days[6], lang, { day: "2-digit", month: "short", year: "numeric" })
      : new Intl.DateTimeFormat(localeFor(lang), { month: "long", year: "numeric", timeZone: "UTC" }).format(parseIso(anchor));

  const move = (direction: number) => {
    if (view === "day") setAnchor(shiftIso(anchor, direction));
    else if (view === "week") setAnchor(shiftIso(anchor, direction * 7));
    else {
      const d = parseIso(monthStart(anchor));
      d.setUTCMonth(d.getUTCMonth() + direction);
      setAnchor(toIso(d));
    }
  };

  const eventsFor = (day: string) => filtered
    .filter(row => String(row.date_prevue || "").slice(0, 10) === day)
    .sort((a, b) => String(a.machine_tag || "").localeCompare(String(b.machine_tag || "")));

  const activeCount = filtered.filter(row => !["Réalisée", "Annulée"].includes(String(row.timing?.status || ""))).length;
  const overdueCount = filtered.filter(row => row.timing?.status === "Hors tolérance").length;
  const dueSoonCount = filtered.filter(row => row.timing?.status === "Fin tolérance proche").length;

  const eventCard = (row: PmRow) => {
    const tolerance = Math.max(0, Number(row.tolerance_jours || 0));
    const start = shiftIso(String(row.date_prevue).slice(0, 10), -tolerance);
    const end = shiftIso(String(row.date_prevue).slice(0, 10), tolerance);
    const rowStatus = String(row.timing?.status || "À venir");
    return <article className={`eng-pmcal-event ${statusClass(rowStatus)}`} key={row.id}>
      <div className="eng-pmcal-event-main">
        <strong>{row.machine_tag || text(lang, "Machine non renseignée", "Equipment not set", "المعدة غير محددة")}</strong>
        <span>{row.machine_designation || row.frequence || "—"}</span>
        <small>{row.unite || "—"} · {row.frequence || "—"}</small>
        <small>{dateLabel(start, lang)} – {dateLabel(end, lang)} · ±{tolerance} {text(lang, "j", "d", "ي")}</small>
      </div>
      <div className="eng-pmcal-event-side">
        <span className={`eng-pmcal-status ${statusClass(rowStatus)}`}>{statusLabel(rowStatus, lang)}</span>
        {row.responsable && <small>{row.responsable}</small>}
        {canEdit && <button type="button" onClick={() => onEdit(row)}>{text(lang, "Modifier", "Edit", "تعديل")}</button>}
      </div>
    </article>;
  };

  const historyValue = (value: any, key: string) => {
    if (key === "tolerance_jours") return value == null ? "—" : "±" + value + " " + text(lang, "jours", "days", "أيام");
    return value || "—";
  };

  return <section className="eng-panel eng-pmcal" dir={lang === "ar" ? "rtl" : "ltr"}>
    <div className="eng-pmcal-heading">
      <div>
        <h2><CalendarDays size={17}/> {text(lang, "Calendrier de maintenance préventive", "Preventive maintenance calendar", "تقويم الصيانة الوقائية")}</h2>
        <p>{text(lang, "Vue planning basée sur les PM réellement enregistrées. Les dates ne sont jamais déplacées automatiquement.", "Schedule view based on saved PM records. Dates are never moved automatically.", "عرض مبني على خطط الصيانة المسجلة. لا يتم تغيير التواريخ تلقائياً.")}</p>
      </div>
      <div className="eng-pmcal-summary">
        <span><b>{filtered.length}</b> {text(lang, "PM affichées", "PM shown", "خطة معروضة")}</span>
        <span><b>{activeCount}</b> {text(lang, "actives", "active", "نشطة")}</span>
        <span className="is-overdue"><b>{overdueCount}</b> {text(lang, "en retard", "overdue", "متأخرة")}</span>
        <span className="is-due"><b>{dueSoonCount}</b> {text(lang, "rappel J-2", "J-2 reminder", "تنبيه قبل يومين")}</span>
      </div>
    </div>

    <div className="eng-pmcal-filters">
      <label><span><ListFilter size={13}/> {text(lang, "Unité", "Unit", "الوحدة")}</span>
        <select value={unit} onChange={e => setUnit(e.target.value)}>
          <option value="">{text(lang, "Toutes les unités", "All units", "كل الوحدات")}</option>
          {units.map(value => <option key={value} value={value}>{value}</option>)}
        </select>
      </label>
      <label><span>{text(lang, "Responsable", "Responsible", "المسؤول")}</span>
        <select value={responsible} onChange={e => setResponsible(e.target.value)}>
          <option value="">{text(lang, "Tous les responsables", "All responsible", "كل المسؤولين")}</option>
          {responsibles.map(value => <option key={value} value={value}>{value}</option>)}
        </select>
      </label>
      <label><span>{text(lang, "Suivi calculé", "Calculated status", "الحالة المحسوبة")}</span>
        <select value={status} onChange={e => setStatus(e.target.value)}>
          <option value="">{text(lang, "Tous les statuts", "All statuses", "كل الحالات")}</option>
          {["À venir", "Dans la tolérance", "Fin tolérance proche", "Hors tolérance", "Réalisée", "Annulée"].map(value => <option key={value} value={value}>{statusLabel(value, lang)}</option>)}
        </select>
      </label>
    </div>

    <div className="eng-pmcal-toolbar">
      <div className="eng-pmcal-nav">
        <button type="button" onClick={() => move(-1)} aria-label={text(lang, "Période précédente", "Previous period", "الفترة السابقة")}><ChevronLeft size={16}/></button>
        <button type="button" onClick={() => setAnchor(today)}>{text(lang, "Aujourd'hui", "Today", "اليوم")}</button>
        <button type="button" onClick={() => move(1)} aria-label={text(lang, "Période suivante", "Next period", "الفترة التالية")}><ChevronRight size={16}/></button>
        <strong>{rangeLabel}</strong>
      </div>
      <div className="eng-pmcal-views">
        {(["month", "week", "day", "list"] as ViewMode[]).map(mode => <button type="button" key={mode} className={view === mode ? "is-active" : ""} onClick={() => setView(mode)}>
          {mode === "month" ? text(lang, "Mois", "Month", "شهر") : mode === "week" ? text(lang, "Semaine", "Week", "أسبوع") : mode === "day" ? text(lang, "Jour", "Day", "يوم") : text(lang, "Liste", "List", "قائمة")}
        </button>)}
      </div>
    </div>

    {view === "list" ? <div className="eng-pmcal-list">
      {filtered.length ? [...filtered].sort((a, b) => String(a.date_prevue).localeCompare(String(b.date_prevue))).map(eventCard) :
        <p className="eng-pmcal-empty">{text(lang, "Aucune PM ne correspond aux filtres.", "No PM matches these filters.", "لا توجد خطط مطابقة للتصفية.")}</p>}
    </div> : <div className={`eng-pmcal-grid is-${view}`}>
      {view !== "day" && ["Lun", "Mar", "Mer", "Jeu", "Ven", "Sam", "Dim"].map((day, index) =>
        <div className="eng-pmcal-weekday" key={day}>{lang === "en" ? ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][index] : lang === "ar" ? ["اثن", "ثلا", "أرب", "خمي", "جمع", "سبت", "أحد"][index] : day}</div>
      )}
      {days.map(day => {
        const inMonth = day.slice(0, 7) === anchor.slice(0, 7);
        const events = eventsFor(day);
        return <div key={day} className={["eng-pmcal-day", day === today ? "is-today" : "", view === "month" && !inMonth ? "is-outside" : ""].filter(Boolean).join(" ")}>
          <div className="eng-pmcal-day-head"><b>{view === "day" ? dateLabel(day, lang, { weekday: "long", day: "2-digit", month: "long" }) : String(parseIso(day).getUTCDate())}</b><span>{events.length || ""}</span></div>
          <div className="eng-pmcal-day-events">{events.length ? events.slice(0, view === "month" ? 3 : 20).map(eventCard) : <span className="eng-pmcal-no-event">—</span>}</div>
          {view === "month" && events.length > 3 && <small className="eng-pmcal-more">+{events.length - 3} {text(lang, "autres", "more", "أخرى")}</small>}
        </div>;
      })}
    </div>}

    <div className="eng-pmcal-legend">
      <span className="is-upcoming">{text(lang, "À venir", "Upcoming", "قادمة")}</span>
      <span className="is-window">{text(lang, "Fenêtre de tolérance", "Tolerance window", "فترة السماح")}</span>
      <span className="is-due">{text(lang, "Rappel J-2", "J-2 reminder", "تنبيه قبل يومين")}</span>
      <span className="is-overdue">{text(lang, "Hors tolérance", "Overdue", "خارج فترة السماح")}</span>
      <span className="is-done">{text(lang, "Réalisée", "Completed", "منفذة")}</span>
    </div>
    <p className="eng-pmcal-note"><Clock3 size={14}/> {text(lang, "La fenêtre affichée est calculée à partir de la tolérance enregistrée (date prévue ± tolérance). Le rappel J-2 est calculé avant sa fin. Les règles de campagne U3/1 restent propres au planner concerné.", "The displayed window uses the saved tolerance (planned date ± tolerance). The J-2 reminder is calculated before its end. U3/1 campaign rules remain specific to their planner.", "يتم حساب فترة السماح من التاريخ المخطط ± فترة السماح المسجلة. يتم التنبيه قبل نهايتها بيومين. تبقى قواعد حملات U3/1 خاصة بالمخطط المعني.")}</p>

    <details className="eng-pmcal-history">
      <summary><History size={15}/> {text(lang, "Historique des changements de planning", "Schedule change history", "سجل تغييرات التخطيط")} · {historyRows.length}</summary>
      {historyRows.length ? <div className="eng-pmcal-history-scroll"><table>
        <thead><tr>
          <th>{text(lang, "Date du changement", "Changed at", "تاريخ التغيير")}</th>
          <th>{text(lang, "PM / Équipement", "PM / Equipment", "خطة الصيانة / المعدة")}</th>
          <th>{text(lang, "Ancienne date", "Old date", "التاريخ السابق")}</th>
          <th>{text(lang, "Nouvelle date", "New date", "التاريخ الجديد")}</th>
          <th>{text(lang, "Ancienne tolérance", "Old tolerance", "فترة السماح السابقة")}</th>
          <th>{text(lang, "Nouvelle tolérance", "New tolerance", "فترة السماح الجديدة")}</th>
          <th>{text(lang, "Justification", "Reason", "التبرير")}</th>
          <th>{text(lang, "Utilisateur", "User", "المستخدم")}</th>
        </tr></thead>
        <tbody>{historyRows.map(item => <tr key={item.id}>
          <td>{item.changed_at ? new Date(item.changed_at).toLocaleString(localeFor(lang)) : "—"}</td>
          <td><b>{item.machine_tag}</b><small>PM #{item.pm_id}</small></td>
          <td>{historyValue(item.old_values?.date_prevue, "date_prevue")}</td>
          <td>{historyValue(item.new_values?.date_prevue, "date_prevue")}</td>
          <td>{historyValue(item.old_values?.tolerance_jours, "tolerance_jours")}</td>
          <td>{historyValue(item.new_values?.tolerance_jours, "tolerance_jours")}</td>
          <td>{item.reason || "—"}</td>
          <td>{item.changed_by ? String(item.changed_by).slice(0, 8) : text(lang, "Système", "System", "النظام")}</td>
        </tr>)}</tbody>
      </table></div> : <p className="eng-pmcal-empty">{text(lang, "Aucun changement de planning enregistré.", "No schedule changes recorded.", "لا توجد تغييرات مسجلة في التخطيط.")}</p>}
    </details>
  </section>;
}
