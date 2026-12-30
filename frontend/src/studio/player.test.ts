import { beforeEach, expect, test } from "vitest";
import { usePlayer } from "./player.ts";

const player = () => usePlayer.getState();
beforeEach(() => player().stop());

test("plays a queue in order and then stops", () => {
  player().play(["a", "b"]);
  expect(player().playing).toBe("a");
  player().finish("a");
  expect(player().playing).toBe("b");
  player().finish("b");
  expect(player().playing).toBeNull();
});

test("a segment that is not playing cannot advance the queue", () => {
  player().play(["a", "b"]);
  player().finish("b");
  expect(player().playing).toBe("a");
});
