# ADR-013: Webhooks are written with the change and sent by their own worker

**Status:** accepted, 2026-12-30

## Decision

- A workspace's owner names an https address and the events it wants: speech and exports that end, and workflows that wait for a person or end.
- The message is saved in the transaction that makes the change, together with the job that sends it. A message is sent exactly when the change was saved.
- A message holds ids and states, never a script. The receiver reads the rest through the API, with its own key and rights.
- Messages are signed as in [Standard Webhooks](https://github.com/standard-webhooks/standard-webhooks), so receivers can use existing libraries. The signing secret is derived from `SECRET_KEY_BASE` and the webhook's id, and is not stored.
- A message is tried 8 times in about a day. If the address accepted nothing in that time, or answers 410, the webhook is switched off and the studio says so.
- Only public addresses are called. The name is resolved once, checked, and the connection goes to the address that was checked. Redirects are not followed, and the answer's body is not read.
- Sending has its own queue and worker process.

## Why

- Without webhooks an application has to ask again and again until speech or an export is ready, or until someone must approve.
- The address is chosen by a customer and called from our network. Without the check, it could be used to reach internal services, such as Google Cloud's metadata server and its credentials.
- A receiver that does not answer holds its sender for 10 seconds. In the common queue that would delay speech.

## Alternatives

- **Send right after the change, without saving.** Simpler, but a crash or a receiver that is down loses the message.
- **Store a random secret, encrypted.** It would survive a change of `SECRET_KEY_BASE`, but needs its own keys to manage.
- **Pub/Sub or a webhook service.** Another system to run or pay for, before anyone uses webhooks.
- **An event for every edit.** Easy to add when an integration needs it. It would be noisy today.

## Consequences

- A message can arrive twice or out of order. Receivers use `webhook-id` and the state in the API.
- Changing `SECRET_KEY_BASE` changes every signing secret, so webhooks must then be created again.
- The worker uses one more process, and memory for it.
- Every queue must be named in `config/queue.yml`. A test checks it.
- What was sent is deleted after 30 days.
