import { expect, test } from "vitest";
import { voiceOf } from "./voices.ts";

const speaker = (id: string, day: number) => ({
  id,
  name: id,
  voices: [],
  created_at: `2026-01-${String(day).padStart(2, "0")}T00:00:00Z`,
});

test("a new speaker does not change the colours of the others", () => {
  const before = [speaker("tomas", 2), speaker("zoe", 1)];
  const after = [speaker("ana", 3), ...before];
  expect(before.map(({ id }) => voiceOf(before, id))).toEqual(["1", "0"]);
  expect(after.map(({ id }) => voiceOf(after, id))).toEqual(["2", "1", "0"]);
});

test("nobody shares a colour, so the eighth speaker and lines without one are grey", () => {
  const many = Array.from({ length: 8 }, (_, index) => speaker(`s${index}`, index + 1));
  expect(voiceOf(many, "s6")).toBe("6");
  expect(voiceOf(many, "s7")).toBe("none");
  expect(voiceOf(many, null)).toBe("none");
});
