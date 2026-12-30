import type { Speaker } from "../api/types.ts";

interface Props {
  speakers: Speaker[];
  value: string | null;
  onChange: (speakerId: string | null) => void;
}

export const SpeakerSelect = ({ speakers, value, onChange }: Props) => (
  <select aria-label="Speaker" value={value ?? ""} onChange={(event) => onChange(event.target.value || null)}>
    <option value="">No speaker</option>
    {speakers.map((speaker) => (
      <option key={speaker.id} value={speaker.id}>
        {speaker.name}
      </option>
    ))}
  </select>
);
