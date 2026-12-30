import { expect, test } from "vitest";
import { rulerMarks } from "./timeline.tsx";

test("the ruler uses round steps and stays readable at any length", () => {
  expect(rulerMarks(3.2)).toEqual([0, 0.5, 1, 1.5, 2, 2.5, 3]);
  expect(rulerMarks(95)).toEqual([0, 10, 20, 30, 40, 50, 60, 70, 80, 90]);
  expect(rulerMarks(36_000).length).toBeLessThanOrEqual(11);
});
