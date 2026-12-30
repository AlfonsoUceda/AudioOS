import { createServer, type IncomingMessage, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, test } from "vitest";
import { AudioOS, AudioOSError } from "../src/index.ts";

interface Answer {
  status?: number;
  json?: unknown;
  headers?: Record<string, string>;
  /** Close the connection, or never answer. */
  fault?: "drop" | "silence";
}
interface Seen {
  request: string;
  headers: IncomingMessage["headers"];
  body: unknown;
}

let server: Server | undefined;
afterEach(() => {
  server?.closeAllConnections();
  server?.close();
});

/** An API that gives these answers, one per request, and repeats the last. */
async function api(answers: Answer[], options: { timeoutMs?: number; maxRetries?: number } = {}) {
  const seen: Seen[] = [];
  server = createServer(async (request, response) => {
    const text = Buffer.concat(await request.toArray()).toString();
    seen.push({
      request: `${request.method} ${request.url}`,
      headers: request.headers,
      body: text && JSON.parse(text),
    });
    const answer = (answers.length > 1 ? answers.shift() : answers[0]) ?? {};
    if (answer.fault === "drop") return request.socket.destroy();
    if (answer.fault === "silence") return;
    response.writeHead(answer.status ?? 200, answer.headers);
    response.end(answer.json === undefined ? undefined : JSON.stringify(answer.json));
  });
  await new Promise<void>((resolve) => server?.listen(0, "127.0.0.1", resolve));
  const baseUrl = `http://127.0.0.1:${(server.address() as AddressInfo).port}/`;
  return { audioos: new AudioOS({ apiKey: "aos_key", baseUrl, ...options }), seen };
}

const failure = async (promise: Promise<unknown>) => {
  const error = await promise.then(
    () => null,
    (reason: unknown) => reason,
  );
  expect(error).toBeInstanceOf(AudioOSError);
  return error as AudioOSError;
};

const refused = (status: number, code = "x", headers = {}): Answer => ({
  status,
  headers,
  json: { error: { code, message: "No.", request_id: "r-1", details: { name: ["is blank"] } } },
});

describe("requests", () => {
  test("carry the key and the body, and return the data", async () => {
    const { audioos, seen } = await api([{ status: 201, json: { data: { id: "p1" } } }]);
    expect(await audioos.projects.create("w/1", { name: "Radio spot" })).toEqual({ id: "p1" });
    expect(seen).toMatchObject([
      {
        request: "POST /api/v1/workspaces/w%2F1/projects",
        headers: { authorization: "Bearer aos_key", "content-type": "application/json" },
        body: { project: { name: "Radio spot" } },
      },
    ]);
  });

  test("a refusal becomes an error with the API's code", async () => {
    const { audioos, seen } = await api([refused(422, "validation_failed")]);
    expect(await failure(audioos.projects.get("p1"))).toMatchObject({
      code: "validation_failed",
      message: "No.",
      status: 422,
      requestId: "r-1",
      details: { name: ["is blank"] },
    });
    expect(seen).toHaveLength(1);
  });

  test("an answer that is not the API's is an error too", async () => {
    const { audioos } = await api([{ status: 404 }]);
    expect(await failure(audioos.projects.get("p1"))).toMatchObject({ code: "unknown", status: 404 });
  });

  test("removing returns nothing", async () => {
    const { audioos, seen } = await api([{ status: 204 }]);
    expect(await audioos.segments.remove("s1")).toBeUndefined();
    expect(seen[0]?.request).toBe("DELETE /api/v1/segments/s1");
  });

  test("a key and an address are required", () => {
    expect(() => new AudioOS({ apiKey: "", baseUrl: "http://localhost" })).toThrow(TypeError);
    expect(() => new AudioOS({ apiKey: "aos_key", baseUrl: "localhost" })).toThrow(TypeError);
  });
});

