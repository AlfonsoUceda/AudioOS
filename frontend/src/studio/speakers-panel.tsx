import { useState } from "react";
import { useCreateSpeaker, useMapVoice, useProviders } from "../api/queries.ts";
import type { Speaker } from "../api/types.ts";
import { ErrorNote, NameForm } from "../components.tsx";

export function SpeakersPanel({ workspaceId, speakers }: { workspaceId: string; speakers: Speaker[] }) {
  const providers = useProviders();
  const create = useCreateSpeaker(workspaceId);
  const mapVoice = useMapVoice(workspaceId);
  const [voice, setVoice] = useState("");
  const voices = (providers.data ?? []).flatMap((provider) =>
    provider.voices.map((item) => ({
      key: `${provider.name}/${item.id}`,
      label: `${item.name} (${provider.name})`,
      provider: provider.name,
      voice_id: item.id,
    })),
  );
  const selected = voices.find((item) => item.key === voice) ?? voices[0];

  return (
    <section aria-label="Speakers">
      <h2>Speakers</h2>
      <ul className="speakers">
        {speakers.map((speaker) => (
          <li key={speaker.id}>
            <span>{speaker.name}</span>
            {providers.data?.map((provider) => (
              <select
                key={provider.name}
                aria-label={`Voice of ${speaker.name} (${provider.name})`}
                value={speaker.voices.find((item) => item.provider === provider.name)?.voice_id ?? ""}
                onChange={(event) =>
                  mapVoice.mutate({
                    speakerId: speaker.id,
                    provider: provider.name,
                    voice_id: event.target.value,
                  })
                }
              >
                <option value="" disabled>
                  No voice
                </option>
                {provider.voices.map((item) => (
                  <option key={item.id} value={item.id}>
                    {item.name} ({provider.name})
                  </option>
                ))}
              </select>
            ))}
          </li>
        ))}
      </ul>
      {mapVoice.isSuccess && (
        <p className="muted">The new voice applies to audio you generate from now on.</p>
      )}
      <ErrorNote error={providers.error ?? mapVoice.error} />
      <NameForm
        label="New speaker"
        action="Add speaker"
        pending={create.isPending || !selected}
        error={create.error}
        onSubmit={(name) =>
          create.mutateAsync({
            name,
            voices: selected ? [{ provider: selected.provider, voice_id: selected.voice_id }] : [],
          })
        }
      >
        <label>
          <span>Voice</span>
          <select
            aria-label="Voice"
            value={selected?.key ?? ""}
            onChange={(event) => setVoice(event.target.value)}
          >
            {voices.map((item) => (
              <option key={item.key} value={item.key}>
                {item.label}
              </option>
            ))}
          </select>
        </label>
      </NameForm>
    </section>
  );
}
