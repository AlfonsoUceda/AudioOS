import { type FormEvent, useState } from "react";
import {
  useCreateWebhook,
  useRemoveWebhook,
  useSendAgain,
  useTestWebhook,
  useToggleWebhook,
  useWebhookDeliveries,
  useWebhooks,
} from "../api/queries.ts";
import type { Webhook, WebhookDelivery, WebhookEvent } from "../api/types.ts";
import { ConfirmButton, CopyField, ErrorNote } from "../components.tsx";

const EVENTS: Record<WebhookEvent, string> = {
  "generation.succeeded": "Speech is ready",
  "generation.failed": "Speech failed",
  "render.succeeded": "Export is ready",
  "render.failed": "Export failed",
  "workflow_run.awaiting_approval": "Workflow waits for approval",
  "workflow_run.succeeded": "Workflow finished",
  "workflow_run.failed": "Workflow failed",
  "workflow_run.rejected": "Workflow was rejected",
  "workflow_run.cancelled": "Workflow was cancelled",
};

const SUGGESTED: WebhookEvent[] = ["render.succeeded", "workflow_run.awaiting_approval"];

const SWITCHED_OFF = {
  owner: "Switched off.",
  failing: "Switched off, because the address accepted nothing for a day.",
  gone: "Switched off, because the address said it no longer exists.",
};

/** Tells other applications when something happens in a workspace. */
export function Webhooks({ workspaceId }: { workspaceId: string }) {
  const webhooks = useWebhooks(workspaceId);

  return (
    <section aria-label="Webhooks">
      <h2>Webhooks</h2>
      <p className="muted">
        AudioOS sends a message to an app's web address when something happens here, so the app need not keep
        asking.
      </p>
      <ErrorNote error={webhooks.error} />
      {webhooks.data && webhooks.data.length > 0 && (
        <ul className="people rows" aria-label="Addresses">
          {webhooks.data.map((webhook) => (
            <WebhookRow key={webhook.id} workspaceId={workspaceId} webhook={webhook} />
          ))}
        </ul>
      )}
      {webhooks.data && <NewWebhook workspaceId={workspaceId} />}
    </section>
  );
}

function WebhookRow({ workspaceId, webhook }: { workspaceId: string; webhook: Webhook }) {
  const [open, setOpen] = useState(false);
  const deliveries = useWebhookDeliveries(webhook.id, open);
  const toggle = useToggleWebhook(workspaceId);
  const remove = useRemoveWebhook(workspaceId);
  const test = useTestWebhook(workspaceId);

  return (
    <li>
      <span className="person">
        <strong>{webhook.url}</strong>
        <span className="muted">
          {webhook.disabled_reason
            ? SWITCHED_OFF[webhook.disabled_reason]
            : webhook.events.map((event) => EVENTS[event]).join(", ")}
        </span>
      </span>
      {webhook.enabled && (
        <button
          type="button"
          className="quiet"
          disabled={test.isPending}
          onClick={() => test.mutate(webhook.id, { onSuccess: () => setOpen(true) })}
        >
          Send a test
        </button>
      )}
      <button
        type="button"
        className="quiet"
        disabled={toggle.isPending}
        onClick={() => toggle.mutate({ id: webhook.id, enabled: !webhook.enabled })}
      >
        {webhook.enabled ? "Switch off" : "Switch on"}
      </button>
      <ConfirmButton
        action="Remove"
        subject="webhook"
        disabled={remove.isPending}
        onConfirm={() => remove.mutate(webhook.id)}
      />
      <ErrorNote error={test.error ?? toggle.error ?? remove.error} />
      <details open={open} onToggle={(event) => setOpen(event.currentTarget.open)}>
        <summary className="muted">Latest messages</summary>
        <ErrorNote error={deliveries.error} />
        {deliveries.data?.length === 0 && <p className="muted">Nothing sent yet.</p>}
        <ul className="people rows" aria-label="Messages">
          {deliveries.data?.map((delivery) => (
            <DeliveryRow
              key={delivery.id}
              workspaceId={workspaceId}
              delivery={delivery}
              canSend={webhook.enabled}
            />
          ))}
        </ul>
      </details>
    </li>
  );
}

const time = (value: string) =>
  new Date(value).toLocaleString([], { dateStyle: "short", timeStyle: "short" });

function outcome({ status, error, next_attempt_at }: WebhookDelivery): string {
  if (status === "succeeded") return "Received";
  if (status === "failed") return `Not received. ${error ?? ""}`;
  return error && next_attempt_at ? `${error} Next try ${time(next_attempt_at)}` : "Sending";
}

interface DeliveryRowProps {
  workspaceId: string;
  delivery: WebhookDelivery;
  canSend: boolean;
}

function DeliveryRow({ workspaceId, delivery, canSend }: DeliveryRowProps) {
  const sendAgain = useSendAgain(workspaceId);

  return (
    <li>
      <span>
        {delivery.event === "webhook.test" ? "Test" : EVENTS[delivery.event]}{" "}
        <span className="muted">{time(delivery.created_at)}</span>
      </span>
      <span className="muted">{outcome(delivery)}</span>
      {delivery.status !== "pending" && canSend && (
        <button
          type="button"
          className="quiet"
          disabled={sendAgain.isPending}
          onClick={() => sendAgain.mutate(delivery.id)}
        >
          Send again
        </button>
      )}
      <ErrorNote error={sendAgain.error} />
    </li>
  );
}

function NewWebhook({ workspaceId }: { workspaceId: string }) {
  const create = useCreateWebhook(workspaceId);
  const [url, setUrl] = useState("");
  const [events, setEvents] = useState(SUGGESTED);

  const submit = (event: FormEvent) => {
    event.preventDefault();
    create.mutate({ url, events }, { onSuccess: () => setUrl("") });
  };

  return (
    <div className="panel">
      <form onSubmit={submit}>
        <label>
          <span>Web address</span>
          <input
            type="url"
            value={url}
            onChange={(event) => setUrl(event.target.value)}
            placeholder="https://"
            maxLength={2000}
            required
          />
        </label>
        <button type="submit" disabled={create.isPending || events.length === 0}>
          Add webhook
        </button>
        <fieldset className="webhook-events">
          <legend className="muted">Send a message when</legend>
          {(Object.keys(EVENTS) as WebhookEvent[]).map((name) => (
            <label key={name} className="check">
              <input
                type="checkbox"
                checked={events.includes(name)}
                onChange={({ target }) =>
                  setEvents(target.checked ? [...events, name] : events.filter((event) => event !== name))
                }
              />
              {EVENTS[name]}
            </label>
          ))}
        </fieldset>
      </form>
      <ErrorNote error={create.error} />
      {create.data && (
        <>
          <CopyField label={`Signing secret for ${create.data.url}`} value={create.data.secret} />
          <p className="muted">
            Give it to the app, which uses it to check that a message really comes from AudioOS. It is not
            shown again.
          </p>
        </>
      )}
    </div>
  );
}
