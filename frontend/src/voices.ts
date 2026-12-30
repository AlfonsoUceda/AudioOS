import type { Speaker } from "./api/types.ts";

/** How many speakers have a colour of their own. See the [data-voice] rules in styles/base.css. */
const COLOURS = 7;

/**
 * The colour of a speaker, as a value for the data-voice attribute.
 * It goes by when speakers were added, so a new one never changes the colours of the others.
 * Those past the last colour, and lines without a speaker, are grey.
 */
export function voiceOf(speakers: Speaker[], id: string | null): string {
  const speaker = speakers.find((item) => item.id === id);
  if (!speaker) return "none";
  const earlier = speakers.filter(
    ({ created_at, id: other }) =>
      created_at < speaker.created_at || (created_at === speaker.created_at && other < speaker.id),
  ).length;
  return earlier < COLOURS ? String(earlier) : "none";
}
