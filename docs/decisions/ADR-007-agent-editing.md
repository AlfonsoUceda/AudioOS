# ADR-007: The agent proposes, a person approves, domain operations execute

**Status:** accepted, 2026-12-30

## Decision

- An agent session holds one instruction, the plan made for it, the decision and the outcome.
- A planner turns the instruction and the project's context into steps. It returns data and has no other access. Each step names a tool, and each tool calls one existing domain operation.
- The preview runs the real operations and rolls them back. Speech generation is only validated.
- Every plan that changes something needs approval. Comparing revisions does not.
- An approved plan is applied completely or not at all, as one revision, so one restore undoes its content changes.
- A plan is refused if the project's text, speakers or structure changed after it was made.
- Step descriptions and warnings are written by the tools, not by the planner, so a planner cannot misdescribe what a step does.
- The default planner is `rules`, which matches a fixed set of English sentences. If any part of an instruction is unclear, it plans nothing.
- The optional `claude` planner sends one request to the Claude API. The model's tool calls become the plan's steps and are never run directly. It is off unless `AGENT_PLANNER=claude`. Each request can choose one of a short list of models. The server sets the default.

## Why

- Project text can contain instructions, for example in a script supplied by a client. A language model may follow them. Tools limited to one project, checked arguments, honest descriptions and approval bound the damage.
- Rolling back real operations keeps the preview true without a second implementation of every operation.
- No language model credentials were available at first. A rule-based planner makes the whole flow usable and testable without pretending to be a model.

## Consequences

- The `claude` planner has had one short trial with the real API, on a project of three lines, so the quality of its plans on longer scripts is unknown. Automated tests use a local stand-in server. A model that needs to look things up before planning will need read-only tools in a loop; today it receives the whole project at once.
- A change to a speaker's voice is not part of a revision and affects other projects. The step warns about it.
- The decision is stored on the session. Extract an Approval entity when workflows need approvals too.
- A preview holds the project's lock for as long as its steps take, which delays other edits to that project.
- With the `claude` planner, the script and speaker names leave the server. The default model, Claude Opus 5.6, requires the provider to retain data for 30 days.
- Follow-up messages are separate sessions. The planner does not see earlier ones.
