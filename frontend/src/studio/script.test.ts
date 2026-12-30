import { expect, test } from "vitest";
import { namesIn, readScript } from "./script.ts";

const script = `
Welcome to the harbour.
ANA: Good morning, Tomás.

Tomás (laughing): Is it?
It opens at 10:30.
**Ana:** Bring a coat.
Offer: two for one.
Voz 2:
Hasta luego.
`;

test("names in front of lines say who speaks, until the next name", () => {
  expect(namesIn(script)).toEqual(["ANA", "Tomás", "Offer", "Voz 2"]);
  expect(readScript(script, ["offer"]).map(({ name, text }) => [name, text])).toEqual([
    [null, "Welcome to the harbour."],
    ["ANA", "Good morning, Tomás."],
    ["Tomás", "Is it?"],
    ["Tomás", "It opens at 10:30."],
    ["ANA", "Bring a coat."],
    ["ANA", "Offer: two for one."],
    ["Voz 2", "Hasta luego."],
  ]);
});

test("sentences, times and links are not names", () => {
  const plain = "Open from 9:00 to 14:00.\nhttps://example.com\nWell, listen: it is free.\n10:30 Doors open";
  expect(namesIn(plain)).toEqual([]);
  expect(readScript(plain)).toHaveLength(4);
  expect(readScript(" \n\n")).toEqual([]);
});
