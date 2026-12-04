import { lazy, Suspense, useEffect, useState } from "react";
import type { ReactNode } from "react";
import EngineeringApp from "./EngineeringApp";
import {
  Activity, Boxes, ChevronRight, ClipboardList, Gauge, Layers3,
  Menu, ShieldCheck, Wrench, X, ArrowUpRight, LockKeyhole,
  Smartphone, Database, Clock3, Sun, Moon
} from "lucide-react";

type Area = "overview" | "engineering" | "stock" | "security";

const StockProApp = lazy(async () => {
  await import("../integrations/stock-pro/src/styles.css");
  await import("../integrations/stock-pro/src/project-gantt.css");
  return import("../integrations/stock-pro/src/App");
});

const navigation = [
  { id: "overview" as const, label: "Vue générale", icon: Gauge },
  { id: "engineering" as const, label: "Maintenance Engineering", icon: Wrench },
  { id: "stock" as const, label: "Gestion de stock", icon: Boxes },
  { id: "security" as const, label: "Sécurité & architecture", icon: ShieldCheck }
];

const engineeringModules = [
  { name: "Parc équipements", detail: "Machines, tags, unités et historique", icon: Wrench },
  { name: "Gestion des pannes", detail: "Déclaration, suivi et clôture des WO", icon: Activity },
  { name: "Maintenance préventive", detail: "Planification et exécution des PM", icon: ClipboardList },
  { name: "Operating Time", detail: "Heures de marche et temps d'arrêt", icon: Clock3 },
  { name: "KPI & fiabilité", detail: "MTBF, MTTR, disponibilité et tendances", icon: Gauge },
  { name: "SOP & documentation", detail: "Procédures et traçabilité technique", icon: Layers3 }
];



function StatusPill({ children, tone = "muted" }: { children: ReactNode; tone?: "muted" | "success" | "warning" }) {
  return <span className={`status-pill status-${tone}`}>{children}</span>;
}

function ModuleCard({ item, status }: { item: { name: string; detail: string; icon: any }; status: string }) {
  const Icon = item.icon;
  return <article className="module-card">
    <div className="module-icon"><Icon size={19} /></div>
    <div className="module-info"><h3>{item.name}</h3><small>{item.detail}</small><span className="module-state">{status}</span></div>
    <ChevronRight className="module-arrow" size={17} />
  </article>;
}

