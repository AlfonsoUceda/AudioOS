import { type QueryClient, useQueryClient } from "@tanstack/react-query";
import { useEffect, useRef, useState } from "react";
import { assetAudio } from "../api/queries.ts";
import type { Clip } from "./layout.ts";
import { usePlayer } from "./player.ts";

/**
 * Plays all clips at their place in the project while the player's source is the project.
 * Edits made during playback are heard the next time it starts.
 */
export function useProjectPlayback(clips: Clip[]): Error | null {
  const client = useQueryClient();
  const source = usePlayer((player) => player.source);
  const latestClips = useRef(clips);
  latestClips.current = clips;
  const [error, setError] = useState<Error | null>(null);

  useEffect(() => {
    if (source?.kind !== "project") return;
    setError(null);
    const context = new AudioContext();
    let frame = 0;
    let disposed = false;

    schedule(context, client, latestClips.current, usePlayer.getState().from)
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
async function schedule(context: AudioContext, client: QueryClient, clips: Clip[], from: number) {
  const parts = await Promise.all(
    clips.map(async (clip) => {
      const blob = await client.fetchQuery(assetAudio(clip.assetId));
      return { start: clip.startMs / 1000, buffer: await context.decodeAudioData(await blob.arrayBuffer()) };
    }),
  );
  const zero = context.currentTime + 0.05 - from;
  let end = 0;
  for (const { start, buffer } of parts) {
    end = Math.max(end, start + buffer.duration);
    const offset = Math.max(0, from - start);
    if (offset >= buffer.duration) continue;
    const node = new AudioBufferSourceNode(context, { buffer });
    node.connect(context.destination);
    node.start(zero + Math.max(start, from), offset);
  }
  return { zero, end };
}
