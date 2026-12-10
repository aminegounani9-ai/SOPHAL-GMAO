const CACHE_NAME = "sophal-gmao-shell-v3";
const APP_SHELL = [
  "/",
  "/stock-pro/manifest.webmanifest?v=3",
  "/stock-pro/pwa-icon.svg?v=3",
  "/stock-pro/sophal-mark.svg",
  "/stock-pro/icon-192.svg",
  "/stock-pro/icon-512.svg"
];

self.addEventListener("install", (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME)
      .then((cache) => cache.addAll(APP_SHELL))
      .catch((error) => console.warn("[SOPHAL GMAO] Shell cache unavailable:", error))
  );
  self.skipWaiting();
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys().then((keys) => Promise.all(
      keys.filter((key) => key.startsWith("sophal-gmao-shell-") && key !== CACHE_NAME)
        .map((key) => caches.delete(key))
    ))
  );
  self.clients.claim();
});

self.addEventListener("fetch", (event) => {
  const request = event.request;
  const url = new URL(request.url);
  if (request.method !== "GET" || url.origin !== self.location.origin) return;

  // Never cache authenticated data, Supabase REST/Auth traffic, or RPC responses.
  if (url.pathname.startsWith("/rest/") || url.pathname.startsWith("/auth/") ||
      url.pathname.startsWith("/functions/") || url.pathname.startsWith("/storage/") ||
      url.hostname.endsWith(".supabase.co")) return;

  const isNavigation = request.mode === "navigate";
  const isHashedAsset = url.pathname.startsWith("/assets/");
  const isAppShellAsset = url.pathname === "/stock-pro/manifest.webmanifest" ||
    url.pathname.startsWith("/stock-pro/") && /\.(svg|webmanifest)$/.test(url.pathname);

  if (!isNavigation && !isHashedAsset && !isAppShellAsset) return;

  event.respondWith((async () => {
    try {
      const response = await fetch(request);
      if (response.ok && (isNavigation || isHashedAsset || isAppShellAsset)) {
        const cache = await caches.open(CACHE_NAME);
        await cache.put(isNavigation ? "/" : request, response.clone());
      }
      return response;
    } catch {
      const cache = await caches.open(CACHE_NAME);
      return (await cache.match(isNavigation ? "/" : request)) ||
        (isNavigation ? Response.error() : Response.error());
    }
  })());
});

self.addEventListener("push", (event) => {
  let payload = {};
  try {
    payload = event.data ? event.data.json() : {};
  } catch {
    payload = { body: event.data?.text() || "" };
  }
  const title = payload.title || "SOPHAL GMAO";
  const options = {
    body: payload.body || payload.message || "Une nouvelle activité nécessite votre attention.",
    icon: payload.icon || "/stock-pro/sophal-mark.svg",
    badge: payload.badge || "/stock-pro/icon-192.svg",
    tag: payload.tag || payload.id || "sophal-gmao-notification",
    renotify: true,
    data: { url: payload.url || "/" }
  };
  event.waitUntil((async () => {
    await self.registration.showNotification(title, options);
    const clientsList = await self.clients.matchAll({ type: "window", includeUncontrolled: true });
    for (const client of clientsList) {
      client.postMessage({ type: "APP_NOTIFICATION_PUSH", payload });
    }
  })());
});

self.addEventListener("notificationclick", (event) => {
  event.notification.close();
  const target = new URL(event.notification.data?.url || "/", self.location.origin).href;
  event.waitUntil((async () => {
    const clientsList = await self.clients.matchAll({ type: "window", includeUncontrolled: true });
    for (const client of clientsList) {
      if (client.url === target && "focus" in client) return client.focus();
    }
    if (self.clients.openWindow) return self.clients.openWindow(target);
  })());
});
