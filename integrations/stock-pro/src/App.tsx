import { lazy, Suspense, useCallback, useEffect, useMemo, useState, useRef } from "react";
import ModalPortal from "./ModalPortal";
import type { FormEvent } from "react";
import {
  Activity, AlertTriangle, Bell, Boxes, Building2, CheckCheck, ChevronDown, CircleHelp, FileSpreadsheet, Download, FolderKanban, Map as MapIcon, Gauge,
  LayoutDashboard, LogOut, Package, Plus, Search, Settings,
  Users, Warehouse, Smartphone, X, Languages, ShieldCheck, ArrowLeftRight, ClipboardCheck, BarChart3, ScanBarcode, Wrench, Trash2, Menu, Moon, Sun, PlayCircle
} from "lucide-react";
import ModuleErrorBoundary from "./ModuleErrorBoundary";
import { isSupabaseConfigured, supabase } from "./lib/supabase";
import { fetchAllRows } from "./lib/fetchAllRows";
import { resolveAssignedContext, applyAssignedScopeFilter } from "./lib/assignmentScope";
import { ENGINEERING_MODULE_KEYS } from "./lib/moduleRegistry";
import { reportPlatformError } from "./lib/platformTelemetry";
import type { Company, Product } from "./lib/supabase";
const EngineeringApp = lazy(() => import("../../../src/EngineeringApp"));
const SophalDashboard = lazy(() => import("../../../src/SophalDashboard"));

const SOPHAL_COMPANY_ID = "496c6d2b-df22-4859-af96-48196b0a39c3";
type Page = "engDashboard" | "engSettings" | "engPeople" | "engBreakdownList" | "engStats" | "engBreakdowns" | "engPm" | "engOperating" | "engParts" | "engRequests" | "engSop" | "dashboard" | "projects" | "requests" | "categories" | "stock" | "warehouses" | "transfers" | "inventory" | "locations" | "spareParts" | "reports" | "users" | "settings" | "organization" | "equipment" | "warehouseMap" | "mobileAssistant" | "controlCenter" | "ownerCenter";
type Lang = "fr" | "en" | "ar";
const tr=(lang:Lang,fr:string,en:string,ar:string)=>lang==="ar"?ar:lang==="en"?en:fr;
type Notice = { type: "success" | "error"; text: string } | null;
type AppNotification = { id:string; recipient_user_id:string; title:string; message:string; notification_type:string; entity_type:string|null; entity_id:string|null; is_read:boolean; created_at:string };

const copy = {
  fr: {
    engDashboard:"Vue GMAO & maintenance", engEquipment:"Engineering · Parc machines", engSettings:"Référentiels GMAO", engPeople:"Personnel & compétences", engBreakdownList:"Historique des interventions", engStats:"Fiabilité & indicateurs", engBreakdowns:"Pannes & ordres de travail", engPm:"Maintenance préventive", engOperating:"Temps de fonctionnement", engParts:"Pièces techniques", engRequests:"Demandes de pièces", engSop:"Procédures & SOP", dashboard:"Tableau de bord", mobileAssistant:"Assistant GMAO mobile", projects:"Gestion des projets", requests:"Demande de pièces", organization:"Organisation & affectations", locations:"Emplacements de stockage", warehouseMap:"Cartographie des magasins", controlCenter:"Centre de contrôle", ownerCenter:"Owner Control Center",  spareParts:"Pièces de rechange", equipment:"Équipements", products:"Articles", categories:"Catégories", stock:"Mouvements de stock", warehouses:"Entrepôts", transfers:"Transferts", inventory:"Inventaires",   reports:"Rapports", users:"Utilisateurs & personnel", settings:"Paramètres",
    
    search:"Rechercher un article, un code...", welcome:"Vue d'ensemble", subtitle:"Suivez votre activité et votre stock en temps réel.",
    items:"Articles actifs",  warehousesCount:"Entrepôts", movements:"Mouvements", movementSearch:"Rechercher une opération...", exportMovements:"Exporter CSV",
    recent:"Articles récemment ajoutés", all:"Voir tout", addProduct:"Nouvel article", sku:"Référence / SKU",
    name:"Nom de l'article", barcode:"Code-barres", unit:"Unité", purchasePrice:"Prix d'achat",
    minStock:"Stock minimum", category:"Catégorie", save:"Enregistrer",
    cancel:"Annuler", noProducts:"Aucun article pour le moment", noProductsHint:"Ajoutez votre premier article pour commencer à gérer votre stock.",
    login:"Connexion", signup:"Créer un compte", email:"Adresse e-mail", password:"Mot de passe",
    authSubtitle:"Connectez-vous à SOPHAL GMAO.", noAccount:"Pas encore de compte ?", haveAccount:"Vous avez déjà un compte ?",
    logout:"Déconnexion", configError:"Configurez les variables Supabase dans .env.local pour démarrer.",
    loading:"Chargement...", noCompany:"Compte SOPHAL non activé. Contactez l’administrateur.",
    addWarehouse:"Ajouter un entrepôt", warehouseName:"Nom de l'entrepôt", warehouseCode:"Code",
     phone:"Téléphone",
     empty:"Aucune donnée à afficher",
    moduleSoon:"Ce module sera activé dans la prochaine étape.", lowStock:"Stock à surveiller",
    quantity:"Quantité", movementType:"Type de mouvement", opening:"Stock initial", adjustmentIn:"Entrée / Ajustement",
    adjustmentOut:"Sortie / Ajustement", warehouse:"Entrepôt", note:"Note", addMovement:"Ajouter un mouvement",
    currentStock:"Stock disponible", productSaved:"Article enregistré",
    invalid:"Veuillez vérifier les champs obligatoires.", language:"Langue", profile:"Mon espace",
    actions:"Actions",archived:"Archivé",reactivate:"Réactiver",activeStatus:"Actif",records:"enregistrement(s)",scanEyebrow:"SCAN QR / CODE-BARRES",scanTitle:"Scanner un équipement ou un article",cameraUnavailable:"Caméra indisponible. Ouvrez le site en HTTPS et autorisez la caméra.",allowCamera:"Autorisez l’accès à la caméra pour ce site.",noCamera:"Aucune caméra détectée sur cet appareil.",scannerHint:"Placez le QR de l’équipement ou le code-barres de l’article devant la caméra arrière.",enterCode:"Ou saisir le code / tag équipement",tagPlaceholder:"Tag équipement, QR ou code-barres",openSearch:"Ouvrir / rechercher",close:"Fermer",dateLabel:"Date",statusLabel:"Statut",totalLabel:"Total",documentLabel:"Document",invoiceNumber:"N° facture",purchaseNumber:"N° commande",newPurchase:"Nouvel achat",newSale:"Nouvelle vente",purchaseReceipt:"réception automatique en stock",automaticIssue:"sortie de stock automatique",printInvoice:"Imprimer la facture",printOrder:"Imprimer le bon",newRecord:"NOUVEL ENREGISTREMENT",description:"Description",piece:"Pièce",kg:"Kg",gram:"g",liter:"Litre",meter:"Mètre",carton:"Carton",maxStock:"Stock maximum",reorderQty:"Quantité de réapprovisionnement",leadTime:"Délai d’approvisionnement (jours)",weight:"Poids",volume:"Volume",trackSerials:"Suivi des numéros de série",allCategories:"Toutes les catégories",edit:"Modifier",delete:"Supprimer",print:"Imprimer",purchaseOrder:"Nouvelle commande d’achat (CA)",margin:"Marge théorique", purchaseOrders:"Commandes d'achat", invoices:"Factures de vente",
  },
  en: {
    engDashboard:"GMAO & maintenance overview", engEquipment:"Engineering · Machine register", engSettings:"GMAO reference data", engPeople:"Personnel & skills", engBreakdownList:"Intervention history", engStats:"Reliability & KPIs", engBreakdowns:"Breakdowns & work orders", engPm:"Preventive maintenance", engOperating:"Operating time", engParts:"Technical spare parts", engRequests:"Spare-part requests", engSop:"Procedures & SOP", dashboard:"Dashboard", mobileAssistant:"Mobile GMAO Assistant", projects:"Project management", requests:"Spare-part requests", organization:"Organization & assignments", locations:"Storage locations", warehouseMap:"Warehouse mapping", controlCenter:"Control Center", ownerCenter:"Owner Control Center",  spareParts:"Spare parts", equipment:"Equipment", products:"Products", categories:"Categories", stock:"Stock movements", warehouses:"Warehouses", transfers:"Transfers", inventory:"Stock counts",   reports:"Reports", users:"Users & Personnel", settings:"Settings", 
     search:"Search products or SKU...", welcome:"Overview",
    subtitle:"Monitor your business and stock in real time.", items:"Active products", 
    warehousesCount:"Warehouses", movements:"Movements", movementSearch:"Search movements...", exportMovements:"Export CSV", recent:"Recently added products", all:"View all",
    addProduct:"New product", sku:"SKU / Reference", name:"Product name", barcode:"Barcode", unit:"Unit",
    purchasePrice:"Purchase price", minStock:"Minimum stock", category:"Category",
    save:"Save", cancel:"Cancel", noProducts:"No products yet", noProductsHint:"Add your first product to start managing stock.",
    login:"Sign in", signup:"Create account", email:"Email address", password:"Password", authSubtitle:"Sign in to SOPHAL GMAO.",
    noAccount:"Don't have an account?", haveAccount:"Already have an account?", logout:"Sign out",
    configError:"Configure Supabase variables in .env.local to get started.", loading:"Loading...",
    noCompany:"Your SOPHAL account is not active. Contact the administrator.", addWarehouse:"Add warehouse",
    warehouseName:"Warehouse name", warehouseCode:"Code", 
    phone:"Phone",  empty:"Nothing to display",
    moduleSoon:"This module will be enabled in the next stage.", lowStock:"Low stock alerts", quantity:"Quantity",
    movementType:"Movement type", opening:"Opening stock", adjustmentIn:"Stock in", adjustmentOut:"Stock out",
    warehouse:"Warehouse", note:"Note", addMovement:"Add movement", currentStock:"Available stock",
    productSaved:"Product saved", invalid:"Please check required fields.",
    language:"Language", profile:"My workspace", actions:"Actions",archived:"Archived",reactivate:"Reactivate",activeStatus:"Active",records:"record(s)",scanEyebrow:"QR / BARCODE SCAN",scanTitle:"Scan equipment or an item",cameraUnavailable:"Camera unavailable. Open the site over HTTPS and allow camera access.",allowCamera:"Allow camera access for this site.",noCamera:"No camera detected on this device.",scannerHint:"Place the equipment QR code or item barcode in front of the rear camera.",enterCode:"Or enter an equipment code / tag",tagPlaceholder:"Equipment tag, QR or barcode",openSearch:"Open / search",close:"Close", dateLabel:"Date",statusLabel:"Status",totalLabel:"Total",documentLabel:"Document",invoiceNumber:"Invoice no.",purchaseNumber:"Purchase order no.",newPurchase:"New purchase",newSale:"New sale",purchaseReceipt:"automatic stock receipt",automaticIssue:"automatic stock issue",printInvoice:"Print invoice",printOrder:"Print order",newRecord:"NEW RECORD",description:"Description",piece:"Piece",kg:"Kg",gram:"g",liter:"Litre",meter:"Meter",carton:"Carton",maxStock:"Maximum stock",reorderQty:"Reorder quantity",leadTime:"Lead time (days)",weight:"Weight",volume:"Volume",trackSerials:"Track serial numbers",allCategories:"All categories",edit:"Edit",delete:"Delete",print:"Print",purchaseOrder:"New purchase order",margin:"Estimated margin", purchaseOrders:"Purchase orders", invoices:"Sales invoices",
  },
  ar: {
    engDashboard:"نظرة عامة على الصيانة", engEquipment:"الهندسة · سجل المعدات", engSettings:"مرجعيات نظام GMAO", engPeople:"الموظفون والكفاءات", engBreakdownList:"سجل التدخلات", engStats:"الموثوقية والمؤشرات", engBreakdowns:"الأعطال وأوامر العمل", engPm:"الصيانة الوقائية", engOperating:"وقت التشغيل والتوقف", engParts:"القطع التقنية", engRequests:"طلبات قطع الغيار", engSop:"الإجراءات وتعليمات SOP", dashboard:"لوحة التحكم", mobileAssistant:"مساعد GMAO للهاتف", projects:"إدارة المشاريع", requests:"طلبات قطع الغيار", organization:"الهيكل التنظيمي والتعيينات", locations:"مواقع التخزين", warehouseMap:"خريطة المخازن", controlCenter:"مركز التحكم", ownerCenter:"مركز مالك المنصة",  spareParts:"قطع الغيار", equipment:"المعدات", products:"المنتجات", categories:"الفئات", stock:"حركات المخزون", warehouses:"المخازن", transfers:"التحويلات", inventory:"الجرد",   reports:"التقارير", users:"المستخدمون والموظفون", settings:"الإعدادات", 
     search:"ابحث عن منتج أو مرجع...",
    welcome:"نظرة عامة", subtitle:"تابع نشاطك ومخزونك في الوقت الفعلي.", items:"المنتجات النشطة",
     warehousesCount:"المخازن", movements:"الحركات", movementSearch:"ابحث في الحركات...", exportMovements:"تصدير CSV", recent:"آخر المنتجات المضافة",
    all:"عرض الكل", addProduct:"إضافة منتج", sku:"المرجع / SKU", name:"اسم المنتج", barcode:"الباركود",
    unit:"الوحدة", purchasePrice:"سعر الشراء", minStock:"الحد الأدنى للمخزون",
    category:"الفئة", save:"حفظ", cancel:"إلغاء", noProducts:"لا توجد منتجات حاليا",
    noProductsHint:"أضف أول منتج للبدء في إدارة المخزون.", login:"تسجيل الدخول", signup:"إنشاء حساب",
    email:"البريد الإلكتروني", password:"كلمة المرور", authSubtitle:"سجل الدخول إلى SOPHAL GMAO.",
    noAccount:"ليس لديك حساب؟", haveAccount:"لديك حساب بالفعل؟", logout:"تسجيل الخروج",
    configError:"قم بإعداد متغيرات Supabase في ملف .env.local للبدء.", loading:"جار التحميل...",
    noCompany:"حسابك في SOPHAL غير مفعّل. اتصل بالمسؤول.", addWarehouse:"إضافة مخزن",
    warehouseName:"اسم المخزن", warehouseCode:"الرمز", 
    phone:"الهاتف",  empty:"لا توجد بيانات للعرض",
    moduleSoon:"سيتم تفعيل هذه الوحدة في المرحلة القادمة.", lowStock:"تنبيهات المخزون المنخفض",
    quantity:"الكمية", movementType:"نوع الحركة", opening:"رصيد افتتاحي", adjustmentIn:"إدخال مخزون",
    adjustmentOut:"إخراج مخزون", warehouse:"المخزن", note:"ملاحظة", addMovement:"إضافة حركة",
    currentStock:"المخزون المتاح", productSaved:"تم حفظ المنتج",
    invalid:"يرجى التحقق من الحقول المطلوبة.", language:"اللغة", profile:"مساحة العمل",
    actions:"الإجراءات",archived:"مؤرشف",reactivate:"إعادة التفعيل",activeStatus:"نشط",records:"سجل",scanEyebrow:"مسح QR / الباركود",scanTitle:"مسح معدة أو منتج",cameraUnavailable:"الكاميرا غير متاحة. افتح الموقع عبر HTTPS واسمح باستخدام الكاميرا.",allowCamera:"اسمح بالوصول إلى الكاميرا لهذا الموقع.",noCamera:"لم يتم العثور على كاميرا في هذا الجهاز.",scannerHint:"ضع رمز QR للمعدة أو الباركود أمام الكاميرا الخلفية.",enterCode:"أو أدخل رمز / معرف المعدة",tagPlaceholder:"معرف المعدة أو QR أو الباركود",openSearch:"فتح / بحث",close:"إغلاق",dateLabel:"التاريخ",statusLabel:"الحالة",totalLabel:"الإجمالي",documentLabel:"الوثيقة",invoiceNumber:"رقم الفاتورة",purchaseNumber:"رقم الطلب",newPurchase:"شراء جديد",newSale:"عملية بيع جديدة",purchaseReceipt:"استلام تلقائي في المخزون",automaticIssue:"صرف تلقائي من المخزون",printInvoice:"طباعة الفاتورة",printOrder:"طباعة الطلب",newRecord:"تسجيل جديد",description:"الوصف",piece:"قطعة",kg:"كغ",gram:"غ",liter:"لتر",meter:"متر",carton:"صندوق",maxStock:"الحد الأقصى للمخزون",reorderQty:"كمية إعادة الطلب",leadTime:"مهلة التوريد (أيام)",weight:"الوزن",volume:"الحجم",trackSerials:"تتبع الأرقام التسلسلية",allCategories:"كل الفئات",edit:"تعديل",delete:"حذف",print:"طباعة",purchaseOrder:"طلب شراء جديد",margin:"الهامش التقديري", purchaseOrders:"طلبات الشراء", invoices:"فواتير البيع",
  }
} as const;
type Labels = { [K in keyof typeof copy.fr]: string };
// Load large business modules only when the user opens them.
const StockOperations = lazy(() => import("./StockOperations"));
const MobileWarehouseAssistant = lazy(() => import("./MobileWarehouseAssistant"));
const ProjectManagement = lazy(() => import("./ProjectManagement"));
const SpareParts = lazy(() => import("./SpareParts"));
const EquipmentManagement = lazy(() => import("./EquipmentManagement"));
const OrganizationManagement = lazy(() => import("./OrganizationManagement"));
const ImportExportCenter = lazy(() => import("./ImportExportCenter"));
const UserManagement = lazy(() => import("./UserManagement"));
const PersonnelCompetencies = lazy(() => import("./PersonnelCompetencies"));
const ProfessionalModuleReport = lazy(() => import("./ProfessionalModuleReport"));
const WarehouseMap = lazy(() => import("./WarehouseMap"));
const ControlCenter = lazy(() => import("./ControlCenter"));
const OwnerControlCenter = lazy(() => import("./OwnerControlCenter"));
const StockAIAssistant = lazy(() => import("./StockAIAssistant"));
const ModuleLoading = () => <div className="panel module-loading" role="status">Chargement du module…</div>;


const nav: { id: Page; icon: typeof LayoutDashboard; group: string }[] = [
  { id:"dashboard", icon:LayoutDashboard, group:"overview" },
  { id:"projects", icon:FolderKanban, group:"overview" },
  { id:"equipment", icon:ScanBarcode, group:"maintenance" },
  { id:"engBreakdowns", icon:Activity, group:"maintenance" },
  { id:"engBreakdownList", icon:ClipboardCheck, group:"maintenance" },
  { id:"engPm", icon:ClipboardCheck, group:"maintenance" },
  { id:"engOperating", icon:Gauge, group:"maintenance" },

  { id:"engSop", icon:ShieldCheck, group:"maintenance" },
  { id:"spareParts", icon:Package, group:"warehouse" },
  { id:"categories", icon:Boxes, group:"warehouse" },
  { id:"requests", icon:ClipboardCheck, group:"warehouse" },
  { id:"stock", icon:Activity, group:"warehouse" },
  { id:"warehouses", icon:Warehouse, group:"warehouse" },
  { id:"locations", icon:MapIcon, group:"warehouse" },
  { id:"warehouseMap", icon:MapIcon, group:"warehouse" },
  { id:"mobileAssistant", icon:Smartphone, group:"overview" },
  { id:"transfers", icon:ArrowLeftRight, group:"warehouse" },
  { id:"inventory", icon:ClipboardCheck, group:"warehouse" },
  { id:"engStats", icon:BarChart3, group:"performance" },
  { id:"reports", icon:FileSpreadsheet, group:"performance" },
  { id:"controlCenter", icon:Gauge, group:"performance" },
  { id:"engSettings", icon:Settings, group:"administration" },
  { id:"users", icon:Users, group:"administration" },
  { id:"settings", icon:Settings, group:"administration" },
  { id:"ownerCenter", icon:ShieldCheck, group:"administration" }
];


