import { type FormEvent, useEffect, useState } from "react";
import { useCreateSegment, useDiscardTrack, useMoveTrack, useUpdateTrack } from "../api/queries.ts";
import type { Speaker, Track } from "../api/types.ts";
import { ErrorNote, MoveButtons } from "../components.tsx";
import { describeEffects, EffectsEditor } from "./effects-editor.tsx";
import { useCanEdit } from "./permissions.ts";
import { type Destination, SegmentRow } from "./segment-row.tsx";
import { SpeakerSelect } from "./speaker-select.tsx";

interface Props {
  projectId: string;
  tracks: Track[];
  index: number;
  speakers: Speaker[];
}

export function TrackSection({ projectId, tracks, index, speakers }: Props) {
  const track = tracks[index] as Track;
  const above = tracks[index - 1];
  const below = tracks[index + 1];
  const count = track.segments.length;
  const canEdit = useCanEdit();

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
          <EffectsEditor projectId={projectId} target="track" holder={track} title="Track effects" />
        </>
      ) : (
        <>
          <h2 className="track-head">{track.name}</h2>
          {track.effects.length > 0 && (
            <p className="muted">{describeEffects(track.effects, "Track effects")}</p>
          )}
        </>
      )}
      <ol>
        {track.segments.map((segment, at) => (
          <SegmentRow
            key={segment.id}
            projectId={projectId}
            segment={segment}
            speakers={speakers}
            up={up(at)}
            down={down(at)}
          />
        ))}
      </ol>
      {canEdit && <NewSegment projectId={projectId} track={track} speakers={speakers} />}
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
    else if (next !== track.name) update.mutate(next);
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
      <button type="button" className="quiet" disabled={discard.isPending} onClick={() => discard.mutate()}>
        Remove track
      </button>
      <ErrorNote error={update.error ?? move.error ?? discard.error} />
    </div>
  );
}

interface NewSegmentProps {
  projectId: string;
  track: Track;
  speakers: Speaker[];
}

function NewSegment({ projectId, track, speakers }: NewSegmentProps) {
  const create = useCreateSegment(projectId, track.id);
  const [text, setText] = useState("");
  const [chosen, setChosen] = useState<string | null>();
  // Until one is chosen, continue with the last speaker of the track.
  const speakerId =
    chosen !== undefined ? chosen : (track.segments.at(-1)?.speaker_id ?? speakers[0]?.id ?? null);

  const submit = (event: FormEvent) => {
    event.preventDefault();
    create.mutate({ text, speaker_id: speakerId }, { onSuccess: () => setText("") });
  };

  return (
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
      />
      <button type="submit" disabled={create.isPending || text.trim() === ""}>
        Add segment
      </button>
      <ErrorNote error={create.error} />
    </form>
  );
}
