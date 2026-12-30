import { create } from "zustand";

/** What is sounding: the whole project, or one waveform by its id. */
type Source = { kind: "project" } | { kind: "waveform"; id: string };

interface Player {
  source: Source | null;
  /** Where in the project playback starts, in seconds. */
  from: number;
  /** Position within the source, in seconds. */
  elapsed: number;
  playWaveform: (id: string) => void;
  playProject: (from?: number) => void;
  setElapsed: (seconds: number) => void;
  stop: () => void;
  /** Stops only if this waveform is the one playing. */
  finishWaveform: (id: string) => void;
}

const isWaveform = (source: Source | null, id: string) => source?.kind === "waveform" && source.id === id;

// Ensures that only one thing sounds at a time.
export const usePlayer = create<Player>((set) => ({
  source: null,
  from: 0,
  elapsed: 0,
  playWaveform: (id) => set({ source: { kind: "waveform", id }, from: 0, elapsed: 0 }),
  // A new source object restarts playback, also when the project is already playing.
  playProject: (from = 0) => set({ source: { kind: "project" }, from, elapsed: from }),
  setElapsed: (elapsed) => set({ elapsed }),
  stop: () => set({ source: null, elapsed: 0 }),
  finishWaveform: (id) =>
    set((state) => (isWaveform(state.source, id) ? { source: null, elapsed: 0 } : state)),
}));

export const useIsWaveformPlaying = (id: string) => usePlayer((player) => isWaveform(player.source, id));

/** Whether the project is playing this stretch of it, in milliseconds. */
export const useIsSounding = (clip: { startMs: number; durationMs: number } | undefined) =>
  usePlayer(
    ({ source, elapsed }) =>
      clip !== undefined &&
      source?.kind === "project" &&
      elapsed * 1000 >= clip.startMs &&
      elapsed * 1000 < clip.startMs + clip.durationMs,
  );
