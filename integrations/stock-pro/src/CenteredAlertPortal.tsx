import { useEffect, useState } from "react";
import type { ReactNode } from "react";
import { createPortal } from "react-dom";

type Props = {
  children: ReactNode;
  label: string;
  zIndex?: number;
  onBackdropClick?: () => void;
};

function readVisualViewport() {
  if (typeof window === "undefined") return { top: 0, left: 0, width: 0, height: 0 };
  const viewport = window.visualViewport;
  return {
    top: viewport?.offsetTop ?? 0,
    left: viewport?.offsetLeft ?? 0,
    width: viewport?.width ?? window.innerWidth,
    height: viewport?.height ?? window.innerHeight
  };
}

/** A true viewport-level alert: portalled to body and centered in the visible
 * mobile viewport (including browser chrome / virtual-keyboard resize). */
export default function CenteredAlertPortal({ children, label, zIndex = 2147483600, onBackdropClick }: Props) {
  const [viewport, setViewport] = useState(readVisualViewport);
  useEffect(() => {
    const update = () => setViewport(readVisualViewport());
    const visual = window.visualViewport;
    window.addEventListener("resize", update);
    visual?.addEventListener("resize", update);
    visual?.addEventListener("scroll", update);
    update();
    return () => {
      window.removeEventListener("resize", update);
      visual?.removeEventListener("resize", update);
      visual?.removeEventListener("scroll", update);
    };
  }, []);

  if (typeof document === "undefined") return null;
  return createPortal(
    <div
      role="alertdialog"
      aria-modal="true"
      aria-live="assertive"
      aria-label={label}
      onClick={event => { if (event.target === event.currentTarget) onBackdropClick?.(); }}
      style={{
        position: "fixed",
        top: viewport.top,
        left: viewport.left,
        width: viewport.width || "100vw",
        height: viewport.height || "100dvh",
        boxSizing: "border-box",
        zIndex,
        display: "grid",
        placeItems: "center",
        overflowY: "auto",
        padding: "max(14px, env(safe-area-inset-top)) 14px max(14px, env(safe-area-inset-bottom))",
        background: "rgba(8,15,28,.72)",
        backdropFilter: "blur(6px)",
        WebkitBackdropFilter: "blur(6px)"
      }}
    >
      {children}
    </div>,
    document.body
  );
}
