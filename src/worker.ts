interface Env {
  ASSETS: {
    fetch(request: Request): Promise<Response>;
  };
}

const worker = {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    if (url.pathname === "/api/health") {
      return Response.json({
        status: "ok",
        service: "sophal-gmao-web",
        environment: "preview",
        timestamp: new Date().toISOString()
      }, { headers: { "Cache-Control": "no-store" } });
    }
    return env.ASSETS.fetch(request);
  }
};

export default worker;
