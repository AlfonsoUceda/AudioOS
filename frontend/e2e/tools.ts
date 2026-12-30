import type { Page } from "@playwright/test";

export type Tool = "Assistant" | "Speakers" | "Workflows" | "Export" | "History";

/** The studio shows one tool at a time. */
export const openTool = (page: Page, name: Tool) => page.getByRole("tab", { name }).click();

/** A WAV file with a quiet tone, to upload. */
export function wavTone(seconds: number): Buffer<ArrayBuffer> {
  const rate = 8000;
  const file = Buffer.alloc(44 + seconds * rate * 2);
  file.write("RIFF", 0);
  file.writeUInt32LE(file.length - 8, 4);
  file.write("WAVEfmt ", 8);
  file.writeUInt32LE(16, 16);
  file.writeUInt16LE(1, 20); // PCM
  file.writeUInt16LE(1, 22); // Mono
  file.writeUInt32LE(rate, 24);
  file.writeUInt32LE(rate * 2, 28);
  file.writeUInt16LE(2, 32);
  file.writeUInt16LE(16, 34);
  file.write("data", 36);
  file.writeUInt32LE(file.length - 44, 40);
  for (let index = 0; index < seconds * rate; index++)
    file.writeInt16LE(Math.round(6000 * Math.sin((index * 2 * Math.PI * 220) / rate)), 44 + index * 2);
  return file;
}
