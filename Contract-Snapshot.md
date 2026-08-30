# RealityEngine Contract Snapshot

Generated: `2026-08-30T04:47:20Z`

This snapshot was produced by `wiki/scripts/generate-contract-snapshot.sh`
from the canonical contract files at the commits shown below.
It is a read-only reference; edit the source files, not this page.

## Deployment Contract

Source: `RealityEngine_CI/DEPLOYMENT_CONTRACT.md`  
Commit: `dc545ade5978`  
As of:  `2026-06-29 10:32:46 -0700`

```
# RealityEngine Deployment Contract

This file is the authoritative service and port contract for the integrated RealityEngine system.
All deployment scripts, compose files, runtime presets, and local `.env.example` files should converge on this document.

## Port Ranges

| Range | Owner | Rule |
|---|---|---|
| `3000-3199` | CI Docker public RealityEngine stack | TLS/public endpoints exposed by `RealityEngine_CI` |
| `4000-4499` | `localAIStack` | local AI API, Qdrant, Redis, and local observability |
| `5000-5899` | Native RealityEngine runtimes | Deterministic RE/PE runtime pairs |
| `7340-7349` | CI bridge metrics | Host-local AI bridge metrics exporters |
| `9000-9099` | CI observability | Prometheus and observability tooling |
| `5900-5999` | Runtime registry/control plane | Multi-engine registry and control endpoints |
| `8000-8099` | External/local UI tools | OpenClaw WebUI default |
| `11434` | Ollama native | Ollama API |
| `18780-18799` | OpenClaw/xACP | OpenClaw gateway |
| `1883` | MQTT broker | Only when a broker is started locally |

## Canonical Native Runtime Pairs

| Runtime | PE | RE | Additional instances |
|---|---:|---:|---|
| Scala | `5000` | `5001` | add `+100` per instance |
| CPP | `5300` | `5301` | add `+100` per instance |
| LSP | `5600` | `5601` | add `+100` per instance |

Examples:

| Instance | PE | RE |
|---|---:|---:|
| `scala-1` | `5000` | `5001` |
| `scala-2` | `5100` | `5101` |
| `cpp-1` | `5300` | `5301` |
| `cpp-2` | `5400` | `5401` |
| `lsp-1` | `5600` | `5601` |
| `lsp-2` | `5700` | `5701` |

### Per-Runtime Instance Limits

Because each runtime's port band starts `+300` above the previous one, the maximum safe instance count per runtime **when all three runtimes are also running** is **3**.

| Runtime | Band start (PE/RE) | Safe instances when all runtimes active | Reason |
|---|---|---|---|
| Scala | 5000/5001 | ≤ 3 | scala-4 would claim 5300/5301, colliding with cpp-1 |
| CPP | 5300/5301 | ≤ 3 | cpp-4 would claim 5600/5601, colliding with lsp-1 |
| LSP | 5600/5601 | ≤ 3 | lsp-4 would claim 5900/5901, exceeding the 5000–5899 range |

If only one runtime type is in use the limit is the number of `+100` steps before reaching 5900 (i.e. Scala alone: max 9 instances).

`startUniverse.sh` enforces these limits at pre-flight: the `--engines` spec is checked for cross-runtime collisions before any process is spawned.

`3299/3300` are deprecated compatibility ports and must not be used as canonical defaults.
`3004` (Perception Engine) and `3000` (Grafana) are reserved for the CI Docker public stack and must not be native runtime defaults. The public RE endpoint `5001` is shared by design with the native Scala RE (only one may bind it at a time).

## CI Docker Public Services

| Service | URL | Notes |
|---|---|---|
| Reality Engine API | `https://localhost:5001` | Public TLS endpoint; nginx terminates TLS and proxies to `reality-engine:3000`. Port 5001 deliberately matches the native Scala RE so tooling targets one port. |
| Manager / Visualizer backend | `https://localhost:3001` | Proxies selected RE/PE runtime |
| RealityEngine Grafana | `http://localhost:3002` | Direct CI Grafana dashboard access for Docker and native multi-engine runs |
| RealityEngine Grafana TLS | `https://localhost:3000` | CI Docker mode TLS proxy (nginx → `grafana:3000`) |
| Perception Engine API | `https://localhost:3004` | Public TLS endpoint |
| Perception frontend | `https://localhost:3005` | PE UI |
| Manager frontend | `https://localhost:5173` | Vite/React UI |
| CI Loki | `https://localhost:3100` | Host-bound for Docker log driver |
| Prometheus | `http://localhost:9090` | CI metrics scrape stack |
| AI bridge metrics | `http://localhost:7342/metrics` | CI-owned OpenClaw/localAIStack operational exporter |

> **Port correction (2026-06-24):** the public Reality Engine endpoint is
> `https://localhost:5001`, **not** `:3000`. Host `:3000` is Grafana. This matches
> `nginx/tls-proxy.conf` (`listen 5001 ssl → reality-engine:3000`,
> `listen 3000 ssl → grafana:3000`) and every endpoint `startUniverse.sh` polls.

## localAIStack Services

| Service | URL | Notes |
|---|---|---|
| localAI API | `http://localhost:4000` | FastAPI orchestration |
| localAI Grafana | `http://localhost:4002` | localAI dashboard |
| Open WebUI | `http://localhost:4080` | Ollama UI |
| localAI Loki | `http://localhost:4100` | localAI logging |
| Qdrant REST | `http://localhost:4333` | Shared vector store |
| Qdrant gRPC | `localhost:4334` | Shared vector store |
| Redis | `localhost:4379` | Host-mapped Redis |
| Ollama | `http://localhost:11434` | Native macOS service |

## OpenClaw Services

| Service | URL | Notes |
|---|---|---|
| OpenClaw gateway | `http://localhost:18789` | xACP/OpenAI-compatible gateway |
| OpenClaw WebUI | `http://localhost:8080` | Configurable with `OPEN_WEBUI_PORT` |

## Required Environment Names

| Variable | Meaning |
|---|---|
| `REALITY_ENGINE_PORT` | Native RE bind port |
| `PERCEPTION_ENGINE_PORT` | Native PE bind port |
| `REALITY_ENGINE_URL` | PE or tool target for RE |
| `PERCEPTION_ENGINE_URL` / `PE_URL` | Tool target for PE |
| `RE_REGISTRY_URL` | Multi-engine registry URL |
| `VECTOR_DIMENSION` | RE/PE perceptual vector floor |
| `MACHINES_DIR` | Machine corpus path, normally `../RealityEngine_Machines/machines` |
| `QDRANT_URL` | Qdrant REST URL |
| `LOCAL_AI_API_URL` / `LOCAL_AI_BASE_URL` | localAIStack API URL |
| `INTEGRATIONS_CONFIG` | Provider/source mapping registry |
| `MQTT_BROKER_URL` | Preferred MQTT broker config |
| `MQTT_MAPPINGS_FILE` / `MQTT_MAPPINGS_JSON` | MQTT mapping registry |
| `OPENCLAW_GATEWAY_URL` / `ACP_GATEWAY_URL` | OpenClaw gateway |
| `ACP_SESSION_KEY` / `OPENCLAW_ACP_SESSION` | xACP session key |
| `HEALTHKIT_BRIDGE_ID`, `HEALTHKIT_BRIDGE_TOKEN` | HealthKit bridge identity/auth |

