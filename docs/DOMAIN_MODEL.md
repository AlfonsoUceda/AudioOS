# Domain model

```
Workspace -+- Membership - User - ApiToken
           +- Speaker - SpeakerVoice (one per provider)
           +- Asset
           +- Workflow
           +- Project -+- ProjectRevision (immutable snapshots) - Render - Asset
                       +- AgentSession
                       +- Track - Segment - Generation - Asset - ProcessedTake - Asset
                                                     +- UsageRecord
```

| Entity | Meaning |
| --- | --- |
| Workspace | Tenant boundary. Owns projects, speakers and assets |
| Membership | A user's role in a workspace: `owner`, `editor` or `viewer` |
| Project | The central object. `head_revision_number` points to its latest revision |
| ProjectRevision | An immutable snapshot of the project's logical state, with author and operation |
| Track | An ordered lane of segments |
| Segment | The semantic unit: a text and its speaker. Points to the take in use |
| Speaker | A logical voice identity, independent of providers and shared across projects |
| SpeakerVoice | The provider voice that represents a speaker |
| Generation | One attempt to produce audio, with a copy of its exact inputs and its outcome |
| UsageRecord | One provider call that returned audio, with its characters and cost. Never changed |
| Effect | A non-destructive change to how a segment sounds. A segment holds an ordered list of them, as part of its state |
| ProcessedTake | A take after a list of effects. One per source asset and list, so it is reused |
| Render | A revision exported as one file, with its settings. One per revision and settings |
| AgentSession | One instruction to the agent: its plan, preview, decision and outcome |
| Workflow | A reusable list of operations, checked and versioned. Independent of any project's content |
| Asset | A stored file with measured metadata, checksum, provenance and licensing. Never changed |

## Rules

- A segment has many generations but uses at most one, `current_generation`.
- `audio_status` is derived. It is `missing` with no take, `current` if the take was made from the segment's present text and speaker, and `stale` otherwise.
- Remapping a speaker to another provider voice does not mark existing audio as stale. The generation records the voice that was really used.
- Effects do not affect `audio_status`: they apply to whatever take is in use, and a new take gets them too.
- Tracks and segments are discarded, never deleted, so any revision can be restored.
- A generation has an asset exactly when it `succeeded`. The database enforces this.

## Not built yet

WorkflowRun and Approval. Workflows can be defined but not run.
