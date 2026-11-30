const pageSize = 20;
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const moabookUrl = (Deno.env.get("MOABOOK_API_URL") ?? "https://moabook.shop").replace(/\/$/, "");

function json(body: unknown, status = 200) {
  return Response.json(body, { status, headers: { "Cache-Control": "no-store" } });
}

async function authenticate(authorization: string | null) {
  const match = authorization?.match(/^Bearer ([\w-]+)\.([\w-]+)\.([\w-]+)$/);
  if (!match) return null;

  let claims: { sub?: string; type?: string };
  try {
    const base64 = match[2].replace(/-/g, "+").replace(/_/g, "/");
    claims = JSON.parse(atob(base64));
    if (claims?.type !== "access" || typeof claims.sub !== "string" || !uuid.test(claims.sub)) {
      return null;
    }
  } catch {
    return null;
  }

  // The existing member endpoint verifies the same token and requires an active member.
  const member = await fetch(`${moabookUrl}/members/me`, {
    headers: { Authorization: authorization! },
    redirect: "error",
    signal: AbortSignal.timeout(5000),
  });
  if ([401, 403, 404].includes(member.status)) return null;
  if (member.status !== 200) throw new Error("Member service unavailable");
  const profile = await member.json();
  if (typeof profile?.nickname !== "string") throw new Error("Unexpected member response");
  return claims.sub;
}

Deno.serve(async (request) => {
  if (request.method !== "GET" && request.method !== "POST") {
    return json({ error: "method_not_allowed" }, 405);
  }

  try {
    const memberId = await authenticate(request.headers.get("Authorization"));
    if (!memberId) return json({ error: "unauthorized" }, 401);

    const databaseUrl = `${Deno.env.get("SUPABASE_URL")}/rest/v1/feedback`;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!serviceKey) throw new Error("Database service key is missing");
    const headers = { apikey: serviceKey, Authorization: `Bearer ${serviceKey}` };
    const signal = AbortSignal.timeout(5000);

    if (request.method === "GET") {
      const offset = Number(new URL(request.url).searchParams.get("offset") ?? 0);
      if (!Number.isSafeInteger(offset) || offset < 0) {
        return json({ error: "invalid_offset" }, 400);
      }
      const query = new URLSearchParams({
        select: "request_id,body,created_at,reply",
        member_id: `eq.${memberId}`,
        order: "created_at.desc,request_id.desc",
        limit: String(pageSize + 1),
        offset: String(offset),
      });
      const result = await fetch(`${databaseUrl}?${query}`, { headers, signal });
      if (!result.ok) throw new Error("Could not read feedback");
      const items = await result.json();
      return json({ items: items.slice(0, pageSize), has_more: items.length > pageSize });
    }

    const input = await request.json().catch(() => null);
    const body = typeof input?.body === "string" ? input.body.trim() : "";
    const appVersion = typeof input?.app_version === "string" ? input.app_version.trim() : "";
    if (typeof input?.request_id !== "string" || !uuid.test(input.request_id) ||
        !body || Array.from(body).length > 2000 || !appVersion || appVersion.length > 64) {
      return json({ error: "invalid_feedback" }, 400);
    }

    const result = await fetch(`${databaseUrl}?on_conflict=member_id,request_id`, {
      method: "POST",
      headers: {
        ...headers,
        "Content-Type": "application/json",
        Prefer: "resolution=ignore-duplicates,return=minimal",
      },
      signal,
      body: JSON.stringify({
        member_id: memberId,
        request_id: input.request_id,
        body,
        app_version: appVersion,
      }),
    });
    if (!result.ok) throw new Error("Could not store feedback");
    return new Response(null, { status: 204, headers: { "Cache-Control": "no-store" } });
  } catch {
    return json({ error: "temporarily_unavailable" }, 503);
  }
});