## Normative Rules

- Manager must prefer `RE_REGISTRY_URL` when present; static runtime presets are fallback only.
- CI Docker mode owns public `3000` (Grafana), `3004` (PE), and `5001` (RE); native runtimes must not default to `3000`/`3004`. The RE public port `5001` matches the native Scala RE on purpose so tooling targets one port — they cannot run at the same time.
- Native multi-engine allocation must use the `5000/5300/5600` bands.
- Orchestration owns `VECTOR_DIMENSION` and must propagate it to RE, PE, and tests.
- Integrated runs use `RealityEngine_Machines/machines` as the canonical machine corpus.
- localAIStack must accept `RE_URL` and `PE_URL` from orchestration instead of assuming a fixed engine mode.
- OpenClaw startup is separate from ACP integration; PE must receive ACP registry/env before dispatch is considered configured.

```

## Integrated Specification

Source: `RealityEngine_CI/INTEGRATED_SPECIFICATION.md`  
Commit: `a300e78b4307`  
As of:  `2026-08-17 07:17:59 -0700`

```
# Integrated RealityEngine Specification

This document is the cross-repository specification index for the deployable
RealityEngine system. The `_CI/wiki` gitlink is the primary authoritative
documentation surface for the deployable system. `DEPLOYMENT_CONTRACT.md`
remains the executable service, port, and environment contract. `SURFACE_SPEC.md`
remains the executable RE/PE HTTP surface for the runtimes that carry it. This
file ties those contracts together and records the documentation roadmap needed
for a full integrated deployment.

## Repository Roles

| Repository | Role | Primary specification documents |
| --- | --- | --- |
| `RealityEngine_CI` | Deployment orchestrator, Docker public endpoints, native runtime registry, full-system gates, primary wiki gitlink | `wiki/Deployable-System-Documentation.md`, `DEPLOYMENT_CONTRACT.md`, this file |
| `RealityEngine_CPP` | Native C++ RE/PE runtime and adapter CLI | `SURFACE_SPEC.md`, `README.md`, `docs/INTEGRATION_ARCHITECTURE.md` |
| `RealityEngine_Scala` | Scala RE/PE runtime and active reference implementation | `SURFACE_SPEC.md`, `README.md`, `perception-engine/docs/HEALTHKIT_SPEZI_BRIDGE.md` |
| `RealityEngine_LSP` | Common Lisp RE/PE runtime | `SURFACE_SPEC.md`, `README.md`, `docs/CONFIGURATION_EQUIVALENCE.md` |
| `RealityEngine_Manager` | Visualizer, operator controls, registry-aware runtime switching | `SURFACE_SPEC.md`, `README.md` |
| `RealityEngine_Machines` | Authoritative machine corpus, domain policy, trigger contracts, machine validation | `README.md`, `docs/REALITY_PERCEPTION_OPERATIONS.md`, `docs/ARCHITECTURE_AUDIT.md` |

## Authoritative Contract Stack

1. `RealityEngine_CI/wiki/Deployable-System-Documentation.md`
   Defines the primary published documentation surface for deployable-system
   operations and links to the executable contract files.

2. `RealityEngine_CI/DEPLOYMENT_CONTRACT.md`
   Defines service ownership, port bands, environment names, native runtime
   pairs, Docker public endpoints, localAIStack ports, OpenClaw ports, and
   normative deployment rules.

3. `SURFACE_SPEC.md`
   Defines the canonical RE and PE API surfaces. Copies must be byte-identical
   across `RealityEngine_CPP`, `RealityEngine_LSP`, `RealityEngine_Scala`, and
   `RealityEngine_Manager`.

4. `RealityEngine_Machines/docs/REALITY_PERCEPTION_OPERATIONS.md`
   Defines how machines, perceptual regions, RE transitions, PE sources,
   dispatch, and write-back operate as one system.

5. Runtime-local README and integration docs
   Explain local build and operator usage, but must not override the documents
   above.

## Deployment Contract Summary

Native runtime ports:

| Runtime | PE | RE |
| --- | ---: | ---: |
| Scala | `5000` | `5001` |
| CPP | `5300` | `5301` |
| LSP | `5600` | `5601` |

CI Docker public endpoints:

| Service | URL |
| --- | --- |
| Reality Engine API | `https://localhost:3000` |
| Manager / Visualizer backend | `https://localhost:3001` |
| Perception Engine API | `https://localhost:3004` |
| Manager frontend | `https://localhost:5173` |

Shared support services:

| Service | URL |
| --- | --- |
| localAI API | `http://localhost:4000` |
| Qdrant REST | `http://localhost:4333` |
| Ollama | `http://localhost:11434` |
| OpenClaw gateway | `http://localhost:18789` |

## Required Environment Names

Every deployment-facing script and runtime should support these names:

| Variable | Purpose |
| --- | --- |
| `REALITY_ENGINE_PORT` | Native RE bind port |
| `PERCEPTION_ENGINE_PORT` | Native PE bind port |
| `REALITY_ENGINE_URL` | PE target for RE |
| `PERCEPTION_ENGINE_URL` / `PE_URL` | Tool target for PE |
| `RE_REGISTRY_URL` | Multi-engine registry URL for Manager and tests |
| `VECTOR_DIMENSION` | Dense compatibility floor for RE/PE vectors |
| `MACHINES_DIR` | Machine corpus path |
| `QDRANT_URL` | Shared Qdrant REST URL |
| `LOCAL_AI_API_URL` / `LOCAL_AI_BASE_URL` | localAIStack API URL |
| `INTEGRATIONS_CONFIG` | PE source and provider registry |
| `HEALTHKIT_BRIDGE_ID`, `HEALTHKIT_BRIDGE_TOKEN` | HealthKit bridge identity and optional token |

## Documentation Audit Findings

Current state:

- Runtime startup defaults are aligned to the canonical native port bands.
- HealthKit bridge templates use runtime-specific PE ports: Scala `5000`,
  CPP `5300`, LSP `5600`.
- `RealityEngine_Machines` owns the machine corpus and validates with zero hard
  corpus errors in compatibility mode.
- `RealityEngine_Manager` supports registry-aware runtime switching through
  `RE_REGISTRY_URL`.

Remaining documentation gaps:

- Historical examples still exist in some runtime docs. These must be labeled
  as deprecated compatibility examples when they mention `3299`, `3300`, or
  `VECTOR_DIMENSION=768`.
- The surface specification has multiple copies. CI must enforce byte-for-byte
  equality so doc drift is caught before deployment.
- Machine operations need to be described from the point of view of both RE
  and PE. That specification now lives in
  `RealityEngine_Machines/docs/REALITY_PERCEPTION_OPERATIONS.md`.
- Multi-engine conformance must require at least two registered engines in the
  multi-engine job. Single-engine smoke should remain a separate test class.

