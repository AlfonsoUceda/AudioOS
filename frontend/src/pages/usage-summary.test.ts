import { expect, test } from "vitest";
import type { UsageRow } from "../api/types.ts";
import { totalCost } from "./usage-summary.tsx";

const row = (cost_micros: number | null, cost_currency: string | null = "USD"): UsageRow => ({
  project_id: "p1",
  project_name: "Radio spot",
  provider: "mock",
  model: "m",
  calls: 1,
  characters: 10,
  cost_micros,
  cost_currency,
});

test("adds up costs, keeping currencies and unknown costs apart", () => {
  expect(totalCost([row(1_200_000), row(300_000)])).toBe("$1.50");
  expect(totalCost([row(1_200_000), row(300_000, "EUR")])).toBe("$1.20 + €0.30");
  expect(totalCost([row(1_200_000), row(null, null)])).toBe("$1.20 plus unknown costs");
  expect(totalCost([row(null, null)])).toBe("cost unknown");
  expect(totalCost([row(630)])).toBe("$0.0006");
  expect(totalCost([row(0)])).toBe("$0.00");
});
