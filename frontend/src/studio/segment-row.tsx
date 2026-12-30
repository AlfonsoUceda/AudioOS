import { useEffect, useState } from "react";
import { isRunning, useDiscardSegment, useGenerate, useUpdateSegment } from "../api/queries.ts";
import type { Segment, Speaker } from "../api/types.ts";
import { ErrorNote } from "../components.tsx";
import { SpeakerSelect } from "./speaker-select.tsx";
import { Waveform } from "./waveform.tsx";

function status(segment: Segment): { tone: string; label: string } {
  if (isRunning(segment)) return { tone: "running", label: "Generating" };
  if (segment.latest_generation?.status === "failed") return { tone: "failed", label: "Generation failed" };
  if (segment.audio_status === "stale") return { tone: "stale", label: "Audio out of date" };
  if (segment.audio_status === "current") return { tone: "current", label: "Up to date" };
  return { tone: "missing", label: "No audio" };
}

interface Props {
  projectId: string;
  segment: Segment;
  speakers: Speaker[];
}

export function SegmentRow({ projectId, segment, speakers }: Props) {
  const update = useUpdateSegment(projectId, segment.id);
  const discard = useDiscardSegment(projectId, segment.id);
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
      {segment.asset_id && (
        <Waveform key={segment.asset_id} segmentId={segment.id} assetId={segment.asset_id} />
      )}
      {segment.latest_generation?.status === "failed" && (
        <p className="error">{segment.latest_generation.error?.message}</p>
      )}
      <ErrorNote error={update.error ?? generate.error ?? discard.error} />
    </li>
  );
}
