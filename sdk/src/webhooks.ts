import type { Failure } from "./types.ts";

interface About {
  id: string;
  workspace_id: string;
  project_id: string;
}

/** What `type` a message has says what its `data` holds. */
export type WebhookMessage = {
  /** The same when a message is sent again, so use it to skip what you already handled. */
  id: string;
  timestamp: string;
} & (
  | {
      type: "generation.succeeded";
      data: About & { status: "succeeded"; segment_id: string; asset_id: string; error: null };
    }
  | {
      type: "generation.failed";
      data: About & { status: "failed"; segment_id: string; asset_id: null; error: Failure };
    }
  | {
      type: "render.succeeded";
      data: About & { status: "succeeded"; revision: number; asset_id: string; error: null };
    }
  | {
      type: "render.failed";
      data: About & { status: "failed"; revision: number; asset_id: null; error: Failure };
    }
  | {
      type: "workflow_run.awaiting_approval";
      data: About & { status: "awaiting_approval"; workflow_id: string; approval_id: string };
    }
  | {
      type:
        | "workflow_run.succeeded"
        | "workflow_run.failed"
        | "workflow_run.rejected"
        | "workflow_run.cancelled";
      data: About & {
        status: "succeeded" | "failed" | "rejected" | "cancelled";
        workflow_id: string;
        approval_id: null;
      };
    }
  | { type: "webhook.test"; data: { workspace_id: string } }
);

/** The message does not come from AudioOS, or is too old. Answer with status 400 and do nothing else. */
export class WebhookVerificationError extends Error {
  override readonly name = "WebhookVerificationError";
}

export interface WebhookRequest {
  /** Exactly as it arrived, before any JSON parsing. */
  body: string;
  /** From `Request`, or from Node's `IncomingMessage`. */
  headers: Headers | Record<string, string | string[] | undefined>;
  /** The webhook's signing secret, starting with `whsec_`. */
  secret: string;
  /** How far the message's time may be from now. 5 minutes by default. */
  toleranceSeconds?: number;
}

const bytes = (base64: string) => Uint8Array.from(atob(base64), (character) => character.charCodeAt(0));

/** Checks that AudioOS sent this message, as Standard Webhooks describes, and returns it. */
export async function verifyWebhook({
  body,
  headers,
  secret,
  toleranceSeconds = 300,
}: WebhookRequest): Promise<WebhookMessage> {
  const header = (name: string): string => {
    const value = headers instanceof Headers ? headers.get(name) : headers[name];
    if (typeof value !== "string") throw new WebhookVerificationError(`The header ${name} is missing.`);
    return value;
  };
  const id = header("webhook-id");
  const timestamp = header("webhook-timestamp");
  const signatures = header("webhook-signature").split(" ");
  // Written so that a time that is not a number is refused too.
  if (!(Math.abs(Date.now() / 1000 - Number(timestamp)) <= toleranceSeconds)) {
    throw new WebhookVerificationError("The message is too old, or this computer's clock is wrong.");
  }

  const algorithm = { name: "HMAC", hash: "SHA-256" };
  const key = await crypto.subtle.importKey("raw", bytes(secret.replace(/^whsec_/, "")), algorithm, false, [
    "verify",
  ]);
  const signed = new TextEncoder().encode(`${id}.${timestamp}.${body}`);
  for (const signature of signatures) {
    if (signature.startsWith("v1,") && (await matches(key, signature.slice(3), signed))) {
      return { ...JSON.parse(body), id };
    }
  }
  throw new WebhookVerificationError("The signature does not match.");
}

async function matches(key: CryptoKey, signature: string, signed: Uint8Array<ArrayBuffer>): Promise<boolean> {
  try {
    return await crypto.subtle.verify("HMAC", key, bytes(signature), signed);
  } catch {
    return false; // Not Base64.
  }
}
