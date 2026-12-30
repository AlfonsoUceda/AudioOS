import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { cleanup, render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { afterEach, beforeEach, expect, test, vi } from "vitest";
import type { Segment } from "../api/types.ts";
import { useSession } from "../session.ts";
import { SegmentRow } from "./segment-row.tsx";

const segment: Segment = {
  id: "s1",
  track_id: "t1",
  position: 1,
  text: "Hello",
  speaker_id: "ana",
  audio_status: "missing",
  asset_id: null,
  current_generation_id: null,
  playback: { status: "missing", asset_id: null, duration_ms: null, error: null },
  latest_generation: null,
};

function show(overrides: Partial<Segment> = {}) {
  render(
    <QueryClientProvider client={new QueryClient()}>
      <SegmentRow
        projectId="p1"
        segment={{ ...segment, ...overrides }}
        speakers={[{ id: "ana", name: "Ana", voices: [] }]}
        up={null}
        down={null}
      />
    </QueryClientProvider>,
  );
}

const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status });
const fetchMock = vi.fn<typeof fetch>();

beforeEach(() => {
  fetchMock.mockReset();
  vi.stubGlobal("fetch", fetchMock);
  useSession.getState().signIn("token");
});
afterEach(cleanup);

test("generating right after typing waits until the new text is saved", async () => {
  let finishSave = (_: Response) => {};
  fetchMock.mockImplementationOnce(() => new Promise((resolve) => (finishSave = resolve)));
  fetchMock.mockImplementation(async () => json({ data: {} }, 202));
  show();

  await userEvent.type(screen.getByLabelText("Segment text"), " there");
  await userEvent.click(screen.getByRole("button", { name: "Generate" }));
  expect(fetchMock).toHaveBeenCalledTimes(1);
  expect(fetchMock.mock.calls[0]?.[1]?.body).toBe(JSON.stringify({ segment: { text: "Hello there" } }));

  finishSave(json({ data: segment }));
  await waitFor(() => expect(fetchMock).toHaveBeenCalledTimes(2));
  expect(fetchMock.mock.calls[1]?.[0]).toBe("/api/v1/segments/s1/generations");
});

test("nothing is generated when saving the text fails", async () => {
  fetchMock.mockImplementation(async () =>
    json({ error: { code: "forbidden", message: "Read-only." } }, 403),
  );
  show();

  await userEvent.type(screen.getByLabelText("Segment text"), "!");
  await userEvent.click(screen.getByRole("button", { name: "Generate" }));

  expect((await screen.findByRole("alert")).textContent).toBe("Read-only.");
  expect(fetchMock).toHaveBeenCalledTimes(1);
});

test("an emptied text goes back to what it was", async () => {
  show();
  const text = screen.getByLabelText<HTMLTextAreaElement>("Segment text");

  await userEvent.clear(text);
  await userEvent.tab();

  expect(text.value).toBe("Hello");
  expect(fetchMock).not.toHaveBeenCalled();
});

test("a segment without a speaker cannot be generated", () => {
  show({ speaker_id: null });
  expect(screen.getByRole<HTMLButtonElement>("button", { name: "Generate" }).disabled).toBe(true);
});

test("a failed attempt shows the reason", () => {
  show({
    latest_generation: { id: "g1", status: "failed", error: { code: "x", message: "Provider refused." } },
  });
  expect(screen.getByText("Generation failed")).toBeTruthy();
  expect(screen.getByText("Provider refused.")).toBeTruthy();
});
