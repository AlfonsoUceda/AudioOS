import { expect, test } from "vitest";
import { priceNote } from "./money.ts";

test("says what speech will cost, or that nobody knows", () => {
  expect(priceNote({ cost_micros: 12_300 })).toBe("Expected price: $0.01.");
  expect(priceNote({ cost_micros: 0 })).toBe("This is free.");
  const unknown = "The price is not known. The provider may charge for this.";
  expect(priceNote({ cost_micros: null })).toBe(unknown);
  expect(priceNote({})).toBe(unknown);
});
