import { useEffect, useRef, useState } from "react";
import WaveSurfer from "wavesurfer.js";
import { useAssetAudio } from "../api/queries.ts";
import { ErrorNote } from "../components.tsx";
import { useIsWaveformPlaying, usePlayer } from "./player.ts";

const color = (name: string) => getComputedStyle(document.documentElement).getPropertyValue(name).trim();

export const formatDuration = (seconds: number) =>
  `${Math.floor(seconds / 60)}:${(seconds % 60).toFixed(1).padStart(4, "0")}`;

export function Waveform({ id, assetId }: { id: string; assetId: string }) {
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
      height: 44,
      barWidth: 2,
      barGap: 1,
      waveColor: color("--wave"),
      progressColor: color("--accent"),
      cursorColor: color("--accent"),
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

  useEffect(() => () => finishWaveform(id), [id, finishWaveform]);

  return (
    <div className="waveform">
      <button
        type="button"
        className="play"
        aria-label={playing ? "Stop" : "Play"}
        disabled={!surfer}
        onClick={() => (playing ? stop() : playWaveform(id))}
      >
        {playing ? "■" : "▶"}
      </button>
      <div ref={container} className="wave" />
      <span className="duration">{duration === null ? "" : formatDuration(duration)}</span>
      <ErrorNote error={failure ?? audio.error} />
    </div>
  );
}
