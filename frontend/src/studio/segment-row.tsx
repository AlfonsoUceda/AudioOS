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
import { describeEffects, EffectsEditor } from "./effects-editor.tsx";
import { useCanEdit } from "./permissions.ts";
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
  const canEdit = useCanEdit();

  // Follow changes made elsewhere, such as a restored revision.
  useEffect(() => setText(segment.text), [segment.text]);

  const save = () => {
    if (text.trim() === "") setText(segment.text);
    else if (text !== segment.text) update.mutate({ text });
  };

  return (
    <li className="segment" data-tone={tone}>
      <div className="segment-head">
        {canEdit ? (
          <SpeakerSelect
            speakers={speakers}
            value={segment.speaker_id}
            onChange={(speaker_id) => update.mutate({ speaker_id })}
          />
        ) : (
          <span>{speakers.find((speaker) => speaker.id === segment.speaker_id)?.name ?? "No speaker"}</span>
        )}
        <span className="status">{label}</span>
        {canEdit && (
          <>
            {" "}
            <button
              type="button"
              onClick={() => generate.mutate(segment.id)}
              disabled={!segment.speaker_id || isRunning(segment) || generate.isPending}
              title={segment.speaker_id ? undefined : "Choose a speaker first"}
            >
              {segment.asset_id ? "Regenerate" : "Generate"}
            </button>
            <MoveButtons up={up} down={down} disabled={move.isPending} onMove={move.mutate} />
          </>
        )}
        <button
          type="button"
          className="quiet"
          aria-expanded={showTakes}
          onClick={() => setShowTakes(!showTakes)}
        >
          Takes
        </button>
        {canEdit && (
          <button
            type="button"
            className="quiet"
            onClick={() => discard.mutate()}
            disabled={discard.isPending}
          >
            Remove
          </button>
        )}
      </div>
      {canEdit ? (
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
      ) : (
        <p className="segment-text">{segment.text}</p>
      )}
      {segment.asset_id && <SegmentAudio segment={segment} original={segment.asset_id} />}
      {canEdit ? (
        <EffectsEditor projectId={projectId} target="segment" holder={segment} />
      ) : (
        segment.effects.length > 0 && <p className="muted">{describeEffects(segment.effects)}</p>
      )}
      {showTakes && <Takes projectId={projectId} segment={segment} />}
      {segment.latest_generation?.status === "failed" && (
        <p className="error">{segment.latest_generation.error?.message}</p>
      )}
      <ErrorNote error={update.error ?? generate.error ?? move.error ?? discard.error} />
    </li>
  );
}

/** The audio with its effects and its track's, and a switch to compare it with the original. */
function SegmentAudio({ segment, original }: { segment: Segment; original: string }) {
  const [bypassed, setBypassed] = useState(false);
  const { status, asset_id, error } = segment.playback;
  const assetId = bypassed || status === "failed" ? original : asset_id;

  return (
    <>
      {assetId ? (
        <Waveform key={assetId} id={segment.id} assetId={assetId} />
      ) : (
        <p className="muted applying" role="status">
          Applying effects
        </p>
      )}
      {asset_id !== original && status !== "failed" && (
        <label className="check">
          <input type="checkbox" checked={bypassed} onChange={(event) => setBypassed(event.target.checked)} />
          Hear without effects
        </label>
      )}
      {error && <p className="error">{error.message} You are hearing the original.</p>}
    </>
  );
}