## Full Deployment Gates

The integrated system is deployable only when all of the following pass from a
clean source state:

| Gate | Command |
| --- | --- |
| CPP build | `make all` in `RealityEngine_CPP` |
| CPP unit tests | `make test` in `RealityEngine_CPP` |
| CPP HealthKit e2e | `make e2e-healthkit-spezi` in `RealityEngine_CPP` |
| Scala RE compile | `sbt compile` in `RealityEngine_Scala` |
| Scala PE compile | `sbt compile` in `RealityEngine_Scala/perception-engine` |
| Scala HealthKit e2e | `make e2e-healthkit-spezi` in `RealityEngine_Scala/perception-engine` |
| LSP build | `make build` in `RealityEngine_LSP` |
| LSP tests | `make test` in `RealityEngine_LSP` |
| LSP HealthKit e2e | `make e2e-healthkit-spezi` in `RealityEngine_LSP` |
| Manager frontend build | `npm run build` in `RealityEngine_Manager/visualizer/frontend` |
| Machines corpus validation | `bash scripts/validate-corpus.sh` in `RealityEngine_Machines` |
| Ingress/egress semantic guardrails | `bash scripts/validate-guardrails.sh` in `RealityEngine_Machines` |
| CI shell lint | `bash -n startUniverse.sh stopUniverse.sh statusUniverse.sh scripts/*.sh scripts/tests/*.sh` in `RealityEngine_CI` |
| Surface spec drift | `bash scripts/check-surface-specs.sh` in `RealityEngine_CI` |
| Multi-engine conformance | `_CI/startUniverse.sh --no-openclaw --skip-seed --engines=scala:1,lsp:1` plus `RealityEngine_Machines/tests/integration/multi-instance.spec.ts` |
| Corpus exit criteria | `python3 scripts/check-corpus-exit-criteria.py --machines RealityEngine_Machines --openclaw localOpenClawStack` in `RealityEngine_CI` |
| OWL reasoning, minimal corpus | `npm run owl:reason:corpus` in `RealityEngine_Machines` (ELK + HermiT, ~5s) |
| OWL reasoning, every domain | `npm run owl:reason:domains` in `RealityEngine_Machines` — **cyclic, not per-PR** |
| Arbiter conformance, 9a | `bash scripts/regression-test.sh --execute --profile hosted --machine-corpus=arbiter-fixture` in `RealityEngine_CI` |
| Arbiter conformance, 9b | `bash scripts/regression-test.sh --execute --profile local --machine-corpus=arbiter-fixture` in `RealityEngine_CI` |

**Routine validation never loads the full corpus.** The regression lanes boot a
minimal provable corpus — chosen to be provable rather than merely small, since
it carries the machine classes, the bus and the fixtures the contracts are
stated against. Full-corpus validation runs manually or on a cycle: every domain
and the corpus-wide merge both live in the weekly `owl-corpus-wide` workflow.

That separation is load-bearing as the corpus grows. Domains, machines and CES
all expand at MVP, and a gate whose cost scales with the thing it guards is a
gate that eventually gets switched off — worse than a smaller gate that keeps
running.

Both arbiter gates need the fixture corpus, not `standard-deployment`. That
corpus has zero contended cells, so a run against it reports success whether or
not an arbiter exists — the gap RealityEngine_CI#123 was filed about, and the
reason the stage refuses to claim a pass on a corpus it cannot exercise.

**The two fixtures belong to different lanes, by design.** 9a is machine/machine
contention: it needs the corpus and the engines and nothing else, so it runs on
both lanes. 9b is machine/provider contention, and its declared non-machine
writer is an ACP source — so it needs the **full system**, and OpenClaw, Ollama
and the HealthKit bridge run **only on the local lane**. The hosted profile
refuses all three outright.

Replaying the contribution rather than taking it from a live agent run, which
`ARBITER_CONTRACT.md` §8.0 requires, removes the need for a live *gateway*. It
does not conjure a PE integration surface the lane never started. A hosted run
reporting 9b unexercised is therefore complete, not partial, and
machine/provider contention is proven on the local lane or not at all.

## Current Validation Snapshot

As of 2026-06-16, all deployment gates are green:

- CPP build: `make all`
- CPP unit tests: `make test`
- CPP HealthKit Spezi e2e: `make e2e-healthkit-spezi`
- CPP full corpus e2e: `make e2e` — previously blocked by a Boost.Beast
  8 MB HTTP response body limit that caused the PE to silently bootstrap
  0 machines from the ~10 MB `/api/machines` response; resolved in
  `RealityEngine_CPP` commit `85f3632` by switching both HTTP and HTTPS
  read paths to `response_parser` with an unlimited body limit
- Scala RE compile: `sbt compile`
- Scala PE compile: `sbt compile`
- LSP build: `make build`
- Manager frontend build: `npm run build`
- Manager backend build: `npm run build`
- Machines corpus validation: `bash scripts/validate-corpus.sh`
- Ingress/egress semantic guardrails: `bash scripts/validate-guardrails.sh` — validates the
  projected 941-lane ingress graph and the 50-case decision-parity suite against
  `semantics/shapes/re-guardrails.shacl.ttl`. Skips with exit 0 when pyshacl is absent,
  so CI containers must install it for the gate to be real.
- CI shell lint: `bash -n startUniverse.sh stopUniverse.sh statusUniverse.sh scripts/check-surface-specs.sh scripts/*.sh scripts/tests/*.sh`
- Surface spec drift: `bash scripts/check-surface-specs.sh`

No known deployment blockers remain.

## Roadmap To Full Integrated Specifications

### Phase 1: Freeze Contract Sources

- Treat the `_CI/wiki` gitlink as the primary deployable-system documentation
  surface, backed by `DEPLOYMENT_CONTRACT.md`, `SURFACE_SPEC.md`, and this file
  as executable contract artifacts.
- Add a CI check that fails when runtime `SURFACE_SPEC.md` copies differ.
- Keep runtime README files descriptive and link back to these authorities.

### Phase 2: Remove Documentation Drift

- Replace old native examples that use `3299/3300` with canonical runtime
  ports, or explicitly mark them as deprecated compatibility examples.
- Standardize all references to `VECTOR_DIMENSION=7680` as the deployment
  floor. Smaller values may appear only in algorithm examples or test fixtures
  that are clearly scoped.
- Keep HealthKit Spezi bridge examples runtime-specific.

### Phase 3: Enforce Runtime Parity

- Require all runtime builds and HealthKit BP/exercise/sleep e2e tests.
- Keep smoke scripts in each runtime repo and use the same `--target` and
  `--pe-target` argument names.
- Promote failures in startup scripts, registry loading, source ingest, and
  multi-engine routing to hard failures.

### Phase 4: Validate Multi-Engine Deployment

- Start one runtime at a time through `_CI/startUniverse.sh`.
- Seed `RealityEngine_Machines`.
- Verify Manager reads `RE_REGISTRY_URL` and can switch active runtime.
- Run a true two-runtime multi-instance conformance job.

