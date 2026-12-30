# Domain model

```
Workspace -+- Membership - User - ApiToken
           +- ApiToken (an API key)
           +- WebhookEndpoint - WebhookDelivery
           +- Speaker - SpeakerVoice (one per provider)
           +- Asset
           +- Workflow
           +- Project -+- ProjectRevision (immutable snapshots) - Render - Asset
                       +- AgentSession - UsageRecord
                       +- WorkflowRun - WorkflowStepRun - Approval
                       +- Track - Segment - Generation - Asset - ProcessedTake - Asset
                                                     +- UsageRecord
```

| Entity | Meaning |
| --- | --- |
| Workspace | Tenant boundary. Owns projects, speakers and assets, and may have a monthly spending limit |
| Membership | A user's role in a workspace: `owner`, `editor` or `viewer` |
| Invitation | A link that lets one email address join a workspace once, as `editor` or `viewer` |
| ApiToken | What a person signs in with. With a workspace and a role it is an API key, for another application |
| WebhookEndpoint | An address of another application, and the events it wants |
| WebhookDelivery | One message to an endpoint, and how sending it went. Deleted after 30 days |
| Project | The central object. `head_revision_number` points to its latest revision |
| ProjectRevision | An immutable snapshot of the project's logical state, with author and operation |
| Track | An ordered lane of segments. Can be lowered while others sound |
| Segment | The semantic unit: a text and its speaker, or an uploaded file. Points to the take or file in use |
| Speaker | A logical voice identity, independent of providers and shared across projects |
| SpeakerVoice | The provider voice that represents a speaker |
| Pronunciation | How voices should say a word, in every project of a workspace |
| VoicePreview | A short text said by one voice, to hear it before choosing. One per workspace, voice and text |
| Generation | One attempt to produce audio, with a copy of its exact inputs and its outcome |
| UsageRecord | One paid call that returned: speech for a generation, a voice preview, or a plan for an agent session. Holds its cost. Never changed |
| Effect | A non-destructive change to how a segment sounds. A segment holds an ordered list of them, as part of its state. So does a track, whose list applies to each of its segments after their own |
| ProcessedTake | A take after a list of effects. One per source asset and list, so it is reused |
| Render | A revision exported as one file or a ZIP of separate files, with its settings. One per revision and settings |
| AgentSession | One instruction to the agent: its plan, preview, decision and outcome |
| Workflow | A reusable list of operations, checked and versioned. Independent of any project's content |
| WorkflowRun | One execution of a workflow on a project, with a copy of its steps and their progress |
| Approval | A question to a person that a run waits for, what exactly it covers, and the answer |
| Asset | A stored file with measured metadata, checksum, provenance and licensing. Never changed |

## Rules

- A segment has many generations but uses at most one, `current_generation`.
- A segment is speech or an upload, never both. The database enforces this. An upload has no speaker or generations, and its text is its name. See [ADR-016](decisions/ADR-016-uploaded-audio.md).
- `audio_status` is derived. It is `missing` with no take, `current` if the take was made from the segment's present text and speaker, and `stale` otherwise. An upload is always `current`.
- Remapping a speaker to another provider voice does not mark existing audio as stale. The generation records the voice that was really used.
- Neither does a new pronunciation. The generation records the text that was really sent. See [ADR-018](decisions/ADR-018-pronunciation-and-previews.md).
- Effects do not affect `audio_status`: they apply to whatever take is in use, and a new take gets them too.
- Tracks and segments are discarded, never deleted, so any revision can be restored.
- Time is relative: a segment has a pause before it, not a place on a clock. See [ADR-017](decisions/ADR-017-timing.md).
- A generation has an asset exactly when it `succeeded`. The database enforces this.
- A workflow describes operations, and a project describes content. Neither contains the other.
