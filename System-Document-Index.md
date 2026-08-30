# System Document Index

A map of the design, architecture, contract, and introductory documents across the
ten repositories that make up the deployable system and its health-facing edge.

This page is navigation, not authority. It classifies and points; it never restates
what a canonical file owns. For which file owns which decision, see
[Deployable System Documentation](Deployable-System-Documentation). For the
category definitions used below, see [Documentation Taxonomy](Documentation-Taxonomy).

Companion page: [Why This System Exists](Why-This-System-Exists).

## Corpus at a glance

| Metric | Value |
| --- | ---: |
| Machines | 1006 |
| Active domains | 11 |
| Used perceptual positions | 4109 |
| Machine-level interconnections | 1361 |
| Cross-domain interconnections | 135 |
| Runtimes | 3 (Scala, C++, Common Lisp) |

Figures as published in [Home](Home); regenerate before citing in a release.

## Tags used on this page

| Tag | Meaning |
| --- | --- |
| **Intro** | Tutorial or orientation; safe as a first read |
| **Arch** | Design and architecture |
| **Contract** | Normative and CI-enforced; edits oblige updating every consumer |
| **Guide** | Operator procedure |
| **Ref** | Generated corpus reference, roadmap, or supporting material |

---

## Start here

Eleven documents, in order, take a new reader from "what is this thing" to a running
stack. Nothing else in this index is a prerequisite for any of them.

