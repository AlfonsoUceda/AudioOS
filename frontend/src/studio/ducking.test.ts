import { expect, test } from "vitest";
import { pointsAround, volumeAt, volumePoints } from "./ducking.ts";
import type { Lane } from "./layout.ts";

// The export must give the same numbers: see backend/test/operations/timing_test.rb.
test("the volume follows where others sound", () => {
  const points = pointsAround(
    [
      [5000, 6000],
      [100, 1000],
      [1800, 2000],
    ],
    20,
  );
  expect(points.map(({ ms, volume }) => [ms, volume])).toEqual([
    [-200, 1],
    [100, 0.1],
    [2000, 0.1],
    [2600, 1],
    [4700, 1],
    [5000, 0.1],
    [6000, 0.1],
    [6600, 1],
  ]);
  expect([0, 100, 1500, 2300, 3000, 9000].map((ms) => volumeAt(points, ms).toFixed(2))).toEqual([
    "0.40",
    "0.10",
    "0.10",
    "0.55",
    "1.00",
    "1.00",
  ]);
});

test("only lanes that are never lowered lower others", () => {
  const lane = (duckDb: number) => ({ duckDb, clips: [{ startMs: 0, durationMs: 1000 }] }) as Lane;
  expect(volumePoints(lane(12), [lane(12), lane(6)])).toEqual([]);
  expect(volumePoints(lane(0), [lane(0), lane(12)])).toEqual([]);
  expect(volumePoints(lane(12), [lane(0), lane(12)])).toHaveLength(4);
});