export default function App() {
  const [area, setArea] = useState<Area>("overview");
  const [menuOpen, setMenuOpen] = useState(false);
  const [theme, setTheme] = useState<"dark" | "light">(() => {
    try { return localStorage.getItem("sophal-gmao-theme") === "light" ? "light" : "dark"; } catch { return "dark"; }
  });
  useEffect(() => {
    try { localStorage.setItem("sophal-gmao-theme", theme); } catch { /* storage may be unavailable */ }
    document.documentElement.dataset.theme = theme;
  }, [theme]);
  const toggleTheme = () => setTheme(value => value === "dark" ? "light" : "dark");
  const current = navigation.find(item => item.id === area)!;

  if (area === "engineering") return <EngineeringApp theme={theme} onBack={() => setArea("overview")} />;

  if (area === "stock") {
    return <div className={`stock-workspace theme-${theme}`}>
      <div className="stock-return"><button onClick={() => setArea("overview")}><ArrowUpRight size={16} /> Retour à SOPHAL GMAO</button><span>MODULE GESTION DE STOCK · SOURCE STOCK PRO</span><button className="theme-switch" onClick={toggleTheme} aria-label={theme === "dark" ? "Activer le mode clair" : "Activer le mode sombre"}>{theme === "dark" ? <Sun size={15}/> : <Moon size={15}/>}<span>{theme === "dark" ? "Mode clair" : "Mode sombre"}</span></button></div>
      <Suspense fallback={<div className="module-loading"><div className="loading-spinner" />Chargement des modules Gestion Stock Pro…</div>}>
        <StockProApp />
      </Suspense>
    </div>;
  }

  return <div className={`app-shell ${theme === "light" ? "theme-light" : "theme-dark"}`}>
    <aside className={`sidebar ${menuOpen ? "sidebar-open" : ""}`}>
      <div className="brand">
        <div className="brand-mark"><Wrench size={21} /></div>
        <div><strong>SOPHAL GMAO</strong><span>MAINTENANCE & STOCK</span></div>
        <button className="icon-button mobile-close" onClick={() => setMenuOpen(false)} aria-label="Fermer"><X /></button>
      </div>
      <div className="workspace-label">ESPACE DE TRAVAIL</div>
      <nav>{navigation.map(item => {
        const Icon = item.icon;
        return <button key={item.id} className={`nav-item ${area === item.id ? "active" : ""}`} onClick={() => { setArea(item.id); setMenuOpen(false); }}>
          <Icon size={18} /><span>{item.label}</span><ChevronRight size={15} />
        </button>;
      })}</nav>
      <div className="sidebar-bottom">
        <div className="environment"><span className="status-dot" /> ENVIRONNEMENT DE PRÉPARATION</div>
        <div className="sidebar-foot"><ShieldCheck size={15} /> Connexions Production contrôlées</div>
      </div>
    </aside>
    {menuOpen && <button className="scrim" onClick={() => setMenuOpen(false)} aria-label="Fermer le menu" />}
    <main className="main">
      <header className="topbar">
        <button className="icon-button mobile-menu" onClick={() => setMenuOpen(true)} aria-label="Ouvrir le menu"><Menu /></button>
        <div className="breadcrumb">SOPHAL <span>/</span> {current.label}</div>
        <div className="topbar-right"><button className="theme-switch" onClick={toggleTheme} aria-label={theme === "dark" ? "Activer le mode clair" : "Activer le mode sombre"}>{theme === "dark" ? <Sun size={15}/> : <Moon size={15}/>}<span>{theme === "dark" ? "Mode clair" : "Mode sombre"}</span></button><span className="preview-pill">INTÉGRATION</span><div className="avatar">SG</div></div>
      </header>
      <section className="content">
        <div className="eyebrow">PLATEFORME UNIFIÉE · SOPHAL</div>
        <div className="hero-row">
          <div><h1>{area === "overview" ? "Centre de pilotage" : current.label}</h1>
            <p className="subtitle">Une plateforme professionnelle pour la maintenance industrielle et la gestion des pièces de rechange.</p></div>
          <div className="hero-symbol"><Layers3 size={28} /></div>
        </div>

        {area === "overview" && <>
          <div className="dashboard-hero">
            <div><span className="eyebrow">SOPHAL MAINTENANCE & RELIABILITY</span><h2>Un seul espace. Deux domaines métiers.</h2>
              <p>Centralisation des opérations Engineering et Gestion de stock, avec conservation des systèmes sources et de leurs périmètres de sécurité.</p></div>
            <div className="dashboard-hero-mark"><Wrench size={28} /><span>GMAO</span></div>
          </div>
          <div className="section-heading"><div><h2>État des intégrations</h2><p>État technique réel du projet — sans données opérationnelles fictives</p></div><span className="count">2 DOMAINES</span></div>
          <div className="integration-grid">
            <article className="integration-card"><div className="integration-card-top"><span className="module-icon"><Wrench size={20}/></span><StatusPill tone="success">Base migrée · Tests en cours</StatusPill></div><h3>Maintenance Engineering</h3><p>443 équipements liés par UUID, données Engineering migrées et espace métier connecté à la base centrale. Tests fonctionnels et accès utilisateurs encore à finaliser.</p><div className="integration-meta"><span><Database size={14}/> Supabase central</span><span><LockKeyhole size={14}/> Accès Production désactivé</span></div><button onClick={() => setArea("engineering")}>Voir le périmètre <ArrowUpRight size={15}/></button></article>
            <article className="integration-card"><div className="integration-card-top"><span className="module-icon"><Boxes size={20}/></span><StatusPill tone="success">Schéma et données migrés</StatusPill></div><h3>Gestion Stock Pro</h3><p>64 tables migrées, catalogue, équipements, demandes et mouvements transférés. Connexion à la base centrale configurée.</p><div className="integration-meta"><span><Database size={14}/> Supabase central</span><span><Smartphone size={14}/> Scan mobile conservé</span></div><button onClick={() => setArea("stock")}>Ouvrir Gestion de stock <ArrowUpRight size={15}/></button></article>
          </div>
          <div className="notice"><div className="notice-icon"><ShieldCheck size={19}/></div><div><strong>Migration contrôlée — validation encore requise</strong><p>Les bases sources restent intactes. Les données ont été copiées vers SOPHAL-GMAO ; les comptes Auth, fichiers Storage et tests de permissions doivent encore être finalisés avant le basculement.</p></div></div>
        </>}

        {area === "engineering" && <>
          <div className="notice"><div className="notice-icon"><LockKeyhole size={19}/></div><div><strong>Interface source préservée — activation métier en attente</strong><p>Le frontend Engineering est importé. Son backend Express + SQL.js doit être adapté à un stockage durable et les contrôles d'accès doivent être corrigés et testés avant toute connexion Production.</p></div></div>
          <div className="section-heading"><div><h2>Modules Maintenance Engineering</h2><p>Fonctionnalités conservées dans le périmètre d'intégration</p></div><span className="count">6 MODULES</span></div>
          <div className="module-grid">{engineeringModules.map(item => <ModuleCard key={item.name} item={item} status="Importé · API à finaliser" />)}</div>
        </>}

        {area === "security" && <div className="security-panel">
          <div className="panel-icon"><ShieldCheck /></div><div><h2>Architecture et sécurité</h2><p>La plateforme conserve deux systèmes de données indépendants derrière une interface unifiée.</p>
            <ul><li>Engineering et Stock Pro : base Supabase centrale commune, isolation par société avec RLS.</li><li>Équipements partagés par UUID source ; catalogue de pièces Stock Pro conservé comme référence centrale.</li><li>Cloudflare Worker : couche API, sans accès Production activé pour le moment.</li><li>Synchronisation : idempotence, journal d'audit et contrôle des périmètres requis.</li><li>Les projets sources sont préservés ; aucune synchronisation bidirectionnelle permanente n’est activée.</li></ul>
          </div>
        </div>}
        <footer><span>© SOPHAL GMAO</span><span>Engineering · Stock Pro · Architecture unifiée</span></footer>
      </section>
    </main>
  </div>;
}
