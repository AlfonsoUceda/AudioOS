import { Play, Square, ZoomIn, ZoomOut } from "lucide-react";
import { useEffect, useState } from "react";
import type { Speaker } from "../api/types.ts";
import { IconButton } from "../components.tsx";
import type { Lane } from "./layout.ts";
import { usePlayer } from "./player.ts";
import { Timeline } from "./timeline.tsx";
import { formatDuration } from "./waveform.tsx";

const ZOOMS = [1, 2, 4, 8, 16];

interface DockProps {
  lanes: Lane[];
  durationMs: number;
  speakers: Speaker[];
}

/** Playback of the whole project, always within reach at the bottom of the studio. */
export function Dock({ lanes, durationMs, speakers }: DockProps) {
  const [level, setLevel] = useState(0);
  const playing = usePlayer((player) => player.source?.kind === "project");
  const silent = durationMs === 0;
  useSpaceBar(silent);

  return (
    <footer className="dock">
      <div className="transport">
        <div>
          <button
            type="button"
            className="play primary"
            aria-label={playing ? "Stop" : "Play project"}
            title={playing ? "Stop (Space)" : "Play project (Space)"}
            disabled={silent}
            onClick={toggleProject}
          >
            {playing ? <Square size={15} fill="currentColor" /> : <Play size={18} fill="currentColor" />}
          </button>
          <Timecode seconds={durationMs / 1000} />
        </div>
        {!silent && (
          <div className="zoom">
            <IconButton label="Zoom out" disabled={level === 0} onClick={() => setLevel(level - 1)}>
              <ZoomOut size={16} />
            </IconButton>
            <IconButton
              label="Zoom in"
              disabled={level === ZOOMS.length - 1}
              onClick={() => setLevel(level + 1)}
            >
              <ZoomIn size={16} />
            </IconButton>
          </div>
        )}
      </div>
      {silent && <p className="dock-empty">Lines appear here on a timeline once they have audio.</p>}
      <Timeline lanes={lanes} durationMs={durationMs} speakers={speakers} zoom={ZOOMS[level] as number} />
    </footer>
  );
}

function toggleProject() {
  const { source, stop, playProject } = usePlayer.getState();
  if (source?.kind === "project") stop();
  else playProject();
}

/** The space bar plays and stops, unless it means something to what has the focus. */
function useSpaceBar(disabled: boolean) {
  useEffect(() => {
    if (disabled) return;
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key !== " " || event.repeat || event.defaultPrevented) return;
      if (
        event.target instanceof Element &&
        event.target.closest("input, textarea, select, button, a, summary")
      )
        return;
      event.preventDefault();
      toggleProject();
    };
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, [disabled]);
}

function Timecode({ seconds }: { seconds: number }) {
  const elapsed = usePlayer((player) => (player.source?.kind === "project" ? player.elapsed : 0));
  return (
    <div className="timecode">
      <strong>{formatDuration(elapsed)}</strong>
      <span className="muted">of {formatDuration(seconds)}</span>
    </div>
  );
}
