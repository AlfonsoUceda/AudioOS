import { type FormEvent, useState } from "react";
import { useCreateSegment } from "../api/queries.ts";
import type { Speaker, Track } from "../api/types.ts";
import { ErrorNote } from "../components.tsx";
import { SegmentRow } from "./segment-row.tsx";
import { SpeakerSelect } from "./speaker-select.tsx";

interface Props {
  projectId: string;
  track: Track;
  speakers: Speaker[];
}

export function TrackSection({ projectId, track, speakers }: Props) {
  return (
    <section className="track" aria-label={track.name}>
      <h2>{track.name}</h2>
      <ol>
        {track.segments.map((segment) => (
          <SegmentRow key={segment.id} projectId={projectId} segment={segment} speakers={speakers} />
        ))}
      </ol>
      <NewSegment projectId={projectId} track={track} speakers={speakers} />
    </section>
  );
}

function NewSegment({ projectId, track, speakers }: Props) {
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
