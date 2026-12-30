import { expect, test } from "vitest";
import { outline, peaksOf } from "./peaks.ts";

test("keeps the loudest moment of every slice, whatever its sign", () => {
  expect(peaksOf(Float32Array.of(0, 0.5, -0.75, 0.25), 2)).toEqual([0.5, 0.75]);
});

test("copes with less sound than slices", () => {
  expect(peaksOf(Float32Array.of(0.5), 3)).toEqual([0.5, 0.5, 0.5]);
  expect(peaksOf(new Float32Array(), 2)).toEqual([0, 0]);
});

test("draws the same shape above and below the middle", () => {
  expect(outline([1, 0.25])).toBe("M0.5 0.00L1.5 0.50L1.5 1.50L0.5 2.00Z");
});
