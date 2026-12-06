Deno.serve((_req: Request) => new Response(
  JSON.stringify({ error: "Employee autocomplete has been disabled. Enter your username manually." }),
  { status: 410, headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store, max-age=0" } },
));
