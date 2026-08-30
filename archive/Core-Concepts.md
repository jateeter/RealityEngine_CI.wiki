# Core Concepts

| Concept | Definition |
| --- | --- |
| Reality Vector | A vector of observed values with per-element comparators. |
| CriticalEventSequence | Directed graph of RealityVectors that recognizes temporal state. |
| Machine | Named set of CES graphs plus input/output perceptual mappings. |
| Perceptual Space | Dynamic shared operational vector with a 768-element compatibility floor. |
| Perception Engine | Assembles source regions into the next pushed vector. |
| Reality Engine | Processes machines and merges outputs back into perceptual space. |

## Processing Picture

```mermaid
flowchart LR
  Source[Source region] --> En[Perceptual Space En]
  En --> Em[Machine input Em]
  Em --> CES[CES graph]
  CES --> Out[Output vector]
  Out --> En
```

See [[Architecture]], [[PERCEPTUAL_SPACE_ARCHITECTURE]], and
[[Example-Machine-Compendium]] for the maintained details.
