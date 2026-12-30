import { beforeEach, expect, test } from "vitest";
import { usePlayer } from "./player.ts";

const player = () => usePlayer.getState();
beforeEach(() => player().stop());

test("starting one source replaces the other", () => {
  player().playProject(2);
  expect(player()).toMatchObject({ source: { kind: "project" }, from: 2, elapsed: 2 });
  player().playWaveform("a");
  expect(player()).toMatchObject({ source: { kind: "waveform", id: "a" }, elapsed: 0 });
});

test("a waveform that is not playing cannot stop what is", () => {
  player().playWaveform("a");
  player().finishWaveform("b");
  expect(player().source).toEqual({ kind: "waveform", id: "a" });
  player().playProject();
  player().finishWaveform("a");
  expect(player().source).toEqual({ kind: "project" });
});
