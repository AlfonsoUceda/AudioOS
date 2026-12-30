import { create } from "zustand";

interface Player {
  /** The segment being played, if any. */
  playing: string | null;
  /** Segments to play after it. */
  queue: string[];
  play: (segmentIds: string[]) => void;
  /** Called by a waveform that reached its end or was removed. */
  finish: (segmentId: string) => void;
  stop: () => void;
}

// Ensures that only one segment sounds at a time.
export const usePlayer = create<Player>((set) => ({
  playing: null,
  queue: [],
  play: ([first, ...rest]) => set({ playing: first ?? null, queue: rest }),
  finish: (segmentId) =>
    set((state) =>
      state.playing === segmentId ? { playing: state.queue[0] ?? null, queue: state.queue.slice(1) } : state,
    ),
  stop: () => set({ playing: null, queue: [] }),
}));
