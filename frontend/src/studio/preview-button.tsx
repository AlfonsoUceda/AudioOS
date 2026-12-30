import { useQueryClient } from "@tanstack/react-query";
import { LoaderCircle, Square, Volume2 } from "lucide-react";
import { useEffect, useId, useRef, useState } from "react";
import { voicePreview } from "../api/queries.ts";
import { ErrorNote, IconButton } from "../components.tsx";
import { useIsWaveformPlaying, usePlayer } from "./player.ts";

interface Props {
  workspaceId: string;
  /** What the button does, such as "Hear Ana's voice". */
  label: string;
  provider: string;
  voiceId: string;
  /** A sample in the voice's language when left out. */
  text?: string;
}

/** Plays a voice. The first time, the server makes the audio, which is paid for like any speech. */
export function PreviewButton({ workspaceId, label, provider, voiceId, text }: Props) {
  const client = useQueryClient();
  const id = useId();
  const audio = useRef<HTMLAudioElement | null>(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<Error | null>(null);
  const playing = useIsWaveformPlaying(id);
  const { playWaveform, finishWaveform } = usePlayer.getState();

  const said = [provider, voiceId, text].join();
  const wanted = useRef(said);
  wanted.current = said;

  // biome-ignore lint/correctness/useExhaustiveDependencies: another voice or text ends this one.
  useEffect(() => {
    setError(null);
    return () => finishWaveform(id);
  }, [said, id, finishWaveform]);

  useEffect(() => {
    if (!playing) audio.current?.pause();
  }, [playing]);

  const play = async () => {
    setError(null);
    setLoading(true);
    try {
      const blob = await client.fetchQuery(voicePreview(workspaceId, { provider, voice_id: voiceId, text }));
      if (wanted.current !== said) return;
      const url = URL.createObjectURL(blob);
      const element = new Audio(url);
      audio.current = element;
      const finish = () => {
        URL.revokeObjectURL(url);
        if (audio.current === element) finishWaveform(id);
      };
      element.addEventListener("ended", finish);
      playWaveform(id);
      await element.play().catch(() => {
        finish();
        // Browsers can refuse sound that starts long after the click. By now there is nothing to wait for.
        throw new Error("The voice is ready. Press again to hear it.");
      });
    } catch (failure) {
      if (wanted.current === said) setError(failure as Error);
    } finally {
      setLoading(false);
    }
  };

  return (
    <>
      <IconButton
        label={playing ? "Stop" : label}
        disabled={loading}
        onClick={() => (playing ? finishWaveform(id) : play())}
      >
        {loading ? (
          <LoaderCircle size={16} className="spin" />
        ) : playing ? (
          <Square size={13} fill="currentColor" />
        ) : (
          <Volume2 size={16} />
        )}
      </IconButton>
      <ErrorNote error={error} />
    </>
  );
}
