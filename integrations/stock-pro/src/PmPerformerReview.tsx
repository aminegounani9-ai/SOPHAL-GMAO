import {useCallback,useEffect,useMemo,useState} from "react";
import {AlertCircle,CheckCircle2,RefreshCw,Search,UserCheck} from "lucide-react";
import {supabase} from "./lib/supabase";

type PersonnelOption={id:string;employee_number:string|null;first_name:string;last_name:string;employment_status:"active"|"inactive";hired_on:string|null;departed_on:string|null;contract_start:string|null;contract_end:string|null};
type PendingPm={id:number;technicien:string;unite:string|null;date_debut:string|null;date_prevue:string|null;date_fin:string|null;statut:string|null;machine_tag?:string|null;machine_designation?:string|null};
type Group={alias:string;unit:string;rows:PendingPm[]};
type Props={companyId:string;personnel:PersonnelOption[];canReview:boolean;onNotice:(type:"success"|"error",text:string)=>void};

const dateOnly=(value:string|null|undefined):string|null=>{
 if(!value)return null;
 const iso=value.match(/^(\d{4})-(\d{2})-(\d{2})/);
 if(iso)return iso[0];
 const fr=value.match(/^(\d{2})[\\/.](\d{2})[\\/.](\d{4})/);
 if(fr)return `${fr[3]}-${fr[2]}-${fr[1]}`;
 return null;
};
const pmDate=(r:PendingPm)=>dateOnly(r.date_debut)||dateOnly(r.date_prevue)||dateOnly(r.date_fin);
export default function PmPerformerReview({companyId,personnel,canReview,onNotice}:Props){
 const [rows,setRows]=useState<PendingPm[]>([]);
 const [loading,setLoading]=useState(true);
 const [saving,setSaving]=useState(false);
 const [query,setQuery]=useState("");
 const [selection,setSelection]=useState<Record<string,string>>({});
 const [candidateSearch,setCandidateSearch]=useState<Record<string,string>>({});
 const [reason,setReason]=useState<Record<string,string>>({});
 const [error,setError]=useState("");
 const load=useCallback(async()=>{
  if(!supabase)return;
  setLoading(true);setError("");
  const {data,error}=await supabase.from("pm_realisees").select("id,technicien,unite,date_debut,date_prevue,date_fin,statut,machine_tag,machine_designation").eq("company_id",companyId).is("technician_personnel_id",null).eq("statut","Réalisée").order("id",{ascending:true});
  if(error){setError(error.message);setRows([]);}else setRows((data||[]) as PendingPm[]);
  setLoading(false);
 },[companyId]);
 useEffect(()=>{void load();},[load]);
 const groups=useMemo(()=>{
  const map=new Map<string,PendingPm[]>();
  rows.forEach(r=>{const alias=(r.technicien||"").trim();if(!alias)return;const key=`${alias.toLocaleUpperCase()}||${(r.unite||"").trim().toUpperCase()}`;map.set(key,[...(map.get(key)||[]),r]);});
  return [...map.entries()].map(([key,items])=>({key,alias:items[0].technicien,unit:items[0].unite||"—",rows:items})).sort((a,b)=>b.rows.length-a.rows.length);
 },[rows]);
 const filtered=groups.filter(g=>`${g.alias} ${g.unit}`.toLowerCase().includes(query.toLowerCase()));
 const candidates=(g:Group)=>personnel.filter(p=>{
  const dates=g.rows.map(pmDate);
  const valid=dates.every(d=>d!==null&&(!p.hired_on||d>=p.hired_on)&&(!p.departed_on||d<=p.departed_on)&&(!p.contract_start||d>=p.contract_start)&&(!p.contract_end||d<=p.contract_end));
  return valid;
 }).sort((a,b)=>a.last_name.localeCompare(b.last_name));
 async function confirm(group:Group){
  if(!supabase||!canReview)return;
  const key=`${group.alias.toLocaleUpperCase()}||${group.unit.toUpperCase()}`;
  const person=personnel.find(p=>p.id===selection[key]);
  if(!person){onNotice("error","Sélectionnez un dossier Personnel.");return;}
  const eligible=candidates(group).some(p=>p.id===person.id);
  if(!eligible){onNotice("error","La période d'emploi ou de contrat ne couvre pas toutes les PM de cet alias.");return;}
  const why=reason[key]?.trim();
  if(!why){onNotice("error","Ajoutez le motif ou la source qui justifie cette correspondance.");return;}
  if(!window.confirm(`Confirmer ${group.rows.length} PM de « ${group.alias} » vers ${person.first_name} ${person.last_name} (matricule ${person.employee_number||"—"}) ?`))return;
  setSaving(true);
  try{
   const {data,error}=await supabase.rpc("iam_confirm_pm_performer_alias",{p_company_id:companyId,p_alias:group.alias,p_unit:group.unit==="—"?"":group.unit,p_personnel_id:person.id,p_reason:why});
   if(error)throw error;
   const updatedCount=Number(data?.updated_count||0);
   if(!updatedCount)throw new Error("La base de données n'a confirmé aucune PM.");
   onNotice("success",`${updatedCount} PM liées à ${person.first_name} ${person.last_name} et consignées dans l'historique.`);
   setSelection(x=>({...x,[key]:""}));setReason(x=>({...x,[key]:""}));
   await load();
  }catch(e:any){onNotice("error",e.message||"Échec de la validation.");}finally{setSaving(false);}
 }
 return <section className="iam-section">
  <div className="iam-toolbar"><div><h3>Validation des réalisateurs PM</h3><p>Correspondance manuelle des alias historiques. Aucune attribution automatique.</p></div><button className="iam-refresh" onClick={()=>void load()} disabled={loading}><RefreshCw size={15}/>Actualiser</button></div>
  <div className="iam-stat-grid"><article className="iam-stat"><div><span>PM en attente</span><strong>{rows.length}</strong></div><AlertCircle size={20}/></article><article className="iam-stat"><div><span>Alias / unité</span><strong>{groups.length}</strong></div><UserCheck size={20}/></article><article className="iam-stat"><div><span>Personnel disponible</span><strong>{personnel.length}</strong></div><CheckCircle2 size={20}/></article></div>
  <div className="iam-search"><Search size={16}/><input value={query} onChange={e=>setQuery(e.target.value)} placeholder="Rechercher un alias ou une unité..."/></div>
  {error&&<div className="iam-error"><AlertCircle size={15}/>{error}</div>}
  {!canReview&&<div className="iam-warning">Vous disposez d'un accès en lecture seule. Une permission Personnel / Modifier est nécessaire pour valider les correspondances.</div>}
  {loading?<div className="iam-loading"><RefreshCw className="spin" size={18}/>Chargement des PM en attente...</div>:<div className="iam-table-wrap"><table><thead><tr><th>Alias</th><th>Unité</th><th>PM</th><th>Période observée</th><th>Dossier Personnel candidat</th><th>Motif / source</th><th>Action</th></tr></thead><tbody>
   {filtered.map(g=>{const key=`${g.alias.toLocaleUpperCase()}||${g.unit.toUpperCase()}`;const dates=g.rows.map(pmDate).filter(Boolean).sort();const options=candidates(g);const visibleOptions=options.filter(p=>[p.employee_number,p.first_name,p.last_name].join(" ").toLowerCase().includes((candidateSearch[key]||"").toLowerCase()));return <tr key={key}><td><strong>{g.alias}</strong></td><td>{g.unit}</td><td>{g.rows.length}<details><summary>Voir les PM</summary><ul>{g.rows.map(pm=><li key={pm.id}>PM #{pm.id} · {pm.machine_tag||pm.machine_designation||"Machine non renseignée"} · {pmDate(pm)||"Date inconnue"}</li>)}</ul></details></td><td>{dates.length?dates[0]+" → "+dates[dates.length-1]:"Date non interprétable"}</td><td><input value={candidateSearch[key]||""} disabled={!canReview||saving} onChange={e=>setCandidateSearch(x=>({...x,[key]:e.target.value}))} placeholder="Filtrer matricule / nom..."/><select value={selection[key]||""} disabled={!canReview||saving} onChange={e=>setSelection(x=>({...x,[key]:e.target.value}))}><option value="">Choisir matricule / nom...</option>{visibleOptions.map(p=><option key={p.id} value={p.id}>{p.employee_number||"Sans matricule"} · {p.first_name} {p.last_name} · {p.employment_status}</option>)}</select>{options.length===0&&<small>Aucun dossier ne couvre toute la période.</small>}</td><td><input value={reason[key]||""} disabled={!canReview||saving} onChange={e=>setReason(x=>({...x,[key]:e.target.value}))} placeholder="Source de confirmation..."/></td><td><button className="iam-primary" disabled={!canReview||saving||!selection[key]||!reason[key]?.trim()} onClick={()=>void confirm(g)}>Valider {g.rows.length}</button></td></tr>})}
   {!filtered.length&&<tr><td colSpan={7}>Aucun alias en attente correspondant à la recherche.</td></tr>}
  </tbody></table></div>}
  <p className="iam-help-text">Contrôle appliqué : seules les PM au statut « Réalisée » sont proposées. Les dates de toutes les PM doivent être comprises dans les dates d'emploi et, si renseignées, dans les dates du contrat. La validation est atomique et historisée ; aucun compte Auth ni statut d'emploi n'est activé ou modifié.</p>
 </section>;
}
