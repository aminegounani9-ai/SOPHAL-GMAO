import { lazy, Suspense } from "react";

const StockProApp = lazy(async () => {
  await import("../integrations/stock-pro/src/styles.css");
  await import("../integrations/stock-pro/src/project-gantt.css");
  await import("../integrations/stock-pro/src/sophal-design.css");
  await import("../integrations/stock-pro/src/sophal-theme.css");
  await import("../integrations/stock-pro/src/sophal-portal-theme.css");
  await import("../integrations/stock-pro/src/enterprise-design-system.css");
  // Load Equipment last so its isolated layout wins over shared legacy selectors.
  await import("../integrations/stock-pro/src/EquipmentManagement.css");
  // Final shared header overrides must load after every module stylesheet.
  await import("../integrations/stock-pro/src/sophal-header-fix.css");
  await import("../integrations/stock-pro/src/sophal-navigation.css");
  await import("../integrations/stock-pro/src/sophal-unified-ui.css");
  return import("../integrations/stock-pro/src/App");
});

export default function App() {
  return <Suspense fallback={
    <main className="boot-screen" role="status" aria-live="polite">
      <div className="boot-orbit boot-orbit-one" />
      <div className="boot-orbit boot-orbit-two" />
      <div className="boot-brand"><img src="/stock-pro/pwa-icon.svg?v=3" alt="SOPHAL GMAO"/></div>
      <span className="boot-kicker">ENGINEERING · MAINTENANCE · STOCK</span>
      <h1>SOPHAL <em>GMAO</em></h1>
      <p>Plateforme unifiée de maintenance et de gestion de stock</p>
      <div className="boot-progress"><i /></div>
      <small>Préparation de votre espace de travail…</small>
    </main>
  }><StockProApp /></Suspense>;
}
