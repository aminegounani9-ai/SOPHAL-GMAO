import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState } from "react";
import type { FormEvent, ReactNode } from "react";
import {
  Activity, AlertTriangle, ArrowLeft, Boxes, CalendarDays, CheckCircle2, Clock3, Gauge,
  LogIn, Plus, RefreshCw, ShieldCheck, Wrench, Save, Pencil, Users, Package,
  X, ScanBarcode, ClipboardList, Timer, MapPin, Building2, Layers3, ListChecks, Database, Sparkles, QrCode, Printer, Download, Search, Filter
} from "lucide-react";
import QRCode from "qrcode";
import { supabase } from "../integrations/stock-pro/src/lib/supabase";
import SpareParts from "../integrations/stock-pro/src/SpareParts";
import CenteredAlertPortal from "../integrations/stock-pro/src/CenteredAlertPortal";
// Limit Engineering startup reads to four concurrent requests and small pages.
// RLS applies per returned row; oversized parallel history reads were timing out.
let activeEngineeringReads = 0;
const engineeringReadQueue: Array<() => void> = [];
async function withEngineeringReadSlot<T>(work: () => Promise<T>): Promise<T> {
  if (activeEngineeringReads >= 4) {
    // The released slot is transferred directly to the next waiter.
    await new Promise<void>(resolve => engineeringReadQueue.push(resolve));
  } else {
    activeEngineeringReads++;
  }
  try { return await work(); }
  finally {
    const next = engineeringReadQueue.shift();
    if (next) next();
    else activeEngineeringReads--;
  }
}
async function fetchEngineeringRows<T = any>(queryFactory: () => any, pageSize = 500): Promise<{ data: T[] | null; error: any }> {
  const rows: T[] = [];
  for (let from = 0; ; from += pageSize) {
    const { data, error } = await withEngineeringReadSlot<any>(async () => await queryFactory().range(from, from + pageSize - 1));
    if (error) return { data: null, error };
    const page = (data ?? []) as T[];
    rows.push(...page);
    if (page.length < pageSize) break;
  }
  return { data: rows, error: null };
}
import { calculateReliabilityKpis, isClosedGmaoStatus } from "./gmao-domain";
import "./engineering.css";
import EngineeringPmCalendar from "./EngineeringPmCalendar";
import EngineeringPmResourcePlanner from "./EngineeringPmResourcePlanner";

type Tab = "dashboard" | "equipment" | "people" | "breakdowns" | "breakdownList" | "pm" | "operating" | "parts" | "requests" | "sop" | "settings" | "stats";
type Row = Record<string, any>;
type EngineeringLanguage = "fr"|"en"|"ar";
const EngineeringLanguageContext = createContext<EngineeringLanguage>("fr");
const engineeringUiWords:Record<string,{en:string;ar:string}> = {
  "Vue générale":{en:"Overview",ar:"نظرة عامة"},"Parc machines":{en:"Equipment register",ar:"سجل المعدات"},"Effectif":{en:"Personnel",ar:"الموظفون"},
  "Saisie panne / WO":{en:"Breakdown / WO entry",ar:"تسجيل عطل / أمر عمل"},"Liste des pannes":{en:"Breakdown history",ar:"سجل الأعطال"},
  "Maintenance préventive":{en:"Preventive maintenance",ar:"الصيانة الوقائية"},"Temps de fonctionnement":{en:"Operating time",ar:"وقت التشغيل"},
  "Pièces de rechange":{en:"Spare parts",ar:"قطع الغيار"},"Demandes magasin":{en:"Warehouse requests",ar:"طلبات المخزن"},
  "Paramètres / Référentiels":{en:"Settings / Reference data",ar:"الإعدادات / البيانات المرجعية"},"Statistiques & fiabilité":{en:"Reliability & statistics",ar:"الإحصائيات والموثوقية"},
  "Équipements":{en:"Equipment",ar:"المعدات"},"Équipement":{en:"Equipment",ar:"المعدة"},"Unité":{en:"Unit",ar:"الوحدة"},"Site":{en:"Site",ar:"الموقع"},
  "Service":{en:"Department",ar:"المصلحة"},"Date":{en:"Date",ar:"التاريخ"},"Statut":{en:"Status",ar:"الحالة"},"Actions":{en:"Actions",ar:"الإجراءات"},
  "Enregistrer":{en:"Save",ar:"حفظ"},"Annuler":{en:"Cancel",ar:"إلغاء"},"Ajouter":{en:"Add",ar:"إضافة"},"Modifier":{en:"Edit",ar:"تعديل"},
  "Supprimer":{en:"Delete",ar:"حذف"},"Actualiser":{en:"Refresh",ar:"تحديث"},"Aucune donnée":{en:"No data available",ar:"لا توجد بيانات"},
  "Aucun résultat":{en:"No results",ar:"لا توجد نتائج"},"Aucun équipement enregistré":{en:"No equipment registered",ar:"لا توجد معدات مسجلة"},
  "Total équipements":{en:"Total equipment",ar:"إجمالي المعدات"},"Équipements actifs":{en:"Active equipment",ar:"المعدات النشطة"},
  "Équipements inactifs":{en:"Inactive equipment",ar:"المعدات غير النشطة"},"QR disponibles":{en:"Available QR codes",ar:"رموز QR المتاحة"},
  "Recherche & filtres":{en:"Search & filters",ar:"البحث والتصفية"},"Toutes les unités":{en:"All units",ar:"كل الوحدات"},
  "Actifs":{en:"Active",ar:"نشط"},"Inactifs":{en:"Inactive",ar:"غير نشط"},"Tous les statuts":{en:"All statuses",ar:"كل الحالات"},
  "Tag équipement *":{en:"Equipment tag *",ar:"رمز المعدة *"},"Désignation machine *":{en:"Equipment description *",ar:"تسمية المعدة *"},
  "Fabricant":{en:"Manufacturer",ar:"الشركة المصنعة"},"Marque":{en:"Brand",ar:"العلامة التجارية"},"Modèle":{en:"Model",ar:"الطراز"},
  "Numéro de série":{en:"Serial number",ar:"الرقم التسلسلي"},"Date de mise en service":{en:"Commissioning date",ar:"تاريخ بدء التشغيل"},
  "Commentaire / notes":{en:"Comments / notes",ar:"تعليقات / ملاحظات"},"Équipement actif":{en:"Equipment active",ar:"المعدة نشطة"},
  "Nouvelle fiche équipement":{en:"New equipment record",ar:"ملف معدة جديد"},"Modifier une fiche machine":{en:"Edit equipment record",ar:"تعديل ملف المعدة"},
  "Identification, rattachement et traçabilité":{en:"Identification, assignment and traceability",ar:"التعريف والربط والتتبع"},
  "Parc équipements":{en:"Equipment register",ar:"سجل المعدات"},"Ajouter un équipement":{en:"Add equipment",ar:"إضافة معدة"},
  "Actualiser le parc":{en:"Refresh equipment",ar:"تحديث المعدات"},"Référentiel synchronisé":{en:"Synchronized register",ar:"سجل متزامن"},
  "QR individuel par équipement":{en:"Individual QR per equipment",ar:"رمز QR خاص بكل معدة"},
  "Explorer le parc":{en:"Explore equipment",ar:"استعراض المعدات"},"Tag, machine, marque, série...":{en:"Tag, machine, brand, serial...",ar:"الرمز، المعدة، العلامة، الرقم التسلسلي..."},
  "Identification industrielle":{en:"Industrial identification",ar:"التعريف الصناعي"},"QR Code équipement":{en:"Equipment QR code",ar:"رمز QR للمعدة"},
  "Télécharger QR":{en:"Download QR",ar:"تنزيل QR"},"Imprimer étiquette":{en:"Print label",ar:"طباعة الملصق"},
  "Modifier la fiche":{en:"Edit record",ar:"تعديل الملف"},"Lecture seule":{en:"Read only",ar:"للقراءة فقط"},
  "Aucun équipement accessible.":{en:"No accessible equipment.",ar:"لا توجد معدات متاحة."},"Site non renseigné":{en:"Site not specified",ar:"الموقع غير محدد"},
  "Unité non affectée":{en:"Unit not assigned",ar:"الوحدة غير معينة"},"Non renseigné":{en:"Not specified",ar:"غير محدد"},
  "Nom":{en:"Last name",ar:"اللقب"},"Prénom":{en:"First name",ar:"الاسم"},"Matricule":{en:"Employee ID",ar:"الرقم الوظيفي"},
  "Fonction":{en:"Position",ar:"الوظيفة"},"Département":{en:"Department",ar:"القسم"},"Téléphone":{en:"Phone",ar:"الهاتف"},
  "E-mail":{en:"Email",ar:"البريد الإلكتروني"},"Contrat":{en:"Contract",ar:"العقد"},"Unités":{en:"Units",ar:"الوحدات"},
  "Nouvelle valeur":{en:"New value",ar:"قيمة جديدة"},"Valeur":{en:"Value",ar:"القيمة"},"Parent":{en:"Parent",ar:"الأصل"},
  "Ordre":{en:"Order",ar:"الترتيب"},"Type de liste":{en:"List type",ar:"نوع القائمة"},"Valeur active":{en:"Active value",ar:"قيمة نشطة"},
  "Connecté · données protégées par RLS":{en:"Connected · data protected by RLS",ar:"متصل · البيانات محمية بسياسات RLS"},
  "Traitement…":{en:"Processing…",ar:"جارٍ المعالجة…"},"Adresse e-mail":{en:"Email address",ar:"البريد الإلكتروني"},"Mot de passe":{en:"Password",ar:"كلمة المرور"}
};
const translateEngineeringUi=(value:string,lang:EngineeringLanguage)=>lang==="fr"?value:(engineeringUiWords[value]?.[lang]||value);
Object.assign(engineeringUiWords, {
  "Pièce disponible avec l’équipe":{en:"Part available with the maintenance team",ar:"قطعة متوفرة لدى فريق الصيانة"},
  "Demander une pièce au magasin":{en:"Request a part from the store",ar:"طلب قطعة من المخزن"},
  "Pièce déjà référencée":{en:"Existing technical part",ar:"قطعة مسجلة مسبقاً"},
  "Quantité":{en:"Quantity",ar:"الكمية"},
  "Ajouter une nouvelle pièce":{en:"Add a new part",ar:"إضافة قطعة جديدة"},
  "La nouvelle pièce sera enregistrée dans les pièces consommées de cette panne, sans modifier le catalogue technique.":{en:"The new part will be recorded in this breakdown's consumed parts without changing the technical catalogue.",ar:"سيتم تسجيل القطعة الجديدة ضمن القطع المستهلكة في هذا العطل دون تعديل الكتالوج التقني."},
  "Référence de la pièce":{en:"Part reference",ar:"مرجع القطعة"},
  "Désignation de la pièce":{en:"Part description",ar:"تسمية القطعة"},
  "Ex. REF-001":{en:"e.g. REF-001",ar:"مثال REF-001"},
  "Nom de la pièce":{en:"Part name",ar:"اسم القطعة"},
  "Ajouter la pièce sélectionnée":{en:"Add selected part",ar:"إضافة القطعة المختارة"},
  "Ajouter cette nouvelle pièce":{en:"Add this new part",ar:"إضافة هذه القطعة الجديدة"},
  "Nouvelle référence":{en:"New reference",ar:"مرجع جديد"},
  "Retirer la pièce":{en:"Remove part",ar:"إزالة القطعة"}
});
Object.assign(engineeringUiWords, {
  "Configuration Supabase manquante.":{en:"Supabase configuration missing.",ar:"إعدادات Supabase غير متوفرة."},
  "Vérification de la session…":{en:"Checking session…",ar:"جارٍ التحقق من الجلسة…"},
  "Nouveau mot de passe":{en:"New password",ar:"كلمة مرور جديدة"},
  "Choisissez un mot de passe sécurisé de 8 caractères minimum.":{en:"Choose a secure password with at least 8 characters.",ar:"اختر كلمة مرور آمنة من 8 أحرف على الأقل."},
  "Enregistrer le mot de passe":{en:"Save password",ar:"حفظ كلمة المرور"},
  "Réinitialisation sécurisée via Supabase Auth.":{en:"Secure reset via Supabase Auth.",ar:"إعادة تعيين آمنة عبر Supabase Auth."},
  "Connexion sécurisée à l'espace SOPHAL GMAO partagé avec Gestion Stock Pro.":{en:"Secure sign-in to the SOPHAL GMAO workspace shared with Stock Management Pro.",ar:"تسجيل دخول آمن إلى مساحة SOPHAL GMAO المشتركة مع إدارة المخزون."},
  "Mot de passe oublié ?":{en:"Forgot password?",ar:"نسيت كلمة المرور؟"},
  "Se connecter":{en:"Sign in",ar:"تسجيل الدخول"},
  "Les comptes utilisateurs doivent être associés explicitement à SOPHAL GMAO.":{en:"User accounts must be explicitly linked to SOPHAL GMAO.",ar:"يجب ربط حسابات المستخدمين صراحةً بـ SOPHAL GMAO."},
  "Accès protégé par RLS":{en:"Access protected by RLS",ar:"الوصول محمي بسياسات RLS"},
  "Erreur SOPHAL GMAO":{en:"SOPHAL GMAO error",ar:"خطأ في SOPHAL GMAO"},
  "Compris":{en:"Got it",ar:"فهمت"},
  "ANALYSE DE PERFORMANCE":{en:"PERFORMANCE ANALYSIS",ar:"تحليل الأداء"},
  "Filtres du tableau de bord":{en:"Dashboard filters",ar:"مرشحات لوحة التحكم"},
  "Les indicateurs et les graphiques se recalculent automatiquement selon la période et l'unité sélectionnées.":{en:"KPIs and charts recalculate automatically based on the selected period and unit.",ar:"تُحدّث المؤشرات والرسوم تلقائياً حسب الفترة والوحدة المحددتين."},
  "Réinitialiser les filtres":{en:"Reset filters",ar:"إعادة ضبط المرشحات"},
  "Mois en cours":{en:"Current month",ar:"الشهر الحالي"},
  "Mois précédent":{en:"Previous month",ar:"الشهر السابق"},
  "Trimestre en cours":{en:"Current quarter",ar:"الثلاثي الحالي"},
  "Année en cours":{en:"Current year",ar:"السنة الحالية"},
  "Période personnalisée":{en:"Custom period",ar:"فترة مخصصة"},
  "Toutes les périodes":{en:"All periods",ar:"كل الفترات"},
  "Ouverts":{en:"Open",ar:"مفتوحة"},
  "En cours":{en:"In progress",ar:"قيد التنفيذ"},
  "Clôturés":{en:"Closed",ar:"مغلقة"},
  "Corrective + préventive":{en:"Corrective + preventive",ar:"تصحيحية + وقائية"},
  "Corrective uniquement":{en:"Corrective only",ar:"تصحيحية فقط"},
  "Préventive uniquement":{en:"Preventive only",ar:"وقائية فقط"},
  "Période analysée :":{en:"Analysis period:",ar:"الفترة محل التحليل:"},
  "Vue d'ensemble des interventions":{en:"Intervention overview",ar:"نظرة عامة على التدخلات"},
  "Fiabilité et maintenance préventive":{en:"Reliability and preventive maintenance",ar:"الموثوقية والصيانة الوقائية"},
  "Un référentiel unique pour identifier, suivre et scanner chaque machine du parc industriel.":{en:"A single register to identify, track and scan every machine in the industrial fleet.",ar:"سجل موحد لتعريف وتتبع ومسح كل آلة ضمن الأسطول الصناعي."},
  "Référentiel synchronisé":{en:"Synchronized register",ar:"سجل متزامن"},
  "QR individuel par équipement":{en:"Individual QR code for each equipment item",ar:"رمز QR خاص بكل معدة"},
  "Actualiser le parc":{en:"Refresh equipment register",ar:"تحديث سجل المعدات"},
  "EXPLORER LE PARC":{en:"EXPLORE EQUIPMENT",ar:"استعراض المعدات"},
  "Recherche & filtres":{en:"Search & filters",ar:"البحث والتصفية"},
  "Groupe / Zone":{en:"Group / Area",ar:"المجموعة / المنطقة"},
  "Marque / Modèle":{en:"Brand / Model",ar:"العلامة / الطراز"},
  "N° de série":{en:"Serial number",ar:"الرقم التسلسلي"},
  "Mise en service":{en:"Commissioning date",ar:"تاريخ بدء التشغيل"},
  "Voir QR":{en:"View QR",ar:"عرض QR"},
  "Aucun équipement enregistré":{en:"No equipment registered",ar:"لا توجد معدات مسجلة"},
  "Les machines du référentiel Engineering apparaîtront ici après synchronisation.":{en:"Machines from the Engineering register will appear here after synchronization.",ar:"ستظهر معدات سجل Engineering هنا بعد المزامنة."},
  "Modifie les filtres ou la recherche pour afficher les équipements.":{en:"Adjust the filters or search to display equipment.",ar:"عدّل المرشحات أو البحث لعرض المعدات."},
  "Cette fiche est synchronisée depuis la source Engineering. Elle reste consultable ici, mais sa modification directe est bloquée pour protéger la synchronisation.":{en:"This record is synchronized from Engineering. It can be viewed here, but direct editing is disabled to protect synchronization.",ar:"هذا الملف متزامن من Engineering. يمكن الاطلاع عليه هنا، لكن التعديل المباشر معطل لحماية المزامنة."},
  "IDENTIFICATION INDUSTRIELLE":{en:"INDUSTRIAL IDENTIFICATION",ar:"التعريف الصناعي"},
  "QR Code équipement":{en:"Equipment QR code",ar:"رمز QR للمعدة"},
  "Télécharger QR":{en:"Download QR",ar:"تنزيل QR"},
  "Imprimer étiquette":{en:"Print label",ar:"طباعة الملصق"},
  "Ajouter un membre":{en:"Add a member",ar:"إضافة عضو"},
  "Les unités attribuées sont conservées dans le registre d'affectation. Les comptes de connexion et les fiches RH restent deux objets distincts.":{en:"Assigned units are retained in the assignment register. Login accounts and HR records remain separate entities.",ar:"يتم الاحتفاظ بالوحدات المعيّنة في سجل التعيينات. حسابات الدخول وملفات الموارد البشرية تبقى كيانين منفصلين."},
  "Technicien":{en:"Technician",ar:"تقني"},
  "Superviseur":{en:"Supervisor",ar:"مشرف"},
  "Administrateur":{en:"Administrator",ar:"مسؤول"},
  "Unités affectées":{en:"Assigned units",ar:"الوحدات المعيّنة"},
  "Les affectations sélectionnées sont ajoutées sans effacer les affectations historiques.":{en:"Selected assignments are added without removing historical assignments.",ar:"تُضاف التعيينات المحددة دون حذف التعيينات السابقة."},
  "Nouvelle panne":{en:"New breakdown",ar:"عطل جديد"},
  "Associer":{en:"Link",ar:"ربط"},
  "Origine de la pièce":{en:"Part source",ar:"مصدر القطعة"},
  "Pièce disponible avec l’équipe":{en:"Part available with the team",ar:"القطعة متوفرة لدى الفريق"},
  "Demander une pièce au magasin":{en:"Request a part from the warehouse",ar:"طلب قطعة من المخزن"},
  "Choisir une pièce technique...":{en:"Select a technical spare part...",ar:"اختر قطعة تقنية..."},
  "Enregistrez la panne pour finaliser le lien permanent avec le WO.":{en:"Save the breakdown to finalize its permanent work-order link.",ar:"احفظ العطل لإتمام ربطه الدائم بأمر العمل."},
  "Formulaire original de demande magasin":{en:"Original warehouse request form",ar:"النموذج الأصلي لطلب المخزن"},
  "La demande sera créée dans le circuit normal et son code DP sera conservé dans le suivi du WO.":{en:"The request will follow the standard workflow and its request number will be retained in the work-order history.",ar:"سيتم إنشاء الطلب ضمن المسار المعتاد مع الاحتفاظ برقم الطلب في سجل أمر العمل."},
  "Planifiée":{en:"Planned",ar:"مبرمجة"},
  "Reportée":{en:"Postponed",ar:"مؤجلة"},
  "Annulée":{en:"Cancelled",ar:"ملغاة"},
  "Aucune":{en:"None",ar:"لا شيء"},
  "Annuler modification":{en:"Cancel edit",ar:"إلغاء التعديل"},
  "Sélectionner une PM planifiée":{en:"Select a planned PM",ar:"اختر صيانة وقائية مبرمجة"},
  "Valider l'exécution":{en:"Confirm execution",ar:"تأكيد التنفيذ"},
  "Enregistrer Operating Time":{en:"Save operating time",ar:"حفظ وقت التشغيل"},
  "Ajouter une référence Engineering":{en:"Add an Engineering reference",ar:"إضافة مرجع Engineering"},
  "Les articles de stock restent gérés dans Gestion Stock Pro. Les références Engineering peuvent être reliées à un produit Stock Pro par une association explicite, sans fusion automatique des références.":{en:"Stock items remain managed in Stock Pro. Engineering references can be explicitly linked to a Stock Pro product without automatically merging references.",ar:"تبقى أصناف المخزون مُدارة في Stock Pro. يمكن ربط مراجع Engineering بمنتج Stock Pro عبر ربط صريح دون دمج المراجع تلقائياً."},
  "Aucun rapprochement":{en:"No match found",ar:"لا يوجد تطابق"},
  "Ajouter la compatibilité":{en:"Add compatibility",ar:"إضافة توافق"},
  "Ajouter une SOP":{en:"Add an SOP",ar:"إضافة إجراء SOP"},
  "CONFIGURATION CENTRALE · ENGINEERING":{en:"CENTRAL CONFIGURATION · ENGINEERING",ar:"الإعدادات المركزية · Engineering"},
  "Référentiels & organisation":{en:"Registers & organization",ar:"المرجعيات والتنظيم"},
  "Centralisez les données de structure et les listes utilisées dans les équipements, les WO, la maintenance préventive et les demandes magasin.":{en:"Centralize structural data and lists used by equipment, work orders, preventive maintenance and warehouse requests.",ar:"مركزة بيانات الهيكل والقوائم المستخدمة في المعدات وأوامر العمل والصيانة الوقائية وطلبات المخزن."},
  "Initialiser les valeurs standards":{en:"Initialize standard values",ar:"تهيئة القيم القياسية"},
  "Ajouter une valeur":{en:"Add a value",ar:"إضافة قيمة"},
  "Aucun site actif enregistré":{en:"No active site registered",ar:"لا يوجد موقع نشط مسجل"},
  "Unités de production":{en:"Production units",ar:"وحدات الإنتاج"},
  "Aucune unité active enregistrée":{en:"No active unit registered",ar:"لا توجد وحدة نشطة مسجلة"},
  "Aucun service actif enregistré":{en:"No active department registered",ar:"لا توجد مصلحة نشطة مسجلة"},
  "Les sites, unités et services affichés proviennent des tables organisationnelles existantes. Leur modification reste centralisée dans le référentiel organisationnel.":{en:"Displayed sites, units and departments come from existing organization tables. Changes remain centralized in the organization register.",ar:"المواقع والوحدات والمصالح المعروضة مأخوذة من جداول التنظيم الحالية. وتبقى تعديلاتُها مركزية في سجل التنظيم."},
  "L'initialisation ajoute uniquement les valeurs standards manquantes. Aucune valeur existante n'est remplacée ou supprimée.":{en:"Initialization only adds missing standard values. Existing values are never replaced or deleted.",ar:"تضيف التهيئة القيم القياسية الناقصة فقط. ولا يتم استبدال أو حذف أي قيمة موجودة."},
  "Nouvelle valeur":{en:"New value",ar:"قيمة جديدة"},
  "Chaque valeur peut être classée par type, associée à un parent et ordonnée. Les valeurs actives peuvent ensuite alimenter les listes déroulantes des modules Engineering.":{en:"Each value can be classified by type, linked to a parent and ordered. Active values can then populate Engineering module dropdowns.",ar:"يمكن تصنيف كل قيمة حسب النوع وربطها بقيمة أصل وترتيبها. ويمكن للقيم النشطة تغذية القوائم المنسدلة لوحدات Engineering."},
  "Enregistrer la valeur":{en:"Save value",ar:"حفظ القيمة"},
  "Disponibilité observée = heures de marche / (heures de marche + heures d'arrêt saisies). La séparation des arrêts planifiés et non planifiés n'est pas encore disponible dans les données actuelles.":{en:"Observed availability = recorded running hours / (running hours + recorded downtime). Planned and unplanned downtime are not yet separated in the available data.",ar:"التوافر المرصود = ساعات التشغيل / (ساعات التشغيل + ساعات التوقف المسجلة). ولا تتوفر حالياً بيانات تفصل التوقفات المبرمجة عن غير المبرمجة."},
  "Open":{en:"Open",ar:"مفتوح"},
  "In progress":{en:"In progress",ar:"قيد التنفيذ"},
  "Close":{en:"Closed",ar:"مغلق"},
  "Resolved":{en:"Resolved",ar:"تمت المعالجة"}
,
"Toutes les unités":{en:"All units",ar:"كل الوحدات"},
"Tous les statuts":{en:"All statuses",ar:"كل الحالات"},
"WORK ORDERS":{en:"WORK ORDERS",ar:"أوامر العمل"},
"RELIABILITY & PM":{en:"RELIABILITY & PM",ar:"الموثوقية والصيانة الوقائية"},
"ASSET MANAGEMENT · SOPHAL":{en:"ASSET MANAGEMENT · SOPHAL",ar:"إدارة المعدات · SOPHAL"},
"Parc équipements":{en:"Equipment register",ar:"سجل المعدات"},
"Actifs":{en:"Active",ar:"نشط"},
"Inactifs":{en:"Inactive",ar:"غير نشط"},
"Sélectionner...":{en:"Select...",ar:"اختر..."},
"Non affectée":{en:"Unassigned",ar:"غير معيّنة"},
"Non affecté":{en:"Unassigned",ar:"غير معيّن"},
"N° série":{en:"Serial no.",ar:"الرقم التسلسلي"},
"CDI":{en:"Permanent contract",ar:"عقد دائم"},
"CDD":{en:"Fixed-term contract",ar:"عقد محدد المدة"},
"APPRENTISSAGE":{en:"APPRENTICESHIP",ar:"تدريب مهني"},
"AUTRE":{en:"OTHER",ar:"أخرى"},
"Cet OT possède une demande magasin liée : l’équipement et la référence WO sont verrouillés pour conserver la traçabilité Engineering ↔ Magasin.":{en:"This work order has a linked warehouse request: equipment and WO reference are locked to preserve Engineering ↔ Warehouse traceability.",ar:"أمر العمل هذا مرتبط بطلب مخزن: تم قفل المعدة ومرجع أمر العمل للحفاظ على التتبع بين Engineering والمخزن."},
"La pièce est déjà disponible chez l’équipe maintenance. Son utilisation sera enregistrée dans la panne/WO sans demande magasin et sans mouvement ni déduction du stock magasin.":{en:"The part is already available with the maintenance team. Its use will be recorded in the breakdown/WO without a warehouse request or any warehouse stock movement or deduction.",ar:"القطعة متوفرة بالفعل لدى فريق الصيانة. سيتم تسجيل استخدامها في العطل/أمر العمل دون طلب مخزن ودون أي حركة أو خصم من مخزون المخزن."},
"Réinitialiser":{en:"Reset",ar:"إعادة ضبط"},
"Lecture croisée des quantités délivrées dans les demandes et des mouvements réels de stock enregistrés par Stock Pro. Aucun mouvement ni stock n’est modifié depuis Engineering.":{en:"Cross-check requested and issued quantities against actual stock movements recorded by Stock Pro. No stock movement or balance is changed from Engineering.",ar:"مقارنة الكميات المطلوبة والمسلّمة مع حركات المخزون الفعلية المسجلة في Stock Pro. لا يتم تعديل أي حركة أو رصيد مخزون من Engineering."},
"Les métadonnées sont gérées ici. Les fichiers restent accessibles via le chemin documentaire renseigné, sans déplacer ni supprimer les documents existants.":{en:"Metadata is managed here. Files remain accessible through their recorded document path; existing documents are not moved or deleted.",ar:"تتم إدارة البيانات الوصفية هنا. وتبقى الملفات متاحة عبر مسار الوثائق المسجل دون نقل أو حذف المستندات الموجودة."},
"Toutes / non définie":{en:"All / not defined",ar:"الكل / غير محدد"},
"Sites":{en:"Sites",ar:"المواقع"},
"Services":{en:"Departments",ar:"المصالح"},
"SOPHAL GMAO · Maintenance Engineering":{en:"SOPHAL GMAO · Maintenance Engineering",ar:"SOPHAL GMAO · هندسة الصيانة"}
,
"Tag, machine, marque, série...":{en:"Tag, machine, brand, serial...",ar:"الرمز، المعدة، العلامة، الرقم التسلسلي..."},
"Ex. EQ-U3-001":{en:"e.g. EQ-U3-001",ar:"مثال EQ-U3-001"},
"Nom de la machine":{en:"Machine name",ar:"اسم المعدة"},
"Saisir le numéro Work Order":{en:"Enter work order number",ar:"أدخل رقم أمر العمل"},
"Scanner USB ou saisir le tag":{en:"Scan with USB scanner or enter tag",ar:"امسح بالماسح USB أو أدخل الرمز"},
"Décrire l'anomalie, le défaut ou le symptôme constaté...":{en:"Describe the anomaly, fault or observed symptom...",ar:"صف الخلل أو العيب أو العَرَض الملحوظ..."},
"Informations complémentaires...":{en:"Additional information...",ar:"معلومات إضافية..."},
"Ex. FREQUENCE_PM, ZONE, SERVICE":{en:"e.g. PM_FREQUENCY, AREA, DEPARTMENT",ar:"مثال FREQUENCE_PM، ZONE، SERVICE"},
"Évolution des Work Orders":{en:"Work order trends",ar:"تطور أوامر العمل"},
"Pannes par unité":{en:"Breakdowns by unit",ar:"الأعطال حسب الوحدة"},
"Derniers Work Orders":{en:"Latest work orders",ar:"أحدث أوامر العمل"},
"Prochaines maintenances préventives":{en:"Upcoming preventive maintenance",ar:"الصيانة الوقائية القادمة"},
"Modifier la fiche":{en:"Edit record",ar:"تعديل الملف"},
"Registre du personnel Engineering":{en:"Engineering personnel register",ar:"سجل موظفي Engineering"},
"Modifier":{en:"Edit",ar:"تعديل"},
"Historique des pannes & ordres de travail":{en:"Breakdown & work order history",ar:"سجل الأعطال وأوامر العمل"},
"Enregistrer une exécution PM":{en:"Record PM execution",ar:"تسجيل تنفيذ الصيانة الوقائية"},
"Planning PM":{en:"PM schedule",ar:"جدول الصيانة الوقائية"},
"Historique des PM réalisées":{en:"Completed PM history",ar:"سجل الصيانة الوقائية المنفذة"},
"Saisie Operating Time":{en:"Operating time entry",ar:"تسجيل وقت التشغيل"},
"Historique Operating Time":{en:"Operating time history",ar:"سجل وقت التشغيل"},
"Catalogue partagé des pièces":{en:"Shared parts catalogue",ar:"دليل القطع المشترك"},
"Références Engineering historiques":{en:"Historical Engineering references",ar:"مراجع Engineering التاريخية"},
"Réconciliation Engineering ↔ Stock Pro":{en:"Engineering ↔ Stock Pro reconciliation",ar:"مطابقة Engineering مع Stock Pro"},
"Compatibilité machine / pièce":{en:"Equipment / part compatibility",ar:"توافق المعدة والقطعة"},
"Réconciliation des demandes historiques":{en:"Historical request reconciliation",ar:"مطابقة الطلبات التاريخية"},
"Traçabilité des sorties magasin vers les WO":{en:"Warehouse issue traceability to work orders",ar:"تتبع صرف المخزن لأوامر العمل"},
"Suivi des demandes en attente":{en:"Pending request tracking",ar:"متابعة الطلبات المعلقة"},
"Historique détaillé des demandes magasin":{en:"Detailed warehouse request history",ar:"السجل التفصيلي لطلبات المخزن"},
"Procédures et documentation":{en:"Procedures & documentation",ar:"الإجراءات والوثائق"},
"Structure organisationnelle":{en:"Organizational structure",ar:"الهيكل التنظيمي"},
"Listes utilisées par Engineering":{en:"Lists used by Engineering",ar:"القوائم المستخدمة في Engineering"},
"Référentiels personnalisés":{en:"Custom registers",ar:"المرجعيات المخصصة"},
"Répartition des pannes par unité":{en:"Breakdown distribution by unit",ar:"توزيع الأعطال حسب الوحدة"},
"Top 10 équipements les plus en panne":{en:"Top 10 equipment by breakdown count",ar:"أكثر 10 معدات تعرضاً للأعطال"},
"Indicateurs de maintenance":{en:"Maintenance KPIs",ar:"مؤشرات الصيانة"},
"Code QR équipement":{en:"Equipment QR code",ar:"رمز QR للمعدة"},
"Fermer":{en:"Close",ar:"إغلاق"}
,
"Maintenance & Reliability":{en:"Maintenance & Reliability",ar:"الصيانة والموثوقية"},
"SOPHAL GMAO / ENGINEERING":{en:"SOPHAL GMAO / ENGINEERING",ar:"SOPHAL GMAO / هندسة الصيانة"},
"Site 01":{en:"Site 01",ar:"الموقع 01"},
"Site 02":{en:"Site 02",ar:"الموقع 02"},
"Ajouter":{en:"Add",ar:"إضافة"},
"Enregistrer":{en:"Save",ar:"حفظ"},
"Annuler":{en:"Cancel",ar:"إلغاء"}
,
"En attente":{en:"Pending",ar:"قيد الانتظار"},
"Approuvée":{en:"Approved",ar:"تمت الموافقة"},
"Sortie partielle":{en:"Partially issued",ar:"صرف جزئي"},
"Délivrée":{en:"Issued",ar:"تم الصرف"},
"Refusée":{en:"Rejected",ar:"مرفوض"},
"Statut inconnu":{en:"Unknown status",ar:"حالة غير معروفة"},
"délivrée(s)":{en:"issued",ar:"تم صرفها"}
});
const Tx=({value,lang:explicitLang}:{value:string;lang?:EngineeringLanguage})=>{const contextLang=useContext(EngineeringLanguageContext);return <>{translateEngineeringUi(value,explicitLang||contextLang)}</>;};
const engineeringTabs = (lang:"fr"|"en"|"ar"): { id: Tab; label: string }[] => {
  const labels = {
    fr:["Vue générale","Parc machines","Saisie panne / OT","Liste des pannes","Maintenance préventive","Temps de fonctionnement","Pièces de rechange","Demandes magasin","SOP","Paramètres / Référentiels","Statistiques & fiabilité"],
    en:["Overview","Equipment register","Breakdown / WO entry","Breakdown history","Preventive maintenance","Operating time","Spare parts","Warehouse requests","SOP","Settings / Reference data","Reliability & statistics"],
    ar:["نظرة عامة","سجل المعدات","تسجيل عطل / أمر عمل","سجل الأعطال","الصيانة الوقائية","وقت التشغيل","قطع الغيار","طلبات المخزن","إجراءات SOP","الإعدادات / البيانات المرجعية","الإحصائيات والموثوقية"]
  }[lang];
  // Personnel is maintained only in the central User Management workspace.
  // Keep the internal "people" tab for the embedded central Personnel editor, not as a standalone Engineering destination.
  return (["dashboard","equipment","breakdowns","breakdownList","pm","operating","parts","requests","sop","settings","stats"] as Tab[]).map((id,index)=>({id,label:labels[index]}));
};
const today = () => { const d = new Date(); const p = (n: number) => String(n).padStart(2, "0"); return d.getFullYear() + "-" + p(d.getMonth() + 1) + "-" + p(d.getDate()); };
const localDateTime = () => {
  const d = new Date();
  const p = (n: number) => String(n).padStart(2, "0");
  return d.getFullYear() + "-" + p(d.getMonth() + 1) + "-" + p(d.getDate()) + "T" + p(d.getHours()) + ":" + p(d.getMinutes());
};
const stamp = () => new Date().toISOString().replace("T", " ").slice(0, 19);
const addDaysIso = (date: string, days: number) => {
  if (!date) return "";
  const d = new Date(date + "T00:00:00Z");
  if (!Number.isFinite(d.getTime())) return "";
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
};
const getPmTiming = (row: Row, referenceDate = today()) => {
  const plannedDate = String(row.date_prevue || "").slice(0, 10);
  const tolerance = Math.max(0, Number(row.tolerance_jours ?? 0));
  const toleranceStart = addDaysIso(plannedDate, -tolerance);
  const toleranceEnd = addDaysIso(plannedDate, tolerance);
  const reminderDate = addDaysIso(toleranceEnd, -2);
  const savedStatus = String(row.statut || "").toLowerCase();
  if (savedStatus.includes("réalis") || savedStatus.includes("annul")) return { status: savedStatus.includes("annul") ? "Annulée" : "Réalisée", toleranceStart, toleranceEnd, reminderDate };
  if (!plannedDate || !toleranceStart || !toleranceEnd) return { status: "Date à vérifier", toleranceStart, toleranceEnd, reminderDate };
  if (referenceDate > toleranceEnd) return { status: "Hors tolérance", toleranceStart, toleranceEnd, reminderDate };
  if (referenceDate >= reminderDate) return { status: "Fin tolérance proche", toleranceStart, toleranceEnd, reminderDate };
  if (referenceDate >= toleranceStart) return { status: "Dans la tolérance", toleranceStart, toleranceEnd, reminderDate };
  return { status: "À venir", toleranceStart, toleranceEnd, reminderDate };
};

