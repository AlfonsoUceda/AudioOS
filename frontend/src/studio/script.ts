/** A line of a pasted script. */
export interface Line {
  /** The name in front of it, or of the last line that had one. Null before the first name. */
  name: string | null;
  text: string;
}

export const sameName = (a: string, b: string) =>
  a.localeCompare(b, undefined, { sensitivity: "accent" }) === 0;

// Up to four words, a stage direction, and a colon that is not part of a time such as 10:30.
const NAMED =
  /^\*{0,2}(\p{L}[^\s:.,;!?()*]*(?: [^\s:.,;!?()*]+){0,3})(?: ?\([^)]*\))? ?\*{0,2}:\*{0,2}(?:\s+(.*))?$/u;

/**
 * Reads one line of speech per line of text, and names such as `Ana: Good morning.` Directions in
 * brackets after a name are left out, because nobody should say them. `words` are not names, so
 * lines that start with them are kept whole.
 */
export function readScript(script: string, words: string[] = []): Line[] {
  const lines: Line[] = [];
  let name: string | null = null;
  for (const raw of script.split("\n")) {
    const text = raw.trim();
    const [, found, rest] = NAMED.exec(text) ?? [];
    if (found && !words.some((word) => sameName(word, found))) {
      // The first spelling counts, so ANA and Ana are one person.
      const known = lines.find((line) => line.name && sameName(line.name, found))?.name;
      name = known ?? found;
      if (rest?.trim()) lines.push({ name, text: rest.trim() });
    } else if (text) lines.push({ name, text });
  }
  return lines;
}

/** Everything that looks like a name, in order. */
export function namesIn(script: string): string[] {
  const names: string[] = [];
  for (const raw of script.split("\n")) {
    const found = NAMED.exec(raw.trim())?.[1];
    if (found && !names.some((name) => sameName(name, found))) names.push(found);
  }
  return names;
}
