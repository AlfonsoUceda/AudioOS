import { Trash2 } from "lucide-react";
import { type FormEvent, useEffect, useState } from "react";
import {
  segmentsOf,
  useDiscardPronunciation,
  useGenerate,
  usePronunciations,
  useSavePronunciation,
} from "../api/queries.ts";
import type { Project, Pronunciation, Speaker, Voice } from "../api/types.ts";
import { ErrorNote, IconButton } from "../components.tsx";
import { useCanEdit } from "./permissions.ts";
import { PreviewButton } from "./preview-button.tsx";
import { linesWith } from "./pronunciation.ts";

interface Props {
  project: Project;
  speakers: Speaker[];
}

/** How voices say names and words. It holds for every project of the workspace. */
export function PronunciationsPanel({ project, speakers }: Props) {
  const workspaceId = project.workspace_id;
  const list = usePronunciations(workspaceId);
  const save = useSavePronunciation(workspaceId);
  const canEdit = useCanEdit();
  const [written, setWritten] = useState("");
  const [spoken, setSpoken] = useState("");
  const segments = segmentsOf(project);
  /** Who says the word in this project, or else anyone with a voice. */
  const voiceFor = (word: string): Voice | undefined => {
    const ids = word ? linesWith(segments, word).map(({ speaker_id }) => speaker_id) : [];
    const known = speakers.find(({ id, voices }) => ids.includes(id) && voices.length > 0);
    return (known ?? speakers.find(({ voices }) => voices.length > 0))?.voices[0];
  };
  const voice = voiceFor(written.trim());

  const submit = (event: FormEvent) => {
    event.preventDefault();
    save.mutate(
      { written, spoken },
      {
        onSuccess: () => {
          setWritten("");
          setSpoken("");
        },
      },
    );
  };

  if (!canEdit && !list.data?.length) return null;
  return (
    <section className="pronunciations" aria-label="Pronunciation">
      <h2>Pronunciation</h2>
      {canEdit && (
        <p className="muted">
          When a voice says a name wrong, write it the way it sounds. The script and the subtitles keep the
          real spelling.
        </p>
      )}
      <ul>
        {list.data?.map((entry) => (
          <Entry key={entry.id} project={project} entry={entry} voice={voiceFor(entry.written)} />
        ))}
      </ul>
      <ErrorNote error={list.error} />
      {canEdit && (
        <form className="stack" onSubmit={submit}>
          <label>
            <span>Written</span>
            <input
              value={written}
              maxLength={100}
              required
              autoComplete="off"
              placeholder="Such as Uceda"
              onChange={(event) => setWritten(event.target.value)}
            />
          </label>
          <div className="with-preview">
            <label>
              <span>Sounds like</span>
              <input
                value={spoken}
                maxLength={200}
                required
                autoComplete="off"
                placeholder="Such as oo-theda"
                onChange={(event) => setSpoken(event.target.value)}
              />
            </label>
            {voice && spoken.trim() && (
              <PreviewButton
                workspaceId={workspaceId}
                label="Hear how it sounds"
                provider={voice.provider}
                voiceId={voice.voice_id}
                text={spoken.trim()}
              />
            )}
          </div>
          <button type="submit" disabled={save.isPending}>
            Add pronunciation
          </button>
          <ErrorNote error={save.error} />
        </form>
      )}
    </section>
  );
}

interface EntryProps {
  project: Project;
  entry: Pronunciation;
  voice: Voice | undefined;
}

function Entry({ project, entry, voice }: EntryProps) {
  const save = useSavePronunciation(project.workspace_id);
  const discard = useDiscardPronunciation(project.workspace_id);
  const generate = useGenerate(project.id);
  const canEdit = useCanEdit();
  const [spoken, setSpoken] = useState(entry.spoken);
  useEffect(() => setSpoken(entry.spoken), [entry.spoken]);
  const lines = linesWith(segmentsOf(project), entry.written).filter(({ speaker_id }) => speaker_id);
  const count = `${lines.length} ${lines.length === 1 ? "line" : "lines"}`;

  const commit = () => {
    const next = spoken.trim();
    if (next === "") setSpoken(entry.spoken);
    else if (next !== entry.spoken) save.mutate({ id: entry.id, spoken: next });
  };

  if (!canEdit) {
    return (
      <li>
        <strong>{entry.written}</strong> <span className="muted">sounds like {entry.spoken}</span>
      </li>
    );
  }
  return (
    <li>
      <strong>{entry.written}</strong>
      <div className="with-preview">
        <input
          aria-label={`${entry.written} sounds like`}
          value={spoken}
          maxLength={200}
          onChange={(event) => setSpoken(event.target.value)}
          onBlur={commit}
          onKeyDown={(event) => {
            if (event.key === "Enter") event.currentTarget.blur();
            if (event.key === "Escape") setSpoken(entry.spoken);
          }}
        />
        {voice && spoken.trim() && (
          <PreviewButton
            workspaceId={project.workspace_id}
            label={`Hear ${entry.written}`}
            provider={voice.provider}
            voiceId={voice.voice_id}
            text={spoken.trim()}
          />
        )}
        <IconButton
          label={`Remove the pronunciation of ${entry.written}`}
          disabled={discard.isPending}
          onClick={() => discard.mutate(entry.id)}
        >
          <Trash2 size={16} />
        </IconButton>
      </div>
      {lines.length > 0 && (
        <button
          type="button"
          className="quiet"
          disabled={generate.isPending || save.isPending}
          onClick={() => generate.mutate(lines.map(({ id }) => id))}
        >
          Generate the {count} with it again
        </button>
      )}
      <ErrorNote error={save.error ?? discard.error ?? generate.error} />
    </li>
  );
}
