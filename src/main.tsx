import React from "react";
import ReactDOM from "react-dom/client";
import App from "./App";
import "./styles.css";

// Recover from stale Vite chunks after a new production deployment.
window.addEventListener("vite:preloadError", (event) => {
  event.preventDefault();
  const retryKey = "sophal-gmao-chunk-retry-at";
  const lastRetry = Number(sessionStorage.getItem(retryKey) || 0);
  if (Date.now() - lastRetry > 60_000) {
    sessionStorage.setItem(retryKey, String(Date.now()));
    window.location.reload();
  }
});

ReactDOM.createRoot(document.getElementById("root")!).render(
  <React.StrictMode><App /></React.StrictMode>
);