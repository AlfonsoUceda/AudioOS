import { type FormEvent, useState } from "react";
import { useAddScript, useCreateSpeaker, useProviders } from "../api/queries.ts";
import type { Speaker, Track, Voice } from "../api/types.ts";
import { Dialog, ErrorNote, excerpt } from "../components.tsx";
import { PreviewButton } from "./preview-button.tsx";
import { namesIn, readScript, sameName } from "./script.ts";
import { SpeakerName, SpeakerSelect } from "./speaker-select.tsx";
import { allVoices, VoiceOptions } from "./speakers-panel.tsx";

const MAX_LINES = 500;
const NEW = "new";
const NOT_A_NAME = "text";

interface Props {
  projectId: string;
  workspaceId: string;
  track: Track;
  speakers: Speaker[];
  /** Where the first line goes at first, from 1. */
  at: number;
  onClose: () => void;
}

/** Adds one line, or a whole script with the names of who speaks, anywhere in a track. */
export function AddScript({ projectId, workspaceId, track, speakers, at, onClose }: Props) {
  const providers = useProviders();
  const createSpeaker = useCreateSpeaker(workspaceId);
  const add = useAddScript(projectId, track.id);
  const [script, setScript] = useState("");
  const [position, setPosition] = useState(at);
  /** By name: a speaker's id, NEW or NOT_A_NAME. */
  const [choices, setChoices] = useState<Record<string, string>>({});
  const [chosenVoices, setChosenVoices] = useState<Record<string, string>>({});
  const [unnamed, setUnnamed] = useState<string | null>(
    // Continue with who speaks before that place.
    track.segments.slice(0, at - 1).findLast((segment) => segment.speaker_id)?.speaker_id ??
      speakers[0]?.id ??
      null,
  );

  const names = namesIn(script);
  const speakerNamed = (name: string) => speakers.find((speaker) => sameName(speaker.name, name));
  const choiceFor = (name: string) => {
    const choice = choices[name] ?? NEW;
    return choice === NEW ? (speakerNamed(name)?.id ?? NEW) : choice;
  };
  const newNames = names.filter((name) => choiceFor(name) === NEW);
  const voices = suggestVoices(allVoices(providers.data), speakers);
  const voiceFor = (name: string) =>
    voices.find(({ key }) => key === chosenVoices[name]) ?? voices[newNames.indexOf(name) % voices.length];
  const lines = readScript(
    script,
    names.filter((name) => choiceFor(name) === NOT_A_NAME),
  );
  const pending = createSpeaker.isPending || add.isPending;

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    const ids = new Map(names.map((name) => [name, choiceFor(name)]));
    try {
      // If a later step fails, those created are found by their names the next time.
      for (const name of newNames) {
        const voice: Voice | undefined = voiceFor(name);
        const created = await createSpeaker.mutateAsync({
          name,
          voices: voice ? [{ provider: voice.provider, voice_id: voice.voice_id }] : [],
        });
        ids.set(name, created.id);
      }
      await add.mutateAsync({
        position,
        lines: lines.map(({ name, text }) => ({
          text,
          speaker_id: name === null ? unnamed : (ids.get(name) ?? null),
        })),
      });
      onClose();
    } catch {
      // Shown below.
    }
  };

  return (
    <Dialog title={`Add lines to ${track.name}`} onClose={onClose} wide>
      <form className="stack add-script" onSubmit={submit}>
        <label>
          <span>Script</span>
          <textarea
            value={script}
            rows={8}
            required
            placeholder={"Ana: The harbour opens at six.\nTomás: Bring a coat."}
            onChange={(event) => setScript(event.target.value)}
          />
        </label>
        <p className="muted">
          Each line becomes a segment. A name and a colon in front say who speaks, until the next name.
        </p>
        {names.length > 0 && (
          <ul className="script-names" aria-label="Names in the script">
            {names.map((name) => {
              const voice = voiceFor(name);
              return (
                <li key={name}>
                  <span>{name}</span>
                  <select
                    aria-label={`Speaker for ${name}`}
                    value={choiceFor(name)}
                    onChange={(event) => setChoices({ ...choices, [name]: event.target.value })}
                  >
                    {!speakerNamed(name) && <option value={NEW}>New speaker</option>}
                    {speakers.map((speaker) => (
                      <option key={speaker.id} value={speaker.id}>
                        {speaker.name}
                      </option>
                    ))}
                    <option value={NOT_A_NAME}>Not a name, keep it in the text</option>
                  </select>
                  {choiceFor(name) === NEW && (
                    <div className="with-preview">
                      <select
                        aria-label={`Voice for ${name}`}
                        value={voice?.key ?? ""}
                        onChange={(event) => setChosenVoices({ ...chosenVoices, [name]: event.target.value })}
                      >
                        {providers.data?.map((provider) => (
                          <VoiceOptions
                            key={provider.name}
                            provider={provider}
                            toValue={(id) => `${provider.name}/${id}`}
                          />
                        ))}
                      </select>
                      {voice && (
                        <PreviewButton
                          workspaceId={workspaceId}
                          label={`Hear the voice for ${name}`}
                          provider={voice.provider}
                          voiceId={voice.voice_id}
                        />
                      )}
                    </div>
                  )}
                </li>
              );
            })}
          </ul>
        )}
        {lines.some(({ name }) => name === null) && (
          <div className="script-unnamed">
            <span>{names.length > 0 ? "Lines before the first name" : "Spoken by"}</span>
            <SpeakerSelect speakers={speakers} value={unnamed} onChange={setUnnamed} />
          </div>
        )}
        {track.segments.length > 0 && (
          <label>
            <span>Place</span>
            <select value={position} onChange={(event) => setPosition(Number(event.target.value))}>
              <option value={1}>At the start</option>
              {track.segments.map((segment, index) => (
                <option key={segment.id} value={index + 2}>
                  After {excerpt(segment.text)}
                </option>
              ))}
            </select>
          </label>
        )}
        {names.length > 0 && lines.length > 0 && (
          <ol className="script-preview" aria-label="Preview">
            {lines.map(({ name, text }, index) => (
              // biome-ignore lint/suspicious/noArrayIndexKey: lines have nothing else, and keep no state.
              <li key={index}>
                {name !== null && choiceFor(name) === NEW ? (
                  <span className="speaker">{name}</span>
                ) : (
                  <SpeakerName speakers={speakers} id={name === null ? unnamed : choiceFor(name)} />
                )}
                <span className="segment-text">{text}</span>
              </li>
            ))}
          </ol>
        )}
        <button
          type="submit"
          className="primary"
          disabled={pending || lines.length === 0 || lines.length > MAX_LINES}
        >
          {lines.length === 0 ? "Add lines" : `Add ${lines.length} ${lines.length === 1 ? "line" : "lines"}`}
        </button>
        {lines.length > MAX_LINES && (
          <p className="error">A script can have up to {MAX_LINES} lines. Paste it in parts.</p>
        )}
        <ErrorNote error={providers.error ?? createSpeaker.error ?? add.error} />
      </form>
    </Dialog>
  );
}

/** Voices nobody has yet, in the language the workspace already uses, or else the browser's. */
function suggestVoices<V extends Voice & { language: string | null }>(voices: V[], speakers: Speaker[]): V[] {
  const used = new Set(speakers.flatMap((speaker) => speaker.voices.map(({ voice_id }) => voice_id)));
  const known = voices.find(({ voice_id, language }) => language && used.has(voice_id))?.language;
  const language = (known ?? navigator.language).split("-")[0] ?? "";
  const score = (voice: V) =>
    (voice.language?.startsWith(language) ? 0 : 2) + (used.has(voice.voice_id) ? 1 : 0);
  return voices.toSorted((a, b) => score(a) - score(b));
}
