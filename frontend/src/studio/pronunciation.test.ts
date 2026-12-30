import { expect, test } from "vitest";
import { mentions } from "./pronunciation.ts";

test("finds whole words with the same capitals, as the server does", () => {
  expect(mentions("Uceda drives.", "Uceda")).toBe(true);
  expect(mentions("«Uceda»", "Uceda")).toBe(true);
  expect(mentions("To Uceda-Norte", "Uceda-Norte")).toBe(true);
  expect(mentions("Learn C++ (new)!", "C++ (new)")).toBe(true);
  for (const text of ["uceda", "Ucedas", "Úceda", "Uceda2"]) expect(mentions(text, "Uceda")).toBe(false);
});
