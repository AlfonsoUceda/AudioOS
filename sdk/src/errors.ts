/**
 * Anything that went wrong while talking to AudioOS. `code` is the API's, or one of these:
 * `network` (no answer), `timeout`, or `unknown` (an answer that does not come from the API).
 */
export class AudioOSError extends Error {
  override readonly name = "AudioOSError";
  readonly code: string;
  /** The HTTP status, or 0 when there was no answer or when the work itself failed. */
  readonly status: number;
  /** Names the request in AudioOS's logs. */
  readonly requestId: string | null;
  /** The problems of each field, for `validation_failed`. */
  readonly details: Record<string, string[]> | null;

  constructor(
    code: string,
    message: string,
    extra: {
      status?: number;
      requestId?: string | null;
      details?: Record<string, string[]> | null;
      cause?: unknown;
    } = {},
  ) {
    super(message, { cause: extra.cause });
    this.code = code;
    this.status = extra.status ?? 0;
    this.requestId = extra.requestId ?? null;
    this.details = extra.details ?? null;
  }
}
