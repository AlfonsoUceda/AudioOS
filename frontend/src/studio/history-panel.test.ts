import { expect, test } from "vitest";
import { describeRestore } from "./history-panel.tsx";

const none = { added: [], removed: [], changed: [] };

test("says what restoring would do", () => {
  const effects = describeRestore({
    from: 2,
    to: 1,
    project: {},
    tracks: none,
    segments: {
      added: [{ id: "1", text: "Old line" }],
      removed: [{ id: "2", text: "New line" }],
      changed: [{ id: "3", fields: { text: { from: "Hat", to: "Coat" }, asset_id: { from: "x", to: "y" } } }],
    },
  });

  expect(effects.map((effect) => effect.text)).toEqual([
    "Bring back “Old line”",
    "Remove “New line”",
    "Change “Hat” to “Coat”",
    "Use an earlier take",
  ]);
});
