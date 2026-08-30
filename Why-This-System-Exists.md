# Why This System Exists

The purpose of the deployable RealityEngine system, composed from its own documentation.

This page is orientation, not contract. Where it paraphrases, the source document
governs. Companion page: [System Document Index](System-Document-Index).

> Because the things that decide how a life goes are scattered across systems that share
> no representation, no vocabulary, and no account of their own reasoning — and someone
> has to hold them in one place without taking them away from the person they belong to.

---

## 1. The condition being answered

A watch knows a heart rate. A pharmacy knows a refill date. A clinic knows a diagnosis.
A thermostat knows a room temperature. A transit app knows whether the appointment is
reachable. Each of these is a fact about the same person on the same afternoon, and none
of them can be put next to another without someone writing a bespoke integration between
two vendors who never intended to meet.

The usual repair is to move all of it into somebody's cloud and let that party do the
reasoning. That solves the representation problem by taking ownership of the data, and it
solves the reasoning problem by making the reasoning unauditable. Both are the wrong
price.

This system exists to solve the same problem the other way around: by fixing the
**representation** rather than the **custody**, and by making the reasoning a thing you
can read off a page rather than a thing you have to trust.

---

## 2. The single idea underneath

There is exactly one shared structure: a dense numeric vector called the **perceptual
space**. Every source of information — a sensor, a provider feed, a simulation, a model,
an agent — is allocated a region of it, written as `{offset, length}`. Every unit of
computation reads a region and writes a region.

That is the whole interface. There is no message format between components, no event
schema to negotiate, no adapter per pair. Two things are connected when one's output
region overlaps another's input region — connection is a fact about addresses, not about
code.

```text
Positions: 0      4      8     12                  768+
           |------|------|------|--------------------|
Machine A: input         output
Machine B:        input         output
Machine C:               input          output
```

A writes where B reads; B writes where C reads. Nobody called anybody. The Perception
Engine preserves output regions no source overwrites, so C sees A's result on the next
push.

The dimension is not fixed. `VECTOR_DIMENSION` is a compatibility floor, and the live
dimension is whatever the loaded machines and sources actually require —
`max(floor, max(offset + length))`. The space grows to fit what the system has been
taught, and no further.

See: `PERCEPTUAL_SPACE_ARCHITECTURE.md`,
`RealityEngine_Machines/docs/REALITY_PERCEPTION_OPERATIONS.md`.

---

## 3. Seven commitments and what each one buys

None of the following is a preference. Each is a constraint the system pays for
somewhere, and each exists to make a specific failure impossible.

### 3.1 A unit of thought is an automaton, not a model
*Constrains: computation.*

A **machine** is a deterministic finite automaton over quantized perceptual vectors. Its
state is the activation pattern across every recognizer it contains. Given that state and
an input, the next state is single-valued and total — there is no branching, and the set
of inputs that drive it to emit is a regular language.

**So that** every assertion the system makes can be traced to an exact comparator on an
exact address at an exact cycle. Not "the model weighted it highly." A path through a
graph you can print.

### 3.2 Simple does not mean weak
*Constrains: expressive power.*

A NAND gate is built out of critical event sequences and its truth table reproduced
exactly. NAND is universal, so the construction settles the question of what the
primitive can express. An RS flip-flop shows the same machinery holding state across
cycles.

**So that** "we chose an auditable primitive" never has to mean "we chose a primitive
that cannot do the job."

### 3.3 The engine is deterministic; the world is quarantined
*Constrains: where uncertainty may live.*

The **Reality Engine** owns machines and produces a deterministic step result. The
**Perception Engine** owns everything unreliable — sensors, providers, models, agents,
networks. External systems can never resume an RE workflow. They may only contribute new
perceptual facts.

> External systems never resume Reality Engine workflows directly; they contribute new
> perceptual facts through PE sensor sources.
> — `RealityEngine_CI/docs/INTEGRATION_ARCHITECTURE.md`, Design Rule

**So that** a language model can be attached to a health system without acquiring the
power to make it non-reproducible. The model proposes a fact. The machines decide what it
means.

### 3.4 Nothing slow is ever in the loop
*Constrains: timing.*

Dispatch is fire-and-record. The PE posts an envelope, returns `202 Accepted`, writes the
dispatch to a ledger, and moves on. The external session runs on its own clock and posts
its result back through a configured source mapping, where it becomes just another region
write.

**So that** a hung agent, a rate limit, or an offline provider degrades the system's
knowledge rather than stopping its heartbeat.

### 3.5 The specification is the artifact; the code is an instance
*Constrains: implementation.*

