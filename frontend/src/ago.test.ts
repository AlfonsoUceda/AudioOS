import { expect, test } from "vitest";
import { ago } from "./ago.ts";

test("says how long ago something happened in the largest unit that fits", () => {
  const now = Date.parse("2026-06-10T12:00:00Z");
  expect(ago("2026-06-10T11:59:40Z", now)).toBe("just now");
  expect(ago("2026-06-10T09:00:00Z", now)).toBe("3 hours ago");
  expect(ago("2026-06-09T11:00:00Z", now)).toBe("yesterday");
  expect(ago("2026-04-01T12:00:00Z", now)).toBe("2 months ago");
});