### Phase 5: Publish Release Contract

- Tag the six repositories at compatible commits.
- Record the deployment contract version and surface spec hash in release
  notes.
- Keep the machine corpus validation summary with the release artifact.

```

## Surface Specification (single master)

Source: `RealityEngine_CI/SURFACE_SPEC.md`  
Commit: `471a5a6d01be`  
As of:  `2026-08-29 19:09:55 -0700`

```
# RealityEngine Canonical Surface Specification

**Version:** 1.2.0  
**Date:** 2026-08-27  
**Scope:** All production runtimes — CPP, LSP, Scala, and the TypeScript PE

**This file is the single master.** It lives here, in `RealityEngine_CI`, and
nowhere else. Each runtime repository holds a `SURFACE_SPEC.md` that points
back to this one; those pointers are not copies and must never be forked into
copies. `scripts/check-surface-specs.sh` enforces that.

This document is the authoritative HTTP API contract for the RealityEngine platform. Every route listed here must be implemented by every runtime. The Manager frontend is built against this surface and performs no runtime-specific branching.

Runtimes: `CPP` = RealityEngine_CPP · `LSP` = RealityEngine_LSP · `Scala` = RealityEngine_Scala

The **TypeScript Perception Engine** in `RealityEngine_Manager`
(`perception-engine/backend/`) is a fourth implementation of the PE half of
this surface. Earlier revisions scoped the contract to the three native
engines and omitted it, which let it drift unnoticed — it carried the same
`POST /api/reset` defect as the other three and was found only when the
contract was written down (RealityEngine_CI#163, #166). Where this document
says "every runtime", the TypeScript PE is included for PE routes.

Consumers/tooling: `Manager` = RealityEngine_Manager · `CI` = RealityEngine_CI

---

## The observable boundary

**This document specifies the externally observable interface.** Everything
below — every route, every payload shape, every ordering rule — is a statement
about what a runtime presents to something outside itself.

**The PE→RE→PE path is internal to an engine pair.** Each instance's Perception
Engine talks to its own Reality Engine and back. That hop is not the observable
interface; it is how one pair does its work.

Three consequences, and none of them was written down before:

**1. Internal augmentation is permitted, and is not divergence.** A runtime may
carry more on its internal hop than another does — a packed representation, a
debug projection, a cached resolution, a field one implementation finds useful
and another has no need for. Two pairs doing the same work by different
internal means are not in disagreement.

**2. The boundary filters; it does not replicate.** When internal augmentation
reaches the observable interface, the correct handling is to filter it out
there — not to require every other runtime to implement it. Byte equivalence is
a property of the observable interface. Forcing internal parity in order to
achieve it inverts the requirement, and can cost real work: `valuesPacked`
(#208) was very nearly "fixed" by implementing base64 bit-packing in a third
runtime, byte-for-byte across three languages, to satisfy a field **no consumer
reads**.

**3. The scope of "every runtime must emit it" is this document.** The rule
under "Sensor source payload" — *a field only some runtimes emit is a defect in
the payload contract, not a feature of those runtimes* — is true **of the
observable interface**. It is not a claim about internal hops. Read as
universal it turns every internal difference into a defect, which is the
ambiguity that produced #208.

### What is observable

Everything reachable by a consumer that is not the pair itself: the Manager,
the CI regression stages, the MCP surface, an operator with `curl`. In practice
that is every route in this document.

What is **not** observable, and therefore not governed here: the request the PE
makes of its own RE and the response it gets back, except insofar as the PE
then presents that content on a route listed here. A PE that asks its RE for
more than it reports is doing its job.

### Already-settled instances

Two cases were resolved this way before the rule was stated, and both were
discovered rather than declared — which is the cost this section is meant to
end:

- **`valuesPacked`** on `mergeBatch` entries. Emitted by LSP and C++ under
  `compact`, absent on Scala, consumed by nothing.
  `scripts/lib/parity_identity.py` already treats it correctly — reported under
  `shape_only_keys`, never compared — and cites this section for why.
- **`perceptualSpaceIsDebugProjection`**. `step.perceptualSpace` is a debug
  rendering rather than an authoritative surface. A runtime is not obliged to
  make it byte-comparable, and comparing it produced a retracted 13-cell
  "divergence" that was a rendering difference.

`mergeBatch` itself is observable and governed: `docs/FOLD_PLACEMENT.md` §1
enumerates the `MergeOperation` shape, and §5a of that document records that a
runtime carrying an additional *internal* field is not violating that
enumeration.

---

## Reality Engine (RE) Surface

Served by `reality_engine_server` (CPP), `reality-service` (LSP), `Routes` (Scala).  
Default ports: Scala 5001 · CPP 5301 · LSP 5601

### Info & Health

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| GET | `/` | ✓ | ✓ | ✓ |
| GET | `/api` | ✓ | ✓ | ✓ |
| GET | `/api/health` | ✓ | ✓ | ✓ |
| GET | `/api/metrics` | ✓ | ✓ | ✓ |

### Configuration

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| GET | `/api/config` | ✓ | ✓ | ✓ |
| PUT | `/api/config/dimension` | ✓ | ✓ | ✓ |
| PUT | `/api/config/threshold` | ✓ | ✓ | ✓ |

### Runtime Introspection

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| GET | `/api/runtime/metrics` | ✓ | ✓ | ✓ |
| GET | `/api/runtime/vector-space` | ✓ | ✓ | ✓ |
| GET | `/api/runtime/storage-footprint` | ✓ | ✓ | ✓ |
| GET | `/api/runtime/options` | ✓ | ✓ | ✓ |
| PATCH | `/api/runtime/options` | ✓ | ✓ | ✓ |

### Vectors

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| POST | `/api/vectors/search` | ✓ | ✓ | ✓ |
| POST | `/api/vectors` | ✓ | ✓ | ✓ |
| GET | `/api/vectors/:id` | ✓ | ✓ | ✓ |
| DELETE | `/api/vectors/:id` | ✓ | ✓ | ✓ |

### Sequences

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| GET | `/api/sequences` | ✓ | ✓ | ✓ |
| POST | `/api/sequences` | ✓ | ✓ | ✓ |
| GET | `/api/sequences/:id` | ✓ | ✓ | ✓ |
| DELETE | `/api/sequences/:id` | ✓ | ✓ | ✓ |
| POST | `/api/sequences/:id/reset` | ✓ | ✓ | ✓ |
| POST | `/api/sequences/:id/vectors` | ✓ | ✓ | ✓ |
| POST | `/api/sequences/persist` | ✓ | ✓ | ✓ |

### Engine

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| GET | `/api/engine/stats` | ✓ | ✓ | ✓ |
| GET | `/api/engine/active` | ✓ | ✓ | ✓ |
| GET | `/api/engine/history` | ✓ | ✓ | ✓ |
| GET | `/api/engine/orev-history` | ✓ | ✓ | ✓ |
| GET | `/api/engine/isre-history` | ✓ | ✓ | ✓ |
| POST | `/api/engine/process` | ✓ | ✓ | ✓ |
| POST | `/api/engine/reset` | ✓ | ✓ | ✓ |

#### `GET /api/engine/history` — the `/api/engine/process` audit trail

One record per `POST /api/engine/process` call, newest first, capped at 256:
`{"type": "engine-process", "result": …}`. `?limit=n` returns the n most recent.

This path meant three different things. C++ served the audit trail; LSP pushed
step records onto the same list and served both from it, so the endpoint
returned steps here and audit envelopes there; Scala served the CES transition
history. An observer asking one question of three engines got three kinds of
answer — the observability contract broken on a public surface, not a
behavioural difference (RealityEngine_CI#148).

Step records live at `GET /api/perceptual-simulation/history` and only there.
Scala's CES transition history remains available in-process and is still
counted by `ces_history_size` in `/api/metrics`; it is not a surface.

#### Trajectory histories

The two histories the cross-engine trajectory proof reads. What an engine is
actually presented with at step n is the seed mutated by arbitration feedback
from step n-1:

```
ISRE(1) = ISRESeed(1)
ISRE(n) = mergeBatch( ISRESeed(n), arbiter(OREV(n-1)) )

ISRE-History = {ISRE(1) … ISRE(n)}
OREV-History = {OREV(1) … OREV(n-1)}
```

**`ISRESeed(n)` is composed, not supplied.** It is the merge of the `n`-th
vector of every active test source, each written into its own machine's input
region — so one push advances every machine's sequence together, and the seed
queue is as long as the longest interned sequence. Those sources come from
machine ingestion (see "Machine ingestion" under Sources & Sensors); the seed
is the corpus's own stimulus.

This is not optional detail. A probe that registers its own source and pushes
values through it is measuring a **synthetic** stimulus: it exercises whatever
region it chose rather than the corpus, and three engines can agree on it while
disagreeing on everything the corpus would have driven. Any parity gate must
compose the seed from the interned test sources, and
`scripts/regression-trajectory-parity.py` is the definition of that comparison.

Every engine given the same corpus must produce the same two histories. That is
the claim the multi-engine deployment rests on, and neither history is
observable from a single-step response — two engines can agree at every step
examined in isolation and still be on different trajectories.

**OREV(n)** — the output reality event vector: the resolved output-cell writes
committed by the corpus at step n. Observed at the commit, which is the only
instant the corpus's output for the step exists as a single-valued vector.

**ISRE(n)** — the input space reality event vector: the perceptual space as
presented to the corpus at step n. Observed immediately before the machines'
input snapshots are extracted from it.

The merge is not performed by the Reality Engine and is not observed here. The
Perception Engine assembles `ISRE(n)` from its sources — which the previous
step's output regions feed — and delivers it by push; the engine records what
it was presented with. So `ISRE-History` is the sequence of inputs the corpus
actually saw, whatever produced them, which is the only reading under which two
engines agreeing on it means anything.

Both observations are **atomic**: each is captured at its own point inside the
step and the pair is appended in one action, so the recorded entry and the
state the corpus saw cannot differ, and no observer can read a step whose
trajectories are half-written. Nothing needs to reconstruct a history after the
fact.

Arbiter *internals* are deliberately not covered. `mergeBatch` is a private
algorithm expected to change under training; its **effect** is fully captured
as the gap between `ISRESeed(n)` and `ISRE(n)`, without inspecting it.

Entry shape, both endpoints:

| Key | Notes |
|-----|-------|
| `stepNumber` | The step this entry records |
| `length` | Cells in the full input space — the dense width |
| `nonZero` | `[{index, value}]`, **ascending index**. A cell absent from this list is zero. |

Sparse because the dense vector is 16k+ cells of which a handful are ever
non-zero; lossless because `length` and the pairs reconstruct the dense vector
exactly, which is what makes a first-divergent-index comparison possible.

Ordering is **ascending `stepNumber`, oldest first** — the opposite of the step
history, which is newest-first because it is read as "what just happened".
These are read as sequences compared element by element, and the index of the
first disagreement is the answer they exist to give.

`?from=n` selects the first `stepNumber` to include; `?limit=n` caps the entries
returned from there. Both default to the whole history, which is capped at 1024
entries and cleared by `POST /api/reset`.

Regions are not compared. They are an abstraction laid across the input space
reality vector: it is the vector that must be equivalent, and region
equivalence follows from it.

### Machines

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| GET | `/api/machines` | ✓ | ✓ | ✓ |
| POST | `/api/machines` | ✓ | ✓ | ✓ |
| GET | `/api/machines/:id` | ✓ | ✓ | ✓ |
| PUT | `/api/machines/:id` | ✓ | ✓ | ✓ |
| PATCH | `/api/machines/:id` | ✓ | ✓ | ✓ |
| DELETE | `/api/machines/:id` | ✓ | ✓ | ✓ |
| POST | `/api/machines/:id/process` | ✓ | ✓ | ✓ |
| POST | `/api/machines/:id/process-universal` | ✓ | ✓ | ✓ |
| POST | `/api/machines/:id/whatif` | ✓ | ✓ | ✓ |
| POST | `/api/machines/:id/whatif-universal` | ✓ | ✓ | ✓ |
| POST | `/api/machines/process-universal/all` | ✓ | ✓ | ✓ |
| GET | `/api/machines/json/list` | ✓ | ✓ | ✓ |
| GET | `/api/machines/json/:name` | ✓ | ✓ | ✓ |
| POST | `/api/machines/json/import` | ✓ | ✓ | ✓ |
| GET | `/api/machines/:id/export` | ✓ | ✓ | ✓ |
| GET | `/api/machines/:id/checkpoints` | ✓ | ✓ | ✓ |
| POST | `/api/machines/:id/checkpoints` | ✓ | ✓ | ✓ |
| POST | `/api/machines/:machineId/checkpoints/:cpId/restore` | ✓ | ✓ | ✓ |
| DELETE | `/api/machines/:machineId/checkpoints/:cpId` | ✓ | ✓ | ✓ |
| GET | `/api/buses/semantic` | ✓ | ✓ | ✓ |
| GET | `/api/buses/semantic/:id` | ✓ | ✓ | ✓ |

### Machine Graph

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| GET | `/api/machine-graph` | ✓ | ✓ | ✓ |

### Perceptual Simulation

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| POST | `/api/perceptual-simulation/configure/chunk` | ✓ | ✓ | ✓ |
| POST | `/api/perceptual-simulation/configure/commit` | ✓ | ✓ | ✓ |
| POST | `/api/perceptual-simulation/start` | ✓ | ✓ | ✓ |
| POST | `/api/perceptual-simulation/stop` | ✓ | ✓ | ✓ |
| POST | `/api/perceptual-simulation/step` | ✓ | ✓ | ✓ |
| POST | `/api/perceptual-simulation/reset` | ✓ | ✓ | ✓ |
| GET | `/api/perceptual-simulation/state` | ✓ | ✓ | ✓ |
| GET | `/api/perceptual-simulation/history` | ✓ | ✓ | ✓ |

#### Active regions

`activeRegions` is emitted on every simulation step and **is ordered**. The
canonical order is `offset`, then `length`, then `machineId`, then `type`, all
ascending. Every runtime sorts before serializing; a consumer may rely on it,
and a byte comparison of the field is meaningful.

`machineId` is part of the key so the order is total. `offset`+`length`+`type`
alone is not — two machines may target the same region, which is precisely the
contended case the arbiter exists for, and leaving those two entries in
map-iteration order would reintroduce the defect below on exactly the cells
that matter most.

This is a fixed order rather than a declared-unordered field. Byte equivalence
is the acceptance test for these contracts, so a field that carries no order but
is compared as though it does cannot be checked at all — and that was the state
this replaces. All three runtimes built the list by walking their own machine
collection, each in its own iteration order, and reported the **same fifteen
regions in three different orders** (#197):

```
cpp-1 vs lsp-1:    order differs | set SAME
cpp-1 vs scala-1:  order differs | set SAME
lsp-1 vs scala-1:  order differs | set SAME
```

Because no two runtimes agreed byte-for-byte, the clustering in the
universal-vectors stage never found a majority, and **every** divergence in
that stage reported as "no majority — runtimes split evenly" regardless of what
the engines had actually done. An unactionable verdict on every run, which
masked the real content of #162 for as long as that issue was open.

Implemented in `reality.cpp` (`std::sort` after the machineResults walk),
`PerceptualSpaceSimulator.scala` (`sortBy`), and `reality-service.lisp`
(`sort-active-regions`, replacing an `nreverse` that only undid push order and
carried no meaning).

### Sampler

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| POST | `/api/sampler/start` | ✓ | ✓ | ✓ |
| POST | `/api/sampler/stop` | ✓ | ✓ | ✓ |
| POST | `/api/sampler/sample` | ✓ | ✓ | ✓ |
| GET | `/api/sampler/stats` | ✓ | ✓ | ✓ |

### Perception

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| POST | `/api/perception/observe` | ✓ | ✓ | ✓ |
| POST | `/api/perception/diagnostic` | ✓ | ✓ | ✓ |
| POST | `/api/perceive` | ✓ | ✓ | ✓ |

### Governance

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| GET | `/api/governance/route` | ✓ | ✓ | ✓ |

### Demos

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| GET | `/api/demo/multi-step` | ✓ | ✓ | ✓ |
| GET | `/api/demo/data-center` | ✓ | ✓ | ✓ |
| GET | `/api/demo/kleene-star` | ✓ | ✓ | ✓ |

### Streaming

| Protocol | Path | CPP | LSP | Scala |
|----------|------|-----|-----|-------|
| SSE | `/api/engine/stream` | ✓ | ✓ | ✓ |

---

## Perception Engine (PE) Surface

Served by `perception_engine_server` (CPP), `perception-service` (LSP), `PerceptionRoutes` (Scala).  
Default ports: Scala 5000 · CPP 5300 · LSP 5600

### Info & Health

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| GET | `/` | ✓ | ✓ | ✓ |
| GET | `/api/health` | ✓ | ✓ | ✓ |
| GET | `/api/state` | ✓ | ✓ | ✓ |

### Push Cycle

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| POST | `/api/push` | ✓ | ✓ | ✓ |
| GET | `/api/push/:id` | ✓ | ✓ | ✓ |
| POST | `/api/auto/start` | ✓ | ✓ | ✓ |
| POST | `/api/auto/stop` | ✓ | ✓ | ✓ |

#### `POST /api/push` response shape

The push response is how the Reality Engine's result travels back to the
Perception Engine, and it is a contract, not an implementation detail. Every
runtime emits the same `step` object with the same keys.

This was not previously specified, and all three runtimes diverged — for an
identical computation. LSP omitted `perceptualSpace` under `compact` and emitted an
`inputVector` the others did not, and Scala omitted `eventBus` and
`perceptualSpaceIsDebugProjection` entirely and ignored `compact`. Anything
walking the response saw three different pictures of the same reality, which is
what the cross-runtime parity stage was reporting as engine divergence.

`step` keys, every runtime:

| Key | compact | full | Notes |
|-----|---------|------|-------|
| `stepNumber` | ✓ | ✓ | |
| `timestamp` | ✓ | ✓ | |
| `perceptualSpace` | ✓ | ✓ | **Always present.** The reality vector after the step — the reason the response exists. |
| `perceptualSpaceIsDebugProjection` | ✓ | ✓ | |
| `activeRegions` | ✓ | ✓ | |
| `mergeBatch` | ✓ | ✓ | |
| `eventBus` | ✓ | ✓ | |
| `machineResults` | — | ✓ | Per-machine detail; omitted when `compact` |

`compact: true` omits exactly `machineResults` — the heavy per-machine payload —
and nothing else. A runtime that ignores `compact` does not satisfy the
contract: `compact` is what makes the response affordable at corpus scale.

`inputVector` is deliberately **not** in the contract. LSP emitted one; the
other two never did. The Perception Engine assembled that vector and sent it,
so echoing it back is redundant, and C++'s `SimulationStep` has no step-level
input vector to echo — only per-machine ones inside `machineResults`.

Verified live by `RealityEngine_CI/scripts/regression-pe-step-contract.py`,
which drives a push against every running PE and compares the emitted key sets
against this table. It runs as the `pe-step-contract` stage of the regression
lane, so the contract is observable rather than aspirational.

### Configuration & Reset

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| PATCH | `/api/config` | ✓ | ✓ | ✓ |
| POST | `/api/reset` | ✓ | ✓ | ✓ |

`POST /api/reset` is presence plus a post-state, not presence alone. Per
`RealityEngine_CI#163` points 3 and 4:

- **Run state is cleared.** `globalStep` returns to 0, the persistent vector is
  zeroed, test cursors rewind to step 0, RandomWalk state is re-seeded, and the
  route clears `lastPush`.
- **Membership is untouched.** Reset never manufactures a source and never
  re-derives the set from boot configuration or the corpus. Doing so would drop
  every integration registered dynamically since boot.
- **Activity is validated, not assigned.** Each source's `active` is recomputed
  from the rules for its kind, against the run state just cleared — sensor:
  active iff holding a value inside its TTL; test: active iff its interned
  sequence is non-empty; simulated: active. The prior flag is not consulted, so
  an operator-deactivated source is re-armed if it validates active: a pause is
  run state, and reset clears run state. `lastValue` and `lastUpdated` survive.

### Sources & Sensors

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| GET | `/api/sources` | ✓ | ✓ | ✓ |
| POST | `/api/sources` | ✓ | ✓ | ✓ |
| PATCH | `/api/sources/:id` | ✓ | ✓ | ✓ |
| DELETE | `/api/sources/:id` | ✓ | ✓ | ✓ |
| POST | `/api/sources/bootstrap-from-machines` | ✓ | ✓ | ✓ |
| POST | `/api/sensors/:sensorId` | ✓ | ✓ | ✓ |

Sources are declared by integrations, and declaration is never a side effect of
a read. An integration registers either at boot from configuration or
dynamically at runtime; the event is the same either way, and it declares the
full source set immediately, completely and inactive, so `GET /api/sources`
reflects it before any traffic arrives. Membership changes only on
register/deregister — reads, pushes and resets do not move it.

#### Sensor source payload

A sensor source serializes `sensorId`, `lastValue`, `lastUpdated`, `ttlMs` and,
when set, `origin` — alongside the fields common to every source kind. **It
does not carry derived freshness.** `ageMs` and `stale` are not part of the
shape, and a runtime must not add them.

They were emitted by LSP and by the Manager TypeScript PE, and not by C++ or
Scala, so `GET /api/sources` could not be byte-compared across runtimes at all;
`regression-reset-contract.py` had to skip the comparison and document why
rather than fake a pass (#176).

Removed rather than canonicalized, on two grounds. Nothing consumed them — the
visualizer declared both optional in `types.ts` and read neither. And `active`
already answers the question `stale` was introduced for: since `active` reports
`stored AND validated` at every read, a sensor past its TTL reports inactive
without the caller doing TTL arithmetic. A consumer that wants the arithmetic
anyway has `lastUpdated` and `ttlMs`, both of which stay on the payload.

The general rule this is an instance of: **a field that only one or two
runtimes emit is a defect in the payload contract, not a feature of those
runtimes.** Either every runtime emits it and this document says so, or none
does. Derived values that a caller can compute from fields already present
should be the ones that go.

That rule is scoped to the **observable interface** — see "The observable
boundary" above. It is not a claim about the PE→RE→PE hop, where a runtime may
carry more than another without that being divergence. Read as universal it
makes every internal difference a defect, which is how `valuesPacked` came to
be filed as one (#208).

### Machine ingestion

**Interning a machine's test source is part of ingesting the machine, not an
optional extra, and it happens by default on every runtime.**

When a machine is ingested, the runtime interns its `metadata.inputSequences`
as a **test source over that machine's own input region**. One machine, one test
source, declared inactive like any other source. This is the same path on C++,
LSP and Scala, and it runs unless explicitly suppressed.

That source set is not incidental — **it is the material the ISRE seed queue is
composed from**. See "Trajectory histories" above: `ISRESeed(n)` is the merge of
every active test source's `n`-th vector, each written into its own machine's
region. A runtime holding a corpus but no test sources has nothing to be
presented with, and a parity comparison against it measures a synthetic
stimulus rather than the corpus's own.

`PE_SOURCE_BOOTSTRAP` governs the boot-time intern, mirroring
`startUniverse.sh --pe-source-bootstrap`:

| value | behaviour |
|---|---|
| unset | **intern at boot** — the default |
| `auto`, `on`, `1`, `true`, `yes` | intern at boot |
| `off`, `0`, `false`, `no` | do not intern at boot |

`off` exists for a harness that registers sources itself and does not want the
boot set pre-empting it — `scripts/test-corpus-parity-loop.sh` passes it for
exactly that reason, because it drives its own `bootstrap-from-machines` after
each incremental load. `POST /api/sources/bootstrap-from-machines` is the
dynamic path and is unaffected by the flag in either direction.

Machine-derived test sources are the one source kind that does **not** wait for
an external integration to register: they arrive with the machines. Every other
kind — MQTT, ACP, MCP, HealthKit, localAI — is external and registers on its
own terms, per the paragraph above.

Activity is earned, and only by ingress. A sensor source is active iff it holds
a value inside its TTL: registration declares it inactive whatever flag the
caller asks for, the first value makes it active, and the TTL lapsing —
observed at the next reset — makes it inactive again.

### Signals

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| POST | `/api/signals` | ✓ | ✓ | ✓ |

### Machines Proxy

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| GET | `/api/machines` | ✓ | ✓ | ✓ |

### Integrations

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| GET | `/api/integrations/status` | ✓ | ✓ | ✓ |
| POST | `/api/integrations/completions` | ✓ | ✓ | ✓ |
| GET | `/api/integrations/ollama/status` | ✓ | ✓ | ✓ |
| POST | `/api/integrations/ollama/dispatch` | ✓ | ✓ | ✓ |
| GET | `/api/integrations/openai/status` | ✓ | ✓ | ✓ |
| POST | `/api/integrations/openai/dispatch` | ✓ | ✓ | ✓ |
| GET | `/api/integrations/acp/status` | ✓ | ✓ | ✓ |
| POST | `/api/integrations/acp/dispatch` | ✓ | ✓ | ✓ |
| GET | `/api/integrations/healthkit/status` | ✓ | ✓ | ✓ |
| POST | `/api/integrations/healthkit/ingest` | ✓ | ✓ | ✓ |
| GET | `/api/integrations/carekit/status` | ✓ | ✓ | ✓ |
| POST | `/api/integrations/carekit/ingest` | ✓ | ✓ | ✓ |
| GET | `/api/integrations/localai/status` | ✓ | ✓ | ✓ |
| GET | `/api/integrations/localai/catalog` | ✓ | ✓ | ✓ |
| POST | `/api/integrations/localai/bootstrap` | ✓ | ✓ | ✓ |
| POST | `/api/integrations/localai/invoke` | ✓ | ✓ | ✓ |

### Dispatch & Triggers

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| GET | `/api/dispatch/ledger` | ✓ | ✓ | ✓ |
| GET | `/api/dispatch/records/:id` | ✓ | ✓ | ✓ |
| PATCH | `/api/dispatch/records/:id` | ✓ | ✓ | ✓ |
| GET | `/api/triggers/status` | ✓ | ✓ | ✓ |

### MQTT Bridge

| Method | Path | CPP | LSP | Scala |
|--------|------|-----|-----|-------|
| GET | `/api/mqtt/status` | ✓ | ✓ | ✓ |
| GET | `/api/mqtt/mappings` | ✓ | ✓ | ✓ |
| PUT | `/api/mqtt/mappings` | ✓ | ✓ | ✓ |
| POST | `/api/mqtt/enable` | ✓ | ✓ | ✓ |
| POST | `/api/mqtt/disable` | ✓ | ✓ | ✓ |

### Streaming

| Protocol | Path | CPP | LSP | Scala |
|----------|------|-----|-----|-------|
| SSE | `/api/events` | ✓ | ✓ | ✓ |
| WebSocket | `/ws` | ✓ | ✓ | ✓ |

---

## Gap Register

### Resolved gaps (v1.1.0)

| Runtime | Route | Resolution |
|---------|-------|------------|
| LSP RE | 8 routes (vectors/search, vectors, vectors/:id×2, sequences×4) | Promoted from dead `reality-routes` block into active route table |
| Scala RE | `GET /` | Added bare root handler outside `pathPrefix("api")` via outer `concat` |
| Scala PE | `GET /` | Confirmed present at `pathEndOrSingleSlash` outside any prefix |
| All | HealthKit/CareKit status+ingest semantic shape | Unified (see Semantic Contracts section below) |

### Open gaps

None. All routes listed in this spec are implemented by all three runtimes.

---

## Response Shape Conventions

All runtimes must conform to these envelope shapes. Deviations are bugs in the runtime, not workarounds to implement in the Manager.

### Success envelope
```json
{ "success": true, "<resource>": { ... } }
```

### Error envelope
```json
{ "error": "<message>" }
```
HTTP status: 400 for bad input, 404 for not found, 500 for runtime error.

### Health response
```json
{ "status": "healthy", "timestamp": 1748000000000, "version": "x.y.z" }
```

### Streaming events (SSE and WebSocket)

Both SSE (`/api/engine/stream`, `/api/events`) and WebSocket (`/ws`) deliver newline-delimited JSON event objects. Each event has a `type` field:

**RE stream** (`/api/engine/stream`):
- `{ "type": "step-result", "step": { ... } }` — emitted after every `POST /api/perceive`

**PE stream** (`/api/events` and `/ws`):
- `{ "type": "state-update", ... }`
- `{ "type": "push-result", ... }`
- `{ "type": "agent.completion.received", ... }`
- `{ "type": "carekit.ingest", ... }`
- `{ "type": "mqtt-ingest", ... }`
- `{ "type": "dispatch-updated", ... }`

SSE framing: `data: <json>\n\n` with `: keepalive\n\n` every 15 s.  
WebSocket framing: RFC 6455 text frames; ping frames sent every 15 s on idle.

---

## Acceptance Smoke Test

A conformance script must make one request to each route listed in this spec against a running runtime instance and verify:
- HTTP status is not 404 (route exists)
- HTTP status is not 500 (handler is wired)
- Response body is valid JSON

Script location: `scripts/smoke-test.sh` (accepts `--target <url>` for RE and `--pe-target <url>` for PE).

---

## Semantic Contracts

Route parity (a route exists) is necessary but not sufficient. The following contracts specify the exact JSON fields each endpoint must emit and accept. Deviations are bugs in the runtime.

### HealthKit Integration

#### `GET /api/integrations/healthkit/status`

All runtimes must return:

```json
{
  "bridgeId":              "healthkit-ios-bridge",
  "enabled":               true,
  "tokenConfigured":       false,
  "nativeAppRequired":     true,
  "nativeWorkOutsideRepo": true,
  "registryKey":           "healthkit:<typeIdentifier>",
  "statusEndpoint":        "/api/integrations/healthkit/status",
  "ingestEndpoint":        "/api/integrations/healthkit/ingest",
  "contract": {
    "transport":    "https",
    "singleSample": ["type", "value", "sourceName"],
    "batchSamples": ["bridgeId", "samples[]"],
    "auth":         "none"
  }
}
```

`tokenConfigured` is `true` when `HEALTHKIT_BRIDGE_TOKEN` is set; `auth` becomes `"bridgeToken"` in that case.  
Field `enabled` reflects `HEALTHKIT_ENABLED` env (Scala) or `true` always (CPP/LSP — routes are always active).

**Removed fields (no longer emitted):** `tokenRequired`, `configured`, `bridgeEndpoint`.

#### `POST /api/integrations/healthkit/ingest`

**Request — single sample (flat body):**
```json
{ "type": "HKQuantityTypeIdentifierHeartRate", "value": 72.0, "sourceName": "Apple Watch" }
```

**Request — batch:**
```json
{ "bridgeId": "healthkit-ios-bridge", "bridgeToken": "<token>", "samples": [ { "type": "...", "value": 72.0 } ] }
```

**Token auth rules (all runtimes):**
- If `HEALTHKIT_BRIDGE_TOKEN` is unset: ingest is accepted with no auth check (no-token / dev mode).
- If set: body must contain `bridgeToken` (primary) or `token` (secondary alias). Bearer `Authorization` header is **not** accepted.
- Missing / wrong token → `401 Unauthorized`.

**Mapping lookup order (two-level registry):**
1. Explicit `sourceMappingId` or `mappingId` field in the sample, if present.
2. `healthkit:<type>:<sourceName>` if `sourceName` is non-empty.
3. `healthkit:<type>` (generic fallback).

**Response:**
```json
{
  "success":  true,
  "bridgeId": "healthkit-ios-bridge",
  "resolved": [ { "resolved": true, "sensorId": "...", "type": "...", "sourceMappingId": "...", "values": [...], "ttlMs": 3600000 } ],
  "unmapped": []
}
```

HTTP status: `200` (all resolved) · `207` (mixed) · `400` (all unmapped).

**Unmapped entry shape:**
```json
{ "unmapped": true, "type": "...", "sourceName": "...", "reason": "no registry mapping (declare healthkit:<type>[:<sourceName>])" }
```

---

### CareKit Integration

#### `GET /api/integrations/carekit/status`

```json
{
  "bridgeId":               "carekit-ios-bridge",
  "enabled":                true,
  "defaultSourceMappingId": "carekit-activity",
  "tokenConfigured":        false,
  "nativeAppRequired":      true,
  "nativeWorkOutsideRepo":  true,
  "registryKey":            "carekit:<sampleType>",
  "statusEndpoint":         "/api/integrations/carekit/status",
  "ingestEndpoint":         "/api/integrations/carekit/ingest",
  "contract": {
    "transport":    "https",
    "singleSample": ["bridgeId", "sampleType", "sourceMappingId", "values"],
    "batchSamples": ["bridgeId", "samples[]"],
    "auth":         "external-transport"
  }
}
```

`auth` becomes `"bridgeToken"` when `CAREKIT_BRIDGE_TOKEN` is set.

**Removed fields:** `tokenRequired`, `configured`, `bridgeEndpoint`.

#### `POST /api/integrations/carekit/ingest`

Same token auth rules as HealthKit. Same no-token / dev mode behavior.

Top-level body fields are merged into each batch sample (sample keys win); `samples`, `bridgeToken`, `token` are stripped from the merge.

**Response:**
```json
{
  "success":  true,
  "bridgeId": "carekit-ios-bridge",
  "results": [ { "success": true, "sampleType": "...", "sourceMappingId": "...", "sensorId": "...", "taskId": null, "carePlanId": null } ]
}
```

HTTP status: `200` (all ok) · `207` (partial failures).

---

## Out of Scope

The following routes appeared in the locked historical prototype surface
that has been replaced by Scala, but are not part of the canonical surface and
must not be implemented in CPP, LSP, or Scala:

- `GET /api/mqtt/example`
- `GET /api/integrations/healthkit/example`
- `GET /api/integrations/carekit/example`
- `POST /api/triggers/replay/:dispatchId`
- `GET /api/logs/ingest` (Loki-specific, Manager visualizer backend only)
- `GET /api/viz/*` (Manager visualizer backend only)

The Manager visualizer backend exposes `/api/pe/mqtt/*` proxy routes that
forward to the active Perception Engine (`GET /api/pe/mqtt/status`,
`GET /api/pe/mqtt/mappings`, `PUT /api/pe/mqtt/mappings`,
`POST /api/pe/mqtt/enable`, `POST /api/pe/mqtt/disable`). These are
Manager-internal forwarding routes and are not part of the runtime contract;
CPP, LSP, and Scala must not implement them.

```
