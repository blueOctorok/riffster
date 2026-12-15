import { askClaude, type ClaudeAnswer } from "@/lib/generate/claude";
import {
  claimGeneration,
  generationsLeft,
  returnGeneration,
  type Database,
} from "@/lib/generate/generations";
import { isJsonObject, readJson } from "@/lib/generate/json";
import { LONGEST_PROMPT, RIFF, WHOLE_SONG } from "@/lib/generate/settings";

/**
 * Where the app sends a request for the AI to write music.
 *
 * The Anthropic key lives here and nowhere else. The app sends its words
 * and the player's login token. This takes one generation from that
 * player's month, asks Claude, and gives the generation back when there is
 * no music to show for it.
 *
 * POST answers `{ text, left, retry }`, or `{ message, left? }` with a
 * status that is not 200. GET answers `{ left }`.
 */

/** Seconds the host lets one request run. A whole song can take minutes. */
export const maxDuration = 300;

const SIGNED_OUT = "Sign in again to use Create.";
const NO_DATABASE = "Could not reach your account. Try again in a minute.";

export async function POST(request: Request): Promise<Response> {
  const settings = readSettings();
  if (typeof settings === "string") return problem(500, settings);
  const token = bearerToken(request);
  if (token === null) return problem(401, SIGNED_OUT);
  const ask = await readAsk(request);
  if (ask === null) return problem(400, "That request could not be read.");

  const claim = await claimGeneration(settings.database, token, ask.retry);
  if (claim === "signed-out") return problem(401, SIGNED_OUT);
  if (claim === "failed") return problem(502, NO_DATABASE);
  if (claim.claim === null) {
    return problem(
      429,
      "No generations left this month. They come back on the 1st.",
      0,
    );
  }

  const size = ask.wholeSong ? WHOLE_SONG : RIFF;
  const answer = await askClaude(ask.prompt, size, settings.anthropicKey);
  if (answer.kind === "text") {
    return Response.json({
      text: answer.text,
      left: claim.left,
      retry: claim.retry,
    });
  }

  // No music came back, so the player is not charged for it. If the
  // giving back fails too, the count is one lower than it should be, and
  // the last known number is what the app is told.
  const returned = await returnGeneration(settings.database, token, claim.claim);
  const left = typeof returned === "number" ? returned : claim.left;
  return problem(422, whyNoMusic(answer, ask.wholeSong), left);
}

export async function GET(request: Request): Promise<Response> {
  const settings = readSettings();
  if (typeof settings === "string") return problem(500, settings);
  const token = bearerToken(request);
  if (token === null) return problem(401, SIGNED_OUT);

  const left = await generationsLeft(settings.database, token);
  if (left === "signed-out") return problem(401, SIGNED_OUT);
  if (left === "failed") return problem(502, NO_DATABASE);
  return Response.json({ left });
}

/** What the app asked for, once it has been checked. */
type Ask = { prompt: string; wholeSong: boolean; retry: string | null };

/** The request's body as an `Ask`, or null when it is not one. */
async function readAsk(request: Request): Promise<Ask | null> {
  const body = await readJson(request);
  if (!isJsonObject(body)) return null;
  const { prompt, wholeSong, retry } = body;
  if (typeof prompt !== "string") return null;
  if (prompt.trim() === "" || prompt.length > LONGEST_PROMPT) return null;
  return {
    prompt,
    wholeSong: wholeSong === true,
    retry: typeof retry === "string" ? retry : null,
  };
}

/** The token from an `Authorization: Bearer ...` header, or null. */
function bearerToken(request: Request): string | null {
  const header = request.headers.get("authorization") ?? "";
  const token = header.replace(/^Bearer\s+/i, "").trim();
  return token === "" || token === header ? null : token;
}

type Settings = { anthropicKey: string; database: Database };

/**
 * The three settings the host has to carry, or a sentence naming the first
 * one that is missing. Naming a setting gives nothing away. Its value is
 * never put in a reply or a log.
 */
function readSettings(): Settings | string {
  const anthropicKey = process.env.ANTHROPIC_API_KEY;
  const url = process.env.SUPABASE_URL;
  const publishableKey = process.env.SUPABASE_PUBLISHABLE_KEY;
  if (!anthropicKey) return notSetUp("ANTHROPIC_API_KEY");
  if (!url) return notSetUp("SUPABASE_URL");
  if (!publishableKey) return notSetUp("SUPABASE_PUBLISHABLE_KEY");
  return {
    anthropicKey,
    // A URL pasted with a slash on the end would make "//rest".
    database: { url: url.replace(/\/+$/, ""), publishableKey },
  };
}

function notSetUp(missing: string): string {
  return `Create is not set up on the site yet. Missing: ${missing}.`;
}

function whyNoMusic(
  answer: Exclude<ClaudeAnswer, { kind: "text" }>,
  wholeSong: boolean,
): string {
  switch (answer.kind) {
    case "declined":
      return answer.reason;
    case "cut-off":
      return wholeSong
        ? "That song was too long to write in one go. Ask for a part of it, such as the chorus."
        : "That was too long to write. Ask for fewer bars.";
    case "failed":
      return "The AI did not answer. Try again in a minute.";
  }
}

/** A reply that is not music: a sentence for the player, and the count when known. */
function problem(status: number, message: string, left?: number): Response {
  return Response.json({ message, left }, { status });
}