export default function App() {
  const [session, setSession] = useState<any>(null);
  const [page, setPage] = useState<Page>(() => new URLSearchParams(window.location.search).get("equipment") ? "equipment" : "dashboard");
  const [expandedNavGroups, setExpandedNavGroups] = useState<Set<string>>(() => new Set(["overview","maintenance"]));
  const [mobileNavOpen, setMobileNavOpen] = useState(false);
  const [brandLogo,setBrandLogo]=useState<string>("");
  useEffect(()=>{for(const [rel,type] of [["icon","image/svg+xml"],["apple-touch-icon","image/svg+xml"]] as const){let link=document.querySelector("link[rel="+JSON.stringify(rel)+"]") as HTMLLinkElement|null;if(!link){link=document.createElement("link");link.rel=rel;document.head.appendChild(link);}if(rel==="icon")link.type=type;link.href="/stock-pro/pwa-icon.svg?v=5";}},[]);
  useEffect(()=>{
    if(!mobileNavOpen)return;
    const previous=document.body.style.overflow;
    const drawer=document.querySelector<HTMLElement>(".sidebar.mobile-nav-open");
    const trigger=document.querySelector<HTMLButtonElement>(".mobile-nav-trigger");
    document.body.style.overflow="hidden";
    const getFocusable=()=>drawer?Array.from(drawer.querySelectorAll<HTMLElement>('a[href],button:not([disabled]),input:not([disabled]),select:not([disabled]),textarea:not([disabled]),[tabindex]:not([tabindex="-1"])')).filter(element=>element.getClientRects().length>0):[];
    getFocusable()[0]?.focus();
    const onKeyDown=(event:KeyboardEvent)=>{
      if(event.key==="Escape"){event.preventDefault();setMobileNavOpen(false);return;}
      if(event.key!=="Tab")return;
      const focusable=getFocusable();
      if(!focusable.length){event.preventDefault();return;}
      const first=focusable[0],last=focusable[focusable.length-1];
      if(event.shiftKey&&document.activeElement===first){event.preventDefault();last.focus();}
      else if(!event.shiftKey&&document.activeElement===last){event.preventDefault();first.focus();}
    };
    window.addEventListener("keydown",onKeyDown);
    return()=>{document.body.style.overflow=previous;window.removeEventListener("keydown",onKeyDown);trigger?.focus()};
  },[mobileNavOpen]);
  const [isMobileViewport,setIsMobileViewport]=useState(()=>typeof window!=="undefined"&&window.matchMedia("(max-width: 760px)").matches);
  useEffect(()=>{const media=window.matchMedia("(max-width: 760px)");const update=()=>setIsMobileViewport(media.matches);update();media.addEventListener?.("change",update);return()=>media.removeEventListener?.("change",update);},[]);

  const [equipmentSeed,setEquipmentSeed] = useState<string|null>(() => new URLSearchParams(window.location.search).get("equipment"));
  const [requestEquipmentId,setRequestEquipmentId]=useState<string|null>(null);
  const [breakdownEquipmentId,setBreakdownEquipmentId]=useState<string|null>(null);
  const [lang, setLang] = useState<Lang>(() => { const saved=localStorage.getItem("gsp_lang"); return saved==="en"||saved==="ar"||saved==="fr"?saved:"fr"; });
  const [theme, setTheme] = useState<"light"|"dark">(() => localStorage.getItem("sophal_theme")==="dark"?"dark":"light");
  useEffect(()=>{localStorage.setItem("sophal_theme",theme);document.documentElement.dataset.theme=theme;document.documentElement.style.colorScheme=theme;},[theme]);
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState<Notice>(null);
  const [notifications,setNotifications]=useState<AppNotification[]>([]);
  const [notificationToast,setNotificationToast]=useState<AppNotification|null>(null);
  const notificationToastTimerRef=useRef<number|null>(null);
  const [notificationsOpen,setNotificationsOpen]=useState(false);
  const [notificationsMinimized,setNotificationsMinimized]=useState(false);
  const [soundEnabled,setSoundEnabled]=useState(()=>localStorage.getItem("gsp_notification_sound")!=="off");
  const [desktopNotificationsEnabled,setDesktopNotificationsEnabled]=useState(()=>localStorage.getItem("gsp_desktop_notifications")!=="off");
  const [pushEnabled,setPushEnabled]=useState(false);
  const [pushBusy,setPushBusy]=useState(false);
  const seenNotificationIdsRef=useRef<Set<string>|null>(null);
  const [authMode, setAuthMode] = useState<"login"|"signup">("login");
  const [email, setEmail] = useState("");
  const [usernameSuggestions, setUsernameSuggestions] = useState<string[]>([]);
  const [usernameSuggestionsOpen, setUsernameSuggestionsOpen] = useState(false);
  const usernameSuggestTimer = useRef<ReturnType<typeof setTimeout> | null>(null);
  const usernameSuggestRequest = useRef(0);
  const [password, setPassword] = useState("");
  const [recoveryMode, setRecoveryMode] = useState(false);
  const [newPassword, setNewPassword] = useState("");
  const [accessPending, setAccessPending] = useState(false);
  const [company, setCompany] = useState<Company|null>(null);
  useEffect(()=>{if(!company)return;setBrandLogo(company.brand_logo_url||"");},[company?.id,company?.brand_logo_url]);
  const [settingsForm,setSettingsForm] = useState<Record<string,string>>({});
  const [brandLogoFile,setBrandLogoFile] = useState<File|null>(null);
  const [products, setProducts] = useState<Product[]>([]);
  const [categories, setCategories] = useState<any[]>([]);
  const [warehouses, setWarehouses] = useState<any[]>([]);
  const [orgSites,setOrgSites]=useState<any[]>([]);
  const [orgUnits,setOrgUnits]=useState<any[]>([]);
  const [orgServices,setOrgServices]=useState<any[]>([]);
  const [orgEquipment,setOrgEquipment]=useState<any[]>([]);
  const [modulePermissions,setModulePermissions]=useState<Record<string,any>>({});
  const [hasProjectAccess,setHasProjectAccess]=useState(false);
  const [movements, setMovements] = useState<any[]>([]);
  const [members, setMembers] = useState<any[]>([]);
  const [onlineTeamUsers,setOnlineTeamUsers]=useState<Record<string,{name:string;since:string}>>({});
  const [myScopeAssignments,setMyScopeAssignments]=useState<any[]>([]);
  const [currentRole, setCurrentRole] = useState("viewer");
  useEffect(()=>{
    if(!supabase||!session?.user?.id||!company?.id){setOnlineTeamUsers({});return;}
    const client=supabase;
    const channel=client.channel("team-presence:"+company.id);
    channel.on("presence",{event:"sync"},()=>{
      const state=channel.presenceState<any>();
      const next:Record<string,{name:string;since:string}>={};
      for(const entries of Object.values(state)){
        for(const entry of (entries as any[])){
          if(entry?.user_id)next[entry.user_id]={name:entry.full_name||"Utilisateur",since:entry.online_at||new Date().toISOString()};
        }
      }
      setOnlineTeamUsers(next);
    });
    channel.subscribe(async status=>{
      if(status==="SUBSCRIBED"){
        await channel.track({
          user_id:session.user.id,
          full_name:session.user.user_metadata?.full_name||session.user.email||"Utilisateur",
          online_at:new Date().toISOString()
        });
      }
    });
    return()=>{setOnlineTeamUsers({});void client.removeChannel(channel);};
  },[session?.user?.id,session?.user?.email,company?.id]);

  const [isAdmin, setIsAdmin] = useState(false);
  const [inviteFlow] = useState(() => new URLSearchParams(window.location.search).get("invite") === "1");
  const [search, setSearch] = useState("");
  const [spareFocusId,setSpareFocusId]=useState<string|null>(null);
  useEffect(()=>{
    const onGlobalSearchShortcut=(event:KeyboardEvent)=>{
      if(!(event.metaKey||event.ctrlKey)||event.key.toLowerCase()!=="k")return;
      const target=event.target as HTMLElement|null;
      if(target?.isContentEditable||/^(INPUT|TEXTAREA|SELECT)$/.test(target?.tagName||""))return;
      const input=document.querySelector<HTMLInputElement>(".global-search input");
      if(!input)return;
      event.preventDefault();
      input.focus();
      input.select();
    };
    window.addEventListener("keydown",onGlobalSearchShortcut);
    return()=>window.removeEventListener("keydown",onGlobalSearchShortcut);
  },[]);
  useEffect(()=>{
    const query=search.trim().toLocaleLowerCase();
    if(query.length<2||!company?.id)return;
    const timer=window.setTimeout(()=>{
      const contains=(value:any)=>String(value??"").toLocaleLowerCase().includes(query);
      const product=(products||[]).find((x:any)=>contains(x.sku)||contains(x.name)||contains(x.barcode)||contains(x.description));
      if(product){
        if(page!=="spareParts"||spareFocusId!==product.id){
          setSpareFocusId(product.id);
          setPage("spareParts");
        }
        return;
      }
      const equipment=(orgEquipment||[]).find((x:any)=>contains(x.equipment_tag)||contains(x.name)||contains(x.model)||contains(x.serial_number));
      if(equipment){
        if(page!=="equipment"||equipmentSeed!==equipment.id){
          setEquipmentSeed(equipment.id);
          setPage("equipment");
        }
        return;
      }
      const movement=(movements||[]).find((x:any)=>contains(x.reference)||contains(x.document_number)||contains(x.products?.sku)||contains(x.products?.name)||contains(x.notes));
      if(movement&&page!=="stock")setPage("stock");
    },650);
    return()=>window.clearTimeout(timer);
  },[search,page,company?.id,products,orgEquipment,movements,spareFocusId,equipmentSeed]);

  const [movementSearch,setMovementSearch]=useState("");
  const [scannerOpen,setScannerOpen]=useState(false);
  const [scanChoice,setScanChoice]=useState<any>(null);
  const [scanProductId,setScanProductId]=useState<string|null>(null);
  const [autoPrintEquipmentReport,setAutoPrintEquipmentReport]=useState(false);
  const [equipmentReportWindow,setEquipmentReportWindow]=useState<Window|null>(null);
  const [installPrompt,setInstallPrompt]=useState<any>(null);
  const [importExportOpen,setImportExportOpen]=useState(false);
  const [modal, setModal] = useState<"product"|"warehouse"|"movement"|null>(null);
  const [editingId,setEditingId]=useState<string|null>(null);
  const [form, setForm] = useState<Record<string,string>>({});
  const [warehouseServiceIds,setWarehouseServiceIds]=useState<string[]>([]);
  const [warehouseUnitIds,setWarehouseUnitIds]=useState<string[]>([]);
  const [warehouseUserIds,setWarehouseUserIds]=useState<string[]>([]);
  const [warehouseMembers,setWarehouseMembers]=useState<any[]>([]);
  const t = copy[lang];
  const rtl = lang === "ar";

  useEffect(()=>{localStorage.setItem("gsp_notification_sound",soundEnabled?"on":"off");},[soundEnabled]);
  useEffect(()=>{localStorage.setItem("gsp_desktop_notifications",desktopNotificationsEnabled?"on":"off");},[desktopNotificationsEnabled]);

  useEffect(()=>{
    let active=true;
    async function checkPushSubscription(){
      if(!supabase||!company?.id||!session?.user?.id){if(active)setPushEnabled(false);return;}
      const {data,error}=await supabase!.from("push_subscriptions").select("id").eq("company_id",company.id).eq("user_id",session.user.id).limit(1);
      if(active)setPushEnabled(!error&&Boolean(data?.length));
    }
    void checkPushSubscription();
    return()=>{active=false;};
  },[company?.id,session?.user?.id]);

  async function enablePushNotifications(){
    if(!supabase||!company?.id||!session?.user?.id)return;
    if(!("serviceWorker" in navigator)||!("PushManager" in window)||!("Notification" in window)){
      flash("error",lang==="ar"?"هذا المتصفح لا يدعم الإشعارات في الخلفية. ثبّت التطبيق وافتحه في Chrome.":"Ce navigateur ne prend pas en charge le Push. Installez l'application et ouvrez-la dans Chrome.");
      return;
    }
    setPushBusy(true);
    try{
      const permission=await Notification.requestPermission();
      if(permission!=="granted")throw new Error(lang==="ar"?"يجب السماح بالإشعارات":"Autorisation des notifications refusée");
      const registration=await navigator.serviceWorker.ready;
      const applicationServerKey=Uint8Array.from(atob("BC7tugOq3iY4skPRwl24BEUYJlSxcjcYqu5XdanKtG3A6sF5Ifzp07mqebvyUkxfw8fyuQ9Lv_8UYSbFM2vvOkE".replace(/-/g,"+").replace(/_/g,"/")),c=>c.charCodeAt(0));
      let subscription=await registration.pushManager.getSubscription();
      if(!subscription)subscription=await registration.pushManager.subscribe({userVisibleOnly:true,applicationServerKey});
      const json=subscription.toJSON();
      if(!json.endpoint||!json.keys?.p256dh||!json.keys?.auth)throw new Error("Invalid push subscription");
      const {error}=await supabase!.from("push_subscriptions").upsert({
        company_id:company.id,user_id:session.user.id,endpoint:json.endpoint,
        p256dh:json.keys.p256dh,auth:json.keys.auth,user_agent:navigator.userAgent,updated_at:new Date().toISOString()
      },{onConflict:"company_id,endpoint"});
      if(error)throw error;
      setPushEnabled(true);
      setDesktopNotificationsEnabled(true);
      flash("success",lang==="ar"?"تم تفعيل الإشعارات حتى عند إغلاق التطبيق":"Notifications en arrière-plan activées avec succès");
    }catch(error:any){
      console.error("Push subscription failed:",error);
      flash("error",error?.message||"Impossible d'activer les notifications Push");
    }finally{setPushBusy(false);}
  }

  async function disablePushNotifications(){
    if(!supabase||!company?.id||!session?.user?.id)return;
    setPushBusy(true);
    try{
      const registration=await navigator.serviceWorker.ready;
      const subscription=await registration.pushManager.getSubscription();
      if(subscription){
        const endpoint=subscription.endpoint;
        await subscription.unsubscribe();
        const {error}=await supabase!.from("push_subscriptions").delete().eq("company_id",company.id).eq("user_id",session.user.id).eq("endpoint",endpoint);
        if(error)throw error;
      }
      setPushEnabled(false);
      flash("success",lang==="ar"?"تم إيقاف إشعارات الخلفية":"Notifications en arrière-plan désactivées");
    }catch(error:any){flash("error",error?.message||"Impossible de désactiver les notifications");}
    finally{setPushBusy(false);}
  }

  async function enableDesktopNotifications(){
    if(!("Notification" in window)){flash("error",lang==="ar"?"هذا المتصفح لا يدعم إشعارات النظام":"Ce navigateur ne prend pas en charge les notifications système");return;}
    const permission=await Notification.requestPermission();
    if(permission==="granted"){
      setDesktopNotificationsEnabled(true);
      if("serviceWorker" in navigator){const registration=await navigator.serviceWorker.ready;await registration.showNotification("SOPHAL GMAO",{body:lang==="ar"?"تم تفعيل الإشعارات بنجاح":"Notifications activées avec succès",icon:"/stock-pro/pwa-icon.svg?v=5"});}
    } else {
      setDesktopNotificationsEnabled(false);
      flash("error",lang==="ar"?"يرجى السماح بالإشعارات من إعدادات المتصفح":"Autorisez les notifications dans les paramètres du navigateur");
    }
  }
  useEffect(()=>{localStorage.setItem("gsp_lang",lang);document.documentElement.lang=lang;document.documentElement.dir=rtl?"rtl":"ltr";},[lang,rtl]);

  useEffect(()=>{
    const onBeforeInstall=(event:Event)=>{event.preventDefault();setInstallPrompt(event);};
    const onInstalled=()=>setInstallPrompt(null);
    window.addEventListener("beforeinstallprompt",onBeforeInstall);
    window.addEventListener("appinstalled",onInstalled);
    return()=>{window.removeEventListener("beforeinstallprompt",onBeforeInstall);window.removeEventListener("appinstalled",onInstalled);};
  },[]);

  async function installApp(){
    if(installPrompt){
      await installPrompt.prompt();
      const choice=await installPrompt.userChoice;
      if(choice?.outcome==="accepted")flash("success",lang==="ar"?"تم تثبيت التطبيق بنجاح.":lang==="en"?"App installed successfully.":"Application installe avec succès.");
      setInstallPrompt(null);
      return;
    }
    const help=lang==="ar"?"لفتح التطبيق كتطبيق مستقل: افتح قائمة Chrome ⋮ ثم اختر «تثبيت التطبيق» أو «إضافة إلى الشاشة الرئيسية». على iPhone: اضغط مشاركة ثم «إضافة إلى الشاشة الرئيسية».":lang==="en"?"To install: open Chrome ⋮ and choose “Install app” or “Add to Home screen”. On iPhone, tap Share, then “Add to Home Screen”.":"Pour installer : ouvrez le menu Chrome ⋮ puis choisissez « Installer l’application » ou « Ajouter à l’écran d’accueil ». Sur iPhone : Partager puis « Sur l’écran d’accueil ».";
    flash("success",help);
  }

  const flash = (type: "success"|"error", text: string) => {
    setNotice({type,text});
    window.setTimeout(() => setNotice(null), 4200);
  };

  const loadWorkspace = useCallback(async (companyId: string, mode:"full"|"scopes"="full") => {
    if (!supabase) return;
    const {data:{user:scopeUser}}=await supabase.auth.getUser();
    const {data:membership}=scopeUser?await supabase!.from("company_members").select("role").eq("company_id",companyId).eq("user_id",scopeUser.id).maybeSingle():{data:null};
    const forceScoped=mode==="scopes"||!["owner","admin"].includes(membership?.role||"");
    if(forceScoped){
      const empty:any={data:[],error:null,count:0};
      if(!scopeUser){
        setProducts([]);setWarehouses([]);setMovements([]);setCategories([]);
        setOrgSites([]);setOrgUnits([]);setOrgServices([]);setOrgEquipment([]);setMyScopeAssignments([]);
        return;
      }
      const [permissions,os,ou,ov,oe,wh,scopeResult,categoriesResult]=await Promise.all([
        fetchAllRows(() => supabase!.from("user_module_permissions").select("module_key,can_view,can_create,can_edit,can_delete,can_approve,can_issue,can_receive,can_transfer,can_inventory").eq("company_id",companyId).eq("user_id",scopeUser.id).order("module_key")),
        fetchAllRows(() => supabase!.from("org_sites").select("id,code,name,management_id,service_id,is_active").eq("company_id",companyId).eq("is_active",true).order("name").order("id")),
        fetchAllRows(() => supabase!.from("org_units").select("id,code,name,site_id,service_id,is_active").eq("company_id",companyId).eq("is_active",true).order("name").order("id")),
        fetchAllRows(() => supabase!.from("org_services").select("id,code,name,site_id,unit_id,management_id,is_active").eq("company_id",companyId).eq("is_active",true).order("name")),
        
        fetchAllRows(() => supabase!.from("org_equipment").select("id,equipment_tag,name,site_id,unit_id,service_id,status").eq("company_id",companyId).eq("status","active").order("name").order("id")),
        fetchAllRows(() => supabase!.from("warehouses").select("id,code,name,site_id,unit_id,service_id,equipment_id,is_active").eq("company_id",companyId).order("name")),
        fetchAllRows(() => supabase!.from("user_scope_assignments").select("scope_type,scope_id,job_title,can_view,can_create,can_edit,can_delete,can_approve,can_issue,can_receive,can_transfer,can_inventory,projects_can_view,projects_can_create,projects_can_edit,projects_can_delete,projects_can_approve").eq("company_id",companyId).eq("user_id",scopeUser.id).order("scope_type").order("scope_id")),
        fetchAllRows(() => supabase!.from("product_categories").select("id,name").eq("company_id",companyId).order("name"))
      ]);
      const firstError=[permissions,os,ou,ov,oe,wh,scopeResult,categoriesResult].find(x=>x.error)?.error;
      if(firstError)throw firstError;
      const moduleKeys=new Set((permissions.data||[]).filter((x:any)=>x.can_view).map((x:any)=>x.module_key));
      let partScopeResult:any=empty;
      if(moduleKeys.has("spareParts")||moduleKeys.has("products")||moduleKeys.has("requests")||moduleKeys.has("equipment")||moduleKeys.has("reports")){
        const scopeRows=scopeResult.data||[];
        
        const warehouseOnly=scopeRows.length>0&&scopeRows.every((x:any)=>x.scope_type==="warehouse");
        if(!warehouseOnly){
          partScopeResult=await fetchAllRows(() => applyAssignedScopeFilter(
            supabase!.from("spare_part_details").select("product_id").eq("company_id",companyId),
            scopeRows,{site:"site_id",service:"service_id",unit:"unit_id",equipment:"equipment_id"},"product_id"
          ).order("product_id"));
        }
      }
      if(partScopeResult.error)throw partScopeResult.error;
      const warehouseIds=(wh.data||[]).map((x:any)=>x.id);
      const [movementsResult,balancesResult]=warehouseIds.length?await Promise.all([
        fetchAllRows(() => supabase!.from("stock_movements").select("*, products(name,sku), warehouses(name)").eq("company_id",companyId).in("warehouse_id",warehouseIds).order("occurred_at",{ascending:false}).order("id",{ascending:false})),
        fetchAllRows(() => supabase!.from("stock_balances").select("product_id,warehouse_id,quantity_on_hand").eq("company_id",companyId).in("warehouse_id",warehouseIds).order("product_id").order("warehouse_id"))
      ]):[empty,empty];
      const secondError=[movementsResult,balancesResult].find(x=>x.error)?.error;
      if(secondError)throw secondError;
      const productIds=[...new Set([
        ...(partScopeResult.data||[]).map((x:any)=>x.product_id),
        ...(movementsResult.data||[]).map((x:any)=>x.product_id),
        ...(balancesResult.data||[]).map((x:any)=>x.product_id)
      ].filter(Boolean))];
      const productsResult=productIds.length?await fetchAllRows(() => supabase!.from("products").select("*").eq("company_id",companyId).in("id",productIds).order("created_at",{ascending:false})):empty;
      if(productsResult.error)throw productsResult.error;
      setOrgSites(os.data??[]);setOrgUnits(ou.data??[]);setOrgServices(ov.data??[]);setOrgEquipment((oe.data??[]).map((x:any)=>({...x,is_active:true})));setWarehouses(wh.data??[]);setMyScopeAssignments(scopeResult.data??[]);
      setProducts((productsResult.data??[]) as Product[]);setCategories(categoriesResult.data??[]);setMovements(movementsResult.data??[]);
      return;
    }
    const [workspaceResults, categoryResult, orgResults, authResult] = await Promise.all([
      Promise.all([
        fetchAllRows(() => supabase!.from("products").select("*").eq("company_id",companyId).order("created_at",{ascending:false}).order("id",{ascending:false})),
        fetchAllRows(() => supabase!.from("warehouses").select("*").eq("company_id",companyId).order("created_at").order("id")),
        fetchAllRows(() => supabase!.from("stock_movements").select("*, products(name,sku), warehouses(name)").eq("company_id",companyId).order("occurred_at",{ascending:false}).order("id",{ascending:false})),
        fetchAllRows(() => supabase!.from("stock_balances").select("product_id,warehouse_id,quantity_on_hand").eq("company_id",companyId).order("product_id").order("warehouse_id"))
      ]),
      fetchAllRows(() => supabase!.from("product_categories").select("id,name").eq("company_id",companyId).order("name")),
      Promise.all([
        fetchAllRows(() => supabase!.from("org_sites").select("id,code,name,management_id,is_active").eq("company_id",companyId).eq("is_active",true).order("name")),
        fetchAllRows(() => supabase!.from("org_units").select("id,code,name,site_id,service_id,is_active").eq("company_id",companyId).eq("is_active",true).order("name")),
        fetchAllRows(() => supabase!.from("org_services").select("id,code,name,site_id,unit_id,management_id,is_active").eq("company_id",companyId).eq("is_active",true).order("name")),
        
        fetchAllRows(() => supabase!.from("org_equipment").select("id,equipment_tag,name,site_id,unit_id,service_id,status").eq("company_id",companyId).eq("status","active").order("name"))
      ]),
      supabase.auth.getUser()
    ]);
    const [p,w,m,b] = workspaceResults;
    const [os,ou,ov,oe] = orgResults;
    const queryError = [p,w,m,b].find(result => result.error);
    if (queryError?.error) throw queryError.error;
    if (categoryResult.error) throw categoryResult.error;
    const orgError=[os,ou,ov,oe].find(x=>x.error)?.error;
    if(orgError)throw orgError;
    setCategories(categoryResult.data ?? []);
    setOrgSites(os.data??[]);setOrgUnits(ou.data??[]);setOrgServices(ov.data??[]);setOrgEquipment((oe.data??[]).map(x=>({...x,is_active:true})));
    const {data:{user:fullUser}}=authResult;
    const scopeResult=fullUser?await supabase!.from("user_scope_assignments").select("scope_type,scope_id,job_title,can_view,can_create,can_edit,can_delete,can_approve,can_issue,can_receive,can_transfer,can_inventory").eq("company_id",companyId).eq("user_id",fullUser.id):{data:[],error:null};
    if(scopeResult.error)throw scopeResult.error;
    const userScopes=scopeResult.data??[];
    setMyScopeAssignments(userScopes);
    setProducts((p.data ?? []) as Product[]);
    setWarehouses(w.data ?? []);
    
    setMovements(m.data ?? []);
  }, []);

  const playNotificationSound = useCallback(() => {
    if (!soundEnabled) return;
    try {
      const AudioContextClass = window.AudioContext;
      if (!AudioContextClass) return;
      const context = new AudioContextClass();
      const startSound = () => {
        const playTone = (frequency:number, start:number) => {
          const oscillator = context.createOscillator();
          const gain = context.createGain();
          oscillator.type = "sine";
          oscillator.frequency.value = frequency;
          gain.gain.setValueAtTime(0.0001, start);
          gain.gain.exponentialRampToValueAtTime(0.16, start + 0.025);
          gain.gain.exponentialRampToValueAtTime(0.0001, start + 0.22);
          oscillator.connect(gain); gain.connect(context.destination);
          oscillator.start(start); oscillator.stop(start + 0.23);
        };
        const now = context.currentTime;
        playTone(880, now); playTone(1175, now + 0.16);
        window.setTimeout(() => void context.close().catch(()=>{}), 700);
      };
      void context.resume().then(startSound).catch(() => {
        try { startSound(); } catch { void context.close().catch(()=>{}); }
      });
    } catch (error) { console.warn("Notification sound unavailable:", error); }
  },[soundEnabled]);

  const showNotificationToast = useCallback((row:AppNotification) => {
    setNotificationToast(row);
    if(notificationToastTimerRef.current!==null)window.clearTimeout(notificationToastTimerRef.current);
    notificationToastTimerRef.current=window.setTimeout(()=>setNotificationToast(null),7000);
  },[]);

  useEffect(()=>()=>{if(notificationToastTimerRef.current!==null)window.clearTimeout(notificationToastTimerRef.current);},[]);

  useEffect(()=>{
    if(!("serviceWorker" in navigator))return;
    const onWorkerMessage=(event:MessageEvent)=>{
      if(event.data?.type==="APP_NOTIFICATION_PUSH")playNotificationSound();
    };
    navigator.serviceWorker.addEventListener("message",onWorkerMessage);
    return()=>navigator.serviceWorker.removeEventListener("message",onWorkerMessage);
  },[playNotificationSound]);

  const loadNotifications = useCallback(async () => {
    if(!supabase||!company||!session?.user?.id)return;
    const {data,error}=await fetchAllRows(() => supabase!.from("notifications").select("id,title,message,notification_type,entity_type,entity_id,is_read,created_at").eq("company_id",company.id).eq("recipient_user_id",session.user.id).order("created_at",{ascending:false}).order("id",{ascending:false}));
    if(error){console.warn("Notifications unavailable:",error.message);return;}
    const rows=(data??[]) as AppNotification[];
    const previous=seenNotificationIdsRef.current;
    if(previous){
      const fresh=rows.filter(item=>!previous.has(item.id));
      if(fresh.length){
        playNotificationSound();
        showNotificationToast(fresh[0]);
        if(desktopNotificationsEnabled && "Notification" in window && Notification.permission==="granted"){
          const latest=fresh[0];
          if("serviceWorker" in navigator){
            void navigator.serviceWorker.ready.then(reg=>reg.showNotification(latest.title,{body:latest.message,icon:"/stock-pro/pwa-icon.svg?v=5",badge:"/stock-pro/pwa-icon.svg?v=5",tag:latest.id,data:{url:"/"} })).catch(()=>{});
          } else {
            new Notification(latest.title,{body:latest.message,icon:"/stock-pro/pwa-icon.svg?v=5"});
          }
        }
      }
    }
    seenNotificationIdsRef.current=new Set(rows.map(item=>item.id));
    setNotifications(rows);
  },[company?.id,session?.user?.id,soundEnabled,desktopNotificationsEnabled,playNotificationSound,showNotificationToast]);

  const loadSophalAccess = useCallback(async (userId: string) => {
    if (!supabase) return;
    const {data: memberships,error} = await fetchAllRows(() => supabase!.from("company_members").select("company_id,role").eq("user_id",userId).eq("company_id",SOPHAL_COMPANY_ID).eq("is_active",true).order("company_id"));
    if (error) throw error;
    if (!(memberships ?? []).length) {
      const {data: pendingMemberships,error: pendingError}=await supabase!.from("company_members").select("company_id").eq("user_id",userId).eq("company_id",SOPHAL_COMPANY_ID).eq("is_active",false).limit(1);
      setAccessPending(!pendingError&&Boolean(pendingMemberships?.length));
      setCompany(null); setCurrentRole("viewer"); setIsAdmin(false); setModulePermissions({}); return;
    }
    setAccessPending(false);
    const {data,error: companyError} = await fetchAllRows(() => supabase!.from("companies").select("id,name,currency_code,legal_name,tax_number,phone,email,address,city,country,brand_display_name,brand_logo_url,brand_primary_color,brand_secondary_color,brand_accent_color,custom_domain,custom_domain_status").eq("id",SOPHAL_COMPANY_ID));
    if (companyError) throw companyError;
    const list = (data ?? []) as Company[];
    const chosen = list[0] ?? null;
    setCompany(chosen);
    setBrandLogoFile(null);
    setSettingsForm({name:chosen?.name||"",legal_name:chosen?.legal_name||"",tax_number:chosen?.tax_number||"",phone:chosen?.phone||"",email:chosen?.email||"",address:chosen?.address||"",city:chosen?.city||"",country:chosen?.country||"Algeria",currency_code:chosen?.currency_code||"DZD",brand_display_name:chosen?.brand_display_name||"",brand_logo_url:chosen?.brand_logo_url||"",brand_primary_color:chosen?.brand_primary_color||"#315FAE",brand_secondary_color:chosen?.brand_secondary_color||"#1E3A5F",brand_accent_color:chosen?.brand_accent_color||"#38A6A0",custom_domain:chosen?.custom_domain||"",custom_domain_status:chosen?.custom_domain_status||"not_configured"});
    const baseRole = chosen ? ((memberships ?? [])[0]?.role || "viewer") : "viewer";
    const {data:assignedRoleRows,error:assignedRoleError}=await supabase!.from("user_role_assignments").select("role_key").eq("company_id",SOPHAL_COMPANY_ID).eq("user_id",userId);
    if(assignedRoleError)throw assignedRoleError;
    const roleRank:Record<string,number>={owner:100,admin:100,director:90,manager:80,supervisor:70,warehouse_manager:65,production_supervisor:65,shift_leader:60,maintenance_planner:45,reliability_engineer:45,technician:40,warehouse:40,storekeeper:35,stock_controller:35,procurement_officer:35,quality_officer:35,project_responsible:35,civil_work_technician:30,helper:20,viewer_auditor:10,viewer:10,staff:10,sales:10,document_controller:10};
    const assignedRoles=Array.from(new Set([baseRole,...(assignedRoleRows||[]).map((row:any)=>row.role_key)]));
    const chosenRole=assignedRoles.sort((a,b)=>(roleRank[b]??0)-(roleRank[a]??0))[0]||baseRole;
    setCurrentRole(chosenRole);
    const chosenIsAdmin = ["owner","admin"].includes(baseRole);
    setIsAdmin(chosenIsAdmin);
    if (chosen) {
      setModulePermissions({});
      const {data:moduleRows,error:moduleError}=await fetchAllRows(() => supabase!.from("user_module_permissions").select("module_key,can_view,can_create,can_edit,can_delete,can_approve,can_issue,can_receive,can_transfer,can_inventory").eq("company_id",chosen.id).eq("user_id",userId).order("module_key"));
      if(moduleError)throw moduleError;
      const permissionMap=Object.fromEntries((moduleRows??[]).map((row:any)=>[row.module_key,row]));
      setModulePermissions(permissionMap);
      const [teamProjectResult,leadProjectResult]=await Promise.all([
        supabase!.from("project_team_members").select("id").eq("company_id",chosen.id).eq("user_id",userId).limit(1),
        supabase!.from("projects").select("id").eq("company_id",chosen.id).or("project_manager_id.eq."+userId+",responsible_user_id.eq."+userId).limit(1)
      ]);
      if(teamProjectResult.error)throw teamProjectResult.error;
      if(leadProjectResult.error)throw leadProjectResult.error;
      const canListProjectTeam=!!teamProjectResult.data?.length||!!leadProjectResult.data?.length;
      setHasProjectAccess(canListProjectTeam);
      if(chosenIsAdmin){
        await loadWorkspace(chosen.id);
      }else{
        // Non-admin users always load only their assigned organizational scope.
        // Module visibility must never trigger a company-wide workspace query.
        await loadWorkspace(chosen.id,"scopes");
      }
      if (["owner","admin","director","manager","supervisor","warehouse_manager","production_supervisor","shift_leader"].includes(chosenRole)||(["project_responsible"].includes(chosenRole)&&canListProjectTeam)) {
        const {data: memberRows,error: memberError} = await supabase.rpc("list_company_users_with_names",{p_company_id:chosen.id});
        if (memberError) throw memberError;
        setMembers((memberRows ?? []).filter((m:any)=>String(m.email||"").toLowerCase()!=="gnnamine@gmail.com"));
        } else { setMembers([]); }
    }  }, [loadWorkspace]);

  useEffect(() => {
    if (!supabase) { setLoading(false); return; }
    supabase.auth.getSession().then(async ({data}) => {
      setSession(data.session);
      if (data.session?.user) {
        try { await loadSophalAccess(data.session.user.id); } catch (e:any) { flash("error",e.message); }
      }
      setLoading(false);
    });
    const {data:{subscription}} = supabase.auth.onAuthStateChange((event,next) => {
      if (event === "PASSWORD_RECOVERY") setRecoveryMode(true);
      setSession(next);
      if (!next) { setCompany(null); setProducts([]); setModulePermissions({});setHasProjectAccess(false); }
    });
    return () => subscription.unsubscribe();
  }, [loadSophalAccess]);

  useEffect(()=>{if(!company||!session?.user?.id)return;void loadNotifications();const timer=window.setInterval(()=>void loadNotifications(),30000);return()=>window.clearInterval(timer)},[company?.id,session?.user?.id,loadNotifications]);

  // Realtime delivery; periodic refresh remains as a fallback.
  useEffect(()=>{
    if(!supabase||!company?.id||!session?.user?.id)return;
    const client=supabase;
    const userId=session.user.id;
    const channel=client.channel("user-notifications:"+company.id+":"+userId);
    const handleInsert=(payload:any)=>{
      const row=payload.new as AppNotification;
      if(!row?.id||row.recipient_user_id!==userId)return;
      setNotifications(current=>current.some(item=>item.id===row.id)?current:[row,...current]);
      if(!seenNotificationIdsRef.current)seenNotificationIdsRef.current=new Set();
      seenNotificationIdsRef.current.add(row.id);
      playNotificationSound();
      showNotificationToast(row);
      if(desktopNotificationsEnabled&&"Notification" in window&&Notification.permission==="granted"){
        if("serviceWorker" in navigator)void navigator.serviceWorker.ready.then(reg=>reg.showNotification(row.title,{body:row.message,icon:"/stock-pro/pwa-icon.svg?v=5",badge:"/stock-pro/pwa-icon.svg?v=5",tag:row.id,data:{url:"/"}})).catch(()=>{});
        else new Notification(row.title,{body:row.message,icon:"/stock-pro/pwa-icon.svg?v=5"});
      }
    };
    const handleUpdate=(payload:any)=>{
      const row=payload.new as AppNotification;
      if(!row?.id||row.recipient_user_id!==userId)return;
      setNotifications(current=>current.map(item=>item.id===row.id?{...item,...row}:item));
    };
    channel
      .on("postgres_changes",{event:"INSERT",schema:"public",table:"notifications",filter:"company_id=eq."+company.id},handleInsert)
      .on("postgres_changes",{event:"UPDATE",schema:"public",table:"notifications",filter:"company_id=eq."+company.id},handleUpdate)
      .subscribe();
    return()=>{void client.removeChannel(channel);};
  },[company?.id,session?.user?.id,playNotificationSound,desktopNotificationsEnabled,showNotificationToast]);

  async function markNotificationRead(item:AppNotification){
    if(!supabase||!session?.user?.id)return;
    if(!item.is_read){const {error}=await supabase!.from("notifications").update({is_read:true}).eq("id",item.id).eq("recipient_user_id",session.user.id);if(error){flash("error",error.message);return;}setNotifications(list=>list.map(n=>n.id===item.id?{...n,is_read:true}:n));}
    if(item.entity_type==="spare_part_request"||item.entity_type==="spare_part_requests")setPage("requests");if(item.entity_type==="project"||item.entity_type==="project_task"||item.entity_type==="task")setPage("projects");if(item.entity_type==="team_user")setPage("users");if(item.entity_type==="stock_transfer"||item.entity_type==="transfer")setPage("transfers");if(item.entity_type==="inventory_count"||item.entity_type==="inventory")setPage("inventory");if(item.entity_type==="stock_movement"||item.entity_type==="movement")setPage("stock");if(item.entity_type==="storage_location"||item.entity_type==="location")setPage("locations");if(item.entity_type==="equipment"||item.entity_type==="org_equipment")setPage("equipment");if(item.entity_type==="panne"||item.entity_type==="work_order")setPage("engBreakdownList");setNotificationsOpen(false);
  }
  async function markAllNotificationsRead(){
    if(!supabase||!company||!session?.user?.id)return;
    const unread=notifications.filter(n=>!n.is_read);if(!unread.length)return;
    const {error}=await supabase!.from("notifications").update({is_read:true}).eq("company_id",company.id).eq("recipient_user_id",session.user.id).eq("is_read",false);
    if(error){flash("error",error.message);return;}setNotifications(list=>list.map(n=>({...n,is_read:true})));
  }

  async function deleteAllNotifications(){
    if(!supabase||!company||!session?.user?.id)return;
    const confirmed=window.confirm(lang==="ar"?"حذف جميع إشعاراتك نهائياً، بما فيها إشعارات المشاريع؟":lang==="en"?"Permanently delete ALL your notifications, including project notifications?":"Supprimer définitivement toutes vos notifications, y compris celles des projets ?");
    if(!confirmed)return;
    const {error}=await supabase!.from("notifications").delete().eq("company_id",company.id).eq("recipient_user_id",session.user.id);
    if(error){flash("error",error.message);return;}
    setNotifications([]);
    flash("success",lang==="ar"?"تم حذف جميع إشعاراتك":lang==="en"?"All your notifications were deleted":"Toutes vos notifications ont été supprimées");
  }

  async function deleteReadNotifications(){
    if(!supabase||!company||!session?.user?.id)return;
    const confirmed=window.confirm(lang==="ar"?"حذف جميع الإشعارات المقروءة؟":lang==="en"?"Delete all read notifications?":"Supprimer toutes les notifications déjà lues ?");
    if(!confirmed)return;
    const {error}=await supabase!.from("notifications").delete().eq("company_id",company.id).eq("recipient_user_id",session.user.id).eq("is_read",true);
    if(error){flash("error",error.message);return;}
    setNotifications(list=>list.filter(item=>!item.is_read));
    flash("success",lang==="ar"?"تم حذف الإشعارات المقروءة":lang==="en"?"Read notifications deleted":"Notifications lues supprimées");
  }

  const filteredMovements = useMemo(() => movements.filter((m:any) =>
    [m.products?.name ?? "",m.products?.sku ?? "",m.movement_type ?? "",m.warehouses?.name ?? ""]
      .some((value:string) => value.toLowerCase().includes(movementSearch.trim().toLowerCase()))
  ), [movements,movementSearch]);

  function exportMovements(){
    const rows=[["Date","Article","SKU","Type","Quantité","Entrepôt","Référence"],...filteredMovements.map((m:any)=>[
      new Date(m.occurred_at).toISOString(),m.products?.name??"",m.products?.sku??"",m.movement_type??"",m.quantity??"",m.warehouses?.name??"",m.reference??""
    ])];
    const csv=rows.map(row=>row.map(value=>String.fromCharCode(34)+String(value??"").replace(/"/g,String.fromCharCode(34)+String.fromCharCode(34))+String.fromCharCode(34)).join(";")).join(String.fromCharCode(13,10));
    const blob=new Blob([String.fromCharCode(65279)+csv],{type:"text/csv;charset=utf-8"});
    const url=URL.createObjectURL(blob);const link=document.createElement("a");link.href=url;link.download="mouvements-stock-"+new Date().toISOString().slice(0,10)+".csv";link.click();URL.revokeObjectURL(url);
  }

  async function saveRecoveredPassword(e: FormEvent) {
    e.preventDefault();
    if (!supabase) return;
    if (newPassword.length < 8) {
      flash("error", "Le nouveau mot de passe doit contenir au moins 8 caractères.");
      return;
    }
    setBusy(true);
    try {
      if (session?.user?.app_metadata?.must_change_password === true) {
        const { data: completion, error: completionError } = await supabase.functions.invoke("employee-password-change-complete", {
          body: { new_password: newPassword }
        });
        if (completionError) throw completionError;
        if (completion?.error) throw new Error(completion.error);
      } else {
        // Preserve the existing owner email-recovery flow.
        const { error } = await supabase.auth.updateUser({ password: newPassword });
        if (error) throw error;
      }
      const { data: refreshed, error: refreshError } = await supabase.auth.refreshSession();
      if (refreshError) throw refreshError;
      if (refreshed.session) setSession(refreshed.session);
      setRecoveryMode(false);
      setNewPassword("");
      setPassword("");
      if (refreshed.session?.user?.id) await loadSophalAccess(refreshed.session.user.id);
      flash("success", "Mot de passe mis à jour. Vous pouvez continuer avec votre nouveau mot de passe.");
    } catch (e: any) {
      flash("error", e?.message || "La mise à jour du mot de passe a échoué.");
    } finally {
      setBusy(false);
    }
  }

  async function sendPasswordReset() {
    if (!supabase) return;
    const identifier = email.trim();
    if (!identifier.includes("@")) {
      flash("error", "La récupération du mot de passe est réservée au compte propriétaire par e-mail.");
      return;
    }
    setBusy(true);
    try {
      const { error } = await supabase.auth.resetPasswordForEmail(identifier.toLowerCase(), {
        redirectTo: window.location.origin
      });
      if (error) throw error;
      flash("success", "E-mail de récupération envoyé. Ouvrez le lien reçu pour définir votre nouveau mot de passe.");
    } catch (error: any) {
      flash("error", error?.message || "Impossible d'envoyer l'e-mail de récupération.");
    } finally {
      setBusy(false);
    }
  }

  function handleUsernameChange(value: string) {
    setEmail(value);
    setUsernameSuggestions([]);
    setUsernameSuggestionsOpen(false);
    usernameSuggestRequest.current += 1;
    const requestId = usernameSuggestRequest.current;
    if (usernameSuggestTimer.current) clearTimeout(usernameSuggestTimer.current);
    if (authMode !== "login" || value.includes("@") || value.trim().length < 3 || !supabase) return;
    usernameSuggestTimer.current = setTimeout(async () => {
      try {
        const { data, error } = await supabase!.functions.invoke("employee-suggest", {
          body: { prefix: value.trim() }
        });
        if (requestId !== usernameSuggestRequest.current) return;
        const matches = !error && Array.isArray(data?.suggestions)
          ? data.suggestions.filter((item: unknown): item is string => typeof item === "string").slice(0, 8)
          : [];
        setUsernameSuggestions(matches);
        setUsernameSuggestionsOpen(matches.length > 0);
      } catch {
        if (requestId === usernameSuggestRequest.current) {
          setUsernameSuggestions([]);
          setUsernameSuggestionsOpen(false);
        }
      }
    }, 300);
  }

  function chooseUsernameSuggestion(username: string) {
    if (usernameSuggestTimer.current) clearTimeout(usernameSuggestTimer.current);
    usernameSuggestRequest.current += 1;
    setEmail(username);
    setUsernameSuggestionsOpen(false);
    setUsernameSuggestions([]);
  }

  async function submitAuth(e: FormEvent) {
    e.preventDefault();
    if (!supabase) return;
    setBusy(true);
    try {
      if (authMode === "signup" && !inviteFlow) throw new Error("Les inscriptions sont sur invitation uniquement.");
      if (authMode === "login") {
        const identifier = email.trim();
        if (identifier.includes("@")) {
          const { data, error } = await supabase.auth.signInWithPassword({
            email: identifier.toLowerCase(),
            password
          });
          if (error) throw error;
          if (data.user?.app_metadata?.must_change_password === true) {
            setRecoveryMode(true);
          } else if (data.user) {
            await loadSophalAccess(data.user.id);
          }
        } else {
          const { data, error } = await supabase.functions.invoke("employee-login", {
            body: { username: identifier.toLowerCase(), password }
          });
          if (error) {
            let functionMessage = "";
            try {
              const response = (error as any).context;
              if (response && typeof response.json === "function") {
                const payload = await response.json();
                functionMessage = typeof payload?.error === "string" ? payload.error : "";
              }
            } catch {
              // Keep the SDK error as fallback when the response body is not JSON.
            }
            throw new Error(functionMessage || error.message || "Le service de connexion a refusé la demande.");
          }
          if (!data?.access_token || !data?.refresh_token) throw new Error(data?.error || "Connexion impossible.");
          const { data: sessionData, error: sessionError } = await supabase.auth.setSession({
            access_token: data.access_token,
            refresh_token: data.refresh_token
          });
          if (sessionError) throw sessionError;
          if (sessionData.user?.app_metadata?.must_change_password === true) {
            setRecoveryMode(true);
          } else if (sessionData.user) {
            await loadSophalAccess(sessionData.user.id);
          }
        }
      } else {
        if (!inviteFlow) throw new Error("Les inscriptions sont sur invitation uniquement.");
        const result = await supabase.auth.signUp({email,password});
        if (result.error) throw result.error;
        if (!result.data.session) {
          flash("success", lang==="ar" ? "تحقق من بريدك الإلكتروني لتفعيل الحساب." : "Vérifiez votre e-mail pour confirmer votre compte.");
        } else if (result.data.user) {
          await loadSophalAccess(result.data.user.id);
        }
      }
    } catch (e:any) {
      flash("error",e.message);
    }
    finally { setBusy(false); }
  }

  useEffect(() => {
    if (!session?.user?.id) return;
    const report = (kind: string, message: string) => {
      void reportPlatformError({ error_type: kind, module: page, message, company_id: company?.id || null });
    };
    const onError = (event: ErrorEvent) => report("window_error", event.message || "Uncaught browser error");
    const onRejection = (event: PromiseRejectionEvent) => {
      const reason = event.reason;
      report("unhandled_rejection", reason instanceof Error ? reason.message : String(reason || "Unhandled promise rejection"));
    };
    const originalFetch = window.fetch;
    window.fetch = async (...args: Parameters<typeof fetch>) => {
      const response = await originalFetch.apply(window, args);
      try {
        const input = args[0];
        const requestUrl = typeof input === "string" ? input : input instanceof URL ? input.href : input.url;
        const parsedUrl = new URL(requestUrl, window.location.origin);
        const isSupabaseApi = parsedUrl.pathname.includes("/rest/v1/") || parsedUrl.pathname.includes("/functions/v1/");
        const isTelemetryCall = parsedUrl.pathname.includes("/functions/v1/platform-telemetry");
        const isPasswordLogin = parsedUrl.pathname.includes("/auth/v1/token");
        if (isSupabaseApi && !isTelemetryCall && !isPasswordLogin && response.status >= 400) {
          const method = args[1]?.method || (input instanceof Request ? input.method : "GET");
          report("api_error", method + " " + parsedUrl.pathname + " returned HTTP " + response.status);
        }
      } catch { /* Monitoring must not interfere with network requests. */ }
      return response;
    };
    window.addEventListener("error", onError);
    window.addEventListener("unhandledrejection", onRejection);
    return () => {
      window.fetch = originalFetch;
      window.removeEventListener("error", onError);
      window.removeEventListener("unhandledrejection", onRejection);
    };
  }, [session?.user?.id, company?.id, page]);

  async function deleteRecord(kind:"products"|"warehouses",row:any){if(!supabase||!company)return;const label=row.name||row.sku||"cet enregistrement";if(!window.confirm("Supprimer définitivement « "+label+" » ? Si des opérations y sont liées, la base refusera la suppression."))return;try{const {error}=await supabase!.from(kind).delete().eq("id",row.id).eq("company_id",company.id);if(error)throw error;await loadWorkspace(company.id);flash("success","Enregistrement supprimé.");}catch(e:any){flash("error","Suppression impossible : "+e.message);}}

  async function openWarehouseEditor(row?:any) {
    if(!supabase||!company)return;
    setEditingId(row?.id||null);
    setForm(row?{code:row.code||"",name:row.name||"",address:row.address||"",site_id:row.site_id||"",unit_id:row.unit_id||"",service_id:row.service_id||"",equipment_id:row.equipment_id||""}:{...assignedContext.values});
    const [sr,ur,ar,team]=await Promise.all([
      row?supabase!.from("warehouse_service_assignments").select("service_id").eq("company_id",company.id).eq("warehouse_id",row.id):Promise.resolve({data:[],error:null} as any),
      row?supabase!.from("warehouse_unit_assignments").select("unit_id").eq("company_id",company.id).eq("warehouse_id",row.id):Promise.resolve({data:[],error:null} as any),
      row?supabase!.from("user_scope_assignments").select("user_id").eq("company_id",company.id).eq("scope_type","warehouse").eq("scope_id",row.id).eq("can_view",true):Promise.resolve({data:[],error:null} as any),
      supabase.rpc("list_company_users_with_names",{p_company_id:company.id})
    ]);
    const err=[sr,ur,ar,team].find(x=>x.error)?.error;if(err){flash("error",err.message);return;}
    setWarehouseServiceIds((sr.data||[]).map((x:any)=>x.service_id));
    setWarehouseUnitIds((ur.data||[]).map((x:any)=>x.unit_id));
    setWarehouseUserIds((ar.data||[]).map((x:any)=>x.user_id));
    setWarehouseMembers((team.data||[]).filter((x:any)=>x.is_active));
    setModal("warehouse");
  }

  function editRecord(kind:"product"|"warehouse",row:any) {
    if(kind==="warehouse"){void openWarehouseEditor(row);return;}
    setEditingId(row.id);
    if(kind==="product")setForm({sku:row.sku||"",name:row.name||"",description:row.description||"",barcode:row.barcode||"",unit:row.unit||"piece",category_id:row.category_id||"",purchase_price:String(row.purchase_price??0),min_stock:String(row.min_stock??0),max_stock:String(row.max_stock??0),reorder_quantity:String(row.reorder_quantity??0),lead_time_days:String(row.lead_time_days??0),track_serial_numbers:String(row.track_serial_numbers??false),weight:String(row.weight??0),volume:String(row.volume??0)});
        setModal(kind);
  }

  async function saveRecord(e: FormEvent) {
    e.preventDefault();
    if (!supabase || !company) return;
    setBusy(true);
    try {
      let table = "";
      let payload: Record<string,any> = {company_id:company.id};
      if (modal === "product") {
        table = "products";
        payload = {...payload,category_id:form.category_id||null,sku:form.sku?.trim(),name:form.name?.trim(),description:form.description?.trim()||null,barcode:form.barcode?.trim()||null,unit:form.unit||"piece",purchase_price:Number(form.purchase_price||0),min_stock:Number(form.min_stock||0),max_stock:Number(form.max_stock||0),reorder_quantity:Number(form.reorder_quantity||0),lead_time_days:Number(form.lead_time_days||0),track_serial_numbers:form.track_serial_numbers==="true",weight:Number(form.weight||0),volume:Number(form.volume||0)};
      } else if (modal === "warehouse") {
        table = "warehouses"; const selectedEquipment=orgEquipment.find(x=>x.id===form.equipment_id); payload = {...payload,code:form.code?.trim().toUpperCase(),name:form.name?.trim(),address:form.address?.trim()||null,site_id:selectedEquipment?.site_id||form.site_id||null,unit_id:null,service_id:null,equipment_id:form.equipment_id||null};
      } else if (modal === "movement") {
        table = "stock_movements"; payload = {...payload,product_id:form.product_id,warehouse_id:form.warehouse_id,movement_type:form.movement_type,quantity:Number(form.quantity),note:form.note||null,created_by:session?.user?.id};
      }
      if (table) { if(modal==="warehouse"){const query=editingId?supabase!.from(table).update(payload).eq("id",editingId).eq("company_id",company.id).select("id").single():supabase!.from(table).insert(payload).select("id").single();const {data,error}=await query;if(error)throw error;const {error:configError}=await supabase.rpc("save_warehouse_configuration",{p_company_id:company.id,p_warehouse_id:data.id,p_service_ids:warehouseServiceIds,p_unit_ids:warehouseUnitIds,p_user_ids:warehouseUserIds});if(configError)throw configError;}else{const query=editingId?supabase!.from(table).update(payload).eq("id",editingId).eq("company_id",company.id):supabase!.from(table).insert(payload);const {error}=await query;if(error)throw error;} }
      await loadWorkspace(company.id);
      setModal(null); setForm({}); setEditingId(null);
      flash("success",modal==="product"?t.productSaved:t.save+" ✓");
    } catch (e:any) { flash("error",e.message); }
    finally { setBusy(false); }
  }

  async function saveCompanySettings(e:FormEvent) {
    e.preventDefault();if(!supabase||!company||!isAdmin)return;setBusy(true);
    try{
      const payload={name:settingsForm.name?.trim(),legal_name:settingsForm.legal_name?.trim()||null,tax_number:settingsForm.tax_number?.trim()||null,phone:settingsForm.phone?.trim()||null,email:settingsForm.email?.trim()||null,address:settingsForm.address?.trim()||null,city:settingsForm.city?.trim()||null,country:settingsForm.country?.trim()||"Algeria",currency_code:settingsForm.currency_code||"DZD"};
      const {data,error}=await supabase!.from("companies").update(payload).eq("id",company.id).select("id,name,currency_code,legal_name,tax_number,phone,email,address,city,country,brand_display_name,brand_logo_url,brand_primary_color,brand_secondary_color,brand_accent_color,custom_domain,custom_domain_status").single();
      if(error)throw error;setCompany(data as Company);flash("success","Paramètres SOPHAL enregistrés.");
    }catch(e:any){flash("error",e.message)}finally{setBusy(false)}
  }

  async function saveWhiteLabel(e:FormEvent) {
    e.preventDefault();if(!supabase||!company||!isAdmin)return;setBusy(true);
    try{
      let logoUrl=settingsForm.brand_logo_url||null;
      if(brandLogoFile){
        if(!["image/png","image/jpeg","image/webp"].includes(brandLogoFile.type))throw new Error("Logo: utilisez PNG, JPG ou WebP.");
        if(brandLogoFile.size>2*1024*1024)throw new Error("Logo: taille maximale 2 Mo.");
        const extension=brandLogoFile.type==="image/jpeg"?"jpg":brandLogoFile.type==="image/webp"?"webp":"png";
        const path=company.id+"/logo-"+Date.now()+"."+extension;
        const {error:uploadError}=await supabase.storage.from("company-branding").upload(path,brandLogoFile,{contentType:brandLogoFile.type,upsert:false,cacheControl:"31536000"});
        if(uploadError)throw uploadError;
        logoUrl=supabase.storage.from("company-branding").getPublicUrl(path).data.publicUrl;
      }
      const rawDomain=(settingsForm.custom_domain||"").trim().toLowerCase().replace(/^https?:\/\//,"").replace(/\/$/,"");
      if(rawDomain&&!/^(?=.{4,253}$)([a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$/.test(rawDomain))throw new Error("Entrez un domaine valide, sans https:// ni chemin.");
      const domainChanged=rawDomain!==(company.custom_domain||"");
      const payload={brand_display_name:settingsForm.brand_display_name?.trim()||null,brand_logo_url:logoUrl,brand_primary_color:settingsForm.brand_primary_color||"#315FAE",brand_secondary_color:settingsForm.brand_secondary_color||"#1E3A5F",brand_accent_color:settingsForm.brand_accent_color||"#38A6A0",custom_domain:rawDomain||null,custom_domain_status:rawDomain?(domainChanged?"pending":(company.custom_domain_status||"pending")):"not_configured"};
      const {data,error}=await supabase!.from("companies").update(payload).eq("id",company.id).select("id,name,currency_code,legal_name,tax_number,phone,email,address,city,country,brand_display_name,brand_logo_url,brand_primary_color,brand_secondary_color,brand_accent_color,custom_domain,custom_domain_status").single();
      if(error)throw error;setCompany(data as Company);setSettingsForm(v=>({...v,brand_logo_url:logoUrl||"",custom_domain:rawDomain,custom_domain_status:payload.custom_domain_status}));setBrandLogoFile(null);flash("success",lang==="ar"?"تم حفظ الهوية البصرية للشركة.":lang==="en"?"Company branding saved.":"Identité visuelle de l'entreprise enregistrée.");
    }catch(error:any){flash("error",error.message||"Impossible d'enregistrer la marque.");}finally{setBusy(false);}
  }

  async function signOut() {
    if (supabase) await supabase.auth.signOut();
    setSession(null); setCompany(null); setProducts([]); setMembers([]); setCurrentRole("viewer"); setIsAdmin(false);
  }

  async function refreshTeam(){if(!supabase||!company)return;const team=await supabase.rpc("list_company_users_with_names",{p_company_id:company.id});if(team.error)flash("error",team.error.message);else setMembers((team.data??[]).filter((m:any)=>String(m.email||"").toLowerCase()!=="gnnamine@gmail.com"));}

  function playScanFeedback(){
    // Audible ascending three-note chime; resume audio after camera interaction.
    try{
      const AudioContextCtor=window.AudioContext||(window as any).webkitAudioContext;
      if(AudioContextCtor){
        const ctx=new AudioContextCtor();
        void ctx.resume().then(()=>{
          const now=ctx.currentTime;
          [880,1175,1568].forEach((frequency,index)=>{
            const start=now+index*0.105;
            const oscillator=ctx.createOscillator();
            const gain=ctx.createGain();
            const filter=ctx.createBiquadFilter();
            oscillator.type="triangle";
            oscillator.frequency.setValueAtTime(frequency,start);
            filter.type="lowpass";filter.frequency.setValueAtTime(3200,start);
            gain.gain.setValueAtTime(0.0001,start);
            gain.gain.exponentialRampToValueAtTime(0.78,start+0.012);
            gain.gain.exponentialRampToValueAtTime(0.0001,start+0.30);
            oscillator.connect(filter);filter.connect(gain);gain.connect(ctx.destination);
            oscillator.start(start);oscillator.stop(start+0.32);
          });
          window.setTimeout(()=>{void ctx.close();},850);
        }).catch(()=>{void ctx.close();});
      }
    }catch{}
    try{if("vibrate" in navigator)navigator.vibrate([140,55,160,55,220]);}catch{}
  }

  async function handleScannedCode(code:string){
    playScanFeedback();
    const clean=(value:any)=>String(value??"").normalize("NFKC").replace(/[\u200B-\u200D\u2060\uFEFF]/g,"").replace(/[\u0000-\u001F\u007F]/g,"").trim();
    const raw=clean(code);
    if(!raw||!company||!supabase)return;
    const candidates:string[]=[raw];
    const add=(value:any)=>{const v=clean(value);if(v&&!candidates.includes(v))candidates.push(v);};
    // Decode SOPHAL-EQ:<tag> QR labels before attempting URL parsing.
    try{add(decodeURIComponent(raw));}catch{}
    const first=candidates[0];
    const payloadPrefix=first.match(/^(?:SOPHAL|ENGINEERING)[-_ ]?(?:EQ|EQUIPMENT)\s*[:#|/-]\s*(.+)$/i);
    if(payloadPrefix)add(payloadPrefix[1]);
    for(const value of [...candidates]){
      try{
        const url=new URL(value,window.location.origin);
        for(const key of ["equipment_id","equipmentId","equipment","equipment_tag","equipmentTag","source_equipment_uuid","product_id","productId","product","sku","part","part_number","partNumber","barcode","manufacturer_reference","manufacturerReference","id"])
          add(url.searchParams.get(key));
        const equipmentPath=url.pathname.match(/\/(?:equipment|equipments)\/([^/]+)/i);
        const productPath=url.pathname.match(/\/(?:product|products|part|parts)\/([^/]+)/i);
        if(equipmentPath)add(decodeURIComponent(equipmentPath[1]));
        if(productPath)add(decodeURIComponent(productPath[1]));
      }catch{}
    }
    for(const value of [...candidates]){
      try{
        const parsed=JSON.parse(value);
        for(const key of ["equipment_id","equipmentId","equipment_tag","equipmentTag","equipment","source_equipment_uuid","engineering_legacy_id","product_id","productId","sku","part_number","partNumber","manufacturer_reference","manufacturerReference","barcode","id"])
          add(parsed?.[key]);
      }catch{}
    }
    const normalized=[...new Set(candidates.map(clean).filter(Boolean))];
    const norm=(value:any)=>clean(value).toLocaleLowerCase().replace(/[\s\u00A0]+/g,"");
    const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
    let equipmentMatch:any=null;
    const equipmentSelect="id,equipment_tag,name";
    for(const candidate of normalized){
      if(uuid.test(candidate)){
        for(const field of ["id","source_equipment_uuid"]){
          const result=await supabase.from("org_equipment").select(equipmentSelect).eq("company_id",company.id).eq(field,candidate).limit(1).maybeSingle();
          if(result.error)throw result.error;
          if(result.data){equipmentMatch=result.data;break;}
        }
      }
      if(!equipmentMatch){
        const result=await supabase.from("org_equipment").select(equipmentSelect).eq("company_id",company.id).ilike("equipment_tag",candidate).limit(1).maybeSingle();
        if(result.error)throw result.error;
        if(result.data)equipmentMatch=result.data;
      }
      if(!equipmentMatch&&/^\d+$/.test(candidate)){
        const result=await supabase.from("org_equipment").select(equipmentSelect).eq("company_id",company.id).eq("engineering_legacy_id",Number(candidate)).limit(1).maybeSingle();
        if(result.error)throw result.error;
        if(result.data)equipmentMatch=result.data;
      }
      if(equipmentMatch)break;
    }
    if(equipmentMatch){setScanChoice({type:"equipment",id:equipmentMatch.id,code:equipmentMatch.equipment_tag,name:equipmentMatch.name});setScannerOpen(false);return;}
    let productMatch:any=(products||[]).find((p:any)=>["id","sku","barcode","part_number","manufacturer_reference","alternative_part_number"].some(field=>p?.[field]!=null&&normalized.some(candidate=>norm(candidate)===norm(p[field]))));
    if(!productMatch){
      for(const candidate of normalized){
        for(const field of ["part_number","manufacturer_reference","alternative_part_number"]){
          const detail=await supabase.from("spare_part_details").select("product_id").eq("company_id",company.id).ilike(field,candidate).not("product_id","is",null).limit(1).maybeSingle();
          if(detail.error)throw detail.error;
          if(detail.data?.product_id){
            const product=await supabase.from("products").select("id,sku,name,barcode").eq("company_id",company.id).eq("id",detail.data.product_id).limit(1).maybeSingle();
            if(product.error)throw product.error;
            if(product.data){productMatch=product.data;break;}
          }
        }
        if(productMatch)break;
        for(const field of ["sku","barcode"]){
          const result=await supabase.from("products").select("id,sku,name,barcode").eq("company_id",company.id).ilike(field,candidate).limit(1).maybeSingle();
          if(result.error)throw result.error;
          if(result.data){productMatch=result.data;break;}
        }
        if(productMatch)break;
      }
    }
    if(productMatch){setScanChoice({type:"spare",id:productMatch.id,code:productMatch.sku||raw,name:productMatch.name});setScannerOpen(false);return;}
    setSearch(raw);setPage("spareParts");setScannerOpen(false);
    flash("error",lang==="ar"?"لم يتم العثور على قطعة أو معدة بهذا الرمز":lang==="en"?"No spare part or equipment matches this code":"Aucune pièce ou équipement ne correspond à ce code");
  }

  const accessFor = (key:string) => {
    const p=modulePermissions[key]||{};
    const scopeRequired=!["users","settings"].includes(key);
    const scopeAllows=(action:string)=>!scopeRequired||myScopeAssignments.some((x:any)=>x[`can_${action}`]===true);
    const canView=isAdmin||(p.can_view===true&&scopeAllows("view"));
    const allowed=(permission:string,scopeAction:string)=>isAdmin||(canView&&p[permission]===true&&scopeAllows(scopeAction));
    return {canView,canCreate:allowed("can_create","create"),canEdit:allowed("can_edit","edit"),canDelete:allowed("can_delete","delete"),canApprove:allowed("can_approve","approve"),canIssue:allowed("can_issue","issue"),canReceive:allowed("can_receive","receive"),canTransfer:allowed("can_transfer","transfer"),canInventory:allowed("can_inventory","inventory"),isAdmin};
  };
  const assignedContext = useMemo(()=>resolveAssignedContext(myScopeAssignments,{sites:orgSites,services:orgServices,units:orgUnits,equipment:orgEquipment,warehouses}),[myScopeAssignments,orgSites,orgServices,orgUnits,orgEquipment,warehouses]);
  const defaultWarehouseId=assignedContext.values.warehouse_id||(warehouses.length===1?warehouses[0].id:"");
  const canManageUsers = isAdmin;
  const isDemoSession = session?.user?.is_anonymous === true;
  const isFieldMobileUser=isMobileViewport&&["technician","shift_leader","shiftleader","shift leader","warehouse_manager","storekeeper","helper","civil_work_technician"].includes(String(currentRole||"").toLowerCase().replace(/-/g,"_"));
  const canViewEngineeringPage=(key:string)=>accessFor(key).canView;
  const canViewNavigationItem=(item:(typeof nav)[number])=>{
    if(ENGINEERING_MODULE_KEYS.includes(item.id as (typeof ENGINEERING_MODULE_KEYS)[number]))return canViewEngineeringPage(item.id);
    if(item.id==="ownerCenter")return session?.user?.id==="710901a9-7967-45ab-8e5a-038da8081ce2";
    if(isDemoSession&&["users","organization","settings","ownerCenter"].includes(item.id))return false;
    if(isDemoSession&&item.id==="projects")return true;
    if(item.id==="dashboard")return true;
    if(item.id==="equipment")return accessFor("equipment").canView||["owner","admin","director","manager","supervisor","shift_leader","technician"].includes(currentRole);
    if(item.id==="users")return isAdmin||canManageUsers;
    if(item.id==="organization")return isAdmin;
    if(item.id==="settings")return isAdmin||modulePermissions.settings?.can_view===true;
    if(isAdmin)return true;
    if(item.id==="projects")return accessFor("projects").canView;
    if(item.id==="warehouseMap")return accessFor("locations").canView;
    if(item.id==="controlCenter")return accessFor("reports").canView;
    if(item.id==="mobileAssistant")return accessFor("requests").canView;
    return accessFor(item.id).canView;
  };
  const mobileFieldPages=["mobileAssistant"];
  const visibleNav = isFieldMobileUser
    ? nav.filter(item=>mobileFieldPages.includes(item.id)&&canViewNavigationItem(item))
    : nav.filter(canViewNavigationItem);
  const visiblePageIds=visibleNav.map(item=>item.id).join("|");
  const activeNavGroup=visibleNav.find(item=>item.id===page)?.group;
  useEffect(()=>{if(activeNavGroup)setExpandedNavGroups(previous=>previous.has(activeNavGroup)?previous:new Set([...previous,activeNavGroup]));},[activeNavGroup]);
  useEffect(()=>{if(company&&!visibleNav.some(item=>item.id===page)){setPage((visibleNav[0]?.id||"dashboard") as Page);}},[company?.id,page,visiblePageIds,hasProjectAccess,isFieldMobileUser]);
  const title = page==="ownerCenter" ? t.ownerCenter : t[page];
  const money = (value:number) => new Intl.NumberFormat(lang==="en"?"en-US":lang==="ar"?"ar-DZ":"fr-DZ",{style:"currency",currency:company?.currency_code||"DZD",maximumFractionDigits:0}).format(value||0);
  if (!isSupabaseConfigured) return <div className={"config-screen theme-"+theme}><div className="auth-card"><div className="brand-mark"><Boxes size={26}/></div><h1>SOPHAL GMAO</h1><p>{t.configError}</p><code>VITE_SUPABASE_URL<br/>VITE_SUPABASE_PUBLISHABLE_KEY</code></div></div>;
  if (loading) return <div className={"loading-screen sophal-loading theme-"+theme} dir={rtl?"rtl":"ltr"}>
    <div className="loading-orbit loading-orbit-one"/><div className="loading-orbit loading-orbit-two"/>
    <div className="loading-brand-mark"><img src="/stock-pro/pwa-icon.svg?v=5" alt="SOPHAL GMAO"/></div>
    <span className="loading-kicker">SOPHAL GMAO · PLATEFORME INTÉGRÉE</span>
    <h1>SOPHAL <em>GMAO</em></h1>
    <p>{lang==="ar"?"منصة موحدة لإدارة الصيانة والمخزون":lang==="en"?"Unified maintenance & stock management platform":"Plateforme unifiée de maintenance et de gestion de stock"}</p>
    <div className="loading-progress"><i/></div><span className="loading-status">{t.loading}</span>
  </div>;

  if (recoveryMode && session) return <div className={"auth-screen theme-"+theme} dir={rtl?"rtl":"ltr"}>
    <div className="auth-visual"><div className="auth-brand"><span className="brand-mark app-brand-mark">{brandLogo?<img className="app-brand-image" src={brandLogo} alt="SOPHAL GMAO"/>:<Building2 size={24} aria-hidden="true"/>}</span><b>SOPHAL GMAO</b></div><div className="visual-copy"><span className="eyebrow">SÉCURITÉ SOPHAL GMAO</span><h1>Réinitialisez votre mot de passe.</h1><p>Choisissez un nouveau mot de passe sécurisé pour votre accès SOPHAL GMAO.</p></div></div>
    <div className="auth-panel"><form className="auth-form" onSubmit={saveRecoveredPassword}><span className="eyebrow">RÉINITIALISATION</span><h2>Nouveau mot de passe</h2><p>Utilisez au moins 8 caractères.</p><label>Nouveau mot de passe<input type="password" value={newPassword} onChange={e=>setNewPassword(e.target.value)} required minLength={8} autoComplete="new-password"/></label><button type="submit" className="primary-btn full" disabled={busy}>{busy?"Mise à jour…":"Enregistrer le nouveau mot de passe"}</button><button type="button" className="text-btn" onClick={()=>void signOut()}>Annuler et se déconnecter</button><div className="secure-note"><ShieldCheck size={15}/> Réinitialisation sécurisée · Supabase Auth</div></form></div>
    {notice&&<div className={"toast "+notice.type}>{notice.text}</div>}
  </div>;

  if (!session) return <div className={"auth-screen theme-"+theme} dir={rtl?"rtl":"ltr"}>
    <div className="auth-visual"><div className="auth-brand"><span className="brand-mark app-brand-mark">{brandLogo?<img className="app-brand-image" src={brandLogo} alt="SOPHAL GMAO"/>:<Building2 size={24} aria-hidden="true"/>}</span><b>SOPHAL GMAO</b></div><div className="visual-copy"><span className="eyebrow">{lang==="ar"?"الصيانة · قطع الغيار · مراقبة المخزون":"MAINTENANCE · ENGINEERING · STOCK CONTROL"}</span><h1>{lang==="ar"?"تحكم موحّد في الصيانة والمخزون.":"Toute votre maintenance, dans un seul espace."}</h1><p>{lang==="ar"?"منصة موحدة لإدارة الصيانة والمعدات وقطع الغيار.":"La plateforme intégrée pour l'Engineering, les équipements et les pièces de rechange."}</p><div className="visual-stats"><div><b>01</b><span>Engineering</span></div><div><b>02</b><span>Équipements</span></div><div><b>03</b><span>Magasin</span></div></div></div><div className="visual-footer">SOPHAL GMAO · {new Date().getFullYear()}</div></div>
    <style>{`.auth-username-field{position:relative}.auth-username-suggestions{position:absolute;z-index:50;top:100%;left:0;right:0;max-height:260px;overflow-y:auto;margin-top:6px;padding:5px;border:1px solid #d8dee9;border-radius:12px;background:#fff;box-shadow:0 12px 30px rgba(15,23,42,.16)}.auth-username-suggestions button{display:flex;width:100%;flex-direction:column;align-items:flex-start;gap:3px;padding:10px 12px;border:0;border-radius:8px;background:transparent;color:#172033;text-align:left;cursor:pointer}.auth-username-suggestions button:hover,.auth-username-suggestions button:focus{background:#eef3fb;outline:none}.auth-username-suggestions small{color:#64748b;font-size:12px}`}</style>
    <div className="auth-panel"><div className="lang-switch"><Languages size={16}/><select value={lang} onChange={e=>setLang(e.target.value as Lang)}><option value="fr">Français</option><option value="en">English</option><option value="ar">العربية</option></select></div><form className="auth-form" onSubmit={submitAuth}><span className="eyebrow">{authMode==="login"?"ESPACE SÉCURISÉ":"NOUVEAU COMPTE"}</span><h2>{authMode==="login"?"Connexion SOPHAL GMAO":t.signup}</h2><p>Connectez-vous à SOPHAL GMAO.</p><div className="auth-username-field"><label>{authMode==="login"?"Nom Prénom ou e-mail propriétaire":t.email}<input type={authMode==="login"?"text":"email"} value={email} onChange={e=>handleUsernameChange(e.target.value)} onFocus={()=>{if(usernameSuggestions.length) setUsernameSuggestionsOpen(true);}} onBlur={()=>{window.setTimeout(()=>setUsernameSuggestionsOpen(false),160);}} required autoComplete={authMode==="login"?"username":"email"} placeholder={authMode==="login"?"Tapez les premières lettres de votre nom":undefined} aria-autocomplete="list" aria-expanded={usernameSuggestionsOpen} aria-controls="auth-username-suggestions"/></label>{usernameSuggestionsOpen&&usernameSuggestions.length>0&&<div id="auth-username-suggestions" className="auth-username-suggestions" role="listbox" aria-label="Suggestions de noms d'utilisateur">{usernameSuggestions.map((username)=><button key={username} type="button" role="option" aria-selected={email===username} onMouseDown={e=>e.preventDefault()} onClick={()=>chooseUsernameSuggestion(username)}><span>{username}</span><small>Choisir ce nom d’utilisateur</small></button>)}</div>}</div><label>{t.password}<input type="password" value={password} onChange={e=>setPassword(e.target.value)} required minLength={authMode==="login"?4:8} autoComplete={authMode==="login"?"current-password":"new-password"}/></label>{authMode==="login"&&<><p className="auth-help">Employés : Nom Prénom + matricule (4 chiffres) lors du premier accès, puis votre mot de passe personnel. Propriétaire : adresse e-mail + mot de passe.</p><button type="button" className="text-btn" onClick={()=>void sendPasswordReset()} disabled={busy}>Mot de passe oublié ? (propriétaire)</button></>}<button type="submit" className="primary-btn full" disabled={busy}>{busy?t.loading:authMode==="login"?"Se connecter":t.signup}</button>{inviteFlow&&<div className="auth-toggle">{authMode==="login"?t.haveAccount:t.login} <button type="button" onClick={()=>setAuthMode(authMode==="login"?"signup":"login")}>{authMode==="login"?t.signup:t.login}</button></div>}
      {!inviteFlow&&<div className="auth-toggle">Accès réservé aux employés et utilisateurs autorisés de SOPHAL.</div>}<div className="secure-note"><ShieldCheck size={15}/> Connexion sécurisée · Supabase Auth</div></form></div>
    {notice&&<div className={"toast "+notice.type}>{notice.text}</div>}
  </div>;

  if (!company) return <div className={"setup-screen theme-"+theme} dir={rtl?"rtl":"ltr"}><div className="setup-card"><span className="brand-mark"><Building2/></span><h1>SOPHAL GMAO</h1><p>{accessPending?(lang==="ar"?"تم تغيير كلمة المرور بنجاح. حسابك الآن بانتظار موافقة المسؤول وتحديد صلاحياتك.":lang==="en"?"Your password is set. Your account is waiting for administrator approval and module permissions.":"Votre mot de passe est défini. Votre compte est en attente de l’approbation de l’administrateur et de l’attribution des permissions."):(lang==="ar"?"حسابك في SOPHAL غير مفعّل. يرجى الاتصال بالمسؤول.":lang==="en"?"Your SOPHAL account is not active. Please contact the administrator.":"Votre compte SOPHAL n’est pas activé. Contactez l’administrateur.")}</p><button className="text-btn" onClick={signOut}>{t.logout}</button></div>{notice&&<div className={"toast "+notice.type}>{notice.text}</div>}</div>;

  return <div className={"app-shell gmao-v2 theme-"+theme+" "+(isFieldMobileUser?"field-mobile-shell":"")} dir={rtl?"rtl":"ltr"} style={{"--company-primary":company?.brand_primary_color||"#315FAE","--company-secondary":company?.brand_secondary_color||"#1E3A5F","--company-accent":company?.brand_accent_color||"#38A6A0"} as any}>
    {mobileNavOpen&&<button type="button" className="mobile-nav-backdrop" aria-label={tr(lang,"Fermer le menu","Close navigation","إغلاق القائمة")} onClick={()=>setMobileNavOpen(false)}/>}
    <aside className={"sidebar "+(mobileNavOpen?"mobile-nav-open":"")}>
      <div className="brand"><span className="brand-mark app-brand-mark">{brandLogo?<img className="app-brand-image" src={brandLogo} alt={company?.brand_display_name||company?.name||"Company logo"}/>:<Building2 size={24} aria-hidden="true"/>}</span><div><b>{company?.brand_display_name||"SOPHAL GMAO"}</b><small>GMAO INTÉGRÉE · SOPHAL</small></div></div>
      <nav id="sophal-primary-navigation" className="sidebar-navigation" aria-label={lang==="ar"?"التنقل الرئيسي":lang==="en"?"Primary navigation":"Navigation principale"}>{(["overview","maintenance","warehouse","performance","administration"] as const).map(group=>{const items=visibleNav.filter(item=>item.group===group);if(!items.length)return null;const groupLabels:Record<string,string>=lang==="ar"?{overview:"الرئيسية",maintenance:"الصيانة والهندسة",warehouse:"المخزون والمخازن",performance:"الأداء والتقارير",administration:"الإدارة والإعدادات"}:lang==="en"?{overview:"OVERVIEW",maintenance:"MAINTENANCE",warehouse:"WAREHOUSE & STOCK",performance:"PERFORMANCE",administration:"ADMINISTRATION"}:{overview:"ESPACE DE TRAVAIL",maintenance:"MAINTENANCE & ENGINEERING",warehouse:"MAGASIN & STOCK",performance:"PILOTAGE & RAPPORTS",administration:"ADMINISTRATION"};const expanded=expandedNavGroups.has(group);return <section className={"nav-group "+(expanded?"is-expanded":"")} key={group}><button type="button" className="nav-group-toggle" aria-expanded={expanded} onClick={()=>setExpandedNavGroups(previous=>{const next=new Set(previous);if(next.has(group))next.delete(group);else next.add(group);return next;})}><span className="nav-group-title">{groupLabels[group]}</span><ChevronDown size={14}/></button>{expanded&&<div className="nav-group-items">{items.map(item=>{const Icon=item.icon;const label=item.id==="engSettings"?tr(lang,"Référentiels techniques","Technical reference data","المرجعيات التقنية"):t[item.id];return <button key={item.id} type="button" title={label} aria-label={label} aria-current={page===item.id?"page":undefined} className={"nav-item "+(page===item.id?"active":"")} onClick={()=>{setPage(item.id);setMobileNavOpen(false);}}><Icon size={18}/><span>{label}</span>{item.id==="stock"&&<i className="nav-dot"/>}</button>})}</div>}</section>})}</nav>
      <div className="sidebar-bottom"><a className="help-card" href="https://wa.me/213540155485" target="_blank" rel="noopener noreferrer" aria-label={tr(lang,"Contacter le support sur WhatsApp","Contact WhatsApp support","التواصل مع الدعم عبر واتساب")}><CircleHelp size={18}/><b>{tr(lang,"Besoin d’aide ?","Need help?","هل تحتاج إلى مساعدة؟")}</b><span>{tr(lang,"Votre gestion, simplifiée.","Your management, simplified.","إدارة أسهل وأبسط.")}</span></a><button className="nav-item" onClick={()=>setLang(lang==="fr"?"en":lang==="en"?"ar":"fr")}><Languages size={18}/><span>{t.language}: {lang.toUpperCase()}</span></button><button className="nav-item" onClick={signOut}><LogOut size={18}/><span>{t.logout}</span></button><div className="user-mini"><div className="avatar">{isDemoSession?"D":(members.find((m:any)=>m.user_id===session.user.id)?.full_name||session.user.user_metadata?.full_name||session.user.email?.split("@")[0]||"Utilisateur").trim().split(/\s+/).slice(0,2).map((v:string)=>v[0]?.toUpperCase()).join("")}</div><div><b>{isDemoSession?"Demo invité":members.find((m:any)=>m.user_id===session.user.id)?.full_name||session.user.user_metadata?.full_name||session.user.email?.split("@")[0]||"Utilisateur"}</b><small>{isDemoSession?"Session de démonstration":session.user.email}</small></div>{!isDemoSession&&<Settings size={16}/>}</div></div>
    </aside>
    <main className="main-area">
      <header className="topbar"><button type="button" className="mobile-nav-trigger" title={mobileNavOpen?tr(lang,"Fermer le menu","Close navigation","إغلاق القائمة"):tr(lang,"Ouvrir le menu","Open navigation","فتح القائمة")} aria-label={mobileNavOpen?tr(lang,"Fermer le menu","Close navigation","إغلاق القائمة"):tr(lang,"Ouvrir le menu","Open navigation","فتح القائمة")} aria-controls="sophal-primary-navigation" aria-expanded={mobileNavOpen} onClick={()=>setMobileNavOpen(v=>!v)}>{mobileNavOpen?<X size={20}/>:<Menu size={20}/>}</button><div className="mobile-brand"><span className="brand-mark app-brand-mark">{brandLogo?<img className="app-brand-image" src={brandLogo} alt={company?.brand_display_name||company?.name||"Company logo"}/>:<Building2 size={20} aria-hidden="true"/>}</span><b>{company?.brand_display_name||company?.name||"SOPHAL GMAO"}</b></div>{isDemoSession&&<span className="demo-session-badge"><PlayCircle size={14}/> {tr(lang,"MODE DÉMO · DONNÉES FICTIVES","DEMO MODE · SAMPLE DATA","وضع تجريبي · بيانات افتراضية")}</span>}<div className="breadcrumbs">{lang==="ar"?"مساحة العمل":lang==="en"?"Workspace":"Espace de travail"} <span>/</span> <b>{title}</b></div><div className="mobile-user-identity" title={members.find((m:any)=>m.user_id===session.user.id)?.full_name||session.user.user_metadata?.full_name||session.user.email||""}><span className="mobile-user-avatar">{(members.find((m:any)=>m.user_id===session.user.id)?.full_name||session.user.user_metadata?.full_name||session.user.email?.split("@")[0]||"U").trim().split(/\s+/).slice(0,2).map((v:string)=>v[0]?.toUpperCase()).join("")}</span><span className="mobile-user-copy"><b>{members.find((m:any)=>m.user_id===session.user.id)?.full_name||session.user.user_metadata?.full_name||session.user.email?.split("@")[0]||"Utilisateur"}</b><small><i className="mobile-user-online-dot"/>{lang==="ar"?"متصل الآن":lang==="en"?"Online now":"En ligne"}</small></span></div><div className="top-actions">{!isFieldMobileUser&&<><div className="global-search"><Search size={16}/><input placeholder={t.search} value={search} onChange={e=>{const value=e.target.value;setSearch(value);if(!value.trim())setSpareFocusId(null);}}/><kbd>Ctrl / ⌘ K</kbd></div></> }<button type="button" className="icon-btn install-trigger" title={lang==="ar"?"تثبيت التطبيق":lang==="en"?"Install app":"Installer l’application"} aria-label={lang==="ar"?"تثبيت التطبيق":lang==="en"?"Install app":"Installer l’application"} onClick={()=>void installApp()}><Download size={17}/><span>{lang==="ar"?"تثبيت":lang==="en"?"Install":"Installer"}</span></button><button type="button" className="theme-switch" title={theme==="dark"?(lang==="ar"?"الوضع الفاتح":lang==="en"?"Switch to light mode":"Passer en mode clair"):(lang==="ar"?"الوضع الداكن":lang==="en"?"Switch to dark mode":"Passer en mode sombre")} aria-label={theme==="dark"?"Switch to light mode":"Switch to dark mode"} onClick={()=>setTheme(v=>v==="dark"?"light":"dark")}>{theme==="dark"?<Sun size={17}/>:<Moon size={17}/>}<span>{theme==="dark"?(lang==="ar"?"فاتح":lang==="en"?"Light":"Clair"):(lang==="ar"?"داكن":lang==="en"?"Dark":"Sombre")}</span></button><button type="button" className="icon-btn language-trigger" title={lang==="ar"?"تغيير اللغة":lang==="en"?"Change language":"Changer la langue"} aria-label={lang==="ar"?"تغيير اللغة":lang==="en"?"Change language":"Changer la langue"} onClick={()=>setLang(v=>v==="fr"?"en":v==="en"?"ar":"fr")}><Languages size={17}/><span>{lang.toUpperCase()}</span></button>{!isFieldMobileUser&&<button type="button" className="icon-btn" title="Import / Export Excel" aria-label="Import / Export Excel" onClick={()=>setImportExportOpen(true)}><FileSpreadsheet size={18}/></button>} {!isFieldMobileUser&&<button type="button" className="icon-btn scanner-trigger" title={lang==="ar"?"مسح الباركود":lang==="en"?"Scan barcode":"Scanner code-barres"} aria-label={lang==="ar"?"مسح الباركود":lang==="en"?"Scan barcode":"Scanner code-barres"} onClick={()=>setScannerOpen(true)}><ScanBarcode size={18}/><span>{lang==="ar"?"مسح":lang==="en"?"Scan":"Scanner"}</span></button>}<div className="notification-wrap"><button type="button" className={"icon-btn notification-trigger "+(notificationsOpen?"is-open":"")} title={lang==="ar"?"الإشعارات":lang==="en"?"Notifications":"Notifications"} aria-label={lang==="ar"?"الإشعارات":lang==="en"?"Notifications":"Notifications"} aria-expanded={notificationsOpen} onClick={()=>setNotificationsOpen(v=>!v)}><Bell size={18}/>{notifications.some(n=>!n.is_read)&&<i className="notification-badge">{notifications.filter(n=>!n.is_read).length>99?"99+":notifications.filter(n=>!n.is_read).length}</i>}</button>{notificationsOpen&&<><button type="button" className="notification-dismiss" aria-label="Close notifications" onClick={()=>setNotificationsOpen(false)}/><section className="notification-popover"><div className="notification-popover-head"><div><b>{lang==="ar"?"الإشعارات":lang==="en"?"Notifications":"Notifications"}</b><small>{notifications.filter(n=>!n.is_read).length} {lang==="ar"?"غير مقروء":lang==="en"?"unread":"non lues"}</small></div><div className="notification-head-actions"><button type="button" className="gsp-notification-action" onClick={()=>void markAllNotificationsRead()} disabled={!notifications.some(n=>!n.is_read)} title={lang==="ar"?"قراءة الكل":lang==="en"?"Mark all read":"Tout lire"}><CheckCheck size={14}/>{lang==="ar"?"قراءة الكل":lang==="en"?"Mark all read":"Tout lire"}</button><button type="button" className="gsp-notification-action" onClick={()=>void deleteReadNotifications()} title={lang==="ar"?"حذف الإشعارات المقروءة":lang==="en"?"Delete read notifications":"Supprimer les notifications lues"}><Trash2 size={14}/>{lang==="ar"?"حذف المقروءة":lang==="en"?"Delete read":"Supprimer lues"}</button><button type="button" className="gsp-notification-action is-danger" onClick={()=>void deleteAllNotifications()} disabled={!notifications.length} title={lang==="ar"?"حذف جميع الإشعارات":lang==="en"?"Delete all notifications":"Supprimer toutes les notifications"}><Trash2 size={14}/>{lang==="ar"?"حذف الكل":lang==="en"?"Delete all":"Tout supprimer"}</button><button type="button" className="gsp-notification-action is-icon" onClick={()=>setNotificationsMinimized(v=>!v)} title={notificationsMinimized?(lang==="ar"?"توسيع الإشعارات":lang==="en"?"Expand notifications":"Développer les notifications"):(lang==="ar"?"تصغير نافذة الإشعارات":lang==="en"?"Minimize notifications":"Réduire les notifications")} aria-label="Minimize or expand notifications"><ChevronDown size={15} style={{transform:notificationsMinimized?"rotate(180deg)":"none"}}/>{notificationsMinimized?(lang==="ar"?"توسيع":lang==="en"?"Expand":"Développer"):(lang==="ar"?"تصغير":lang==="en"?"Minimize":"Réduire")}</button></div></div>{!notificationsMinimized&&<div className="notification-list">{notifications.length?notifications.map(item=><button type="button" key={item.id} className={"notification-item "+(!item.is_read?"unread":"")} onClick={()=>void markNotificationRead(item)}><span className="notification-item-icon"><Bell size={15}/></span><span className="notification-item-copy"><b>{item.title}</b><small>{item.message}</small><time>{new Date(item.created_at).toLocaleString(lang==="ar"?"ar-DZ":lang==="en"?"en-US":"fr-FR",{dateStyle:"short",timeStyle:"short"})}</time></span>{!item.is_read&&<i className="notification-unread-dot"/>}</button>):<div className="notification-empty"><Bell size={22}/><b>{lang==="ar"?"لا توجد إشعارات":lang==="en"?"You’re all caught up":"Aucune notification"}</b><small>{lang==="ar"?"ستظهر هنا آخر التحديثات":lang==="en"?"New updates will appear here":"Les nouvelles activités apparaîtront ici"}</small></div>}</div>}</section></>}</div><button className="icon-btn mobile-logout" type="button" title={t.logout} aria-label={t.logout} onClick={signOut}><LogOut size={18}/></button><div className="top-avatar">{session.user.email?.slice(0,1).toUpperCase()}</div></div></header>
      {notificationToast&&<div role="status" aria-live="polite" className="gsp-live-notification-toast" style={{position:"fixed",top:"max(82px, env(safe-area-inset-top))",right:"max(16px, env(safe-area-inset-right))",zIndex:2147483000,width:"min(420px, calc(100vw - 32px))",boxSizing:"border-box",display:"flex",alignItems:"flex-start",gap:12,padding:"14px 16px",borderRadius:16,border:"1px solid var(--border, #d9e1ec)",background:"var(--surface, #fff)",color:"var(--text, #182230)",boxShadow:"0 18px 54px rgba(0,0,0,.24)",backdropFilter:"blur(14px)"}}><span style={{width:36,height:36,flex:"0 0 36px",display:"grid",placeItems:"center",borderRadius:11,background:"rgba(49,95,174,.12)",color:"var(--primary, #315FAE)"}}><Bell size={18}/></span><button type="button" onClick={()=>{setNotificationsOpen(true);setNotificationToast(null);}} style={{flex:1,minWidth:0,textAlign:"left",border:0,background:"transparent",color:"inherit",padding:0,cursor:"pointer"}}><strong style={{display:"block",fontSize:13,marginBottom:4}}>{notificationToast.title}</strong><span style={{display:"block",fontSize:12,lineHeight:1.45,opacity:.82,overflowWrap:"anywhere"}}>{notificationToast.message}</span><small style={{display:"block",marginTop:6,opacity:.6}}>SOPHAL GMAO · {new Date(notificationToast.created_at).toLocaleTimeString(lang==="ar"?"ar-DZ":lang==="en"?"en-US":"fr-FR",{hour:"2-digit",minute:"2-digit"})}</small></button><button type="button" aria-label="Fermer la notification" onClick={()=>setNotificationToast(null)} style={{border:0,background:"transparent",color:"inherit",padding:2,cursor:"pointer"}}><X size={16}/></button></div>}
      <div className="page-content">

        {!["settings","users","organization","dashboard","projects"].includes(page)&&!page.startsWith("eng")&&<ProfessionalModuleReport companyId={company.id} company={company} page={page} title={title} lang={lang}/>}
        <Suspense fallback={<ModuleLoading/>}>
        <ModuleErrorBoundary resetKey={page} lang={lang}>
        {page.startsWith("eng")&&<EngineeringApp companyId={company.id} sharedUser={session.user} brandPrimary={company.brand_primary_color} brandAccent={company.brand_accent_color} embedded hideNavigation initialTab={({engDashboard:"dashboard",engSettings:"settings",engPeople:"people",engBreakdowns:"breakdowns",engBreakdownList:"breakdownList",engStats:"stats",engPm:"pm",engOperating:"operating",engParts:"parts",engRequests:"requests",engSop:"sop"} as Record<string,any>)[page]} moduleAccess={ENGINEERING_MODULE_KEYS.includes(page as any) ? accessFor(page) : undefined} stockCompatibilityVisible={accessFor("spareParts").canView || accessFor("equipment").canView} initialEquipmentId={page==="engBreakdowns"?breakdownEquipmentId:null} stockWarehouses={warehouses} stockCategories={categories} myScopes={myScopeAssignments} currentRole={currentRole} stockLang={lang} requestAccess={accessFor("requests")} currency={company.currency_code||"DZD"} theme={theme}/>}
        {page==="ownerCenter"&&session.user.id==="710901a9-7967-45ab-8e5a-038da8081ce2"&&<OwnerControlCenter userId={session.user.id} lang={lang}/>}
        {page==="dashboard"&&<SophalDashboard companyId={company.id} currency={company.currency_code||"DZD"} lang={lang} onNavigate={setPage} visibleModuleIds={visibleNav.map(item=>item.id)}/> }
        {page==="warehouseMap"&&<WarehouseMap companyId={company.id} warehouses={warehouses} lang={lang} access={accessFor("locations")}/>}
         {page==="controlCenter"&&<ControlCenter companyId={company.id} lang={lang} onNavigate={setPage}/>}
         {page==="projects"&&<ProjectManagement companyId={company.id} companyName={company.name} currentUserId={session.user.id} currentRole={currentRole} members={members} myScopes={myScopeAssignments} sites={orgSites} services={orgServices} units={orgUnits} equipment={orgEquipment} access={accessFor("projects")} lang={lang} currency={company.currency_code||"DZD"}/> }

         {page==="warehouses"&&<section className="panel warehouse-management-panel">
  <div className="panel-head">
    <div><h3>{t.warehouses}</h3><p>{warehouses.length} {t.warehouses.toLowerCase()} · {warehouses.filter(w=>w.is_active).length} {tr(lang,"actifs","active","نشطة")}</p></div>
    <div className="panel-head-actions">{accessFor("warehouses").canCreate&&<button type="button" className="primary-btn" onClick={()=>void openWarehouseEditor()}><Plus size={16}/>{tr(lang,"Nouveau magasin","New warehouse","مخزن جديد")}</button>}</div>
  </div>
  <div className="table-search warehouse-search"><Search size={15}/><input aria-label={tr(lang,"Rechercher un magasin","Search warehouses","البحث عن مخزن")} placeholder={tr(lang,"Rechercher par nom, code ou adresse…","Search by name, code or address…","ابحث بالاسم أو الرمز أو العنوان…")} value={search} onChange={e=>setSearch(e.target.value)}/></div>
  {warehouses.filter(w=>[w.name,w.code,w.address].some(v=>String(v||"").toLowerCase().includes(search.trim().toLowerCase()))).length?
    <div className="simple-list">{warehouses.filter(w=>[w.name,w.code,w.address].some(v=>String(v||"").toLowerCase().includes(search.trim().toLowerCase()))).map(w=><div className="simple-row" key={w.id}><span className="list-icon"><Warehouse size={18}/></span><div><b>{w.name}</b><small>{w.code}{w.address?" · "+w.address:""}</small></div><span className="status-pill">{w.is_active?(lang==="ar"?"نشط":lang==="en"?"Active":"Actif"):(lang==="ar"?"غير نشط":lang==="en"?"Inactive":"Inactif")}</span>{(accessFor("warehouses").canEdit||accessFor("warehouses").canDelete)&&<>{accessFor("warehouses").canEdit&&<button className="ops-icon-btn" onClick={()=>editRecord("warehouse",w)} title={tr(lang,"Modifier","Edit","تعديل")}><Settings size={14}/></button>}{accessFor("warehouses").canDelete&&<button className="ops-icon-btn danger-action" onClick={()=>void deleteRecord("warehouses",w)} title={tr(lang,"Supprimer","Delete","حذف")}><Trash2 size={14}/></button>}</>}</div>)}</div>
    :<Empty t={t}/>}
</section>}{page==="stock"&&<section className="panel stock-movements-panel">
  <div className="panel-head">
    <div><h3>{t.stock}</h3><p>{filteredMovements.length} / {movements.length} {t.movements.toLowerCase()}</p></div>
    <div className="panel-head-actions">
      {(accessFor("stock").canReceive||accessFor("stock").canIssue)&&<button type="button" className="primary-btn" onClick={()=>{const canReceive=accessFor("stock").canReceive;setEditingId(null);setForm({product_id:"",warehouse_id:defaultWarehouseId,movement_type:canReceive?"opening":"adjustment_out",quantity:"",note:""});setModal("movement");}}><Plus size={16}/>{tr(lang,"Nouveau mouvement","New movement","حركة جديدة")}</button>}
      <div className="table-search"><Search size={15}/><input aria-label={t.movementSearch} placeholder={t.movementSearch} value={movementSearch} onChange={e=>setMovementSearch(e.target.value)}/><button type="button" className="secondary-btn" onClick={exportMovements} disabled={!filteredMovements.length}>{t.exportMovements}</button></div>
    </div>
  </div>
  {filteredMovements.length?<div className="table-wrap"><table><thead><tr><th>{t.name}</th><th>{t.movementType}</th><th>{t.quantity}</th><th>{t.warehouse}</th><th>{t.dateLabel}</th></tr></thead><tbody>{filteredMovements.map((m:any)=><tr key={m.id}><td><b>{m.products?.name||"—"}</b><small className="cell-sub">{m.products?.sku}</small></td><td><span className="status-pill">{m.movement_type}</span></td><td>{m.quantity}</td><td>{m.warehouses?.name||"—"}</td><td>{new Date(m.occurred_at).toLocaleDateString()}</td></tr>)}</tbody></table></div>:<Empty t={t}/>}
</section>}{page==="settings"&&<section className="panel notification-preferences"><div className="panel-head"><div><h3>{lang==="ar"?"إعدادات التنبيهات":lang==="en"?"Notification preferences":"Préférences des notifications"}</h3><p>{lang==="ar"?"اختر كيف تريد استقبال تنبيهات المخزون والطلبات":"Choisissez comment recevoir les alertes de stock et les demandes."}</p></div><Bell size={20}/></div><div className="form-grid"><label className="notification-setting-row"><span><b>{lang==="ar"?"صوت التنبيه":lang==="en"?"Notification sound":"Son des notifications"}</b><small>{lang==="ar"?"تشغيل صوت عند وصول تنبيه جديد أثناء فتح التطبيق":"Jouer un son lorsqu'une nouvelle notification arrive dans l'application."}</small></span><input type="checkbox" checked={soundEnabled} onChange={e=>setSoundEnabled(e.target.checked)}/></label><label className="notification-setting-row"><span><b>{lang==="ar"?"إشعارات النظام":lang==="en"?"System notifications":"Notifications système"}</b><small>{lang==="ar"?"إظهار إشعار المتصفح عند وصول تنبيه والتطبيق مفتوح":"Afficher une notification du navigateur lorsque l'application est ouverte."}</small></span><input type="checkbox" checked={desktopNotificationsEnabled&&("Notification" in window)&&Notification.permission==="granted"} onChange={e=>{if(e.target.checked)void enableDesktopNotifications();else setDesktopNotificationsEnabled(false)}}/></label><div className="span-2 modal-actions"><button type="button" className="secondary-btn" onClick={playNotificationSound}>{lang==="ar"?"تجربة الصوت":lang==="en"?"Test sound":"Tester le son"}</button>{!("Notification" in window)||Notification.permission!=="granted"?<button type="button" className="primary-btn" onClick={()=>void enableDesktopNotifications()}>{lang==="ar"?"السماح بإشعارات المتصفح":lang==="en"?"Allow browser notifications":"Autoriser les notifications navigateur"}</button>:<span className="status-pill positive">{lang==="ar"?"إذن الإشعارات ممنوح":lang==="en"?"Browser permission granted":"Autorisation accordée"}</span>}<button type="button" className={pushEnabled?"secondary-btn":"primary-btn"} disabled={pushBusy||!company||!session} onClick={()=>void(pushEnabled?disablePushNotifications():enablePushNotifications())}>{pushBusy?(lang==="ar"?"جارٍ التفعيل...":"Activation..."):pushEnabled?(lang==="ar"?"إيقاف إشعارات الخلفية":lang==="en"?"Disable background push":"Désactiver le Push arrière-plan"):(lang==="ar"?"تفعيل حتى والتطبيق مغلق":lang==="en"?"Enable when app is closed":"Activer même application fermée")}</button><p className="span-2 notification-push-help">{lang==="ar"?"ثبت التطبيق على الهاتف واسمح بالإشعارات. ستصلك التنبيهات حتى عندما يكون التطبيق مغلقاً، إذا كان الجهاز متصلاً بالإنترنت.":lang==="en"?"Install the app and allow notifications. Push alerts can arrive while the app is closed when your device is online.":"Installez l'application et autorisez les notifications. Les alertes Push peuvent arriver même lorsque l'application est fermée, si l'appareil est connecté à Internet."}</p></div></div></section>}
        
        {page==="settings"&&isAdmin&&<section className="panel white-label-panel"><div className="panel-head"><div><h3>{lang==="ar"?"الهوية البصرية White Label":lang==="en"?"White Label · Brand identity":"White Label · Identité visuelle"}</h3><p>{lang==="ar"?"خصص شعار شركتك واسمها وألوان واجهة التطبيق والدومين الخاص.":lang==="en"?"Customize your company's logo, display name, app colors and custom domain.":"Personnalisez le logo, le nom affiché, les couleurs de l'application et votre domaine."}</p></div><ShieldCheck size={21}/></div><form className="form-grid" onSubmit={saveWhiteLabel}><label>{lang==="ar"?"اسم العرض داخل التطبيق":lang==="en"?"Application display name":"Nom affiché dans l'application"}<input value={settingsForm.brand_display_name||""} onChange={e=>setSettingsForm({...settingsForm,brand_display_name:e.target.value})} placeholder={company?.name||"Votre entreprise"}/></label><label>{lang==="ar"?"شعار الشركة (PNG/JPG/WebP)":lang==="en"?"Company logo (PNG/JPG/WebP)":"Logo de l'entreprise (PNG/JPG/WebP)"}<input type="file" accept="image/png,image/jpeg,image/webp" onChange={e=>setBrandLogoFile(e.target.files?.[0]||null)}/><small>{brandLogoFile?brandLogoFile.name:(lang==="ar"?"الحد الأقصى 2 ميغابايت":"Maximum 2 MB")}</small></label>{settingsForm.brand_logo_url&&<div className="white-label-logo-preview"><img src={settingsForm.brand_logo_url} alt="Logo actuel"/><span>{lang==="ar"?"الشعار الحالي":lang==="en"?"Current logo":"Logo actuel"}</span></div>}<label className="white-label-color">{lang==="ar"?"اللون الرئيسي":lang==="en"?"Primary color":"Couleur principale"}<input type="color" value={settingsForm.brand_primary_color||"#315FAE"} onChange={e=>setSettingsForm({...settingsForm,brand_primary_color:e.target.value})}/></label><label className="white-label-color">{lang==="ar"?"اللون الثانوي":lang==="en"?"Secondary color":"Couleur secondaire"}<input type="color" value={settingsForm.brand_secondary_color||"#1E3A5F"} onChange={e=>setSettingsForm({...settingsForm,brand_secondary_color:e.target.value})}/></label><label className="white-label-color">{lang==="ar"?"لون التمييز":lang==="en"?"Accent color":"Couleur d'accent"}<input type="color" value={settingsForm.brand_accent_color||"#38A6A0"} onChange={e=>setSettingsForm({...settingsForm,brand_accent_color:e.target.value})}/></label><label className="span-2">{lang==="ar"?"الدومين الخاص بالشركة":lang==="en"?"Company custom domain":"Domaine personnalisé de l'entreprise"}<input value={settingsForm.custom_domain||""} onChange={e=>setSettingsForm({...settingsForm,custom_domain:e.target.value})} placeholder="stock.monsociete.com"/></label><div className="span-2 white-label-domain-help"><b>{lang==="ar"?"حالة الدومين:":lang==="en"?"Domain status:":"État du domaine :"}</b> <span className={"status-pill "+(settingsForm.custom_domain_status==="verified"?"positive":"")}>{settingsForm.custom_domain?(settingsForm.custom_domain_status==="verified"?"Verified / Vérifié":lang==="ar"?"في انتظار الربط":lang==="en"?"Pending connection":"En attente de connexion"):(lang==="ar"?"غير مهيأ":lang==="en"?"Not configured":"Non configuré")}</span><small>{lang==="ar"?"بعد الحفظ، أضف الدومين في Cloudflare Pages واربط DNS مع gestion-stock-pro.pages.dev. لن يصبح فعالاً قبل التحقق من DNS وSSL.":lang==="en"?"After saving, add the domain in Cloudflare Pages and point its DNS to sophal-gmao.pages.dev. It becomes active only after DNS and SSL verification.":"Après l'enregistrement, ajoutez le domaine dans Cloudflare Pages et pointez son DNS vers sophal-gmao.pages.dev. Il ne sera actif qu'après validation DNS et SSL."}</small></div><div className="span-2 modal-actions"><button type="submit" className="primary-btn" disabled={busy}>{busy?t.loading:(lang==="ar"?"حفظ الهوية البصرية":lang==="en"?"Save branding":"Enregistrer l'identité visuelle")}</button></div></form></section>}
        {page==="settings"&&isAdmin&&<section className="panel"><div className="panel-head"><div><h3>{lang==="ar"?"إعدادات الشركة":lang==="en"?"Company settings":"Paramètres de l'entreprise"}</h3><p>{lang==="ar"?"المعلومات القانونية وبيانات الاتصال المستخدمة في الوثائق المطبوعة":lang==="en"?"Legal details and contact information used on printed documents":"Informations légales et coordonnées utilisées sur les documents imprimés"}</p></div></div><form className="form-grid" onSubmit={saveCompanySettings}><label>{lang==="ar"?"الاسم التجاري":lang==="en"?"Company name":"Nom commercial"}<input value={settingsForm.name||""} onChange={e=>setSettingsForm({...settingsForm,name:e.target.value})} required/></label><label>{lang==="ar"?"الاسم القانوني":lang==="en"?"Legal name":"Raison sociale"}<input value={settingsForm.legal_name||""} onChange={e=>setSettingsForm({...settingsForm,legal_name:e.target.value})}/></label><label>{lang==="ar"?"الرقم الجبائي":lang==="en"?"Tax ID":"NIF / Identifiant fiscal"}<input value={settingsForm.tax_number||""} onChange={e=>setSettingsForm({...settingsForm,tax_number:e.target.value})}/></label><label>{lang==="ar"?"الهاتف":lang==="en"?"Phone":"Téléphone"}<input value={settingsForm.phone||""} onChange={e=>setSettingsForm({...settingsForm,phone:e.target.value})}/></label><label>{lang==="ar"?"البريد الإلكتروني":lang==="en"?"Email":"E-mail"}<input type="email" value={settingsForm.email||""} onChange={e=>setSettingsForm({...settingsForm,email:e.target.value})}/></label><label>{lang==="ar"?"المدينة":lang==="en"?"City":"Ville"}<input value={settingsForm.city||""} onChange={e=>setSettingsForm({...settingsForm,city:e.target.value})}/></label><label className="span-2">{lang==="ar"?"العنوان":lang==="en"?"Address":"Adresse"}<input value={settingsForm.address||""} onChange={e=>setSettingsForm({...settingsForm,address:e.target.value})}/></label><label>{lang==="ar"?"البلد":lang==="en"?"Country":"Pays"}<input value={settingsForm.country||"Algeria"} onChange={e=>setSettingsForm({...settingsForm,country:e.target.value})}/></label><label>{lang==="ar"?"العملة":lang==="en"?"Currency":"Devise"}<select value={settingsForm.currency_code||"DZD"} onChange={e=>setSettingsForm({...settingsForm,currency_code:e.target.value})}><option value="DZD">DZD · Dinar algérien</option><option value="EUR">EUR · Euro</option><option value="USD">USD · Dollar américain</option></select></label><div className="span-2 modal-actions"><button type="submit" className="primary-btn" disabled={busy}>{busy?t.loading:t.save}</button></div></form></section>}
        {(page==="users"||page==="organization")&&canManageUsers&&<><UserManagement companyId={company.id} currentUserId={session.user.id} currentRole={currentRole} onlineUsers={onlineTeamUsers} members={members} myScopes={myScopeAssignments} sites={orgSites} units={orgUnits} services={orgServices} warehouses={warehouses} equipment={orgEquipment} onRefresh={()=>void refreshTeam()} onNotice={flash} lang={lang}/>{isAdmin&&<><section className="panel users-central-personnel-panel" style={{marginTop:18}}><div className="panel-head"><div><h3>{tr(lang,"Personnel & compétences","Personnel & competencies","الموظفون والكفاءات")}</h3><p>{tr(lang,"Dossiers RH, matrice de compétences, formations, habilitations et affectations Engineering. Les comptes, rôles et accès restent administrés depuis cette même page centrale.","HR records, competency matrix, training, authorizations and Engineering assignments. Accounts, roles and access remain administered from this same central page.","ملفات الموارد البشرية ومصفوفة الكفاءات والتكوينات والتأهيلات وتعيينات الهندسة. الحسابات والأدوار والصلاحيات تدار من نفس الصفحة المركزية.")}</p></div></div><EngineeringApp companyId={company.id} sharedUser={session.user} embedded initialTab="people" hideNavigation theme={theme} stockLang={lang} brandPrimary={company.brand_primary_color} brandAccent={company.brand_accent_color} currency={company.currency_code||"DZD"}/><PersonnelCompetencies companyId={company.id} lang={lang}/></section><section className="panel users-central-personnel-panel" style={{marginTop:18}}><div className="panel-head"><div><h3>{tr(lang,"Organisation & affectations","Organization & assignments","الهيكل التنظيمي والتعيينات")}</h3><p>{tr(lang,"Structure de l’entreprise et rattachements. Les autorisations individuelles restent centralisées dans le panneau Utilisateurs.","Company structure and hierarchy. Individual access permissions remain centralized in the Users panel.","هيكل المؤسسة والارتباطات. تبقى صلاحيات الوصول الفردية مركزية في قسم المستخدمين.")}</p></div></div><OrganizationManagement companyId={company.id} members={members} currentUserId={session.user.id} onNotice={flash} lang={lang} structureOnly/></section></>}</>}
        
        {page==="equipment"&&<EquipmentManagement companyId={company.id} brandLogoUrl={company.brand_logo_url||""} lang={lang} myScopes={myScopeAssignments} equipmentSeed={equipmentSeed} onBackToList={()=>setEquipmentSeed(null)} autoPrintReport={autoPrintEquipmentReport} reportWindow={equipmentReportWindow} onReportPrinted={()=>{setAutoPrintEquipmentReport(false);setEquipmentReportWindow(null);}} access={accessFor("equipment")} canRequestParts={accessFor("requests").canCreate} canReportBreakdown={accessFor("engBreakdowns").canCreate} onReportBreakdown={id=>{setBreakdownEquipmentId(id);setPage("engBreakdowns");}} onRequestParts={id=>{setRequestEquipmentId(id);setPage("requests");}}/>}
        {page==="spareParts"&&<SpareParts companyId={company.id} products={products} categories={categories} warehouses={warehouses} myScopes={myScopeAssignments} role={currentRole} access={accessFor("spareParts")} lang={lang} searchTerm={search} focusProductId={spareFocusId} onClearFocus={()=>setSpareFocusId(null)} view="parts" onSaved={()=>loadWorkspace(company.id)}/>}
        {page==="mobileAssistant"&&<MobileWarehouseAssistant theme={theme} companyId={company.id} products={products} categories={categories} warehouses={warehouses} myScopes={myScopeAssignments} role={currentRole} access={accessFor("requests")} canRequestParts={accessFor("requests").canCreate} canReportBreakdown={accessFor("engBreakdowns").canCreate} canManageEquipmentParts={accessFor("equipment").canCreate} canDeleteEquipmentParts={accessFor("equipment").canDelete} onReportBreakdown={id=>{setBreakdownEquipmentId(id);setPage("engBreakdowns");}} lang={lang} searchTerm={search} initialEquipmentId={requestEquipmentId} initialProductId={scanProductId} onClearScanContext={()=>{setRequestEquipmentId(null);setScanProductId(null);}} onNavigate={setPage} onSaved={()=>loadWorkspace(company.id)}/>}
        {page==="requests"&&<SpareParts companyId={company.id} products={products} categories={categories} warehouses={warehouses} myScopes={myScopeAssignments} role={currentRole} access={accessFor("requests")} lang={lang} searchTerm={search} view="requests" initialEquipmentId={requestEquipmentId} initialProductId={scanProductId} onClearInitialContext={()=>{setRequestEquipmentId(null);setScanProductId(null);}} onSaved={()=>loadWorkspace(company.id)}/>}
        {(page==="categories"||page==="transfers"||page==="inventory"||page==="locations"||page==="reports")&&<StockOperations page={page} companyId={company.id} defaultWarehouseId={defaultWarehouseId} products={products} categories={categories} warehouses={warehouses} role={currentRole} access={accessFor(page)} money={money} lang={lang} onSaved={()=>loadWorkspace(company.id)}/>}
        </ModuleErrorBoundary>
        </Suspense>
      </div>
      <footer className="app-footer"><span>© {new Date().getFullYear()} SOPHAL GMAO · {tr(lang,"Maintenance & gestion des magasins","Maintenance & warehouse management","الصيانة وإدارة المخازن")}</span><span><ShieldCheck size={14}/> {lang==="ar"?"البيانات محمية بسياسات RLS":lang==="en"?"Data protected by RLS":"Données protégées par RLS"}</span></footer>
    </main>
    <Suspense fallback={null}><StockAIAssistant companyId={company.id} companyName={company.name} lang={lang} page={page} role={currentRole} userId={session.user.id} accessKey={JSON.stringify(myScopeAssignments.map((x:any)=>({scope_type:x.scope_type,scope_id:x.scope_id,can_view:x.can_view})))}/></Suspense>
    <Suspense fallback={null}>{importExportOpen&&company&&<ImportExportCenter companyId={company.id} lang={lang} canImport={isAdmin||modulePermissions.products?.can_create===true||modulePermissions.spareParts?.can_create===true} onClose={()=>setImportExportOpen(false)} onDone={()=>loadWorkspace(company.id)}/>}</Suspense>{scannerOpen&&<BarcodeScanner lang={lang} onDetected={handleScannedCode} onClose={()=>setScannerOpen(false)}/>}{scanChoice&&<ModalPortal><div className="modal-backdrop scan-choice-backdrop" onMouseDown={e=>{if(e.target===e.currentTarget)setScanChoice(null)}} style={{position:"fixed",inset:0,zIndex:2147483000,width:"100vw",height:"100dvh",minHeight:"100svh",display:"grid",placeItems:"center",padding:"max(14px,env(safe-area-inset-top)) 14px max(14px,env(safe-area-inset-bottom))",overflowY:"auto",boxSizing:"border-box"}}><section className="modal-card scan-choice-card" role="dialog" aria-modal="true" style={{position:"relative",top:"auto",left:"auto",right:"auto",bottom:"auto",transform:"none",width:"min(520px,100%)",maxWidth:520,maxHeight:"calc(100dvh - 36px)",margin:"auto",alignSelf:"center",justifySelf:"center",overflowY:"auto",boxSizing:"border-box"}}><div className="modal-head"><div><span className="eyebrow">{lang==="ar"?"تم التعرف على الرمز":lang==="en"?"Code identified":"Code identifié"}</span><h2>{scanChoice.type==="equipment"?(lang==="ar"?"ماذا تريد أن تفعل بهذه المعدة؟":lang==="en"?"What would you like to do with this equipment?":"Que souhaitez-vous faire avec cet équipement ?"):(lang==="ar"?"ماذا تريد أن تفعل بهذه القطعة؟":lang==="en"?"What would you like to do with this spare part?":"Que souhaitez-vous faire avec cette pièce ?")}</h2></div><button className="icon-btn" onClick={()=>setScanChoice(null)}><X size={18}/></button></div><div className="panel" style={{marginBottom:16}}><b>{scanChoice.name}</b><small style={{display:"block",marginTop:5,color:"var(--muted,#64748b)"}}>{scanChoice.code}</small></div><div className="form-grid">{scanChoice.type==="spare"?<><button type="button" className="primary-btn" onClick={()=>{setScanProductId(scanChoice.id);setSpareFocusId(null);setScanChoice(null);setPage("requests");}}><ClipboardCheck size={17}/>{lang==="ar"?"إنشاء طلب لهذه القطعة":lang==="en"?"Create request for this part":"Créer une demande pour cette pièce"}</button><button type="button" className="secondary-btn" onClick={()=>{setSpareFocusId(scanChoice.id);setScanProductId(null);setScanChoice(null);setPage("spareParts");}}><Search size={17}/>{lang==="ar"?"عرض القطعة في القائمة":lang==="en"?"View part in list":"Voir la pièce dans la liste"}</button></>:<><button type="button" className="primary-btn" onClick={()=>{const reportWindow=window.open("about:blank","_blank");setEquipmentReportWindow(reportWindow);setEquipmentSeed(scanChoice.id);setAutoPrintEquipmentReport(true);setScanChoice(null);setPage("equipment");}}><FileSpreadsheet size={17}/>{lang==="ar"?"إنشاء تقرير PDF للمعدة":lang==="en"?"Generate equipment PDF report":"Générer le rapport PDF de l’équipement"}</button><button type="button" className="primary-btn" onClick={()=>{setRequestEquipmentId(scanChoice.id);setEquipmentSeed(null);setScanChoice(null);setPage("requests");}}><ClipboardCheck size={17}/>{lang==="ar"?"طلب قطعة غيار لهذه المعدة":lang==="en"?"Request a spare part":"Demander une pièce pour cet équipement"}</button>{accessFor("engBreakdowns").canCreate&&<button type="button" className="primary-btn scan-create-breakdown-btn" onClick={()=>{setBreakdownEquipmentId(scanChoice.id);setEquipmentSeed(null);setScanChoice(null);setPage("engBreakdowns");}}><AlertTriangle size={17}/>{lang==="ar"?"تسجيل عطل / إنشاء أمر عمل":lang==="en"?"Report a breakdown / Create work order":"Saisir une panne / Créer un OT"}</button>}<button type="button" className="secondary-btn" onClick={()=>{setEquipmentSeed(scanChoice.id);setAutoPrintEquipmentReport(false);setScanChoice(null);setPage("equipment");}}><Wrench size={17}/>{lang==="ar"?"عرض معلومات المعدة":lang==="en"?"View equipment details":"Consulter la fiche équipement"}</button></>}</div><div className="modal-actions"><button className="secondary-btn" onClick={()=>setScanChoice(null)}>{t.cancel}</button></div></section></div></ModalPortal>}
    {modal&&<ModalPortal><div className={`modal-backdrop ${modal==="warehouse"?"warehouse-modal-backdrop":""}`} onMouseDown={e=>{if(e.target===e.currentTarget)setModal(null)}}><form className={`modal-card ${modal==="warehouse"?"warehouse-modal":""}`} onSubmit={saveRecord}><div className="modal-head"><div><span className="eyebrow">{t.newRecord}</span><h2>{modal==="product"?t.addProduct:modal==="warehouse"?t.addWarehouse:t.addMovement}</h2></div><button type="button" className="icon-btn" onClick={()=>{setModal(null);setEditingId(null);setForm({})}}><X size={19}/></button></div>
      {modal==="product"&&<div className="form-grid"><label>{t.sku}<input value={form.sku||""} onChange={e=>setForm({...form,sku:e.target.value})} required/></label><label>{t.name}<input value={form.name||""} onChange={e=>setForm({...form,name:e.target.value})} required/></label><label className="span-2">{t.description}<input value={form.description||""} onChange={e=>setForm({...form,description:e.target.value})}/></label><label>{t.barcode}<input value={form.barcode||""} onChange={e=>setForm({...form,barcode:e.target.value})}/></label><label>{t.unit}<select value={form.unit||"piece"} onChange={e=>setForm({...form,unit:e.target.value})}><option value="piece">{t.piece}</option><option value="kg">{t.kg}</option><option value="g">{t.gram}</option><option value="l">{t.liter}</option><option value="m">{t.meter}</option><option value="box">{t.carton}</option></select></label><label>{t.category}<select value={form.category_id||""} onChange={e=>setForm({...form,category_id:e.target.value})}><option value="">—</option>{categories.map(c=><option key={c.id} value={c.id}>{c.name}</option>)}</select></label><label>{t.purchasePrice}<input type="number" min="0" step="0.01" value={form.purchase_price||""} onChange={e=>setForm({...form,purchase_price:e.target.value})}/></label><label>{t.minStock}<input type="number" min="0" step="0.001" value={form.min_stock||""} onChange={e=>setForm({...form,min_stock:e.target.value})}/></label><label>{t.maxStock}<input type="number" min="0" step="0.001" value={form.max_stock||"0"} onChange={e=>setForm({...form,max_stock:e.target.value})}/></label><label>{t.reorderQty}<input type="number" min="0" step="0.001" value={form.reorder_quantity||"0"} onChange={e=>setForm({...form,reorder_quantity:e.target.value})}/></label><label>{t.leadTime}<input type="number" min="0" step="1" value={form.lead_time_days||"0"} onChange={e=>setForm({...form,lead_time_days:e.target.value})}/></label><label>{t.weight}<input type="number" min="0" step="0.001" value={form.weight||"0"} onChange={e=>setForm({...form,weight:e.target.value})}/></label><label>{t.volume}<input type="number" min="0" step="0.001" value={form.volume||"0"} onChange={e=>setForm({...form,volume:e.target.value})}/></label><label className="check-field"><span>{t.trackSerials}</span><input type="checkbox" checked={form.track_serial_numbers==="true"} onChange={e=>setForm({...form,track_serial_numbers:String(e.target.checked)})}/></label></div>}
       {modal==="warehouse"&&<div className="form-grid"><label>{t.warehouseCode}<input value={form.code||""} onChange={e=>setForm({...form,code:e.target.value})} required/></label><label>{t.warehouseName}<input value={form.name||""} onChange={e=>setForm({...form,name:e.target.value})} required/></label><label>Site<select disabled={!!assignedContext.locked.site_id} value={form.site_id||""} onChange={e=>setForm({...form,site_id:e.target.value,unit_id:"",service_id:"",equipment_id:""})}><option value="">— Non affecté —</option>{orgSites.map(x=><option key={x.id} value={x.id}>{x.code} · {x.name}</option>)}</select></label><div className="span-2"><b>Services rattachés (sélection multiple)</b><div className="warehouse-assignment-grid">{orgServices.filter(x=>!form.site_id||x.site_id===form.site_id).map(x=><label className="check-field" key={x.id}><span>{x.code} · {x.name}</span><input type="checkbox" checked={warehouseServiceIds.includes(x.id)} onChange={e=>setWarehouseServiceIds(v=>e.target.checked?[...v,x.id]:v.filter(id=>id!==x.id))}/></label>)}</div></div><div className="span-2"><b>Unités rattachées (sélection multiple)</b><div className="warehouse-assignment-grid">{orgUnits.filter(x=>!form.site_id||x.site_id===form.site_id).map(x=><label className="check-field" key={x.id}><span>{x.code} · {x.name}</span><input type="checkbox" checked={warehouseUnitIds.includes(x.id)} onChange={e=>setWarehouseUnitIds(v=>e.target.checked?[...v,x.id]:v.filter(id=>id!==x.id))}/></label>)}</div></div><div className="span-2"><b>Utilisateurs autorisés à consulter ce stock</b><div className="warehouse-assignment-grid">{warehouseMembers.map(u=><label className="check-field" key={u.user_id}><span>{u.full_name||u.email} · {u.role}</span><input type="checkbox" checked={warehouseUserIds.includes(u.user_id)} onChange={e=>setWarehouseUserIds(v=>e.target.checked?[...v,u.user_id]:v.filter(id=>id!==u.user_id))}/></label>)}</div><small>Accès en lecture uniquement. Les autres permissions restent inchangées.</small></div><label>Équipement<select disabled={!!assignedContext.locked.equipment_id} value={form.equipment_id||""} onChange={e=>{const x=orgEquipment.find(z=>z.id===e.target.value);setForm({...form,equipment_id:e.target.value,site_id:x?.site_id||form.site_id,service_id:x?.service_id||form.service_id,unit_id:x?.unit_id||form.unit_id});}}><option value="">— Non affecté —</option>{orgEquipment.filter(x=>(!form.site_id||x.site_id===form.site_id)&&(!form.unit_id||x.unit_id===form.unit_id)).map(x=><option key={x.id} value={x.id}>{x.equipment_tag} · {x.name}</option>)}</select></label><label className="span-2">Adresse<input value={form.address||""} onChange={e=>setForm({...form,address:e.target.value})}/></label></div>}
      {modal==="movement"&&<div className="form-grid"><label>{t.name}<select value={form.product_id||""} onChange={e=>setForm({...form,product_id:e.target.value})} required><option value="">—</option>{products.map(p=><option key={p.id} value={p.id}>{p.name} ({p.sku}) · {categories.find(c=>c.id===p.category_id)?.name||"Sans catégorie"}</option>)}</select></label><label>{t.warehouse}<select disabled={warehouses.length===1||!!assignedContext.locked.warehouse_id} value={form.warehouse_id||defaultWarehouseId} onChange={e=>setForm({...form,warehouse_id:e.target.value})} required><option value="">—</option>{warehouses.map(w=><option key={w.id} value={w.id}>{w.name}</option>)}</select></label><label>{t.movementType}<select value={form.movement_type|| (accessFor("stock").canReceive?"opening":"adjustment_out")} onChange={e=>setForm({...form,movement_type:e.target.value})}>{accessFor("stock").canReceive&&<><option value="opening">{t.opening}</option><option value="adjustment_in">{t.adjustmentIn}</option></>}{accessFor("stock").canIssue&&<option value="adjustment_out">{t.adjustmentOut}</option>}</select></label><label>{t.quantity}<input type="number" min="0.001" step="0.001" value={form.quantity||""} onChange={e=>setForm({...form,quantity:e.target.value})} required/></label><label className="span-2">{t.note}<input value={form.note||""} onChange={e=>setForm({...form,note:e.target.value})}/></label></div>}
      <div className="modal-actions"><button type="button" className="secondary-btn" onClick={()=>{setModal(null);setEditingId(null);setForm({})}}>{t.cancel}</button><button type="submit" className="primary-btn" disabled={busy}>{busy?t.loading:t.save}</button></div>
    </form></div></ModalPortal>}
    {notice&&<div className={"toast "+notice.type}>{notice.text}</div>}
  </div>;
}

function Empty({t}:{t:Labels}) { return <div className="empty-state"><div className="empty-icon"><Package size={24}/></div><b>{t.noProducts}</b><span>{t.noProductsHint}</span></div>; }
function BarcodeScanner({onDetected,onClose,lang}:{onDetected:(code:string)=>void|Promise<void>;onClose:()=>void;lang:Lang}) {
  const videoRef=useRef<HTMLVideoElement>(null);
  const callbackRef=useRef(onDetected);callbackRef.current=onDetected;
  const [error,setError]=useState("");
  const [manualCode,setManualCode]=useState("");
  useEffect(()=>{
    let disposed=false;
    let controls:{stop:()=>void}|undefined;
    const stopCamera=()=>{
      controls?.stop();
      const video=videoRef.current;
      const stream=video?.srcObject as MediaStream|null;
      stream?.getTracks().forEach(track=>track.stop());
      if(video){video.pause();video.srcObject=null;}
    };
    const start=async()=>{
      setError("");
      if(!navigator.mediaDevices?.getUserMedia){
        if(!disposed)setError(tr(lang,"Caméra indisponible. Ouvrez le site en HTTPS et autorisez l'accès à la caméra.","Camera unavailable. Open the site over HTTPS and allow camera access.","الكاميرا غير متاحة. افتح الموقع عبر HTTPS واسمح باستخدام الكاميرا."));
        return;
      }
      const video=videoRef.current;
      if(!video)return;
      try{
        const {BrowserMultiFormatReader}=await import("@zxing/browser");
        if(disposed)return;
        const reader=new BrowserMultiFormatReader();
        const startedControls=await reader.decodeFromConstraints(
          {audio:false,video:{facingMode:{ideal:"environment"}}},
          video,
          (result)=>{
            if(result&&!disposed){
              disposed=true;
              stopCamera();
              void callbackRef.current(result.getText());
            }
          }
        );
        controls=startedControls;
        // The dialog may have closed while the camera permission prompt was open.
        if(disposed)stopCamera();
      }catch(e:any){
        if(disposed)return;
        setError(e?.name==="NotAllowedError"
          ?tr(lang,"Autorisez l’accès à la caméra pour ce site.","Allow camera access for this site.","اسمح بالوصول إلى الكاميرا لهذا الموقع.")
          :e?.name==="NotFoundError"
            ?tr(lang,"Aucune caméra détectée sur cet appareil.","No camera detected on this device.","لم يتم العثور على كاميرا في هذا الجهاز.")
            :e?.message||tr(lang,"Impossible d'ouvrir la caméra.","Unable to open the camera.","تعذر فتح الكاميرا."));
      }
    };
    void start();
    return()=>{disposed=true;stopCamera();};
  },[lang]);
  return <ModalPortal><div className="modal-backdrop scanner-backdrop" onMouseDown={e=>{if(e.target===e.currentTarget)onClose()}}><section className="modal-card scanner-card"><div className="modal-head"><div><span className="eyebrow">{tr(lang,"SCAN QR / CODE-BARRES","QR / BARCODE SCAN","مسح QR / الباركود")}</span><h2>{tr(lang,"Scanner un équipement ou un article","Scan equipment or an item","مسح معدة أو منتج")}</h2></div><button className="icon-btn" onClick={onClose}><X size={18}/></button></div><video ref={videoRef} autoPlay muted playsInline className="scanner-video"/>{error&&<p className="scanner-error" role="alert">{error}</p>}<p className="scanner-hint">{tr(lang,"Placez le QR de l’équipement ou le code-barres de l’article devant la caméra arrière. Vérifiez l’autorisation du navigateur et l’accès HTTPS.","Place the equipment QR code or item barcode in front of the rear camera. Check browser permission and HTTPS access.","ضع رمز QR للمعدة أو الباركود أمام الكاميرا الخلفية. تحقق من إذن المتصفح واتصال HTTPS.")}</p><form className="scanner-manual" onSubmit={e=>{e.preventDefault();if(manualCode.trim())void callbackRef.current(manualCode.trim())}}><label>{tr(lang,"Ou saisir le code / tag équipement","Or enter an equipment code / tag","أو أدخل رمز / معرف المعدة")}<input autoFocus value={manualCode} onChange={e=>setManualCode(e.target.value)} placeholder={tr(lang,"Tag équipement, QR ou code-barres","Equipment tag, QR or barcode","معرف المعدة أو QR أو الباركود")}/></label><button className="primary-btn" type="submit" disabled={!manualCode.trim()}>{tr(lang,"Ouvrir / rechercher","Open / search","فتح / بحث")}</button></form><div className="modal-actions"><button className="secondary-btn" onClick={onClose}>{tr(lang,"Fermer","Close","إغلاق")}</button></div></section></div></ModalPortal>;
}
