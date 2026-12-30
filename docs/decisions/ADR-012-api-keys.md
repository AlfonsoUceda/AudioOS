# ADR-012: API keys belong to one workspace and never decide for a person

**Status:** accepted, 2026-12-30

## Decision

- A workspace's owner creates a key for each application, as editor or viewer, with an optional last day. It is shown once and can be revoked.
- A key acts for the owner who made it, but reaches only that workspace, with at most the key's role. What it does is recorded under the owner's name.
- A key cannot manage people, keys or the spending limit. It cannot create or join workspaces.
- A key cannot approve or reject anything, neither workflow steps nor the assistant's plans.
- Each key has its own rate limits, so an application does not hold up the person it works for.

## Why

- The tokens people sign in with reach every workspace they belong to. Giving one to a client's website would expose the other clients.
- Approvals exist so that a person looks before money is spent or work is delivered. A key that could approve would make them meaningless.
- A key is an `ApiToken` with a workspace and a role, so there is one way to authenticate and one place that decides what a request may reach.

## Alternatives

- **A separate user per application.** Clear authorship, but it would appear among the people and need an email address.
- **OAuth.** Needed when strangers' applications ask users for access. No one has asked for that yet.
- **Fine-grained scopes.** Two roles are enough until an integration needs less than `editor`.

## Consequences

- A key with the editor role can still ask for speech directly, which costs money. The monthly spending limit applies to it.
- The history shows the owner as the author of an application's changes. The logs also hold the key's id.
- If a workspace can one day change owner, its keys must move with it.
