import { AudioOSError } from "./errors.ts";

export interface ClientOptions {
  /** Made by a workspace's owner on the studio's Apps page. Keep it on a server. */
  apiKey: string;
  /** Where AudioOS runs, such as `http://localhost:3000`. */
  baseUrl: string;
  /** How long one request may take. 30 seconds by default. */
  timeoutMs?: number;
  /**
   * How often a request is repeated after a temporary problem. 2 by default. After too many requests this
   * waits as long as AudioOS asks, up to a minute each time.
   */
  maxRetries?: number;
  fetch?: typeof fetch;
}

type Method = "GET" | "POST" | "PUT" | "PATCH" | "DELETE";

export interface RequestOptions {
  body?: unknown;
  query?: Record<string, string | number | undefined>;
  headers?: Record<string, string>;
  /** Whether the same request twice does no more than once. True for GET, PUT and PATCH. */
  repeatable?: boolean;
  /** For requests that take longer than others. */
  timeoutMs?: number;
}

const TEMPORARY = [502, 503, 504];
const MAX_RETRY_AFTER = 60_000;

const sleep = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

export class Http {
  readonly #options: Required<ClientOptions>;

  constructor({ timeoutMs = 30_000, maxRetries = 2, fetch = globalThis.fetch, ...options }: ClientOptions) {
    if (!options.apiKey) throw new TypeError("An apiKey is required.");
    new URL(options.baseUrl); // Fails here rather than on the first request.
    this.#options = {
      ...options,
      baseUrl: options.baseUrl.replace(/\/+$/, ""),
      timeoutMs,
      maxRetries,
      fetch,
    };
  }

  async data<T>(method: Method, path: string, options?: RequestOptions): Promise<T> {
    return (await this.#json<{ data: T }>(method, path, options)).data;
  }

  async nothing(method: Method, path: string): Promise<void> {
    await this.#send(method, path, {}, async () => undefined);
  }

  /** The answer as it is. Its body may take longer than the timeout. */
  response(path: string, query?: RequestOptions["query"]): Promise<Response> {
    return this.#send("GET", path, { query }, async (response) => response);
  }

  list<T>(path: string, query?: RequestOptions["query"]): List<T> {
    return new List((page) =>
      this.#json<{ data: T[]; meta: { has_more: boolean } }>("GET", path, {
        query: { per_page: 100, ...query, page },
      }),
    );
  }

  #json<T>(method: Method, path: string, options: RequestOptions = {}): Promise<T> {
    return this.#send(method, path, options, (response) => response.json() as Promise<T>);
  }

  async #send<T>(
    method: Method,
    path: string,
    options: RequestOptions,
    read: (response: Response) => Promise<T>,
  ): Promise<T> {
    const repeatable = options.repeatable ?? ["GET", "PUT", "PATCH"].includes(method);
    for (let attempt = 0; ; attempt++) {
      const last = attempt >= this.#options.maxRetries;
      let wait = 500 * 2 ** attempt * (0.5 + Math.random() / 2);
      try {
        const result = await this.#attempt(method, path, options, async (response) => {
          if (response.ok) return { value: await read(response) };
          // A request over the limit was not carried out, so any of them can be repeated.
          const again = response.status === 429 || (repeatable && TEMPORARY.includes(response.status));
          if (last || !again) throw await refusal(response);
          await response.body?.cancel();
          if (response.status === 429) wait = retryAfter(response) ?? wait;
          return null;
        });
        if (result) return result.value;
      } catch (error) {
        if (last || !repeatable || !(error instanceof AudioOSError) || error.status !== 0) throw error;
      }
      await sleep(wait);
    }
  }

  async #attempt<T>(
    method: Method,
    path: string,
    { body, query, headers, timeoutMs = this.#options.timeoutMs }: RequestOptions,
    handle: (response: Response) => Promise<T>,
  ): Promise<T> {
    const { apiKey, baseUrl, fetch } = this.#options;
    const url = new URL(`${baseUrl}/api/v1${path}`);
    for (const [name, value] of Object.entries(query ?? {})) {
      if (value !== undefined) url.searchParams.set(name, String(value));
    }
    const abort = new AbortController();
    const timer = setTimeout(() => abort.abort(), timeoutMs);
    try {
      const response = await fetch(url, {
        method,
        signal: abort.signal,
        headers: {
          Authorization: `Bearer ${apiKey}`,
          ...(body !== undefined && !(body instanceof FormData) && { "Content-Type": "application/json" }),
          ...headers,
        },
        body: body === undefined || body instanceof FormData ? body : JSON.stringify(body),
      });
      return await handle(response);
    } catch (cause) {
      if (cause instanceof AudioOSError) throw cause;
      if (abort.signal.aborted) {
        throw new AudioOSError("timeout", `AudioOS did not answer within ${timeoutMs} ms.`, { cause });
      }
      throw new AudioOSError("network", "Could not reach AudioOS.", { cause });
    } finally {
      clearTimeout(timer);
    }
  }
}

function retryAfter(response: Response): number | null {
  const seconds = Number(response.headers.get("Retry-After") ?? Number.NaN);
  return Number.isFinite(seconds) ? Math.min(seconds * 1000, MAX_RETRY_AFTER) : null;
}

async function refusal(response: Response): Promise<AudioOSError> {
  const body = (await response.json().catch(() => null)) as {
    error?: { code: string; message: string; request_id?: string; details?: Record<string, string[]> };
  } | null;
  const error = body?.error;
  return new AudioOSError(
    error?.code ?? "unknown",
    error?.message ?? `AudioOS answered with status ${response.status}.`,
    {
      status: response.status,
      requestId: error?.request_id ?? null,
      details: error?.details ?? null,
    },
  );
}

/** Everything in a list, read page by page as it is used: `for await (const project of list)`. */
export class List<T> implements AsyncIterable<T> {
  readonly #read: (page: number) => Promise<{ data: T[]; meta: { has_more: boolean } }>;

  constructor(read: (page: number) => Promise<{ data: T[]; meta: { has_more: boolean } }>) {
    this.#read = read;
  }

  async *[Symbol.asyncIterator](): AsyncGenerator<T> {
    for (let page = 1; ; page++) {
      const { data, meta } = await this.#read(page);
      yield* data;
      if (!meta.has_more) return;
    }
  }

  async all(): Promise<T[]> {
    const items: T[] = [];
    for await (const item of this) items.push(item);
    return items;
  }
}

export interface WaitOptions {
  /** How long to wait before giving up with `timeout`. The work goes on. */
  timeoutMs?: number;
}

/** Asks again, less and less often, until `done`. */
export async function poll<T>(
  read: () => Promise<T>,
  done: (value: T) => boolean,
  timeoutMs: number,
): Promise<T> {
  const deadline = Date.now() + timeoutMs;
  for (let wait = 500; ; wait = Math.min(wait * 1.5, 5000)) {
    const value = await read();
    if (done(value)) return value;
    const left = deadline - Date.now();
    if (left <= 0) throw new AudioOSError("timeout", `Not finished after ${timeoutMs} ms.`);
    await sleep(Math.min(wait, left));
  }
}
