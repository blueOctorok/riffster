/** A JSON object whose values have not been looked at yet. */
export type JsonObject = Record<string, unknown>;

/**
 * True when `value` is a JSON object, and not a list or null.
 *
 * `response.json()` hands back anything at all. Narrowing it through this
 * keeps what arrives from outside typed as `unknown` until it is checked.
 */
export function isJsonObject(value: unknown): value is JsonObject {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

/** The body of `response` as JSON, or null when it is not JSON. */
export async function readJson(response: Response | Request): Promise<unknown> {
  try {
    return await response.json();
  } catch {
    return null;
  }
}
