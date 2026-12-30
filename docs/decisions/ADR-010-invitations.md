# ADR-010: People join through a link that the owner passes on

**Status:** accepted, 2026-12-30

## Decision

- A workspace's owner creates an invitation for one email address and one role. AudioOS returns a link and sends nothing.
- The link works once, for 7 days. The owner can cancel it, and a new link for the same address replaces it.
- Someone new gets an account and an API token, shown once. Someone who has an account must be signed in to it, because the link alone must never open an existing account.
- Only the owner sees the list of people, because an agency's client may be a viewer. The owner cannot be changed, removed or invited.

## Why

- It needs no email service, which would be a paid account, a sending domain and one more place that holds personal data.
- Sign-in keeps using the tokens that exist, so there is no password storage yet.

## Alternatives

- **Email with sign-in links.** Better for customers, and it proves who owns an address. It fits on top of this: the same invitation, delivered by AudioOS.
- **Google sign-in.** No passwords or email service, but it needs a Google Cloud setup and leaves out people without a Google account.
- **Open sign-up.** Not useful until AudioOS is online.

## Consequences

- Email addresses are not verified. An owner could open their own link and take an address that is not theirs. That account reaches only the workspaces that invite it, but the real person could then not create one. Verify addresses before opening AudioOS to strangers.
- An owner can learn whether an address has an account.
- A lost token can be replaced only with `bin/rails audioos:issue_token`.
- Taking someone out ends their access at once. What they made stays.
