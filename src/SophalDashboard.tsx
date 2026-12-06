import { useEffect, useMemo, useState } from "react";
import { Activity, AlertTriangle, ArrowLeftRight, ArrowRight, BarChart3, Boxes, Building2, CalendarCheck, CalendarClock, ClipboardCheck, ClipboardList, Clock3, FileText, FolderKanban, Gauge, Map as MapIcon, Package, RefreshCw, ScanBarcode, Settings, ShieldCheck, Smartphone, Users, Warehouse, Wrench } from "lucide-react";
import { supabase } from "../integrations/stock-pro/src/lib/supabase";
import { fetchAllRows } from "../integrations/stock-pro/src/lib/fetchAllRows";
import { isClosedGmaoStatus } from "./gmao-domain";
import "./sophal-dashboard.css";

type Row = Record<string, any>;
type Props = { companyId: string; currency?: string; lang?: "fr" | "en" | "ar"; onNavigate: (page: any) => void; visibleModuleIds?: string[] };
const today = () => new Date().toISOString().slice(0, 10);
const isClosed = isClosedGmaoStatus;

export default function SophalDashboard({ companyId, currency = "DZD", lang = "fr", onNavigate, visibleModuleIds }: Props) {
  const [data, setData] = useState({ equipment: [] as Row[], breakdowns: [] as Row[], pm: [] as Row[], requests: [] as Row[], products: [] as Row[], balances: [] as Row[], movements: [] as Row[], requestItems: [] as Row[] });
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [updatedAt, setUpdatedAt] = useState<Date | null>(null);
  const ar = lang === "ar";
  const en = lang === "en";
  const t = (fr: string, english: string, arabic: string) => ar ? arabic : en ? english : fr;

  async function load() {
    setLoading(true); setError("");
    if (!companyId) {
      setData({ equipment: [], breakdowns: [], pm: [], requests: [], products: [], balances: [], movements: [], requestItems: [] });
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
        fetchAllRows(() => supabase!.from("pm_programmees").select("id,machine_tag,date_prevue,statut,frequence,unite").eq("company_id", companyId).order("date_prevue").order("id")),
        fetchAllRows(() => supabase!.from("spare_part_requests").select("id,request_number,status,priority,created_at,required_date").eq("company_id", companyId).order("created_at", { ascending: false }).order("id", { ascending: false })),
        fetchAllRows(() => supabase!.from("products").select("id,name,sku,min_stock,purchase_price,is_active").eq("company_id", companyId).order("id")),
        fetchAllRows(() => supabase!.from("stock_balances").select("product_id,quantity_on_hand").eq("company_id", companyId).order("product_id")),
        fetchAllRows(() => supabase!.from("stock_movements").select("id,occurred_at,movement_type,quantity").eq("company_id", companyId).gte("occurred_at", new Date(new Date().getFullYear(), new Date().getMonth(), 1).toISOString()).order("occurred_at", { ascending: false }).order("id", { ascending: false })),
        fetchAllRows(() => supabase!.from("spare_part_request_items").select("product_id,issued_quantity").eq("company_id", companyId).order("product_id"))
      ]);
      const failure = results.find(x => x.error);
      if (failure?.error) throw failure.error;
      setData({ equipment: results[0].data ?? [], breakdowns: results[1].data ?? [], pm: results[2].data ?? [], requests: results[3].data ?? [], products: results[4].data ?? [], balances: results[5].data ?? [], movements: results[6].data ?? [], requestItems: results[7].data ?? [] });
      setUpdatedAt(new Date());
    } catch (e: any) { setError(e?.message || t("Impossible de charger les indicateurs.", "Unable to load dashboard metrics.", "تعذر تحميل مؤشرات لوحة القيادة.")); }
    finally { setLoading(false); }
  }
  useEffect(() => { void load(); }, [companyId]);

  const metrics = useMemo(() => {
    const openBreakdowns = data.breakdowns.filter(x => !isClosed(x.statut));
    const overduePM = data.pm.filter(x => !isClosed(x.statut) && String(x.date_prevue ?? "") < today());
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
    { title:t("ENGINEERING & MAINTENANCE","ENGINEERING & MAINTENANCE","الهندسة والصيانة"), items:[
      {page:"engDashboard",title:t("Vue générale Engineering","Engineering overview","نظرة عامة للهندسة"),description:t("KPI, fiabilité et priorités de maintenance","KPIs, reliability and maintenance priorities","مؤشرات الأداء والموثوقية وأولويات الصيانة"),icon:Gauge},
      {page:"equipment",title:t("Équipements & QR","Equipment & QR","المعدات ورموز QR"),description:t("Fiches techniques, QR, scan et historique","Technical files, QR, scanning and history","البطاقات التقنية وQR والمسح والسجل"),icon:ScanBarcode},
      {page:"engBreakdowns",title:t("Pannes & ordres de travail","Breakdowns & work orders","الأعطال وأوامر العمل"),description:t("Déclaration, diagnostic et intervention","Reporting, diagnosis and intervention","التصريح والتشخيص والتدخل"),icon:AlertTriangle},
      {page:"engBreakdownList",title:t("Historique des pannes","Breakdown history","سجل الأعطال"),description:t("Recherche, suivi et clôture des WO","Search, tracking and WO closure","البحث والمتابعة وغلق أوامر العمل"),icon:ClipboardList},
      {page:"engPm",title:t("Maintenance préventive","Preventive maintenance","الصيانة الوقائية"),description:t("Planning, tolérances et réalisation PM","Planning, tolerances and PM execution","البرمجة وفترات السماح وتنفيذ الصيانة"),icon:CalendarCheck},
      {page:"engOperating",title:"Operating Time",description:t("Heures de marche, arrêt et disponibilité","Run hours, downtime and availability","ساعات التشغيل والتوقف والتوافر"),icon:Clock3},
      {page:"engParts",title:t("Pièces Engineering","Engineering parts","قطع غيار الهندسة"),description:t("Références et compatibilité machine / pièce","References and machine/part compatibility","المراجع وتوافق المعدة وقطعة الغيار"),icon:Package},
      {page:"engRequests",title:t("Demandes magasin Engineering","Engineering store requests","طلبات مخزن الهندسة"),description:t("Liaison entre panne, WO et demande magasin","Link breakdowns, work orders and store requests","ربط العطل وأمر العمل وطلب المخزن"),icon:Boxes},
      {page:"engSop",title:"SOP",description:t("Procédures, versions et validations","Procedures, versions and approvals","الإجراءات والإصدارات والمصادقات"),icon:FileText},
      {page:"engStats",title:t("Statistiques & fiabilité","Statistics & reliability","الإحصائيات والموثوقية"),description:t("MTBF, MTTR, disponibilité et tendances","MTBF, MTTR, availability and trends","MTBF وMTTR والتوافر والاتجاهات"),icon:BarChart3},
      {page:"engSettings",title:t("Référentiels Engineering","Engineering reference data","المراجع الهندسية"),description:t("Listes de référence et paramètres","Reference lists and settings","قوائم المراجع والإعدادات"),icon:Settings}
    ]},
    { title:t("MAGASIN & STOCK","WAREHOUSE & STOCK","المخزن والمخزون"), items:[
      {page:"spareParts",title:t("Pièces de rechange","Spare parts","قطع الغيار"),description:t("Catalogue technique, stock et seuils","Technical catalogue, stock and thresholds","الفهرس التقني والمخزون والحدود"),icon:Package},
      {page:"categories",title:t("Catégories","Categories","الفئات"),description:t("Classement et familles des pièces","Spare-part classification and families","تصنيف ومجموعات قطع الغيار"),icon:Boxes},
      {page:"requests",title:t("Demandes de pièces","Spare-part requests","طلبات قطع الغيار"),description:t("Validation, réservation et délivrance","Approval, reservation and issue","المصادقة والحجز والصرف"),icon:ClipboardCheck},
      {page:"stock",title:t("Mouvements de stock","Stock movements","حركات المخزون"),description:t("Entrées, sorties et ajustements","Receipts, issues and adjustments","الإدخال والإخراج والتسويات"),icon:Activity},
      {page:"warehouses",title:t("Entrepôts","Warehouses","المخازن"),description:t("Magasins, affectations et accès","Warehouses, assignments and access","المخازن والتعيينات والصلاحيات"),icon:Warehouse},
      {page:"locations",title:t("Emplacements","Storage locations","مواقع التخزين"),description:t("Zones, racks, étagères et bacs","Zones, racks, shelves and bins","المناطق والرفوف والخانات"),icon:MapIcon},
      {page:"warehouseMap",title:t("Cartographie des magasins","Warehouse map","خريطة المخازن"),description:t("Visualisation des espaces de stockage","Visualize warehouse spaces","عرض فضاءات التخزين"),icon:MapIcon},
      {page:"mobileAssistant",title:t("Assistant magasin mobile","Mobile warehouse assistant","مساعد المخزن للهاتف"),description:t("Scan et opérations terrain","Scanning and field operations","المسح والعمليات الميدانية"),icon:Smartphone},
      {page:"transfers",title:t("Transferts","Transfers","التحويلات"),description:t("Transfert entre entrepôts et emplacements","Transfers between warehouses and locations","التحويل بين المخازن والمواقع"),icon:ArrowLeftRight},
      {page:"inventory",title:t("Inventaires","Inventory counts","الجرد"),description:t("Comptage, écarts et validation","Counting, variances and approval","الجرد والفروقات والمصادقة"),icon:ClipboardCheck},
      {page:"reports",title:t("Rapports & analyses","Reports & analytics","التقارير والتحليلات"),description:t("Stock, mouvements et indicateurs","Stock, movements and KPIs","المخزون والحركات والمؤشرات"),icon:BarChart3}
    ]},
    { title:t("PILOTAGE & ADMINISTRATION","MANAGEMENT & ADMINISTRATION","التسيير والإدارة"), items:[
      {page:"projects",title:t("Gestion des projets","Project management","إدارة المشاريع"),description:t("Planning, tâches, risques et jalons","Planning, tasks, risks and milestones","التخطيط والمهام والمخاطر والمراحل"),icon:FolderKanban},
      {page:"users",title:t("Utilisateurs & rôles","Users & roles","المستخدمون والأدوار"),description:t("Comptes, permissions et affectations","Accounts, permissions and assignments","الحسابات والصلاحيات والتعيينات"),icon:Users},
      {page:"organization",title:t("Organisation","Organization","الهيكل التنظيمي"),description:t("Sites, services, unités et départements","Sites, services, units and departments","المواقع والمصالح والوحدات والأقسام"),icon:Building2},
      {page:"controlCenter",title:t("Centre de contrôle","Control center","مركز التحكم"),description:t("Supervision, alertes et état de la plateforme","Supervision, alerts and platform status","المراقبة والتنبيهات وحالة المنصة"),icon:ShieldCheck},
      {page:"settings",title:t("Paramètres","Settings","الإعدادات"),description:t("Identité visuelle, société et notifications","Branding, company and notifications","الهوية البصرية والشركة والإشعارات"),icon:Settings},
      {page:"ownerCenter",title:"Owner Control Center",description:t("Contrôle propriétaire de la plateforme","Platform owner controls","إدارة مالك المنصة"),icon:ShieldCheck}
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
