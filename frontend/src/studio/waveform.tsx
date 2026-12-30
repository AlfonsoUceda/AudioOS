import { Play, Square } from "lucide-react";
import { useEffect, useRef, useState, useSyncExternalStore } from "react";
import WaveSurfer from "wavesurfer.js";
import { useAssetAudio } from "../api/queries.ts";
import { ErrorNote } from "../components.tsx";
import { useIsWaveformPlaying, usePlayer } from "./player.ts";

/** The colours the stylesheet gives the waveform, which depend on the speaker and the theme. */
function coloursOf(element: Element) {
  const { color, fill } = getComputedStyle(element);
  return { waveColor: fill, progressColor: color };
}

const darkTheme = "(prefers-color-scheme: dark)";
const followTheme = (onChange: () => void) => {
  const query = matchMedia(darkTheme);
  query.addEventListener("change", onChange);
  return () => query.removeEventListener("change", onChange);
};
const useIsDark = () => useSyncExternalStore(followTheme, () => matchMedia(darkTheme).matches);

export const formatDuration = (seconds: number) =>
  `${Math.floor(seconds / 60)}:${(seconds % 60).toFixed(1).padStart(4, "0")}`;

interface WaveformProps {
  id: string;
  assetId: string;
  /** The speaker's colour. See voiceOf. */
  voice: string;
}

export function Waveform({ id, assetId, voice }: WaveformProps) {
  const dark = useIsDark();
  const audio = useAssetAudio(assetId);
  const container = useRef<HTMLDivElement>(null);
  const [surfer, setSurfer] = useState<WaveSurfer | null>(null);
  const [duration, setDuration] = useState<number | null>(null);
  const [failure, setFailure] = useState<Error | null>(null);
  const playing = useIsWaveformPlaying(id);
  const { playWaveform, finishWaveform, stop } = usePlayer.getState();

  useEffect(() => {
    if (!container.current || !audio.data) return;
    const instance = WaveSurfer.create({
      container: container.current,
      height: 36,
      barWidth: 2,
      barGap: 1.5,
      barRadius: 2,
      barHeight: 1.4,
      cursorWidth: 0,
      ...coloursOf(container.current),
    });
    let disposed = false;
    setFailure(null);
    instance.on("ready", (seconds) => {
      setDuration(seconds);
      setSurfer(instance);
    });
    instance.on("finish", () => finishWaveform(id));
    instance.loadBlob(audio.data).catch(() => {
      if (disposed) return;
      setFailure(new Error("This audio can't be played in your browser."));
      finishWaveform(id);
    });
    return () => {
      disposed = true;
      setSurfer(null);
      instance.destroy();
    };
  }, [audio.data, id, finishWaveform]);

  useEffect(() => {
    if (!surfer) return;
    if (playing) {
      surfer.setTime(0);
      surfer.play().catch(() => finishWaveform(id));
    } else surfer.pause();
  }, [surfer, playing, id, finishWaveform]);

  // biome-ignore lint/correctness/useExhaustiveDependencies: the voice and the theme change the colours.
  useEffect(() => {
    if (surfer && container.current) surfer.setOptions(coloursOf(container.current));
  }, [surfer, voice, dark]);

  useEffect(() => () => finishWaveform(id), [id, finishWaveform]);

  return (
    <div className="waveform" data-voice={voice}>
      <button
        type="button"
        className="play"
        aria-label={playing ? "Stop" : "Play"}
        disabled={!surfer}
        onClick={() => (playing ? stop() : playWaveform(id))}
      >
        {playing ? <Square size={11} fill="currentColor" /> : <Play size={13} fill="currentColor" />}
      </button>
      <div ref={container} className="wave" />
      <span className="duration">{duration === null ? "" : formatDuration(duration)}</span>
      <ErrorNote error={failure ?? audio.error} />
    </div>
  );
}
