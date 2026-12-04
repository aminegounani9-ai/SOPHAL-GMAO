interface Env {
  ASSETS: {
    fetch(request: Request): Promise<Response>;
  };
}

const JSON_HEADERS = {
  "Content-Type": "application/json; charset=utf-8",
  "Cache-Control": "no-store",
  "X-Content-Type-Options": "nosniff",
  "Referrer-Policy": "strict-origin-when-cross-origin"
};

function json(data: unknown, status = 200): Response {
  return Response.json(data, { status, headers: JSON_HEADERS });
}

function handleApi(request: Request, url: URL): Response {
  if (request.method !== "GET") {
    return json({ error: "method_not_allowed", message: "Only GET is enabled in this foundation." }, 405);
  }

  if (url.pathname === "/api/health") {
    return json({
      status: "ok",
      service: "sophal-gmao-web",
      environment: "production",
      timestamp: new Date().toISOString()
    });
  }

  if (url.pathname === "/api/v1/system/status") {
    return json({
      service: "SOPHAL GMAO",
      apiVersion: "v1",
      stage: "foundation",
      integrations: {
        engineering: { configured: false, enabled: false },
        stockPro: { configured: false, enabled: false }
      },
      productionDataConnected: false,
      writeOperationsEnabled: false
    });
  }

  return json({ error: "not_found", message: "API route not found." }, 404);
}

const worker = {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);

    if (url.pathname.startsWith("/api/")) {
      return handleApi(request, url);
    }

    const assetResponse = await env.ASSETS.fetch(request);
    const headers = new Headers(assetResponse.headers);
    headers.set("X-Content-Type-Options", "nosniff");
    headers.set("Referrer-Policy", "strict-origin-when-cross-origin");
    headers.set("X-Frame-Options", "DENY");
    return new Response(assetResponse.body, {
      status: assetResponse.status,
      statusText: assetResponse.statusText,
      headers
    });
  }
};

export default worker;
