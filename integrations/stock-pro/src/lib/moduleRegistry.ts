export type GmaoLanguage = "fr" | "en" | "ar";

export const ENGINEERING_MODULES = [
  { key: "engDashboard", labels: { fr: "Vue générale GMAO", en: "GMAO overview", ar: "نظرة عامة للصيانة" } },
  { key: "engSettings", labels: { fr: "Référentiels GMAO", en: "GMAO reference data", ar: "مرجعيات الصيانة" } },
  { key: "engPeople", labels: { fr: "Personnel & compétences", en: "Personnel & skills", ar: "الموظفون والكفاءات" } },
  { key: "engBreakdowns", labels: { fr: "Pannes & ordres de travail", en: "Breakdowns & work orders", ar: "الأعطال وأوامر العمل" } },
  { key: "engBreakdownList", labels: { fr: "Historique des interventions", en: "Intervention history", ar: "سجل التدخلات" } },
  { key: "engStats", labels: { fr: "Fiabilité & indicateurs", en: "Reliability & KPIs", ar: "الموثوقية والمؤشرات" } },
  { key: "engPm", labels: { fr: "Maintenance préventive", en: "Preventive maintenance", ar: "الصيانة الوقائية" } },
  { key: "engOperating", labels: { fr: "Temps de fonctionnement", en: "Operating time", ar: "وقت التشغيل" } },
  { key: "engParts", labels: { fr: "Pièces techniques", en: "Technical spare parts", ar: "قطع الغيار التقنية" } },
  { key: "engRequests", labels: { fr: "Demandes de pièces Engineering", en: "Engineering part requests", ar: "طلبات قطع الغيار للهندسة" } },
  { key: "engSop", labels: { fr: "Procédures & SOP", en: "Procedures & SOP", ar: "الإجراءات وتعليمات SOP" } },
] as const;

export const ENGINEERING_MODULE_KEYS = ENGINEERING_MODULES.map((module) => module.key);

export function engineeringModuleLabel(language: GmaoLanguage, key: string): string | undefined {
  const module = ENGINEERING_MODULES.find((item) => item.key === key);
  return module?.labels[language];
}
