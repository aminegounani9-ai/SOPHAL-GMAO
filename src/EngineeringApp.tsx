import { useCallback, useEffect, useMemo, useState } from "react";
import type { FormEvent, ReactNode } from "react";
import { Activity, AlertTriangle, ArrowLeft, Boxes, CalendarDays, CheckCircle2, Clock3, Gauge, LogIn, Plus, RefreshCw, ShieldCheck, Wrench } from "lucide-react";
import { supabase } from "../integrations/stock-pro/src/lib/supabase";
import "./engineering.css";

type Tab = "dashboard" | "equipment" | "people" | "breakdowns" | "breakdownList" | "pm" | "operating" | "parts" | "requests" | "sop" | "stats";
type Row = Record<string, any>;
const tabs: { id: Tab; label: string }[] = [
  { id: "dashboard", label: "Vue générale" }, { id: "people", label: "Effectif" },
  { id: "breakdowns", label: "Saisie panne / WO" }, { id: "breakdownList", label: "Liste des pannes" }, { id: "pm", label: "Maintenance préventive" },
  { id: "operating", label: "Operating Time" }, { id: "parts", label: "Catalogue pièces" },
  { id: "requests", label: "Demandes magasin" }, { id: "sop", label: "SOP" }, { id: "stats", label: "Statistiques & fiabilité" }
];
const today = () => new Date().toISOString().slice(0, 10);
const stamp = () => new Date().toISOString().replace("T", " ").slice(0, 19);
const uid = () => globalThis.crypto?.randomUUID?.() ?? `gmao-${Date.now()}-${Math.random().toString(36).slice(2)}`;

