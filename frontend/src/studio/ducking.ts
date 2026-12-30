import type { Lane } from "./layout.ts";

// The same rule as the export's, in backend/app/processing/audio_processing/ducking.rb.
const ATTACK_MS = 300;
const RELEASE_MS = 600;

/** A volume from 0 to 1 at a moment. Between two points it changes in a straight line. */
export interface VolumePoint {
  ms: number;
  volume: number;
}

/** How a lane's volume goes down while the lanes that are never lowered have sound. */
export function volumePoints(lane: Lane, lanes: Lane[]): VolumePoint[] {
  if (lane.duckDb === 0) return [];
  const spans = lanes
    .filter(({ duckDb }) => duckDb === 0)
    .flatMap(({ clips }) => clips.map(({ startMs, durationMs }) => [startMs, startMs + durationMs] as const));
  return pointsAround(spans, lane.duckDb);
}

export function pointsAround(spans: (readonly [number, number])[], duckDb: number): VolumePoint[] {
  const volume = 10 ** (-duckDb / 20);
  return merged(spans).flatMap(([start, finish]) => [
    { ms: start - ATTACK_MS, volume: 1 },
    { ms: start, volume },
    { ms: finish, volume },
    { ms: finish + RELEASE_MS, volume: 1 },
  ]);
}

export function volumeAt(points: VolumePoint[], ms: number): number {
  const next = points.findIndex((point) => point.ms > ms);
  const after = points[next];
  const before = points[next - 1];
  if (!before || !after) return 1;
  return before.volume + ((after.volume - before.volume) * (ms - before.ms)) / (after.ms - before.ms);
}

/** Joins sounds with too little between them for the volume to come back. */
function merged(spans: (readonly [number, number])[]) {
  const result: [number, number][] = [];
  for (const [start, finish] of spans.toSorted((a, b) => a[0] - b[0])) {
    const last = result.at(-1);
    if (last && start - last[1] < ATTACK_MS + RELEASE_MS) last[1] = Math.max(last[1], finish);
    else result.push([start, finish]);
  }
  return result;
}
