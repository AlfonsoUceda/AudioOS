# Roadmap

| Phase | Deliverable | State |
| --- | --- | --- |
| 0. Foundation | Repository, docs, tests, CI, schema | Done |
| 1. Audio Project Engine | Create a project, add text, generate speech, retrieve audio | Works with the mock provider. A real provider is pending |
| 2. Audio Studio | Edit a project visually without regenerating everything | In progress. Editing, playback and history work |
| 3. Agent editing | Request changes in natural language, with a plan and approval | In progress. Works with a rule-based planner. A language model is pending |
| 4. Provider independence | Use different providers in the same project, with usage and cost tracking | Routing, usage and cost work with two offline providers. The Google Chirp 3 HD adapter is waiting for an API key |
| 5. Workflow engine | Automate repeatable production | In progress. Workflows can be defined, not run |
| 6. Platform beta | Public API, SDK, webhooks, permissions, limits, billing | Not started |

Customer interviews should run alongside Phase 2, before Phase 3 is scoped in detail. See [PRODUCT.md](PRODUCT.md).