Three independent runtimes — Scala on Akka, native C++, Common Lisp on mailbox actors —
run the same corpus behind a surface specification whose copies must be byte-identical,
with CI enforcing the equality and requiring at least two engines registered before
conformance counts.

This has already been tested the hard way. The original TypeScript prototype,
the deprecated TypeScript prototype, is deprecated and no longer a deployment target — but it got the core
engine and perception behaviors close to right, and so it survives as the **behavioral
reference**. The implementation was retired; what it understood was not.

**So that** the thing being preserved is a model of how to reason about a situation, not
a codebase. Runtimes are replaceable — one already has been. The contract is not.

### 3.6 Skills are data, admitted through a gate
*Constrains: how knowledge enters.*

The corpus is the knowledge: machines described as JSON, each declaring its sequences, its
perceptual mapping, its governance, its tags, its domain. A domain manifest is
authoritative — if a declared machine count drifts from the files on disk, validation
fails. New domains face a stricter gate.

**So that** teaching the system something new is authoring a document that gets
validated, not shipping a release. Health, microgrids, data centers, transportation and
legal services are the same shape of problem.

### 3.7 Autonomy is computed and capped, never claimed
*Constrains: authority.*

Agent behavior is *derived* from machine declarations without editing a single machine
file. Autonomy resolves as the domain default, capped by the machine class, then capped
again by state: positive outcomes only observe, life-safety domains never reach automated
action, and a red-flag output at supervised level is blocked from acting and routed to
governance.

**So that** the limit of what software may do on someone's behalf is a structural
property of the domain and the situation — decided in advance, in writing, by the corpus
rather than by the agent.

---

## 4. One complete circuit

The steps below are a real path, not an illustration — it is the shape of the
patient-wellness round trip that runs as an end-to-end test
(`localAIStack/docs/PATIENT_WELLNESS_E2E.md`). Order matters here, which is why these are
numbered and nothing else is.

1. **Capture.** A watch or phone records a sample. The HealthKit bridge — the only
   component in the entire system that links Apple's framework — holds read-only
   authorization and uses anchored queries so nothing is ever replayed.
2. **Normalize.** The bridge posts already-authorized, normalized samples to the PE's
   ingest endpoint. The engines stay pure HTTP services with no vendor SDK inside them.
3. **Place.** The PE writes those values into the region its source owns, overwriting
   nothing else, and carries forward the regions the last cycle's machines wrote.
4. **Snapshot.** The assembled vector goes to the RE. Every machine reads its input slice
   from the same pre-step vector — so no machine sees a neighbor's half-finished work.
5. **Recognize.** Each machine advances its automaton. Comparators are checked element by
   element and ANDed; an arbiter decides whether matched outputs are actually asserted.
6. **Merge.** Outputs are written back into their regions in a deterministic order. One
   transition per perceive — the invariant that keeps a cycle explainable.
7. **Dispatch.** The PE scans the merge batch for governance-resolved triggers, records a
   versioned envelope, and fires it at whatever is bound. It does not wait.
8. **Return.** Whenever that work finishes, its result comes back as a completion against
   a configured source mapping — landing in a reserved band above every address the
   corpus itself uses.
9. **Close.** A downstream machine whose input region overlaps that band reads the
   completion on the next push and treats it as one more perceptual fact. Ordinary machine
   interconnection decides what it means. Nothing special happened.

Step 3's design rule is the load-bearing one. It is why an AI can be woven all the way
through this system without the system becoming an AI system in the sense that should
worry anybody.

---

## 5. Whose data this is

At the human end sits a personal health record the individual owns outright: a Solid pod
on their own machine, health information modelled as linked data and validated against
schemas before anything is written, with eleven domains mapped onto HL7/FHIR resource
concepts so the record can interoperate without being surrendered.

> Identifiable personal health information belongs under the control of the authenticated
> Pod owner. External release is anonymized-only, authenticated, explicitly owner-approved,
> and purpose-bound.
> — OpenCommons Health PIM, `docs/EXECUTIVE_OVERVIEW.md`

The governing principle is one sentence and it is enforced structurally rather than
promised. Anonymized release strips direct identifiers, exact dates, record URLs, member
and provider identifiers, document source references, and free text. Health checks verify
authenticated pod access rather than process uptime, because a server that is up but
cannot reach the owner's data is not healthy in any sense the owner cares about.

The current MVP deliberately does not leave the machine at all. Everything — the pod, the
engines, the vector store, the models, the agent gateway — runs on one personally
controlled computer. That is a scope decision written down as a contract, not an
unfinished deployment.

---

## 6. What it declines to be

