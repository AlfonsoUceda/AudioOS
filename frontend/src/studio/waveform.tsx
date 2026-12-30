import { useEffect, useRef, useState } from "react";
import WaveSurfer from "wavesurfer.js";
import { useAssetAudio } from "../api/queries.ts";
import { ErrorNote } from "../components.tsx";
import { usePlayer } from "./player.ts";

const color = (name: string) => getComputedStyle(document.documentElement).getPropertyValue(name).trim();

export const formatDuration = (seconds: number) =>
  `${Math.floor(seconds / 60)}:${(seconds % 60).toFixed(1).padStart(4, "0")}`;

export function Waveform({ segmentId, assetId }: { segmentId: string; assetId: string }) {
  const audio = useAssetAudio(assetId);
  const container = useRef<HTMLDivElement>(null);
  const [surfer, setSurfer] = useState<WaveSurfer | null>(null);
  const [duration, setDuration] = useState<number | null>(null);
  const [failure, setFailure] = useState<Error | null>(null);
  const playing = usePlayer((player) => player.playing === segmentId);
  const { play, finish, stop } = usePlayer.getState();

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
    instance.on("finish", () => finish(segmentId));
    instance.loadBlob(audio.data).catch(() => {
      if (disposed) return;
      setFailure(new Error("This audio can't be played in your browser."));
      finish(segmentId);
    });
    return () => {
      disposed = true;
      setSurfer(null);
      instance.destroy();
    };
  }, [audio.data, segmentId, finish]);

  useEffect(() => {
    if (!surfer) return;
    if (playing) {
      surfer.setTime(0);
      surfer.play().catch(() => finish(segmentId));
    } else surfer.pause();
  }, [surfer, playing, segmentId, finish]);

  // A segment that disappears, or whose audio never arrives, must not hold up the queue.
  useEffect(() => () => finish(segmentId), [segmentId, finish]);
  useEffect(() => {
    if (audio.error && playing) finish(segmentId);
  }, [audio.error, playing, segmentId, finish]);

  return (
    <div className="waveform">
      <button
        type="button"
        className="play"
        aria-label={playing ? "Stop" : "Play"}
        disabled={!surfer}
        onClick={() => (playing ? stop() : play([segmentId]))}
      >
        {playing ? "■" : "▶"}
      </button>
      <div ref={container} className="wave" />
      <span className="duration">{duration === null ? "" : formatDuration(duration)}</span>
      <ErrorNote error={failure ?? audio.error} />
    </div>
  );
}
