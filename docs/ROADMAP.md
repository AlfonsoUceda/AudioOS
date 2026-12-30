# Roadmap

| Phase | Deliverable | State |
| --- | --- | --- |
| 0. Foundation | Repository, docs, tests, CI, schema | Done |
| 1. Audio Project Engine | Create a project, add text, generate speech, retrieve audio | Done, with Google voices |
| 2. Audio Studio | Edit a project visually without regenerating everything | In progress. Editing, playback and history work |
| 3. Agent editing | Request changes in natural language, with a plan and approval | In progress. Works with a rule-based planner. A language model is pending |
| 4. Provider independence | Use different providers in the same project, with usage and cost tracking | Google Chirp 3 HD works. Mixing providers is tested offline. A second real provider is pending |
| 5. Workflow engine | Automate repeatable production | Works in the API and the studio, with approval of costs. Not yet tried with an agency |
| 6. Platform beta | Public API, SDK, webhooks, permissions, limits, billing | In progress. Permissions, invitations, spending limits, API keys, webhooks and a TypeScript SDK work, tried only locally. Billing is pending |

Customer interviews should run alongside Phase 2, before Phase 3 is scoped in detail. See [PRODUCT.md](PRODUCT.md).
