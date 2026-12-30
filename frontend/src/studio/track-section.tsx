import { AudioLines, ScrollText, Trash2 } from "lucide-react";
import { type FormEvent, useEffect, useState } from "react";
import { useCreateSegment, useDiscardTrack, useMoveTrack, useUpdateTrack } from "../api/queries.ts";
import type { Speaker, Track } from "../api/types.ts";
import { ErrorNote, IconButton, MoveButtons } from "../components.tsx";
import { AddAudio } from "./add-audio.tsx";
import { AddScript } from "./add-script.tsx";
import { describeEffects, EffectsEditor } from "./effects-editor.tsx";
import type { Clip } from "./layout.ts";
import { useCanEdit } from "./permissions.ts";
import { type Destination, SegmentRow } from "./segment-row.tsx";
import { SpeakerSelect } from "./speaker-select.tsx";

interface Props {
  projectId: string;
  workspaceId: string;
  tracks: Track[];
  index: number;
  speakers: Speaker[];
  /** Where the segments with audio are on the timeline. */
  clips: Clip[];
}

export function TrackSection({ projectId, workspaceId, tracks, index, speakers, clips }: Props) {
  const track = tracks[index] as Track;
  const above = tracks[index - 1];
  const below = tracks[index + 1];
  const count = track.segments.length;
  const canEdit = useCanEdit();
  /** The position of the first new line, while the script dialog is open. */
  const [scriptAt, setScriptAt] = useState<number | null>(null);

  const up = (at: number): Destination | null => {
    if (at > 0) return { track_id: track.id, position: at };
    return above ? { track_id: above.id, position: above.segments.length + 1 } : null;
  };
  const down = (at: number): Destination | null => {
    if (at < count - 1) return { track_id: track.id, position: at + 2 };
    return below ? { track_id: below.id, position: 1 } : null;
  };

  return (
    <section className="track" aria-label={track.name}>
      {canEdit ? (
        <>
          <TrackHeader projectId={projectId} track={track} index={index} count={tracks.length} />
          <div className="track-settings">
            <EffectsEditor projectId={projectId} target="track" holder={track} title="Track effects" />
            {(tracks.length > 1 || track.duck_db > 0) && <Ducking projectId={projectId} track={track} />}
          </div>
        </>
      ) : (
        <>
          <div className="track-head">
            <h2>{track.name}</h2>
          </div>
          {track.effects.length > 0 && (
            <p className="muted">{describeEffects(track.effects, "Track effects")}</p>
          )}
          {track.duck_db > 0 && (
            <p className="muted">Lowered by {track.duck_db} dB while other tracks play</p>
          )}
        </>
      )}
      <div className="lines">
        <ol>
          {track.segments.map((segment, at) => (
            <SegmentRow
              key={segment.id}
              projectId={projectId}
              segment={segment}
              first={at === 0}
              speakers={speakers}
              up={up(at)}
              down={down(at)}
              onAddBelow={() => setScriptAt(at + 2)}
              clip={clips.find((clip) => clip.segment.id === segment.id)}
            />
          ))}
        </ol>
        {canEdit && (
          <NewSegment
            projectId={projectId}
            workspaceId={workspaceId}
            track={track}
            speakers={speakers}
            onAddScript={() => setScriptAt(count + 1)}
          />
        )}
      </div>
      {scriptAt !== null && (
        <AddScript
          projectId={projectId}
          workspaceId={workspaceId}
          track={track}
          speakers={speakers}
          at={scriptAt}
          onClose={() => setScriptAt(null)}
        />
      )}
    </section>
  );
}

interface HeaderProps {
  projectId: string;
  track: Track;
  index: number;
  count: number;
}

