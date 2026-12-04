import { useState } from "react";
import { Activity, Boxes, Building2, ChevronRight, ClipboardList, Gauge, Layers3, Menu, PackageSearch, ShieldCheck, Wrench, X } from "lucide-react";

type Area = "overview" | "engineering" | "stock" | "security";
const modules = [
  { name: "Équipements", group: "Engineering", icon: Wrench },
  { name: "Gestion des pannes", group: "Engineering", icon: Activity },
  { name: "Maintenance préventive", group: "Engineering", icon: ClipboardList },
  { name: "Exécution PM", group: "Engineering", icon: ClipboardList },
  { name: "Operating Time & KPI", group: "Engineering", icon: Gauge },
  { name: "SOP & documentation", group: "Engineering", icon: Layers3 },
  { name: "Organisation", group: "Stock Pro", icon: Building2 },
  { name: "Magasins & emplacements", group: "Stock Pro", icon: Boxes },
  { name: "Catalogue des pièces", group: "Stock Pro", icon: PackageSearch },
  { name: "Stock & mouvements", group: "Stock Pro", icon: Boxes },
  { name: "Demandes & réservations", group: "Stock Pro", icon: ClipboardList },
  { name: "Achats & fournisseurs", group: "Stock Pro", icon: Building2 },
  { name: "Inventaire & retours", group: "Stock Pro", icon: PackageSearch },
  { name: "Projets & suivi", group: "Stock Pro", icon: Layers3 }
];
const nav = [
  { id: "overview" as const, label: "Vue générale", icon: Gauge },
  { id: "engineering" as const, label: "Maintenance Engineering", icon: Wrench },
  { id: "stock" as const, label: "Gestion de stock", icon: Boxes },
  { id: "security" as const, label: "Sécurité & architecture", icon: ShieldCheck }
];
export default function App() {
  const [area, setArea] = useState<Area>("overview");
  const [menuOpen, setMenuOpen] = useState(false);
  const visibleModules = modules.filter(m => area === "engineering" ? m.group === "Engineering" : area === "stock" ? m.group === "Stock Pro" : true);
  return <div className="app-shell">
    <aside className={`sidebar ${menuOpen ? "sidebar-open" : ""}`}>
      <div className="brand"><div className="brand-mark"><Wrench size={21}/></div><div><strong>SOPHAL GMAO</strong><span>MAINTENANCE & STOCK</span></div><button className="icon-button mobile-close" onClick={() => setMenuOpen(false)} aria-label="Fermer"><X/></button></div>
      <div className="workspace-label">ESPACE DE TRAVAIL</div>
      <nav>{nav.map(item => { const Icon = item.icon; return <button key={item.id} className={`nav-item ${area === item.id ? "active" : ""}`} onClick={() => {setArea(item.id);setMenuOpen(false);}}><Icon size={18}/><span>{item.label}</span><ChevronRight size={15}/></button>; })}</nav>
      <div className="sidebar-bottom"><div className="environment"><span className="status-dot"/> PREVIEW ENVIRONMENT</div><div className="sidebar-foot"><ShieldCheck size={15}/> Données de production non connectées</div></div>
    </aside>
    {menuOpen && <button className="scrim" onClick={() => setMenuOpen(false)} aria-label="Fermer le menu"/>}
    <main className="main">
      <header className="topbar"><button className="icon-button mobile-menu" onClick={() => setMenuOpen(true)} aria-label="Ouvrir le menu"><Menu/></button><div className="breadcrumb">SOPHAL <span>/</span> {nav.find(n => n.id === area)?.label}</div><div className="topbar-right"><span className="preview-pill">PREVIEW</span><div className="avatar">GM</div></div></header>
      <section className="content"><div className="eyebrow">PLATEFORME UNIFIÉE · SOPHAL</div>
        <div className="hero-row"><div><h1>{area === "overview" ? "Vue générale" : nav.find(n => n.id === area)?.label}</h1><p className="subtitle">Un espace central pour la maintenance industrielle et la gestion des pièces de rechange.</p></div><div className="hero-symbol"><Layers3 size={28}/></div></div>
        {area === "security" ? <div className="security-panel"><div className="panel-icon"><ShieldCheck/></div><div><h2>Architecture en mode sécurisé</h2><p>Les connexions aux bases Engineering et Stock Pro sont volontairement désactivées dans cette version Preview.</p><ul><li>Deux projets Supabase indépendants</li><li>Aucune clé privée dans le navigateur</li><li>Vérification des autorisations avant activation des modules</li><li>Aucune migration ni suppression de données</li></ul></div></div> : <>
          <div className="notice"><div className="notice-icon"><ShieldCheck size={19}/></div><div><strong>Version de préparation — données réelles non connectées</strong><p>Cette interface valide le déploiement Cloudflare et la navigation. Les modules seront activés après intégration et validation des contrôles d'accès.</p></div></div>
          <div className="section-heading"><div><h2>{area === "overview" ? "Domaines fonctionnels" : "Modules"}</h2><p>{visibleModules.length} domaines recensés dans le périmètre</p></div><span className="count">{visibleModules.length} MODULES</span></div>
          <div className="module-grid">{visibleModules.map(module => {const Icon = module.icon;return <article className="module-card" key={module.name}><div className="module-icon"><Icon size={19}/></div><div className="module-info"><span>{module.group}</span><h3>{module.name}</h3><small>Intégration à valider</small></div><ChevronRight className="module-arrow" size={17}/></article>;})}</div>
        </>}
        <footer><span>© SOPHAL GMAO</span><span>Architecture preview · Build foundation</span></footer>
      </section>
    </main>
  </div>;
}