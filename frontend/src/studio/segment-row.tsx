import { useEffect, useState } from "react";
import {
  isRunning,
  useDiscardSegment,
  useGenerate,
  useMoveSegment,
  useUpdateSegment,
} from "../api/queries.ts";
import type { Segment, Speaker } from "../api/types.ts";
import { ErrorNote, MoveButtons } from "../components.tsx";
import { SpeakerSelect } from "./speaker-select.tsx";
import { Takes } from "./takes.tsx";
import { Waveform } from "./waveform.tsx";

function status(segment: Segment): { tone: string; label: string } {
  if (isRunning(segment)) return { tone: "running", label: "Generating" };
  if (segment.latest_generation?.status === "failed") return { tone: "failed", label: "Generation failed" };
  if (segment.audio_status === "stale") return { tone: "stale", label: "Audio out of date" };
  if (segment.audio_status === "current") return { tone: "current", label: "Up to date" };
  return { tone: "missing", label: "No audio" };
}

export interface Destination {
  track_id: string;
  position: number;
}

interface Props {
  projectId: string;
  segment: Segment;
  speakers: Speaker[];
  /** Where moving up or down leads. Past the edge of a track, it is the neighbouring track. */
  up: Destination | null;
  down: Destination | null;
}

export function SegmentRow({ projectId, segment, speakers, up, down }: Props) {
  const update = useUpdateSegment(projectId, segment.id);
  const discard = useDiscardSegment(projectId, segment.id);
  const move = useMoveSegment(projectId, segment.id);
  const [showTakes, setShowTakes] = useState(false);
  const generate = useGenerate(projectId);
  const [text, setText] = useState(segment.text);
  const { tone, label } = status(segment);

  // Follow changes made elsewhere, such as a restored revision.
  useEffect(() => setText(segment.text), [segment.text]);

  const save = () => {
    if (text.trim() === "") setText(segment.text);
    else if (text !== segment.text) update.mutate({ text });
  };

  return (
    <li className="segment" data-tone={tone}>
      <div className="segment-head">
        <SpeakerSelect
          speakers={speakers}
          value={segment.speaker_id}
          onChange={(speaker_id) => update.mutate({ speaker_id })}
        />
        <span className="status">{label}</span>
        <button
          type="button"
          onClick={() => generate.mutate(segment.id)}
          disabled={!segment.speaker_id || isRunning(segment) || generate.isPending}
          title={segment.speaker_id ? undefined : "Choose a speaker first"}
        >
          {segment.asset_id ? "Regenerate" : "Generate"}
        </button>
        <MoveButtons up={up} down={down} disabled={move.isPending} onMove={move.mutate} />
        <button
          type="button"
          className="quiet"
          aria-expanded={showTakes}
          onClick={() => setShowTakes(!showTakes)}
        >
          Takes
        </button>
        <button type="button" className="quiet" onClick={() => discard.mutate()} disabled={discard.isPending}>
          Remove
        </button>
      </div>
      <textarea
        aria-label="Segment text"
        value={text}
        maxLength={10_000}
        rows={1}
        onChange={(event) => setText(event.target.value)}
        onBlur={save}
        onKeyDown={(event) => {
          if (event.key === "Escape") setText(segment.text);
          if (event.key === "Enter" && (event.metaKey || event.ctrlKey)) event.currentTarget.blur();
        }}
      />
      {segment.playback.asset_id && (
        <Waveform key={segment.playback.asset_id} id={segment.id} assetId={segment.playback.asset_id} />
      )}
      {segment.playback.status === "processing" && <p className="muted">Applying effects</p>}
      {segment.playback.status === "failed" && <p className="error">{segment.playback.error?.message}</p>}
      {showTakes && <Takes projectId={projectId} segment={segment} />}
      {segment.latest_generation?.status === "failed" && (
        <p className="error">{segment.latest_generation.error?.message}</p>
      )}
      <ErrorNote error={update.error ?? generate.error ?? move.error ?? discard.error} />
    </li>
  );
}
