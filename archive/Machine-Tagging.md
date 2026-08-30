# Machine Tagging

Every example machine has managed structured tags in `machine.metadata.tagging`.
The flat `metadata.tags` array remains the backwards-compatible search index.

| Group | Purpose |
| --- | --- |
| `domainTags` | Domain and workstream tags. |
| `capabilityTags` | Operational capabilities such as monitoring, routing, optimization, projection, compliance, or maintenance. |
| `workflowTags` | Topic and workflow search terms. |
| `integrationTags` | AI trigger, dispatchable-agent, machine-interconnect, and cross-domain tags. |
| `validationTags` | Startup, CES, and authored input-sequence coverage tags. |

Manage and validate tags from the repo:

```bash
node scripts/manage_machine_tags.mjs
node scripts/manage_machine_tags.mjs --check
node scripts/generate_example_machine_compendium.mjs
```
