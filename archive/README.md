# Archive

Pages retired in the 30 Aug 2026 wiki rebuild. They are kept because they hold
reasoning that was real at the time, not because they are current — **nothing
here should be treated as describing the system as it stands.**

## Why these were retired

Each predates July 2026, and July and August changed the things they describe:

- the **output fold** moved into the machine's atomic step, so `mergeBatch`
  carries one operation per machine (`docs/FOLD_PLACEMENT.md`)
- the **arbiter contract** was written down and gained its rule set, its
  `PRECEDENCE` determinism ranking, and acceptance criteria
  (`docs/ARBITER_CONTRACT.md`)
- the **source contract** settled registration, activity and reset
  (`SURFACE_SPEC.md`, RealityEngine_CI#163)
- the **observable boundary** was stated: the PE→RE→PE hop is internal, and
  internal augmentation is filtered rather than replicated
  (`SURFACE_SPEC.md`, "The observable boundary")

A page written before those describes a system that no longer behaves that way.
Several also referenced `RealityEngine_AI`, deprecated in June 2026 and frozen.

| page | retired because |
|---|---|
| `API-Reference.md` | superseded by `SURFACE_SPEC.md`, which is the authoritative HTTP contract |
| `Core-Concepts.md` | superseded by `MACHINE_CONCEPT.md` |
| `Machine-Examples.md` | superseded by the generated Example Machine Compendium |
| `Examples-Review.md` | a point-in-time review of examples that have since changed |
| `Machine-Tagging.md` | tagging is described by the corpus schemas in RealityEngine_Machines |
| `Life-Balance-Machines.md` | domain notes now carried by the corpus itself |
| `Life‐Safety-Machine-Analysis-and-Support.md` | predates the STA gate and the arbiter's life-safety ranking |
| `Critical-Event-Sequence-‐-First-Class-Objects.md` | predates the fold; describes per-sequence merge operations |
| `MQTT-interactions-with-the-Perceptual-Engine..md` | predates the source contract's registration/activity rules |
| `Prometheus-Thread.md` | working notes from a metrics investigation, closed |
| `test-surfaces.md` | superseded by the regression stages and their own documentation |

## Where current material lives

The canonical documents live in `RealityEngine_CI` and nowhere else —
`SURFACE_SPEC.md`, `MACHINE_CONCEPT.md`, `ARBITER_ARCHITECTURE.md`,
`docs/ARBITER_CONTRACT.md`, `docs/FOLD_PLACEMENT.md`. Runtime repositories hold
pointers to them, and `scripts/check-surface-specs.sh` enforces that they stay
pointers.

Full history for every page here, including revisions before this rebuild,
remains in the git history of the wiki this one replaced.
