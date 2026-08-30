# RealityEngine Deployable System Wiki

This wiki is the primary authoritative documentation surface for the
deployable RealityEngine system. It lives with `RealityEngine_CI`, which is
where the canonical documents it points at also live.

Rebuilt 30 Aug 2026. It replaces a wiki hosted on the deprecated TypeScript
prototype's repository, which had been the home of record while that repository
was the primary runtime. Pages written before July describe a system that has
since changed — the output fold, the arbiter contract, the source contract and
the observable boundary all landed after them — so they were not carried
forward. They are kept, with the reason each was retired, in
[archive/README.md](archive/README.md); their full history remains in the wiki
this one replaces.

## Start Here

- [Why This System Exists](Why-This-System-Exists) — the system's purpose, its seven
  design commitments, one complete end-to-end circuit, and what it declines to be.
- [System Document Index](System-Document-Index) — design, architecture, contract, and
  introductory documents across all ten repositories, opening with an eleven-document
  reading order for a new reader.

## Deployable System

- [Deployable System Documentation](Deployable-System-Documentation) defines
  the documentation authority model, runtime contract, deployment endpoints,
  environment names, and deployment gates.
- `RealityEngine_CI/DEPLOYMENT_CONTRACT.md` remains the executable service and
  port contract owned by CI.
- `RealityEngine_CI/INTEGRATED_SPECIFICATION.md` records the cross-repo audit,
  validation snapshot, and roadmap.

## Example Machine Corpus

- [Example Machine Compendium](Example-Machine-Compendium) — searchable index of
  all active domains, machines, AI triggers, agents, vector mappings, and
  interconnections generated from `examples/machines/*.json`.
- [Machine Interconnection Index](Machine-Interconnection-Index) — searchable
  output-to-input overlap index for domain-local and cross-domain machine
  interconnections.
- [Life Balance Machines](Life-Balance-Machines) — `100` lifestyle-psychiatry
  tracking, automation, projection, and e2e validation machines.

Current generated corpus:

- `1006` machines
- `11` active domains
- `4109` used perceptual positions
- `1361` machine-level interconnections
- `135` cross-domain interconnections

## Working Notes

Pages authored on this wiki with no repository source. Useful but not governed by the
taxonomy — check against the canonical documents before relying on a detail.

- [Critical Event Sequence ‐ First Class Objects](Critical-Event-Sequence-‐-First-Class-Objects)
  — impact review of dynamic perceptual-vector growth.
- [Life‐Safety Machine Analysis and Support](Life‐Safety-Machine-Analysis-and-Support)
  — the life-safety classifier rule and its autonomy consequences.
- [MQTT interactions with the Perceptual Engine](MQTT-interactions-with-the-Perceptual-Engine.)
  — why MQTT hooks into the PE rather than the RE.
- [API Reference](API-Reference) · [Core Concepts](Core-Concepts) ·
  [Machine Examples](Machine-Examples) · [Examples Review](Examples-Review) ·
  [Prometheus Thread](Prometheus-Thread) · [test surfaces](test-surfaces)

## Documentation Taxonomy

- [Documentation Taxonomy](Documentation-Taxonomy) — classifies every doc in
  the system into one of six categories: contract, operator guide, runtime
  implementation, integration guide, generated corpus reference, roadmap.

## General Wiki Index

<<Index of .md files>>

## Generated pages

Two pages are generated from the corpus by
`RealityEngine_CI/scripts/generate_example_machine_compendium.mjs` and should
not be hand-edited:

- [Example Machine Compendium](Example-Machine-Compendium)
- [Machine Interconnection Index](Machine-Interconnection-Index)

[Contract Snapshot](Contract-Snapshot) is likewise generated, by
`scripts/generate-contract-snapshot.sh`, from the canonical contracts in
`RealityEngine_CI`.
