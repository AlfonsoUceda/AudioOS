import { useState } from "react";
import { useCreateSpeaker, useMapVoice, useProviders } from "../api/queries.ts";
import type { Provider, Speaker } from "../api/types.ts";
import { ErrorNote, NameForm } from "../components.tsx";
import { useCanEdit } from "./permissions.ts";
import { PreviewButton } from "./preview-button.tsx";
import { SpeakerName } from "./speaker-select.tsx";

export function SpeakersPanel({ workspaceId, speakers }: { workspaceId: string; speakers: Speaker[] }) {
  const providers = useProviders();
  const create = useCreateSpeaker(workspaceId);
  const mapVoice = useMapVoice(workspaceId);
  const [voice, setVoice] = useState("");
  const canEdit = useCanEdit();
  const voices = allVoices(providers.data);
  const selected = voices.find((item) => item.key === voice) ?? voices[0];

  return (
    <section aria-label="Speakers">
      <h2>Speakers</h2>
      {speakers.length === 0 && (
        <p className="muted">A speaker is a voice you can use in every project of this workspace.</p>
      )}
      <ul className="speakers">
        {speakers.map((speaker) => (
          <li key={speaker.id}>
            <SpeakerName speakers={speakers} id={speaker.id} />
            {canEdit &&
              providers.data?.map((provider) => {
                const voiceId = speaker.voices.find((item) => item.provider === provider.name)?.voice_id;
                return (
                  <div key={provider.name} className="with-preview">
                    <select
                      aria-label={`Voice of ${speaker.name} (${provider.name})`}
                      value={voiceId ?? ""}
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
                      <VoiceOptions provider={provider} toValue={(id) => id} />
                    </select>
                    {voiceId && (
                      <PreviewButton
                        workspaceId={workspaceId}
                        label={`Hear the voice of ${speaker.name}`}
                        provider={provider.name}
                        voiceId={voiceId}
                      />
                    )}
                  </div>
                );
              })}
          </li>
        ))}
      </ul>
      {mapVoice.isSuccess && (
        <p className="muted">The new voice applies to audio you generate from now on.</p>
      )}
      <ErrorNote error={providers.error ?? mapVoice.error} />
      {canEdit && (
        <NameForm
          label="New speaker"
          action="Add speaker"
          placeholder="Such as Ana"
          pending={create.isPending || !selected}
          error={create.error}
          onSubmit={(name) =>
            create.mutateAsync({
              name,
              voices: selected ? [{ provider: selected.provider, voice_id: selected.voice_id }] : [],
            })
          }
        >
          <div className="with-preview">
            <label>
              <span>Voice</span>
              <select
                aria-label="Voice"
                value={selected?.key ?? ""}
                onChange={(event) => setVoice(event.target.value)}
              >
                {providers.data?.map((provider) => (
                  <VoiceOptions
                    key={provider.name}
                    provider={provider}
                    toValue={(id) => `${provider.name}/${id}`}
                  />
                ))}
              </select>
            </label>
            {selected && (
              <PreviewButton
                workspaceId={workspaceId}
                label="Hear this voice"
                provider={selected.provider}
                voiceId={selected.voice_id}
              />
            )}
          </div>
        </NameForm>
      )}
    </section>
  );
}

export const allVoices = (providers: Provider[] = []) =>
  providers.flatMap((provider) =>
    provider.voices.map((item) => ({
      key: `${provider.name}/${item.id}`,
      provider: provider.name,
      voice_id: item.id,
      language: item.language,
    })),
  );

/** A provider's voices, grouped by language where it has them. */
export function VoiceOptions({
  provider,
  toValue,
}: {
  provider: Provider;
  toValue: (voiceId: string) => string;
}) {
  const languages = [...new Set(provider.voices.map((voice) => voice.language))];

  return languages.map((language) => {
    const options = provider.voices
      .filter((voice) => voice.language === language)
      .map((voice) => (
        <option key={voice.id} value={toValue(voice.id)}>
          {voice.name} ({language ? `${language}, ` : ""}
          {provider.name})
        </option>
      ));
    if (!language) return options;
    return (
      <optgroup key={language} label={languageNames.of(language) ?? language}>
        {options}
      </optgroup>
    );
  });
}

const languageNames = new Intl.DisplayNames("en", { type: "language" });
