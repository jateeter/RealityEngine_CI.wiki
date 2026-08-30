
  ┌─────┬───────────────────────────────────────────────────────────────────────────────────────────────────────────────┬──────────────┬──────────────────┐
  │  #  │                                                     Phase                                                     │    Effort    │     Unblocks     │
  ├─────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────┼──────────────┼──────────────────┤
  │ 0   │ Integration Registry loader + /api/integrations/status                                                        │ S            │ everything       │
  ├─────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────┼──────────────┼──────────────────┤
  │ 1   │ Source Mapper + POST /api/integrations/completions                                                            │ M            │ adapters         │
  ├─────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────┼──────────────┼──────────────────┤
  │ 2   │ Trigger Envelope Dispatcher (dry-run) + /api/triggers/status                                                  │ M            │ ledger, adapters │
  ├─────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────┼──────────────┼──────────────────┤
  │ 3   │ Dispatch Ledger + 3 routes                                                                                    │ M            │ adapters, replay │
  ├─────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────┼──────────────┼──────────────────┤
  │ 4   │ Provider adapters (Ollama → localAI GraphQL → LangGraph → OpenAI → HealthKit)                                 │ L (parallel) │ full stack       │
  ├─────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────┼──────────────┼──────────────────┤
  │ 5   │ MCP gateway alignment to dotted names + policy gating                                                         │ S–M          │ tool consumers   │
  ├─────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────┼──────────────┼──────────────────┤
  │ 6   │ Visualizer surfacing (status pill, ledger drawer, envelopes inside the SequenceTooltip we just built, replay) │ M            │ operator UX      │
  └─────┴───────────────────────────────────────────────────────────────────────────────────────────────────────────────┴──────────────┴──────────────────┘

  Each phase in the doc lists exact files, acceptance criteria, dependencies, and a suggested PR. Cross-cutting concerns (Ajv schema validation, determinism CI check,
  Prometheus counters, auth middleware, C++ parity) are called out separately, and four open questions are flagged that should be decided before Phase 4 lands.

