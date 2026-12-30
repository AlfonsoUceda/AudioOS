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
- The only planner so far is `rules`, which matches a fixed set of English sentences. If any part of an instruction is unclear, it plans nothing.

## Why

- Project text can contain instructions, for example in a script supplied by a client. A language model may follow them. Tools limited to one project, checked arguments, honest descriptions and approval bound the damage.
- Rolling back real operations keeps the preview true without a second implementation of every operation.
- No language model credentials were available. A rule-based planner makes the whole flow usable and testable without pretending to be a model.

## Consequences

- The planner interface has not met a real model. A model that needs to look things up before planning will need read-only tools in a loop; today it receives the whole project at once.
- A change to a speaker's voice is not part of a revision and affects other projects. The step warns about it.
- The decision is stored on the session. Extract an Approval entity when workflows need approvals too.
- A preview holds the project's lock for as long as its steps take, which delays other edits to that project.
- Follow-up messages are separate sessions. The planner does not see earlier ones.
