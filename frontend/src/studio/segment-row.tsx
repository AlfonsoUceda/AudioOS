import {
  AudioLines,
  Check,
  CircleAlert,
  CircleDashed,
  Layers,
  ListPlus,
  LoaderCircle,
  type LucideIcon,
  RefreshCw,
  Trash2,
  TriangleAlert,
} from "lucide-react";
import { type ReactNode, useEffect, useRef, useState } from "react";
import {
  isRunning,
  useDiscardSegment,
  useGenerate,
  useMoveSegment,
  useUpdateSegment,
} from "../api/queries.ts";
import type { Segment, Speaker } from "../api/types.ts";
import { ErrorNote, IconButton, MoveButtons } from "../components.tsx";
import { voiceOf } from "../voices.ts";
import { describeEffects, EffectsEditor } from "./effects-editor.tsx";
import type { Clip } from "./layout.ts";
import { describePause, PauseField } from "./pause-field.tsx";
import { useCanEdit } from "./permissions.ts";
import { useIsSounding } from "./player.ts";
import { SpeakerName, SpeakerSelect } from "./speaker-select.tsx";
import { Takes } from "./takes.tsx";
import { Waveform } from "./waveform.tsx";

function status(segment: Segment): { tone: string; label: string; Icon: LucideIcon } {
  if (isRunning(segment)) return { tone: "running", label: "Generating", Icon: LoaderCircle };
  if (segment.latest_generation?.status === "failed")
    return { tone: "failed", label: "Generation failed", Icon: TriangleAlert };
  if (segment.audio_status === "stale")
    return { tone: "stale", label: "Audio out of date", Icon: CircleAlert };
  if (segment.audio_status === "current") return { tone: "current", label: "Up to date", Icon: Check };
  return { tone: "missing", label: "No audio", Icon: CircleDashed };
}

export interface Destination {
  track_id: string;
  position: number;
}

interface Props {
  projectId: string;
  segment: Segment;
  /** Whether its track starts with it. */
  first: boolean;
  speakers: Speaker[];
  /** Where moving up or down leads. Past the edge of a track, it is the neighbouring track. */
  up: Destination | null;
  down: Destination | null;
  /** Opens the way to write lines after this one. */
  onAddBelow: () => void;
  /** Its place on the timeline, once it has audio. */
  clip?: Clip | undefined;
}

