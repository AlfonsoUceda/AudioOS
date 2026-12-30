import type { Speaker } from "../api/types.ts";
import { voiceOf } from "../voices.ts";

interface Props {
  speakers: Speaker[];
  value: string | null;
  onChange: (speakerId: string | null) => void;
}

export const SpeakerSelect = ({ speakers, value, onChange }: Props) => (
  <div className="speaker" data-voice={voiceOf(speakers, value)}>
    <i className="voice-dot" />
    <select
      aria-label="Speaker"
      value={value ?? ""}
      onChange={(event) => onChange(event.target.value || null)}
    >
      <option value="">No speaker</option>
      {speakers.map((speaker) => (
        <option key={speaker.id} value={speaker.id}>
          {speaker.name}
        </option>
      ))}
    </select>
  </div>
);

/** The same for those who can only read. */
export const SpeakerName = ({ speakers, id }: { speakers: Speaker[]; id: string | null }) => (
  <span className="speaker" data-voice={voiceOf(speakers, id)}>
    <i className="voice-dot" />
    {speakers.find((speaker) => speaker.id === id)?.name ?? "No speaker"}
  </span>
);
