# ADR-008: Workflows run as a list of steps, in PostgreSQL and the existing job queue

**Status:** accepted, 2026-12-30

## Decision

- A workflow is an ordered list of steps with conditions. It belongs to a workspace, names operations and parameters, and never holds project content. It can refer to a speaker, because speakers are shared, and to a track by name.
- A run copies the steps when it starts, so editing a workflow never changes a run in progress.
- Each operation uses existing domain operations, so a workflow follows the same rules as the studio, the API and the agent.
- `Workflows::Advance` moves a run forward in one transaction: the change to the project, the queued jobs and the state of the step are saved together or not at all.
- A run that waits for audio or a file looks again after 2 to 30 seconds. `wake_at` lets a single check through, and a job every minute wakes runs whose job was lost.
- A project has one active run at a time.

## Approval

- Generating speech always asks a person first, with the number of segments and characters. Nothing is asked when there is nothing to generate.
- An approval covers exactly what was shown. A cost approval stops being valid when the text, speaker or voice of a segment changes. A review stops being valid when the project changes in any way. The run then asks again.
- The person who approves a cost is recorded as the one who requested the audio.
- Failed speech is never generated again automatically, because each attempt can cost money. Continuing the run asks for approval again. Only exports, which cost nothing per run, can have automatic retries.
- Rejecting always ends the run, whatever the step says about failures.

## Alternatives

- **Temporal or another workflow engine.** Durable and proven, but one more service to run. A list of steps with a few waits does not need it. Reconsider if workflows need branches in parallel, long timers or many thousands of active runs.
- **A graph of steps.** No known production process needs one yet, and a list is easier to explain. The stored steps can become nodes later.
- **Having a finished generation wake its run.** Faster by a second or two, but it would make generations and renders depend on workflows.

## Consequences

- The Approval record serves workflows only. The agent keeps its decision on its session. Merge them if a third kind of approval appears.
- The estimate shows the expected list price, or says that it is unknown. A person who approved a price is asked again if it rises.
- If one of several segments fails, the others keep their new audio.
- Each check of a waiting run briefly takes the project's lock.
- Workflows start only when a person or an API client asks. There are no schedules or triggers.
