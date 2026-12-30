import type { CSSProperties, MouseEvent } from "react";
import type { Speaker } from "../api/types.ts";
import { ErrorNote } from "../components.tsx";
import { voiceOf } from "../voices.ts";
import type { Clip, Lane } from "./layout.ts";
import { useOutline } from "./peaks.ts";
import { usePlayer } from "./player.ts";
import { useProjectPlayback } from "./project-playback.ts";

const STEPS = [0.5, 1, 2, 5, 10, 15, 30, 60, 120, 300, 600];

/** Round marks, at most ten of them unless there is room for more. */
export function rulerMarks(seconds: number, most = 10): number[] {
  const step = STEPS.find((size) => seconds / size <= most) ?? Math.ceil(seconds / most);
  return Array.from({ length: Math.floor(seconds / step) + 1 }, (_, index) => index * step);
}

interface TimelineProps {
  lanes: Lane[];
  durationMs: number;
  speakers: Speaker[];
  /** 1 fits the whole project in view. */
  zoom: number;
}

export function Timeline({ lanes, durationMs, speakers, zoom }: TimelineProps) {
  const error = useProjectPlayback(lanes.flatMap((lane) => lane.clips));
  const playProject = usePlayer((player) => player.playProject);
  const seconds = durationMs / 1000;
  if (seconds === 0) return null;

  const percent = (ms: number) => `${(ms / durationMs) * 100}%`;
  const seek = (event: MouseEvent<HTMLElement>) => {
    const { left, width } = event.currentTarget.getBoundingClientRect();
    playProject(Math.min(Math.max((event.clientX - left) / width, 0), 0.999) * seconds);
  };

  return (
    <section className="timeline" aria-label="Timeline">
      <div className="timeline-grid" style={{ "--zoom": zoom } as CSSProperties}>
        <span className="ruler-corner" />
        {/* Keyboard users can start from any clip below. */}
        <button type="button" className="ruler" onClick={seek} tabIndex={-1} aria-hidden="true">
          {rulerMarks(seconds, 10 * zoom).map((mark) => (
            <span key={mark} style={{ left: percent(mark * 1000) }}>
              {formatMark(mark)}
            </span>
          ))}
        </button>
        {lanes.map((lane) => (
          <LaneRow
            key={lane.trackId}
            lane={lane}
            speakers={speakers}
            percent={percent}
            onPlay={playProject}
          />
        ))}
        <Playhead seconds={seconds} />
      </div>
      <ErrorNote error={error} />
    </section>
  );
}

const formatMark = (mark: number) =>
  mark < 60 ? `${mark}s` : `${Math.floor(mark / 60)}:${String(mark % 60).padStart(2, "0")}`;

interface LaneProps {
  lane: Lane;
  speakers: Speaker[];
  percent: (ms: number) => string;
  onPlay: (from: number) => void;
}

function LaneRow({ lane, speakers, percent, onPlay }: LaneProps) {
  const label = (clip: Clip) => `Play from “${clip.segment.text}”`;
  return (
    <>
      <span className="lane-name" title={lane.name}>
        <span>{lane.name}</span>
        {lane.silent > 0 && <small className="muted">{lane.silent} without audio</small>}
      </span>
      <div className="lane">
        {lane.clips.map((clip) => (
          <button
            type="button"
            key={clip.segment.id}
            className="clip"
            data-voice={voiceOf(speakers, clip.segment.speaker_id)}
            data-tone={clip.segment.audio_status}
            style={{ left: percent(clip.startMs), width: percent(clip.durationMs) }}
            aria-label={label(clip)}
            title={clip.segment.text}
            onClick={() => onPlay(clip.startMs / 1000)}
          >
            <span>{clip.segment.text}</span>
            <Outline assetId={clip.assetId} />
          </button>
        ))}
      </div>
    </>
  );
}

function Outline({ assetId }: { assetId: string }) {
  const path = useOutline(assetId);
  if (!path) return null;
  return (
    <svg viewBox="0 0 160 2" preserveAspectRatio="none" aria-hidden="true">
      <path d={path} fill="currentColor" />
    </svg>
  );
}

function Playhead({ seconds }: { seconds: number }) {
  const position = usePlayer((player) => (player.source?.kind === "project" ? player.elapsed : null));
  if (position === null) return null;
  return (
    <div className="playhead-area" aria-hidden="true">
      <div className="playhead" style={{ "--at": `${(position / seconds) * 100}%` } as CSSProperties} />
    </div>
  );
}
