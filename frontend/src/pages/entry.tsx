import type { ReactNode } from "react";

const LINES = [
  { voice: 0, name: "Ana", text: "The harbour opens at six." },
  { voice: 1, name: "Tomás", text: "Bring a coat, the wind is up." },
  { voice: 2, name: "Ines", text: "Tickets are free on Sunday." },
  { voice: 4, name: "Marek", text: "Next ferry, ten minutes." },
];
const BARS = 90;

/** Made-up speech: words of different lengths, each louder in the middle. */
const bars = (seed: number) =>
  Array.from({ length: BARS }, (_, index) => {
    const word = Math.abs(Math.sin((index / BARS) * Math.PI * (4 + (seed % 3)) + seed));
    const syllable = 0.55 + 0.45 * Math.sin(index * 1.7 + seed * 2);
    return Math.max(0.04, word * syllable);
  });

const path = (seed: number) =>
  bars(seed)
    .map(
      (height, index) =>
        `M${index * 4 + 1} ${(20 - height * 19).toFixed(1)}V${(20 + height * 19).toFixed(1)}`,
    )
    .join("");

const ART = (
  <div className="entry-art" aria-hidden="true">
    {LINES.map(({ voice, name, text }) => (
      <div key={text} className="entry-line" data-voice={voice}>
        <span>
          <i className="voice-dot" /> {name}
        </span>
        <q>{text}</q>
        <svg viewBox={`0 0 ${BARS * 4} 40`} preserveAspectRatio="none" aria-hidden="true">
          <path d={path(voice + 1)} stroke="currentColor" strokeWidth="2" strokeLinecap="round" />
        </svg>
      </div>
    ))}
  </div>
);

/** For the pages before a workspace: what to do on the left, and what AudioOS is about on the right. */
export const EntryPage = ({ children }: { children: ReactNode }) => (
  <div className="entry">
    <main className="sign-in">{children}</main>
    {ART}
  </div>
);