const normalizeUnitCode = (v: any) => String(v || "").replace(/^U3\/1$/, "U3-1").replace(/^U3\/2$/, "U3-2");
const uid = () => globalThis.crypto?.randomUUID?.() ?? "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, ch => { const r = Math.random() * 16 | 0; return (ch === "x" ? r : (r & 3 | 8)).toString(16); });
const generateWorkOrderReference = () => "WO-" + today().replaceAll("-", "") + "-" + uid().replaceAll("-", "").slice(0, 10).toUpperCase();
const datePart = (v: string) => v ? v.slice(0, 10) : "";
const timePart = (v: string) => v && v.includes("T") ? v.slice(11, 16) : "";
const dbDateTime = (v: string) => v ? v.replace("T", " ") : "";
const localInputDateTime = (date: string, time: string) => date ? date + "T" + (time || "00:00").slice(0, 5) : "";
const durationMinutes = (start: string, end: string) => {
  if (!start || !end) return "";
  const a = new Date(start).getTime(), b = new Date(end).getTime();
  return Number.isFinite(a) && Number.isFinite(b) && b >= a ? String(Math.round((b - a) / 60000)) : "";
};
const blankMachine = () => ({ id: "", source_system: "", tag: "", designation: "", site_id: "", unit_id: "", service_id: "", department_id: "", groupe: "", zone: "", marque: "", modele: "", numero_serie: "", date_mise_service: "", commentaire: "", actif: true });
const blankPerson = () => ({ id: "", matricule: "", nom: "", prenom: "", service: "", fonction: "", role: "technicien", username: "", email: "", telephone: "", site: "", type_contrat: "", date_recrutement: "", date_depart: "", date_debut_contrat: "", date_fin_contrat: "", commentaire_depart: "", initiale: "", actif: true, toutes_unites: false, units: [] as string[] });
const blankWO = () => ({ wo: "", date_panne: localDateTime(), unite: "", machine: "", area: "", probleme: "", commentaire: "", service: "", technicien: "", date_debut: "", date_fin: "", downtime: "0", statut: "Open" });
const blankPM = () => ({ machine_tag: "", unite: "", groupe: "", frequence: "Mensuelle", date_prevue: today(), tolerance_jours: "7", responsable: "", service_intervenant: "", statut: "Planifiée", commentaire: "", motif_report: "", id_sop: "" });
const defaultPmTolerance = (frequency: string, current: string) => {
  if (frequency === "Semestrielle") return "15";
  if (frequency === "Mensuelle" || frequency === "Trimestrielle") return "7";
  return current;
};
const blankTime = () => ({ machine: "", date_jour: today(), heures_planifiees: "24", run_hours: "0", run_minutes: "0", stop_hours: "0", stop_minutes: "0", commentaire: "" });
const blankSOP = () => ({ id: "", code: "", titre: "", version: "", machine: "", unite: "", date_application: today(), date_revision: "", validateur: "", chemin_fichier: "", commentaire: "", actif: true });
const equipmentQrPayload = (machine: Row) => {
  if (!machine.id) throw new Error("Identifiant canonique manquant pour cet équipement.");
  // Same stable deep link as the unified Equipment module: the UUID is resolved
  // against org_equipment after authentication and scope checks.
  return new URL("/?equipment=" + encodeURIComponent(String(machine.id)), window.location.origin).toString();
};
const standardReferenceSets: { type_liste: string; valeurs: string[] }[] = [
  { type_liste: "TYPE_MAINTENANCE", valeurs: ["Corrective", "Préventive"] },
  { type_liste: "STATUT_WO", valeurs: ["Open", "In progress", "Close", "Resolved"] },
  { type_liste: "FREQUENCE_PM", valeurs: ["Quotidienne", "Hebdomadaire", "Mensuelle", "Trimestrielle", "Semestrielle", "Annuelle", "Selon campagne"] },
  { type_liste: "STATUT_PM", valeurs: ["Planifiée", "Reportée", "Annulée", "Réalisée"] },
  { type_liste: "PRIORITE", valeurs: ["Basse", "Normale", "Haute", "Urgente"] },
  { type_liste: "STATUT_EQUIPEMENT", valeurs: ["Actif", "Inactif"] }
];

