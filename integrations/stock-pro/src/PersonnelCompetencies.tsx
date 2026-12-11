import { useCallback, useEffect, useMemo, useState, type FormEvent } from "react";
import { Award, BookOpen, CalendarClock, CheckCircle2, ClipboardList, GraduationCap, Plus, RefreshCw, Users } from "lucide-react";
import { supabase } from "./lib/supabase";
import { fetchAllRows } from "./lib/fetchAllRows";
import "./PersonnelCompetencies.css";

type Lang = "fr" | "en" | "ar";
type Tab = "matrix" | "records" | "catalog";
type Props = { companyId: string; lang: Lang };
const today = () => new Date().toISOString().slice(0, 10);
const tr = (lang: Lang, fr: string, en: string, ar: string) => lang === "ar" ? ar : lang === "en" ? en : fr;
const levelLabel = (lang: Lang, level: number) => ({1:tr(lang,"Débutant","Beginner","مبتدئ"),2:tr(lang,"Élémentaire","Basic","أساسي"),3:tr(lang,"Autonome","Competent","متمكن"),4:tr(lang,"Avancé","Advanced","متقدم"),5:tr(lang,"Expert","Expert","خبير")} as Record<number,string>)[level] || String(level);

export default function PersonnelCompetencies({ companyId, lang }: Props) {
  const [tab, setTab] = useState<Tab>("matrix");
  const [employees, setEmployees] = useState<any[]>([]);
  const [catalog, setCatalog] = useState<any[]>([]);
  const [assessments, setAssessments] = useState<any[]>([]);
  const [records, setRecords] = useState<any[]>([]);
  const [selectedEmployeeId, setSelectedEmployeeId] = useState("");
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const [catalogForm, setCatalogForm] = useState({ code:"", name:"", category:"Maintenance", description:"", target_level:3 });
  const [assessmentForm, setAssessmentForm] = useState({ competency_id:"", level:3, status:"validated", assessed_at:today(), valid_until:"", notes:"" });
  const [recordForm, setRecordForm] = useState({ record_type:"training", title:"", provider:"", reference:"", issue_date:today(), expiry_date:"", result:"", status:"valid", notes:"" });

  const load = useCallback(async () => {
    if (!supabase) { setError("Supabase is not configured."); setLoading(false); return; }
    setLoading(true); setError("");
    const [employeeResult, catalogResult, assessmentResult, recordResult] = await Promise.all([
      fetchAllRows(() => supabase!.from("iam_personnel").select("id,employee_number,last_name,first_name,legacy_service_label,job_title,employment_status").eq("company_id", companyId).order("last_name").order("first_name")),
      fetchAllRows(() => supabase!.from("iam_competency_catalog").select("*").eq("company_id", companyId).order("category").order("name")),
      fetchAllRows(() => supabase!.from("iam_personnel_competency_assessments").select("*").eq("company_id", companyId).order("assessed_at", { ascending:false })),
      fetchAllRows(() => supabase!.from("iam_personnel_development_records").select("*").eq("company_id", companyId).order("issue_date", { ascending:false }))
    ]);
    const failed = [employeeResult,catalogResult,assessmentResult,recordResult].find(x => x.error);
    if (failed?.error) { setError(failed.error.message); setLoading(false); return; }
    const nextEmployees = (employeeResult.data || []).map((x:any)=>({...x,matricule:x.employee_number,nom:x.last_name,prenom:x.first_name,service:x.legacy_service_label,fonction:x.job_title,actif:x.employment_status==="active"}));
    setEmployees(nextEmployees);
    setCatalog(catalogResult.data || []);
    setAssessments(assessmentResult.data || []);
    setRecords(recordResult.data || []);
    setSelectedEmployeeId(current => current && nextEmployees.some((x:any)=>x.id===current) ? current : nextEmployees[0]?.id || "");
    setLoading(false);
  }, [companyId]);

  useEffect(() => { void load(); }, [load]);

  const selectedEmployee = employees.find(x => x.id === selectedEmployeeId);
  const activeCatalog = useMemo(() => catalog.filter(x => x.is_active), [catalog]);
  const employeeAssessments = useMemo(() => assessments.filter(x => x.personnel_id === selectedEmployeeId), [assessments,selectedEmployeeId]);
  const employeeRecords = useMemo(() => records.filter(x => x.personnel_id === selectedEmployeeId), [records,selectedEmployeeId]);
  const expiredRecords = records.filter(x => x.expiry_date && x.expiry_date < today() && x.status !== "revoked").length;
  const validatedAssessments = assessments.filter(x => x.status === "validated").length;

  async function saveCatalog(e: FormEvent) {
    e.preventDefault();
    if (!supabase || !catalogForm.code.trim() || !catalogForm.name.trim()) return;
    setSaving(true); setError(""); setNotice("");
    const { data:userData } = await supabase.auth.getUser();
    const { error } = await supabase.from("employee_competency_catalog").insert({
      company_id:companyId, code:catalogForm.code.trim().toUpperCase(), name:catalogForm.name.trim(),
      category:catalogForm.category.trim() || "General", description:catalogForm.description.trim() || null,
      target_level:catalogForm.target_level, created_by:userData.user?.id || null
    });
    if (error) setError(error.message);
    else { setCatalogForm({code:"",name:"",category:"Maintenance",description:"",target_level:3}); setNotice(tr(lang,"Compétence ajoutée au référentiel.","Competency added to the catalog.","تمت إضافة الكفاءة إلى المرجع.")); await load(); }
    setSaving(false);
  }

  async function saveAssessment(e: FormEvent) {
    e.preventDefault();
    if (!supabase || !selectedEmployeeId || !assessmentForm.competency_id) return;
    setSaving(true); setError(""); setNotice("");
    const { data:userData } = await supabase.auth.getUser();
    const { error } = await supabase.from("iam_personnel_competency_assessments").upsert({
      company_id:companyId, personnel_id:selectedEmployeeId, competency_id:assessmentForm.competency_id,
      level:assessmentForm.level, status:assessmentForm.status, assessed_at:assessmentForm.assessed_at || today(),
      valid_until:assessmentForm.valid_until || null, assessed_by:userData.user?.id || null,
      notes:assessmentForm.notes.trim() || null, updated_at:new Date().toISOString()
    }, { onConflict:"company_id,personnel_id,competency_id" });
    if (error) setError(error.message);
    else { setAssessmentForm({competency_id:"",level:3,status:"validated",assessed_at:today(),valid_until:"",notes:""}); setNotice(tr(lang,"Évaluation enregistrée.","Assessment saved.","تم حفظ التقييم.")); await load(); }
    setSaving(false);
  }

  async function saveRecord(e: FormEvent) {
    e.preventDefault();
    if (!supabase || !selectedEmployeeId || !recordForm.title.trim()) return;
    setSaving(true); setError(""); setNotice("");
    const { data:userData } = await supabase.auth.getUser();
    const { error } = await supabase.from("iam_personnel_development_records").insert({
      company_id:companyId, personnel_id:selectedEmployeeId, record_type:recordForm.record_type,
      title:recordForm.title.trim(), provider:recordForm.provider.trim() || null,
      reference:recordForm.reference.trim() || null, issue_date:recordForm.issue_date || null,
      expiry_date:recordForm.expiry_date || null, result:recordForm.result.trim() || null,
      status:recordForm.status, notes:recordForm.notes.trim() || null, recorded_by:userData.user?.id || null
    });
    if (error) setError(error.message);
    else { setRecordForm({record_type:"training",title:"",provider:"",reference:"",issue_date:today(),expiry_date:"",result:"",status:"valid",notes:""}); setNotice(tr(lang,"Formation ou habilitation enregistrée.","Training or authorization record saved.","تم حفظ سجل التكوين أو التأهيل.")); await load(); }
    setSaving(false);
  }

  async function setCatalogActive(item:any) {
    if (!supabase) return;
    const { error } = await supabase.from("employee_competency_catalog").update({is_active:!item.is_active,updated_at:new Date().toISOString()}).eq("company_id",companyId).eq("id",item.id);
    if (error) setError(error.message); else await load();
  }

  return <section className="pc-workspace">
    <div className="pc-heading">
      <div><span className="pc-eyebrow"><Award size={14}/>{tr(lang,"DÉVELOPPEMENT DES COMPÉTENCES","COMPETENCY DEVELOPMENT","تطوير الكفاءات")}</span><h3>{tr(lang,"Matrice de compétences & habilitations","Competency matrix & authorizations","مصفوفة الكفاءات والتأهيلات")}</h3><p>{tr(lang,"Évaluations, formations, certifications et habilitations rattachées au dossier Personnel de chaque collaborateur.","Assessments, training, certifications and authorizations linked to each employee Personnel record.","التقييمات والتكوينات والشهادات والتأهيلات المرتبطة بالملف المهني لكل موظف.")}</p></div>
      <button type="button" className="secondary-btn" onClick={()=>void load()} disabled={loading||saving}><RefreshCw size={14}/>{tr(lang,"Actualiser","Refresh","تحديث")}</button>
    </div>
    <div className="pc-stats">
      <div><Users size={17}/><b>{employees.length}</b><span>{tr(lang,"Collaborateurs","Employees","الموظفون")}</span></div>
      <div><BookOpen size={17}/><b>{activeCatalog.length}</b><span>{tr(lang,"Compétences actives","Active competencies","الكفاءات النشطة")}</span></div>
      <div><CheckCircle2 size={17}/><b>{validatedAssessments}</b><span>{tr(lang,"Évaluations validées","Validated assessments","التقييمات المصادق عليها")}</span></div>
      <div><CalendarClock size={17}/><b>{expiredRecords}</b><span>{tr(lang,"Éléments expirés","Expired records","السجلات المنتهية")}</span></div>
    </div>
    <div className="pc-toolbar">
      <label>{tr(lang,"Collaborateur","Employee","الموظف")}<select value={selectedEmployeeId} onChange={e=>setSelectedEmployeeId(e.target.value)} disabled={loading}><option value="">{tr(lang,"Sélectionner un collaborateur","Select an employee","اختر موظفاً")}</option>{employees.map(x=><option key={x.id} value={x.id}>{x.matricule} · {x.nom} {x.prenom} — {x.service||""}</option>)}</select></label>
      <div className="pc-tabs">
        <button type="button" className={tab==="matrix"?"active":""} onClick={()=>setTab("matrix")}><Award size={14}/>{tr(lang,"Compétences","Competencies","الكفاءات")}</button>
        <button type="button" className={tab==="records"?"active":""} onClick={()=>setTab("records")}><GraduationCap size={14}/>{tr(lang,"Formations & habilitations","Training & authorizations","التكوين والتأهيلات")}</button>
        <button type="button" className={tab==="catalog"?"active":""} onClick={()=>setTab("catalog")}><ClipboardList size={14}/>{tr(lang,"Référentiel","Catalog","المرجع")}</button>
      </div>
    </div>
    {error&&<p className="pc-message error">{error}</p>}
    {notice&&<p className="pc-message success">{notice}</p>}
    {loading?<p className="pc-empty">{tr(lang,"Chargement des données…","Loading data…","جار تحميل البيانات…")}</p>:!selectedEmployee?<p className="pc-empty">{tr(lang,"Aucun dossier Personnel disponible.","No Personnel record available.","لا يوجد ملف موظف متاح.")}</p>:<>
      {tab==="matrix"&&<div className="pc-content-grid">
        <div className="pc-card"><div className="pc-card-head"><div><h4>{tr(lang,"Évaluations du collaborateur","Employee assessments","تقييمات الموظف")}</h4><p>{selectedEmployee.matricule} · {selectedEmployee.nom} {selectedEmployee.prenom}</p></div><span className="pc-count">{employeeAssessments.length}</span></div>
          {employeeAssessments.length===0?<p className="pc-empty">{tr(lang,"Aucune compétence évaluée pour ce collaborateur.","No competencies assessed for this employee.","لم يتم تقييم أي كفاءة لهذا الموظف.")}</p>:<div className="pc-table-wrap"><table className="pc-table"><thead><tr><th>{tr(lang,"Compétence","Competency","الكفاءة")}</th><th>{tr(lang,"Niveau","Level","المستوى")}</th><th>{tr(lang,"Statut","Status","الحالة")}</th><th>{tr(lang,"Évaluée le","Assessed","تاريخ التقييم")}</th><th>{tr(lang,"Valable jusqu’au","Valid until","صالحة حتى")}</th></tr></thead><tbody>{employeeAssessments.map(row=>{const c=catalog.find(x=>x.id===row.competency_id);return <tr key={row.id}><td><b>{c?.name||tr(lang,"Compétence archivée","Archived competency","كفاءة مؤرشفة")}</b><small>{c?.category||""}</small></td><td><span className="pc-level">{row.level}/5 · {levelLabel(lang,row.level)}</span></td><td><span className={"pc-status "+row.status}>{row.status==="validated"?tr(lang,"Validée","Validated","مصادق عليها"):row.status==="expired"?tr(lang,"Expirée","Expired","منتهية"):tr(lang,"En cours","In progress","قيد الإنجاز")}</span></td><td>{row.assessed_at||"—"}</td><td>{row.valid_until||"—"}</td></tr>})}</tbody></table></div>}
        </div>
        <form className="pc-card pc-form" onSubmit={saveAssessment}><div className="pc-card-head"><div><h4>{tr(lang,"Nouvelle évaluation","New assessment","تقييم جديد")}</h4><p>{tr(lang,"Enregistrer un niveau de maîtrise vérifié.","Record a verified proficiency level.","تسجيل مستوى إتقان تم التحقق منه.")}</p></div></div>
          <label>{tr(lang,"Compétence","Competency","الكفاءة")}<select required value={assessmentForm.competency_id} onChange={e=>setAssessmentForm({...assessmentForm,competency_id:e.target.value})}><option value="">{tr(lang,"Choisir une compétence","Choose a competency","اختر كفاءة")}</option>{activeCatalog.map(x=><option key={x.id} value={x.id}>{x.code} · {x.name}</option>)}</select></label>
          <label>{tr(lang,"Niveau de maîtrise","Proficiency level","مستوى الإتقان")}<div className="pc-level-input"><input type="range" min="1" max="5" value={assessmentForm.level} onChange={e=>setAssessmentForm({...assessmentForm,level:Number(e.target.value)})}/><b>{assessmentForm.level}/5 · {levelLabel(lang,assessmentForm.level)}</b></div></label>
          <div className="pc-form-row"><label>{tr(lang,"Statut","Status","الحالة")}<select value={assessmentForm.status} onChange={e=>setAssessmentForm({...assessmentForm,status:e.target.value})}><option value="validated">{tr(lang,"Validée","Validated","مصادق عليها")}</option><option value="in_progress">{tr(lang,"En cours","In progress","قيد الإنجاز")}</option><option value="expired">{tr(lang,"Expirée","Expired","منتهية")}</option></select></label><label>{tr(lang,"Date d’évaluation","Assessment date","تاريخ التقييم")}<input type="date" value={assessmentForm.assessed_at} onChange={e=>setAssessmentForm({...assessmentForm,assessed_at:e.target.value})}/></label></div>
          <label>{tr(lang,"Valable jusqu’au (optionnel)","Valid until (optional)","صالحة حتى (اختياري)")}<input type="date" value={assessmentForm.valid_until} onChange={e=>setAssessmentForm({...assessmentForm,valid_until:e.target.value})}/></label>
          <label>{tr(lang,"Commentaire / preuve","Comment / evidence","ملاحظة / إثبات")}<textarea rows={2} value={assessmentForm.notes} onChange={e=>setAssessmentForm({...assessmentForm,notes:e.target.value})}/></label>
          <button className="primary-btn" type="submit" disabled={saving||!activeCatalog.length}><Plus size={14}/>{saving?tr(lang,"Enregistrement…","Saving…","جار الحفظ…"):tr(lang,"Enregistrer l’évaluation","Save assessment","حفظ التقييم")}</button>
        </form>
      </div>}
      {tab==="records"&&<div className="pc-content-grid">
        <div className="pc-card"><div className="pc-card-head"><div><h4>{tr(lang,"Historique formations & habilitations","Training & authorization history","سجل التكوين والتأهيلات")}</h4><p>{selectedEmployee.matricule} · {selectedEmployee.nom} {selectedEmployee.prenom}</p></div><span className="pc-count">{employeeRecords.length}</span></div>
          {employeeRecords.length===0?<p className="pc-empty">{tr(lang,"Aucune formation ou habilitation enregistrée.","No training or authorization recorded.","لا يوجد تكوين أو تأهيل مسجل.")}</p>:<div className="pc-record-list">{employeeRecords.map(row=><article key={row.id}><div><b>{row.title}</b><small>{({training:tr(lang,"Formation","Training","تكوين"),authorization:tr(lang,"Habilitation","Authorization","تأهيل"),certification:tr(lang,"Certification","Certification","شهادة")} as Record<string,string>)[row.record_type]} · {row.provider||"—"}</small><small>{row.issue_date||"—"} → {row.expiry_date||tr(lang,"Sans échéance","No expiry","دون انتهاء")}</small></div><span className={"pc-status "+row.status}>{row.status}</span></article>)}</div>}
        </div>
        <form className="pc-card pc-form" onSubmit={saveRecord}><div className="pc-card-head"><div><h4>{tr(lang,"Ajouter une formation ou habilitation","Add training or authorization","إضافة تكوين أو تأهيل")}</h4><p>{tr(lang,"Conserver les références et dates de validité.","Keep references and validity dates.","حفظ المراجع وتواريخ الصلاحية.")}</p></div></div>
          <label>{tr(lang,"Type","Type","النوع")}<select value={recordForm.record_type} onChange={e=>setRecordForm({...recordForm,record_type:e.target.value})}><option value="training">{tr(lang,"Formation","Training","تكوين")}</option><option value="authorization">{tr(lang,"Habilitation","Authorization","تأهيل")}</option><option value="certification">{tr(lang,"Certification","Certification","شهادة")}</option></select></label>
          <label>{tr(lang,"Intitulé","Title","العنوان")}<input required value={recordForm.title} onChange={e=>setRecordForm({...recordForm,title:e.target.value})}/></label>
          <div className="pc-form-row"><label>{tr(lang,"Organisme / fournisseur","Provider","الجهة المانحة")}<input value={recordForm.provider} onChange={e=>setRecordForm({...recordForm,provider:e.target.value})}/></label><label>{tr(lang,"Référence","Reference","المرجع")}<input value={recordForm.reference} onChange={e=>setRecordForm({...recordForm,reference:e.target.value})}/></label></div>
          <div className="pc-form-row"><label>{tr(lang,"Date d’obtention","Issue date","تاريخ الإصدار")}<input type="date" value={recordForm.issue_date} onChange={e=>setRecordForm({...recordForm,issue_date:e.target.value})}/></label><label>{tr(lang,"Date d’expiration","Expiry date","تاريخ الانتهاء")}<input type="date" value={recordForm.expiry_date} onChange={e=>setRecordForm({...recordForm,expiry_date:e.target.value})}/></label></div>
          <div className="pc-form-row"><label>{tr(lang,"Résultat","Result","النتيجة")}<input value={recordForm.result} onChange={e=>setRecordForm({...recordForm,result:e.target.value})}/></label><label>{tr(lang,"Statut","Status","الحالة")}<select value={recordForm.status} onChange={e=>setRecordForm({...recordForm,status:e.target.value})}><option value="valid">{tr(lang,"Valide","Valid","ساري")}</option><option value="planned">{tr(lang,"Planifié","Planned","مخطط")}</option><option value="in_progress">{tr(lang,"En cours","In progress","قيد الإنجاز")}</option><option value="expired">{tr(lang,"Expiré","Expired","منتهي")}</option><option value="revoked">{tr(lang,"Retiré","Revoked","ملغى")}</option></select></label></div>
          <label>{tr(lang,"Notes","Notes","ملاحظات")}<textarea rows={2} value={recordForm.notes} onChange={e=>setRecordForm({...recordForm,notes:e.target.value})}/></label>
          <button className="primary-btn" type="submit" disabled={saving}><Plus size={14}/>{saving?tr(lang,"Enregistrement…","Saving…","جار الحفظ…"):tr(lang,"Ajouter l’élément","Add record","إضافة السجل")}</button>
        </form>
      </div>}
      {tab==="catalog"&&<div className="pc-content-grid">
        <div className="pc-card"><div className="pc-card-head"><div><h4>{tr(lang,"Référentiel des compétences","Competency catalog","مرجع الكفاءات")}</h4><p>{tr(lang,"Définir les compétences et le niveau cible attendu.","Define competencies and target proficiency.","تحديد الكفاءات ومستوى الإتقان المطلوب.")}</p></div><span className="pc-count">{catalog.length}</span></div>
          {catalog.length===0?<p className="pc-empty">{tr(lang,"Le référentiel est vide. Ajoutez la première compétence.","The catalog is empty. Add the first competency.","المرجع فارغ. أضف أول كفاءة.")}</p>:<div className="pc-record-list">{catalog.map(row=><article key={row.id}><div><b>{row.code} · {row.name}</b><small>{row.category} · {tr(lang,"Niveau cible","Target level","المستوى المستهدف")} {row.target_level}/5</small><small>{row.description||""}</small></div><button type="button" className="secondary-btn" onClick={()=>void setCatalogActive(row)}>{row.is_active?tr(lang,"Désactiver","Deactivate","تعطيل"):tr(lang,"Réactiver","Reactivate","إعادة تفعيل")}</button></article>)}</div>}
        </div>
        <form className="pc-card pc-form" onSubmit={saveCatalog}><div className="pc-card-head"><div><h4>{tr(lang,"Nouvelle compétence","New competency","كفاءة جديدة")}</h4><p>{tr(lang,"Le catalogue commence vide : seules les compétences validées par SOPHAL seront ajoutées.","The catalog starts empty: only competencies validated by SOPHAL will be added.","يبدأ المرجع فارغاً؛ تتم إضافة الكفاءات المعتمدة من SOPHAL فقط.")}</p></div></div>
          <div className="pc-form-row"><label>{tr(lang,"Code","Code","الرمز")}<input required value={catalogForm.code} onChange={e=>setCatalogForm({...catalogForm,code:e.target.value})} placeholder="ELEC-001"/></label><label>{tr(lang,"Catégorie","Category","الفئة")}<input value={catalogForm.category} onChange={e=>setCatalogForm({...catalogForm,category:e.target.value})}/></label></div>
          <label>{tr(lang,"Intitulé de la compétence","Competency name","اسم الكفاءة")}<input required value={catalogForm.name} onChange={e=>setCatalogForm({...catalogForm,name:e.target.value})}/></label>
          <label>{tr(lang,"Description","Description","الوصف")}<textarea rows={2} value={catalogForm.description} onChange={e=>setCatalogForm({...catalogForm,description:e.target.value})}/></label>
          <label>{tr(lang,"Niveau cible attendu","Expected target level","مستوى الإتقان المطلوب")}<select value={catalogForm.target_level} onChange={e=>setCatalogForm({...catalogForm,target_level:Number(e.target.value)})}>{[1,2,3,4,5].map(n=><option key={n} value={n}>{n}/5 · {levelLabel(lang,n)}</option>)}</select></label>
          <button className="primary-btn" type="submit" disabled={saving}><Plus size={14}/>{saving?tr(lang,"Enregistrement…","Saving…","جار الحفظ…"):tr(lang,"Ajouter au référentiel","Add to catalog","إضافة إلى المرجع")}</button>
        </form>
      </div>}
    </>}
  </section>;
}
