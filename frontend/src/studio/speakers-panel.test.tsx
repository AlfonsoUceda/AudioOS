import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { render, screen, within } from "@testing-library/react";
import { expect, test, vi } from "vitest";
import { SpeakersPanel } from "./speakers-panel.tsx";

test("groups voices by language, and lists those without one on their own", async () => {
  const data = [
    { name: "mock", voices: [{ id: "alto", name: "Alto", language: null }] },
    { name: "google", voices: [{ id: "es-ES-Kore", name: "Kore", language: "es-ES" }] },
  ];
  vi.stubGlobal("fetch", async () => new Response(JSON.stringify({ data })));
  const speaker = {
    id: "ana",
    name: "Ana",
    created_at: "",
    voices: [{ provider: "google", voice_id: "es-ES-Kore" }],
  };
  render(
    <QueryClientProvider client={new QueryClient()}>
      <SpeakersPanel workspaceId="w1" speakers={[speaker]} />
    </QueryClientProvider>,
  );

  expect(await screen.findByLabelText("Voice of Ana (google)")).toHaveProperty("value", "es-ES-Kore");
  expect(screen.getByLabelText("Voice of Ana (mock)")).toHaveProperty("value", "");
  const voices = within(screen.getByLabelText("Voice"));
  expect(voices.getByRole("option", { name: "Alto (mock)" }).parentElement?.tagName).toBe("SELECT");
  const group = within(voices.getByRole("group", { name: "European Spanish" }));
  expect(group.getByRole("option", { name: "Kore (es-ES, google)" })).toHaveProperty(
    "value",
    "google/es-ES-Kore",
  );
});
