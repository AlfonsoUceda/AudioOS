import { expect, test } from "vitest";
import type { Project, Segment } from "../api/types.ts";
import { layOut } from "./layout.ts";

const segment = (id: string, duration_ms: number | null, pause_before_ms: number | null = null) =>
  ({
    id,
    pause_before_ms,
    playback: { status: "ready", asset_id: duration_ms && `asset-${id}`, duration_ms, error: null },
  }) as Segment;

test("tracks run in parallel, and segments without audio take no time", () => {
  const project = {
    tracks: [
      { id: "t1", name: "Voice", segments: [segment("a", 1000), segment("b", null), segment("c", 500)] },
      { id: "t2", name: "Music", segments: [segment("d", 3000)] },
    ],
  } as Project;

  const { lanes, durationMs } = layOut(project);
  expect(lanes[0]?.clips.map((clip) => [clip.segment.id, clip.startMs])).toEqual([
    ["a", 0],
    ["c", 1250],
  ]);
  expect(lanes[0]?.silent).toBe(1);
  expect(lanes[1]?.clips[0]?.startMs).toBe(0);
  expect(durationMs).toBe(3000);
});

test("a pause of its own replaces the gap, also before the first segment", () => {
  const segments = [segment("a", 1000, 400), segment("b", 500, 0), segment("c", 500, 2000)];
  const { lanes, durationMs } = layOut({ tracks: [{ id: "t1", segments }] } as unknown as Project);
  expect(lanes[0]?.clips.map(({ startMs }) => startMs)).toEqual([400, 1400, 3900]);
  expect(durationMs).toBe(4400);
});

test("an empty project lasts no time", () => {
  expect(layOut({ tracks: [] as Project["tracks"] } as Project)).toEqual({ lanes: [], durationMs: 0 });
});
