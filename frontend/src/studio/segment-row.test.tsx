import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { cleanup, fireEvent, render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { afterEach, beforeEach, expect, test, vi } from "vitest";
import type { EffectDefinition, Segment } from "../api/types.ts";
import { useSession } from "../session.ts";
import { SegmentRow } from "./segment-row.tsx";

const segment: Segment = {
  id: "s1",
  track_id: "t1",
  kind: "speech",
  position: 1,
  text: "Hello",
  speaker_id: "ana",
  audio_status: "missing",
  asset_id: null,
  pause_before_ms: null,
  effects: [],
  current_generation_id: null,
  playback: { status: "missing", asset_id: null, duration_ms: null, error: null },
  latest_generation: null,
};

const catalogue: EffectDefinition[] = [
  {
    type: "trim",
    targets: ["segment"],
    params: {
      start_s: { default: 0, min: 0, max: 3600, step: 0.1, unit: "s" },
      length_s: { default: 0, min: 0, max: 3600, step: 0.1, unit: "s" },
    },
  },
  {
    type: "gain",
    targets: ["segment"],
    params: { db: { default: 3, min: -30, max: 20, step: 0.5, unit: "dB" } },
  },
  {
    type: "radio",
    targets: ["segment"],
    params: { amount: { default: 50, min: 0, max: 100, step: 1, unit: "%" } },
  },
];

function show(overrides: Partial<Segment> = {}) {
  const client = new QueryClient();
  client.setQueryData(["effects"], catalogue);
  render(
    <QueryClientProvider client={client}>
      <SegmentRow
        projectId="p1"
        segment={{ ...segment, ...overrides }}
        first={false}
        speakers={[{ id: "ana", name: "Ana", created_at: "", voices: [] }]}
        up={null}
        onAddBelow={() => {}}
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

const savedEffects = () =>
  fetchMock.mock.calls.map(([, init]) => JSON.parse(String(init?.body)).effects as Segment["effects"]);

test("quick changes to effects are saved one after another, ending with the last", async () => {
  const answers: ((response: Response) => void)[] = [];
  fetchMock.mockImplementation(() => new Promise((resolve) => answers.push(resolve)));
  show({ effects: [{ type: "gain", params: { db: 3 } }] });

  await userEvent.selectOptions(screen.getByLabelText("Add effect"), "radio");
  await userEvent.click(screen.getByRole("button", { name: "Apply Radio earlier", hidden: true }));
  expect(fetchMock).toHaveBeenCalledTimes(1);

  answers[0]?.(json({ data: segment }));
  await waitFor(() => expect(fetchMock).toHaveBeenCalledTimes(2));
  expect(savedEffects().map((effects) => effects.map(({ type }) => type))).toEqual([
    ["gain", "radio"],
    ["radio", "gain"],
  ]);
});

test("a slider saves when it is released, not while it moves", async () => {
  fetchMock.mockImplementation(async () => json({ data: segment }));
  show({ effects: [{ type: "gain", params: { db: 3 } }] });
  const slider = screen.getByLabelText<HTMLInputElement>(/^Change/);

  fireEvent.input(slider, { target: { value: "-6" } });
  expect(screen.getByText("-6 dB")).toBeTruthy();
  expect(fetchMock).not.toHaveBeenCalled();

  slider.dispatchEvent(new Event("change", { bubbles: true }));
  await waitFor(() => expect(savedEffects()).toEqual([[{ type: "gain", params: { db: -6 } }]]));
});

test("effects that could not be saved go back to what they were", async () => {
  fetchMock.mockImplementation(async () =>
    json({ error: { code: "forbidden", message: "Read-only." } }, 403),
  );
  show();

  await userEvent.selectOptions(screen.getByLabelText("Add effect"), "radio");
  expect((await screen.findByRole("alert", { hidden: true })).textContent).toBe("Read-only.");
  expect(screen.getByText("Effects")).toBeTruthy();
});

test("uploaded audio has a name, but no speaker, takes or generating", async () => {
  show({ kind: "audio", text: "Rain", speaker_id: null, audio_status: "current", asset_id: "a1" });
  expect(screen.getByLabelText<HTMLTextAreaElement>("Audio name").value).toBe("Rain");
  for (const name of ["Generate", "Regenerate", "Takes"])
    expect(screen.queryByRole("button", { name })).toBeNull();
  expect(screen.queryByLabelText("Speaker")).toBeNull();
});

test("trimming goes first and is set by typing seconds", async () => {
  fetchMock.mockImplementation(async () => json({ data: segment }));
  show({ effects: [{ type: "gain", params: { db: 3 } }] });
  await userEvent.selectOptions(screen.getByLabelText("Add effect"), "trim");
  await waitFor(() => expect(savedEffects()[0]?.map(({ type }) => type)).toEqual(["trim", "gain"]));
  cleanup();
  fetchMock.mockClear();

  show({ effects: [{ type: "trim", params: { start_s: 0, length_s: 0 } }] });
  expect(screen.getByText("s, up to the end")).toBeTruthy();
  const keep = screen.getByLabelText(/^Keep/);
  await userEvent.clear(keep);
  await userEvent.type(keep, "12.5{Enter}");
  await waitFor(() => expect(savedEffects().at(-1)?.[0]?.params).toEqual({ start_s: 0, length_s: 12.5 }));
});
