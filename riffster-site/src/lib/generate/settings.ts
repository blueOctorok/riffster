/**
 * The knobs for AI generation, in one place.
 *
 * The app sends words and never a model name, so changing a value here and
 * pushing changes it for every copy of the app already downloaded.
 */

/** How much room a reply gets, and which model writes it. */
export type ReplySize = { model: string; maxTokens: number };

/**
 * A lick, a riff, an exercise, a song of up to 32 bars, or a change to one.
 *
 * `maxTokens` covers the model's thinking as well as the reply, so it is a
 * good deal more than the notes need.
 */
export const RIFF: ReplySize = {
  model: "claude-sonnet-5-5",
  maxTokens: 16_000,
};

/**
 * A whole song asked for by name, sized for about 120 bars.
 *
 * If Sonnet's notes are not close enough to the song, change the model here
 * to "claude-opus-5-5". Nothing else needs to change.
 */
export const WHOLE_SONG: ReplySize = {
  model: "claude-sonnet-5-5",
  maxTokens: 32_000,
};

/**
 * How hard the model thinks before it writes. Counting beats into bars needs
 * some thought, and a player is waiting, so this is the middle setting.
 */
export const EFFORT = "medium";

/**
 * Sent with every request, ahead of the app's words. It pins the job to
 * writing music in the app's reply shape, so the route is no use as a free
 * chat. It says nothing about which music may be asked for.
 */
export const SYSTEM_LINE =
  "You write music for a guitar and bass practice app. Reply only in the " +
  "shape the request sets out, or with the word DECLINED and a reason. " +
  "If the request is not for music to play, reply DECLINED.";

/** The longest request the route will pass on, in characters. */
export const LONGEST_PROMPT = 40_000;

/**
 * How long Claude is given, in milliseconds. It is under the route's own
 * limit, so a slow reply is stopped here and the generation is given back,
 * and the route is never cut off with the player's generation spent.
 */
export const CLAUDE_TIME_LIMIT_MS = 280_000;