function TrackHeader({ projectId, track, index, count }: HeaderProps) {
  const update = useUpdateTrack(projectId, track.id);
  const move = useMoveTrack(projectId, track.id);
  const discard = useDiscardTrack(projectId, track.id);
  const [name, setName] = useState(track.name);
  useEffect(() => setName(track.name), [track.name]);

  const save = () => {
    const next = name.trim();
    if (next === "") setName(track.name);
    else if (next !== track.name) update.mutate({ name: next });
  };

  return (
    <div className="track-head">
      <input
        aria-label="Track name"
        value={name}
        maxLength={200}
        onChange={(event) => setName(event.target.value)}
        onBlur={save}
        onKeyDown={(event) => {
          if (event.key === "Enter") event.currentTarget.blur();
          if (event.key === "Escape") setName(track.name);
        }}
      />
      {/* Positions count from 1. */}
      <MoveButtons
        up={index > 0 ? index : null}
        down={index < count - 1 ? index + 2 : null}
        disabled={move.isPending}
        onMove={move.mutate}
      />
      <IconButton label="Remove track" disabled={discard.isPending} onClick={() => discard.mutate()}>
        <Trash2 size={16} />
      </IconButton>
      <ErrorNote error={update.error ?? move.error ?? discard.error} />
    </div>
  );
}

const DUCKING = [0, 6, 12, 18];

/** Lowers music under a voice. */
function Ducking({ projectId, track }: { projectId: string; track: Track }) {
  const update = useUpdateTrack(projectId, track.id);
  const value = update.isPending ? (update.variables.duck_db ?? track.duck_db) : track.duck_db;
  // Other values can come from the assistant or the API.
  const options = DUCKING.includes(value) ? DUCKING : [...DUCKING, value].sort((a, b) => a - b);

  return (
    <label className="ducking">
      <span>While other tracks play</span>
      <select value={value} onChange={(event) => update.mutate({ duck_db: Number(event.target.value) })}>
        {options.map((db) => (
          <option key={db} value={db}>
            {db === 0 ? "keep the volume" : `lower it by ${db} dB`}
          </option>
        ))}
      </select>
      <ErrorNote error={update.error} />
    </label>
  );
}

interface NewSegmentProps {
  projectId: string;
  workspaceId: string;
  track: Track;
  speakers: Speaker[];
  onAddScript: () => void;
}

function NewSegment({ projectId, workspaceId, track, speakers, onAddScript }: NewSegmentProps) {
  const create = useCreateSegment(projectId, track.id);
  const [text, setText] = useState("");
  const [chosen, setChosen] = useState<string | null>();
  const [adding, setAdding] = useState(false);
  // Until one is chosen, continue with the last speaker of the track.
  const speakerId =
    chosen !== undefined
      ? chosen
      : (track.segments.findLast((segment) => segment.speaker_id)?.speaker_id ?? speakers[0]?.id ?? null);

  const submit = (event: FormEvent) => {
    event.preventDefault();
    create.mutate({ text, speaker_id: speakerId }, { onSuccess: () => setText("") });
  };

  return (
    <div className="track-foot">
      <form className="new-segment" onSubmit={submit}>
        <SpeakerSelect speakers={speakers} value={speakerId} onChange={setChosen} />
        <textarea
          aria-label="New segment text"
          placeholder="Write the next line"
          value={text}
          rows={1}
          maxLength={10_000}
          required
          onChange={(event) => setText(event.target.value)}
          onKeyDown={(event) => {
            if (event.key === "Enter" && (event.metaKey || event.ctrlKey))
              event.currentTarget.form?.requestSubmit();
          }}
        />
        <button type="submit" disabled={create.isPending || text.trim() === ""}>
          Add segment
        </button>
        <ErrorNote error={create.error} />
      </form>
      <div className="more-segments">
        <button type="button" className="quiet" onClick={() => setAdding(true)}>
          <AudioLines size={16} aria-hidden="true" />
          Add an audio file
        </button>
        <button type="button" className="quiet" onClick={onAddScript}>
          <ScrollText size={16} aria-hidden="true" />
          Paste a script
        </button>
      </div>
      {adding && (
        <AddAudio
          projectId={projectId}
          workspaceId={workspaceId}
          track={track}
          onClose={() => setAdding(false)}
        />
      )}
    </div>
  );
}
