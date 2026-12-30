import type { Segment } from "../api/types.ts";

/** Finds the same words as the server: whole ones, and with the same capitals. */
export function mentions(text: string, written: string): boolean {
  const word = written.replace(/[\\^$.*+?()[\]{}|]/g, "\\$&");
  return new RegExp(`(?<![\\p{L}\\p{M}\\p{N}])${word}(?![\\p{L}\\p{M}\\p{N}])`, "u").test(text);
}

/** The lines that a pronunciation is for. */
export const linesWith = (segments: Segment[], written: string) =>
  segments.filter((segment) => segment.kind === "speech" && mentions(segment.text, written));