describe("temporary problems", () => {
  test("a request that is safe to repeat is repeated", async () => {
    const { audioos, seen } = await api([
      { fault: "drop" },
      { status: 503 },
      { json: { data: { id: "p1" } } },
    ]);
    expect(await audioos.projects.get("p1")).toEqual({ id: "p1" });
    expect(seen).toHaveLength(3);
  });

  test("speech is asked for again with the same key, so it is paid once", async () => {
    const { audioos, seen } = await api([{ fault: "drop" }, { status: 202, json: { data: { id: "g1" } } }]);
    await audioos.generations.create("s1");
    await audioos.generations.create("s1", {}, { idempotencyKey: "mine" });
    const [first, second, third] = seen.map(({ headers }) => headers["idempotency-key"]);
    expect(first).toMatch(/^[0-9a-f-]{36}$/);
    expect(second).toBe(first);
    expect(third).toBe("mine");
  });

  test.each<Answer>([{ fault: "drop" }, { status: 503 }])(
    "nothing is created twice after %o",
    async (problem) => {
      const { audioos, seen } = await api([problem]);
      await failure(audioos.projects.create("w1", { name: "x" }));
      expect(seen).toHaveLength(1);
    },
  );

  test("too many requests waits as long as asked, for any request", async () => {
    const { audioos, seen } = await api([
      refused(429, "rate_limited", { "Retry-After": "1" }),
      { status: 201, json: { data: { id: "p1" } } },
    ]);
    const start = Date.now();
    await audioos.projects.create("w1", { name: "x" });
    expect(Date.now() - start).toBeGreaterThanOrEqual(990);
    expect(seen).toHaveLength(2);
  });

  test("it gives up in the end", async () => {
    const { audioos, seen } = await api([refused(429, "rate_limited", { "Retry-After": "0" })]);
    expect(await failure(audioos.projects.get("p1"))).toMatchObject({ code: "rate_limited", status: 429 });
    expect(seen).toHaveLength(3);
  });

  test("silence is a timeout, and no connection a network error", async () => {
    const { audioos } = await api([{ fault: "silence" }], { timeoutMs: 50, maxRetries: 0 });
    expect((await failure(audioos.providers())).code).toBe("timeout");
    const nobody = new AudioOS({ apiKey: "aos_key", baseUrl: "http://127.0.0.1:1", maxRetries: 0 });
    expect((await failure(nobody.providers())).code).toBe("network");
  });
});

describe("lists", () => {
  const pages = () => [
    { json: { data: [1, 2], meta: { has_more: true } } },
    { json: { data: [3], meta: { has_more: false } } },
  ];

  test("read every page", async () => {
    const { audioos, seen } = await api(pages());
    expect(await audioos.approvals.list("w1", { status: "pending" }).all()).toEqual([1, 2, 3]);
    expect(seen.map(({ request }) => request)).toEqual([
      "GET /api/v1/workspaces/w1/approvals?per_page=100&status=pending&page=1",
      "GET /api/v1/workspaces/w1/approvals?per_page=100&status=pending&page=2",
    ]);
  });

  test("read no more than is used", async () => {
    const { audioos, seen } = await api(pages());
    for await (const project of audioos.projects.list("w1")) {
      expect(project).toBe(1);
      break;
    }
    expect(seen).toHaveLength(1);
  });
});

describe("waiting", () => {
  const work = (status: string, extra = {}) => ({ json: { data: { status, error: null, ...extra } } });

  test("returns the finished work", async () => {
    const { audioos, seen } = await api([work("queued"), work("succeeded", { asset_id: "a1" })]);
    expect((await audioos.generations.wait("g1")).asset_id).toBe("a1");
    expect(seen).toHaveLength(2);
  });

  test("throws the reason when the work failed", async () => {
    const { audioos } = await api([
      work("failed", { error: { code: "content_rejected", message: "Blocked" } }),
    ]);
    expect(await failure(audioos.renders.wait("r1"))).toMatchObject({
      code: "content_rejected",
      message: "Blocked",
    });
  });

  test("gives up after the time given", async () => {
    const { audioos } = await api([work("queued")]);
    expect((await failure(audioos.generations.wait("g1", { timeoutMs: 100 }))).code).toBe("timeout");
  });

  test("a workflow that needs a person is returned", async () => {
    const { audioos } = await api([work("awaiting_approval")]);
    expect((await audioos.workflowRuns.wait("w1")).status).toBe("awaiting_approval");
  });
});
