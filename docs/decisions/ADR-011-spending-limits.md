# ADR-011: Spending limits refuse work before it starts

**Status:** accepted, 2026-12-30

## Decision

- A workspace's owner can set the most it may spend per calendar month, in UTC and US dollars. There is no limit by default.
- Paid work is accepted only if the month's recorded cost, plus the most that work in progress can cost, plus the most the new work can cost, stays within the limit. Requests for the same workspace are checked one at a time.
- Providers and planners say the most a request can cost before it is sent. If they cannot, the request is refused while there is a limit.
- One limit covers speech, previews of voices and the assistant's language model. All are written to `UsageRecord`.
- Queued speech is checked again just before it is sent, so lowering the limit stops it.

## Why

- A limit that is only noticed afterwards does not protect anyone: one click can generate hundreds of segments.
- Speech is priced per character, so its cost is exact in advance. The language model's cost is known only afterwards, so the most it can be is set aside: every byte of the request counted as a token, and the longest answer allowed.

## Alternatives

- **Check only what is already spent.** Simpler, but work accepted at the same time could pass the limit together.
- **Ask the API to count the assistant's tokens first.** More exact, but it is one more call to wait for, and most of what is set aside is for the answer.
- **Only the limits in the providers' own accounts.** They cover the whole installation and cannot tell workspaces apart. They remain the last line of defence.

## Consequences

- The assistant can be refused although its real cost would have fitted, because about $0.35 to $0.50 is set aside for a request on a small project with the default model. A limit of a few dollars leaves room.
- Costs are list prices. Free allowances, discounts and taxes are not considered.
- Some charges are not seen: calls that failed or timed out, and a second answer when the API's safety fallback replaces one that was stopped half-way. The second is recorded, but was not set aside.
- Language model prices are listed in `AgentPlanners::Claude`. A model that is not listed has an unknown cost.
- Cost recorded before the limit was set counts. Cost that was unknown does not.
