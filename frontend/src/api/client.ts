import { useSession } from "../session.ts";

export class ApiError extends Error {
  readonly status: number;
  readonly code: string;

  constructor(status: number, code: string, message: string) {
    super(message);
    this.status = status;
    this.code = code;
  }
}

async function send(path: string, init: RequestInit, token: string | null): Promise<Response> {
  const headers = new Headers(init.headers);
  if (token) headers.set("Authorization", `Bearer ${token}`);
  if (typeof init.body === "string") headers.set("Content-Type", "application/json");

  let response: Response;
  try {
    response = await fetch(`/api/v1${path}`, { ...init, headers });
  } catch {
    throw new ApiError(0, "network", "Can't reach the server. Check your connection and try again.");
  }
  if (response.ok) return response;

  const body = await response.json().catch(() => null);
  throw new ApiError(
    response.status,
    body?.error?.code ?? "unknown",
    body?.error?.message ?? "The server failed to answer. Try again.",
  );
}

async function sendSignedIn(path: string, init: RequestInit = {}): Promise<Response> {
  const { token } = useSession.getState();
  try {
    return await send(path, init, token);
  } catch (error) {
    // Ignore a late 401 that belongs to a token no longer in use.
    if (error instanceof ApiError && error.status === 401 && useSession.getState().token === token) {
      useSession.getState().signOut();
    }
    throw error;
  }
}

export async function api<T>(
  method: "GET" | "POST" | "PUT" | "PATCH" | "DELETE",
  path: string,
  body?: unknown,
  headers?: Record<string, string>,
): Promise<T> {
  const response = await sendSignedIn(path, {
    method,
    headers,
    body: body instanceof FormData ? body : body ? JSON.stringify(body) : undefined,
  });
  return response.status === 204 ? (undefined as T) : (await response.json()).data;
}

// The API answers with a redirect to a short-lived signed URL, which fetch follows.
export async function downloadAsset(id: string): Promise<Blob> {
  return (await sendSignedIn(`/assets/${id}/download`)).blob();
}

export async function saveSubtitles(renderId: string): Promise<void> {
  const response = await sendSignedIn(`/renders/${renderId}/subtitles.srt`);
  const url = URL.createObjectURL(await response.blob());
  const link = document.createElement("a");
  link.href = url;
  link.download =
    /filename="([^"]+)"/.exec(response.headers.get("Content-Disposition") ?? "")?.[1] ?? "subtitles.srt";
  link.click();
  // Safari still needs the address for a moment after the click.
  setTimeout(() => URL.revokeObjectURL(url), 10_000);
}

// Exports can be large, so the browser saves them straight from the signed URL.
export async function saveAsset(id: string): Promise<void> {
  const response = await sendSignedIn(`/assets/${id}/download`);
  await response.body?.cancel();
  const link = document.createElement("a");
  link.href = response.url;
  link.download = "";
  link.click();
}

export async function verifyToken(token: string): Promise<void> {
  await send("/workspaces?per_page=1", { method: "GET" }, token);
}