| # | Document | Why this one, here |
| ---: | --- | --- |
| 1 | [`RealityEngine_CPP/MACHINE_CONCEPT.md`](https://github.com/jateeter/RealityEngine_CPP/blob/main/MACHINE_CONCEPT.md) | The one idea the whole system rests on: a machine is a DFA reading a window of a shared perceptual space. |
| 2 | [`RealityEngine_CI/PERCEPTUAL_SPACE_ARCHITECTURE.md`](https://github.com/jateeter/RealityEngine_CI/blob/main/PERCEPTUAL_SPACE_ARCHITECTURE.md) | The shared address space — regions, snapshot/process/merge, where the dimension comes from. |
| 3 | [`RealityEngine_CI/NAND-GATE-PROOF.md`](https://github.com/jateeter/RealityEngine_CI/blob/main/NAND-GATE-PROOF.md) | Why the model is not a toy: NAND from critical event sequences, therefore any digital computation. |
| 4 | [`RealityEngine_CI/RS_FLIP_FLOP.md`](https://github.com/jateeter/RealityEngine_CI/blob/main/RS_FLIP_FLOP.md) | The same machinery holding state across cycles. |
| 5 | [`RealityEngine_CI/ARCHITECTURE.md`](https://github.com/jateeter/RealityEngine_CI/blob/main/ARCHITECTURE.md) | The running system as a picture: services, ports, PE→RE data flow. |
| 6 | [`RealityEngine_Machines/docs/REALITY_PERCEPTION_OPERATIONS.md`](https://github.com/jateeter/RealityEngine_Machines/blob/main/docs/REALITY_PERCEPTION_OPERATIONS.md) | How RE and PE divide the work as one operating model. |
| 7 | [`RealityEngine_CI/QUICKSTART.md`](https://github.com/jateeter/RealityEngine_CI/blob/main/QUICKSTART.md) | Certificates, then `./startUniverse.sh`. |
| 8 | [`RealityEngine_CI/VISUALIZER_USER_GUIDE.md`](https://github.com/jateeter/RealityEngine_CI/blob/main/VISUALIZER_USER_GUIDE.md) | Driving the Manager UI; watching vectors move. |
| 9 | [`RealityEngine_CI/docs/INTEGRATION_ARCHITECTURE.md`](https://github.com/jateeter/RealityEngine_CI/blob/main/docs/INTEGRATION_ARCHITECTURE.md) | How anything external attaches without making the engine non-deterministic. |
| 10 | [`localOpenClawStack/machine-behaviors/README.md`](https://github.com/jateeter/localOpenClawStack/blob/main/machine-behaviors/README.md) | Agent behavior derived from a machine definition, with no change to machine or loader. |
| 11 | [`OpenCommons-Health.../docs/EXECUTIVE_OVERVIEW.md`](https://github.com/jateeter/OpenCommons-Health---Personal-Information-Management/blob/main/docs/EXECUTIVE_OVERVIEW.md) | The human end: whose data this is, and under what governance rule. |

---

## RealityEngine_CI — deployment orchestrator, documentation authority

Owns the executable deployment contract and this wiki. When two documents disagree
about a port, an environment name, or a gate, this repository wins.

### Design and architecture

| Document | Purpose | Tag |
| --- | --- | --- |
| `ARCHITECTURE.md` | System map, runtime service table, PE→RE sequence, vector model, startup contract | Arch |
| `PERCEPTUAL_SPACE_ARCHITECTURE.md` | Dynamically sized shared vector; snapshot/process/merge/persist; operational-vs-semantic boundary | Arch |
| `docs/INTEGRATION_ARCHITECTURE.md` | Provider-neutral integration. RE stays deterministic; PE owns dispatch. Kinds: mqtt, localai, openai, ollama, acp | Arch |
| `ARBITER_ARCHITECTURE.md` | Whether matched outputs are asserted — PASSTHROUGH, AND, OR | Arch |
| `NAND-GATE-PROOF.md` | Computational universality via NAND as critical event sequences | Arch |
| `MACHINE_INTERCONNECTION_MAP.md` | Where output regions overlap input regions — the system's actual wiring | Arch |
| `MULTI-ENGINE-ROADMAP.md` | Simultaneous runtimes on one host with a discovery registry | Arch |

### Contracts

| Document | Owns | Tag |
| --- | --- | --- |
| `INTEGRATED_SPECIFICATION.md` | Repository roles, contract stack, port bands, environment names, audit findings, deployment gates | Contract |
| `DEPLOYMENT_CONTRACT.md` | Service ownership, port ranges, runtime pairs, Docker endpoints, normative rules | Contract |
| `VERSION-COMPAT.md` | Cross-repo version compatibility matrix | Contract |
| `docs/MACHINE_JSON_FORMAT.md` | Normative machine JSON schema | Contract |
| `docs/MACHINE_JSON_API.md` | Machine JSON CRUD API contract | Contract |
| `docs/SINGLE_TRANSITION_ASSUMPTION.md` | The single-transition-per-perceive invariant | Contract |
| `docs/TAG_REGISTRY.md` | Normative tag namespace for the corpus | Contract |
| [Deployable System Documentation](Deployable-System-Documentation) | The authority model; gate status | Contract |
| [Documentation Taxonomy](Documentation-Taxonomy) | Six categories and their maintainers | Contract |
| [Contract Snapshot](Contract-Snapshot) | Hash-stamped freeze of port and environment contracts | Contract |
| [Machine Tagging](Machine-Tagging) · `docs/MACHINE_TAGGING.md` | Managed metadata tag structure | Contract |

### Introductions and operator guides

| Document | Purpose | Tag |
| --- | --- | --- |
| `README.md` | Entry point; names the authoritative specifications | Intro |
| `QUICKSTART.md` | Prerequisites, dev TLS certs, `./startUniverse.sh`, service URLs | Intro |
| [Home](Home) | Wiki front door with live corpus counts | Intro |
| `docs/README.md` | Maintained documentation index for the core repo | Intro |
| `docs/ACRONYMS.md` | RE, PE, CES, STA. Read early; the docs assume them | Intro |
| `RS_FLIP_FLOP.md` · `docs/RS2_MACHINE.md` | Worked sequential-logic examples | Intro |
| `VISUALIZER_USER_GUIDE.md` | Manager UI workflow | Guide |
| `API_ENDPOINTS_GUIDE.md` | HTTP and WebSocket endpoint reference | Guide |
| `DOCKER_QUICKSTART.md` | Docker-mode startup and service commands | Guide |
| `E2E_TESTING.md` · [E2E Quick Reference](E2E_QUICK_REFERENCE) · `docs/REGRESSION_TEST_WORKFLOW.md` | Playwright e2e — canonical suites live here, not in _Machines | Guide |
| `LOGGING_QUICK_START.md` · `LOKI_GRAFANA_SETUP.md` | Log collection; Loki + Grafana | Guide |
| `docs/INTERCONNECTED_MACHINES_SETUP.md` | Checklist for adding a machine that consumes another's output | Guide |
| `docs/OPENCLAW_INTEGRATION.md` | Wiring the OpenClaw gateway to the PE | Guide |

### Generated corpus references and applied domains

| Document | Purpose | Tag |
| --- | --- | --- |
| [Example Machine Compendium](Example-Machine-Compendium) | Searchable index of domains, machines, triggers, agents, mappings | Ref |
| [Machine Interconnection Index](Machine-Interconnection-Index) | Output-to-input overlap index | Ref |
| `docs/EXAMPLE_DOMAIN_COMPENDIUM.md` · `docs/DOMAIN_PERCEPTUAL_SPACE_REMAP.md` | Corpus compendium; domain-block address allocation | Ref |
| [Life Balance Machines](Life-Balance-Machines) · `docs/LIFE_BALANCE_MACHINES.md` | 100 lifestyle-psychiatry machines | Ref |
| `DATA_CENTER_MONITORING.md` · `docs/DATA_CENTER_OPERATIONS_MACHINES.md` · `docs/DC_PERCEPTUAL_MAP.md` | Data-center domain as a worked non-health application | Ref |
| `ROBOTICS_ASSEMBLY_SYSTEM.md` | Robotics assembly in the same primitives | Ref |
| `docs/AGRICULTURE_INTERCONNECTIONS.md` · `BUILT_SPACE_WELL_MACHINES.md` · `COMMUNITY_SERVICES_EXPANSION_MACHINES.md` · `LEGAL_SERVICES_IP_MACHINES.md` · `LOGICAL_INFRASTRUCTURE_MACHINES.md` · `TRANSPORTATION_FLEET_MACHINES.md` | Per-domain machine catalogues | Ref |
| `ROADMAP.md` · `DEPLOYMENT_VALIDATION_ROADMAP.md` · `docs/INTEGRATION_ROADMAP.md` · `CHANGELOG.md` | Planning and milestone history | Ref |
| `docs/BIBLIOGRAPHY.md` | External and project references | Ref |

---

## RealityEngine_Machines — authoritative corpus, domain policy

"A collection of machines that represent the skills known to the RealityEngine."
Holds no workflows of its own by design: every contract here is cross-runtime and only
means something against running engines, so CI verifies it.

| Document | Purpose | Tag |
| --- | --- | --- |
| `docs/REALITY_PERCEPTION_OPERATIONS.md` | Combined RE/PE operating model: corpus contract, perceptual space, startup, processing, sources, dispatch, write-back. The best single description of how the system runs | Contract |
| `README.md` | Orientation plus the schema list — domain manifest, agent binding, autonomy policy, machine class, write-back, dispatch envelope | Intro |
| `docs/ARCHITECTURE_AUDIT.md` | Corpus audit findings, compliance state, agent-workflow roadmap | Contract |
| `docs/SEMANTIC_AUDIT_CONTRACT.md` | Semantic bus contract and what the audit enforces | Contract |
| `docs/PE_METRICS_CONTRACT.md` | Metrics shape the PE must expose | Contract |
| `docs/SEMANTIC_OWL_ROADMAP.md` | Direction for OWL/ontology alignment | Ref |
| `docs/ENERGY_RESILIENT_COMMUNITY_MICROGRID_MACHINE_FORMULATION.md` | A domain formulated end to end — the template for admitting a new one | Arch |
| `docs/*_INTERCONNECT_NARRATIVE.md` **(133 files)** | Generated prose walkthroughs per domain and offset range. Reference, not reading | Ref |
| `triggers/README.md` | Trigger contract for machines that dispatch to external agents | Contract |

---

## A note on the deprecated TypeScript prototype

the deprecated TypeScript prototype is the **first functional prototype and is deprecated**. It is not a
deployment target, not a corpus source, and nothing should be onboarded onto it.

It is retained for one reason, and it is a good one: it got the core Reality Engine and
Perception Engine behaviors close to right, so it remains the **behavioral reference**
for RE/PE semantics — the place to look when the question is what correct behavior *is*,
never when the question is which runtime to run.

The active reference implementation is **RealityEngine_Scala**, per
`INTEGRATED_SPECIFICATION.md`. `RealityEngine_CPP/README.md` already states this
correctly ("Locked historical reference"); the Scala and LSP READMEs previously said
"(TypeScript, default)", which read as the opposite and has been corrected.

---

## RealityEngine_CPP — native C++ runtime, canonical surface spec

Holds the canonical copies of the two documents every runtime must agree with, and is
the best-documented runtime, with a full parallel wiki.

| Document | Purpose | Tag |
| --- | --- | --- |
| `MACHINE_CONCEPT.md` | Foundational specification: DFA structure, activation patterns, comparators, regular-language equivalence, arbiters, perceptual mapping, cross-runtime field matrix | Arch |
| `SURFACE_SPEC.md` | Canonical RE/PE HTTP surface. Byte-identical copies required in Scala, LSP, Manager | Contract |
| `docs/ARCHITECTURE.md` · `wiki/Architecture.md` | Internal architecture of the native runtime | Arch |
| `docs/INTEGRATION_ARCHITECTURE.md` | Runtime-side integration, including the ACP/OpenClaw roadmap localOpenClawStack implements | Arch |
| `docs/VECTOR_MANAGEMENT.md` · `wiki/Vector-Management.md` | How the perceptual vector is allocated, grown, validated | Arch |
| `docs/API_EQUIVALENCE.md` | Black-box equivalence evidence | Contract |
| `wiki/Getting-Started.md` | Prerequisites, sibling checkout layout, build, test, run | Intro |
| `README.md` · `docs/OPERATIONS.md` · `docs/E2E_TESTING.md` | Build, run, operate, validate | Guide |
| `docs/LOCAL_AI_INTEGRATION.md` · `wiki/Shared-Qdrant.md` | Attaching localAIStack and shared Qdrant | Guide |
| `docs/HEALTHKIT_SPEZI_BRIDGE.md` | PE-side HealthKit ingest contract | Contract |
| `docs/MQTT_YUMA_DEMONSTRATION.md` | MQTT sensor ingest as a live demonstration | Guide |
| `docs/ACRONYMS.md` · `docs/BIBLIOGRAPHY.md` · `wiki/Documentation-Index.md` · `wiki/Home.md` · `wiki/Roadmap.md` · `wiki/OpenAPI.md` | Supporting reference set | Ref |

---

## RealityEngine_Scala — active reference implementation

Akka actors over the same corpus and contracts. The runtime the CI universe starts by
default and the one most integration docs assume.

| Document | Purpose | Tag |
| --- | --- | --- |
| `README.md` | Machine model in brief; class table mapping each concept to its Scala class; build/run defaults including the elastic vector dimension | Intro |
| `MACHINE_CONCEPT.md` | Machine specification (shared with CPP and LSP) | Arch |
| `SURFACE_SPEC.md` | Byte-identical copy of the canonical HTTP surface | Contract |
| `perception-engine/README.md` | Scala Perception Engine build and operation | Guide |
| `perception-engine/docs/HEALTHKIT_SPEZI_BRIDGE.md` | HealthKit ingest as implemented by the Scala PE | Contract |

---

## RealityEngine_LSP — Common Lisp runtime

Mailbox-driven Lisp actors mirroring the Akka mental model — `tell`, `ask`,
supervision — proving the contracts are genuinely implementation-independent.

| Document | Purpose | Tag |
| --- | --- | --- |
| `README.md` | The actor model in Lisp, Quicklisp bootstrap, dependencies, run instructions | Intro |
| `MACHINE_CONCEPT.md` · `SURFACE_SPEC.md` | Shared machine specification; canonical surface copy | Contract |
| `docs/API_EQUIVALENCE.md` | Route-by-route equivalence evidence | Contract |
| `docs/CONFIGURATION_EQUIVALENCE.md` | Environment-name and configuration parity | Contract |
| `docs/CONTEXT_EQUIVALENCE.md` | Parity of runtime context and state semantics | Contract |
| `docs/INTEGRATION_ARCHITECTURE.md` · `docs/HEALTHKIT_SPEZI_BRIDGE.md` | Integration model; HealthKit ingest as implemented here | Arch |

---

## RealityEngine_Manager — visualizer, operator control, runtime switching

The system's eyes. Must prefer `RE_REGISTRY_URL` when present so an operator can switch
between running runtimes without a restart.

| Document | Purpose | Tag |
| --- | --- | --- |
| `README.md` | Role statement; pointers to the contracts it obeys rather than restates | Intro |
| `SURFACE_SPEC.md` | Byte-identical surface copy — held to the same contract as a runtime | Contract |
| `visualizer/frontend/TOOLTIP_FEATURES.md` · `TEST_README.md` | UI affordances; frontend test setup | Guide |
| `RealityEngine_CI/VISUALIZER_USER_GUIDE.md` | The user-facing guide for this repo's UI lives in CI | Guide |

---

## localAIStack — local model and retrieval infrastructure

RAG/LangGraph orchestration, Qdrant shared with the engines, Redis checkpointing,
Ollama on the host with Metal acceleration, Loki + Grafana. Nothing leaves the machine.

| Document | Purpose | Tag |
| --- | --- | --- |
| `README.md` | Service URLs, quick start, LogQL examples, Qdrant unification and the operational-vs-embedding vector boundary | Intro |
| `HEALTH_INTEGRATION_ROADMAP.md` | PE/RE health integration audit plus the annotated perceptual-space layout showing which offsets carry which signal. The clearest concrete picture of address allocation anywhere | Arch |
| `docs/PATIENT_WELLNESS_E2E.md` | A full round trip: PE source → machine alert → AI classification → write-back into the coach machine's input region | Arch |

---

## localOpenClawStack — agent gateway, derived machine behaviors

Where a machine's declared outputs become agent actions. Deliberately read-only against
the corpus: bindings are derived into sidecars, never written back into machine JSON.

| Document | Purpose | Tag |
| --- | --- | --- |
| `machine-behaviors/README.md` | The derivation: which machine fields drive agent selection, how autonomy is resolved and capped, why RED outputs route to governance instead of acting | Arch |
| `README.md` | Stack quick start plus ACP dispatch — PE returns 202 immediately and never blocks a cycle | Intro |
| `machine-behaviors/DOMAIN_HEALTH_PERSONAL.md` | The prototype scaled to a whole domain: corpus-wide band reservation, global region allocation | Arch |
| `machine-behaviors/RESPONSE_MAPPING.md` | How an agent completion maps back to a region and length | Contract |
| `machine-behaviors/OC_AGENT_TEMPLATE.md` | Template contract for a derived agent | Contract |
| `machine-behaviors/CORPUS_COVERAGE.md` · `agents/INDEX.md` | Coverage report; generated agent index | Ref |
| `machine-behaviors/pe-integration/PE_BRIDGES.md` | Bridge configuration between gateway and PE | Guide |
| `openclaw/workspace/{IDENTITY,SOUL,BOOTSTRAP,AGENTS,TOOLS,USER,HEARTBEAT}.md` | Gateway runtime workspace configuration | Ref |

---

## localHealthkitBridge — Apple HealthKit to Perception Engine

The only component that links `HealthKit.framework`. It exists so the engines can stay
pure HTTP services with no Apple SDK dependency.

| Document | Purpose | Tag |
| --- | --- | --- |
| `README.md` | Architecture from watch to vector; capabilities and privacy strings; read-only authorization; anchored observers that avoid replay; the ingest path | Intro |
| `docs/INGEST_CONTRACT.md` | Normative ingest payload contract | Contract |
| `docs/MOBILE_SOLID_PHASE0_COMPATIBILITY.md` | Compatibility between the mobile bridge and Solid pod storage | Arch |
| `ROADMAP.md` | Planned expansion, including the CareKit bridge localAIStack's roadmap awaits | Ref |

---

## OpenCommons Health — Personal Information Management

The human-facing end. Eleven health domains, each RDF-modelled, ShEx-validated,
FHIR-aligned, stored in a pod the patient owns. *The directory name on disk ends in
`-Management`.*

### Design, architecture, governance

| Document | Purpose | Tag |
| --- | --- | --- |
| `docs/EXECUTIVE_OVERVIEW.md` | Document of record: purpose, governance principle, stakeholders, 11 domains and FHIR alignment, privacy posture, deployment model | Arch |
| `docs/HL7_FHIR_ALIGNMENT.md` | FHIR reference model, domain-to-resource mapping, PHI schema, owner-approved anonymized release contract | Contract |
| `docs/TERMINOLOGY_AND_TRANSPORT_SECURITY.md` | Terminology coding contract (SNOMED CT, LOINC, RxNorm, RxTerms, MED-RT, CVX); encrypted-in-motion posture | Contract |
| `docs/LOCALHOST_MVP_SCOPE.md` | The deliberate localhost-only boundary of the MVP | Contract |
| `docs/WELLNESS_LANDING_SCORING.md` | Wellness spider graph and scoring — explicitly orientation heuristics, explicitly not clinical decision support | Arch |
| `docs/NINE_WELLNESS_PILLAR_SEEDS.md` | Seed data behind the wellness pillars | Ref |

### Introductions and operator guides

| Document | Purpose | Tag |
| --- | --- | --- |
| `README.md` | Architecture sketch, health data catalogue per domain, container quickstart, how it co-starts the RealityEngine suite | Intro |
| `docs/PATIENT_GUIDE_OPENCOMMONS_HEALTH_PIM.md` | Screenshot walkthrough written for the patient. The most accessible document in the set | Intro |
| `docs/END_USER_EPIC_WORKFLOWS.md` | Patient-facing Epic/MyChart and Annual Medicare Wellness Evaluation workflow | Intro |
| `docs/OPERATIONAL_STACK_DEPLOYMENT.md` | Current local stack and the target Epic-enabled deployment | Guide |
| `docs/POD_MANAGEMENT_UX_FINAL_UPDATE.md` · `docs/PRE_MVP_VISUAL_REVIEW_STARTUP.md` | Pod management UX; visual review startup | Guide |
| `docs/LOCALHOST_MVP_DEPLOYMENT_ISSUES.md` | Known deployment issues on the localhost path | Guide |

### Roadmap and evidence

| Document | Purpose | Tag |
| --- | --- | --- |
| `docs/EPIC_INTEGRATION_ROADMAP.md` | SMART on FHIR, Epic data stream, workflow, document, messaging, issue management | Ref |
| `docs/EPIC_PERSONAL_DATA_CONFIGURATION.md` · `docs/MVP_11_DOMAIN_UI_ROADMAP.md` | Epic data configuration; per-domain UI roadmap | Ref |
| `docs/MVP_RELEASE_EVIDENCE_2026-07-14.md` · `docs/EPIC_MVP_IMPLEMENTATION_LOG_2026-07-13.md` | Dated release evidence and implementation log | Ref |

---

## Wiki-native pages

These exist only on this wiki — they were authored through the wiki UI and have no
source file in any repository. They are working notes and analyses rather than
maintained contracts: useful, sometimes dated, and not governed by the taxonomy.
Check them against the canonical documents before relying on a detail.

| Page | What it is | Tag |
| --- | --- | --- |
| [Critical Event Sequence ‐ First Class Objects](Critical-Event-Sequence-‐-First-Class-Objects) | Impact review of dynamic perceptual-vector growth and the API-equivalence delta it opens between runtimes. The longest document on the wiki | Arch |
| [Examples Review](Examples-Review) | Metadata and content validation pass over the example machines, dated 2026-01-31 | Ref |
| [MQTT interactions with the Perceptual Engine](MQTT-interactions-with-the-Perceptual-Engine.) | Why MQTT hooks into the PE rather than the RE, and what that costs | Arch |
| [API Reference](API-Reference) | Operator-facing REST and WebSocket reference behind the TLS proxy. Overlaps `SURFACE_SPEC.md`, which governs | Guide |
| [Life‐Safety Machine Analysis and Support](Life‐Safety-Machine-Analysis-and-Support) | The classifier rule partitioning sequences as life-safety, and its consequences for autonomy caps | Arch |
| [Machine Examples](Machine-Examples) | Loading machine definitions via the Visualizer or API | Guide |
| [Core Concepts](Core-Concepts) | Short definition table for the vocabulary | Intro |
| [Prometheus Thread](Prometheus-Thread) | Phased metrics work with effort and unblocking dependencies | Ref |
| [test surfaces](test-surfaces) | The three test layers, their commands, and where each runs from | Guide |

## Coverage and confidence

Every non-generated Markdown document at repository root, `docs/`, and `wiki/` across the
ten repositories is represented, individually or grouped, plus the wiki-native pages that
have no repository source. Excluded: `claude.md` and `AGENTS.md` agent-instruction files,
test fixtures, and generated report data. The 133 `*_INTERCONNECT_NARRATIVE.md` files in
`RealityEngine_Machines` are listed as one entry.

One-line purposes for documents read in full are drawn from their own text. For the
remainder they are inferred from title, location, and the taxonomy's classification —
verify before citing one as normative.