export default function EngineeringApp({ companyId, theme = "light", onBack, embedded = false, initialTab = "dashboard", sharedUser, brandPrimary, brandAccent }: { companyId: string; theme?: "dark" | "light"; onBack?: () => void; embedded?: boolean; initialTab?: Tab; sharedUser?: any; brandPrimary?: string; brandAccent?: string }) {
  const COMPANY_ID = companyId;
  const db = supabase;
  const [user, setUser] = useState<any>(null);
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
  const [requests, setRequests] = useState<Row[]>([]);
  const [links, setLinks] = useState<Row[]>([]);
  const [sops, setSops] = useState<Row[]>([]);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const [search, setSearch] = useState("");
  const [woForm, setWoForm] = useState({ machine: "", date: today(), problem: "", unit: "" });
  const [pmForm, setPmForm] = useState({ machine_tag: "", frequence: "Mensuelle", date_prevue: today(), tolerance_jours: "7" });
  const [timeForm, setTimeForm] = useState({ machine: "", date_jour: today(), heures_planifiees: "24", heures_marche: "0", heures_arret: "0" });
  const [completeForm, setCompleteForm] = useState({ pmId: "", technicien: "", date_debut: today(), date_fin: today(), downtime: "0" });
  const [linkForm, setLinkForm] = useState({ panne_id: "", request_id: "" });
  const [requestForm, setRequestForm] = useState({ panne_id: "", product_id: "", quantity: "1", priority: "normal", required_date: today(), justification: "" });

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
      if (!membership?.is_active) {
        setError("Compte authentifié, mais aucun accès à SOPHAL SPA n'est encore attribué. Le compte doit être réinvité et associé à l'entreprise.");
        setBusy(false);
        return;
      }
      const queries = await Promise.all([
        db.from("org_equipment").select("id,engineering_legacy_id,equipment_tag,name,manufacturer,model,serial_number,source_unit,source_site,engineering_department,unit_id,site_id,service_id,department_id,is_active,status").eq("company_id", COMPANY_ID).order("equipment_tag"),
        db.from("effectif").select("id,matricule,nom,prenom,service,fonction,role,actif,username,email,telephone,site,type_contrat,date_recrutement,date_depart").eq("company_id", COMPANY_ID).order("nom").limit(1000),
        db.from("pannes").select("*").eq("company_id", COMPANY_ID).order("id", { ascending: false }).limit(500),
        db.from("pm_programmees").select("*").eq("company_id", COMPANY_ID).order("date_prevue").limit(1000),
        db.from("pm_realisees").select("*").eq("company_id", COMPANY_ID).order("id", { ascending: false }).limit(1000),
        db.from("operating_time").select("*").eq("company_id", COMPANY_ID).order("date_jour", { ascending: false }).limit(1000),
        db.from("products").select("id,sku,name,unit,purchase_price,min_stock").eq("company_id", COMPANY_ID).order("sku"),
        db.from("spare_part_requests").select("id,request_number,status,created_at,equipment_id,unit_id").eq("company_id", COMPANY_ID).order("created_at", { ascending: false }).limit(200),
        db.from("engineering_stock_work_order_links").select("id,panne_id,spare_part_request_id,created_at").eq("company_id", COMPANY_ID),
        db.from("sop").select("*").eq("company_id", COMPANY_ID).order("code"),
        db.from("org_units").select("id,code,name,site_id").eq("company_id", COMPANY_ID).eq("is_active", true).limit(1000),
        db.from("org_sites").select("id,code,name").eq("company_id", COMPANY_ID).eq("is_active", true).limit(300)
      ]);
      const bad = queries.find(q => q.error);
      if (bad?.error) throw bad.error;
      const unitNames = new Map((queries[10].data ?? []).map((unit: any) => [unit.id, [unit.code, unit.name].filter(Boolean).join(" · ")]));
      const siteNames = new Map((queries[11].data ?? []).map((site: any) => [site.id, [site.code, site.name].filter(Boolean).join(" · ")]));
      setMachines((queries[0].data ?? []).map((equipment: any) => ({
        id: equipment.engineering_legacy_id ?? equipment.id,
        org_equipment_id: equipment.id,
        tag: equipment.equipment_tag,
        designation: equipment.name,
        unite: equipment.source_unit || unitNames.get(equipment.unit_id) || "",
        site: equipment.source_site || siteNames.get(equipment.site_id) || "",
        marque: equipment.manufacturer,
        modele: equipment.model,
        numero_serie: equipment.serial_number,
        unit_id: equipment.unit_id,
        site_id: equipment.site_id,
        service_id: equipment.service_id,
        department_id: equipment.department_id,
        status: equipment.status,
        actif: equipment.is_active
      }))); setPersonnel(queries[1].data ?? []); setBreakdowns(queries[2].data ?? []);
      setPlanned(queries[3].data ?? []); setCompleted(queries[4].data ?? []);
      setOperating(queries[5].data ?? []); setParts(queries[6].data ?? []);
      setRequests(queries[7].data ?? []); setLinks(queries[8].data ?? []); setSops(queries[9].data ?? []);
    } catch (e: any) { setError(e?.message ?? "Erreur de chargement des données."); }
    finally { setBusy(false); }
  }, [db, user]);

  useEffect(() => { void load(); }, [load]);

  const machineByTag = useMemo(() => new Map(machines.map(m => [m.tag, m])), [machines]);
  const openBreakdowns = breakdowns.filter(x => !["Closed", "Clôturée", "Terminé", "Resolved"].includes(String(x.statut)));
  const runHours = operating.reduce((s, x) => s + Number(x.heures_marche || 0), 0);
  const stopHours = operating.reduce((s, x) => s + Number(x.heures_arret || 0), 0);
  const totalDowntime = breakdowns.reduce((s, x) => s + Number(x.downtime || 0), 0);
  const mttr = breakdowns.length ? totalDowntime / breakdowns.length : 0;
  const mtbf = breakdowns.length ? runHours / breakdowns.length : 0;
  const availability = runHours + stopHours > 0 ? runHours / (runHours + stopHours) * 100 : 0;
  const filteredBreakdowns = breakdowns.filter(x => [x.wo,x.machine,x.probleme,x.unite,x.statut].some(v => String(v ?? "").toLowerCase().includes(search.toLowerCase())));
  const filteredPM = planned.filter(x => [x.machine_tag,x.machine_designation,x.unite,x.frequence,x.statut].some(v => String(v ?? "").toLowerCase().includes(search.toLowerCase())));
  const unitBreakdownSummary = useMemo(() => {
    const grouped = new Map<string, { total: number; open: number; downtime: number }>();
    breakdowns.forEach(row => {
      const key = String(row.unite || "Non affectée");
      const value = grouped.get(key) || { total: 0, open: 0, downtime: 0 };
      value.total += 1;
      if (!["closed", "clôturée", "cloturee", "terminé", "termine", "resolved", "done"].includes(String(row.statut || "").toLowerCase())) value.open += 1;
      value.downtime += Number(row.downtime || 0);
      grouped.set(key, value);
    });
    return [...grouped.entries()].sort((a,b) => b[1].total-a[1].total);
  }, [breakdowns]);
  const completedPMCount = completed.length;
  const pmCompletionRate = planned.length ? completedPMCount / (planned.length + completedPMCount) * 100 : 0;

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

  async function createBreakdown(e: FormEvent) {
    e.preventDefault(); if (!db) return;
    const machine = machineByTag.get(woForm.machine);
    if (!machine || !woForm.problem.trim()) return;
    setBusy(true); setError(""); setNotice("");
    const wo = `WO-${today().replaceAll("-", "")}-${Date.now().toString().slice(-6)}`;
    const { error } = await db.from("pannes").insert({
      company_id: COMPANY_ID, uuid: uid(), wo, equipment_id: machine.org_equipment_id, date_panne: woForm.date, heure_panne: new Date().toTimeString().slice(0,5),
      unite: woForm.unit || machine.unite || "", machine: machine.tag, probleme: woForm.problem.trim(),
      statut: "Open", downtime: 0, date_creation: stamp(), source: "sophal-gmao"
    });
    if (error) setError(error.message);
    else { setNotice(`Ordre de travail ${wo} créé.`); setWoForm({ machine: "", date: today(), problem: "", unit: "" }); await load(); }
    setBusy(false);
  }

  async function createPM(e: FormEvent) {
    e.preventDefault(); if (!db) return;
    const machine = machineByTag.get(pmForm.machine_tag); if (!machine) return;
    setBusy(true); setError(""); setNotice("");
    const { error } = await db.from("pm_programmees").insert({
      company_id: COMPANY_ID, uuid: uid(), equipment_id: machine.org_equipment_id, machine_tag: machine.tag, machine_designation: machine.designation,
      unite: machine.unite || "", frequence: pmForm.frequence, tolerance_jours: Number(pmForm.tolerance_jours),
      date_prevue: pmForm.date_prevue, statut: "Planifiée", date_creation: stamp(), source: "sophal-gmao"
    });
    if (error) setError(error.message);
    else { setNotice("Maintenance préventive planifiée."); setPmForm({ machine_tag: "", frequence: "Mensuelle", date_prevue: today(), tolerance_jours: "7" }); await load(); }
    setBusy(false);
  }

  async function completePM(e: FormEvent) {
    e.preventDefault(); if (!db || !completeForm.pmId) return;
    setBusy(true); setError(""); setNotice("");
    const { error } = await db.rpc("complete_engineering_pm", {
      p_pm_id: Number(completeForm.pmId), p_technicien: completeForm.technicien.trim() || user?.email || "Technicien",
      p_date_debut: completeForm.date_debut, p_date_fin: completeForm.date_fin, p_downtime: Number(completeForm.downtime || 0), p_commentaire: null
    });
    if (error) setError(error.message);
    else { setNotice("Exécution PM enregistrée et planning actualisé."); setCompleteForm({ pmId: "", technicien: "", date_debut: today(), date_fin: today(), downtime: "0" }); await load(); }
    setBusy(false);
  }

  async function createOperatingTime(e: FormEvent) {
    e.preventDefault(); if (!db) return;
    const machine = machineByTag.get(timeForm.machine); if (!machine) return;
    setBusy(true); setError(""); setNotice("");
    const { error } = await db.from("operating_time").upsert({
      company_id: COMPANY_ID, uuid: uid(), equipment_id: machine.org_equipment_id, machine: machine.tag, date_jour: timeForm.date_jour,
      heures_planifiees: Number(timeForm.heures_planifiees), heures_marche: Number(timeForm.heures_marche),
      heures_arret: Number(timeForm.heures_arret), date_creation: stamp(), source: "sophal-gmao"
    }, { onConflict: "machine,date_jour" });
    if (error) setError(error.message);
    else { setNotice("Temps de fonctionnement enregistré."); await load(); }
    setBusy(false);
  }

  async function createRequestFromWO(e: FormEvent) {
    e.preventDefault();
    if (!db || !user || !requestForm.panne_id || !requestForm.product_id || Number(requestForm.quantity) <= 0) return;
    setBusy(true); setError(""); setNotice("");
    try {
      const panne = breakdowns.find(x => String(x.id) === requestForm.panne_id);
      const product = parts.find(x => x.id === requestForm.product_id);
      const machine = machines.find(x => x.org_equipment_id === panne?.equipment_id) || machines.find(x => x.tag === panne?.machine);
      if (!panne || !product || !machine) throw new Error("Sélectionnez un WO et une pièce valides.");
      const { data: equipment, error: equipmentError } = await db.from("org_equipment")
        .select("id,site_id,unit_id,service_id,department_id,equipment_tag,engineering_department")
        .eq("company_id", COMPANY_ID)
        .eq("id", machine.org_equipment_id)
        .maybeSingle();
      if (equipmentError) throw equipmentError;
      if (!equipment?.id || !equipment.unit_id) throw new Error("Cet équipement n'est pas encore rattaché à une unité dans le référentiel commun. Le rattachement doit être corrigé avant de créer une demande magasin.");
      const requestNumber = "ENG-" + new Date().toISOString().slice(0,10).replaceAll("-","") + "-" + Math.random().toString(36).slice(2,7).toUpperCase();
      const { data: requestId, error: requestError } = await db.rpc("create_spare_part_issue_request", {
        p_company_id: COMPANY_ID,
        p_request_number: requestNumber,
        p_lines: [{ product_id: product.id, quantity: Number(requestForm.quantity), notes: requestForm.justification.trim() || null }],
        p_requested_for: user.user_metadata?.full_name || user.email || "Utilisateur",
        p_department: equipment.engineering_department || panne.unite || null,
        p_work_order_reference: panne.wo,
        p_equipment_tag: equipment.equipment_tag || panne.machine,
        p_priority: requestForm.priority,
        p_required_date: requestForm.required_date || null,
        p_justification: requestForm.justification.trim() || ("Demande de pièce pour le WO " + panne.wo),
        p_site_id: equipment.site_id,
        p_unit_id: equipment.unit_id,
        p_service_id: equipment.service_id,
        p_department_id: equipment.department_id,
        p_equipment_id: equipment.id,
        p_requested_for_user_id: user.id
      });
      if (requestError) throw requestError;
      const { error: linkError } = await db.from("engineering_stock_work_order_links").insert({
        company_id: COMPANY_ID, panne_id: panne.id, spare_part_request_id: requestId, created_by: user.id
      });
      if (linkError) throw new Error("Demande " + requestNumber + " créée dans le magasin, mais le lien WO n'a pas été enregistré : " + linkError.message);
      setNotice("Demande " + requestNumber + " créée depuis le WO et transmise au module Magasin.");
      setRequestForm({ panne_id: "", product_id: "", quantity: "1", priority: "normal", required_date: today(), justification: "" });
      await load();
    } catch (e: any) { setError(e?.message || "Impossible de créer la demande magasin."); }
    finally { setBusy(false); }
  }

  async function linkRequest(e: FormEvent) {
    e.preventDefault(); if (!db || !linkForm.panne_id || !linkForm.request_id) return;
    setBusy(true); setError(""); setNotice("");
    const { error } = await db.from("engineering_stock_work_order_links").insert({
      company_id: COMPANY_ID, panne_id: Number(linkForm.panne_id), spare_part_request_id: linkForm.request_id, created_by: user?.id
    });
    if (error) setError(error.message);
    else { setNotice("Demande magasin liée à l'ordre de travail."); setLinkForm({ panne_id: "", request_id: "" }); await load(); }
    setBusy(false);
  }

  if (!db) return <div className={`engineering-app theme-${theme}`}><div className="eng-empty">Configuration Supabase manquante.</div></div>;
  if (!authReady) return <div className={`engineering-app theme-${theme}`}><div className="eng-empty">Vérification de la session…</div></div>;
  if (recoveryMode && user) return <div className={`engineering-app theme-${theme}`}>
    <header className="eng-top"><span>SOPHAL GMAO · SÉCURITÉ DU COMPTE</span></header>
    <div className="eng-login"><div className="eng-login-icon"><ShieldCheck/></div><h1>Nouveau mot de passe</h1><p>Choisissez un mot de passe sécurisé de 8 caractères minimum.</p>
      <form onSubmit={saveRecoveredPassword}><label>Nouveau mot de passe<input type="password" required minLength={8} autoComplete="new-password" value={newPassword} onChange={e=>setNewPassword(e.target.value)}/></label>{authError&&<p className="eng-error">{authError}</p>}<button className="eng-primary" disabled={busy}>Enregistrer le mot de passe</button></form>
      <small>Réinitialisation sécurisée via Supabase Auth.</small>
    </div>
  </div>;
  if (!user) return <div className={`engineering-app theme-${theme}`}>
    <header className="eng-top"><button onClick={onBack}><ArrowLeft size={16}/> SOPHAL GMAO</button><span>MAINTENANCE ENGINEERING</span></header>
    <div className="eng-login"><div className="eng-login-icon"><Wrench/></div><h1>Maintenance Engineering</h1><p>Connexion sécurisée à l'espace SOPHAL GMAO partagé avec Gestion Stock Pro.</p>
      <form onSubmit={signIn}><label>Adresse e-mail<input type="email" required value={email} onChange={e=>setEmail(e.target.value)} /></label><label>Mot de passe<input type="password" required value={password} onChange={e=>setPassword(e.target.value)} /></label><button type="button" className="eng-link" onClick={()=>void sendPasswordRecovery()} disabled={busy}>Mot de passe oublié ?</button>{authError&&<p className="eng-error">{authError}</p>}<button className="eng-primary" disabled={busy}><LogIn size={16}/> Se connecter</button></form>
      <small>Les comptes utilisateurs doivent être réinvités sur la nouvelle base centrale. Aucun ancien mot de passe n'a été transféré.</small>
    </div>
  </div>;

  return <div className={`engineering-app theme-${theme} ${embedded ? "eng-embedded" : ""}`} style={{ "--eng-accent": brandPrimary || "#315f8a", "--eng-green": brandAccent || "#16836f" } as any}>
    {!embedded&&<header className="eng-top"><button onClick={onBack}><ArrowLeft size={16}/> SOPHAL GMAO</button><span>MAINTENANCE ENGINEERING · DONNÉES CENTRALISÉES</span><div><span>{user.email}</span><button onClick={signOut}>Déconnexion</button></div></header>}
    <div className="eng-layout">
      <aside className="eng-nav"><div className="eng-brand"><Wrench/><div><strong>Engineering</strong><small>Maintenance & Reliability</small></div></div>
        {tabs.map(t=><button key={t.id} className={tab===t.id?"active":""} onClick={()=>setTab(t.id)}>{t.label}</button>)}
        <div className="eng-nav-bottom"><ShieldCheck size={15}/> Accès protégé par RLS</div>
      </aside>
      <main className="eng-main">
        <div className="eng-heading"><div><span className="eng-kicker">SOPHAL GMAO / ENGINEERING</span><h1>{tabs.find(t=>t.id===tab)?.label}</h1><p>Base centrale · Données migrées · Mise à jour en temps réel</p></div><div className="eng-actions"><input placeholder="Rechercher…" value={search} onChange={e=>setSearch(e.target.value)}/><button onClick={()=>void load()} disabled={busy}><RefreshCw size={15}/> Actualiser</button></div></div>
        {error&&<div className="eng-alert error"><AlertTriangle size={16}/>{error}</div>}{notice&&<div className="eng-alert success"><CheckCircle2 size={16}/>{notice}</div>}
        {tab==="people"&&<section className="eng-panel"><h2>Registre du personnel Engineering <span>{personnel.length} personnes · {personnel.filter(x=>x.actif).length} actives</span></h2><p className="eng-help">Les fiches du personnel Engineering importées sont conservées ici. Le rattachement de chaque fiche à un compte de connexion SOPHAL GMAO est une opération distincte : aucun accès n’est attribué automatiquement sur la seule base d’un nom ou d’une adresse e-mail.</p><DataTable headers={["Matricule","Nom","Prénom","Fonction","Service","Rôle source","Nom utilisateur","E-mail","Téléphone","Site","Statut"]} rows={personnel.filter(x=>[x.matricule,x.nom,x.prenom,x.fonction,x.service,x.role,x.username,x.email,x.site].some(v=>String(v??"").toLowerCase().includes(search.toLowerCase()))).map(x=>[x.matricule,x.nom,x.prenom,x.fonction,x.service,x.role,x.username,x.email,x.telephone,x.site,x.actif?"Actif":"Inactif"])}/></section>}
        {tab==="dashboard"&&<><div className="eng-kpis">
          <Kpi icon={<Wrench/>} label="Équipements" value={machines.length.toLocaleString("fr-FR")}/>
          <Kpi icon={<AlertTriangle/>} label="Pannes ouvertes" value={openBreakdowns.length.toLocaleString("fr-FR")}/>
          <Kpi icon={<CalendarDays/>} label="PM programmées" value={planned.length.toLocaleString("fr-FR")}/>
          <Kpi icon={<CheckCircle2/>} label="PM réalisées" value={completed.length.toLocaleString("fr-FR")}/>
          <Kpi icon={<Gauge/>} label="MTBF calculé" value={`${mtbf.toFixed(1)} h`}/>
          <Kpi icon={<Activity/>} label="MTTR (données source)" value={`${mttr.toFixed(1)} min`}/>
          <Kpi icon={<Clock3/>} label="Disponibilité observée" value={`${availability.toFixed(1)} %`}/>
          <Kpi icon={<Clock3/>} label="Heures de marche" value={`${runHours.toFixed(1)} h`}/>
        </div><div className="eng-columns"><section className="eng-panel"><h2>Dernières pannes</h2><DataTable headers={["WO","Équipement","Unité","Statut"]} rows={breakdowns.slice(0,8).map(x=>[x.wo,x.machine,x.unite,x.statut])}/></section><section className="eng-panel"><h2>Prochaines PM</h2><DataTable headers={["Équipement","Fréquence","Échéance","Statut"]} rows={planned.slice(0,8).map(x=>[x.machine_tag,x.frequence,x.date_prevue,x.statut])}/></section></div></>}
        {tab==="breakdowns"&&<><section className="eng-panel"><h2>Nouvel ordre de travail</h2><form className="eng-form" onSubmit={createBreakdown}><label>Équipement<select required value={woForm.machine} onChange={e=>{const m=machineByTag.get(e.target.value);setWoForm(v=>({...v,machine:e.target.value,unit:m?.unite||""}));}}><option value="">Choisir un équipement</option>{machines.map(m=><option key={m.id} value={m.tag}>{m.tag} — {m.designation}</option>)}</select></label><label>Date<input type="date" value={woForm.date} onChange={e=>setWoForm(v=>({...v,date:e.target.value}))}/></label><label>Unité<input value={woForm.unit} onChange={e=>setWoForm(v=>({...v,unit:e.target.value}))}/></label><label className="wide">Description de la panne<input required value={woForm.problem} onChange={e=>setWoForm(v=>({...v,problem:e.target.value}))}/></label><button className="eng-primary" disabled={busy}><Plus size={15}/> Créer le WO</button></form></section><section className="eng-panel"><h2>Historique des pannes <span>{filteredBreakdowns.length} lignes</span></h2><DataTable headers={["WO","Date","Tag","Unité","Problème","Downtime","Statut"]} rows={filteredBreakdowns.slice(0,300).map(x=>[x.wo,x.date_panne,x.machine,x.unite,x.probleme,x.downtime,x.statut])}/></section></>}
        {tab==="breakdownList"&&<section className="eng-panel"><h2>Historique des pannes & ordres de travail <span>{filteredBreakdowns.length} lignes</span></h2><DataTable headers={["WO","Date","Tag","Unité","Problème","Technicien","Downtime (min)","Statut"]} rows={filteredBreakdowns.slice(0,500).map(x=>[x.wo,x.date_panne,x.machine,x.unite,x.probleme,x.technicien,x.downtime,x.statut])}/></section>}
        {tab==="stats"&&<><div className="eng-kpis">
          <Kpi icon={<Wrench/>} label="Équipements" value={machines.length.toLocaleString("fr-FR")}/>
          <Kpi icon={<AlertTriangle/>} label="Pannes ouvertes" value={openBreakdowns.length.toLocaleString("fr-FR")}/>
          <Kpi icon={<Gauge/>} label="MTBF observé" value={mtbf.toFixed(1)+" h"}/>
          <Kpi icon={<Activity/>} label="MTTR observé" value={mttr.toFixed(1)+" min"}/>
          <Kpi icon={<Clock3/>} label="Disponibilité observée" value={availability.toFixed(1)+" %"}/>
          <Kpi icon={<CalendarDays/>} label="Taux PM réalisées" value={pmCompletionRate.toFixed(1)+" %"}/>
        </div><section className="eng-panel"><h2>Répartition des pannes par unité</h2><DataTable headers={["Unité","Nombre de pannes","Pannes ouvertes","Downtime cumulé (min)"]} rows={unitBreakdownSummary.map(([unit,v])=>[unit,v.total,v.open,v.downtime.toLocaleString("fr-FR")])}/></section><section className="eng-panel"><h2>Suivi du préventif</h2><DataTable headers={["Indicateur","Valeur"]} rows={[["PM programmées",planned.length],["PM réalisées",completedPMCount],["Taux de réalisation",pmCompletionRate.toFixed(1)+" %"],["Heures de marche",runHours.toFixed(1)+" h"],["Heures d'arrêt",stopHours.toFixed(1)+" h"],["Downtime pannes",totalDowntime.toFixed(1)+" min"]]}/></section></>}
        {tab==="pm"&&<><section className="eng-panel"><h2>Planifier une maintenance préventive</h2><form className="eng-form" onSubmit={createPM}><label>Équipement<select required value={pmForm.machine_tag} onChange={e=>setPmForm(v=>({...v,machine_tag:e.target.value}))}><option value="">Choisir un équipement</option>{machines.map(m=><option key={m.id} value={m.tag}>{m.tag} — {m.designation}</option>)}</select></label><label>Fréquence<select value={pmForm.frequence} onChange={e=>setPmForm(v=>({...v,frequence:e.target.value}))}>{["Quotidienne","Hebdomadaire","Mensuelle","Trimestrielle","Semestrielle","Annuelle"].map(x=><option key={x}>{x}</option>)}</select></label><label>Date prévue<input type="date" value={pmForm.date_prevue} onChange={e=>setPmForm(v=>({...v,date_prevue:e.target.value}))}/></label><label>Tolérance (jours)<input type="number" min="0" value={pmForm.tolerance_jours} onChange={e=>setPmForm(v=>({...v,tolerance_jours:e.target.value}))}/></label><button className="eng-primary" disabled={busy}><Plus size={15}/> Planifier PM</button></form></section><section className="eng-panel"><h2>Enregistrer une exécution PM</h2><form className="eng-form" onSubmit={completePM}><label>PM à exécuter<select required value={completeForm.pmId} onChange={e=>setCompleteForm(v=>({...v,pmId:e.target.value}))}><option value="">Sélectionner une PM planifiée</option>{planned.filter(x=>!["Réalisée","Annulée"].includes(x.statut)).map(x=><option key={x.id} value={x.id}>{x.machine_tag} · {x.frequence} · {x.date_prevue}</option>)}</select></label><label>Technicien<input value={completeForm.technicien} onChange={e=>setCompleteForm(v=>({...v,technicien:e.target.value}))} placeholder={user.email}/></label><label>Date début<input type="date" value={completeForm.date_debut} onChange={e=>setCompleteForm(v=>({...v,date_debut:e.target.value}))}/></label><label>Date fin<input type="date" value={completeForm.date_fin} onChange={e=>setCompleteForm(v=>({...v,date_fin:e.target.value}))}/></label><label>Downtime (min)<input type="number" min="0" value={completeForm.downtime} onChange={e=>setCompleteForm(v=>({...v,downtime:e.target.value}))}/></label><button className="eng-primary" disabled={busy}><CheckCircle2 size={15}/> Valider l'exécution</button></form></section><section className="eng-panel"><h2>Planning PM <span>{filteredPM.length} lignes</span></h2><DataTable headers={["Tag","Équipement","Unité","Fréquence","Date prévue","Tolérance","Statut"]} rows={filteredPM.slice(0,300).map(x=>[x.machine_tag,x.machine_designation,x.unite,x.frequence,x.date_prevue,x.tolerance_jours,x.statut])}/></section></>}
        {tab==="operating"&&<><section className="eng-panel"><h2>Saisie Operating Time</h2><form className="eng-form" onSubmit={createOperatingTime}><label>Équipement<select required value={timeForm.machine} onChange={e=>setTimeForm(v=>({...v,machine:e.target.value}))}><option value="">Choisir un équipement</option>{machines.map(m=><option key={m.id} value={m.tag}>{m.tag} — {m.designation}</option>)}</select></label><label>Date<input type="date" value={timeForm.date_jour} onChange={e=>setTimeForm(v=>({...v,date_jour:e.target.value}))}/></label><label>Heures planifiées<input type="number" min="0" max="24" step="0.25" value={timeForm.heures_planifiees} onChange={e=>setTimeForm(v=>({...v,heures_planifiees:e.target.value}))}/></label><label>Heures de marche<input type="number" min="0" max="24" step="0.25" value={timeForm.heures_marche} onChange={e=>setTimeForm(v=>({...v,heures_marche:e.target.value}))}/></label><label>Heures d'arrêt<input type="number" min="0" max="24" step="0.25" value={timeForm.heures_arret} onChange={e=>setTimeForm(v=>({...v,heures_arret:e.target.value}))}/></label><button className="eng-primary" disabled={busy}><Plus size={15}/> Enregistrer</button></form></section><section className="eng-panel"><h2>Historique Operating Time <span>{operating.length} lignes</span></h2><DataTable headers={["Date","Machine","Planifiées","Marche","Arrêt","Saisi par"]} rows={operating.slice(0,300).map(x=>[x.date_jour,x.machine,x.heures_planifiees,x.heures_marche,x.heures_arret,x.saisi_par])}/></section></>}
        {tab==="parts"&&<section className="eng-panel"><h2>Catalogue partagé des pièces <span>{parts.length} références</span></h2><p className="eng-help">Le catalogue de référence est celui de Gestion Stock Pro. Les anciennes références Engineering non rapprochées restent dans le registre historique, sans créer de doublon de stock.</p><DataTable headers={["SKU","Désignation","Unité","Prix d'achat","Stock minimum"]} rows={parts.map(x=>[x.sku,x.name,x.unit,x.purchase_price,x.min_stock])}/></section>}
        {tab==="requests"&&<><section className="eng-panel"><h2>Créer une demande magasin depuis un WO <span>Demande intégrée au stock central</span></h2><form className="eng-form" onSubmit={createRequestFromWO}>
          <label>Ordre de travail<select required value={requestForm.panne_id} onChange={e=>setRequestForm(v=>({...v,panne_id:e.target.value}))}><option value="">Sélectionner un WO</option>{breakdowns.filter(x=>!["clôturée","cloturee","closed","terminé","termine"].includes(String(x.statut||"").toLowerCase())).map(x=><option key={x.id} value={x.id}>{x.wo} · {x.machine} · {x.unite}</option>)}</select></label>
          <label>Pièce de rechange<select required value={requestForm.product_id} onChange={e=>setRequestForm(v=>({...v,product_id:e.target.value}))}><option value="">Sélectionner une pièce du catalogue</option>{parts.map(x=><option key={x.id} value={x.id}>{x.sku} · {x.name}</option>)}</select></label>
          <label>Quantité demandée<input type="number" min="0.001" step="0.001" required value={requestForm.quantity} onChange={e=>setRequestForm(v=>({...v,quantity:e.target.value}))}/></label>
          <label>Priorité<select value={requestForm.priority} onChange={e=>setRequestForm(v=>({...v,priority:e.target.value}))}><option value="low">Basse</option><option value="normal">Normale</option><option value="high">Haute</option><option value="urgent">Urgente</option></select></label>
          <label>Date souhaitée<input type="date" value={requestForm.required_date} onChange={e=>setRequestForm(v=>({...v,required_date:e.target.value}))}/></label>
          <label className="wide">Justification / besoin technique<input value={requestForm.justification} onChange={e=>setRequestForm(v=>({...v,justification:e.target.value}))} placeholder="Motif de la demande pour ce WO"/></label>
          <button className="eng-primary" disabled={busy||!requestForm.panne_id||!requestForm.product_id}><Boxes size={15}/> Créer et transmettre au Magasin</button>
        </form><p className="eng-help">La demande est créée dans le workflow magasin central avec les contrôles d'accès, l'unité et l'équipement associés. La réservation et la sortie restent traitées par les responsables du magasin.</p></section><section className="eng-panel"><h2>Lier une demande magasin existante à un WO</h2><form className="eng-form" onSubmit={linkRequest}><label>Ordre de travail<select required value={linkForm.panne_id} onChange={e=>setLinkForm(v=>({...v,panne_id:e.target.value}))}><option value="">Sélectionner un WO</option>{breakdowns.map(x=><option key={x.id} value={x.id}>{x.wo} · {x.machine}</option>)}</select></label><label>Demande de pièce<select required value={linkForm.request_id} onChange={e=>setLinkForm(v=>({...v,request_id:e.target.value}))}><option value="">Sélectionner une demande</option>{requests.map(x=><option key={x.id} value={x.id}>{x.request_number || x.id} · {x.status}</option>)}</select></label><button className="eng-primary" disabled={busy}><Boxes size={15}/> Lier au WO</button></form></section><section className="eng-panel"><h2>Demandes et liens existants</h2><DataTable headers={["N° demande","Statut","Date","WO lié"]} rows={requests.map(x=>[x.request_number || x.id,x.status,x.created_at?.slice(0,10),links.filter(l=>l.spare_part_request_id===x.id).map(l=>breakdowns.find(b=>b.id===l.panne_id)?.wo).filter(Boolean).join(", ")||"—"])}/></section></>}
        {tab==="sop"&&<section className="eng-panel"><h2>Procédures et documentation <span>{sops.length} documents</span></h2><DataTable headers={["Code","Titre","Version","Machine","Unité","Actif"]} rows={sops.map(x=>[x.code,x.titre,x.version,x.machine,x.unite,x.actif])}/><p className="eng-help">Aucun fichier SOP n'a été transféré dans Storage à ce stade. Les métadonnées seront affichées ici dès leur présence dans la base centrale.</p></section>}
        <footer className="eng-footer"><span>SOPHAL GMAO · Maintenance Engineering</span><span>{busy?"Traitement…":"Connecté · données protégées par RLS"}</span></footer>
      </main>
    </div>
  </div>;
}

function Kpi({ icon, label, value }: { icon: ReactNode; label: string; value: string }) {
  return <article className="eng-kpi"><span>{icon}</span><small>{label}</small><strong>{value}</strong></article>;
}
function DataTable({ headers, rows }: { headers: string[]; rows: any[][] }) {
  return <div className="eng-table-wrap"><table className="eng-table"><thead><tr>{headers.map(h=><th key={h}>{h}</th>)}</tr></thead><tbody>{rows.length?rows.map((r,i)=><tr key={i}>{r.map((v,j)=><td key={j}>{String(v ?? "—")}</td>)}</tr>):<tr><td colSpan={headers.length}>Aucune donnée</td></tr>}</tbody></table></div>;
}
