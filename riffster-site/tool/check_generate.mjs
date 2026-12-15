// Checks the generate route, end to end, with nothing real behind it.
//
//   npm run build
//   node tool/check_generate.mjs
//
// It starts the built site with `fake_services.mjs` loaded first, so
// Supabase and Anthropic are answered from memory. Then it sends the
// requests the app sends and checks every reply.

import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { fileURLToPath, pathToFileURL } from "node:url";

const PORT = 4317;
const ROUTE = `http://localhost:${PORT}/api/generate`;
const SECRET = "test-anthropic-key";

const site = fileURLToPath(new URL("..", import.meta.url));
const fakes = pathToFileURL(fileURLToPath(new URL("fake_services.mjs", import.meta.url)));

const server = spawn(
  process.execPath,
  ["node_modules/next/dist/bin/next", "start", "-p", String(PORT)],
  {
    cwd: site,
    stdio: "ignore",
    env: {
      ...process.env,
      NODE_OPTIONS: `--import ${fakes.href}`,
      ANTHROPIC_API_KEY: SECRET,
      SUPABASE_URL: "https://db.test/",
      SUPABASE_PUBLISHABLE_KEY: "publishable-test",
    },
  },
);

/** Every reply's body, kept to prove the key is in none of them. */
const bodies = [];

async function send(method, { token, body } = {}) {
  const response = await fetch(ROUTE, {
    method,
    headers: {
      ...(token ? { authorization: `Bearer ${token}` } : {}),
      "content-type": "application/json",
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await response.text();
  bodies.push(text);
  return { status: response.status, ...JSON.parse(text) };
}

const post = (body, token = "good") => send("POST", { token, body });
const left = async () => (await send("GET", { token: "good" })).left;

async function waitForSite() {
  for (let tries = 0; tries < 60; tries += 1) {
    try {
      await fetch(ROUTE);
      return;
    } catch {
      await new Promise((resolve) => setTimeout(resolve, 500));
    }
  }
  throw new Error("The site did not start. Run `npm run build` first.");
}

try {
  await waitForSite();

  // Nobody signed in, a token that has run out, and a body that is not a request.
  assert.equal((await send("POST", { body: { prompt: "hello" } })).status, 401);
  assert.equal((await post({ prompt: "hello" }, "expired")).status, 401);
  assert.equal((await send("GET")).status, 401);
  for (const bad of [{}, { prompt: 7 }, { prompt: "  " }, { prompt: "x".repeat(40_001) }, []]) {
    assert.equal((await post(bad)).status, 400);
  }
  assert.equal(await left(), 2, "a refused request takes no generation");

  // A riff: Sonnet, the smaller room, and one generation taken.
  const riff = await post({ prompt: "write a riff" });
  assert.equal(riff.status, 200);
  assert.deepEqual(JSON.parse(riff.text), {
    model: "claude-sonnet-5-5",
    maxTokens: 16_000,
    effort: "medium",
    prompt: "write a riff",
  });
  assert.equal(riff.left, 1);
  assert.equal(typeof riff.retry, "string");

  // The one second try rides on the same generation. A third does not.
  const second = await post({ prompt: "write it again", retry: riff.retry });
  assert.equal(second.status, 200);
  assert.equal(second.left, 1);
  assert.equal(second.retry, null);

  // No music means no charge: declined, refused, failed, and cut off.
  const declined = await post({ prompt: "DECLINE this" });
  assert.equal(declined.status, 422);
  assert.equal(declined.message, "That is not music.");
  assert.equal(declined.left, 1);
  const refused = await post({ prompt: "REFUSAL" });
  assert.equal(refused.status, 422);
  assert.equal(refused.left, 1);
  const failed = await post({ prompt: "FAIL" });
  assert.equal(failed.status, 422);
  assert.equal(failed.left, 1);
  const cutRiff = await post({ prompt: "CUTOFF" });
  assert.match(cutRiff.message, /fewer bars/);
  const cutSong = await post({ prompt: "CUTOFF", wholeSong: true });
  assert.match(cutSong.message, /a part of it/);
  assert.equal(cutSong.status, 422);
  assert.equal(await left(), 1);

  // A whole song gets the bigger room, and takes the last generation.
  const song = await post({ prompt: "a whole song", wholeSong: true });
  assert.equal(JSON.parse(song.text).maxTokens, 32_000);
  assert.equal(song.left, 0);

  // None left: the app is told, and Claude is not asked.
  const none = await post({ prompt: "one more" });
  assert.equal(none.status, 429);
  assert.equal(none.left, 0);
  assert.match(none.message, /No generations left/);

  // A used retry key is counted like any other request, so it is refused too.
  assert.equal((await post({ prompt: "again", retry: riff.retry })).status, 429);

  assert.ok(
    bodies.every((body) => !body.includes(SECRET)),
    "the key is in no reply",
  );
  console.log(`The generate route passed ${bodies.length} requests.`);
} finally {
  server.kill();
}
