import { type QueryClient, useQueryClient } from "@tanstack/react-query";
import { useEffect, useRef, useState } from "react";
import { assetAudio } from "../api/queries.ts";
import { volumeAt, volumePoints } from "./ducking.ts";
import type { Lane } from "./layout.ts";
import { usePlayer } from "./player.ts";

/**
 * Plays all lanes together, as the export would sound, while the player's source is the project.
 * Edits made during playback are heard the next time it starts.
 */
export function useProjectPlayback(lanes: Lane[]): Error | null {
  const client = useQueryClient();
  const source = usePlayer((player) => player.source);
  const latestLanes = useRef(lanes);
  latestLanes.current = lanes;
  const [error, setError] = useState<Error | null>(null);

  useEffect(() => {
    if (source?.kind !== "project") return;
    setError(null);
    const context = new AudioContext();
    let frame = 0;
    let disposed = false;

    schedule(context, client, latestLanes.current, usePlayer.getState().from)
      .then(({ zero, end }) => {
        const follow = () => {
          if (disposed) return;
          const position = context.currentTime - zero;
          if (position >= end) return usePlayer.getState().stop();
          usePlayer.getState().setElapsed(Math.max(position, usePlayer.getState().from));
          frame = requestAnimationFrame(follow);
        };
        follow();
      })
      .catch(() => {
        if (disposed) return;
        setError(new Error("The project can't be played. Try again."));
        usePlayer.getState().stop();
      });

    return () => {
      disposed = true;
      cancelAnimationFrame(frame);
      context.close();
    };
  }, [source, client]);

  useEffect(() => () => usePlayer.getState().stop(), []);
  return error;
}

/** Returns the context time that corresponds to the project's start, and the project's length. */
async function schedule(context: AudioContext, client: QueryClient, lanes: Lane[], from: number) {
  const parts = await Promise.all(
    lanes.flatMap((lane) =>
      lane.clips.map(async (clip) => {
        const blob = await client.fetchQuery(assetAudio(clip.assetId));
        const buffer = await context.decodeAudioData(await blob.arrayBuffer());
        return { lane, start: clip.startMs / 1000, buffer };
      }),
    ),
  );
  const zero = context.currentTime + 0.05 - from;
  const outputs = new Map(lanes.map((lane) => [lane, laneOutput(context, lane, lanes, zero, from)]));
  let end = 0;
  for (const { lane, start, buffer } of parts) {
    end = Math.max(end, start + buffer.duration);
    const offset = Math.max(0, from - start);
    if (offset >= buffer.duration) continue;
    const node = new AudioBufferSourceNode(context, { buffer });
    node.connect(outputs.get(lane) ?? context.destination);
    node.start(zero + Math.max(start, from), offset);
  }
  return { zero, end };
}

/** Where a lane's clips play into: straight out, or through a volume that goes down under others. */
function laneOutput(context: AudioContext, lane: Lane, lanes: Lane[], zero: number, from: number): AudioNode {
  const points = volumePoints(lane, lanes);
  if (points.length === 0) return context.destination;
  const output = new GainNode(context, { gain: volumeAt(points, from * 1000) });
  output.gain.setValueAtTime(output.gain.value, zero + from);
  for (const { ms, volume } of points) {
    if (ms > from * 1000) output.gain.linearRampToValueAtTime(volume, zero + ms / 1000);
  }
  output.connect(context.destination);
  return output;
}
