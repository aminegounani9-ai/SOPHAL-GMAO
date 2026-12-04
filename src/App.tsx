import { lazy, Suspense } from "react";

const StockProApp = lazy(async () => {
  await import("../integrations/stock-pro/src/styles.css");
  await import("../integrations/stock-pro/src/project-gantt.css");
  await import("../integrations/stock-pro/src/sophal-design.css");
  await import("../integrations/stock-pro/src/sophal-theme.css");
  return import("../integrations/stock-pro/src/App");
});

export default function App() {
  return <Suspense fallback={<div className="module-loading">Chargement de SOPHAL GMAO…</div>}><StockProApp /></Suspense>;
}
