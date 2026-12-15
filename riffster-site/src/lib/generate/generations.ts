import { isJsonObject, readJson } from "./json";

/**
 * The three database functions in `supabase/migrations/0002_generations.sql`,
 * called as the player.
 *
 * The site holds no database secret. Each call carries the player's own
 * login token, so the database knows who is asking and counts for them. The
 * publishable key only says which project the request is for.
 */

/** Where the database is, and the key that is safe to publish. */
export type Database = { url: string; publishableKey: string };

/** One generation taken for a player. */
export type Claim = {
  /** The ticket for giving it back. Null when none are left this month. */
  claim: string | null;
  /** Lets the app's one second try ride on this generation. */
  retry: string | null;
  left: number;
};

/** Why a call got no answer: the token was not accepted, or the call failed. */
export type NoAnswer = "signed-out" | "failed";

/**
 * Takes one generation. A `retry` key that is still good uses the second try
 * of an earlier one and takes nothing new.
 */
export async function claimGeneration(
  database: Database,
  token: string,
  retry: string | null,
): Promise<Claim | NoAnswer> {
  const answer = await callAsPlayer(database, token, "claim_generation", { retry });
  if (typeof answer === "string") return answer;
  const claimed = answer.value;
  if (!isJsonObject(claimed) || typeof claimed.left !== "number") return "failed";
  return {
    claim: typeof claimed.claim === "string" ? claimed.claim : null,
    retry: typeof claimed.retry === "string" ? claimed.retry : null,
    left: claimed.left,
  };
}

/** Gives a generation back. Comes back as how many are left. */
export function returnGeneration(
  database: Database,
  token: string,
  claim: string,
): Promise<number | NoAnswer> {
  return callForCount(database, token, "return_generation", { claim });
}

/** How many generations the player has left this month. */
export function generationsLeft(
  database: Database,
  token: string,
): Promise<number | NoAnswer> {
  return callForCount(database, token, "generations_left", {});
}

async function callForCount(
  database: Database,
  token: string,
  name: string,
  args: Record<string, string>,
): Promise<number | NoAnswer> {
  const answer = await callAsPlayer(database, token, name, args);
  if (typeof answer === "string") return answer;
  return typeof answer.value === "number" ? answer.value : "failed";
}

/**
 * Calls the database function `name` with the player's token.
 *
 * What the function returned is wrapped as `{ value }`, so it can never be
 * mistaken for one of the two "no answer" words.
 */
async function callAsPlayer(
  database: Database,
  token: string,
  name: string,
  args: Record<string, string | null>,
): Promise<{ value: unknown } | NoAnswer> {
  let response: Response;
  try {
    response = await fetch(`${database.url}/rest/v1/rpc/${name}`, {
      method: "POST",
      headers: {
        apikey: database.publishableKey,
        authorization: `Bearer ${token}`,
        "content-type": "application/json",
      },
      body: JSON.stringify(args),
    });
  } catch {
    return "failed";
  }
  // A token that has run out, or was never one.
  if (response.status === 401 || response.status === 403) return "signed-out";
  if (!response.ok) return "failed";
  return { value: await readJson(response) };
}