export default function EngineeringApp({ companyId, theme = "light", onBack, embedded = false, initialTab = "dashboard", sharedUser, brandPrimary, brandAccent, hideNavigation = false, currency = "DZD", moduleAccess, stockCompatibilityVisible = false, initialEquipmentId, stockWarehouses = [], stockCategories = [], myScopes = [], currentRole = "", stockLang = "fr", requestAccess }: { companyId: string; theme?: "dark" | "light"; onBack?: () => void; embedded?: boolean; initialTab?: Tab; sharedUser?: any; brandPrimary?: string; brandAccent?: string; hideNavigation?: boolean; currency?: string; moduleAccess?: { canView?: boolean; canCreate?: boolean; canEdit?: boolean; canDelete?: boolean }; stockCompatibilityVisible?: boolean; initialEquipmentId?: string | null; stockWarehouses?: Row[]; stockCategories?: Row[]; myScopes?: Row[]; currentRole?: string; stockLang?: "fr"|"en"|"ar"; requestAccess?: {isAdmin:boolean;canView:boolean;canCreate:boolean;canEdit:boolean;canDelete:boolean;canApprove:boolean;canIssue:boolean;canReceive:boolean;canTransfer:boolean;canInventory:boolean} }) {
  const COMPANY_ID = companyId;
  const db = supabase;
  const tabs = engineeringTabs(stockLang);
  const [user, setUser] = useState<any>(null);
  const [membershipRole, setMembershipRole] = useState("");
  const [authReady, setAuthReady] = useState(false);
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [recoveryMode, setRecoveryMode] = useState(false);
  const [newPassword, setNewPassword] = useState("");
  const [authError, setAuthError] = useState("");
  const [tab, setTab] = useState<Tab>(initialTab);
  useEffect(() => { setTab(initialTab); }, [initialTab]);

  const [machines, setMachines] = useState<Row[]>([]);
  const [personnel, setPersonnel] = useState<Row[]>([]);
  const [breakdowns, setBreakdowns] = useState<Row[]>([]);
  const [planned, setPlanned] = useState<Row[]>([]);
  const [completed, setCompleted] = useState<Row[]>([]);
  const [operating, setOperating] = useState<Row[]>([]);
  const [parts, setParts] = useState<Row[]>([]);
  const [partRefs, setPartRefs] = useState<Row[]>([]);
  const [machineParts, setMachineParts] = useState<Row[]>([]);
  const [stockCompatibilityRows, setStockCompatibilityRows] = useState<Row[]>([]);
  const [compatForm, setCompatForm] = useState({ equipment_id: "", piece_id: "" });
  const [machineScanValue, setMachineScanValue] = useState("");
  const [panneParts, setPanneParts] = useState<Row[]>([]);
  const [requests, setRequests] = useState<Row[]>([]);
  const [requestItems, setRequestItems] = useState<Row[]>([]);
  const [stockMovements, setStockMovements] = useState<Row[]>([]);
  const [links, setLinks] = useState<Row[]>([]);
  const [sops, setSops] = useState<Row[]>([]);
  const [referenceLists, setReferenceLists] = useState<Row[]>([]);
  const [sites, setSites] = useState<Row[]>([]);
  const [units, setUnits] = useState<Row[]>([]);
  const [services, setServices] = useState<Row[]>([]);
  const [busy, setBusy] = useState(false);
  const [lookupLoading, setLookupLoading] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  useEffect(() => {
    if (!error) return;
    let ctx: AudioContext | null = null;
    try {
      const AudioCtx = window.AudioContext || (window as any).webkitAudioContext;
      if (!AudioCtx) return;
      ctx = new AudioCtx();
      const audio = ctx;
      const playAlert = () => {
        const play = (start: number, frequency: number) => {
          const oscillator = audio.createOscillator(); const gain = audio.createGain();
          oscillator.type = "sine"; oscillator.frequency.value = frequency;
          gain.gain.setValueAtTime(0.0001, audio.currentTime + start);
          gain.gain.exponentialRampToValueAtTime(0.16, audio.currentTime + start + 0.025);
          gain.gain.exponentialRampToValueAtTime(0.0001, audio.currentTime + start + 0.24);
          oscillator.connect(gain); gain.connect(audio.destination);
          oscillator.start(audio.currentTime + start); oscillator.stop(audio.currentTime + start + 0.26);
        };
        play(0, 880); play(0.30, 660);
        window.setTimeout(() => { void audio.close().catch(() => undefined); }, 950);
      };
      if (audio.state === "suspended") void audio.resume().then(playAlert).catch(() => undefined);
      else playAlert();
    } catch { /* The centered visual alert remains available when device audio is blocked. */ }
    return () => { if (ctx && ctx.state !== "closed") void ctx.close().catch(() => undefined); };
  }, [error]);
  const [search, setSearch] = useState("");
  const [equipmentUnitFilter, setEquipmentUnitFilter] = useState("");
  const [equipmentStatusFilter, setEquipmentStatusFilter] = useState("active");
  const [qrMachine, setQrMachine] = useState<Row | null>(null);
  const [qrImageData, setQrImageData] = useState("");

  const [machineFormOpen, setMachineFormOpen] = useState(false);
  const [machineForm, setMachineForm] = useState(blankMachine());
  const [personFormOpen, setPersonFormOpen] = useState(false);
  const [personForm, setPersonForm] = useState(blankPerson());
  const [woForm, setWoForm] = useState(blankWO());
  const initialBreakdownApplied = useRef<string | null>(null);
  const [editingBreakdownId, setEditingBreakdownId] = useState<number | null>(null);
  const [woPieces, setWoPieces] = useState<Row[]>([]);
  const [pieceDraft, setPieceDraft] = useState({ piece_id: "", quantity: "1" });
  const [newPieceDraft, setNewPieceDraft] = useState({ reference: "", nom: "", quantity: "1" });
  const [pieceEntryMode, setPieceEntryMode] = useState<"team_available" | "store_request">("team_available");
  const [requestModalOpen, setRequestModalOpen] = useState(false);
  const [pendingStoreRequest, setPendingStoreRequest] = useState<Row | null>(null);
  const [pmForm, setPmForm] = useState(blankPM());
  const [editingPmId, setEditingPmId] = useState<number | null>(null);
  const [pmScheduleHistory, setPmScheduleHistory] = useState<Row[]>([]);
  const [completeForm, setCompleteForm] = useState({ pmId: "", technicien: "", date_debut: localDateTime(), date_fin: localDateTime(), downtime: "0", commentaire: "" });
  const [timeForm, setTimeForm] = useState(blankTime());
  const [partFormOpen, setPartFormOpen] = useState(false);
  const [partForm, setPartForm] = useState({ id: "", reference: "", nom: "", description: "", product_id: "", actif: true });
  const [sopFormOpen, setSopFormOpen] = useState(false);
  const [refFormOpen, setRefFormOpen] = useState(false);
  const [refForm, setRefForm] = useState({ id: "", type_liste: "", valeur: "", parent: "", ordre: "0", actif: true });
  const [sopForm, setSopForm] = useState(blankSOP());
  const [unitFilter, setUnitFilter] = useState("");
  const [statusFilter, setStatusFilter] = useState("");
  const [monthFilter, setMonthFilter] = useState("");
  const [timeUnitFilter, setTimeUnitFilter] = useState("");
  const [dashboardPeriod, setDashboardPeriod] = useState("month");
  const [breakdownDisplayLimit, setBreakdownDisplayLimit] = useState(100);
  const [pmDisplayLimit, setPmDisplayLimit] = useState(100);
  const [completedPmDisplayLimit, setCompletedPmDisplayLimit] = useState(100);
  const [operatingDisplayLimit, setOperatingDisplayLimit] = useState(100);
  const [dashboardStart, setDashboardStart] = useState(() => { const d = new Date(); return d.getFullYear()+"-"+String(d.getMonth()+1).padStart(2,"0")+"-01"; });
  const [dashboardEnd, setDashboardEnd] = useState(today());
  const [dashboardUnit, setDashboardUnit] = useState("");
  const [dashboardStatus, setDashboardStatus] = useState("");
  const [dashboardType, setDashboardType] = useState("all");

  const canManage = moduleAccess
    ? moduleAccess.canCreate === true || moduleAccess.canEdit === true
    : ["owner", "admin", "director", "manager", "supervisor"].includes(membershipRole);
  const canCreatePM = moduleAccess
    ? moduleAccess.canCreate === true
    : canManage;
  const canEditPM = moduleAccess
    ? moduleAccess.canEdit === true
    : canManage || membershipRole === "shift_leader";
  const canPlanPM = canCreatePM || canEditPM;
  const canCreateStaff = ["owner", "admin"].includes(membershipRole);
  const canEditStaff = ["owner", "admin"].includes(membershipRole);
  const canManageMachineParts = moduleAccess
    ? moduleAccess.canCreate === true || moduleAccess.canEdit === true
    : canManage || ["shift_leader", "technician"].includes(membershipRole);

  useEffect(() => {
    if (!db) { setAuthReady(true); return; }
    if (embedded && sharedUser) { setUser(sharedUser); setAuthReady(true); return; }
    db.auth.getSession().then(({ data }) => { setUser(data.session?.user ?? null); setAuthReady(true); });
    const { data } = db.auth.onAuthStateChange((event, session) => { if (event === "PASSWORD_RECOVERY") setRecoveryMode(true); setUser(session?.user ?? null); });
    return () => data.subscription.unsubscribe();
  }, [db, embedded, sharedUser?.id]);

  const load = useCallback(async () => {
    if (!db || !user) return;
    setBusy(true); setError("");
    try {
      const { data: membership, error: membershipError } = await db.from("company_members").select("role,is_active").eq("company_id", COMPANY_ID).eq("user_id", user.id).maybeSingle();
      if (membershipError) throw membershipError;
      if (!membership?.is_active) throw new Error("Compte authentifié, mais aucun accès actif à SOPHAL SPA n'est attribué.");
      setMembershipRole(String(membership.role || ""));
      const results = await Promise.all([
        fetchEngineeringRows(() => db.from("org_equipment").select("id,company_id,engineering_legacy_id,equipment_tag,name,manufacturer,model,serial_number,source_system,source_unit,source_site,source_group,source_zone,location,commissioned_at,engineering_department,engineering_comment,engineering_date_mise_service,org_node_id,site_node_id,is_active,status").eq("company_id", COMPANY_ID).order("equipment_tag")),
        db.rpc("list_engineering_assigned_staff", { p_company_id: COMPANY_ID }).then(({ data, error }) => ({ data: data || [], error })),
        fetchEngineeringRows(() => db.from("iam_assignments").select("personnel_id,org_node_id").eq("company_id", COMPANY_ID).eq("is_active", true).not("personnel_id","is",null)),
        fetchEngineeringRows(() => db.from("iam_user_personnel_links").select("personnel_id,user_id").eq("company_id", COMPANY_ID).order("personnel_id")),
        fetchEngineeringRows(() => db.from("iam_assignments").select("user_id,org_node_id").eq("company_id", COMPANY_ID).eq("is_active", true).not("user_id","is",null)),
        fetchEngineeringRows(() => db.from("pannes").select("*").eq("company_id", COMPANY_ID).order("id", { ascending: false })),
        fetchEngineeringRows(() => db.from("pm_programmees").select("*").eq("company_id", COMPANY_ID).order("date_prevue").order("id")),
        fetchEngineeringRows(() => db.from("pm_realisees").select("*").eq("company_id", COMPANY_ID).order("id", { ascending: false })),
        fetchEngineeringRows(() => db.from("operating_time").select("*").eq("company_id", COMPANY_ID).order("date_jour", { ascending: false }).order("id", { ascending: false })),
        fetchEngineeringRows(() => db.from("products").select("id,sku,name,unit,purchase_price,min_stock,category_id,is_active").eq("company_id", COMPANY_ID).order("sku")),
        fetchEngineeringRows(() => db.from("engineering_part_refs").select("*").eq("company_id", COMPANY_ID).order("nom").order("id")),
        fetchEngineeringRows(() => db.from("machine_pieces").select("*").eq("company_id", COMPANY_ID).order("id")),
        (stockCompatibilityVisible
          ? fetchEngineeringRows(() => db.from("spare_part_equipment_compatibility").select("id,product_id,equipment_id,equipment_tag,part_reference,part_designation,quantity_per_equipment,is_critical").eq("company_id", COMPANY_ID).order("equipment_tag").order("id"))
          : Promise.resolve({ data: [], error: null })),
        fetchEngineeringRows(() => db.from("panne_pieces").select("*").eq("company_id", COMPANY_ID).order("id", { ascending: false })),
        fetchEngineeringRows(() => db.from("spare_part_requests").select("id,request_number,status,created_at,equipment_id,unit_id,work_order_reference,equipment_tag").eq("company_id", COMPANY_ID).order("created_at", { ascending: false }).order("id", { ascending: false })),
        fetchEngineeringRows(() => db.from("spare_part_request_items").select("id,request_id,product_id,warehouse_id,requested_quantity,approved_quantity,issued_quantity").eq("company_id", COMPANY_ID).order("product_id")),
        fetchEngineeringRows(() => db.from("engineering_stock_work_order_links").select("id,panne_id,spare_part_request_id,created_at").eq("company_id", COMPANY_ID).order("id")),
        (stockCompatibilityVisible ? fetchEngineeringRows(() => db.from("stock_movements").select("id,product_id,warehouse_id,movement_type,quantity,reference_type,reference_id,occurred_at").eq("company_id", COMPANY_ID).in("reference_type", ["spare_part_request", "test_request_reversal"]).order("occurred_at", { ascending: false })) : Promise.resolve({ data: [], error: null })),
        fetchEngineeringRows(() => db.from("sop").select("*").eq("company_id", COMPANY_ID).order("code").order("id")),
        fetchEngineeringRows(() => db.from("iam_org_nodes").select("id,node_type,parent_id,location_node_id,code,name,is_active").eq("company_id", COMPANY_ID).order("name").order("id")),
        fetchEngineeringRows(() => db.from("ref_listes").select("*").eq("company_id", COMPANY_ID).order("type_liste").order("ordre").order("id"))
      ]);
      const failedQuery = results.find((q: any) => q.error);
      if (failedQuery?.error) throw new Error("Chargement Engineering — " + failedQuery.error.message);
      const [equipmentRows, staffRows, staffUnitRows, personnelAccountLinks, personnelScopeRows, panneRows, pmRows, realizedRows, timeRows, productRows, partRows, machinePartRows, stockCompatibilityData, pannePartRows, requestRows, requestItemRows, linkRows, stockMovementRows, sopRows, orgNodeRows, refRows] = results.map((q: any) => q.data || []);
      const orgNodeById = new Map((orgNodeRows as any[]).map((x:any)=>[String(x.id),x]));
      const ancestorOf=(node:any,type:string)=>{let current=node;const seen=new Set<string>();while(current&&!seen.has(String(current.id))){seen.add(String(current.id));if(current.node_type===type)return current;current=current.parent_id?orgNodeById.get(String(current.parent_id)):null;}return null;};
      const unitRows=(orgNodeRows as any[]).filter((x:any)=>x.node_type==="unit"&&x.is_active).map((x:any)=>({...x,site_id:x.location_node_id||ancestorOf(x,"site")?.id||null,service_id:x.parent_id||null,department_id:ancestorOf(x,"department")?.id||null}));
      const siteRows=(orgNodeRows as any[]).filter((x:any)=>x.node_type==="site"&&x.is_active);
      const serviceRows=(orgNodeRows as any[]).filter((x:any)=>x.node_type==="service"&&x.is_active).map((x:any)=>({...x,site_id:x.location_node_id||ancestorOf(x,"site")?.id||null,unit_id:null}));
      const unitNames = new Map(unitRows.map((x: any) => [x.id, normalizeUnitCode(x.code || x.name)]));
      const siteNames = new Map(siteRows.map((x: any) => [x.id, [x.code, x.name].filter(Boolean).join(" · ")]));
      const staffUnits = new Map<string, string[]>();
      staffUnitRows.forEach((x: any) => {const node:any=orgNodeById.get(String(x.org_node_id));if(x.personnel_id&&node){const value=String(node.code||node.name||"").replaceAll("/","-");staffUnits.set(String(x.personnel_id),[...(staffUnits.get(String(x.personnel_id))||[]),value]);}});
      const effectifByUser = new Map<string,string>((personnelAccountLinks as any[]).map((x:any)=>[String(x.user_id),String(x.personnel_id)]));
      const linkedEffectifIds = new Set<string>((personnelAccountLinks as any[]).map((x:any)=>String(x.personnel_id)));
      const centralStaffUnits = new Map<string,string[]>();
      (personnelScopeRows as any[]).forEach((scope:any)=>{
        const effectifId=effectifByUser.get(String(scope.user_id));if(!effectifId)return;
        const node:any=orgNodeById.get(String(scope.org_node_id));if(!node||!["unit","service"].includes(node.node_type))return;
        const code=String(node.code||node.name||"").replaceAll("/","-");
        const duplicates=node.node_type==="service"?(serviceRows.filter((x:any)=>String(x.code||x.name||"")===String(node.code||node.name||"")).length>1):false;
        const site=siteRows.find((x:any)=>String(x.id)===String(node.location_node_id));
        const value=duplicates?code+"@"+String(site?.code||site?.name||node.location_node_id||""):code;
        centralStaffUnits.set(effectifId,[...(centralStaffUnits.get(effectifId)||[]),value]);
      });
      setMachines(equipmentRows.map((x: any) => ({
        id: x.engineering_legacy_id ?? x.id, org_equipment_id: x.id, source_system: x.source_system, tag: x.equipment_tag, designation: x.name,
        unite: x.source_unit || unitNames.get(ancestorOf(orgNodeById.get(String(x.org_node_id)),"unit")?.id) || "", site: x.source_site || siteNames.get(x.site_node_id) || "",
        marque: x.manufacturer, modele: x.model, numero_serie: x.serial_number,
        groupe: x.source_group || "", zone: x.source_zone || x.location || "",
        date_mise_service: x.engineering_date_mise_service || x.commissioned_at || "",
        commentaire: x.engineering_comment || x.notes || "", unit_id: ancestorOf(orgNodeById.get(String(x.org_node_id)),"unit")?.id || null, site_id: x.site_node_id || null,
        service_id: ancestorOf(orgNodeById.get(String(x.org_node_id)),"service")?.id || null, department_id: ancestorOf(orgNodeById.get(String(x.org_node_id)),"department")?.id || null, status: x.status, actif: x.is_active,
        raw: x
      })));
      setPersonnel(staffRows.map((x: any) => ({ ...x, units: linkedEffectifIds.has(String(x.id)) ? Array.from(new Set(centralStaffUnits.get(String(x.id)) || [])) : (Array.isArray(x.units) ? x.units : (staffUnits.get(x.id) || [])) })));
      setBreakdowns(panneRows); setPlanned(pmRows); setCompleted(realizedRows); setOperating(timeRows);
      setParts(productRows); setPartRefs(partRows); setMachineParts(machinePartRows); setStockCompatibilityRows(stockCompatibilityData); setPanneParts(pannePartRows);
      setRequests(requestRows); setRequestItems(requestItemRows); setLinks(linkRows); setStockMovements(stockMovementRows); setSops(sopRows); setUnits(unitRows); setSites(siteRows); setServices(serviceRows); setReferenceLists(refRows);
    } catch (e: any) { setError(e?.message ?? "Erreur de chargement des données Engineering."); }
    finally { setBusy(false); }
  }, [db, user, COMPANY_ID, stockCompatibilityVisible]);

  useEffect(() => { void load(); }, [load]);

  useEffect(() => {
    if (!db || !user || tab !== "pm") return;
    let active = true;
    const loadScheduleHistory = async () => {
      const { data, error } = await db.from("engineering_pm_schedule_history")
        .select("id,company_id,pm_id,machine_tag,old_values,new_values,reason,changed_by,changed_at")
        .eq("company_id", COMPANY_ID).order("changed_at", { ascending: false }).limit(100);
      if (!active) return;
      if (error) setError("Historique du calendrier PM — " + error.message);
      else setPmScheduleHistory(data || []);
    };
    void loadScheduleHistory();
    return () => { active = false; };
  }, [db, user, tab, COMPANY_ID, planned]);

  // Load the small set of lookup data used by the breakdown form independently.
  // The form no longer waits for the full maintenance history, PM, stock and reports queries.
  useEffect(() => {
    if (!db || !user) return;
    let cancelled = false;
    const loadBreakdownLookups = async () => {
      setLookupLoading(true);
      try {
        const [equipmentResult, orgNodesResult] = await Promise.all([
          withEngineeringReadSlot<any>(async () => await db.from("org_equipment")
            .select("id,company_id,engineering_legacy_id,equipment_tag,name,manufacturer,model,serial_number,source_system,source_unit,source_site,source_group,source_zone,location,commissioned_at,engineering_department,engineering_comment,engineering_date_mise_service,org_node_id,site_node_id,is_active,status")
            .eq("company_id", COMPANY_ID).order("equipment_tag").limit(1000)),
          withEngineeringReadSlot<any>(async () => await db.from("iam_org_nodes").select("id,node_type,parent_id,location_node_id,code,name,is_active")
            .eq("company_id", COMPANY_ID).order("name").order("id").limit(1000))
        ]);
        const failed = [equipmentResult, orgNodesResult].find(result => result.error);
        if (failed?.error) throw failed.error;
        if (cancelled) return;
        const equipmentRows = equipmentResult.data || [];
        const orgNodeRows = orgNodesResult.data || [];
        const nodeById = new Map(orgNodeRows.map((x:any)=>[String(x.id),x]));
        const ancestorOf=(node:any,type:string)=>{let current=node;const seen=new Set<string>();while(current&&!seen.has(String(current.id))){seen.add(String(current.id));if(current.node_type===type)return current;current=current.parent_id?nodeById.get(String(current.parent_id)):null;}return null;};
        const unitRows = orgNodeRows.filter((x:any)=>x.node_type==="unit"&&x.is_active).map((x:any)=>({...x,site_id:x.location_node_id||ancestorOf(x,"site")?.id||null,service_id:x.parent_id||null}));
        const siteRows = orgNodeRows.filter((x:any)=>x.node_type==="site"&&x.is_active);
        const serviceRows = orgNodeRows.filter((x:any)=>x.node_type==="service"&&x.is_active).map((x:any)=>({...x,site_id:x.location_node_id||ancestorOf(x,"site")?.id||null,unit_id:null}));
        const unitNames = new Map(unitRows.map((x: any) => [x.id, normalizeUnitCode(x.code || x.name)]));
        const siteNames = new Map(siteRows.map((x: any) => [x.id, [x.code, x.name].filter(Boolean).join(" · ")]));
        setMachines(equipmentRows.map((x: any) => {
          const node:any=nodeById.get(String(x.org_node_id));
          return {
            id: x.engineering_legacy_id ?? x.id, org_equipment_id: x.id, source_system: x.source_system,
            tag: x.equipment_tag, designation: x.name, unite: x.source_unit || unitNames.get(ancestorOf(node,"unit")?.id) || "",
            site: x.source_site || siteNames.get(x.site_node_id) || "", marque: x.manufacturer, modele: x.model,
            numero_serie: x.serial_number, groupe: x.source_group || "", zone: x.source_zone || x.location || "",
            date_mise_service: x.engineering_date_mise_service || x.commissioned_at || "",
            commentaire: x.engineering_comment || x.notes || "", unit_id: ancestorOf(node,"unit")?.id || null, site_id: x.site_node_id || null,
            service_id: ancestorOf(node,"service")?.id || null, department_id: ancestorOf(node,"department")?.id || null, status: x.status, actif: x.is_active, raw: x
          };
        }));
        setUnits(unitRows);
        setSites(siteRows);
        setServices(serviceRows);
      } catch (lookupError: any) {
        if (!cancelled) setError(lookupError?.message || "Impossible de charger les unités et équipements.");
      } finally {
        if (!cancelled) setLookupLoading(false);
      }
    };
    void loadBreakdownLookups();
    return () => { cancelled = true; };
  }, [db, user?.id, COMPANY_ID]);
  useEffect(() => {
    let cancelled = false;
    if (!qrMachine) { setQrImageData(""); return; }
    setQrImageData("");
    QRCode.toDataURL(equipmentQrPayload(qrMachine), { errorCorrectionLevel: "H", width: 480, margin: 2 })
      .then((source: string) => new Promise<string>(resolve => {
        const canvas = document.createElement("canvas"); canvas.width = 480; canvas.height = 480;
        const context = canvas.getContext("2d");
        if (!context) { resolve(source); return; }
        const qr = new Image();
        qr.onload = () => {
          context.drawImage(qr, 0, 0, 480, 480);
          const logo = new Image();
          logo.onload = () => {
            const size = 54, x = (480-size)/2, y = (480-size)/2;
            context.fillStyle = "#fff"; context.beginPath(); context.roundRect(x-9,y-9,size+18,size+18,13); context.fill();
            context.drawImage(logo,x,y,size,size); resolve(canvas.toDataURL("image/png"));
          };
          logo.onerror = () => resolve(source); logo.src = "/engineering/engineering-logo.svg";
        };
        qr.onerror = () => resolve(source); qr.src = source;
      }))
      .then((data: string) => { if (!cancelled) setQrImageData(data); })
      .catch(() => { if (!cancelled) setError("Génération locale du QR impossible pour cet équipement."); });
    return () => { cancelled = true; };
  }, [qrMachine]);


  const machineByTag = useMemo(() => new Map(machines.map(m => [m.tag, m])), [machines]);
  useEffect(() => {
    if (!initialEquipmentId) { initialBreakdownApplied.current = null; return; }
    if (initialBreakdownApplied.current === initialEquipmentId || !machines.length) return;
    const machine = machines.find(m => m.org_equipment_id === initialEquipmentId);
    if (!machine) return;
    initialBreakdownApplied.current = initialEquipmentId;
    setEditingBreakdownId(null);
    setWoPieces([]);
    setPieceDraft({ piece_id: "", quantity: "1" });
    setWoForm({ ...blankWO(), unite: machine.unite || "", machine: machine.tag, service: machine.raw?.engineering_department || "" });
    setError("");
  }, [initialEquipmentId, machines]);
  const reliability = calculateReliabilityKpis({ breakdowns, operating, plannedPmCount: planned.length, completedPmCount: completed.length });
  const openBreakdowns = breakdowns.filter(x => !isClosedGmaoStatus(x.statut));
  const runHours = reliability.runHours;
  const stopHours = reliability.stopHours;
  const plannedHours = reliability.plannedHours;
  const totalDowntime = reliability.totalDowntimeMinutes;
  const mttr = reliability.mttrMinutes;
  const mtbf = reliability.mtbfHours;
  const availability = reliability.availabilityPercent;
  const pmCompletionRate = reliability.pmCompletionPercent;
  const productPriceById = new Map(parts.map((x: Row) => [x.id, Number(x.purchase_price || 0)]));
  const issuedMaterialCost = requestItems.reduce((sum: number, x: Row) => sum + Number(x.issued_quantity || 0) * (productPriceById.get(x.product_id) || 0), 0);
  const issuedPartQuantity = requestItems.reduce((sum: number, x: Row) => sum + Number(x.issued_quantity || 0), 0);
  const money = (value: number) => new Intl.NumberFormat("fr-DZ",{style:"currency",currency,maximumFractionDigits:0}).format(value||0);
  const filteredBreakdowns = breakdowns.filter(x => {
    const text = [x.wo, x.machine, x.probleme, x.unite, x.service, x.area, x.technicien, x.statut].join(" ").toLowerCase();
    return text.includes(search.toLowerCase()) && (!unitFilter || x.unite === unitFilter) &&
      (!statusFilter || String(x.statut || "").toLowerCase() === statusFilter.toLowerCase()) &&
      (!monthFilter || String(x.date_panne || "").slice(0, 7) === monthFilter);
  });
  const pmMonitoring: Row[] = planned.map((row: Row) => ({ ...row, timing: getPmTiming(row) }));
  const filteredPM = pmMonitoring.filter(x => [x.machine_tag, x.machine_designation, x.unite, x.frequence, x.statut, x.responsable, x.timing.status].some(v => String(v ?? "").toLowerCase().includes(search.toLowerCase())));
  const activePmMonitoring = pmMonitoring.filter(x => !["Réalisée", "Annulée"].includes(x.timing.status));
  const pmDueSoon = activePmMonitoring.filter(x => x.timing.status === "Fin tolérance proche").length;
  const pmWithinTolerance = activePmMonitoring.filter(x => x.timing.status === "Dans la tolérance").length;
  const pmOverdue = activePmMonitoring.filter(x => x.timing.status === "Hors tolérance").length;
  const pmUpcoming = activePmMonitoring.filter(x => x.timing.status === "À venir").length;
  const unitBreakdownSummary = useMemo(() => {
    const grouped = new Map<string, { total: number; open: number; downtime: number }>();
    breakdowns.forEach(row => {
      const key = String(row.unite || "Non affectée");
      const value = grouped.get(key) || { total: 0, open: 0, downtime: 0 };
      value.total += 1;
      if (!isClosedGmaoStatus(row.statut)) value.open += 1;
      value.downtime += Number(row.downtime || 0);
      grouped.set(key, value);
    });
    return [...grouped.entries()].sort((a, b) => b[1].total - a[1].total);
  }, [breakdowns]);
  const machineBreakdownSummary = useMemo(() => {
    const grouped = new Map<string,{unit:string;total:number;open:number;downtime:number}>();
    breakdowns.forEach(row=>{
      const key=String(row.machine||row.equipment_id||"Machine non renseignée");
      const value=grouped.get(key)||{unit:String(row.unite||"—"),total:0,open:0,downtime:0};
      value.total+=1;
      if (!isClosedGmaoStatus(row.statut)) value.open += 1;
      value.downtime+=Number(row.downtime||0);
      grouped.set(key,value);
    });
    return [...grouped.entries()].sort((a,b)=>b[1].total-a[1].total||b[1].downtime-a[1].downtime).slice(0,10);
  },[breakdowns]);

  async function sendPasswordRecovery() {
    if (!db || !email.trim()) { setAuthError("Saisissez votre adresse e-mail avant de demander la réinitialisation."); return; }
    setBusy(true); setAuthError("");
    const { error } = await db.auth.resetPasswordForEmail(email.trim(), { redirectTo: window.location.origin });
    if (error) setAuthError(error.message);
    else setAuthError("Si cette adresse correspond à un compte, un e-mail de réinitialisation va être envoyé.");
    setBusy(false);
  }
  async function saveRecoveredPassword(e: FormEvent) {
    e.preventDefault(); if (!db) return;
    if (newPassword.length < 8) { setAuthError("Le nouveau mot de passe doit contenir au moins 8 caractères."); return; }
    setBusy(true); setAuthError("");
    const { error } = await db.auth.updateUser({ password: newPassword });
    if (error) setAuthError(error.message);
    else { setRecoveryMode(false); setNewPassword(""); setPassword(""); setAuthError("Mot de passe mis à jour avec succès."); }
    setBusy(false);
  }
  async function signIn(e: FormEvent) {
    e.preventDefault(); if (!db) return;
    setBusy(true); setAuthError("");
    const { error } = await db.auth.signInWithPassword({ email: email.trim(), password });
    if (error) setAuthError(error.message);
    setBusy(false);
  }
  async function signOut() { if (db) await db.auth.signOut(); setUser(null); }

  function openMachine(row?: Row) {
    if (!row) { setMachineForm(blankMachine()); setMachineFormOpen(true); return; }
    setMachineForm({
      id: row.org_equipment_id, source_system: row.raw?.source_system || row.source_system || "", tag: row.tag || "", designation: row.designation || "",
      site_id: row.site_id || "", unit_id: row.unit_id || "", service_id: row.service_id || "",
      department_id: row.department_id || "", groupe: row.groupe || "", zone: row.zone || "",
      marque: row.marque || "", modele: row.modele || "", numero_serie: row.numero_serie || "",
      date_mise_service: row.date_mise_service || "", commentaire: row.commentaire || "", actif: row.actif !== false
    });
    setMachineFormOpen(true);
  }
  async function saveMachine(e: FormEvent) {
    e.preventDefault(); if (!db) return;
    const site = sites.find(x => x.id === machineForm.site_id);
    const unit = units.find(x => x.id === machineForm.unit_id);
    const service = services.find(x => x.id === machineForm.service_id);
    if (machineForm.id && machineForm.source_system === "engineering") { setError("Cet équipement est synchronisé depuis la source Engineering et protégé contre les modifications directes. Modifiez-le dans la source, puis relancez la synchronisation."); return; }
    if (!site || !machineForm.tag.trim() || !machineForm.designation.trim()) { setError("Renseignez le tag, la désignation et le site de l'équipement."); return; }
    const payload = {
      company_id: COMPANY_ID, site_id: machineForm.site_id, unit_id: machineForm.unit_id || null,
      service_id: machineForm.service_id || null, department_id: machineForm.department_id || null,
      equipment_tag: machineForm.tag.trim(), name: machineForm.designation.trim(),
      manufacturer: machineForm.marque || null, model: machineForm.modele || null,
      serial_number: machineForm.numero_serie || null, location: machineForm.zone || null,
      status: machineForm.actif ? "active" : "inactive", is_active: !!machineForm.actif,
      notes: machineForm.commentaire || null, source_system: machineForm.id ? (machineForm.source_system || "sophal-gmao") : "sophal-gmao",
      source_unit: unit ? normalizeUnitCode(unit.code || unit.name) : "",
      source_site: site ? [site.code, site.name].filter(Boolean).join(" · ") : "",
      source_group: machineForm.groupe || null, source_zone: machineForm.zone || null,
      commissioned_at: machineForm.date_mise_service || null,
      engineering_department: service?.name || null, engineering_comment: machineForm.commentaire || null,
      engineering_date_mise_service: machineForm.date_mise_service || null,
      engineering_source: "SOPHAL-GMAO", source_updated_at: new Date().toISOString(), updated_at: new Date().toISOString()
    };
    setBusy(true); setError(""); setNotice("");
    const result = machineForm.id
      ? await db.from("org_equipment").update(payload).eq("id", machineForm.id).eq("company_id", COMPANY_ID)
      : await db.from("org_equipment").insert(payload);
    if (result.error) setError(result.error.message);
    else { setNotice(machineForm.id ? "Fiche équipement mise à jour." : "Équipement ajouté au référentiel commun."); setMachineFormOpen(false); await load(); }
    setBusy(false);
  }

  function openPerson(row?: Row) {
    setPersonForm(row ? {
      id: row.id, matricule: row.matricule || "", nom: row.nom || "", prenom: row.prenom || "",
      service: row.service || "", fonction: row.fonction || "", role: row.role || "technicien",
      username: row.username || "", email: row.email || "", telephone: row.telephone || "",
      site: row.site || "", type_contrat: row.type_contrat || "", date_recrutement: row.date_recrutement || "",
      date_depart: row.date_depart || "", date_debut_contrat: row.date_debut_contrat || "",
      date_fin_contrat: row.date_fin_contrat || "", commentaire_depart: row.commentaire_depart || "",
      initiale: row.initiale || "", actif: row.actif !== false, toutes_unites: !!row.toutes_unites,
      units: row.units || []
    } : blankPerson());
    setPersonFormOpen(true);
  }
  async function savePerson(e: FormEvent) {
    e.preventDefault(); if (!db) return;
    if (!personForm.matricule.trim() || !personForm.nom.trim() || !personForm.service.trim() || !personForm.fonction.trim()) {
      setError("Matricule, nom, département/service et fonction sont obligatoires."); return;
    }
    const payload: Row = {
      company_id: COMPANY_ID, matricule: personForm.matricule.trim(), nom: personForm.nom.trim(),
      prenom: personForm.prenom.trim(), service: personForm.service.trim(), fonction: personForm.fonction.trim(),
      role: personForm.role, username: personForm.username || null, email: personForm.email || null,
      telephone: personForm.telephone || null, site: personForm.site || null, type_contrat: personForm.type_contrat || null,
      date_recrutement: personForm.date_recrutement || null, date_depart: personForm.date_depart || null,
      date_debut_contrat: personForm.date_debut_contrat || null, date_fin_contrat: personForm.date_fin_contrat || null,
      commentaire_depart: personForm.commentaire_depart || null, initiale: personForm.initiale || null,
      actif: !!personForm.actif, toutes_unites: !!personForm.toutes_unites, updated_at: new Date().toISOString()
    };
    setBusy(true); setError(""); setNotice("");
    let savedId = personForm.id;
    if (savedId) {
      const { error } = await db.from("effectif").update(payload).eq("id", savedId).eq("company_id", COMPANY_ID);
      if (error) { setError(error.message); setBusy(false); return; }
    } else {
      const { data, error } = await db.from("effectif").insert({ ...payload, id: uid() }).select("id").single();
      if (error) { setError(error.message); setBusy(false); return; }
      savedId = data.id;
    }
    if (personForm.units.length) {
      const { error } = await db.from("effectif_unites").upsert(personForm.units.map(unite => ({ company_id: COMPANY_ID, effectif_id: savedId, unite })), { onConflict: "effectif_id,unite" });
      if (error) { setError("Fiche personnel enregistrée, mais les affectations d'unités n'ont pas été enregistrées : " + error.message); setBusy(false); return; }
    }
    const { data: linkedAccount, error: linkReadError } = await db.from("effectif_user_links").select("user_id").eq("company_id", COMPANY_ID).eq("effectif_id", savedId).maybeSingle();
    if (linkReadError) { setError("Fiche personnel enregistrée, mais le lien du compte n'a pas pu être vérifié : " + linkReadError.message); setBusy(false); return; }
    if (linkedAccount?.user_id) {
      const { error: scopeSyncError } = await db.rpc("sync_effectif_user_scopes", { p_company_id: COMPANY_ID, p_effectif_id: savedId, p_legacy_labels: personForm.units, p_replace: false });
      if (scopeSyncError) { setError("Fiche personnel enregistrée, mais les affectations centrales n'ont pas été synchronisées : " + scopeSyncError.message); setBusy(false); return; }
    }
    setNotice(personForm.id ? "Fiche personnel mise à jour." : "Nouveau membre ajouté à l'effectif.");
    setPersonFormOpen(false); await load(); setBusy(false);
  }

  function openBreakdown(row?: Row) {
    if (!row) {
      setEditingBreakdownId(null); setWoForm(blankWO()); setWoPieces([]); setPieceDraft({ piece_id: "", quantity: "1" }); setNewPieceDraft({ reference: "", nom: "", quantity: "1" }); setPieceEntryMode("team_available"); setTab("breakdowns"); return;
    }
    setEditingBreakdownId(row.id);
    setWoForm({
      wo: row.wo || "", date_panne: localInputDateTime(row.date_panne || "", row.heure_panne || ""),
      unite: row.unite || "", machine: row.machine || "", area: row.area || "",
      probleme: row.probleme || "", commentaire: row.commentaire || "", service: row.service || "",
      technicien: row.technicien || "", date_debut: row.date_debut ? String(row.date_debut).replace(" ", "T").slice(0, 16) : "",
      date_fin: row.date_fin ? String(row.date_fin).replace(" ", "T").slice(0, 16) : "",
      downtime: String(row.downtime || 0), statut: row.statut || "Open"
    });
    setWoPieces(panneParts.filter(x => x.panne_id === row.id).map(x => ({ id: x.id, piece_id: String(x.piece_id || ""), quantity: String(x.quantite || 1), nom: x.nom, reference: x.reference, source_type: x.source_type || "team_available", existing: true })));
    setPieceDraft({ piece_id: "", quantity: "1" }); setNewPieceDraft({ reference: "", nom: "", quantity: "1" });
    setPieceEntryMode("team_available");
    setTab("breakdowns");
  }
  async function saveBreakdown(e: FormEvent) {
    e.preventDefault(); if (!db) return;
    const machine = machineByTag.get(woForm.machine);
    if (!machine || !woForm.probleme.trim() || !woForm.unite.trim()) { setError("Sélectionnez une unité, une machine et décrivez le problème."); return; }
    const wo = woForm.wo || (pendingStoreRequest ? "" : generateWorkOrderReference());
    const duplicateWoQuery = await db.from("pannes").select("id").eq("wo", wo).limit(2);
    if (duplicateWoQuery.error) { setError("Vérification du numéro WO impossible : " + duplicateWoQuery.error.message); return; }
    const duplicateWo = (duplicateWoQuery.data || []).find((row: any) => String(row.id) !== String(editingBreakdownId || ""));
    if (duplicateWo) { setError("Le numéro WO « " + wo + " » existe déjà dans SOPHAL GMAO. Aucun enregistrement n’a été effectué. Saisissez une autre référence WO."); return; }
    if (editingBreakdownId) {
      const existingLinks = links.filter(x => String(x.panne_id) === String(editingBreakdownId));
      if (existingLinks.length) {
        const linkedRequests = existingLinks.map(link => requests.find(r => String(r.id) === String(link.spare_part_request_id))).filter(Boolean);
        const linkedEquipmentIds = new Set(linkedRequests.map((r: any) => String(r.equipment_id || "")));
        const linkedWorkOrders = new Set(linkedRequests.map((r: any) => String(r.work_order_reference || "").trim()));
        if (linkedEquipmentIds.size && (linkedEquipmentIds.size !== 1 || !linkedEquipmentIds.has(String(machine.org_equipment_id)))) {
          setError("Modification bloquée : cet OT est lié à une demande magasin. L’équipement doit rester identique pour préserver la traçabilité."); return;
        }
        if (linkedWorkOrders.size && (linkedWorkOrders.size !== 1 || !linkedWorkOrders.has(wo))) {
          setError("Modification bloquée : cet OT est lié à une demande magasin. La référence WO doit rester identique pour préserver la traçabilité."); return;
        }
      }
    }
    const computed = durationMinutes(woForm.date_debut, woForm.date_fin);
    const downtime = computed !== "" ? Number(computed) : Math.max(0, Number(woForm.downtime || 0));
    const payload: Row = {
      company_id: COMPANY_ID, wo, date_panne: datePart(woForm.date_panne), heure_panne: timePart(woForm.date_panne),
      unite: woForm.unite, machine: machine.tag, equipment_id: machine.org_equipment_id,
      probleme: woForm.probleme.trim(), area: woForm.area || null, service: woForm.service || null,
      technicien: woForm.technicien || null, date_debut: dbDateTime(woForm.date_debut) || null,
      date_fin: dbDateTime(woForm.date_fin) || null, downtime, statut: woForm.statut,
      commentaire: woForm.commentaire || null, mois: datePart(woForm.date_panne).slice(0, 7),
      pieces_consommees: woPieces.length ? JSON.stringify(woPieces.map(x=>({piece_id:x.piece_id,quantity:x.quantity,nom:x.nom,reference:x.reference}))) : null,
      date_modification: stamp(), source: "sophal-gmao"
    };
    setBusy(true); setError(""); setNotice("");
    let panneId = editingBreakdownId;
    if (editingBreakdownId) {
      const { error } = await db.from("pannes").update(payload).eq("id", editingBreakdownId).eq("company_id", COMPANY_ID);
      if (error) { setError(error.code === "23505" || error.message?.includes("pannes_wo_key") ? "Ce numéro WO est déjà utilisé. Vérifiez la référence WO et réessayez ; aucune donnée existante n’a été modifiée." : error.message); setBusy(false); return; }
    } else {
      const { data, error } = await db.from("pannes").insert({ ...payload, uuid: uid(), date_creation: stamp() }).select("id").single();
      if (error) { setError(error.code === "23505" || error.message?.includes("pannes_wo_key") ? "Ce numéro WO est déjà utilisé. Le numéro automatique a été régénéré ; réessayez. Aucune panne existante n’a été modifiée." : error.message); setBusy(false); return; }
      panneId = data.id;
    }
    const existingPartRows = woPieces.filter(x => x.existing && x.id);
    // New free-text parts are recorded on panne_pieces only. The technical
    // reference catalogue remains protected by its own stricter RLS policy.
    const partRows = woPieces.filter(x => !x.existing && (x.piece_id || String(x.nom || "").trim())).map(x => {
      const ref = partRefs.find(p => String(p.id) === String(x.piece_id));
      return {
        company_id: COMPANY_ID, panne_id: panneId, piece_id: ref?.id || null, machine: machine.tag, wo, source_type: x.source_type || "team_available",
        reference: ref?.reference || String(x.reference || "").trim() || null, nom: ref?.nom || String(x.nom || "").trim() || "Pièce",
        quantite: Math.max(1, Number(x.quantity || 1)), date_utilisation: datePart(woForm.date_panne) || today(),
        technicien: woForm.technicien || null, equipment_id: machine.org_equipment_id
      };
    });
    // Persist quantity and WO metadata edits for parts already linked to this breakdown.
    // Existing associations are updated in place; this flow never deletes historical rows.
    const existingPartResults = await Promise.all(existingPartRows.map(async (x: Row) => {
      const ref = partRefs.find(p => String(p.id) === String(x.piece_id));
      return db.from("panne_pieces").update({
        quantite: Math.max(1, Number(x.quantity || 1)), machine: machine.tag, wo, source_type: x.source_type || "team_available",
        reference: ref?.reference || x.reference || null, nom: ref?.nom || x.nom || "Pièce",
        date_utilisation: datePart(woForm.date_panne) || today(),
        technicien: woForm.technicien || null, equipment_id: machine.org_equipment_id
      }).eq("id", x.id).eq("company_id", COMPANY_ID).eq("panne_id", panneId);
    }));
    const existingPartError = existingPartResults.find((result: any) => result.error)?.error;
    if (existingPartError) {
      setError("WO enregistré, mais la mise à jour des pièces déjà liées a échoué : " + existingPartError.message);
      setBusy(false); await load(); return;
    }
    if (partRows.length) {
      const { error } = await db.from("panne_pieces").insert(partRows);
      if (error) { setError("WO enregistré, mais les nouvelles pièces consommées n'ont pas été liées : " + error.message); setBusy(false); await load(); return; }
    }
    if (pendingStoreRequest) {
      if (pendingStoreRequest.workOrderReference !== wo || pendingStoreRequest.equipmentId !== machine.org_equipment_id) {
        setError("La demande " + pendingStoreRequest.requestNumber + " est associée à un autre WO ou équipement. Conservez la référence et l’équipement sélectionnés pour terminer le rattachement.");
        setBusy(false); await load(); return;
      }
      setEditingBreakdownId(panneId);
      const { error: linkError } = await db.rpc("link_engineering_spare_part_request_to_panne", {
        p_panne_id: panneId, p_request_id: pendingStoreRequest.id, p_company_id: COMPANY_ID
      });
      if (linkError) {
        setError("WO enregistré, mais le rattachement de la demande " + pendingStoreRequest.requestNumber + " a échoué : " + linkError.message + ". Réenregistrez le WO pour réessayer.");
        setBusy(false); await load(); return;
      }
      const requestNumber = pendingStoreRequest.requestNumber;
      setPendingStoreRequest(null);
      setNotice("Ordre de travail " + wo + " enregistré. Demande " + requestNumber + " liée à l’OT et transmise au circuit d’approbation magasin.");
      setEditingBreakdownId(null); setWoForm(blankWO()); setWoPieces([]); setPieceDraft({ piece_id: "", quantity: "1" }); setNewPieceDraft({ reference: "", nom: "", quantity: "1" }); setPieceEntryMode("team_available");
      setRequestModalOpen(false);
      await load(); setBusy(false); return;
    }
    setNotice(editingBreakdownId ? "Ordre de travail mis à jour." : "Ordre de travail " + wo + " créé.");
    setEditingBreakdownId(null); setWoForm(blankWO()); setWoPieces([]); setPieceDraft({ piece_id: "", quantity: "1" }); setNewPieceDraft({ reference: "", nom: "", quantity: "1" }); setPieceEntryMode("team_available");
    await load(); setBusy(false);
  }

  function openPM(row?: Row) {
    if (!row) { setEditingPmId(null); setPmForm({ ...blankPM(), responsable: user?.email || "" }); return; }
    setEditingPmId(row.id);
    setPmForm({
      machine_tag: row.machine_tag || "", unite: row.unite || "", groupe: row.groupe || "",
      frequence: row.frequence || "Mensuelle", date_prevue: row.date_prevue || today(),
      tolerance_jours: String(row.tolerance_jours ?? defaultPmTolerance(row.frequence || "Mensuelle", "7")), responsable: row.responsable || "",
      service_intervenant: row.service_intervenant || "", statut: row.statut || "Planifiée", commentaire: row.commentaire || "",
      motif_report: "", id_sop: row.id_sop ? String(row.id_sop) : ""
    });
  }
  async function savePM(e: FormEvent) {
    e.preventDefault(); if (!db) return;
    const machine = machineByTag.get(pmForm.machine_tag);
    if (!machine) { setError("Sélectionnez une machine valide."); return; }
    const existingPm = editingPmId ? planned.find(row => Number(row.id) === Number(editingPmId)) : undefined;
    const nextTolerance = Math.max(0, Number(pmForm.tolerance_jours || defaultPmTolerance(pmForm.frequence, "7")));
    const scheduleChanged = !!existingPm && (
      String(existingPm.date_prevue || "").slice(0, 10) !== String(pmForm.date_prevue || "").slice(0, 10)
      || Number(existingPm.tolerance_jours || 0) !== nextTolerance
    );
    if (scheduleChanged && !pmForm.motif_report.trim()) {
      setError("Une justification est obligatoire pour modifier la date ou la tolérance de cette PM.");
      return;
    }
    const payload: Row = {
      company_id: COMPANY_ID, equipment_id: machine.org_equipment_id, machine_tag: machine.tag,
      machine_designation: machine.designation, unite: pmForm.unite || machine.unite || "",
      groupe: pmForm.groupe || machine.groupe || null, frequence: pmForm.frequence,
      tolerance_jours: nextTolerance, date_prevue: pmForm.date_prevue,
      mois: pmForm.date_prevue.slice(0, 7), annee: Number(pmForm.date_prevue.slice(0, 4)),
      id_sop: pmForm.id_sop ? Number(pmForm.id_sop) : null, statut: pmForm.statut,
      commentaire: pmForm.commentaire || null, motif_report: scheduleChanged ? pmForm.motif_report.trim() : (pmForm.motif_report.trim() || existingPm?.motif_report || null),
      responsable: pmForm.responsable || user?.email || null,
      service_intervenant: pmForm.service_intervenant || null,
      date_modification: stamp(), source: "sophal-gmao"
    };
    setBusy(true); setError(""); setNotice("");
    const result = editingPmId
      ? await db.from("pm_programmees").update(payload).eq("id", editingPmId).eq("company_id", COMPANY_ID)
      : await db.from("pm_programmees").insert({ ...payload, uuid: uid(), date_creation: stamp() });
    if (result.error) setError(result.error.message);
    else { setNotice(editingPmId ? "Planning PM mis à jour." : "Maintenance préventive planifiée."); setEditingPmId(null); setPmForm(blankPM()); await load(); }
    setBusy(false);
  }
  async function completePM(e: FormEvent) {
    e.preventDefault(); if (!db || !completeForm.pmId) return;
    const computed = durationMinutes(completeForm.date_debut, completeForm.date_fin);
    const downtime = computed !== "" ? Number(computed) : Number(completeForm.downtime || 0);
    setBusy(true); setError(""); setNotice("");
    const { error } = await db.rpc("complete_engineering_pm", {
      p_pm_id: Number(completeForm.pmId), p_technicien: completeForm.technicien.trim(),
      p_date_debut: dbDateTime(completeForm.date_debut), p_date_fin: dbDateTime(completeForm.date_fin),
      p_downtime: Math.max(0, downtime), p_commentaire: completeForm.commentaire || null
    });
    if (error) setError(error.message);
    else { setNotice("Exécution PM enregistrée et planning actualisé."); setCompleteForm({ pmId: "", technicien: "", date_debut: localDateTime(), date_fin: localDateTime(), downtime: "0", commentaire: "" }); await load(); }
    setBusy(false);
  }

  function linkedRequestSummary(panneId: number | string) {
    const linked = links.filter(link => String(link.panne_id) === String(panneId));
    if (!linked.length) return "—";
    return linked.map(link => {
      const request = requests.find(row => String(row.id) === String(link.spare_part_request_id));
      if (!request) return "Demande indisponible";
      const items = requestItems.filter(item => String(item.request_id) === String(request.id));
      const requested = items.reduce((sum, item) => sum + Number(item.requested_quantity || 0), 0);
      const issued = items.reduce((sum, item) => sum + Number(item.issued_quantity || 0), 0);
      const statusLabels: Record<string, string> = {
        submitted: "En attente", approved: "Approuvée", partially_issued: "Sortie partielle",
        fulfilled: "Délivrée", rejected: "Refusée", cancelled: "Annulée"
      };
      return (request.request_number || String(request.id)) + " · " +
        translateEngineeringUi(statusLabels[request.status] || request.status || "Statut inconnu",stockLang) +
        " · " + issued.toLocaleString(stockLang==="en"?"en-US":stockLang==="ar"?"ar-DZ":"fr-FR") + "/" + requested.toLocaleString(stockLang==="en"?"en-US":stockLang==="ar"?"ar-DZ":"fr-FR") + " " + translateEngineeringUi("délivrée(s)",stockLang);
    }).join(" ; ");
  }

  async function saveOperatingTime(e: FormEvent) {
    e.preventDefault(); if (!db) return;
    const machine = machineByTag.get(timeForm.machine);
    if (!machine) { setError("Sélectionnez une machine valide."); return; }
    const run = Number(timeForm.run_hours || 0) + Number(timeForm.run_minutes || 0) / 60;
    const stop = Number(timeForm.stop_hours || 0) + Number(timeForm.stop_minutes || 0) / 60;
    const planned = Number(timeForm.heures_planifiees || 0);
    if (run < 0 || stop < 0 || planned < 0 || run > 24 || stop > 24 || planned > 24 || run + stop > planned + 0.001) {
      setError("Vérifiez les heures : marche + arrêt ne doit pas dépasser les heures planifiées.");
      return;
    }
    setBusy(true); setError(""); setNotice("");
    const { error } = await db.from("operating_time").upsert({
      company_id: COMPANY_ID, uuid: uid(), equipment_id: machine.org_equipment_id,
      machine: machine.tag, date_jour: timeForm.date_jour, heures_planifiees: planned,
      heures_marche: run, heures_arret: stop, commentaire: timeForm.commentaire || null,
      saisi_par: user?.email || "Utilisateur", source: "sophal-gmao", date_creation: stamp()
    }, { onConflict: "machine,date_jour" });
    if (error) setError(error.message);
    else { setNotice("Operating Time enregistré."); setTimeForm(blankTime()); await load(); }
    setBusy(false);
  }

  async function saveMachineCompatibility(e: FormEvent) {
    e.preventDefault(); if (!db) return;
    const machine = machines.find(x => x.org_equipment_id === compatForm.equipment_id);
    const part = partRefs.find(x => String(x.id) === compatForm.piece_id);
    if (!machine || !part) { setError("Sélectionnez une machine et une référence valides."); return; }
    setBusy(true); setError(""); setNotice("");
    const { error } = await db.from("machine_pieces").insert({
      company_id: COMPANY_ID, equipment_id: machine.org_equipment_id, machine: machine.tag,
      piece_id: part.id, reference: part.reference || null, nom: part.nom
    });
    if (error) setError(error.message);
    else { setNotice("Compatibilité machine / pièce enregistrée."); setCompatForm({ equipment_id: "", piece_id: "" }); await load(); }
    setBusy(false);
  }

  function openPartReference(row?: Row) {
    setPartForm(row ? {
      id: String(row.id), reference: row.reference || "", nom: row.nom || "",
      description: row.description || "", product_id: row.product_id || "", actif: row.actif !== false
    } : { id: "", reference: "", nom: "", description: "", product_id: "", actif: true });
    setPartFormOpen(true);
  }
  async function savePartReference(e: FormEvent) {
    e.preventDefault(); if (!db || !partForm.nom.trim()) return;
    setBusy(true); setError(""); setNotice("");
    const payload = {
      company_id: COMPANY_ID, reference: partForm.reference || null, nom: partForm.nom.trim(),
      description: partForm.description || null, product_id: partForm.product_id || null, actif: !!partForm.actif
    };
    const result = partForm.id
      ? await db.from("engineering_part_refs").update(payload).eq("id", Number(partForm.id)).eq("company_id", COMPANY_ID)
      : await db.from("engineering_part_refs").insert(payload);
    if (result.error) setError(result.error.message);
    else {
      setNotice(partForm.id ? "Référence Engineering et liaison Stock Pro mises à jour." : "Référence Engineering ajoutée au catalogue technique.");
      setPartForm({ id: "", reference: "", nom: "", description: "", product_id: "", actif: true });
      setPartFormOpen(false); await load();
    }
    setBusy(false);
  }
  function openSOP(row?: Row) {
    setSopForm(row ? { id: String(row.id), code: row.code || "", titre: row.titre || "", version: row.version || "", machine: row.machine || "", unite: row.unite || "", date_application: row.date_application || "", date_revision: row.date_revision || "", validateur: row.validateur || "", chemin_fichier: row.chemin_fichier || "", commentaire: row.commentaire || "", actif: !!row.actif } : blankSOP());
    setSopFormOpen(true);
  }
  function openReferenceList(row?: Row) {
    setRefForm(row ? { id: String(row.id), type_liste: row.type_liste || "", valeur: row.valeur || "", parent: row.parent || "", ordre: String(row.ordre ?? 0), actif: Number(row.actif) !== 0 } : { id: "", type_liste: "", valeur: "", parent: "", ordre: "0", actif: true });
    setRefFormOpen(true);
  }
  async function saveReferenceList(e: FormEvent) {
    e.preventDefault(); if (!db || !refForm.type_liste.trim() || !refForm.valeur.trim()) return;
    setBusy(true); setError(""); setNotice("");
    const payload = { company_id: COMPANY_ID, type_liste: refForm.type_liste.trim(), valeur: refForm.valeur.trim(), parent: refForm.parent || null, ordre: Number(refForm.ordre || 0), actif: refForm.actif ? 1 : 0, date_modification: stamp() };
    const result = refForm.id
      ? await db.from("ref_listes").update(payload).eq("id", Number(refForm.id)).eq("company_id", COMPANY_ID)
      : await db.from("ref_listes").insert({ ...payload, date_creation: stamp() });
    if (result.error) setError(result.error.message);
    else { setNotice(refForm.id ? "Valeur de référence mise à jour." : "Valeur de référence ajoutée."); setRefFormOpen(false); await load(); }
    setBusy(false);
  }

  async function seedEngineeringReferences() {
    if (!db || !canCreateStaff) return;
    const existing = new Set(referenceLists.map(x => String(x.type_liste || "").trim().toUpperCase() + "::" + String(x.valeur || "").trim().toLocaleLowerCase("fr")));
    const rows = standardReferenceSets.flatMap((group, groupIndex) => group.valeurs
      .filter(value => !existing.has(group.type_liste + "::" + value.toLocaleLowerCase("fr")))
      .map((valeur, index) => ({
        company_id: COMPANY_ID, type_liste: group.type_liste, valeur,
        parent: null, ordre: (groupIndex + 1) * 10 + index + 1, actif: 1, date_creation: stamp(), date_modification: stamp()
      })));
    if (!rows.length) { setNotice("Les référentiels standards sont déjà présents. Aucune ligne en double n'a été créée."); return; }
    setBusy(true); setError(""); setNotice("");
    const { error } = await db.from("ref_listes").insert(rows);
    if (error) setError("Initialisation des référentiels impossible : " + error.message);
    else { setNotice(rows.length + " valeurs de référence standards ajoutées. Les données existantes ont été conservées."); await load(); }
    setBusy(false);
  }

  async function saveSOP(e: FormEvent) {
    e.preventDefault(); if (!db || !sopForm.code.trim() || !sopForm.titre.trim()) return;
    setBusy(true); setError(""); setNotice("");
    const payload = { company_id: COMPANY_ID, code: sopForm.code.trim(), titre: sopForm.titre.trim(), version: sopForm.version || null, machine: sopForm.machine || null, unite: sopForm.unite || null, date_application: sopForm.date_application || null, date_revision: sopForm.date_revision || null, validateur: sopForm.validateur || null, chemin_fichier: sopForm.chemin_fichier || null, commentaire: sopForm.commentaire || null, actif: sopForm.actif ? 1 : 0, date_modification: stamp(), source: "sophal-gmao" };
    const result = sopForm.id
      ? await db.from("sop").update(payload).eq("id", Number(sopForm.id)).eq("company_id", COMPANY_ID)
      : await db.from("sop").insert({ ...payload, uuid: uid(), date_creation: stamp() });
    if (result.error) setError(result.error.message);
    else { setNotice(sopForm.id ? "Fiche SOP mise à jour." : "Fiche SOP créée."); setSopFormOpen(false); await load(); }
    setBusy(false);
  }

  if (!db) return <div className={"engineering-app theme-" + theme} dir={stockLang==="ar"?"rtl":"ltr"}><div className="eng-empty"><Tx value={"Configuration Supabase manquante."} lang={stockLang}/></div></div>;
  if (!authReady) return <div className={"engineering-app theme-" + theme}><div className="eng-empty"><Tx value={"Vérification de la session…"} lang={stockLang}/></div></div>;
  if (recoveryMode && user) return <div className={"engineering-app theme-" + theme}>
    <header className="eng-top"><span>{stockLang==="ar"?"SOPHAL GMAO · أمان الحساب":stockLang==="en"?"SOPHAL GMAO · ACCOUNT SECURITY":"SOPHAL GMAO · SÉCURITÉ DU COMPTE"}</span></header>
    <div className="eng-login"><div className="eng-login-icon"><ShieldCheck/></div><h1><Tx value={"Nouveau mot de passe"} lang={stockLang}/></h1><p><Tx value={"Choisissez un mot de passe sécurisé de 8 caractères minimum."} lang={stockLang}/></p>
      <form onSubmit={saveRecoveredPassword}><Field label="Nouveau mot de passe" language={stockLang}><input type="password" required minLength={8} autoComplete="new-password" value={newPassword} onChange={e=>setNewPassword(e.target.value)}/></Field>{authError&&<p className="eng-error">{authError}</p>}<button type="submit" className="eng-primary" disabled={busy}><Tx value={"Enregistrer le mot de passe"} lang={stockLang}/></button></form>
      <small><Tx value={"Réinitialisation sécurisée via Supabase Auth."} lang={stockLang}/></small>
    </div>
  </div>;
  if (!user) return <div className={"engineering-app theme-" + theme}>
    <header className="eng-top"><button onClick={onBack}><ArrowLeft size={16}/> SOPHAL GMAO</button><span>{stockLang==="ar"?"هندسة الصيانة":stockLang==="en"?"MAINTENANCE ENGINEERING":"MAINTENANCE ENGINEERING"}</span></header>
    <div className="eng-login"><div className="eng-login-icon"><Wrench/></div><h1>{stockLang==="ar"?"هندسة الصيانة":stockLang==="en"?"Maintenance Engineering":"Maintenance Engineering"}</h1><p><Tx value={"Connexion sécurisée à l'espace SOPHAL GMAO partagé avec Gestion Stock Pro."} lang={stockLang}/></p>
      <form onSubmit={signIn}><Field label="Adresse e-mail" language={stockLang}><input type="email" required value={email} onChange={e=>setEmail(e.target.value)}/></Field><Field label="Mot de passe" language={stockLang}><input type="password" required value={password} onChange={e=>setPassword(e.target.value)}/></Field><button type="button" className="eng-link" onClick={()=>void sendPasswordRecovery()} disabled={busy}><Tx value={"Mot de passe oublié ?"} lang={stockLang}/></button>{authError&&<p className="eng-error">{authError}</p>}<button type="submit" className="eng-primary" disabled={busy}><LogIn size={16}/> <Tx value={"Se connecter"} lang={stockLang}/></button></form>
      <small><Tx value={"Les comptes utilisateurs doivent être associés explicitement à SOPHAL GMAO."} lang={stockLang}/></small>
    </div>
  </div>;

  const staffOptions = personnel.filter(x => x.actif !== false);
  const engineeringUnits = [...new Set([
    ...units.map(x => normalizeUnitCode(x.code || x.name)),
    ...machines.map(x => x.unite),
    ...breakdowns.map(x => x.unite),
    ...personnel.flatMap(x => x.units || [])
  ].filter(Boolean))].sort((a, b) => String(a).localeCompare(String(b), "fr"));


  const dashboardRange = (() => {
    const now = new Date();
    const format = (d: Date) => d.getFullYear()+"-"+String(d.getMonth()+1).padStart(2,"0")+"-"+String(d.getDate()).padStart(2,"0");
    if (dashboardPeriod === "all") return { start: "", end: "" };
    if (dashboardPeriod === "custom") return { start: dashboardStart, end: dashboardEnd };
    if (dashboardPeriod === "previous") {
      const first = new Date(now.getFullYear(), now.getMonth()-1, 1);
      return { start: format(first), end: format(new Date(now.getFullYear(), now.getMonth(), 0)) };
    }
    if (dashboardPeriod === "quarter") {
      const firstMonth = Math.floor(now.getMonth()/3)*3;
      return { start: format(new Date(now.getFullYear(), firstMonth, 1)), end: format(new Date(now.getFullYear(), firstMonth+3, 0)) };
    }
    if (dashboardPeriod === "year") return { start: now.getFullYear()+"-01-01", end: now.getFullYear()+"-12-31" };
    return { start: format(new Date(now.getFullYear(), now.getMonth(), 1)), end: format(new Date(now.getFullYear(), now.getMonth()+1, 0)) };
  })();
  const inDashboardRange = (value: any) => {
    const date = String(value || "").slice(0,10);
    return !!date && (!dashboardRange.start || date >= dashboardRange.start) && (!dashboardRange.end || date <= dashboardRange.end);
  };
  const dashboardBreakdowns = breakdowns.filter(x =>
    inDashboardRange(x.date_panne) &&
    (!dashboardUnit || normalizeUnitCode(x.unite) === dashboardUnit) &&
    (dashboardType !== "preventive") &&
    (!dashboardStatus ||
      (dashboardStatus === "open" && !isClosedGmaoStatus(x.statut) && !/progress|cours/i.test(String(x.statut))) ||
      (dashboardStatus === "progress" && /progress|cours/i.test(String(x.statut))) ||
      (dashboardStatus === "closed" && isClosedGmaoStatus(x.statut)))
  );
  const dashboardOperating = operating.filter(x => {
    const machine = machineByTag.get(x.machine);
    return inDashboardRange(x.date_jour) && (!dashboardUnit || normalizeUnitCode(machine?.unite) === dashboardUnit);
  });
  const dashboardPlanned = planned.filter(x => dashboardType !== "corrective" && inDashboardRange(x.date_prevue) && (!dashboardUnit || normalizeUnitCode(x.unite) === dashboardUnit));
  const dashboardCompleted = completed.filter(x => dashboardType !== "corrective" && (() => {
    const machine = machineByTag.get(x.machine_tag || x.machine);
    const date = x.date_realisation || x.date_fin || x.date_execution || x.date_creation;
    return inDashboardRange(date) && (!dashboardUnit || normalizeUnitCode(x.unite || machine?.unite) === dashboardUnit);
  })());
  const dashboardReliability = calculateReliabilityKpis({
    breakdowns: dashboardBreakdowns, operating: dashboardOperating,
    plannedPmCount: dashboardPlanned.length, completedPmCount: dashboardCompleted.length
  });
  const dashboardOpen = dashboardBreakdowns.filter(x => !isClosedGmaoStatus(x.statut) && !/progress|cours/i.test(String(x.statut || ""))).length;
  const dashboardInProgress = dashboardBreakdowns.filter(x => /progress|cours/i.test(String(x.statut || ""))).length;
  const dashboardClosed = dashboardBreakdowns.filter(x => isClosedGmaoStatus(x.statut)).length;
  const dashboardLatePM = dashboardPlanned.filter(x => String(x.date_prevue || "") < today() && !/réalis|annul/i.test(String(x.statut || ""))).length;
  const dashboardCompletion = dashboardPlanned.length ? Math.min(100, dashboardCompleted.length / dashboardPlanned.length * 100) : 0;
  const dashboardMonthly = (() => {
    const map = new Map<string, number>();
    dashboardBreakdowns.forEach(x => { const key = String(x.date_panne || "").slice(0,7); if (key) map.set(key,(map.get(key)||0)+1); });
    return [...map.entries()].sort((a,b)=>a[0].localeCompare(b[0])).slice(-8);
  })();
  const dashboardUnits = (() => {
    const map = new Map<string,{total:number;open:number;downtime:number}>();
    dashboardBreakdowns.forEach(x => { const key=String(x.unite||"Non affectée"); const v=map.get(key)||{total:0,open:0,downtime:0}; v.total++; if(!isClosedGmaoStatus(x.statut))v.open++; v.downtime+=Number(x.downtime||0); map.set(key,v); });
    return [...map.entries()].sort((a,b)=>b[1].total-a[1].total).slice(0,8);
  })();
  const dashboardMaxMonthly = Math.max(1,...dashboardMonthly.map(x=>x[1]));
  const dashboardMaxUnit = Math.max(1,...dashboardUnits.map(([,value])=>value.total));

  return <EngineeringLanguageContext.Provider value={stockLang}><div className={"engineering-app theme-" + theme + (embedded ? " eng-embedded" : "")} style={{ "--eng-accent": brandPrimary || "#087e78", "--eng-green": brandAccent || "#6f9f68" } as any} dir={stockLang==="ar"?"rtl":"ltr"}>
    {!embedded&&<header className="eng-top"><button onClick={onBack}><ArrowLeft size={16}/> SOPHAL GMAO</button><span>{stockLang==="ar"?"هندسة الصيانة · بيانات مركزية":stockLang==="en"?"MAINTENANCE ENGINEERING · CENTRALIZED DATA":"MAINTENANCE ENGINEERING · DONNÉES CENTRALISÉES"}</span><div><span>{user.email}</span><button onClick={signOut}>{stockLang==="ar"?"تسجيل الخروج":stockLang==="en"?"Sign out":"Déconnexion"}</button></div></header>}
    <div className={"eng-layout"+(hideNavigation?" eng-layout-no-nav":"")}>
      {!hideNavigation&&<aside className="eng-nav"><div className="eng-brand"><Wrench/><div><strong>Engineering</strong><small><Tx value={"Maintenance & Reliability"}/></small></div></div>
        {tabs.filter(t=>!(embedded&&t.id==="equipment")).map(t=><button key={t.id} className={tab===t.id?"active":""} onClick={()=>setTab(t.id)}>{t.label}</button>)}
        <div className="eng-nav-bottom"><ShieldCheck size={15}/> <Tx value={"Accès protégé par RLS"}/></div>
      </aside>}
      <main className="eng-main">
        <div className="eng-heading"><div><span className="eng-kicker"><Tx value={"SOPHAL GMAO / ENGINEERING"}/></span><h1>{tabs.find(t=>t.id===tab)?.label}</h1><p>{stockLang==="ar"?"قاعدة بيانات موحدة · مرجع الهندسة · مزامنة مع المخزن":stockLang==="en"?"Centralized database · Engineering register · Warehouse synchronization":"Base centralisée · Référentiel Engineering · Synchronisation avec le magasin"}</p></div><div className="eng-actions"><input placeholder={stockLang==="ar"?"بحث…":stockLang==="en"?"Search…":"Rechercher…"} value={search} onChange={e=>setSearch(e.target.value)}/><button onClick={()=>void load()} disabled={busy}><RefreshCw size={15}/> {stockLang==="ar"?"تحديث":stockLang==="en"?"Refresh":"Actualiser"}</button></div></div>
        {notice&&<div className="eng-alert success"><CheckCircle2 size={16}/>{notice}</div>}{error&&<CenteredAlertPortal label="Erreur SOPHAL GMAO" zIndex={2147483600} onBackdropClick={()=>setError("")}><div className="eng-error-center-card" style={{boxSizing:"border-box",width:"min(520px, 100%)",maxWidth:"100%",maxHeight:"calc(100% - 28px)",overflowY:"auto",display:"flex",flexWrap:"wrap",alignItems:"center",gap:14,padding:"clamp(16px, 4vw, 26px)",borderRadius:18,background:"var(--surface, #fff)",boxShadow:"0 24px 80px rgba(0,0,0,.38)"}}><div className="eng-error-center-icon" style={{flex:"0 0 auto"}}><AlertTriangle size={28}/></div><div className="eng-error-center-copy" style={{flex:"1 1 220px",minWidth:0,overflowWrap:"anywhere"}}><strong><Tx value={"Erreur SOPHAL GMAO"}/></strong><p style={{whiteSpace:"pre-wrap",overflowWrap:"anywhere",lineHeight:1.55}}>{error}</p></div><button type="button" className="eng-error-center-close" style={{flex:"1 1 100%",minHeight:44}} onClick={()=>setError("")}><Tx value={"Compris"}/></button></div></CenteredAlertPortal>}

        {tab==="dashboard"&&<>
          <section className="eng-panel eng-dashboard-filters">
            <div className="eng-dashboard-filter-head"><div><span className="eng-kicker"><Tx value={"ANALYSE DE PERFORMANCE"}/></span><h2><Tx value={"Filtres du tableau de bord"}/></h2><p><Tx value={"Les indicateurs et les graphiques se recalculent automatiquement selon la période et l'unité sélectionnées."}/></p></div><button type="button" className="eng-secondary" onClick={()=>{setDashboardPeriod("month");setDashboardUnit("");setDashboardStatus("");setDashboardType("all");setDashboardStart(new Date().getFullYear()+"-"+String(new Date().getMonth()+1).padStart(2,"0")+"-01");setDashboardEnd(today());}}><Tx value={"Réinitialiser les filtres"}/></button></div>
            <div className="eng-dashboard-filter-grid">
              <Field label="Période"><select value={dashboardPeriod} onChange={e=>setDashboardPeriod(e.target.value)}><option value="month"><Tx value={"Mois en cours"}/></option><option value="previous"><Tx value={"Mois précédent"}/></option><option value="quarter"><Tx value={"Trimestre en cours"}/></option><option value="year"><Tx value={"Année en cours"}/></option><option value="custom"><Tx value={"Période personnalisée"}/></option><option value="all"><Tx value={"Toutes les périodes"}/></option></select></Field>
              <Field label="Du"><input type="date" value={dashboardRange.start} disabled={dashboardPeriod!=="custom"} onChange={e=>setDashboardStart(e.target.value)}/></Field>
              <Field label="Au"><input type="date" value={dashboardRange.end} disabled={dashboardPeriod!=="custom"} onChange={e=>setDashboardEnd(e.target.value)}/></Field>
              <Field label="Unité"><select value={dashboardUnit} onChange={e=>setDashboardUnit(e.target.value)}><option value=""><Tx value={"Toutes les unités"}/></option>{engineeringUnits.map(x=><option key={x} value={x}>{x}</option>)}</select></Field>
              <Field label="Statut des WO"><select value={dashboardStatus} onChange={e=>setDashboardStatus(e.target.value)}><option value=""><Tx value={"Tous les statuts"}/></option><option value="open"><Tx value={"Ouverts"}/></option><option value="progress"><Tx value={"En cours"}/></option><option value="closed"><Tx value={"Clôturés"}/></option></select></Field>
              <Field label="Type de maintenance"><select value={dashboardType} onChange={e=>setDashboardType(e.target.value)}><option value="all"><Tx value={"Corrective + préventive"}/></option><option value="corrective"><Tx value={"Corrective uniquement"}/></option><option value="preventive"><Tx value={"Préventive uniquement"}/></option></select></Field>
            </div>
            <div className="eng-dashboard-range"><CalendarDays size={15}/> Période analysée : <strong>{dashboardRange.start ? dashboardRange.start : "Toutes dates"}</strong> → <strong>{dashboardRange.end || "Aujourd'hui"}</strong><span>{dashboardBreakdowns.length} WO correspondant aux filtres</span></div>
          </section>

          <div className="eng-dashboard-section-title"><div><span className="eng-kicker"><Tx value={"WORK ORDERS"}/></span><h2><Tx value={"Vue d'ensemble des interventions"}/></h2></div><small>{dashboardBreakdowns.length.toLocaleString("fr-FR")} ordres de travail</small></div>
          <div className="eng-kpis eng-dashboard-kpis">
            <Kpi icon={<ClipboardList/>} label="Total Work Orders" value={dashboardBreakdowns.length.toLocaleString("fr-FR")}/>
            <Kpi icon={<AlertTriangle/>} label="WO ouverts" value={dashboardOpen.toLocaleString("fr-FR")}/>
            <Kpi icon={<Activity/>} label="WO en cours" value={dashboardInProgress.toLocaleString("fr-FR")}/>
            <Kpi icon={<CheckCircle2/>} label="WO clôturés" value={dashboardClosed.toLocaleString("fr-FR")}/>
            <Kpi icon={<Wrench/>} label="Parc équipements" value={machines.filter(x=>x.actif!==false&&(!dashboardUnit||normalizeUnitCode(x.unite)===dashboardUnit)).length.toLocaleString("fr-FR")}/>
            <Kpi icon={<Users/>} label="Techniciens actifs" value={personnel.filter(x=>x.actif!==false).length.toLocaleString("fr-FR")}/>
          </div>

          <div className="eng-dashboard-section-title"><div><span className="eng-kicker"><Tx value={"RELIABILITY & PM"}/></span><h2><Tx value={"Fiabilité et maintenance préventive"}/></h2></div></div>
          <div className="eng-kpis eng-dashboard-kpis">
            <Kpi icon={<Gauge/>} label="MTBF observé" value={dashboardReliability.mtbfHours.toFixed(1)+" h"}/>
            <Kpi icon={<Timer/>} label="MTTR observé" value={dashboardReliability.mttrMinutes.toFixed(1)+" min"}/>
            <Kpi icon={<Clock3/>} label="Disponibilité observée" value={dashboardReliability.availabilityPercent.toFixed(1)+" %"}/>
            <Kpi icon={<CalendarDays/>} label="PM programmées" value={dashboardPlanned.length.toLocaleString("fr-FR")}/>
            <Kpi icon={<CheckCircle2/>} label="PM réalisées" value={dashboardCompleted.length.toLocaleString("fr-FR")}/>
            <Kpi icon={<AlertTriangle/>} label="PM en retard" value={dashboardLatePM.toLocaleString("fr-FR")}/>
            <Kpi icon={<Activity/>} label="Taux réalisation PM" value={dashboardCompletion.toFixed(1)+" %"}/>
            <Kpi icon={<Clock3/>} label="Downtime WO" value={dashboardReliability.totalDowntimeMinutes.toLocaleString("fr-FR")+" min"}/>
          </div>
          <p className="eng-help">MTBF = heures de marche enregistrées / nombre de WO dans la sélection. MTTR = downtime des WO clôturés / WO clôturés. Disponibilité observée = marche / (marche + arrêt) sur les saisies Operating Time. Ces indicateurs dépendent de la qualité et de l'exhaustivité des saisies.</p>

          <div className="eng-dashboard-charts">
            <section className="eng-panel"><PanelTitle title={translateEngineeringUi("Évolution des Work Orders",stockLang)} meta="Répartition mensuelle sur la période filtrée"/>
              {dashboardMonthly.length ? <div className="eng-dashboard-bars">{dashboardMonthly.map(([month,count])=><div className="eng-dashboard-bar-col" key={month}><strong>{count}</strong><div className="eng-dashboard-bar-track"><span style={{height:Math.max(5,count/dashboardMaxMonthly*100)+"%"}}/></div><small>{month}</small></div>)}</div> : <Empty text="Aucun WO sur cette période."/>}
            </section>
            <section className="eng-panel"><PanelTitle title={translateEngineeringUi("Pannes par unité",stockLang)} meta="Volume, ouvertes et downtime"/>
              {dashboardUnits.length ? <div className="eng-dashboard-unit-list">{dashboardUnits.map(([unit,value])=><div className="eng-dashboard-unit-row" key={unit}><div><strong>{unit}</strong><small>{value.total} WO · {value.open} ouverts · {value.downtime.toLocaleString("fr-FR")} min</small></div><div className="eng-dashboard-unit-track"><span style={{width:Math.min(100,value.total/dashboardMaxUnit*100)+"%"}}/></div></div>)}</div> : <Empty text="Aucune donnée par unité."/>}
            </section>
          </div>

          <div className="eng-columns">
            <section className="eng-panel"><PanelTitle title={translateEngineeringUi("Derniers Work Orders",stockLang)} meta={dashboardBreakdowns.length+" dans la sélection"}/><DataTable headers={["WO","Date","Équipement","Unité","Problème","Downtime","Statut"]} rows={[...dashboardBreakdowns].sort((a,b)=>String(b.date_panne||"").localeCompare(String(a.date_panne||""))).slice(0,8).map(x=>[x.wo,x.date_panne,x.machine,x.unite,x.probleme,(Number(x.downtime||0)).toLocaleString("fr-FR")+" min",<StatusPill value={x.statut}/>])}/></section>
            <section className="eng-panel"><PanelTitle title={translateEngineeringUi("Prochaines maintenances préventives",stockLang)} meta={dashboardPlanned.length+" programmées dans la sélection"}/><DataTable headers={["Équipement","Unité","Fréquence","Échéance","Statut"]} rows={[...dashboardPlanned].sort((a,b)=>String(a.date_prevue||"").localeCompare(String(b.date_prevue||""))).slice(0,8).map(x=>[x.machine_tag,x.unite,x.frequence,x.date_prevue,<StatusPill value={x.statut}/>])}/></section>
          </div>
        </>}

        {tab==="equipment"&&<div className="eng-equipment-workspace">
<section className="eng-equipment-hero"><div className="eng-equipment-hero-copy"><span className="eng-kicker"><Tx value={"ASSET MANAGEMENT · SOPHAL"}/></span><h2><Tx value={"Parc équipements"}/></h2><p><Tx value={"Un référentiel unique pour identifier, suivre et scanner chaque machine du parc industriel."}/></p><div className="eng-equipment-hero-meta"><span><ShieldCheck size={14}/> Référentiel synchronisé</span><span><QrCode size={14}/> QR individuel par équipement</span></div></div><div className="eng-equipment-hero-actions">{canManage&&<button className="eng-primary" onClick={()=>openMachine()}><Plus size={15}/> Ajouter un équipement</button>}<button className="eng-secondary" onClick={()=>void load()} disabled={busy}><RefreshCw size={15}/> Actualiser le parc</button></div></section>
<div className="eng-equipment-kpis"><Kpi icon={<Boxes/>} label="Total équipements" value={machines.length.toLocaleString("fr-FR")}/><Kpi icon={<CheckCircle2/>} label="Équipements actifs" value={machines.filter(x=>x.actif!==false).length.toLocaleString("fr-FR")}/><Kpi icon={<AlertTriangle/>} label="Équipements inactifs" value={machines.filter(x=>x.actif===false).length.toLocaleString("fr-FR")}/><Kpi icon={<QrCode/>} label="QR disponibles" value={machines.length.toLocaleString("fr-FR")}/></div>
<section className="eng-panel eng-equipment-filters"><div className="eng-equipment-filter-title"><div><span className="eng-kicker"><Tx value={"EXPLORER LE PARC"}/></span><h3><Tx value={"Recherche & filtres"}/></h3></div><span>{machines.filter(x=>(!equipmentUnitFilter||normalizeUnitCode(x.unite)===equipmentUnitFilter)&&(equipmentStatusFilter==="all"||(equipmentStatusFilter==="active"?x.actif!==false:x.actif===false))&&[x.tag,x.designation,x.unite,x.groupe,x.zone,x.marque,x.modele,x.numero_serie].some(v=>String(v||"").toLowerCase().includes(search.toLowerCase()))).length} résultat(s)</span></div><div className="eng-equipment-filter-grid"><label className="eng-equipment-search"><Search size={16}/><input placeholder={translateEngineeringUi("Tag, machine, marque, série...",stockLang)} value={search} onChange={e=>setSearch(e.target.value)}/></label><label className="eng-equipment-select"><Filter size={15}/><select value={equipmentUnitFilter} onChange={e=>setEquipmentUnitFilter(e.target.value)}><option value=""><Tx value={"Toutes les unités"}/></option>{[...new Set(machines.map(x=>normalizeUnitCode(x.unite)).filter(Boolean))].sort().map(x=><option key={x} value={x}>{x}</option>)}</select></label><label className="eng-equipment-select"><Activity size={15}/><select value={equipmentStatusFilter} onChange={e=>setEquipmentStatusFilter(e.target.value)}><option value="active"><Tx value={"Actifs"}/></option><option value="inactive"><Tx value={"Inactifs"}/></option><option value="all"><Tx value={"Tous les statuts"}/></option></select></label></div></section>
<div className="eng-equipment-grid">{machines.filter(x=>(!equipmentUnitFilter||normalizeUnitCode(x.unite)===equipmentUnitFilter)&&(equipmentStatusFilter==="all"||(equipmentStatusFilter==="active"?x.actif!==false:x.actif===false))&&[x.tag,x.designation,x.unite,x.groupe,x.zone,x.marque,x.modele,x.numero_serie].some(v=>String(v||"").toLowerCase().includes(search.toLowerCase()))).map(x=><article className="eng-equipment-card" key={x.org_equipment_id}><div className="eng-equipment-card-top"><div className="eng-equipment-machine-icon"><Wrench size={19}/></div><StatusPill value={x.actif!==false?"Actif":"Inactif"}/></div><div className="eng-equipment-card-title"><span>{x.tag||"SANS TAG"}</span><h3>{x.designation||"Équipement sans désignation"}</h3></div><div className="eng-equipment-card-location"><span><MapPin size={13}/>{x.site||"Site non renseigné"}</span><b>{x.unite||"Unité non affectée"}</b></div><div className="eng-equipment-card-details"><div><small><Tx value={"Groupe / Zone"}/></small><strong>{[x.groupe,x.zone].filter(Boolean).join(" · ")||"—"}</strong></div><div><small><Tx value={"Marque / Modèle"}/></small><strong>{[x.marque,x.modele].filter(Boolean).join(" · ")||"—"}</strong></div><div><small><Tx value={"N° de série"}/></small><strong>{x.numero_serie||"Non renseigné"}</strong></div><div><small><Tx value={"Mise en service"}/></small><strong>{x.date_mise_service||"—"}</strong></div></div><div className="eng-equipment-card-footer"><button className="eng-secondary" onClick={()=>setQrMachine(x)}><QrCode size={15}/> Voir QR</button>{canManage&&x.raw?.source_system!=="engineering"?<button className="eng-icon-btn" onClick={()=>openMachine(x)} title={translateEngineeringUi("Modifier la fiche",stockLang)}><Pencil size={15}/></button>:<span className="eng-equipment-source"><ShieldCheck size={13}/> {x.raw?.source_system==="engineering"?"Source Engineering":"Lecture seule"}</span>}</div></article>)}{machines.length===0&&<div className="eng-equipment-empty"><Boxes size={34}/><strong><Tx value={"Aucun équipement enregistré"}/></strong><p><Tx value={"Les machines du référentiel Engineering apparaîtront ici après synchronisation."}/></p></div>}{machines.length>0&&machines.filter(x=>(!equipmentUnitFilter||normalizeUnitCode(x.unite)===equipmentUnitFilter)&&(equipmentStatusFilter==="all"||(equipmentStatusFilter==="active"?x.actif!==false:x.actif===false))&&[x.tag,x.designation,x.unite,x.groupe,x.zone,x.marque,x.modele,x.numero_serie].some(v=>String(v||"").toLowerCase().includes(search.toLowerCase()))).length===0&&<div className="eng-equipment-empty"><Search size={30}/><strong><Tx value={"Aucun résultat"}/></strong><p><Tx value={"Modifie les filtres ou la recherche pour afficher les équipements."}/></p></div>}</div>
{machineFormOpen&&<section className="eng-panel eng-equipment-form-panel"><PanelTitle title={machineForm.id?"Modifier une fiche machine":"Nouvelle fiche équipement"} meta="Identification, rattachement et traçabilité"/>{machineForm.id&&machineForm.source_system==="engineering"&&<div className="eng-alert error"><Tx value={"Cette fiche est synchronisée depuis la source Engineering. Elle reste consultable ici, mais sa modification directe est bloquée pour protéger la synchronisation."}/></div>}<form className="eng-form" onSubmit={saveMachine}><Field label="Tag équipement *"><input required value={machineForm.tag} onChange={e=>setMachineForm({...machineForm,tag:e.target.value.toUpperCase()})} placeholder={translateEngineeringUi("Ex. EQ-U3-001",stockLang)}/></Field><Field label="Désignation machine *"><input required value={machineForm.designation} onChange={e=>setMachineForm({...machineForm,designation:e.target.value})} placeholder={translateEngineeringUi("Nom de la machine",stockLang)}/></Field><Field label="Site *"><select required value={machineForm.site_id} onChange={e=>setMachineForm({...machineForm,site_id:e.target.value})}><option value=""><Tx value={"Sélectionner..."}/></option>{sites.map(x=><option key={x.id} value={x.id}>{x.code} · {x.name}</option>)}</select></Field><Field label="Unité"><select value={machineForm.unit_id} onChange={e=>setMachineForm({...machineForm,unit_id:e.target.value})}><option value=""><Tx value={"Non affectée"}/></option>{units.map(x=><option key={x.id} value={x.id}>{x.code} · {x.name}</option>)}</select></Field><Field label="Service"><select value={machineForm.service_id} onChange={e=>setMachineForm({...machineForm,service_id:e.target.value})}><option value=""><Tx value={"Non affecté"}/></option>{services.map(x=><option key={x.id} value={x.id}>{x.code} · {x.name}</option>)}</select></Field><Field label="Groupe"><input value={machineForm.groupe} onChange={e=>setMachineForm({...machineForm,groupe:e.target.value})}/></Field><Field label="Zone / Area"><input value={machineForm.zone} onChange={e=>setMachineForm({...machineForm,zone:e.target.value})}/></Field><Field label="Marque"><input value={machineForm.marque} onChange={e=>setMachineForm({...machineForm,marque:e.target.value})}/></Field><Field label="Modèle"><input value={machineForm.modele} onChange={e=>setMachineForm({...machineForm,modele:e.target.value})}/></Field><Field label="Numéro de série"><input value={machineForm.numero_serie} onChange={e=>setMachineForm({...machineForm,numero_serie:e.target.value})}/></Field><Field label="Date de mise en service"><input type="date" value={machineForm.date_mise_service} onChange={e=>setMachineForm({...machineForm,date_mise_service:e.target.value})}/></Field><Field label="Commentaire / notes" wide><textarea rows={3} value={machineForm.commentaire} onChange={e=>setMachineForm({...machineForm,commentaire:e.target.value})}/></Field><Field label="Équipement actif"><input type="checkbox" checked={machineForm.actif} onChange={e=>setMachineForm({...machineForm,actif:e.target.checked})}/></Field><div className="eng-form-actions"><button type="button" className="eng-secondary" onClick={()=>setMachineFormOpen(false)}><Tx value={"Annuler"}/></button><button type="submit" className="eng-primary" disabled={busy}><Save size={15}/> Enregistrer</button></div></form></section>}
{qrMachine&&<div className="eng-qr-overlay" role="dialog" aria-modal="true" aria-label={translateEngineeringUi("Code QR équipement",stockLang)}><section className="eng-qr-modal"><div className="eng-qr-modal-head"><div><span className="eng-kicker"><Tx value={"IDENTIFICATION INDUSTRIELLE"}/></span><h2><Tx value={"QR Code équipement"}/></h2><p>{qrMachine.tag} · {qrMachine.designation}</p></div><button className="eng-icon-btn" onClick={()=>setQrMachine(null)} aria-label={translateEngineeringUi("Fermer",stockLang)}><X size={18}/></button></div><div className="eng-qr-preview"><div className="eng-qr-image-wrap"><img className="eng-qr-image" alt={"QR code "+qrMachine.tag+" avec logo SOPHAL"} src={qrImageData||undefined}/></div><strong>{qrMachine.tag}</strong><span>{qrMachine.designation}</span><small>{qrMachine.unite||"Unité non affectée"} · {qrMachine.site||"Site non renseigné"}</small></div><div className="eng-qr-machine-info"><div><small><Tx value={"Groupe / Zone"}/></small><strong>{[qrMachine.groupe,qrMachine.zone].filter(Boolean).join(" · ")||"—"}</strong></div><div><small><Tx value={"Marque / Modèle"}/></small><strong>{[qrMachine.marque,qrMachine.modele].filter(Boolean).join(" · ")||"—"}</strong></div><div><small><Tx value={"N° série"}/></small><strong>{qrMachine.numero_serie||"—"}</strong></div></div><div className="eng-qr-actions"><a className="eng-secondary" href={qrImageData||"#"} download={"QR-"+qrMachine.tag+".png"} aria-disabled={!qrImageData} onClick={e=>{if(!qrImageData)e.preventDefault();}}><Download size={15}/> Télécharger QR</a><button className="eng-primary" onClick={()=>window.print()}><Printer size={15}/> Imprimer étiquette</button></div><p className="eng-qr-note">Le QR ouvre directement la fiche de cet équipement à partir de son identifiant unique. L’accès reste protégé par la connexion et les affectations de l’utilisateur. Le petit logo SOPHAL est intégré au centre avec correction d’erreur élevée.</p></section></div>}
</div>}{tab==="people"&&<><section className="eng-panel"><PanelTitle title={translateEngineeringUi("Registre du personnel Engineering",stockLang)} meta={personnel.length+" personnes · "+personnel.filter(x=>x.actif).length+" actives"} action={canCreateStaff?<button className="eng-primary" onClick={()=>openPerson()}><Plus size={15}/> Ajouter un membre</button>:null}/><p className="eng-help"><Tx value={"Les unités attribuées sont conservées dans le registre d'affectation. Les comptes de connexion et les fiches RH restent deux objets distincts."}/></p>
          <div className="eng-table-wrap"><table className="eng-table"><thead><tr>{["Matricule","Nom","Prénom","Fonction","Département","Rôle","Téléphone","E-mail","Site","Contrat","Unités","Statut","Actions"].map(x=><th key={x}>{x}</th>)}</tr></thead><tbody>{personnel.filter(x=>[x.matricule,x.nom,x.prenom,x.fonction,x.service,x.role,x.email,x.telephone,x.site].some(v=>String(v??"").toLowerCase().includes(search.toLowerCase()))).map(x=><tr key={x.id}><td><strong>{x.matricule}</strong></td><td>{x.nom}</td><td>{x.prenom}</td><td>{x.fonction}</td><td>{x.service}</td><td>{x.role}</td><td>{x.telephone||"—"}</td><td>{x.email||"—"}</td><td>{x.site||"—"}</td><td>{x.type_contrat||"—"}</td><td>{x.toutes_unites?"Toutes":(x.units||[]).join(", ")||"—"}</td><td><StatusPill value={x.actif?"Actif":"Inactif"}/></td><td>{canEditStaff&&<button className="eng-icon-btn" onClick={()=>openPerson(x)} title={translateEngineeringUi("Modifier",stockLang)}><Pencil size={14}/></button>}</td></tr>)}</tbody></table></div>
        </section>
        {personFormOpen&&<section className="eng-panel"><PanelTitle title={personForm.id?"Modifier la fiche personnel":"Nouvelle fiche personnel"} meta="Identité, contrat, coordonnées et affectations"/><form className="eng-form" onSubmit={savePerson}>
          <Field label="Matricule *"><input required value={personForm.matricule} onChange={e=>setPersonForm({...personForm,matricule:e.target.value})}/></Field>
          <Field label="Nom *"><input required value={personForm.nom} onChange={e=>setPersonForm({...personForm,nom:e.target.value})}/></Field>
          <Field label="Prénom"><input value={personForm.prenom} onChange={e=>setPersonForm({...personForm,prenom:e.target.value})}/></Field>
          <Field label="Département / Service *"><input required value={personForm.service} onChange={e=>setPersonForm({...personForm,service:e.target.value})}/></Field>
          <Field label="Fonction *"><input required value={personForm.fonction} onChange={e=>setPersonForm({...personForm,fonction:e.target.value})}/></Field>
          <Field label="Rôle"><select value={personForm.role} onChange={e=>setPersonForm({...personForm,role:e.target.value})}><option value="technicien"><Tx value={"Technicien"}/></option><option value="superviseur"><Tx value={"Superviseur"}/></option><option value="admin"><Tx value={"Administrateur"}/></option></select></Field>
          <Field label="Nom utilisateur"><input value={personForm.username} onChange={e=>setPersonForm({...personForm,username:e.target.value})}/></Field>
          <Field label="Téléphone"><input value={personForm.telephone} onChange={e=>setPersonForm({...personForm,telephone:e.target.value})}/></Field>
          <Field label="E-mail"><input type="email" value={personForm.email} onChange={e=>setPersonForm({...personForm,email:e.target.value})}/></Field>
          <Field label="Site"><select value={personForm.site} onChange={e=>setPersonForm({...personForm,site:e.target.value})}><option value=""><Tx value={"Sélectionner..."}/></option>{sites.map(x=><option key={x.id} value={x.name}>{x.name}</option>)}<option value="Site 01"><Tx value={"Site 01"}/></option><option value="Site 02"><Tx value={"Site 02"}/></option></select></Field>
          <Field label="Type de contrat"><select value={personForm.type_contrat} onChange={e=>setPersonForm({...personForm,type_contrat:e.target.value})}><option value=""><Tx value={"Sélectionner..."}/></option><option><Tx value={"CDI"}/></option><option><Tx value={"CDD"}/></option><option><Tx value={"APPRENTISSAGE"}/></option><option><Tx value={"AUTRE"}/></option></select></Field>
          <Field label="Date recrutement"><input type="date" value={personForm.date_recrutement} onChange={e=>setPersonForm({...personForm,date_recrutement:e.target.value})}/></Field>
          <Field label="Début contrat"><input type="date" value={personForm.date_debut_contrat} onChange={e=>setPersonForm({...personForm,date_debut_contrat:e.target.value})}/></Field>
          <Field label="Fin contrat"><input type="date" value={personForm.date_fin_contrat} onChange={e=>setPersonForm({...personForm,date_fin_contrat:e.target.value})}/></Field>
          <Field label="Date départ"><input type="date" value={personForm.date_depart} onChange={e=>setPersonForm({...personForm,date_depart:e.target.value})}/></Field>
          <Field label="Initiales"><input value={personForm.initiale} onChange={e=>setPersonForm({...personForm,initiale:e.target.value})}/></Field>
          <Field label="Commentaire départ" wide><textarea rows={2} value={personForm.commentaire_depart} onChange={e=>setPersonForm({...personForm,commentaire_depart:e.target.value})}/></Field>
          <Field label="Toutes les unités"><input type="checkbox" checked={personForm.toutes_unites} onChange={e=>setPersonForm({...personForm,toutes_unites:e.target.checked})}/></Field>
          <Field label="Actif"><input type="checkbox" checked={personForm.actif} onChange={e=>setPersonForm({...personForm,actif:e.target.checked})}/></Field>
          <div className="eng-field eng-field-wide"><span><Tx value={"Unités affectées"}/></span><div className="eng-check-grid">{engineeringUnits.map(x=><label key={x}><input type="checkbox" checked={personForm.units.includes(x)} onChange={e=>setPersonForm(v=>({...v,units:e.target.checked?[...v.units,x]:v.units.filter((n:string)=>n!==x)}))}/>{x}</label>)}</div><small><Tx value={"Les affectations sélectionnées sont ajoutées sans effacer les affectations historiques."}/></small></div>
          <div className="eng-form-actions"><button type="button" className="eng-secondary" onClick={()=>setPersonFormOpen(false)}><Tx value={"Annuler"}/></button><button type="submit" className="eng-primary" disabled={busy}><Save size={15}/> Enregistrer</button></div>
        </form></section>}</>}

        {requestModalOpen && (()=>{const selected=machineByTag.get(woForm.machine);return <div className="eng-original-request-host"><SpareParts companyId={COMPANY_ID} products={parts} categories={stockCategories} warehouses={stockWarehouses} myScopes={myScopes} role={currentRole||membershipRole||"technician"} access={requestAccess||{isAdmin:false,canView:true,canCreate:true,canEdit:false,canDelete:false,canApprove:false,canIssue:false,canReceive:false,canTransfer:false,canInventory:false}} lang={stockLang} view="requests" initialEquipmentId={selected?.org_equipment_id||null} initialWorkOrderReference={woForm.wo} requestModalOnly onSaved={async()=>{await load();}} onRequestCreated={request=>{setPendingStoreRequest(request);setNotice("Demande "+request.requestNumber+" envoyée. Les pièces et le code de traçabilité sont repris dans la saisie de panne.");setRequestModalOpen(false);}} onRequestModalClose={()=>setRequestModalOpen(false)} /></div>;})()}
        {tab==="breakdowns"&&<section className="eng-panel"><PanelTitle title={editingBreakdownId?"Modifier l'ordre de travail":"Déclaration complète d'une panne"} meta="Identification · Description · Intervention · Pièces consommées" action={editingBreakdownId?<button className="eng-secondary" onClick={()=>{setEditingBreakdownId(null);setWoForm(blankWO());setWoPieces([]);setPieceDraft({piece_id:"",quantity:"1"});setNewPieceDraft({reference:"",nom:"",quantity:"1"})}}><Tx value={"Nouvelle panne"}/></button>:null}/>
          {editingBreakdownId && links.some(x=>String(x.panne_id)===String(editingBreakdownId)) && <div className="eng-help" role="status"><Tx value={"Cet OT possède une demande magasin liée : l’équipement et la référence WO sont verrouillés pour conserver la traçabilité Engineering ↔ Magasin."}/></div>}
          <form className="eng-form" onSubmit={saveBreakdown}>
            <Field label="N° WO / Référence"><input disabled={Boolean(editingBreakdownId && links.some(x=>String(x.panne_id)===String(editingBreakdownId)))} value={woForm.wo} onChange={e=>setWoForm({...woForm,wo:e.target.value})} placeholder={translateEngineeringUi("Saisir le numéro Work Order",stockLang)}/></Field>
            <Field label="Date et heure de la panne *"><input type="datetime-local" required value={woForm.date_panne} onChange={e=>setWoForm({...woForm,date_panne:e.target.value})}/></Field>
            <Field label="Unité *"><select disabled={Boolean(editingBreakdownId && links.some(x=>String(x.panne_id)===String(editingBreakdownId)))} required value={woForm.unite} onChange={e=>setWoForm({...woForm,unite:e.target.value,machine:""})}><option value="">{lookupLoading && engineeringUnits.length===0 ? "Chargement des unités..." : "Sélectionner..."}</option>{engineeringUnits.map(x=><option key={x} value={x}>{x}</option>)}</select></Field>
            <Field label="Machine *"><select disabled={Boolean(editingBreakdownId && links.some(x=>String(x.panne_id)===String(editingBreakdownId)))} required value={woForm.machine} onChange={e=>{const m=machineByTag.get(e.target.value);setWoForm(v=>({...v,machine:e.target.value,area:m?.zone||v.area,unite:m?.unite||v.unite}));}}><option value="">{lookupLoading && machines.length===0 ? "Chargement des équipements..." : machines.length===0 ? "Aucun équipement disponible" : "Sélectionner..."}</option>{machines.filter(x=>!woForm.unite||normalizeUnitCode(x.unite)===normalizeUnitCode(woForm.unite)).map(x=><option key={x.org_equipment_id} value={x.tag}>{x.tag} · {x.designation}</option>)}</select></Field>
            <Field label="Scanner / saisir le tag équipement"><div className="eng-inline-fields"><input disabled={Boolean(editingBreakdownId && links.some(x=>String(x.panne_id)===String(editingBreakdownId)))} value={machineScanValue} placeholder={translateEngineeringUi("Scanner USB ou saisir le tag",stockLang)} onChange={e=>setMachineScanValue(e.target.value)} onKeyDown={e=>{if(e.key==="Enter"){e.preventDefault();const m=machineByTag.get(machineScanValue.trim());if(m){setWoForm(v=>({...v,machine:m.tag,unite:m.unite||v.unite,area:m.zone||v.area}));setMachineScanValue("");setNotice("Équipement "+m.tag+" associé à la panne.");}else setError("Aucun équipement ne correspond à ce tag.");}}}/><button type="button" className="eng-secondary" onClick={()=>{const m=machineByTag.get(machineScanValue.trim());if(m){setWoForm(v=>({...v,machine:m.tag,unite:m.unite||v.unite,area:m.zone||v.area}));setMachineScanValue("");setNotice("Équipement "+m.tag+" associé à la panne.");}else setError("Aucun équipement ne correspond à ce tag.");}}><ScanBarcode size={15}/> Associer</button></div></Field>
            <Field label="Zone / Area"><input list="eng-zones" value={woForm.area} onChange={e=>setWoForm({...woForm,area:e.target.value})}/><datalist id="eng-zones">{machines.map(x=>x.zone).filter(Boolean).filter((v,i,a)=>a.indexOf(v)===i).map(x=><option key={x} value={x}/>)}</datalist></Field>
            <Field label="Problème / Symptôme *" wide><textarea required rows={3} value={woForm.probleme} onChange={e=>setWoForm({...woForm,probleme:e.target.value})} placeholder={translateEngineeringUi("Décrire l'anomalie, le défaut ou le symptôme constaté...",stockLang)}/></Field>
            <Field label="Commentaire" wide><textarea rows={2} value={woForm.commentaire} onChange={e=>setWoForm({...woForm,commentaire:e.target.value})} placeholder={translateEngineeringUi("Informations complémentaires...",stockLang)}/></Field>
            <Field label="Service de maintenance"><select value={woForm.service} onChange={e=>setWoForm({...woForm,service:e.target.value})}><option value=""><Tx value={"Sélectionner..."}/></option>{services.map(x=><option key={x.id} value={x.name}>{x.code} · {x.name}</option>)}</select></Field>
            <Field label="Technicien"><select value={woForm.technicien} onChange={e=>{const p=staffOptions.find(x=>(x.nom+" "+x.prenom).trim()===e.target.value);setWoForm({...woForm,technicien:e.target.value,service:p?.service||woForm.service});}}><option value=""><Tx value={"Sélectionner..."}/></option>{staffOptions.map(x=><option key={x.id} value={(x.nom+" "+x.prenom).trim()}>{x.nom} {x.prenom} · {x.fonction}</option>)}</select></Field>
            <Field label="Début intervention"><input type="datetime-local" value={woForm.date_debut} onChange={e=>setWoForm({...woForm,date_debut:e.target.value})}/></Field>
            <Field label="Fin intervention"><input type="datetime-local" value={woForm.date_fin} onChange={e=>setWoForm({...woForm,date_fin:e.target.value})}/></Field>
            <Field label="Downtime calculé (min)"><input type="number" min="0" value={durationMinutes(woForm.date_debut,woForm.date_fin)||woForm.downtime} onChange={e=>setWoForm({...woForm,downtime:e.target.value})}/></Field>
            <Field label="Statut"><select value={woForm.statut} onChange={e=>setWoForm({...woForm,statut:e.target.value})}><option value="Open"><Tx value={"Open"}/></option><option value="In progress"><Tx value={"In progress"}/></option><option value="Close"><Tx value={"Close"}/></option><option value="Resolved"><Tx value={"Resolved"}/></option></select></Field>
            <div className="eng-field eng-field-wide">
              <span><Tx value={"Origine de la pièce"}/></span>
              <div className="eng-piece-source-buttons">
                <button type="button" className={"eng-piece-source-btn is-team "+(pieceEntryMode==="team_available"?"is-active":"")} disabled={Boolean(pendingStoreRequest)} aria-pressed={pieceEntryMode==="team_available"} onClick={()=>setPieceEntryMode("team_available")}><Users size={16}/><span><Tx value={"Pièce disponible avec l’équipe"}/></span></button>
                <button type="button" className={"eng-piece-source-btn is-store "+(pieceEntryMode==="store_request"?"is-active":"")} aria-pressed={pieceEntryMode==="store_request"} onClick={()=>{const selected=machineByTag.get(woForm.machine);if(!woForm.wo.trim()){setError("Saisissez d’abord le numéro du Work Order. Il sera conservé exactement comme vous l’avez écrit.");return;}if(!woForm.unite.trim()){setError("Sélectionnez d’abord l’unité.");return;}if(!selected){setError("Sélectionnez d’abord la machine / l’équipement.");return;}if(pendingStoreRequest){setError("Une demande "+pendingStoreRequest.requestNumber+" est déjà en attente de rattachement à ce WO.");return;}setPieceEntryMode("store_request");setRequestModalOpen(true);}}><Package size={16}/><span><Tx value={"Demander une pièce au magasin"}/></span></button>
              </div>
              {pieceEntryMode === "team_available" ? (
                <div className="eng-team-parts-entry">
                  <p className="eng-help"><Tx value={"La pièce est déjà disponible chez l’équipe maintenance. Son utilisation sera enregistrée dans la panne/WO sans demande magasin et sans mouvement ni déduction du stock magasin."}/></p>
                  <div className="eng-piece-entry-grid">
                    <Field label="Pièce déjà référencée"><select value={pieceDraft.piece_id} onChange={e=>setPieceDraft({...pieceDraft,piece_id:e.target.value})}>
                      <option value=""><Tx value={"Choisir une pièce technique..."}/></option>
                      {partRefs.filter(x=>x.actif!==false).map(x=><option key={x.id} value={x.id}>{x.reference||"Sans réf."} · {x.nom}</option>)}
                    </select></Field>
                    <Field label="Quantité"><input type="number" min="1" step="1" value={pieceDraft.quantity} onChange={e=>setPieceDraft({...pieceDraft,quantity:e.target.value})}/></Field>
                    <div className="eng-piece-entry-action"><button type="button" className="eng-secondary" disabled={!pieceDraft.piece_id||Number(pieceDraft.quantity)<1} onClick={()=>{
                      if(!pieceDraft.piece_id||Number(pieceDraft.quantity)<1)return;
                      const p=partRefs.find(x=>String(x.id)===pieceDraft.piece_id);
                      setWoPieces(v=>[...v,{piece_id:pieceDraft.piece_id,quantity:pieceDraft.quantity,nom:p?.nom,reference:p?.reference,source_type:"team_available",existing:false}]);
                      setPieceDraft({piece_id:"",quantity:"1"});
                    }}><Plus size={14}/> <Tx value={"Ajouter la pièce sélectionnée"}/></button></div>
                  </div>
                  <div className="eng-piece-new-box">
                    <div className="eng-piece-new-heading"><b><Tx value={"Ajouter une nouvelle pièce"}/></b><small><Tx value={"La nouvelle référence sera ajoutée au catalogue technique pour les prochaines saisies."}/></small></div>
                    <div className="eng-piece-entry-grid eng-piece-new-grid">
                      <Field label="Référence de la pièce"><input value={newPieceDraft.reference} onChange={e=>setNewPieceDraft({...newPieceDraft,reference:e.target.value})} placeholder={translateEngineeringUi("Ex. REF-001",stockLang)}/></Field>
                      <Field label="Désignation de la pièce"><input value={newPieceDraft.nom} onChange={e=>setNewPieceDraft({...newPieceDraft,nom:e.target.value})} placeholder={translateEngineeringUi("Nom de la pièce",stockLang)}/></Field>
                      <Field label="Quantité"><input type="number" min="1" step="1" value={newPieceDraft.quantity} onChange={e=>setNewPieceDraft({...newPieceDraft,quantity:e.target.value})}/></Field>
                      <div className="eng-piece-entry-action"><button type="button" className="eng-primary" disabled={!newPieceDraft.nom.trim()||Number(newPieceDraft.quantity)<1} onClick={()=>{
                        if(!newPieceDraft.nom.trim()||Number(newPieceDraft.quantity)<1)return;
                        setWoPieces(v=>[...v,{piece_id:"",quantity:newPieceDraft.quantity,nom:newPieceDraft.nom.trim(),reference:newPieceDraft.reference.trim(),source_type:"team_available",existing:false,newPiece:true}]);
                        setNewPieceDraft({reference:"",nom:"",quantity:"1"});
                      }}><Plus size={14}/> <Tx value={"Ajouter cette nouvelle pièce"}/></button></div>
                    </div>
                  </div>
                  {woPieces.length>0 && <div className="eng-selected-parts">
                    {woPieces.map((x,i)=><div key={i}><span>{x.reference||"—"} · {x.nom||"Pièce"} × {x.quantity} · Équipe{x.newPiece&&<> · <Tx value={"Nouvelle référence"}/></>}</span><button type="button" className="eng-icon-btn" aria-label={translateEngineeringUi("Retirer la pièce",stockLang)} onClick={()=>setWoPieces(v=>v.filter((_,j)=>j!==i))}><X size={14}/></button></div>)}
                  </div>}
                </div>
              ) : (
                <div className="eng-subpanel">
                  <p className="eng-help">Le formulaire original « Nouvelle demande de sortie de pièces » du module Magasin s’ouvre ici, avec le site, l’unité, l’équipement et le WO préremplis. Après envoi, le code de traçabilité et les pièces demandées seront repris automatiquement dans cette panne. Aucun stock n’est déduit avant la sortie magasin.</p>
                  {pendingStoreRequest ? <div className="eng-alert success"><strong>Demande envoyée · {pendingStoreRequest.requestNumber}</strong><p>WO : {pendingStoreRequest.workOrderReference} · Statut : En attente d’approbation · Priorité : {pendingStoreRequest.priority} · Date souhaitée : {pendingStoreRequest.requiredDate||"—"}</p>{pendingStoreRequest.lines.map((line:any,i:number)=><div key={i}>{line.product_sku||"—"} · {line.product_name||"Pièce"} × {line.quantity} demandée</div>)}{pendingStoreRequest.justification&&<p>Justification : {pendingStoreRequest.justification}</p>}<small><Tx value={"Enregistrez la panne pour finaliser le lien permanent avec le WO."}/></small></div> : <div className="eng-alert"><strong><Tx value={"Formulaire original de demande magasin"}/></strong><p><Tx value={"La demande sera créée dans le circuit normal et son code DP sera conservé dans le suivi du WO."}/></p></div>}
                </div>
              )}
            </div>
            <div className="eng-form-actions"><button type="button" className="eng-secondary" disabled={busy||Boolean(pendingStoreRequest)} onClick={()=>{setEditingBreakdownId(null);setWoForm(blankWO());setWoPieces([]);setPieceDraft({piece_id:"",quantity:"1"});setNewPieceDraft({reference:"",nom:"",quantity:"1"});setPieceEntryMode("team_available");}}><Tx value={"Réinitialiser"}/></button><button type="submit" className="eng-primary" disabled={busy}><Save size={15}/> {editingBreakdownId?"Enregistrer les modifications":"Créer l'ordre de travail"}</button></div>
          </form>
        </section>}

        {tab==="breakdowns"&&woForm.machine&&<section className="eng-panel"><PanelTitle title={"Historique de l'équipement · "+woForm.machine} meta={breakdowns.filter(x=>x.machine===woForm.machine).length+" pannes enregistrées"}/><DataTable headers={["WO","Date","Problème","Downtime","Statut"]} rows={breakdowns.filter(x=>x.machine===woForm.machine).slice(0,20).map(x=>[x.wo,x.date_panne,x.probleme,x.downtime+" min",x.statut])}/></section>}
{tab==="breakdownList"&&<details className="eng-history-collapse"><summary><span>{translateEngineeringUi("Historique des pannes & ordres de travail",stockLang)} · {filteredBreakdowns.length} / {breakdowns.length}</span><span className="eng-collapse-action"><Tx value={"Afficher / Réduire"}/></span></summary><section className="eng-panel"><PanelTitle title={translateEngineeringUi("Historique des pannes & ordres de travail",stockLang)} meta={Math.min(filteredBreakdowns.length,breakdownDisplayLimit)+" affichées / "+filteredBreakdowns.length+" filtrées · "+breakdowns.length+" total"}/>
          <div className="eng-filter-row"><Field label="Unité"><select value={unitFilter} onChange={e=>setUnitFilter(e.target.value)}><option value=""><Tx value={"Toutes les unités"}/></option>{engineeringUnits.map(x=><option key={x} value={x}>{x}</option>)}</select></Field><Field label="Statut"><select value={statusFilter} onChange={e=>setStatusFilter(e.target.value)}><option value=""><Tx value={"Tous les statuts"}/></option><option><Tx value={"Open"}/></option><option><Tx value={"In progress"}/></option><option><Tx value={"Close"}/></option><option><Tx value={"Resolved"}/></option></select></Field><Field label="Mois"><input type="month" value={monthFilter} onChange={e=>setMonthFilter(e.target.value)}/></Field><button className="eng-secondary" onClick={()=>{setUnitFilter("");setStatusFilter("");setMonthFilter("");setSearch("")}}><Tx value={"Réinitialiser"}/></button></div>
          <div className="eng-table-wrap"><table className="eng-table"><thead><tr>{["WO","Date","Unité","Machine","Area","Problème","Service","Technicien","Pièces consommées","Demande magasin · suivi","Downtime","Statut","Actions"].map(x=><th key={x}>{x}</th>)}</tr></thead><tbody>{filteredBreakdowns.slice(0,breakdownDisplayLimit).map(x=><tr key={x.id}><td><strong>{x.wo}</strong></td><td>{x.date_panne} {x.heure_panne}</td><td>{x.unite}</td><td>{x.machine}</td><td>{x.area||"—"}</td><td className="eng-cell-long">{x.probleme}</td><td>{x.service||"—"}</td><td>{x.technicien||"—"}</td><td className="eng-cell-long">{x.pieces_consommees||"—"}</td><td className="eng-cell-long">{linkedRequestSummary(x.id)}</td><td>{(x.downtime||0)+" min"}</td><td><StatusPill value={x.statut}/></td><td><button className="eng-icon-btn" onClick={()=>openBreakdown(x)} title={translateEngineeringUi("Modifier",stockLang)}><Pencil size={14}/></button></td></tr>)}</tbody></table>{!filteredBreakdowns.length&&<Empty text="Aucune panne ne correspond aux filtres."/ >}</div>{filteredBreakdowns.length>breakdownDisplayLimit&&<div className="eng-history-more"><span>{Math.min(breakdownDisplayLimit,filteredBreakdowns.length)} / {filteredBreakdowns.length}</span><button type="button" className="eng-secondary" onClick={()=>setBreakdownDisplayLimit(v=>Math.min(v+100,filteredBreakdowns.length))}><Tx value={"Afficher les 100 suivantes"}/></button><button type="button" className="eng-secondary" onClick={()=>setBreakdownDisplayLimit(filteredBreakdowns.length)}><Tx value={"Tout afficher"}/></button></div>}
        </section></details>}

        {tab==="pm"&&<><section className="eng-kpis"><Kpi icon={<CalendarDays/>} label="PM à venir" value={pmUpcoming.toLocaleString("fr-FR")}/><Kpi icon={<Clock3/>} label="Dans la tolérance" value={pmWithinTolerance.toLocaleString("fr-FR")}/><Kpi icon={<AlertTriangle/>} label="Fin de tolérance proche" value={pmDueSoon.toLocaleString("fr-FR")}/><Kpi icon={<AlertTriangle/>} label="Hors tolérance" value={pmOverdue.toLocaleString("fr-FR")}/></section><EngineeringPmCalendar rows={pmMonitoring} historyRows={pmScheduleHistory} units={engineeringUnits} lang={stockLang || "fr"} canEdit={canPlanPM} onEdit={openPM}/><EngineeringPmResourcePlanner companyId={COMPANY_ID} rows={pmMonitoring} personnel={personnel} lang={stockLang || "fr"} canCreate={canCreatePM} canEdit={canEditPM}/><section className="eng-panel"><PanelTitle title={editingPmId?"Modifier le planning PM":"Planifier une maintenance préventive"} meta="Machine · fréquence · tolérance · responsable · service · SOP"/>
          <form className="eng-form" onSubmit={savePM}>
            <Field label="Unité"><select value={pmForm.unite} onChange={e=>setPmForm({...pmForm,unite:e.target.value,machine_tag:""})}><option value=""><Tx value={"Sélectionner..."}/></option>{engineeringUnits.map(x=><option key={x} value={x}>{x}</option>)}</select></Field>
            <Field label="Machine *"><select required value={pmForm.machine_tag} onChange={e=>{const m=machineByTag.get(e.target.value);setPmForm(v=>({...v,machine_tag:e.target.value,unite:m?.unite||v.unite,groupe:m?.groupe||v.groupe}));}}><option value=""><Tx value={"Sélectionner..."}/></option>{machines.filter(x=>!pmForm.unite||x.unite===pmForm.unite).map(x=><option key={x.org_equipment_id} value={x.tag}>{x.tag} · {x.designation}</option>)}</select></Field>
            <Field label="Groupe"><input value={pmForm.groupe} onChange={e=>setPmForm({...pmForm,groupe:e.target.value})}/></Field>
            <Field label="Date prévue *"><input type="date" required value={pmForm.date_prevue} onChange={e=>setPmForm({...pmForm,date_prevue:e.target.value})}/></Field>
            <Field label="Fréquence"><select value={pmForm.frequence} onChange={e=>setPmForm(v=>({...v,frequence:e.target.value,tolerance_jours:defaultPmTolerance(e.target.value,v.tolerance_jours)}))}>{["Quotidienne","Hebdomadaire","Mensuelle","Trimestrielle","Semestrielle","Annuelle","Selon campagne"].map(x=><option key={x}>{x}</option>)}</select></Field>
            <Field label="Tolérance (jours)"><input type="number" min="0" value={pmForm.tolerance_jours} onChange={e=>setPmForm({...pmForm,tolerance_jours:e.target.value})}/></Field>
            <Field label="Responsable"><input value={pmForm.responsable} onChange={e=>setPmForm({...pmForm,responsable:e.target.value})} placeholder={user.email}/></Field>
            <Field label="Service intervenant"><select value={pmForm.service_intervenant} onChange={e=>setPmForm({...pmForm,service_intervenant:e.target.value})}><option value=""><Tx value={"Sélectionner..."}/></option>{services.map(x=><option key={x.id} value={x.name}>{x.name}</option>)}</select></Field>
            <Field label="Statut"><select value={pmForm.statut} onChange={e=>setPmForm({...pmForm,statut:e.target.value})}><option value="Planifiée"><Tx value={"Planifiée"}/></option><option value="Reportée"><Tx value={"Reportée"}/></option><option value="Annulée"><Tx value={"Annulée"}/></option></select></Field>
            <Field label="SOP associée"><select value={pmForm.id_sop} onChange={e=>setPmForm({...pmForm,id_sop:e.target.value})}><option value=""><Tx value={"Aucune"}/></option>{sops.map(x=><option key={x.id} value={x.id}>{x.code} · {x.titre}</option>)}</select></Field>
            <Field label="Commentaire" wide><textarea rows={2} value={pmForm.commentaire} onChange={e=>setPmForm({...pmForm,commentaire:e.target.value})}/></Field>
            <Field label={editingPmId ? "Justification obligatoire si date / tolérance modifiée" : "Motif de report"} wide><textarea rows={2} value={pmForm.motif_report} onChange={e=>setPmForm({...pmForm,motif_report:e.target.value})}/></Field>
            <div className="eng-form-actions">{editingPmId&&<button type="button" className="eng-secondary" onClick={()=>openPM()}><Tx value={"Annuler modification"}/></button>}<button type="submit" className="eng-primary" disabled={busy||!canPlanPM}><Save size={15}/> {editingPmId?"Mettre à jour la PM":"Planifier PM"}</button></div>
          </form>
        </section><section className="eng-panel"><PanelTitle title={translateEngineeringUi("Enregistrer une exécution PM",stockLang)} meta="Technicien · dates · downtime · commentaire"/>
          <form className="eng-form" onSubmit={completePM}>
            <Field label="PM à exécuter *"><select required value={completeForm.pmId} onChange={e=>setCompleteForm(v=>({...v,pmId:e.target.value,technicien:""}))}><option value=""><Tx value={"Sélectionner une PM planifiée"}/></option>{planned.filter(x=>!["Réalisée","Annulée"].includes(x.statut)).map(x=><option key={x.id} value={x.id}>{x.machine_tag} · {x.frequence} · {x.date_prevue}</option>)}</select></Field>
            <Field label="Technicien"><select value={completeForm.technicien} onChange={e=>setCompleteForm({...completeForm,technicien:e.target.value})}><option value=""><Tx value={"Sélectionner..."}/></option>{staffOptions.map(x=><option key={x.id} value={(x.nom+" "+x.prenom).trim()}>{x.nom} {x.prenom}</option>)}</select></Field>
            <Field label="Date début"><input type="datetime-local" value={completeForm.date_debut} onChange={e=>setCompleteForm({...completeForm,date_debut:e.target.value})}/></Field>
            <Field label="Date fin"><input type="datetime-local" value={completeForm.date_fin} onChange={e=>setCompleteForm({...completeForm,date_fin:e.target.value})}/></Field>
            <Field label="Downtime (min)"><input type="number" min="0" value={durationMinutes(completeForm.date_debut,completeForm.date_fin)||completeForm.downtime} onChange={e=>setCompleteForm({...completeForm,downtime:e.target.value})}/></Field>
            <Field label="Commentaire" wide><textarea rows={2} value={completeForm.commentaire} onChange={e=>setCompleteForm({...completeForm,commentaire:e.target.value})}/></Field>
            <div className="eng-form-actions"><button type="submit" className="eng-primary" disabled={busy||!completeForm.pmId||!completeForm.technicien.trim()}><CheckCircle2 size={15}/> Valider l'exécution</button></div>
          </form>
        </section><details className="eng-history-collapse"><summary><span>{translateEngineeringUi("Planning PM",stockLang)} · {filteredPM.length}</span><span className="eng-collapse-action"><Tx value={"Afficher / Réduire"}/></span></summary><section className="eng-panel"><PanelTitle title={translateEngineeringUi("Planning PM",stockLang)} meta={Math.min(filteredPM.length,pmDisplayLimit)+" affichées / "+filteredPM.length+" programmées · suivi calculé sans modifier les statuts enregistrés"}/>
          <div className="eng-table-wrap"><table className="eng-table"><thead><tr>{["Tag","Désignation","Unité","Fréquence","Date prévue","Début tolérance","Fin tolérance","Rappel J-2","SOP associée","Responsable","Service","Suivi calculé","Statut enregistré","Actions"].map(x=><th key={x}>{x}</th>)}</tr></thead><tbody>{filteredPM.slice(0,pmDisplayLimit).map(x=><tr key={x.id}><td><strong>{x.machine_tag}</strong></td><td>{x.machine_designation||"—"}</td><td>{x.unite}</td><td>{x.frequence}</td><td>{x.date_prevue}</td><td>{x.timing.toleranceStart||"—"}</td><td>{x.timing.toleranceEnd||"—"}</td><td>{x.timing.reminderDate||"—"}</td><td>{sops.find(s=>String(s.id)===String(x.id_sop))?.code||"—"}</td><td>{x.responsable||"—"}</td><td>{x.service_intervenant||"—"}</td><td><StatusPill value={x.timing.status}/></td><td><StatusPill value={x.statut}/></td><td>{canPlanPM&&<button className="eng-icon-btn" onClick={()=>openPM(x)} title={translateEngineeringUi("Modifier",stockLang)}><Pencil size={14}/></button>}</td></tr>)}</tbody></table></div>{filteredPM.length>pmDisplayLimit&&<div className="eng-history-more"><span>{Math.min(pmDisplayLimit,filteredPM.length)} / {filteredPM.length}</span><button type="button" className="eng-secondary" onClick={()=>setPmDisplayLimit(v=>Math.min(v+100,filteredPM.length))}><Tx value={"Afficher les 100 suivantes"}/></button><button type="button" className="eng-secondary" onClick={()=>setPmDisplayLimit(filteredPM.length)}><Tx value={"Tout afficher"}/></button></div>}<p className="eng-help">Le suivi utilise la fenêtre date prévue ± tolérance enregistrée. Le rappel J-2 est calculé deux jours avant la fin de cette fenêtre. Aucun statut historique ni aucune date ne sont automatiquement modifiés. Les règles spécifiques U3/1 restent à traiter selon le planner de campagne.</p>
        </section></details><details className="eng-history-collapse"><summary><span>{translateEngineeringUi("Historique des PM réalisées",stockLang)} · {completed.length}</span><span className="eng-collapse-action"><Tx value={"Afficher / Réduire"}/></span></summary><section className="eng-panel"><PanelTitle title={translateEngineeringUi("Historique des PM réalisées",stockLang)} meta={Math.min(completed.length,completedPmDisplayLimit)+" affichées / "+completed.length+" exécutions"}/><DataTable headers={["Machine","Unité","Date prévue","Début","Fin","Technicien","Downtime","Ponctualité","SOP associée","Commentaire"]} rows={completed.slice(0,completedPmDisplayLimit).map(x=>{const parentPm=planned.find(p=>String(p.id)===String(x.id_pm_prog));const linkedSop=sops.find(s=>String(s.id)===String(parentPm?.id_sop));return [x.machine_tag,x.unite,x.date_prevue,x.date_debut,x.date_fin,x.technicien,(x.downtime||0)+" min",x.ponctualite,linkedSop?.code||"—",x.commentaire];})}/>{completed.length>completedPmDisplayLimit&&<div className='eng-history-more'><span>{Math.min(completedPmDisplayLimit,completed.length)} / {completed.length}</span><button type='button' className='eng-secondary' onClick={()=>setCompletedPmDisplayLimit(v=>Math.min(v+100,completed.length))}><Tx value={'Afficher les 100 suivantes'}/></button><button type='button' className='eng-secondary' onClick={()=>setCompletedPmDisplayLimit(completed.length)}><Tx value={'Tout afficher'}/></button></div>}</section></details></>}

        {tab==="operating"&&<><section className="eng-panel"><PanelTitle title={translateEngineeringUi("Saisie Operating Time",stockLang)} meta="Temps planifié · marche · arrêt · commentaire"/>
          <form className="eng-form" onSubmit={saveOperatingTime}>
            <Field label="Unité"><select value={timeUnitFilter} onChange={e=>{setTimeUnitFilter(e.target.value);setTimeForm({...timeForm,machine:""});}}><option value=""><Tx value={"Toutes les unités"}/></option>{engineeringUnits.map(x=><option key={x} value={x}>{x}</option>)}</select></Field>
            <Field label="Machine *"><select required value={timeForm.machine} onChange={e=>setTimeForm({...timeForm,machine:e.target.value})}><option value=""><Tx value={"Sélectionner..."}/></option>{machines.filter(x=>!timeUnitFilter||x.unite===timeUnitFilter).map(x=><option key={x.org_equipment_id} value={x.tag}>{x.tag} · {x.designation}</option>)}</select></Field>
            <Field label="Date *"><input type="date" required value={timeForm.date_jour} onChange={e=>setTimeForm({...timeForm,date_jour:e.target.value})}/></Field>
            <Field label="Heures planifiées"><input type="number" min="0" max="24" step="0.25" value={timeForm.heures_planifiees} onChange={e=>setTimeForm({...timeForm,heures_planifiees:e.target.value})}/></Field>
            <Field label="Heures de marche"><input type="number" min="0" max="24" value={timeForm.run_hours} onChange={e=>setTimeForm({...timeForm,run_hours:e.target.value})}/></Field>
            <Field label="Minutes de marche"><input type="number" min="0" max="59" value={timeForm.run_minutes} onChange={e=>setTimeForm({...timeForm,run_minutes:e.target.value})}/></Field>
            <Field label="Heures d'arrêt"><input type="number" min="0" max="24" value={timeForm.stop_hours} onChange={e=>setTimeForm({...timeForm,stop_hours:e.target.value})}/></Field>
            <Field label="Minutes d'arrêt"><input type="number" min="0" max="59" value={timeForm.stop_minutes} onChange={e=>setTimeForm({...timeForm,stop_minutes:e.target.value})}/></Field>
            <Field label="Saisi par"><input value={user.email||""} disabled/></Field>
            <Field label="Commentaire" wide><textarea rows={2} value={timeForm.commentaire} onChange={e=>setTimeForm({...timeForm,commentaire:e.target.value})}/></Field>
            <div className="eng-form-actions"><button type="submit" className="eng-primary" disabled={busy}><Save size={15}/> Enregistrer Operating Time</button></div>
          </form>
        </section><details className="eng-history-collapse"><summary><span>{translateEngineeringUi("Historique Operating Time",stockLang)} · {operating.length}</span><span className="eng-collapse-action"><Tx value={"Afficher / Réduire"}/></span></summary><section className="eng-panel"><PanelTitle title={translateEngineeringUi("Historique Operating Time",stockLang)} meta={Math.min(operating.length,operatingDisplayLimit)+" affichées / "+operating.length+" saisies"}/><DataTable headers={["Date","Machine","Planifiées","Marche","Arrêt","Commentaire","Saisi par"]} rows={operating.slice(0,operatingDisplayLimit).map(x=>[x.date_jour,x.machine,x.heures_planifiees+" h",Number(x.heures_marche||0).toFixed(2)+" h",Number(x.heures_arret||0).toFixed(2)+" h",x.commentaire,x.saisi_par])}/>{operating.length>operatingDisplayLimit&&<div className="eng-history-more"><span>{Math.min(operatingDisplayLimit,operating.length)} / {operating.length}</span><button type="button" className="eng-secondary" onClick={()=>setOperatingDisplayLimit(v=>Math.min(v+100,operating.length))}><Tx value={"Afficher les 100 suivantes"}/></button><button type="button" className="eng-secondary" onClick={()=>setOperatingDisplayLimit(operating.length)}><Tx value={"Tout afficher"}/></button></div>}</section></details></>}

        {tab==="parts"&&<><section className="eng-panel"><PanelTitle title={translateEngineeringUi("Catalogue partagé des pièces",stockLang)} meta={parts.length+" articles Stock Pro"} action={canManage?<button className="eng-primary" onClick={()=>openPartReference()}><Plus size={15}/> Ajouter une référence Engineering</button>:null}/><p className="eng-help"><Tx value={"Les articles de stock restent gérés dans Gestion Stock Pro. Les références Engineering peuvent être reliées à un produit Stock Pro par une association explicite, sans fusion automatique des références."}/></p><DataTable headers={["SKU","Désignation","Unité","Prix d'achat","Stock minimum","Statut"]} rows={parts.map(x=>[x.sku,x.name,x.unit,x.purchase_price,x.min_stock,x.is_active?"Actif":"Inactif"])}/></section>
          {partFormOpen&&<section className="eng-panel"><PanelTitle title={partForm.id?"Modifier / associer une référence":"Nouvelle référence technique"}/><form className="eng-form" onSubmit={savePartReference}><Field label="Référence"><input value={partForm.reference} onChange={e=>setPartForm({...partForm,reference:e.target.value})}/></Field><Field label="Désignation *"><input required value={partForm.nom} onChange={e=>setPartForm({...partForm,nom:e.target.value})}/></Field><Field label="Article Stock Pro associé"><select value={partForm.product_id} onChange={e=>setPartForm({...partForm,product_id:e.target.value})}><option value=""><Tx value={"Aucun rapprochement"}/></option>{parts.filter(x=>x.is_active!==false).map(x=><option key={x.id} value={x.id}>{x.sku} · {x.name}</option>)}</select></Field><Field label="Description" wide><textarea rows={2} value={partForm.description} onChange={e=>setPartForm({...partForm,description:e.target.value})}/></Field><Field label="Actif"><input type="checkbox" checked={partForm.actif} onChange={e=>setPartForm({...partForm,actif:e.target.checked})}/></Field><div className="eng-form-actions"><button type="button" className="eng-secondary" onClick={()=>setPartFormOpen(false)}><Tx value={"Annuler"}/></button><button type="submit" className="eng-primary" disabled={busy}><Save size={15}/> {partForm.id?"Enregistrer le rapprochement":"Enregistrer"}</button></div></form></section>}
          <section className="eng-panel"><PanelTitle title={translateEngineeringUi("Références Engineering historiques",stockLang)} meta={partRefs.length+" références"}/><DataTable headers={["Référence","Désignation","Description","Article associé","Actif"]} rows={partRefs.map(x=>[x.reference,x.nom,x.description,parts.find(p=>p.id===x.product_id)?.sku||"Non rapproché",x.actif?"Oui":"Non"])}/>{canManageMachineParts&&<div className="eng-form-actions" style={{flexWrap:"wrap",marginTop:12}}>{partRefs.map(x=><button key={x.id} type="button" className="eng-secondary" onClick={()=>openPartReference(x)}><Pencil size={14}/> {x.reference||x.nom} · Modifier / associer</button>)}</div>}</section>
          <section className="eng-panel"><PanelTitle title={translateEngineeringUi("Réconciliation Engineering ↔ Stock Pro",stockLang)} meta={partRefs.filter(x=>x.product_id).length+" / "+partRefs.length+" références liées · "+parts.length+" articles Stock Pro"}/><p className="eng-help">Le rapprochement distingue les égalités de référence/SKU des simples égalités de désignation. Une désignation identique ne garantit pas une équivalence technique (dimensions, matière, fabricant ou modèle) : toute association doit être vérifiée et confirmée par un responsable magasin ou maintenance. Aucun lien n’est créé automatiquement.</p><DataTable headers={["Référence Engineering","Désignation historique","Article déjà lié","Candidat(s) détecté(s)","Niveau de contrôle"]} rows={partRefs.map(x=>{const norm=(v:any)=>String(v||"").normalize("NFD").replace(/[\u0300-\u036f]/g,"").toLowerCase().replace(/[^a-z0-9]+/g," ").trim();const key=norm(x.nom),refKey=norm(x.reference);const skuMatches=parts.filter(p=>refKey&&norm(p.sku)===refKey);const nameMatches=parts.filter(p=>key&&norm(p.name)===key);const matches=Array.from(new Map([...skuMatches,...nameMatches].map(p=>[String(p.id),p])).values());const linked=parts.find(p=>String(p.id)===String(x.product_id));const candidates=matches.map(p=>p.sku+" · "+p.name+(skuMatches.some(s=>String(s.id)===String(p.id))?" [SKU exact]":" [Désignation exacte]")).join(" ; ");const control=linked?"Déjà rapprochée":skuMatches.length===1?"SKU exact — validation technique requise":skuMatches.length>1?"Plusieurs SKU — revue manuelle":nameMatches.length===1?"Désignation identique — équivalence technique à vérifier":nameMatches.length>1?"Plusieurs désignations — revue manuelle":"Aucune correspondance exacte";return [x.reference||"—",x.nom,linked?linked.sku+" · "+linked.name:"Aucun",candidates||"Aucun candidat exact",control];})}/></section>
          <section className="eng-panel"><PanelTitle title={translateEngineeringUi("Compatibilité machine / pièce",stockLang)} meta={machineParts.length+" associations Engineering · "+stockCompatibilityRows.length+" Stock Pro"}/>{canManageMachineParts&&<form className="eng-form" onSubmit={saveMachineCompatibility}><Field label="Machine"><select required value={compatForm.equipment_id} onChange={e=>setCompatForm({...compatForm,equipment_id:e.target.value})}><option value=""><Tx value={"Sélectionner..."}/></option>{machines.map(x=><option key={x.org_equipment_id} value={x.org_equipment_id}>{x.tag} · {x.designation}</option>)}</select></Field><Field label="Pièce technique"><select required value={compatForm.piece_id} onChange={e=>setCompatForm({...compatForm,piece_id:e.target.value})}><option value=""><Tx value={"Sélectionner..."}/></option>{partRefs.filter(x=>x.actif!==false).map(x=><option key={x.id} value={x.id}>{x.reference||"—"} · {x.nom}</option>)}</select></Field><div className="eng-form-actions"><button type="submit" className="eng-primary" disabled={busy}><Plus size={15}/> Ajouter la compatibilité</button></div></form>}<DataTable headers={["Machine","Équipement","Référence","Désignation","Article Stock Pro lié","Compatibilité Stock Pro"]} rows={machineParts.map(x=>{const ref=partRefs.find(r=>String(r.id)===String(x.piece_id));const product=parts.find(p=>String(p.id)===String(ref?.product_id));const stockMatches=stockCompatibilityRows.filter(c=>String(c.product_id)===String(ref?.product_id)&&String(c.equipment_id)===String(x.equipment_id));const stockStatus=!ref?.product_id?"Référence à rapprocher":!stockCompatibilityVisible?"Accès Stock Pro requis":stockMatches.length?stockMatches.length+" lien(s) Stock Pro":"À confirmer dans Stock Pro";return [x.machine,machines.find(m=>m.org_equipment_id===x.equipment_id)?.designation||"—",x.reference,x.nom,product?.sku||"Non lié",stockStatus];})}/></section>
        </>}

        {tab==="requests"&&<><section className="eng-panel"><PanelTitle title={translateEngineeringUi("Réconciliation des demandes historiques",stockLang)} meta={requests.filter(x=>!!x.work_order_reference).length+" demandes avec référence WO"}/><p className="eng-help">Contrôle des références WO historiques avec l'équipement canonique. Une liaison n'est proposée que si le WO est unique, que les deux équipements existent et que leurs identifiants sont strictement identiques. Les autres cas restent à vérifier manuellement.</p><DataTable headers={["Demande","WO source","Équipement demande","WO trouvé","Équipement WO","État","Action"]} rows={requests.filter(x=>!!x.work_order_reference).map(x=>{const candidates=breakdowns.filter(b=>String(b.wo||"").trim()===String(x.work_order_reference||"").trim());const panne=candidates.length===1?candidates[0]:null;const linked=links.some(l=>String(l.spare_part_request_id)===String(x.id));let status="WO introuvable";if(candidates.length>1)status="Plusieurs WO — contrôle requis";else if(panne&&linked)status="Déjà lié";else if(panne&&(!x.equipment_id||!panne.equipment_id))status="Équipement manquant";else if(panne&&String(x.equipment_id)!==String(panne.equipment_id))status="Équipement différent";else if(panne)status="Compatible — validation manuelle";return [x.request_number||x.id,x.work_order_reference,x.equipment_tag||"Non renseigné",panne?panne.wo:(candidates.length>1?candidates.length+" résultats":"—"),panne?panne.machine||"—":candidates.map(b=>b.machine).join(", ")||"—",status,panne&&!linked&&!!x.equipment_id&&!!panne.equipment_id&&String(x.equipment_id)===String(panne.equipment_id)?"—":"—"];})}/></section>{stockCompatibilityVisible&&<section className="eng-panel"><PanelTitle title={translateEngineeringUi("Traçabilité des sorties magasin vers les WO",stockLang)} meta={stockMovements.length+" mouvements liés"}/><p className="eng-help"><Tx value={"Lecture croisée des quantités délivrées dans les demandes et des mouvements réels de stock enregistrés par Stock Pro. Aucun mouvement ni stock n’est modifié depuis Engineering."}/></p><DataTable headers={["Demande","WO","Équipement","Pièce","Référence","Demandée","Approuvée","Délivrée demande","Sortie stock réelle","Contrôle"]} rows={requests.flatMap(r=>requestItems.filter(i=>String(i.request_id)===String(r.id)).map(i=>{const product=parts.find(p=>String(p.id)===String(i.product_id));const movements=stockMovements.filter(m=>m.reference_type==="spare_part_request"&&String(m.reference_id)===String(r.id)&&String(m.product_id)===String(i.product_id)&&m.movement_type==="adjustment_out");const movementIds=new Set(movements.map(m=>String(m.id)));const reversed=stockMovements.filter(m=>m.reference_type==="test_request_reversal"&&movementIds.has(String(m.reference_id))&&String(m.product_id)===String(i.product_id)).reduce((sum,m)=>sum+Number(m.quantity||0),0);const actual=Math.max(0,movements.reduce((sum,m)=>sum+Number(m.quantity||0),0)-reversed);const issued=Number(i.issued_quantity||0);const same=Math.abs(actual-issued)<0.0001;return [r.request_number||r.id,r.work_order_reference||"Sans WO",machines.find(m=>String(m.org_equipment_id)===String(r.equipment_id))?.tag||r.equipment_tag||"—",product?.name||"Produit non chargé",product?.sku||"—",i.requested_quantity,i.approved_quantity,issued,actual,same?"Conforme":"À vérifier"]; }))}/></section>}{stockCompatibilityVisible&&<section className="eng-panel"><PanelTitle title={translateEngineeringUi("Suivi des demandes en attente",stockLang)} meta="Contrôle en lecture seule"/><p className="eng-help">Les demandes approuvées sans sortie réelle et les demandes soumises sans référence WO restent visibles ici. La référence WO est comparée à l'équipement canonique. Cette liste ne valide aucune demande, ne crée aucune sortie et ne modifie aucun stock.</p><DataTable headers={["Demande","Statut","WO","Équipement demande","Pièce","Qté approuvée","Qté délivrée","Reste à délivrer","Contrôle WO","Situation"]} rows={requests.flatMap(r=>requestItems.filter(i=>String(i.request_id)===String(r.id)).filter(i=>((["approved","partially_issued"].includes(String(r.status).toLowerCase()))&&Number(i.approved_quantity||0)>Number(i.issued_quantity||0))||(String(r.status).toLowerCase()==="submitted"&&!r.work_order_reference)).map(i=>{const product=parts.find(p=>String(p.id)===String(i.product_id));const approved=Number(i.approved_quantity||0),issued=Number(i.issued_quantity||0);const noWo=!r.work_order_reference;const candidates=noWo?[]:breakdowns.filter(b=>String(b.wo||"").trim()===String(r.work_order_reference||"").trim());const wo=candidates.length===1?candidates[0]:null;const woCheck=noWo?"Référence WO absente":candidates.length===0?"WO introuvable":candidates.length>1?"WO non unique":!r.equipment_id||!wo?.equipment_id?"Équipement non renseigné":String(r.equipment_id)===String(wo?.equipment_id)?"Équipement conforme":"Équipement différent";return [r.request_number||r.id,r.status,r.work_order_reference||"À associer",machines.find(m=>String(m.org_equipment_id)===String(r.equipment_id))?.tag||r.equipment_tag||"—",product?.sku||product?.name||"Produit non chargé",approved,issued,Math.max(approved-issued,0),woCheck,noWo?"En attente de référence WO":approved>issued?(issued>0?"Sortie partielle — reste à délivrer":"Sortie magasin en attente"):"À contrôler"]; }))}/></section>}<section className="eng-panel"><PanelTitle title={translateEngineeringUi("Historique détaillé des demandes magasin",stockLang)} meta={requests.length+" demandes · Engineering ↔ Stock Pro"}/><p className="eng-help">Historique en lecture seule : statut, WO associé, quantités par article et sorties de stock nettes après prise en compte des éventuelles contre-passations. Aucune action sur le stock depuis cet écran.</p><DataTable headers={["N° demande","Statut","Date","WO / équipement","Articles · quantités","Sortie stock nette"]} rows={requests.map(r=>{const linked=links.filter(l=>String(l.spare_part_request_id)===String(r.id)).map(l=>breakdowns.find(b=>String(b.id)===String(l.panne_id))).filter(Boolean);const byReference=breakdowns.filter(b=>String(b.wo||"").trim()===String(r.work_order_reference||"").trim());const wo=linked.length?linked.map(b=>(b?.wo||"WO")+" · "+(b?.machine||"Équipement")).join(", "):byReference.length===1?byReference[0].wo+" · "+(byReference[0].machine||"Équipement"):r.work_order_reference||"—";const lines=requestItems.filter(i=>String(i.request_id)===String(r.id));const details=lines.map(i=>{const product=parts.find(p=>String(p.id)===String(i.product_id));return (product?.sku||product?.name||"Article inconnu")+" : "+Number(i.requested_quantity||0)+" demandée(s) / "+Number(i.approved_quantity||0)+" approuvée(s) / "+Number(i.issued_quantity||0)+" délivrée(s)";}).join(" ; ")||"Aucune ligne";const netIssued=lines.reduce((total,i)=>{const originals=stockMovements.filter(m=>m.reference_type==="spare_part_request"&&String(m.reference_id)===String(r.id)&&String(m.product_id)===String(i.product_id)&&m.movement_type==="adjustment_out");const originalIds=new Set(originals.map(m=>String(m.id)));const reversed=stockMovements.filter(m=>m.reference_type==="test_request_reversal"&&originalIds.has(String(m.reference_id))&&String(m.product_id)===String(i.product_id)).reduce((sum,m)=>sum+Number(m.quantity||0),0);return total+Math.max(0,originals.reduce((sum,m)=>sum+Number(m.quantity||0),0)-reversed);},0);return [r.request_number||r.id,r.status,String(r.created_at||"").slice(0,10),wo,details,stockCompatibilityVisible?netIssued:"Accès Stock Pro requis"];})}/></section></>}

        {tab==="sop"&&<><section className="eng-panel"><PanelTitle title={translateEngineeringUi("Procédures et documentation",stockLang)} meta={sops.length+" documents"} action={canManage?<button className="eng-primary" onClick={()=>openSOP()}><Plus size={15}/> Ajouter une SOP</button>:null}/><div className="eng-table-wrap"><table className="eng-table"><thead><tr>{["Code","Titre","Version","Machine","Unité","Application","Révision","Validateur","Actif","Actions"].map(x=><th key={x}>{x}</th>)}</tr></thead><tbody>{sops.map(x=><tr key={x.id}><td><strong>{x.code}</strong></td><td>{x.titre}</td><td>{x.version||"—"}</td><td>{x.machine||"—"}</td><td>{x.unite||"—"}</td><td>{x.date_application||"—"}</td><td>{x.date_revision||"—"}</td><td>{x.validateur||"—"}</td><td><StatusPill value={x.actif?"Actif":"Inactif"}/></td><td>{canManage&&<button className="eng-icon-btn" onClick={()=>openSOP(x)}><Pencil size={14}/></button>}</td></tr>)}</tbody></table></div><p className="eng-help"><Tx value={"Les métadonnées sont gérées ici. Les fichiers restent accessibles via le chemin documentaire renseigné, sans déplacer ni supprimer les documents existants."}/></p></section>
          {sopFormOpen&&<section className="eng-panel"><PanelTitle title={sopForm.id?"Modifier la fiche SOP":"Nouvelle fiche SOP"}/><form className="eng-form" onSubmit={saveSOP}><Field label="Code SOP *"><input required value={sopForm.code} onChange={e=>setSopForm({...sopForm,code:e.target.value})}/></Field><Field label="Titre *"><input required value={sopForm.titre} onChange={e=>setSopForm({...sopForm,titre:e.target.value})}/></Field><Field label="Version"><input value={sopForm.version} onChange={e=>setSopForm({...sopForm,version:e.target.value})}/></Field><Field label="Machine"><select value={sopForm.machine} onChange={e=>setSopForm({...sopForm,machine:e.target.value})}><option value=""><Tx value={"Toutes / non définie"}/></option>{machines.map(x=><option key={x.org_equipment_id} value={x.tag}>{x.tag} · {x.designation}</option>)}</select></Field><Field label="Unité"><select value={sopForm.unite} onChange={e=>setSopForm({...sopForm,unite:e.target.value})}><option value=""><Tx value={"Sélectionner..."}/></option>{engineeringUnits.map(x=><option key={x} value={x}>{x}</option>)}</select></Field><Field label="Date d'application"><input type="date" value={sopForm.date_application} onChange={e=>setSopForm({...sopForm,date_application:e.target.value})}/></Field><Field label="Date de révision"><input type="date" value={sopForm.date_revision} onChange={e=>setSopForm({...sopForm,date_revision:e.target.value})}/></Field><Field label="Validateur"><input value={sopForm.validateur} onChange={e=>setSopForm({...sopForm,validateur:e.target.value})}/></Field><Field label="Chemin / lien documentaire" wide><input value={sopForm.chemin_fichier} onChange={e=>setSopForm({...sopForm,chemin_fichier:e.target.value})}/></Field><Field label="Commentaire" wide><textarea rows={2} value={sopForm.commentaire} onChange={e=>setSopForm({...sopForm,commentaire:e.target.value})}/></Field><Field label="Actif"><input type="checkbox" checked={sopForm.actif} onChange={e=>setSopForm({...sopForm,actif:e.target.checked})}/></Field><div className="eng-form-actions"><button type="button" className="eng-secondary" onClick={()=>setSopFormOpen(false)}><Tx value={"Annuler"}/></button><button type="submit" className="eng-primary" disabled={busy}><Save size={15}/> Enregistrer</button></div></form></section>}</>}

        {tab==="settings"&&<div className="eng-settings">
          <section className="eng-settings-hero">
            <div className="eng-settings-hero-copy"><span className="eng-kicker"><Tx value={"CONFIGURATION CENTRALE · ENGINEERING"}/></span><h2><Tx value={"Référentiels & organisation"}/></h2><p><Tx value={"Centralisez les données de structure et les listes utilisées dans les équipements, les WO, la maintenance préventive et les demandes magasin."}/></p></div>
            <div className="eng-settings-hero-actions">{canCreateStaff&&<><button className="eng-secondary" onClick={()=>void seedEngineeringReferences()} disabled={busy}><Sparkles size={15}/> Initialiser les valeurs standards</button><button className="eng-primary" onClick={()=>openReferenceList()}><Plus size={15}/> Ajouter une valeur</button></>}</div>
          </section>
          <div className="eng-settings-metrics">
            <Kpi icon={<Database/>} label="Valeurs configurées" value={referenceLists.length.toLocaleString("fr-FR")}/>
            <Kpi icon={<MapPin/>} label="Sites actifs" value={sites.length.toLocaleString("fr-FR")}/>
            <Kpi icon={<Building2/>} label="Unités actives" value={units.length.toLocaleString("fr-FR")}/>
            <Kpi icon={<Layers3/>} label="Services actifs" value={services.length.toLocaleString("fr-FR")}/>
          </div>
          <div className="eng-settings-grid">
            <section className="eng-panel eng-settings-org"><PanelTitle title={translateEngineeringUi("Structure organisationnelle",stockLang)} meta="Données réelles de l'organisation"/><div className="eng-settings-org-list">
              <div className="eng-settings-org-item"><span className="eng-settings-org-icon"><MapPin size={17}/></span><div><strong><Tx value={"Sites"}/></strong><small>{sites.length} site(s) actif(s)</small><div className="eng-settings-tags">{sites.length?sites.map(x=><span key={x.id}>{[x.code,x.name].filter(Boolean).join(" · ")}</span>):<em><Tx value={"Aucun site actif enregistré"}/></em>}</div></div></div>
              <div className="eng-settings-org-item"><span className="eng-settings-org-icon"><Building2 size={17}/></span><div><strong><Tx value={"Unités de production"}/></strong><small>{units.length} unité(s) active(s)</small><div className="eng-settings-tags">{units.length?units.map(x=><span key={x.id}>{[x.code,x.name].filter(Boolean).join(" · ")}</span>):<em><Tx value={"Aucune unité active enregistrée"}/></em>}</div></div></div>
              <div className="eng-settings-org-item"><span className="eng-settings-org-icon"><Layers3 size={17}/></span><div><strong><Tx value={"Services"}/></strong><small>{services.length} service(s) actif(s)</small><div className="eng-settings-tags">{services.length?services.map(x=><span key={x.id}>{[x.code,x.name].filter(Boolean).join(" · ")}</span>):<em><Tx value={"Aucun service actif enregistré"}/></em>}</div></div></div>
            </div><p className="eng-help"><Tx value={"Les sites, unités et services affichés proviennent des tables organisationnelles existantes. Leur modification reste centralisée dans le référentiel organisationnel."}/></p></section>
            <section className="eng-panel eng-settings-guide"><PanelTitle title={translateEngineeringUi("Listes utilisées par Engineering",stockLang)} meta="Valeurs de configuration"/><div className="eng-settings-type-list">{standardReferenceSets.map(group=>{const count=referenceLists.filter(x=>String(x.type_liste||"").toUpperCase()===group.type_liste).length;return <div className="eng-settings-type-row" key={group.type_liste}><span><ListChecks size={15}/></span><div><strong>{group.type_liste.replaceAll("_"," ")}</strong><small>{group.valeurs.join(" · ")}</small></div><b>{count}/{group.valeurs.length}</b></div>;})}</div><p className="eng-help"><Tx value={"L'initialisation ajoute uniquement les valeurs standards manquantes. Aucune valeur existante n'est remplacée ou supprimée."}/></p></section>
          </div>
          <section className="eng-panel eng-settings-table-panel"><PanelTitle title={translateEngineeringUi("Référentiels personnalisés",stockLang)} meta={referenceLists.length+" valeur(s) enregistrée(s)"} action={canCreateStaff?<button className="eng-primary" onClick={()=>openReferenceList()}><Plus size={15}/> Nouvelle valeur</button>:null}/><p className="eng-help"><Tx value={"Chaque valeur peut être classée par type, associée à un parent et ordonnée. Les valeurs actives peuvent ensuite alimenter les listes déroulantes des modules Engineering."}/></p><DataTable headers={["Type de liste","Valeur","Parent","Ordre","Statut","Actions"]} rows={referenceLists.map(x=>[<strong>{x.type_liste}</strong>,x.valeur,x.parent||"—",x.ordre,<StatusPill value={Number(x.actif)!==0?"Actif":"Inactif"}/>,canCreateStaff?<button className="eng-icon-btn" onClick={()=>openReferenceList(x)} title={translateEngineeringUi("Modifier",stockLang)}><Pencil size={14}/></button>:"—"])}/></section>
          {refFormOpen&&<section className="eng-panel"><PanelTitle title={refForm.id?"Modifier une valeur de référence":"Nouvelle valeur de référence"}/><form className="eng-form" onSubmit={saveReferenceList}><Field label="Type de liste *"><input required value={refForm.type_liste} onChange={e=>setRefForm({...refForm,type_liste:e.target.value.toUpperCase().replace(/\\s+/g,"_")})} placeholder={translateEngineeringUi("Ex. FREQUENCE_PM, ZONE, SERVICE",stockLang)}/></Field><Field label="Valeur *"><input required value={refForm.valeur} onChange={e=>setRefForm({...refForm,valeur:e.target.value})}/></Field><Field label="Parent / rattachement"><input value={refForm.parent} onChange={e=>setRefForm({...refForm,parent:e.target.value})}/></Field><Field label="Ordre d'affichage"><input type="number" value={refForm.ordre} onChange={e=>setRefForm({...refForm,ordre:e.target.value})}/></Field><Field label="Valeur active"><input type="checkbox" checked={refForm.actif} onChange={e=>setRefForm({...refForm,actif:e.target.checked})}/></Field><div className="eng-form-actions"><button type="button" className="eng-secondary" onClick={()=>setRefFormOpen(false)}><Tx value={"Annuler"}/></button><button type="submit" className="eng-primary" disabled={busy}><Save size={15}/> Enregistrer la valeur</button></div></form></section>}
        </div>}
        {tab==="stats"&&<><div className="eng-kpis"><Kpi icon={<Wrench/>} label="Équipements" value={machines.length.toLocaleString("fr-FR")}/><Kpi icon={<AlertTriangle/>} label="Pannes ouvertes" value={openBreakdowns.length.toLocaleString("fr-FR")}/><Kpi icon={<Gauge/>} label="MTBF observé" value={mtbf.toFixed(1)+" h"}/><Kpi icon={<Activity/>} label="MTTR observé" value={mttr.toFixed(1)+" min"}/><Kpi icon={<Clock3/>} label="Disponibilité observée" value={availability.toFixed(1)+" %"}/><Kpi icon={<CalendarDays/>} label="Taux PM réalisées" value={pmCompletionRate.toFixed(1)+" %"}/><Kpi icon={<Boxes/>} label="Coût estimé pièces délivrées" value={money(issuedMaterialCost)}/></div><p className="eng-help"><Tx value={"Disponibilité observée = heures de marche / (heures de marche + heures d'arrêt saisies). La séparation des arrêts planifiés et non planifiés n'est pas encore disponible dans les données actuelles."}/></p><section className="eng-panel"><PanelTitle title={translateEngineeringUi("Répartition des pannes par unité",stockLang)}/><DataTable headers={["Unité","Nombre de pannes","Pannes ouvertes","Downtime cumulé (min)"]} rows={unitBreakdownSummary.map(([unit,v])=>[unit,v.total,v.open,v.downtime.toLocaleString("fr-FR")])}/></section><section className="eng-panel"><PanelTitle title={translateEngineeringUi("Top 10 équipements les plus en panne",stockLang)}/><DataTable headers={["Équipement / Tag","Unité","Nombre de pannes","Pannes ouvertes","Downtime cumulé (min)"]} rows={machineBreakdownSummary.map(([machine,v])=>[machine,v.unit,v.total,v.open,v.downtime.toLocaleString("fr-FR")])}/></section><section className="eng-panel"><PanelTitle title={translateEngineeringUi("Indicateurs de maintenance",stockLang)}/><DataTable headers={["Indicateur","Valeur"]} rows={[["PM programmées",planned.length],["PM réalisées",completed.length],["Taux de réalisation",pmCompletionRate.toFixed(1)+" %"],["Heures planifiées",plannedHours.toFixed(1)+" h"],["Heures de marche",runHours.toFixed(1)+" h"],["Heures d'arrêt",stopHours.toFixed(1)+" h"],["Downtime pannes",totalDowntime.toFixed(1)+" min"],["Pièces délivrées",issuedPartQuantity.toLocaleString("fr-FR")],["Coût estimé des pièces délivrées (prix actuel)",issuedMaterialCost.toLocaleString("fr-DZ",{maximumFractionDigits:0})+" DZD"],["Effectif actif",personnel.filter(x=>x.actif).length]]}/></section></>}
        <footer className="eng-footer"><span><Tx value={"SOPHAL GMAO · Maintenance Engineering"}/></span><span>{translateEngineeringUi(busy?"Traitement…":"Connecté · données protégées par RLS",stockLang)}</span></footer>
      </main>
    </div></div></EngineeringLanguageContext.Provider>;
}

function Field({ label, children, wide = false, language }: { label: string; children: ReactNode; wide?: boolean; language?:EngineeringLanguage }) {
  const contextLang=useContext(EngineeringLanguageContext); const lang=language||contextLang;
  return <label className={"eng-field" + (wide ? " eng-field-wide" : "")}><span>{translateEngineeringUi(label,lang)}</span>{children}</label>;
}
function PanelTitle({ title, meta, action }: { title: string; meta?: string; action?: ReactNode }) {
  const lang=useContext(EngineeringLanguageContext);
  return <div className="eng-panel-title"><div><h2>{translateEngineeringUi(title,lang)}</h2>{meta&&<small>{translateEngineeringUi(meta,lang)}</small>}</div>{action}</div>;
}
function StatusPill({ value }: { value: any }) {
  const lang=useContext(EngineeringLanguageContext);
  const s=translateEngineeringUi(String(value||"—"),lang);
  const cls=/active|actif|réalisée|closed|close|resolved|à l'heure/i.test(s)?"good":/open|planifiée|pending|in progress|retard|inactive/i.test(s)?"warning":"neutral";
  return <span className={"eng-status "+cls}>{s}</span>;
}
function Kpi({ icon, label, value }: { icon: ReactNode; label: string; value: string }) {
  const lang=useContext(EngineeringLanguageContext);
  return <article className="eng-kpi"><span>{icon}</span><small>{translateEngineeringUi(label,lang)}</small><strong>{value}</strong></article>;
}
function DataTable({ headers, rows }: { headers: string[]; rows: any[][] }) {
  const lang=useContext(EngineeringLanguageContext);
  return <div className="eng-table-wrap"><table className="eng-table"><thead><tr>{headers.map(h=><th key={h}>{translateEngineeringUi(h,lang)}</th>)}</tr></thead><tbody>{rows.length?rows.map((r,i)=><tr key={i}>{r.map((v,j)=><td key={j}>{v===null||v===undefined||v===""?"—":v}</td>)}</tr>):<tr><td colSpan={headers.length}>{translateEngineeringUi("Aucune donnée",lang)}</td></tr>}</tbody></table></div>;
}
function Empty({ text }: { text: string }) { const lang=useContext(EngineeringLanguageContext); return <div className="eng-empty-inline"><Package size={20}/>{translateEngineeringUi(text,lang)}</div>; }