export function SegmentRow({ projectId, segment, first, speakers, up, down, onAddBelow, clip }: Props) {
  const update = useUpdateSegment(projectId, segment.id);
  const discard = useDiscardSegment(projectId, segment.id);
  const move = useMoveSegment(projectId, segment.id);
  const [showTakes, setShowTakes] = useState(false);
  const generate = useGenerate(projectId);
  const [text, setText] = useState(segment.text);
  const { tone, label, Icon } = status(segment);
  const canEdit = useCanEdit();
  const voice = voiceOf(speakers, segment.speaker_id);
  const sounding = useIsSounding(clip);
  const row = useRef<HTMLLIElement>(null);

  // Keep the line that is being spoken in view.
  useEffect(() => {
    if (sounding) row.current?.scrollIntoView({ block: "nearest" });
  }, [sounding]);

  // Follow changes made elsewhere, such as a restored revision.
  useEffect(() => setText(segment.text), [segment.text]);

  const save = () => {
    if (text.trim() === "") setText(segment.text);
    else if (text !== segment.text) update.mutate({ text });
  };

  const isSpeech = segment.kind !== "audio";

  return (
    <li
      ref={row}
      className="segment"
      data-kind={segment.kind}
      data-tone={tone}
      data-voice={voice}
      data-sounding={sounding || undefined}
    >
      {!isSpeech ? (
        <span className="speaker">
          <AudioLines size={16} aria-hidden="true" />
          Audio
        </span>
      ) : canEdit ? (
        <SpeakerSelect
          speakers={speakers}
          value={segment.speaker_id}
          onChange={(speaker_id) => update.mutate({ speaker_id })}
        />
      ) : (
        <SpeakerName speakers={speakers} id={segment.speaker_id} />
      )}
      <div className="segment-body">
        {canEdit ? (
          <textarea
            aria-label={isSpeech ? "Segment text" : "Audio name"}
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
        <SegmentAudio segment={segment} voice={voice}>
          {canEdit ? (
            <>
              <EffectsEditor projectId={projectId} target="segment" holder={segment} />
              <PauseField
                first={first}
                value={segment.pause_before_ms}
                onChange={(pause_before_ms) => update.mutate({ pause_before_ms })}
              />
            </>
          ) : (
            <>
              {segment.effects.length > 0 && (
                <p className="muted facts">{describeEffects(segment.effects)}</p>
              )}
              {segment.pause_before_ms !== null && (
                <p className="muted facts">{describePause(first, segment.pause_before_ms)}</p>
              )}
            </>
          )}
        </SegmentAudio>
        {showTakes && <Takes projectId={projectId} segment={segment} voice={voice} />}
        {segment.latest_generation?.status === "failed" && (
          <p className="error">{segment.latest_generation.error?.message}</p>
        )}
        <ErrorNote error={update.error ?? generate.error ?? move.error ?? discard.error} />
      </div>
      <div className="segment-side">
        {isSpeech && (
          <span className="status">
            <Icon size={15} className={tone === "running" ? "spin" : undefined} aria-hidden="true" />
            <span>{label}</span>
          </span>
        )}
        <div className="segment-actions">
          {canEdit && (
            <>
              {isSpeech && (
                <IconButton
                  label={segment.asset_id ? "Regenerate" : "Generate"}
                  {...(!segment.speaker_id && { title: "Choose a speaker first" })}
                  className={tone === "current" || tone === "running" ? "quiet icon" : "wanted icon"}
                  onClick={() => generate.mutate(segment.id)}
                  disabled={!segment.speaker_id || isRunning(segment) || generate.isPending}
                >
                  <RefreshCw size={16} />
                </IconButton>
              )}
              <MoveButtons up={up} down={down} disabled={move.isPending} onMove={move.mutate} />
              <IconButton label="Add lines below" onClick={onAddBelow}>
                <ListPlus size={16} />
              </IconButton>
            </>
          )}
          {isSpeech && segment.asset_id && (
            <IconButton label="Takes" aria-expanded={showTakes} onClick={() => setShowTakes(!showTakes)}>
              <Layers size={16} />
            </IconButton>
          )}
          {canEdit && (
            <IconButton label="Remove segment" disabled={discard.isPending} onClick={() => discard.mutate()}>
              <Trash2 size={16} />
            </IconButton>
          )}
        </div>
      </div>
    </li>
  );
}

interface AudioProps {
  segment: Segment;
  voice: string;
  /** The effects and the pause, which share a line with the switch that turns them off. */
  children: ReactNode;
}

/** The audio with its effects and its track's, and a switch to compare it with the original. */
function SegmentAudio({ segment, voice, children }: AudioProps) {
  const [bypassed, setBypassed] = useState(false);
  const { status, asset_id, error } = segment.playback;
  const original = segment.asset_id;
  const assetId = bypassed || status === "failed" ? original : asset_id;

  return (
    <>
      {original && assetId && <Waveform key={assetId} id={segment.id} assetId={assetId} voice={voice} />}
      {original && !assetId && (
        <p className="muted applying" role="status">
          <LoaderCircle size={15} className="spin" aria-hidden="true" />
          Applying effects
        </p>
      )}
      <div className="segment-foot">
        {children}
        {original && asset_id !== original && status !== "failed" && (
          <label className="check">
            <input
              type="checkbox"
              checked={bypassed}
              onChange={(event) => setBypassed(event.target.checked)}
            />
            Hear without effects
          </label>
        )}
      </div>
      {error && <p className="error">{error.message} You are hearing the original.</p>}
    </>
  );
}
