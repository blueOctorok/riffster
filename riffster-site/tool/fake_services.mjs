// Stands in for Supabase and Anthropic while `check_generate.mjs` runs.
//
// Node loads this file before the site starts (`--import`), and it swaps
// the global `fetch` for one that answers those two hosts from memory. The
// route under test is the real, built route. Only the far ends are fake, so
// the check needs no network, no key, and no account.

/** The fake database gives each player two a month, so "none left" is quick to reach. */
const LIMIT = 2;

/** Each token's generations: `{ claim, retry, retried }`. */
const takenBy = new Map();
let nextId = 1;

const realFetch = globalThis.fetch;

globalThis.fetch = async (input, init) => {
  const url = new URL(typeof input === "string" ? input : input.url);
  if (url.host === "db.test") return database(url, init);
  if (url.host === "api.anthropic.com") return claude(init);
  return realFetch(input, init);
};

function json(status, body) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });
}

function database(url, init) {
  const headers = new Headers(init.headers);
  const token = (headers.get("authorization") ?? "").replace("Bearer ", "");
  if (headers.get("apikey") !== "publishable-test" || token !== "good") {
    return json(401, { message: "JWT expired" });
  }
  const args = JSON.parse(init.body);
  const taken = takenBy.get(token) ?? [];
  takenBy.set(token, taken);
  const left = () => Math.max(0, LIMIT - taken.length);

  switch (url.pathname.split("/").at(-1)) {
    case "generations_left":
      return json(200, left());
    case "claim_generation": {
      const earlier = taken.find((row) => row.retry === args.retry && !row.retried);
      if (earlier) {
        earlier.retried = true;
        return json(200, { claim: earlier.claim, retry: null, left: left() });
      }
      if (left() === 0) return json(200, { claim: null, retry: null, left: 0 });
      const row = { claim: `claim-${nextId}`, retry: `retry-${nextId}`, retried: false };
      nextId += 1;
      taken.push(row);
      return json(200, { claim: row.claim, retry: row.retry, left: left() });
    }
    case "return_generation": {
      const at = taken.findIndex((row) => row.claim === args.claim);
      if (at >= 0) taken.splice(at, 1);
      return json(200, left());
    }
    default:
      return json(404, { message: "No such function" });
  }
}

/** The first word of the prompt picks what the fake Claude does. */
function claude(init) {
  const headers = new Headers(init.headers);
  const body = JSON.parse(init.body);
  // A request the real API would refuse is refused here too.
  if (
    headers.get("x-api-key") !== "test-anthropic-key" ||
    headers.get("anthropic-version") !== "2026-10-21" ||
    typeof body.system !== "string" ||
    body.messages?.length !== 1
  ) {
    return json(400, { type: "error" });
  }
  const prompt = body.messages[0].content;
  const reply = (text, stopReason = "end_turn") =>
    json(200, {
      type: "message",
      role: "assistant",
      stop_reason: stopReason,
      // Thinking comes first, as it does from the real model.
      content: [
        { type: "thinking", thinking: "", signature: "made-up" },
        ...(text === null ? [] : [{ type: "text", text }]),
      ],
    });

  if (prompt.startsWith("FAIL")) return json(529, { type: "error" });
  if (prompt.startsWith("CUTOFF")) return reply("FEEL rock\nCHORDS E5\nRIFF\nE2:1", "max_tokens");
  if (prompt.startsWith("DECLINE")) return reply("DECLINED: That is not music.");
  if (prompt.startsWith("REFUSAL")) return reply(null, "refusal");
  // Anything else: say what was asked for, so the check can read it back.
  return reply(
    JSON.stringify({
      model: body.model,
      maxTokens: body.max_tokens,
      effort: body.output_config?.effort,
      prompt,
    }),
  );
}
