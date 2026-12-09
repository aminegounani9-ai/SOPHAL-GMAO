import { useEffect, useMemo, useState } from "react";
import { Activity, AlertTriangle, ArrowRight, BarChart3, Boxes, CalendarClock, ClipboardList, Clock3, FolderKanban, Package, RefreshCw, Users, Wrench } from "lucide-react";
import { supabase } from "../integrations/stock-pro/src/lib/supabase";
import { fetchAllRows } from "../integrations/stock-pro/src/lib/fetchAllRows";
import { isClosedGmaoStatus } from "./gmao-domain";
import "./sophal-dashboard.css";

type Row = Record<string, any>;
type Props = { companyId: string; currency?: string; lang?: "fr" | "en" | "ar"; onNavigate: (page: any) => void; visibleModuleIds?: string[] };
const today = () => { const d = new Date(); const local = new Date(d.getTime() - d.getTimezoneOffset() * 60000); return local.toISOString().slice(0, 10); };
const isClosed = isClosedGmaoStatus;

export default function SophalDashboard({ companyId, currency = "DZD", lang = "fr", onNavigate, visibleModuleIds }: Props) {
  const [data, setData] = useState({ equipment: [] as Row[], breakdowns: [] as Row[], pm: [] as Row[], pmRealizedIds: [] as string[], requests: [] as Row[], products: [] as Row[], balances: [] as Row[], movements: [] as Row[], requestItems: [] as Row[] });
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [updatedAt, setUpdatedAt] = useState<Date | null>(null);
  const ar = lang === "ar";
  const en = lang === "en";
  const t = (fr: string, english: string, arabic: string) => ar ? arabic : en ? english : fr;

  async function load() {
    setLoading(true); setError("");
    if (!companyId) {
      setData({ equipment: [], breakdowns: [], pm: [], pmRealizedIds: [], requests: [], products: [], balances: [], movements: [], requestItems: [] });
      setLoading(false);
      return;
    }
    if (!supabase) {
      setError(t("Connexion à la base de données indisponible.", "Database connection is unavailable.", "الاتصال بقاعدة البيانات غير متاح."));
      setLoading(false);
      return;
    }
    try {
      const results = await Promise.all([
        fetchAllRows(() => supabase!.from("org_equipment").select("id,status,is_active").eq("company_id", companyId).order("id")),
        fetchAllRows(() => supabase!.from("pannes").select("id,wo,statut,date_panne,downtime,machine,unite").eq("company_id", companyId).order("date_panne", { ascending: false }).order("id", { ascending: false })),
        fetchAllRows(() => supabase!.from("pm_programmees").select("id,machine_tag,date_prevue,statut,frequence,tolerance_jours,unite").eq("company_id", companyId).order("date_prevue").order("id")),\n        fetchAllRows(() => supabase!.from("pm_realisees").select("id_pm_prog").eq("company_id", companyId).not("id_pm_prog", "is", null).order("id_pm_prog")),
        fetchAllRows(() => supabase!.from("spare_part_requests").select("id,request_number,status,priority,created_at,required_date").eq("company_id", companyId).order("created_at", { ascending: false }).order("id", { ascending: false })),
        fetchAllRows(() => supabase!.from("products").select("id,name,sku,min_stock,purchase_price,is_active").eq("company_id", companyId).order("id")),
        fetchAllRows(() => supabase!.from("stock_balances").select("product_id,quantity_on_hand").eq("company_id", companyId).order("product_id")),
        fetchAllRows(() => supabase!.from("stock_movements").select("id,occurred_at,movement_type,quantity").eq("company_id", companyId).gte("occurred_at", new Date(new Date().getFullYear(), new Date().getMonth(), 1).toISOString()).order("occurred_at", { ascending: false }).order("id", { ascending: false })),
        fetchAllRows(() => supabase!.from("spare_part_request_items").select("product_id,issued_quantity").eq("company_id", companyId).order("product_id"))
      ]);
      const failure = results.find(x => x.error);
      if (failure?.error) throw failure.error;
      setData({ equipment: results[0].data ?? [], breakdowns: results[1].data ?? [], pm: results[2].data ?? [], pmRealizedIds: (results[3].data ?? []).map((x: Row) => String(x.id_pm_prog)), requests: results[4].data ?? [], products: results[5].data ?? [], balances: results[6].data ?? [], movements: results[7].data ?? [], requestItems: results[8].data ?? [] });
      setUpdatedAt(new Date());
    } catch (e: any) { setError(e?.message || t("Impossible de charger les indicateurs.", "Unable to load dashboard metrics.", "تعذر تحميل مؤشرات لوحة القيادة.")); }
    finally { setLoading(false); }
  }
  useEffect(() => { void load(); }, [companyId]);

  const metrics = useMemo(() => {
    const openBreakdowns = data.breakdowns.filter(x => !isClosed(x.statut));
    const realizedPmIds = new Set(data.pmRealizedIds);\n    const overduePM = data.pm.filter(x => {\n      if (isClosed(x.statut) || realizedPmIds.has(String(x.id))) return false;\n      const due = String(x.date_prevue ?? "").slice(0, 10);\n      if (!/^\\d{4}-\\d{2}-\\d{2}$/.test(due)) return false;\n      const tolerance = Math.max(0, Number(x.tolerance_jours) || 0);\n      const deadline = new Date(`${due}T00:00:00`);\n      deadline.setDate(deadline.getDate() + tolerance);\n      const deadlineLocal = new Date(deadline.getTime() - deadline.getTimezoneOffset() * 60000).toISOString().slice(0, 10);\n      return deadlineLocal < today();\n    });
    const pendingRequests = data.requests.filter(x => !isClosed(x.status) && !["rejected", "refused", "cancelled", "annulée", "annulee"].includes(String(x.status ?? "").toLowerCase()));
    const qtyByProduct = new Map<string, number>();
    data.balances.forEach(x => qtyByProduct.set(x.product_id, (qtyByProduct.get(x.product_id) ?? 0) + Number(x.quantity_on_hand || 0)));
    const lowStock = data.products.filter(p => p.is_active && Number(p.min_stock || 0) > 0 && (qtyByProduct.get(p.id) ?? 0) <= Number(p.min_stock));
    const stockValue = data.products.reduce((sum, p) => sum + (qtyByProduct.get(p.id) ?? 0) * Number(p.purchase_price || 0), 0);
    const priceByProduct = new Map(data.products.map(p => [p.id, Number(p.purchase_price || 0)]));
    const maintenanceMaterialCost = data.requestItems.reduce((sum, item) => sum + Number(item.issued_quantity || 0) * (priceByProduct.get(item.product_id) || 0), 0);
    const activeEquipment = data.equipment.filter(x => x.is_active !== false && !["retired", "inactive"].includes(String(x.status ?? "").toLowerCase()));
    return { openBreakdowns, overduePM, pendingRequests, lowStock, stockValue, maintenanceMaterialCost, activeEquipment, movementCount: data.movements.length };
  }, [data]);

  const money = (v: number) => new Intl.NumberFormat(ar ? "ar-DZ" : en ? "en-US" : "fr-DZ", { style: "currency", currency, maximumFractionDigits: 0 }).format(v || 0);
  const number = (v: number) => new Intl.NumberFormat(ar ? "ar-DZ" : en ? "en-US" : "fr-FR").format(v);
  const cards = [
    { label: t("Parc équipements", "Equipment fleet", "حظيرة المعدات"), value: metrics.activeEquipment.length, detail: t("Équipements actifs", "Active equipment", "معدات نشطة"), icon: Wrench, tone: "blue", page: "equipment" },
    { label: t("Pannes ouvertes", "Open breakdowns", "الأعطال المفتوحة"), value: metrics.openBreakdowns.length, detail: t("Ordres de travail à traiter", "Work orders to process", "أوامر عمل للمعالجة"), icon: AlertTriangle, tone: "red", page: "engBreakdowns" },
    { label: t("PM en retard", "Overdue PM", "الصيانة الوقائية المتأخرة"), value: metrics.overduePM.length, detail: t("À planifier / exécuter", "To plan / execute", "للتخطيط والتنفيذ"), icon: CalendarClock, tone: "amber", page: "engPm" },
    { label: t("Demandes magasin", "Store requests", "طلبات المخزن"), value: metrics.pendingRequests.length, detail: t("Demandes non clôturées", "Requests not completed", "طلبات غير مكتملة"), icon: ClipboardList, tone: "violet", page: "requests" },
    { label: t("Articles sous seuil", "Low-stock items", "مواد تحت الحد"), value: metrics.lowStock.length, detail: t("Seuil minimum atteint", "Minimum threshold reached", "بلغت الحد الأدنى"), icon: Package, tone: "amber", page: "spareParts" },
    { label: t("Mouvements ce mois", "Movements this month", "حركات هذا الشهر"), value: metrics.movementCount, detail: t("Entrées, sorties et transferts", "Receipts, issues and transfers", "الاستلام والصرف والتحويل"), icon: Activity, tone: "green", page: "stock" }
  ];
  const canNavigate = (page: string) => !visibleModuleIds || visibleModuleIds.includes(page);
  const visibleCards = cards.filter(card => canNavigate(card.page));
  const moduleGroups = [
    { title:t("ESPACES DE TRAVAIL","WORKSPACES","مساحات العمل"), items:[
      {page:"equipment",title:t("Maintenance & Engineering","Maintenance & Engineering","الصيانة والهندسة"),description:t("Équipements, pannes, ordres de travail, PM et équipes","Equipment, breakdowns, work orders, PM and teams","المعدات والأعطال وأوامر العمل والصيانة الوقائية والفرق"),icon:Wrench},
      {page:"spareParts",title:t("Magasin & stock","Warehouse & stock","المخزن والمخزون"),description:t("Articles, pièces, demandes, mouvements et inventaires","Items, spare parts, requests, movements and stock counts","المواد وقطع الغيار والطلبات والحركات والجرد"),icon:Package},
      {page:"engStats",title:t("Performance & fiabilité","Performance & reliability","الأداء والموثوقية"),description:t("MTBF, MTTR, disponibilité et rapports consolidés","MTBF, MTTR, availability and consolidated reports","MTBF وMTTR والتوافر والتقارير الموحّدة"),icon:BarChart3},
      {page:"projects",title:t("Projets & organisation","Projects & organization","المشاريع والتنظيم"),description:t("Projets, équipes, affectations et responsabilités","Projects, teams, assignments and responsibilities","المشاريع والفرق والتعيينات والمسؤوليات"),icon:FolderKanban},
      {page:"users",title:t("Administration","Administration","الإدارة"),description:t("Utilisateurs, rôles, permissions et paramètres","Users, roles, permissions and settings","المستخدمون والأدوار والصلاحيات والإعدادات"),icon:Users}
    ]}
  ];
  const shortcuts = [
    ["engBreakdowns", t("Déclarer une panne", "Report a breakdown", "تسجيل عطل"), AlertTriangle],
    ["engPm", t("Planifier une PM", "Plan preventive maintenance", "برمجة صيانة وقائية"), CalendarClock],
    ["requests", t("Nouvelle demande magasin", "New store request", "طلب مخزني جديد"), Boxes],
    ["equipment", t("Fiche équipement", "Equipment register", "بطاقة المعدة"), Wrench],
    ["spareParts", t("Catalogue pièces", "Spare-parts catalogue", "فهرس قطع الغيار"), Package]
  ] as const;

  return <div className="sophal-dashboard" dir={ar ? "rtl" : "ltr"}>
    <section className="sd-hero">
      <div className="sd-hero-copy"><span className="sd-eyebrow">SOPHAL GMAO · {t("PILOTAGE INDUSTRIEL", "INDUSTRIAL OPERATIONS", "تسيير العمليات الصناعية")}</span><h1>{t("Vue globale de la maintenance", "Maintenance command center", "مركز قيادة الصيانة")}</h1><p>{t("Une vision unifiée des équipements, interventions, préventif et pièces de rechange.", "One operational view of assets, work orders, preventive maintenance and spare parts.", "رؤية موحدة للمعدات وأوامر العمل والصيانة الوقائية وقطع الغيار.")}</p></div>
      <div className="sd-hero-side"><span className="sd-live"><i/>{t("Plateforme opérationnelle", "Operational platform", "المنصة التشغيلية")}</span><button onClick={() => void load()} disabled={loading}><RefreshCw size={15}/>{t("Actualiser", "Refresh", "تحديث")}</button></div>
    </section>
    {error && <div className="sd-error">{error}</div>}
    <div className="sd-section-head"><div><span className="sd-eyebrow">{t("INDICATEURS CLÉS", "KEY PERFORMANCE INDICATORS", "المؤشرات الرئيسية")}</span><h2>{t("État de l'exploitation", "Operational status", "حالة التشغيل")}</h2></div><small>{updatedAt ? t("Mis à jour à ", "Updated at ", "آخر تحديث ") + updatedAt.toLocaleTimeString(ar ? "ar-DZ" : en ? "en-US" : "fr-FR", { hour: "2-digit", minute: "2-digit" }) : t("Données en cours de lecture", "Reading data", "جاري قراءة البيانات")}</small></div>
    <section className="sd-kpis">{visibleCards.map(card => { const Icon = card.icon; return <button className="sd-kpi" key={card.label} onClick={() => onNavigate(card.page)}><span className={"sd-kpi-icon " + card.tone}><Icon size={19}/></span><span className="sd-kpi-label">{card.label}</span><strong>{loading ? "—" : number(card.value)}</strong><small>{card.detail}</small><ArrowRight className="sd-kpi-arrow" size={16}/></button>; })}</section>
    <section className="sd-lower">
      <article className="sd-panel"><div className="sd-panel-head"><div><span className="sd-eyebrow">{t("MAINTENANCE", "MAINTENANCE", "الصيانة")}</span><h3>{t("Priorités du jour", "Today's priorities", "أولويات اليوم")}</h3></div><Clock3 size={20}/></div>
        {canNavigate("engBreakdowns") && <button className="sd-priority" onClick={() => onNavigate("engBreakdowns")}><span className="sd-priority-icon red"><AlertTriangle size={17}/></span><span><b>{t("Pannes à traiter", "Breakdowns to process", "الأعطال المطلوب معالجتها")}</b><small>{t("Suivre les WO ouverts et leurs délais", "Track open work orders and due dates", "متابعة أوامر العمل المفتوحة وآجالها")}</small></span><strong>{loading ? "—" : metrics.openBreakdowns.length}</strong></button>}
        {canNavigate("engPm") && <button className="sd-priority" onClick={() => onNavigate("engPm")}><span className="sd-priority-icon amber"><CalendarClock size={17}/></span><span><b>{t("Préventif en retard", "Overdue preventive tasks", "المهام الوقائية المتأخرة")}</b><small>{t("Respect du planning et des tolérances", "Schedule and tolerance compliance", "احترام التخطيط وفترات السماح")}</small></span><strong>{loading ? "—" : metrics.overduePM.length}</strong></button>}
        {canNavigate("requests") && <button className="sd-priority" onClick={() => onNavigate("requests")}><span className="sd-priority-icon violet"><Boxes size={17}/></span><span><b>{t("Demandes de pièces en attente", "Pending spare-part requests", "طلبات قطع الغيار قيد الانتظار")}</b><small>{t("Validation, réservation et délivrance magasin", "Approval, reservation and warehouse issue", "المصادقة والحجز والصرف من المخزن")}</small></span><strong>{loading ? "—" : metrics.pendingRequests.length}</strong></button>}
      </article>
      {(canNavigate("spareParts") || canNavigate("stock") || canNavigate("reports")) && <article className="sd-panel"><div className="sd-panel-head"><div><span className="sd-eyebrow">{t("MAGASIN & FIABILITÉ", "WAREHOUSE & RELIABILITY", "المخزن والموثوقية")}</span><h3>{t("Vue stock", "Stock overview", "نظرة على المخزون")}</h3></div><Boxes size={20}/></div>
        <div className="sd-stock-value"><span>{t("Valeur estimée du stock", "Estimated stock value", "القيمة التقديرية للمخزون")}</span><strong>{loading ? "—" : money(metrics.stockValue)}</strong></div>
        <div className="sd-stock-row"><span>{t("Articles sous le seuil minimum", "Items below minimum stock", "مواد تحت الحد الأدنى")}</span><b>{loading ? "—" : number(metrics.lowStock.length)}</b></div>
        <div className="sd-stock-row"><span>{t("Mouvements enregistrés ce mois", "Movements recorded this month", "الحركات المسجلة هذا الشهر")}</span><b>{loading ? "—" : number(metrics.movementCount)}</b></div>
        <div className="sd-stock-row"><span>{t("Coût estimé des pièces délivrées pour maintenance", "Estimated issued-parts maintenance cost", "التكلفة التقديرية لقطع الغيار المصروفة للصيانة")}</span><b>{loading ? "—" : money(metrics.maintenanceMaterialCost)}</b></div>
        {canNavigate("spareParts") && <button className="sd-link" onClick={() => onNavigate("spareParts")}>{t("Ouvrir le catalogue pièces", "Open spare-parts catalogue", "فتح فهرس قطع الغيار")} <ArrowRight size={15}/></button>}
      </article>}
    </section>
    <section className="sd-shortcuts"><div className="sd-section-head"><div><span className="sd-eyebrow">{t("ACCÈS RAPIDE", "QUICK ACCESS", "وصول سريع")}</span><h2>{t("Actions fréquentes", "Frequent actions", "العمليات المتكررة")}</h2></div></div><div className="sd-shortcut-grid">{shortcuts.filter(([page])=>canNavigate(page)).map(([page,label,Icon])=><button key={page} onClick={() => onNavigate(page)}><Icon size={18}/><span>{label}</span><ArrowRight size={14}/></button>)}</div></section>
    <section className="sd-module-directory">
      <div className="sd-section-head"><div><span className="sd-eyebrow">{t("CENTRE DES MODULES","MODULE DIRECTORY","دليل الوحدات")}</span><h2>{t("Tous les modules SOPHAL GMAO","All SOPHAL GMAO modules","كل وحدات SOPHAL GMAO")}</h2></div><small>{t("Accès selon vos autorisations","Access depends on your permissions","الوصول حسب صلاحياتك")}</small></div>
      {moduleGroups.map(group=>{const items=group.items.filter(item=>!visibleModuleIds||visibleModuleIds.includes(item.page));if(!items.length)return null;return <div className="sd-module-group" key={group.title}><h3>{group.title}</h3><div className="sd-module-grid">{items.map(item=>{const Icon=item.icon;return <button className="sd-module-card" key={item.page} onClick={()=>onNavigate(item.page)}><span className="sd-module-icon"><Icon size={17}/></span><span className="sd-module-copy"><b>{item.title}</b><small>{item.description}</small></span><ArrowRight size={14} className="sd-module-arrow"/></button>;})}</div></div>;})}
    </section>
  </div>;
}