- **Not a certified EHR.** It is standards-aligned, exposing a FHIR-shaped capability
  surface and mapping its domains to FHIR concepts. It does not claim the local pod is a
  certified FHIR server.
- **Not clinical decision support.** The wellness scoring exists to answer "where should I
  look first?" It is stated to be an orientation heuristic, never a diagnosis, and never
  to be presented as a clinical assessment.
- **Not a cloud service.** Ollama runs natively on the host; Qdrant, Redis and the
  orchestration API run locally; the pod is a local volume. There is no remote tier to opt
  out of.
- **Not a wrapper around a language model.** The model contributes facts into an address
  it was assigned. It never holds the pen on a transition.
- **Not the owner of anyone's record.** A healthcare organization can connect through
  standards-based workflows without becoming the owner of the local data. That is the
  entire point of the arrangement.

---

## 7. The answer

**This system exists so that the circumstances of a life can be held in one representation
and reasoned about deterministically, by a person who still owns them.**

Every design decision follows from that and costs something to keep. A shared address
space, so connection is a fact rather than an integration. Automata instead of models, so
every assertion has a path you can print. A hard wall between the deterministic engine and
the unreliable world, so intelligence can be added without reproducibility being spent.
Three runtimes on one byte-identical contract, so the model outlives its code. Knowledge
as validated documents, so a new domain is authored rather than released. Autonomy
computed and capped by the corpus, so no automation decides for itself how much it is
allowed to do. And a pod on the owner's own machine, so none of the above is bought by
taking the record away.

The health record is the first case, not the purpose. Data centers, microgrids,
transportation fleets, built space, legal services and community services are already in
the corpus, described in the same primitive. What is being built is not a health app that
happens to be general. It is a general instrument whose first serious patient is a person.

---

## Provenance

Every claim above traces to a document in the indexed set, with one marked exception.

| Source | Supports |
| --- | --- |
| `RealityEngine_CPP/MACHINE_CONCEPT.md` | DFA structure, activation patterns, comparators, regular-language equivalence, arbiters |
| `RealityEngine_CI/PERCEPTUAL_SPACE_ARCHITECTURE.md` | Shared vector, regions, snapshot/process/merge/persist, dimension rule, storage boundary |
| `RealityEngine_Machines/docs/REALITY_PERCEPTION_OPERATIONS.md` | RE/PE division of responsibility, corpus contract, startup and processing order |
| `RealityEngine_CI/docs/INTEGRATION_ARCHITECTURE.md` | The design rule, asynchronous dispatch flow, integration registry kinds |
| `RealityEngine_CI/NAND-GATE-PROOF.md`, `RS_FLIP_FLOP.md` | Computational universality; state held across cycles |
| `RealityEngine_CI/ARCHITECTURE.md`, `INTEGRATED_SPECIFICATION.md` | Service map, data flow, repository roles, contract stack, deployment gates |
| `RealityEngine_Scala/README.md`, `RealityEngine_LSP/README.md` | Black-box equivalence across runtimes; the actor mental model in two languages |
| `RealityEngine_Machines/README.md` | Corpus as skills, domain manifest authority, validation and strict domain gate |
| [Home](Home) | Corpus figures: 1006 machines, 11 domains, 4109 positions, 1361 interconnections |
| `localOpenClawStack/machine-behaviors/README.md`, `DOMAIN_HEALTH_PERSONAL.md` | Derived agent bindings, autonomy resolution and caps, governance routing, reserved band |
| `localOpenClawStack/README.md` | ACP dispatch, 202 fire-and-record, completion callback |
| `localAIStack/README.md`, `HEALTH_INTEGRATION_ROADMAP.md` | Local-only model and vector infrastructure; annotated address-space allocation |
| `localAIStack/docs/PATIENT_WELLNESS_E2E.md` | The complete round trip used as the § 4 trace |
| `localHealthkitBridge/README.md` | Sole HealthKit linkage, read-only authorization, anchored queries, ingest path |
| OpenCommons Health PIM `docs/EXECUTIVE_OVERVIEW.md` | Governance principle, privacy posture, standards alignment, localhost MVP boundary |
| OpenCommons Health PIM `docs/WELLNESS_LANDING_SCORING.md` | Explicit non-clinical framing of the wellness heuristics |
| OpenCommons Health PIM `README.md` | Eleven domains, ShEx validation, coding systems, co-start with the RealityEngine suite |

**Not from the documents.** The status of the deprecated TypeScript prototype in § 3.5 — deprecated
prototype, retained as the behavioral reference for core RE/PE semantics — was supplied
directly by the system's author. The Scala and LSP READMEs previously read "(TypeScript,
default)", which said the opposite; they have been corrected to match.
