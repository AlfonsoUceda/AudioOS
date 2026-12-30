import { useEffect, useState } from "react";
import { GAP_MS } from "./layout.ts";

const MAX_SECONDS = 3600;
const shownAs = (ms: number | null) => (ms === null ? "" : String(ms / 1000));

interface Props {
  /** All tracks start together, so the pause before the first segment is when its track starts. */
  first: boolean;
  value: number | null;
  onChange: (ms: number | null) => void;
}

/** The silence before a segment, in seconds. Empty means the usual one. */
export function PauseField({ first, value, onChange }: Props) {
  const [shown, setShown] = useState(shownAs(value));
  useEffect(() => setShown(shownAs(value)), [value]);

  const commit = () => {
    const seconds = Number.parseFloat(shown);
    const next = Number.isNaN(seconds)
      ? null
      : Math.round(Math.min(Math.max(seconds, 0), MAX_SECONDS) * 1000);
    setShown(shownAs(next));
    if (next !== value) onChange(next);
  };

  return (
    <label className="pause">
      <span>{first ? "Starts at" : "Pause before"}</span>
      <input
        type="number"
        min={0}
        max={MAX_SECONDS}
        step={0.05}
        placeholder={first ? "0" : String(GAP_MS / 1000)}
        value={shown}
        onChange={(event) => setShown(event.target.value)}
        onBlur={commit}
        onKeyDown={(event) => event.key === "Enter" && commit()}
      />
      <span>s</span>
    </label>
  );
}

export const describePause = (first: boolean, ms: number) =>
  first ? `Starts at ${ms / 1000} s` : `Pause before: ${ms / 1000} s`;
