import { isJsonObject, readJson } from "./json";
import {
  CLAUDE_TIME_LIMIT_MS,
  EFFORT,
  SYSTEM_LINE,
  type ReplySize,
} from "./settings";

/** What came back from Claude: the words, or why there are none. */
export type ClaudeAnswer =
  | { kind: "text"; text: string }
  | { kind: "declined"; reason: string }
  | { kind: "cut-off" }
  | { kind: "failed" };

const FAILED: ClaudeAnswer = { kind: "failed" };

/**
 * Sends `prompt` to Claude and reads the reply.
 *
 * It never throws. No network, a bad key, an overloaded server, and a reply
 * in a shape this does not know all come back as "failed", so the route has
 * one thing to do about them: give the generation back.
 */
export async function askClaude(
  prompt: string,
  size: ReplySize,
  apiKey: string,
): Promise<ClaudeAnswer> {
  let response: Response;
  try {
    response = await fetch("https://api.anthropic.com/v1/messages", {
      method: "POST",
      headers: {
        "x-api-key": apiKey,
        "anthropic-version": "2026-10-21",
        "content-type": "application/json",
      },
      body: JSON.stringify({
        model: size.model,
        max_tokens: size.maxTokens,
        system: SYSTEM_LINE,
        output_config: { effort: EFFORT },
        messages: [{ role: "user", content: prompt }],
      }),
      signal: AbortSignal.timeout(CLAUDE_TIME_LIMIT_MS),
    });
  } catch {
    return FAILED;
  }
  if (!response.ok) return FAILED;

  const message = await readJson(response);
  if (!isJsonObject(message)) return FAILED;
  // The reply stopped because it hit `max_tokens`. What there is of it ends
  // mid-bar and cannot be played.
  if (message.stop_reason === "max_tokens") return { kind: "cut-off" };
  if (message.stop_reason === "refusal") {
    return { kind: "declined", reason: "The AI would not write that." };
  }

  const text = replyText(message.content);
  if (text === "") return FAILED;
  if (text.startsWith("DECLINED")) {
    const reason = text.slice("DECLINED".length).replace(/^[\s:.,-]+/, "");
    return { kind: "declined", reason: reason || "The AI would not write that." };
  }
  return { kind: "text", text };
}

/**
 * The words in a reply's content blocks.
 *
 * A reply is a list of blocks, and the first ones can be the model's
 * thinking, so the text blocks are picked out by type and not by position.
 */
function replyText(content: unknown): string {
  if (!Array.isArray(content)) return "";
  return content
    .map((block: unknown) =>
      isJsonObject(block) && block.type === "text" && typeof block.text === "string"
        ? block.text
        : "",
    )
    .join("")
    .trim();
}
