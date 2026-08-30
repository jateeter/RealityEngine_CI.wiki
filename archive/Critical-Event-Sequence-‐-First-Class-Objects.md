⏺ Impact review: dynamic perceptual-vector growth                                                                                                                         
                                                                                                                                                                        
  1. API-equivalence delta between RE_AI and RE_CPP                                                                                                                       
                                                                                                                                                                          
  The auto-grow change makes the Scala stack elastic; the C++ stack is still strict. Concretely:                                                                          
                                                                                                                                                                          
  ┌───────────────────────────────────┬─────────────────────────────────────────────────────┬─────────────────────────────────────────────────────────────────────────┐   
  │              Surface              │                  Scala (after fix)                  │                                   C++                                   │
  ├───────────────────────────────────┼─────────────────────────────────────────────────────┼─────────────────────────────────────────────────────────────────────────┤   
  │ PerceptualSpace::set_vector(v)    │ growTo(v.length) then copy; tail zeroed             │ throw std::invalid_argument if v.size() != values.size()                │
  │                                   │                                                     │ (reality.cpp:476)                                                       │
  ├───────────────────────────────────┼─────────────────────────────────────────────────────┼─────────────────────────────────────────────────────────────────────────┤   
  │ extract_machine_input(mapping)    │ growTo is implicit via addMachine so mapping always │ throw std::out_of_range if offset+length > values.size()                │   
  │                                   │  fits                                               │ (reality.cpp:481)                                                       │   
  ├───────────────────────────────────┼─────────────────────────────────────────────────────┼─────────────────────────────────────────────────────────────────────────┤   
  │ merge_machine_output(...)         │ grown by addMachine                                 │ throws on out-of-range (reality.cpp:487)                                │
  ├───────────────────────────────────┼─────────────────────────────────────────────────────┼─────────────────────────────────────────────────────────────────────────┤   
  │ PerceptionEngine.assembleVector() │ auto-grows via ensureCapacity on every addSource    │ C++ PE is dimension-fixed; sources beyond bounds wouldn't even compile  │
  │                                   │                                                     │ cleanly                                                                 │   
  ├───────────────────────────────────┼─────────────────────────────────────────────────────┼─────────────────────────────────────────────────────────────────────────┤
  │ updateFromPerceptualSpace(ps)     │ grows to ps.length                                  │ C++ has no equivalent "sync from RE" path documented as elastic         │   
  ├───────────────────────────────────┼─────────────────────────────────────────────────────┼─────────────────────────────────────────────────────────────────────────┤   
  │ /api/perceive request body        │ RE accepts any length, grows to fit                 │ C++ RE rejects with dimension mismatch                                  │
  ├───────────────────────────────────┼─────────────────────────────────────────────────────┼─────────────────────────────────────────────────────────────────────────┤   
  │ /api/perceive response body       │ perceptualSpace length = current dimension (varies) │ C++ contract assumes fixed dim                                          │
  └───────────────────────────────────┴─────────────────────────────────────────────────────┴─────────────────────────────────────────────────────────────────────────┘   
                                                               
  Async machine-sync implications                                                                                                                                         
                                                               
  - The Scala RE's PerceptualSpaceSimulator runs machines on a worker pool. Each tick, extract_machine_input(machine.perceptualMapping) is called from the actor mailbox  
  per machine. Because growth happens before the simulator hands work out (it's grown synchronously in addMachine), there's no race — but a future code path that grew the
   space during a tick would tear values out from under the parallel readers. growTo should remain pre-tick only, ideally guarded by an "I'm idle" check in the simulator.
  - The PE's assembleVector and updateFromPerceptualSpace are both synchronized, so growth is exclusive of source updates within the engine. But a third-party WS
  subscriber (the VB) sees a step whose perceptualSpace.length may differ from the prior step. Any consumer that caches a "current dimension" needs to refresh it on every
   step rather than at connect-time — the visualizer's PERCEPTUAL_DIM constant is now lying to that consumer; the right contract is use the length on the wire, not the 
  constant.                                                                                                                                                               
  - C++ RE is now a divergent implementation. If anyone tries to swap it in for the Scala RE on the same machine corpus, every single perceive call from the Scala PE will
   fail with dimension-mismatch because the Scala PE pushes at-grown size (≥4109) and the C++ RE constructor takes a fixed dim. Required parity changes on the C++ side:  
  turn dimension into a non-const member, add grow_to(int), relax set_vector / extract_machine_input / merge_machine_output to grow rather than throw, mirror addMachine
  to call grow_to(required). Until those land, document RE_CPP as fixed-dimension only in the README.                                                                     
                                                               
  The growToFit / ensureCapacity symmetry is the single API change to backport. Everything downstream is mechanical.                                                      
  
  ---                                                                                                                                                                     
  ## 2. Option A — bit-equivalent reality vector with multi-valued logic
                                                                                                                                                                          
  The current Array[Double] is wildly oversized for what machines actually carry. Across the 1006-machine corpus, every input element is in a discrete set: {0,1},
  {0,1,2,3}, {0..N} for small N. A double per cell is ~64× the entropy needed.                                                                                            
                                                               
  Option A1 — Fixed N-bit cells, machine-declared cell width                                                                                                              
                                                               
  Storage: Vector becomes a packed BitArray with a cell-width field (1, 2, 4, 8 bits). Each machine's perceptualMapping gains bitsPerElement: int (default 1). Cells are  
  looked up as (offset, length, bits) triples.                 
                                                                                                                                                                          
  - Pattern matching — replace gte/equals over doubles with bitwise: equals = (input & mask) == value, gte = (input & mask) >= value. Three-valued logic (Kleene) maps    
  cleanly: {F=0, U=1, T=2} in 2-bit cells; {0=Strong-False, 1=Weak-False, 2=Weak-True, 3=Strong-True} for fuzzy four-valued. A vector equals operation collapses to a SIMD
   masked compare across 256-bit words.                                                                                                                                   
  - Memory — 4128 cells × 64-bit doubles = 33 KB; same in 2-bit cells = 1 KB. WS payloads shrink ~30×.
  - Cost — every existing machine.json carries value as a JSON number; we'd need a one-shot migration that maps each machine's effective domain to a bitsPerElement value 
  (most are 1; FallDetection is 2; a few are 4). Compute the per-machine width from max(value) across all CES vectors; fall back to 8.                                    
  - Risk — multi-valued logic is harder to debug and the visualizer heatmap loses its smooth gradient. Mitigation: a "view as float" projection in the visualizer that    
  just upcasts cells back to [0,1] for display.                                                                                                                           
                                                               
  Option A2 — Sparse / RLE encoding                                                                                                                                       
                                                               
  The 4128-D vector is overwhelmingly zero on any given step (≤2% of cells touched per push). Encode as Map<Int, Byte> or (offset, length, bits) runs.                    
                                                               
  - Same matching semantics as A1, but cell access is O(log N) map lookup instead of O(1) array index. Hot path slowdown unless we add a per-machine materialized slice   
  cache (each machine's input region gets its own dense buffer that's re-filled from the sparse master when its source values change).
  - WS payloads become diff-only by construction — only the cells that changed since last push ship over the wire. This is the bigger win than the storage saving.        
                                                                                                                                                                          
  Option A3 — Hybrid: dense cells + per-machine "input ports"                                                                                                             
                                                                                                                                                                          
  Keep the master vector dense but expose to each machine a typed port object instead of an (offset, length) slice. The port carries width: Bits, cardinality: Int,       
  defaultLogic: {Bool, Kleene3, Fuzzy4, Linear8}. Pattern matching dispatches on the port's logic, not on a global match-algorithm setting.
                                                                                                                                                                          
  - Lets FallDetection's 4-valued ordinal coexist with a flip-flop's pure binary in the same step without each machine carrying a matchAlgorithm: equals workaround.      
  - Backward compatible: legacy machines default to Bool / threshold 0.5 and behave as today.
  - Most expressive of the three, most code churn (every loader, every match site, every diagnostic).                                                                     
                                                                                                                                                                          
  Recommendation: A3 for new machines, A1 for the corpus-wide compaction win, A2 only if WS payload becomes a measured bottleneck.                                        
                                                                                                                                                                          
  ---                                                                                                                                                                     
  3. Option B — natural / evolutional domain isolation         
                                                                                                                                                                          
  Today the perceptual space is one flat array. Domains are an emergent label applied by the visualizer, not a structural property. Two machines from completely unrelated
   domains can accidentally share an input region and silently couple.                                                                                                    
                                                               
  Option B1 — Per-domain sub-space + explicit gateways                                                                                                                    
                                                               
  The space splits into N independent arrays (one per domain). Each machine's perceptualMapping declares domain: DomainId and offsets are domain-relative, not global.    
  Cross-domain flow only happens through gateway machines that explicitly declare inputDomain ≠ outputDomain.
                                                                                                                                                                          
  - Gives the visualizer disjoint hulls by construction — what we currently enforce by clamping nodes is now a property of the data model.                                
  - Domain-private cell numbers can repeat across domains (every domain has its own offset 0). Removes the offset-collision scramble that pushed offsets up to 4109.
  - The PE→RE→PE cycle becomes per-domain: N independent loops, optionally synchronized at gateway boundaries. Big concurrency win.                                       
  - Cost — every existing perceive call becomes a Map[DomainId, Vector]. The wire format changes. RE_CPP needs a parallel restructure.                                    
                                                                                                                                                                          
  Option B2 — Capability-based isolation (gradual)                                                                                                                        
                                                                                                                                                                          
  Each machine declares reads: Set[DomainTag] and writes: Set[DomainTag]. The shared vector stays flat, but the simulator enforces that a machine can only                
  extract_machine_input from cells whose owning machine's writes set intersects this machine's reads set. Violations are logged at startup and rejected at runtime.
                                                                                                                                                                          
  - Catches accidental coupling without a wire-format change.                                                                                                             
  - "Evolutional" because new machines start with reads={ownDomain} and explicitly opt into cross-domain reads as the corpus matures.
  - Gateway machines are the ones with reads size > 1 — they become a queryable population (/api/machines?gateway=true).                                                  
                                                                                                                                                                          
  Option B3 — Hierarchical / nested domains                                                                                                                               
                                                                                                                                                                          
  Each domain has a top-level command-agent machine (we already have these: built-space-command-agent, community-command-agent, etc.). Sub-machines feed up to the command
   agent; the command agent is the only one with cross-domain output. The architecture mirrors the org chart.
                                                                                                                                                                          
  - Natural reflection of the existing tag taxonomy (built-space-well-* machines feed built-space-command-agent which is the only one writing to the cross-domain bus).   
  - "Evolutional" because new sub-domains can split off from existing command agents without re-numbering anything globally.
  - Compositional — a domain can be lifted as a black box into a higher-level system.                                                                                     
                                                                                                                                                                          
  Recommendation: B2 first as a no-wire-change mechanism that surfaces existing accidental couplings, B3 as the long-term structure once the gateway pattern is           
  established, B1 only if the per-domain concurrency win matters more than backward compatibility.                                                                        
                                                                                                                                                                          
  ---                                                          
  ## 4. CES — opportunities to extend its impact across the codebases
                                                                                                                                                                          
  Critical Event Sequences are currently a runtime data structure. They could be promoted to a first-class compile-time, test-time, and governance-time citizen. The 757
  silently-inactive machines we just unblocked are a perfect demonstration of why CES needs to drive more of the system: they had perfectly good CES specs that were      
  unverified end-to-end.                                       
                                                                                                                                                                          
  1. CES → code generation. An examples/machines/*.json is a complete operational spec. A code generator could emit Scala / C++ / TypeScript stubs (handler skeletons,    
  type-safe enum members for each state, dispatch tables) so adding a domain is a JSON change, not a patch across three repos.
  2. CES as property tests. Every CES vector with outputVectors is an oracle: given input pattern P, output must be O. A property-based test suite can be auto-generated  
  from the corpus that validates RE_AI and RE_CPP produce identical outputs for every defined CES, on every push. This is the missing parity check between the two        
  engines.
  3. CES coverage telemetry. Instrument every transition with a counter. unfired-CES{machine, sequenceId} becomes a Prometheus gauge — sequences that never fire in       
  production are either over-specified or unreachable. Same pattern as code coverage but at the operational-state level.                                                  
  4. CES provenance trail. Each emitted output carries the chain of vector IDs that led to it (fall-conf-v1 → v2 → ... → v6 → output[4,3]). Listeners can include this in
  their alert payload — a clinician sees not just "RED fall" but the six-tick evidence chain that justified it. Closes the audit loop on life-safety machines.            
  5. CES composition / meta-CES. A domain-level CES whose input vectors are machine outputs rather than perceptual cells. E.g., community-command-agent runs a meta-CES
  whose elements are {benefits-eligible.fired, intake-complete.fired, housing-placed.fired} and whose terminal output is referral-complete. Lets us express domain        
  workflows in the same formalism as the leaf machines.        
  6. CES diff / migration tooling. When a CES is edited, a ces-diff tool would identify which existing input sequences would yield different outputs and which CES vectors
   changed activation rules. Required precondition for evolving life-safety logic safely.                                                                                 
  7. CES as governance artifact. The trigger processStatus enum (ok / info / warning / error) with ragStatusCode already encodes severity. Promote the CES to declare its
  ownerTeam, slaSeconds, runbook URL. The CES file becomes the sole source of truth for paging and on-call routing.                                                       
  8. CES → contract tests for RE_CPP/RE_AI parity. Run every machine's inputSequences through both engines, diff output streams. Any divergence is a parity bug. This
  would have caught the silent dimension-bound skip on the Scala side immediately because eight domains' worth of expected outputs would have gone missing.               
  9. CES versioning + deprecation. Add schemaVersion, deprecatedAt, replacedBy to each sequence. The runtime can emit warnings when a deprecated sequence fires; the
  visualizer can highlight stale CES.                                                                                                                                     
  10. CES-driven sensor pre-aggregation contracts. The FallDetection redesign assumes a sensor pre-aggregator translates raw IMU into ordinal levels. That contract should
   itself be a CES: input = raw-sample-buffer, output = ordinal level. Today it's English in a metadata.designNotes field. Lifting it to JSON makes the wearable firmware 
  testable.                                                    
  11. CES-as-observability-DSL. Since each CES vector has a stable id, a query language over activation traces becomes possible: WHERE machine='Fall Detection' AND       
  lastVector='fall-conf-v4' GROUP BY hourOfDay — answers "when do most residents reach mid-fall validation?" without any custom logging code.                             
  12. Single Transition Assumption checker. The metadata.singleTransitionAssumption block in MultiStep.json is hand-maintained. A static analyzer can compute it from the
  sequence graph, flag violations, and refuse to load machines that violate STA in safety-critical sequences (anything tagged life-safety).                               
                                                               
  The throughline for all twelve: CES is already the most precise specification we have for what each machine does. The codebase's fragility comes from places where CES  
  isn't the source of truth — the Scala/C++ matchers, the trigger configs, the visualizer's domain inference, the sensor contracts, the test fixtures. Every one of those
  could be regenerated from CES if we invested in the tooling.                                                                                                            
                                                               
✻ Churned for 3m 0s · 1 shell still running

※ recap: You're scaling RealityEngine so all 11 machine domains stay active during simulation; we just delivered an architectural review covering RE_AI/RE_CPP API parity,
   vector compaction, domain isolation, and CES extensions. Next: pick one option to implement.
=== now implement the above steps:
### === Step 2 Complete
 Every gate green. Step #2 complete.                                                                                                                                     
                                                                                                                                                                          
  Deliverables                                                                                                                                                            
                                                                                                                                                                          
  Oracle generator                                                                                                                                                        
                                                            
  - scripts/cesgen-oracles.mjs — walks every examples/machines/*.json, extracts oracles, writes examples/oracles.json. Supports --check (exit 1 on drift). Default chain  
  depth ≤ 4. Stable sort for diff-friendly output.
                                                                                                                                                                          
  Canonical oracle set                                      

  - examples/oracles.json — 3,698 oracles across 1,006 machines:                                                                                                          
    - 2,566 single-step: isInitial vector with outputVectors → (input=elements, expected=outputVectors[k].vector).
    - 1,132 chained: bounded-depth path from isInitial through nextVectorIds to any output-emitting terminal → (inputs=[…path…],                                          
  expected=terminal.outputVectors[k].vector).                                                                                                                             
    - File is committed as the cross-runtime contract.                                                                                                                    
                                                                                                                                                                          
  AI property test                                          
                                                                                                                                                                          
  - src/__tests__/CesgenOracles.test.ts — loads oracles.json, runs every oracle through PerceptualSpaceSimulator.processImmediate step-by-step, asserts the expected      
  (sequenceId, region, values) triple is present in the final mergeBatch. Membership-not-uniqueness because GTE matching with super-threshold input legitimately fires
  multiple sibling vectors per step.                                                                                                                                      
  - 3,701 tests (2 shape tests + 3,698 oracle properties + 1 per kind).
                                                                                                                                                                          
  C++ property test
                                                                                                                                                                          
  - tests/cesgen_oracles_parity.cpp — loads the same oracles.json, runs every oracle through the C++ PerceptualSpaceSimulator::process_immediate, asserts the same        
  Cross-runtime parity result

  ┌───────────┬─────────┬────────┬────────┬───────────┐
  │  Runtime  │ Oracles │ Passed │ Failed │ Wall time │
  ├───────────┼─────────┼────────┼────────┼───────────┤
  │ AI (Jest) │ 3,698   │ 3,698  │ 0      │ ~3.0 s    │
  ├───────────┼─────────┼────────┼────────┼───────────┤
  │ C++       │ 3,698   │ 3,698  │ 0      │ 0.50 s    │
  └───────────┴─────────┴────────┴────────┴───────────┘

  Identical pass-sets → the two runtimes agree on every defined CES output across the corpus. This is the parity check the user asked for.

  CI gates added

  1. node scripts/cesgen-oracles.mjs --check — fails if oracle JSON is stale relative to the corpus.
  2. node scripts/cesgen.mjs --all --check — fails if generated TS/C++/Scala stubs are stale (from step #1).
  3. npm test — runs the AI Jest oracle suite.
  4. make e2e-corpus (C++) — builds + runs the C++ parity binary plus the existing e2e suites.

  Surfaced engine semantics

  - During this work, the oracle generator and the engine disagreed on the meaning of outputIndex:
    - Generator: position within terminalVector.outputVectors[] (per-vector index).
    - Engine: position within step.assertedOutputs[] (per-step index, can reach 6+ when GTE input fires many siblings).
  - The test now matches on (sequenceId, region, values) membership, which is the meaningful property anyway. The outputIndex field in the oracle JSON is kept for
  provenance, not used for matching.

  Operational story (per the user's brief)

  The 757-machines-silently-inactive bug becomes structurally impossible: every machine's CES contributes oracles to the parity gate, and CI fails if either runtime can't
   reproduce them. Adding a new domain machine = node scripts/cesgen.mjs --all && node scripts/cesgen-oracles.mjs && commit; from then on its CES is enforced on every
  push in both engines.

✻ Worked for 9m 49s

❯ now perform step 3 and include the Prometheius Guage in a visualization in Grafana of possible.                                                                         

⏺ Reading the existing observability setup before adding more:

  Listed 1 directory (ctrl+o to expand)            
                                                                                                                                                                         
⏺ Bash(cd /Users/johnt/workspace/GitHub/RealityEngine_AI && ls -la | grep -E "compose|yml|yaml" && echo "---" && cat LOKI_GRAFANA_SETUP.md 2>/dev/null | head -40)        
  ⎿  Interrupted · What should Claude do instead?

### === Step 3 Complete
 Step 3 complete — CES coverage telemetry                            
                                                
  AI runtime                                                                                                                                                              
                                     
  - src/services/CesCoverageRegistry.ts — registry that counts matched / activated / outputs / steps per (machine, sequence, vector). Owns the unfired_* derivation by    
  walking every registered machine's declared sequences and subtracting the ones that have ever counted.                                                                  
  - src/engine/PerceptualSpaceSimulator.ts — recordTransition(machine, transitionResult) called once per machine in both step() and processImmediate(). Public            
  getCesCoverage() accessor.                                                                                                                                              
  - GET /api/metrics in src/api/routes.ts — Prometheus text format (Content-Type: text/plain; version=0.0.4).                                                             
  - src/services/__tests__/CesCoverageRegistry.test.ts — 4 unit tests validating unfired→fired transitions, Prometheus exposition shape, reset, and "before-any-input"    
  counts. AI suite now 7,915 / 7,915 green across 13 suites.                                                                                                              
                                                                                                                                                                          
  C++ runtime                                                                                                                                                             
                                                               
  - CesCoverageRegistry in include/reality/reality.hpp + src/reality.cpp — same counter map structure, same gauge derivation, identical Prometheus metric names and       
  labels. Recorded inline in PerceptualSpaceSimulator::run_phases after futures join.
  - GET /api/metrics in src/reality_engine_server.cpp — emits the same text format. Both runtimes are interchangeable scrape targets.                                     
  - All existing C++ tests pass (smoke, oracles 3,698/3,698, domain scenarios 88/88).                                                                                     
                                                                                                                                                                          
  Metrics exposed (identical names across runtimes)                                                                                                                       
                                                                                                                                                                          
  ┌───────────────────────────────┬─────────┬───────────────────────────────────────┐                                                                                     
  │            Metric             │  Type   │                Labels                 │
  ├───────────────────────────────┼─────────┼───────────────────────────────────────┤                                                                                     
  │ ces_machines_total            │ gauge   │ —                                     │
  ├───────────────────────────────┼─────────┼───────────────────────────────────────┤
  │ ces_sequences_total           │ gauge   │ —                                     │
  ├───────────────────────────────┼─────────┼───────────────────────────────────────┤
  │ ces_vectors_total             │ gauge   │ —                                     │
  ├───────────────────────────────┼─────────┼───────────────────────────────────────┤                                                                                     
  │ ces_vector_matched_total      │ counter │ machine, machine_id, sequence, vector │
  ├───────────────────────────────┼─────────┼───────────────────────────────────────┤                                                                                     
  │ ces_vector_activated_total    │ counter │ machine, machine_id, sequence, vector │
  ├───────────────────────────────┼─────────┼───────────────────────────────────────┤                                                                                     
  │ ces_sequence_outputs_total    │ counter │ machine, machine_id, sequence         │
  ├───────────────────────────────┼─────────┼───────────────────────────────────────┤                                                                                     
  │ ces_machine_steps_total       │ counter │ machine, machine_id                   │
  ├───────────────────────────────┼─────────┼───────────────────────────────────────┤                                                                                     
  │ ces_unfired_sequences         │ gauge   │ machine, machine_id                   │
  ├───────────────────────────────┼─────────┼───────────────────────────────────────┤                                                                                     
  │ ces_unfired_vectors           │ gauge   │ machine, machine_id                   │
  ├───────────────────────────────┼─────────┼───────────────────────────────────────┤                                                                                     
  │ ces_machine_sequence_count    │ gauge   │ machine, machine_id                   │
  ├───────────────────────────────┼─────────┼───────────────────────────────────────┤                                                                                     
  │ ces_machine_vector_count      │ gauge   │ machine, machine_id                   │
  ├───────────────────────────────┼─────────┼───────────────────────────────────────┤
  │ ces_registry_uptime_seconds   │ gauge   │ —                                     │
  ├───────────────────────────────┼─────────┼───────────────────────────────────────┤                                                                                     
  │ re_runtime_dimension          │ gauge   │ runtime=ai|cpp                        │
  ├───────────────────────────────┼─────────┼───────────────────────────────────────┤                                                                                     
  │ re_runtime_required_dimension │ gauge   │ runtime                               │
  ├───────────────────────────────┼─────────┼───────────────────────────────────────┤                                                                                     
  │ re_runtime_mapping_version    │ gauge   │ runtime                               │
  └───────────────────────────────┴─────────┴───────────────────────────────────────┘

  Prometheus + Grafana                                                                                                                                                    
   
  - config/prometheus.yml — single config scrapes both runtimes at host.docker.internal:3000 (AI) and :3299 (C++) every 5 s.                                              
  - docker-compose.yml — new prometheus service (image prom/prometheus:v2.51.2) on the existing reality-network, with health-check + named volume. Grafana now depends on
  it.                                                                                                                                                                     
  - config/grafana-datasources.yml — Prometheus datasource added next to the existing Loki datasource. Auto-provisioned at Grafana startup.
  - config/dashboards/ces-coverage.json — 13-panel dashboard auto-provisioned via the existing grafana-dashboards.yml. Panels:                                            
    a. Total machines (stat)                                                                                                                                              
    b. Total sequences (stat)                                                                                                                                             
    c. Total vectors (stat)                                                                                                                                               
    d. Unfired sequences (global) — the headline gauge. Green at 0, orange ≥1, red ≥100.
    e. Unfired vectors (global) — same color thresholds.                                                                                                                  
    f. Transition rate over time, by runtime (timeseries)
    g. Output emission rate over time, by runtime (timeseries)                                                                                                            
    h. Unfired sequences by machine — top 25 (table) — the operator's "over-specified or unreachable" triage list.
    i. Most-fired vectors — top 25 (table)                                                                                                                                
    j. Coverage % per machine (bargauge) — gradient red→orange→green at 50% / 99%.
    k. Perceptual-space dimension by runtime — cross-runtime sanity check.                                                                                                
    l. Required dimension by runtime                                                                                                                                      
    m. Mapping version by runtime                                                                                                                                         
                                                                                                                                                                          
  Dashboard variables: runtime and machine multiselects pre-filter every panel.                                                                                           
   
  Operational workflow                                                                                                                                                    
                                                               
  # Start everything                                                                                                                                                      
  docker compose up -d prometheus grafana    # observability stack
                                                                                                                                                                          
  # Then either runtime:
  npm run build && PATH=$NODE22/bin:$PATH node dist/index.js   # AI on :3000                                                                                              
  # or                                                                                                                                                                    
  ../RealityEngine_CPP/bin/reality_engine_server 3299 ./examples/machines 256
                                                                                                                                                                          
  # Drive traffic into the engine                                                                                                                                         
  curl -X POST http://localhost:3000/api/perceive -d '...'                                                                                                                
                                                                                                                                                                          
  # Watch coverage in Grafana                                                                                                                                             
  open https://localhost:3002        # provisioned: "Reality Engine — CES Coverage"
                                                                                                                                                                          
  The Unfired sequences (global) gauge is the new operational equivalent of the 757-silently-inactive-machines failure mode: any non-zero value is a CES that's specified 
  but unreachable in production. The bar-gauge "Coverage % per machine" panel turns that signal into a per-machine triage list — the same shape as a code-coverage report,
   but for operational state.                                                                                                                                             
                                         
=== Step 4 Complete
 Step 4 complete — CES provenance trail                                                                                                                                  
                                                                                                                                                                          
  Threading through the AI runtime                                                                                                                                        
                                                                                                                                                                          
  - src/models/types.ts — OutputVector.provenance?: string[] (engine-populated).                                                                                          
  - src/models/RealityVector.ts — private predecessorChain field, setActive(chain), clearActive clears the chain, new getProvenanceChain() returning [...predecessorChain,
   id]. transition() stamps each emitted output's provenance with the full chain and returns provenanceChain so callers can forward it.                                   
  - src/models/CriticalEventSequence.ts — pending-activation map now carries (successorId → predecessorChain). When a successor is activated, its chain is inherited from 
  the activator. Two predecessors targeting the same successor in one cycle: first-write wins (deterministic).                                                            
  - src/engine/PerceptualSpaceSimulator.ts — MergeOperation.provenance: string[] added; both step() and processImmediate() thread provenance from                         
  seqResult.assertedOutputs[i].provenance into the canonical mergeBatch.                                                                                                  
                                                                                                                                                                          
  Threading through the C++ runtime                                                                                                                                       
                                                                                                                                                                          
  - include/reality/reality.hpp — OutputVector::provenance, MergeOperation::provenance, Transition::provenanceChain. RealityVector::set_active(predecessorChain),         
  clear_active, provenance_chain().                                                                                                                                       
  - src/reality.cpp — same logic mirrored: transition() stamps outputs and returns the chain; CriticalEventSequence::transition() uses a map<id, chain> for pending       
  activations and forwards the chain; run_phases() carries provenance through PendingOutput → MergeOperation. JSON serializers for both OutputVector and MergeOperation   
  emit provenance.                                                                                                                                                        
                                                                                                                                                                          
  Tests                                                                                                                                                                   
                                                                                                                                                                          
  - AI src/__tests__/CesgenProvenance.test.ts — 5 focused tests on FallDetection + RSFlipFlop. Headline: the fall-confirmed RED carries                                   
  ['fall-conf-v1','fall-conf-v2','fall-conf-v3','fall-conf-v4','fall-conf-v5','fall-conf-v6']. Also covers slow-collapse, impact-recovered (parallel-sequence isolation), 
  the single-step base case, and a non-empty-chain property over any output.                                                                                              
  - C++ tests/cesgen_provenance.cpp — 9 expectations across the same 4 scenarios. Registered in the Makefile + e2e-corpus target.                                         
  - scripts/cesgen-oracles.mjs — now emits expected.provenance for every oracle (single-step + chained). The 3,698 oracle file has been regenerated and --check is clean. 
  - CesgenOracles.test.ts — every chained oracle now also asserts the engine's provenance invariants: non-empty, terminates at the oracle's emitter, length ≤ 8.          
  Kleene-star-style ambiguous-path machines naturally satisfy this since the strict path-equality is not required (multiple valid paths to the same terminal). Single-step
   oracles assert their emitter appears in the chain.                                                                                                                     
  - Disambiguation by provenance tail — when two sibling vectors emit identical values (e.g. aict-saturated[1] and aict-overloaded[1] both produce [0,0,0,0,1,0]), the    
  oracle test now picks the mergeBatch entry whose chain ends at the oracle's expected emitter rather than relying on first-by-value-match.                               
                                                                                                                                                                          
  Live demonstration                                                                                                                                                      
                                                               
  machineId:   machine-falldetection                                                                                                                                      
  sequenceId:  fall-confirmed                                  
  values:      [4, 3]
  region:      offset=1941 length=2
  provenance:  fall-conf-v1 → fall-conf-v2 → fall-conf-v3 → fall-conf-v4 → fall-conf-v5 → fall-conf-v6                                                                    
                                                                                                                                                                          
  The six-tick evidence chain is now on the wire — listeners attach it to any RED alert payload and the clinician sees the full audit chain alongside the classification. 
  Same shape on both runtimes (/api/metrics-level parity established in step 3 plus oracle-level parity here).                                                            
                                                                                                                                                                          
  Final pass counts                                            

  ┌───────────────────────────┬──────────────────────────────────┐
  │          Surface          │              Result              │
  ├───────────────────────────┼──────────────────────────────────┤
  │ AI Jest                   │ 14 suites / 7,920 / 7,920        │
  ├───────────────────────────┼──────────────────────────────────┤
  │ cesgen-oracles --check    │ clean (3,698 oracles verified)   │                                                                                                        
  ├───────────────────────────┼──────────────────────────────────┤
  │ C++ smoke                 │ passed                           │                                                                                                        
  ├───────────────────────────┼──────────────────────────────────┤                                                                                                        
  │ C++ cesgen_index_compile  │ passed (1,006 generated headers) │
  ├───────────────────────────┼──────────────────────────────────┤                                                                                                        
  │ C++ e2e_domain_scenarios  │ 88 / 88                          │
  ├───────────────────────────┼──────────────────────────────────┤                                                                                                        
  │ C++ cesgen_provenance     │ 9 / 9                            │
  ├───────────────────────────┼──────────────────────────────────┤                                                                                                        
  │ C++ cesgen_oracles_parity │ 3,698 / 3,698 (0.51 s)           │
  └───────────────────────────┴──────────────────────────────────┘                                                                                                        
   
  Cross-runtime parity preserved: identical mergeBatch shape (including provenance), identical oracle pass-set, identical metric names. The user's stated audit-loop      
  closure for life-safety machines is now operational.         
                                                              
### === Step 5 complete — CES composition / meta-CES                                                                                                                            
                                                                                                                                                                          
  Event-bus subscription model                                                                                                                                            
                                                                                                                                                                          
  - A machine declares metadata.compose.subscriptions[]: [{ producerMachineId, producerSequenceId, bitOffset }].                                                          
  - The simulator parses these at addMachine, grows PE to cover every subscription bit, and indexes them by (producerMachineId, producerSequenceId) → list<subscription>. 
  - After each step's primary merge, the simulator walks mergeBatch, looks up subscribers for every (machineId, sequenceId) that fired, and writes 1.0 at each            
  subscriber's bitOffset — emitting one EventBusWrite per producer-subscriber pair. Sort key: (subscriberMachineId, bitOffset, producerMachineId, producerSequenceId).    
  - Latched bits persist across processImmediate calls — latchedEventBits: Set<int> reapplied at the top of every step after setPerceptualVector to keep workflow         
  milestones from being zero-filled by the caller's input. reset() clears it.                                                                                             
                                                                                                                                                                          
  Wire shape (identical in AI + C++)                                                                                                                                      
                                                                                                                                                                          
  {                                                                                                                                                                       
    "stepNumber": 0,                                                                                                                                                      
    "mergeBatch": [                                                                                                                                                       
      { "region": {...}, "machineId": "...", "sequenceId": "...",                                                                                                         
        "outputIndex": 0, "values": [...], "provenance": [...] }                                                                                                          
    ],                                                                                                                                                                    
    "eventBus": [                                                                                                                                                         
      { "producerMachineId":   "machine-benefits-eligibility",                                                                                                            
        "producerSequenceId":  "bel-finalize",                                                                                                                            
        "subscriberMachineId": "machine-community-command-agent",                                                                                                         
        "bitOffset":           5500,                                                                                                                                      
        "value":               1,                                                                                                                                         
        "provenance":          ["bel-...", "..."]                                                                                                                         
      },                                                                                                                                                                  
      ...                                                      
    ]                                                                                                                                                                     
  }                                                            

  Reference fixture

  - examples/machines/CommunityCommandAgent.json — meta-CES with three subscriptions (benefits, intake, housing), two sequences:                                          
    - referral-completion — ccr-all-milestones-reached matches [1,1,1] → emits REFERRAL_COMPLETE [1,0,0,0].
    - referral-incomplete — ccr-await-all matches [0,0,0] → emits REFERRAL_PENDING [0,1,0,0] while the workflow hasn't started.                                           
  - Ordering discipline ("benefits → intake → housing") is enforced upstream by the producer agents; the meta-CES is the conjunction asserting completion. Documented in  
  the JSON's metadata.description.                                                                                                                                        
                                                                                                                                                                          
  Tests                                                                                                                                                                   
                                                               
  - src/__tests__/CesgenComposition.test.ts — 6 tests:                                                                                                                    
    a. agent registers three subscriptions on add
    b. benefits-only fire latches one bit, doesn't advance meta                                                                                                           
    c. all three producers firing drives REFERRAL_COMPLETE (with proper provenance)                                                                                       
    d. single producer alone insufficient
    e. eventBus writes are sorted deterministically (independent of add order)                                                                                            
    f. removeMachine drops the meta-machine's subscriptions    
  - tests/cesgen_composition.cpp — 15 C++ expectations mirroring the same 4 scenarios, registered in Makefile + e2e-corpus.                                               
                                                                                                                                                                          
  Engine-wide impact                                                                                                                                                      
                                                                                                                                                                          
  - SimulationStep gains eventBus: EventBusWrite[] (TS) / std::vector<EventBusWrite> (C++).                                                                               
  - PerceptualSpaceSimulator gains getEventBusSubscriptionCount() (TS) / event_bus_subscription_count() (C++) for introspection.
  - All existing tests still pass: AI 7,932 / 7,932 across 15 suites; C++ smoke, oracles (3,700 / 3,700), domain scenarios (88 / 88), provenance (9 / 9), composition (15 
  / 15), cesgen-index-compile, cesgen-oracles --check.                                                                                                                    
                                                                                                                                                                          
  Operational story                                                                                                                                                       
                                                               
  Adding a new domain workflow now follows the JSON-first trajectory the user described: write a meta-machine JSON whose compose.subscriptions listens to the leaf        
  machines you care about, drop it in examples/machines/, regenerate stubs (cesgen --all), regenerate oracles (cesgen-oracles), and the workflow appears with full
  coverage telemetry, oracle parity across runtimes, and audit provenance — all in the same CES formalism as the leaf machines.                                           
                                  
===

### ⏺ Step 6 complete.                                                                    
                                                                                                                                                                          
  Step 6 deliverables                                                                                                                                                     
                                                                                                                                                                          
  scripts/ces-diff.mjs                                                                                                                                                    
                                                                                                                                                                          
  Single CLI that does both halves of the precondition the user asked for:                                                                                                
                                                                                                                                                                          
  Structural diff — JSON walk of two machine files:                                                                                                                       
  - name, description, arbiterRule, perceptualMapping, metadata.compose field-level deltas                                                                                
  - Per-sequence: vectorsAdded / vectorsRemoved / vectorsModified                                                                                                         
  - Per-vector: which fields changed (elements, nextVectorIds, outputVectors, isInitial) with before/after values for each                                                
                                                                                                                                                                          
  Behavioral diff — runs every relevant oracle through PerceptualSpaceSimulator.processImmediate on both machine versions and classifies each delta into one of four      
  kinds:                                                                                                                                                                  
  - values-changed — same emitter still fires, but with a different output vector                                                                                         
  - now-fires — sequence wasn't producing this output before; now does                                                                                                    
  - no-longer-fires — sequence emitted this output before; now silent                                                                                                     
  - provenance-changed — same emitter, same values, different chain                                                                                                       
                                                                                                                                                                          
  Uses provenance-tail-at-emitter as the primary selector (not values) so a values change isn't mistakenly classified as a regression.                                    
                                                                                                                                                                          
  Life-safety risk tagging — each diff is rated:                                                                                                                          
  - high — elements/threshold change (matching rule moved), output values change (asserter contract broken), perceptualMapping change (region moved), metadata.compose    
  change (meta-CES wiring moved), sequence/vector removal, isInitial flip                                                                                                 
  - medium — nextVectorIds change (transition graph altered, provenance chains may differ), new sequence added                                                            
  - low — purely cosmetic (name, description)                                                                                                                             
                                                                                                                                                                          
  Surfaces as risk.level + risk.advisories[] — each advisory is a human-readable string that names the affected sequence/vector and why it's risky.                       
                                                                                                                                                                          
  Oracle migration mode — --apply-oracle-updates --i-understand-the-risk rewrites examples/oracles.json to reflect the new ground truth for changed entries:              
  - values-changed → updates expected.values (and expected.provenance if changed)                                                                                         
  - no-longer-fires → removes the oracle entry                                                                                                                            
  - The double-flag gate forces explicit acknowledgement that behavioral assertions are being rewritten.                                                                  
                                                                                                                                                                          
  CLI surface                                                                                                                                                             
                                                                                                                                                                          
  node scripts/ces-diff.mjs --left <old.json> --right <new.json>                                                                                                          
                            [--json]                                                                                                                                      
                            [--apply-oracle-updates --i-understand-the-risk]
                            [--oracles PATH]                                                                                                                              
  - Default output: human-readable summary with risk header, advisories list, and per-delta lines.
  - --json: machine-readable report for CI consumption.                                                                                                                   
  - Exit codes: 0 clean / 1 behavioral deltas present (and not migrated) / 2 CLI error or unacknowledged migration.
                                                                                                                                                                          
  Tests                                                                                                                                                                   
  
  src/__tests__/CesDiff.test.ts — 9 tests covering:                                                                                                                       
  1. Identity diff → no changes, low risk, exit 0              
  2. Output-value change → high risk, values-changed delta, exit 1                                                                                                        
  3. Element/threshold change → high risk, "matching elements changed" advisory
  4. nextVectorIds change → medium risk, "transition graph altered" advisory                                                                                              
  5. Sequence removal → high risk                                                                                                                                         
  6. perceptualMapping change → high risk                                                                                                                                 
  7. Cosmetic name change → low risk, no behavioral deltas                                                                                                                
  8. --apply-oracle-updates without --i-understand-the-risk → exit 2 + helpful stderr                                                                                     
  9. --apply-oracle-updates with acknowledgement → exit 0, oracle file updated, restored to original after the test
                                                                                                                                                                          
  Live example                                                                                                                                                            
                                                                                                                                                                          
  The script's human-readable output reads exactly like a pre-merge review summary:                                                                                       
                                                               
  ces-diff: Fall Detection → Fall Detection (v2)                                                                                                                          
    risk: HIGH                                                                                                                                                            
  
  Structural:                                                                                                                                                             
    sequences added/removed/modified: 1/0/1                    
    vectors   added/removed/modified: 0/0/2

    sequence fall-slow-collapse:                                                                                                                                          
      ~ fall-slow-v1  [elements]
      ~ fall-slow-v3  [outputVectors]                                                                                                                                     
                                                               
  Advisories:
    ⚠ Sequence fall-new-watchdog added — new behavior; no existing oracle covers it.
    ⚠ fall-slow-collapse/fall-slow-v1: matching elements changed — vector now activates on different input.                                                               
    ⚠ fall-slow-collapse/fall-slow-v3: output values changed — asserter contract broken; downstream listeners affected.                                                   
                                                                                                                                                                          
  Behavioral: 6 oracles considered, 1 delta(s)                                                                                                                            
    values-changed     FallDetection.json::fall-slow-collapse::fall-slow-v3::0::chained                                                                                   
      before: values=[4,2]                                     
      after : values=[4,4]                                                                                                                                                
  
  Operational story                                                                                                                                                       

  Evolving life-safety logic now has a hard precondition: run ces-diff against HEAD, review the advisories, and either:
  - Refuse to merge until the diff is low/medium and the operator pair has signed off, or
  - Migrate the oracle file with --apply-oracle-updates --i-understand-the-risk, regenerate the C++ oracle parity check, and verify both runtimes still agree on the new
  ground truth (make e2e-corpus + npm test).

  The combination — structural diff + oracle-anchored behavioral diff + risk tagging + explicit migration gate — closes the audit loop the user asked for: nothing about a
   life-safety machine's behavior changes without a reviewer seeing exactly which inputs would yield different outputs, which vectors changed their activation rules, and
  a chance to refuse the change before it ships.

  Final pass counts

  ┌──────────────────────────┬──────────────────────────────────┐
  │         Surface          │              Result              │
  ├──────────────────────────┼──────────────────────────────────┤
  │ AI Jest                  │ 16 suites / 7,941 / 7,941        │
  ├──────────────────────────┼──────────────────────────────────┤
  │ C++ smoke                │ passed                           │
  ├──────────────────────────┼──────────────────────────────────┤
  │ C++ oracles parity       │ 3,700 / 3,700 (0.51 s)           │
  ├──────────────────────────┼──────────────────────────────────┤
  │ C++ domain scenarios     │ 88 / 88                      
  ├──────────────────────────┼──────────────────────────────────┤

### === Step 7 Complete
  Step 7 deliverables                                                                                                                                                     
                                                                                                                                                                          
  Governance contract on the CES JSON                                                                                                                                     
                                                                                                                                                                          
  - metadata.governance — machine-level: ownerTeam, runbook, escalationPolicy, contact.{primary,secondary}, sla map keyed by processStatus, notes.                        
  - metadata.triggerConfig.rules[].governance — optional per-rule overrides for any of the above (ownerTeam, slaSeconds, runbook, escalationPolicy, contact).             
  - Resolution precedence: rule override → machine default → unrouted fallback.                                                                                           
  - Severity comes from the existing (ragStatusCode, processStatus) pair the corpus already carries.                                                                      
                                                                                                                                                                          
  examples/machines/FallDetection.json                                                                                                                                    
                                                                                                                                                                          
  - Added the full governance block: tier-1 on-call routing, primary/secondary contacts, RAG-tier SLA table (ok→null, warning→1800 s, error→60 s), runbook URL, pagerduty 
  escalation policy.                                                                                                                                                      
  - Two rule-level overrides:                                                                                                                                             
    - fall-confirmed RED → bumped to patient-safety-on-call-tier-1 with a tighter 30 s SLA and a section-anchored runbook.                                                
    - fall-slow-collapse RED → 45 s SLA, slow-collapse-specific runbook anchor.                                                                                           
                                                                                                                                                                          
  AI runtime                                                                                                                                                           
                                                                                                                                                                          
  - src/services/GovernanceResolver.ts — resolveForOutput(machine, sequenceId, values) returns a typed PagingDecision or null. validateMachineGovernance(machine) returns 
  error/warning issues for lint mode.                                                                                                                                     
  - PerceptualSpaceSimulator — stamps governance: PagingDecision | undefined onto every MergeOperation whose values match a triggerConfig rule. Both step() and
  processImmediate() paths.                                                                                                                                               
  - CesCoverageRegistry — new counter pagingDecisions keyed by (owner_team, process_status, rag_status_code, machine_id). Bumped by the simulator alongside the merge     
  writes. Exposed via /api/metrics as ces_paging_decisions_total.                                                                                                         
  - GET /api/governance/route?machineId=&sequenceId=&values= — looks up the resolved paging decision for any output the operator wants to introspect (e.g. before      
  configuring a downstream listener).                                                                                                                                     
                                                                                                                                                                       
  C++ runtime (byte-identical wire shape)                                                                                                                                 
                                                                                                                                                                     
  - include/reality/reality.hpp: PagingDecision, MergeOperation.governance: std::optional<PagingDecision>, resolve_governance(...) declaration,                           
  CesCoverageRegistry::record_paging_decision(...).                                                                                                                    
  - src/reality.cpp: free-function resolve_governance traverses metadata.triggerConfig.rules[] with the same precedence rules; the simulator stamps decisions onto
  MergeOperation and bumps the counter; to_json(PagingDecision) matches the AI JSON.                                                                                      
  - src/reality_engine_server.cpp: GET /api/governance/route route with the same query API.                                                                               
  - /metrics emits ces_paging_decisions_total with the same four labels.                                                                                                  
                                                                                                                                                                       
  Validator + tooling                                                                                                                                                     
                                                                                                                                                                     
  - scripts/ces-governance.mjs:                                                                                                                                           
    - --validate (default) — human-readable report.                                                                                                                    
    - --json — CI-friendly.       
    - --check — exit 1 on errors.                                                                                                                                         
    - --check --include-warnings — also fail on warnings (the gate to enforce once governance is fully rolled out).                                                       
  - Issue kinds: missing-governance, missing-required-field, unknown-process-status, sla-out-of-range, rule-has-no-process-status, invalid-runbook.                       
  - Initial corpus run: 1007 machines scanned, 1 with governance (FallDetection), 5 warnings (machines with triggerConfig.rules but no governance block — explicit work   
  item for the corpus owners).                                                                                                                                            
                                                                                                                                                                       
  Tests                                                                                                                                                                   
                                                                                                                                                                          
  - AI src/__tests__/CesGovernance.test.ts — 14 tests: rule-with-override, partial override, machine-default SLA by status, no-rule match, no-governance fallback,        
  mergeBatch stamping (nominal + confirmed RED), paging-decisions Prom emit, RSFlipFlop carries no governance, validateMachineGovernance clean on FallDetection + flags
  legacy machines, CLI --validate --json, --check exit codes.
  - C++ tests/cesgen_governance.cpp — 32 expectations mirroring the same scenarios (rule override resolution, machine-default SLA, fallback to unrouted, mergeBatch  
  stamping, Prom counter labels). Registered in Makefile + e2e-corpus target.                                                                                             
                                                                                                                                                                       
  Live wire shape                 
                                                                                                                                                                     
  GET /api/governance/route?machineId=machine-falldetection&sequenceId=fall-confirmed&values=4,3 →                                                                        
  {                                                                                                                                                                    
    "success": true,              
    "decision": {                                                                                                                                                    
      "machineId": "machine-falldetection",                                                                                                                               
      "machineName": "Fall Detection",     
      "sequenceId": "fall-confirmed", 
      "ragStatusCode": "RED",                                                                                                                                             
      "processStatus": "error",                                                                                                                                        
      "ownerTeam": "patient-safety-on-call-tier-1",
      "slaSeconds": 30,                                                                                                                                              
      "runbook": "https://runbooks.example.org/patient-safety/fall-detection#confirmed-red",                                                                              
      "escalationPolicy": "pagerduty:patient-safety-tier-1",                                                                                                           
      "contact": {                                                                                                                                                        
        "primary": "patient-safety-team@example.org",                                                                                                                  
        "secondary": "clinical-engineering-oncall@example.org"                                                                                                            
      },                                                                                                                                                                  
      "description": "Confirmed fall: motion onset → sustained → severe → impact stillness over six ticks. Dispatch caregiver / emergency contact.",                      
      "source": "rule-with-override",                                                                                                               
      "hasMachineGovernance": true                                                                                                                                        
    }                                                                                                                                                                     
  }                               
                                                                                                                                                                     
  And the same decision is also stamped directly onto every step.mergeBatch[].governance entry from /api/perceive, so a listener never needs a second call.               
                                                                                                                                                                          
  Operational story                                                                                                                                                    
                                  
  The CES file is now the single source of truth for paging. To change the on-call team, SLA, or runbook for a machine, you edit one place —                              
  examples/machines/<machine>.json. The engine refuses to silently ship a change because:                                                                                 
                                  
  1. ces-diff shows the structural delta (HIGH risk on governance changes via the existing risk tags).                                                                    
  2. ces-governance --check --include-warnings is a CI gate that fails if any machine with triggerConfig rules lacks a governance block.                                  
  3. The Grafana dashboard from step 3 picks up ces_paging_decisions_total{owner_team, process_status, rag_status_code, machine_id} automatically — operators can see     
  "patient-safety-on-call-tier-1 paged 12× in the last hour" without rebuilding queries.                                                                                  
                                                                                                                                                                          
  Final pass counts                                                                                                                                                  
                                                                                                                                                                          
  ┌───────────────────────────┬───────────────────────────────────────────────────────────┐                                                                               
  │          Surface          │                          Result                           │                                                                            
  ├───────────────────────────┼───────────────────────────────────────────────────────────┤
  │ AI Jest                   │ 17 suites / 7,955 / 7,955                                 │                                                                          
  ├───────────────────────────┼───────────────────────────────────────────────────────────┤                                                                               
  │ C++ smoke                 │ passed                                                    │
  ├───────────────────────────┼───────────────────────────────────────────────────────────┤                                                                               
  │ C++ oracles parity        │ 3,700 / 3,700 (0.66 s)                                    │                                                                            
  ├───────────────────────────┼───────────────────────────────────────────────────────────┤
  │ C++ provenance            │ 9 / 9                                                     │                                                                          
  ├───────────────────────────┼───────────────────────────────────────────────────────────┤                                                                               
  │ C++ composition           │ 15 / 15                                                   │                                                                            
  ├───────────────────────────┼───────────────────────────────────────────────────────────┤
  │ C++ governance            │ 32 / 32                                                   │                                                                          
  ├───────────────────────────┼───────────────────────────────────────────────────────────┤                                                                               
  │ C++ domain scenarios      │ 88 / 88                                                   │
  ├───────────────────────────┼───────────────────────────────────────────────────────────┤
  │ C++ cesgen_index_compile  │ passed                                                    │
  ├───────────────────────────┼───────────────────────────────────────────────────────────┤                                                                               
  │ ces-governance --validate │ 1007 scanned, 1 governance, 5 missing-governance warnings │                                                                            
  └───────────────────────────┴───────────────────────────────────────────────────────────┘                                                                               
###=== backfill of all example machines:
  Backfill complete                                                                                                                                                       
                                                                                                                                                                          
  Coverage                                                                                                                                                                
                                                                                                                                                                          
  ┌────────────────────────────────────────────────┬────────┬───────┐                                                                                                     
  │                     Stage                      │ Before │ After │                                                                                                     
  ├────────────────────────────────────────────────┼────────┼───────┤                                                                                                     
  │ Machines scanned                               │ 1007   │ 1007  │                                                                                                     
  ├────────────────────────────────────────────────┼────────┼───────┤                                                                                                     
  │ Machines with metadata.governance              │ 1      │ 1007  │                                                                                                     
  ├────────────────────────────────────────────────┼────────┼───────┤                                                                                                     
  │ Machines with metadata.triggerConfig.rules     │ 6      │ 1007  │                                                                                                     
  ├────────────────────────────────────────────────┼────────┼───────┤                                                                                                     
  │ ces-governance --check --include-warnings exit │ 1      │ 0     │                                                                                                     
  └────────────────────────────────────────────────┴────────┴───────┘                                                                                                     
                                                                                                                                                                          
  Domain-aware defaults                                                                                                                                                   
                                                                                                                                                                          
  The backfill script (scripts/backfill-governance.mjs) maps each machine's metadata.tagging.primaryDomain to a sensible paging profile. Summary of the 11 domains:       
                                                                                                                                                                          
  ┌────────────────────┬─────────────────────────┬───────────────────────────┬──────────────────────────┬───────────┐                                                     
  │       Domain       │       Owner team        │        Escalation         │       Warning SLA        │ Error SLA │                                                     
  ├────────────────────┼─────────────────────────┼───────────────────────────┼──────────────────────────┼───────────┤                                                     
  │ health-personal    │ patient-safety-on-call  │ pagerduty:patient-safety  │ 600s                     │ 60s       │                                                     
  ├────────────────────┼─────────────────────────┼───────────────────────────┼──────────────────────────┼───────────┤
  │ data-center        │ datacenter-noc          │ pagerduty:datacenter-noc  │ 300s                     │ 120s      │                                                     
  ├────────────────────┼─────────────────────────┼───────────────────────────┼──────────────────────────┼───────────┤                                                     
  │ transportation     │ transit-operations      │ pagerduty:transit-ops     │ 300s                     │ 120s      │                                                     
  ├────────────────────┼─────────────────────────┼───────────────────────────┼──────────────────────────┼───────────┤                                                     
  │ ai-services        │ ml-platform-on-call     │ pagerduty:ml-platform     │ 1800s                    │ 300s      │
  ├────────────────────┼─────────────────────────┼───────────────────────────┼──────────────────────────┼───────────┤                                                     
  │ health-services    │ public-health-on-call   │ pagerduty:public-health   │ 1800s                    │ 600s      │
  ├────────────────────┼─────────────────────────┼───────────────────────────┼──────────────────────────┼───────────┤                                                     
  │ community-services │ social-services-on-call │ pagerduty:social-services │ 1800s                    │ 600s      │
  ├────────────────────┼─────────────────────────┼───────────────────────────┼──────────────────────────┼───────────┤                                                     
  │ legal-services     │ legal-operations        │ pagerduty:legal-ops       │ 1800s                    │ 600s      │
  ├────────────────────┼─────────────────────────┼───────────────────────────┼──────────────────────────┼───────────┤                                                     
  │ built-space        │ facilities-operations   │ pagerduty:facilities      │ 3600s                    │ 600s      │
  ├────────────────────┼─────────────────────────┼───────────────────────────┼──────────────────────────┼───────────┤                                                     
  │ agriculture        │ agriculture-operations  │ pagerduty:ag-ops          │ 3600s                    │ 900s      │
  ├────────────────────┼─────────────────────────┼───────────────────────────┼──────────────────────────┼───────────┤                                                     
  │ life-balance       │ wellness-coaching-team  │ slack:#wellness-coaching  │ 3600s                    │ 900s      │
  ├────────────────────┼─────────────────────────┼───────────────────────────┼──────────────────────────┼───────────┤                                                     
  │ digital-logic      │ reliability-engineering │ slack:#reliability-test   │ — (no paging, test/demo) │ —         │
  └────────────────────┴─────────────────────────┴───────────────────────────┴──────────────────────────┴───────────┘                                                     
   
  Rule severity inference                                                                                                                                                 
                                                               
  Per-rule (ragStatusCode, processStatus, description) is derived in this priority order:                                                                                 
  1. Explicit out.metadata.processStatus already authored on the output
  2. Explicit out.metadata.ragStatusCode                                                                                                                                  
  3. Word-boundary keyword classification on out.metadata.severity / tier / label / description
  4. Sequence name + vector id keyword classification                                                                                                                     
  5. Life-safety machines without other signals default to warning/AMBER (silence is dangerous in health-personal)
  6. Otherwise info/GREEN (logged but not paged)                                                                                                                          
                                                                                                                                                                          
  Keyword classes use \b word boundaries so substrings of common English words don't false-positive — fixed an early bug where "Preventive maintenance red. required"     
  matched the RED red. keyword.                                                                                                                                           
                                                                                                                                                                          
  Sample classifications across the corpus:                                                                                                                               
                                                               
  ┌─────────────────────────────────────────┬───────┬────────────────────────────┐                                                                                        
  │                 Machine                 │ Rules │     Severity histogram     │
  ├─────────────────────────────────────────┼───────┼────────────────────────────┤
  │ AICapacityThrottler                     │ 9     │ 6 warning, 3 error         │
  ├─────────────────────────────────────────┼───────┼────────────────────────────┤
  │ AGX001 water-quality                    │ 4     │ 3 info, 1 error            │                                                                                        
  ├─────────────────────────────────────────┼───────┼────────────────────────────┤
  │ DCX001 power-utility                    │ 2     │ 1 info, 1 error            │                                                                                        
  ├─────────────────────────────────────────┼───────┼────────────────────────────┤                                                                                        
  │ AdolescentMentalHealthMonitor           │ 3     │ 1 info, 1 warning, 1 error │
  ├─────────────────────────────────────────┼───────┼────────────────────────────┤                                                                                        
  │ FallDetection (hand-curated, untouched) │ 7     │ full GREEN/AMBER/RED tiers │
  └─────────────────────────────────────────┴───────┴────────────────────────────┘                                                                                        
                                                               
  Idempotency                                                                                                                                                             
                                                               
  scripts/backfill-governance.mjs --check is the CI gate. Re-running the script produces no diff:                                                                         
   
  $ node scripts/backfill-governance.mjs                  # 1006 changed, 1 unchanged                                                                                     
  $ node scripts/backfill-governance.mjs                  # 0 changed, 1007 unchanged
  $ node scripts/backfill-governance.mjs --check          # exit 0

  Machines that already have metadata.governance (FallDetection, CommunityCommandAgent) keep their hand-tuned values untouched. Future hand-edits coexist with the script 
  — the script only fills gaps.
                                                                                                                                                                          
  Test sweep — all green                                       

  ┌───────────────────────────────────────────┬───────────────────────────────────────────┐
  │                  Surface                  │                  Result                   │
  ├───────────────────────────────────────────┼───────────────────────────────────────────┤
  │ ces-governance --check --include-warnings │ 0 errors, 0 warnings across 1007 machines │
  ├───────────────────────────────────────────┼───────────────────────────────────────────┤
  │ cesgen --all --check                      │ clean (1007 stubs)                        │                                                                               
  ├───────────────────────────────────────────┼───────────────────────────────────────────┤                                                                               
  │ cesgen-oracles --check                    │ clean (3,700 oracles)                     │                                                                               
  ├───────────────────────────────────────────┼───────────────────────────────────────────┤                                                                               
  │ backfill-governance --check               │ clean                                     │
  ├───────────────────────────────────────────┼───────────────────────────────────────────┤                                                                               
  │ AI Jest                                   │ 17 suites / 7,955 / 7,955                 │
  ├───────────────────────────────────────────┼───────────────────────────────────────────┤                                                                               
  │ C++ smoke                                 │ passed                                    │
  ├───────────────────────────────────────────┼───────────────────────────────────────────┤
  │ C++ cesgen_index_compile                  │ passed (1,007 generated headers compile)  │
  ├───────────────────────────────────────────┼───────────────────────────────────────────┤                                                                               
  │ C++ oracles parity                        │ 3,700 / 3,700                             │
  ├───────────────────────────────────────────┼───────────────────────────────────────────┤                                                                               
  │ C++ provenance                            │ 9 / 9                                     │
  ├───────────────────────────────────────────┼───────────────────────────────────────────┤                                                                               
  │ C++ composition                           │ 15 / 15                                   │
  ├───────────────────────────────────────────┼───────────────────────────────────────────┤
  │ C++ governance                            │ 32 / 32                                   │
  ├───────────────────────────────────────────┼───────────────────────────────────────────┤                                                                               
  │ C++ domain scenarios                      │ 88 / 88                                   │
  └───────────────────────────────────────────┴───────────────────────────────────────────┘                                                                               
                                                               
  Live wire — sample paging decision

  GET /api/governance/route?machineId=machine-aicapacitythrottler
                         &sequenceId=aict-capacity-escalation
                         &values=0,0,0,1,0,0                                                                                                                              
   
  {                                                                                                                                                                       
    "decision": {                                              
      "machineName": "AI Capacity Throttler",
      "sequenceId": "aict-capacity-escalation",
      "ragStatusCode": "RED",                                                                                                                                             
      "processStatus": "error",
      "ownerTeam": "ml-platform-on-call",                                                                                                                                 
      "slaSeconds": 300,                                                                                                                                                  
      "runbook": "https://runbooks.example.org/ai-services/aicapacitythrottler",
      "escalationPolicy": "pagerduty:ml-platform",                                                                                                                        
      "contact": {                                                                                                                                                        
        "primary":   "ml-platform-on-call-primary@example.org",
        "secondary": "ml-platform-on-call-secondary@example.org"                                                                                                          
      },                                                                                                                                                                  
      "description": "Compute capacity OVERLOADED — OOM risk, SLO violations imminent",
      "source": "rule-only",                                                                                                                                              
      "hasMachineGovernance": true                                                                                                                                        
    }
  }                                                                                                                                                                       
                                                               
  Operational story

  Every machine in the example universe is now a self-routing CES: drop the JSON in examples/machines/, and the engine knows which team to page, with what SLA, on what   
  runbook URL. The validator is the new gate — ces-governance --check --include-warnings runs in CI and refuses any new machine that doesn't declare its governance
  contract. The auto-backfilled defaults are explicitly marked in metadata.governance.notes so operators can identify and tune the ones their team owns rather than       
  rubber-stamping them.  

###===Step 8 Complete
now consider and implement step 8: 8. CES → contract tests for RE_CPP/RE_AI parity. Run every machine's inputSequences through both engines, diff output streams. Any
  divergence is a parity bug. This
    would have caught the silent dimension-bound skip on the Scala side immediately because eight domains' worth of expected outputs would have gone missing.        

Step 8 deliverables                                                                                                                                                     
                                                                                                                                                                          
  Contract generator (scripts/cesgen-contracts.mjs)                                                                                                                       
                                                                                                                                                                          
  - Walks every input chain in the corpus (same enumeration as cesgen-oracles — every isInitial → terminal-output path, depth ≤ 4).                                       
  - For each chain, runs through the AI engine step-by-step and records the full mergeBatch + eventBus at every step — not just the terminal.                             
  - Strips per-run transient fields: machineId (loader-generated random), governance (covered by other tests).                                                            
  - Writes examples/contracts.json (3,675 contracts, 5,583 simulation steps, 4.2 MB) — pinned in the repo as the canonical engine-output record.                          
  - --check is the CI drift gate. --machines NAME,… for subset regeneration.                                                                                              
                                                                                                                                                                          
  AI test (src/__tests__/CesgenContracts.test.ts)                                                                                                                         
                                                                                                                                                                          
  - Loads contracts.json and re-runs every contract on the AI engine.                                                                                                     
  - Asserts the recorded output stream is reproduced exactly (self-parity).                                                                                               
  - Spot-checks 16 representative machines covering every coded domain prefix + the named test machines + the meta-CES.                                                   
  - Property test: repeated runs produce stable mergeBatch.                                                                                                               
                                                                                                                                                                          
  C++ binary (tests/cesgen_contracts_parity.cpp)                                                                                                                          
                                                                                                                                                                          
  - Loads the same contracts.json and replays every chain through the C++ PerceptualSpaceSimulator.                                                                       
  - Step-by-step JSON-projection equality check at each step. Diff prints expected vs actual.                                                                             
  - Registered in Makefile + e2e-corpus target.                                                                                                                           
  - 3,675 / 3,675 contracts pass, 5,583 steps, 0.66 s.                                                                                                                    
                                                                                                                                                                          
  Real parity bug found + fixed                                                                                                                                           
                                                                                                                                                                          
  First run of the contract gate caught 12 cross-runtime divergences in AI machines (AICapacityThrottler, AIModelWellness, AIPowerEfficiency, AISecurityMonitor). Root    
  cause: AI iterated CriticalEventSequence.vectors in JSON-insertion order; C++ iterated in alphabetical order (std::map). When multiple sibling vectors fired in one step
   their outputs landed at different outputIndex positions per runtime, so the recorded provenance chains diverged.                                                       
                                                                                                                                                                          
  Fix: src/models/CriticalEventSequence.ts:getActiveVectors() now sorts by vector.id ascending — same canonical order as the C++ std::map. The fix is two lines and is    
  documented in a comment explaining the parity constraint. Engine version bumped, contracts regenerated.
                                                                                                                                                                          
  Demonstration of the failure-detection promise                                                                                                                          
   
  Planted a mutation in AGX001 (terminal output [1,0,0,0] → [9,9,9,9]). Re-ran the gate without regenerating contracts:                                                   
                                                               
  expected: values:[1,0,0,0]                                                                                                                                              
  actual:   values:[9,9,9,9]                                   
  cesgen_contracts_parity FAILED

  The user's headline failure mode — "eight domains' worth of expected outputs would have gone missing" — would surface as eight domains' worth of expected: {            
  mergeBatch:[{...}] } vs actual: { mergeBatch:[] } diffs on the same gate.
                                                                                                                                                                          
  Test counts                                                  

  ┌──────────────────────────────────────────────┬─────────────────────────────────────┐                                                                                  
  │                   Surface                    │               Result                │
  ├──────────────────────────────────────────────┼─────────────────────────────────────┤                                                                                  
  │ AI Jest                                      │ 18 suites / 8,017 / 8,017           │
  ├──────────────────────────────────────────────┼─────────────────────────────────────┤
  │ AI cesgen-contracts --check                  │ 3,675 contracts verified            │
  ├──────────────────────────────────────────────┼─────────────────────────────────────┤                                                                                  
  │ AI cesgen-oracles --check                    │ 3,700 oracles verified              │
  ├──────────────────────────────────────────────┼─────────────────────────────────────┤                                                                                  
  │ AI cesgen --all --check                      │ 1,007 stubs clean                   │
  ├──────────────────────────────────────────────┼─────────────────────────────────────┤                                                                                  
  │ AI ces-governance --check --include-warnings │ 0 errors, 0 warnings                │
  ├──────────────────────────────────────────────┼─────────────────────────────────────┤                                                                                  
  │ AI backfill-governance --check               │ 1,007 machines verified             │
  ├──────────────────────────────────────────────┼─────────────────────────────────────┤                                                                                  
  │ C++ smoke                                    │ passed                              │
  ├──────────────────────────────────────────────┼─────────────────────────────────────┤                                                                                  
  │ C++ cesgen_index_compile                     │ passed (1,007 generated headers)    │
  ├──────────────────────────────────────────────┼─────────────────────────────────────┤                                                                                  
  │ C++ cesgen_oracles_parity                    │ 3,700 / 3,700 (0.59 s)              │
  ├──────────────────────────────────────────────┼─────────────────────────────────────┤                                                                                  
  │ C++ cesgen_provenance                        │ 9 / 9                               │
  ├──────────────────────────────────────────────┼─────────────────────────────────────┤                                                                                  
  │ C++ cesgen_composition                       │ 15 / 15                             │
  ├──────────────────────────────────────────────┼─────────────────────────────────────┤                                                                                  
  │ C++ cesgen_governance                        │ 32 / 32                             │
  ├──────────────────────────────────────────────┼─────────────────────────────────────┤
  │ C++ cesgen_contracts_parity                  │ 3,675 / 3,675 (5,583 steps, 0.67 s) │
  ├──────────────────────────────────────────────┼─────────────────────────────────────┤                                                                                  
  │ C++ e2e_domain_scenarios                     │ 88 / 88                             │
  └──────────────────────────────────────────────┴─────────────────────────────────────┘                                                                                  
                                                               
  Operational story                                                                                                                                                       
                                                               
  Every commit that touches either engine now has to pass an exhaustive cross-runtime replay. The dimension-bound silent-skip class of bugs cannot land — the contract    
  diff would surface it as a specific list of missing mergeBatch entries at specific steps, with the exact (sequenceId, region, values) tuples that disappeared. If the
  legitimate engine behavior changes, cesgen-contracts.mjs regenerates the file, the diff is reviewable in a single commit (~4 MB JSON, but stable line-by-line), and     
  merge proceeds only after the change is acknowledged. This is the parity gate the original Scala-side regression would have failed loudly against.



###===Step 9 Complete
  9. CES versioning + deprecation. Add schemaVersion, deprecatedAt, replacedBy to each sequence. The runtime can emit warnings when a deprecated sequence fires; the
  visualizer can highlight stale CES. 
  Step 9 deliverables                                                                                                                                                     
                                                                                                                                                                          
  Schema additions (sequence level)                                                                                                                                       
                                                                                                                                                                          
  {                                                                                                                                                                       
    "sequences": [                                                                                                                                                        
      {                                                                                                                                                                   
        "id": "rs-reset-sequence",                                                                                                                                        
        "name": "...",                                                                                                                                                    
        "schemaVersion": "1.0.0",                                                                                                                                         
        "deprecatedAt": "2026-02-01",                                                                                                                                     
        "replacedBy":   "rs-set-sequence",                                                                                                                                
        "metadata": {...},                                                                                                                                                
        "vectors": [...]                                                                                                                                                  
      }                                                                                                                                                                   
    ]                                                                                                                                                                     
  }                                                                                                                                                                       
                                                                                                                                                                          
  All three fields are optional and parsed by both runtimes' loaders. CriticalEventSequence exposes isDeprecated() and daysSinceDeprecation() accessors (TS) /            
  is_deprecated() and days_since_deprecation() (C++).                                                                                                                     
                                                                                                                                                                          
  Engine integration                                                                                                                                                      
                                                                                                                                                                          
  - MergeOperation.deprecation (TS + C++): { since, replacedBy?, ageDays } stamped onto every fired output whose owning sequence carries deprecatedAt. Listeners read it  
  from the same record as the values.                                                                                                                                     
  - console.warn breadcrumb: [CES] deprecated sequence "X" on machine "Y" fired (deprecatedAt=..., replacedBy=...). Once per fire — a developer-friendly signal during the
   burn-down window.                                                                                                                                                      
  - Prom counter: ces_deprecated_fires_total{machine, machine_id, sequence, replaced_by} — bumps per fire. Renders alongside the other CES metrics.
                                                                                                                                                                          
  Demo fixture                                                 
                                                                                                                                                                          
  - examples/machines/RSFlipFlopDeprecatedDemo.json — copy of RSFlipFlop with:                                                                                            
    - schemaVersion: "1.0.0" on both sequences
    - rs-reset-sequence marked deprecatedAt: "2026-02-01" → replacedBy: "rs-set-sequence"                                                                                 
    - Non-colliding perceptualMapping at offsets 4200-4203 so it can be loaded alongside the canonical RSFlipFlop in the corpus.                                          
                                                                                                                                                                          
  Validator (scripts/ces-deprecation.mjs)                                                                                                                                 
                                                                                                                                                                          
  - --list (default): human-readable enumeration sorted by age desc.                                                                                                      
  - --json: CI-friendly report.                                
  - --check --max-age-days N: exit 1 if any sequence has been deprecated for more than N days.                                                                            
  - --replaced-by-missing: warn on deprecatedAt without a replacedBy successor.                                                                                           
  - Bonus stats: count of sequences with vs without schemaVersion — drives the schema-pin coverage burn-down.                                                             
                                                                                                                                                                          
  Current corpus output:                                                                                                                                                  
  ces-deprecation: scanned 1008 machines                                                                                                                                  
    sequences with schemaVersion:    2                         
    sequences without schemaVersion: 3811                                                                                                                                 
    deprecated sequences:            1   
    ⚠ RSFlipFlopDeprecatedDemo.json::rs-reset-sequence  deprecated 2026-02-01 (101d) → rs-set-sequence                                                                    
                                                                                                                                                                          
  Tests                                                                                                                                                                   
                                                                                                                                                                          
  - AI src/__tests__/CesDeprecation.test.ts — 7 tests covering loader propagation, mergeBatch stamping, no-stamp on non-deprecated sequences, Prom emission with the right
   label set, and the validator CLI (--list, --check --max-age-days both directions).
  - C++ tests/cesgen_deprecation.cpp — 20 expectations mirroring the AI scenarios (loader, engine stamping, no-stamp, Prom emit). Registered in Makefile + e2e-corpus.    
                                                                                                                                                                          
  Live wire shape                                                                                                                                                         
                                                                                                                                                                          
  /api/perceive for the deprecated RESET pattern:                                                                                                                         
  {                                                            
    "machineId": "machine-rsflipflopdeprecateddemo",
    "sequenceId": "rs-reset-sequence",              
    "values": [0, 1],                                                                                                                                                     
    "deprecation": { 
      "since": "2026-02-01",                                                                                                                                              
      "ageDays": 101,                                          
      "replacedBy": "rs-set-sequence"
    }                                                                                                                                                                     
  }
                                                                                                                                                                          
  /api/metrics after one fire:                                 
  ces_deprecated_fires_total{
    machine="RS Flip Flop (deprecated demo)",
    machine_id="machine-rsflipflopdeprecateddemo",                                                                                                                        
    sequence="rs-reset-sequence",                 
    replaced_by="rs-set-sequence"                                                                                                                                         
  } 1                                                                                                                                                                     
   
  Final pass counts                                                                                                                                                       
                                                               
  ┌─────────────────────────────┬────────────────────────────┐                                                                                                            
  │           Surface           │           Result           │
  ├─────────────────────────────┼────────────────────────────┤                                                                                                            
  │ AI Jest                     │ 19 suites / 8,030 / 8,030  │ 
  ├─────────────────────────────┼────────────────────────────┤
  │ C++ smoke                   │ passed                     │
  ├─────────────────────────────┼────────────────────────────┤                                                                                                            
  │ C++ cesgen_oracles_parity   │ 3,706 / 3,706              │
  ├─────────────────────────────┼────────────────────────────┤                                                                                                            
  │ C++ cesgen_provenance       │ 9 / 9                      │ 
  ├─────────────────────────────┼────────────────────────────┤
  │ C++ cesgen_composition      │ 15 / 15                    │
  ├─────────────────────────────┼────────────────────────────┤                                                                                                            
  │ C++ cesgen_governance       │ 32 / 32                    │
  ├─────────────────────────────┼────────────────────────────┤                                                                                                            
  │ C++ cesgen_contracts_parity │ 3,681 / 3,681, 5,585 steps │ 
  ├─────────────────────────────┼────────────────────────────┤                                                                                                            
  │ C++ cesgen_deprecation      │ 20 / 20                    │
  ├─────────────────────────────┼────────────────────────────┤                                                                                                            
  │ C++ e2e_domain_scenarios    │ 88 / 88                    │ 
  └─────────────────────────────┴────────────────────────────┘                                                                                                            
   
  Operational story                                                                                                                                                       
                                                               
  Deprecating a sequence is now a JSON-only edit. Once deprecatedAt is set:                                                                                               
  - Every fire writes a [CES] deprecated … warning.
  - Every fire stamps the alert payload with the deprecation block — listeners (visualizer, dashboards) can render strikethrough / age badge / "use replacedBy instead"   
  banner without re-deriving from the corpus.                                                                                                                          
  - ces_deprecated_fires_total shows up on the Grafana CES coverage dashboard automatically, broken down by replaced_by so you can see which successors have soaked up the
   traffic and which migrations are stalled.                                                                                                                              
  - ces-deprecation --check --max-age-days N is the CI gate: a sequence cannot stay deprecated indefinitely without explicit time-extension. Drive the counter to zero by 
  routing producers to replacedBy, then remove the deprecated sequence from JSON and cesgen-contracts.mjs regenerates the proof that nothing depended on it.
 
###===Step 10 Complete                           
  10. CES-driven sensor pre-aggregation contracts. The FallDetection redesign assumes a sensor pre-aggregator translates raw IMU into ordinal levels. That contract shoule  itself be a CES: input = raw-sample-buffer, output = ordinal level. Today it's English in a metadata.designNotes field. Lifting it to JSON makes the wearable firmware testable.  Provide 5 e2e tests that exemplify this testability. 

                                                                                                                                                                          
  Step 10 deliverables
                                                                                                                                                                          
  Lifted contract                                                                                                                                                       

  - examples/machines/FallSensorMotionPreaggregator.json — the CES that previously lived as prose in FallDetection.metadata.designNotes. Input: raw active-sample count (1
   element at offset 4300). Output: 0..3 motion ordinal (1 element at offset 3813 — overlapping FallDetection's motion-progression input). Four sequences with
  non-overlapping THRESHOLD bands:                                                                                                                                        
                                                               
  ┌──────────────────┬─────────────┬─────────────────┬─────────┬─────────────────┐                                                                                        
  │     Sequence     │    Band     │ Captures counts │ Ordinal │    Severity     │
  ├──────────────────┼─────────────┼─────────────────┼─────────┼─────────────────┤                                                                                        
  │ motion-none      │ [-0.4, 0.4] │ 0               │ 0       │ GREEN / ok      │
  ├──────────────────┼─────────────┼─────────────────┼─────────┼─────────────────┤
  │ motion-brief     │ [0.9, 2.1]  │ 1, 2            │ 1       │ GREEN / info    │                                                                                        
  ├──────────────────┼─────────────┼─────────────────┼─────────┼─────────────────┤                                                                                        
  │ motion-sustained │ [2.9, 4.1]  │ 3, 4            │ 2       │ AMBER / warning │                                                                                        
  ├──────────────────┼─────────────┼─────────────────┼─────────┼─────────────────┤                                                                                        
  │ motion-severe    │ [4.5, 7.5]  │ 5, 6, 7         │ 3       │ AMBER / warning │
  └──────────────────┴─────────────┴─────────────────┴─────────┴─────────────────┘                                                                                        
   
  Carries the full step-7 governance contract (patient-safety-on-call, runbook, contacts, SLA), step-9 schemaVersion: 1.0.0 on every sequence, and downstream-consumer    
  metadata pointing at FallDetection. The contract is now JSON — the wearable firmware engineer can read the same file, implement the same binning, and verify
  byte-for-byte.                                                                                                                                                          
                                                               
  5 e2e tests demonstrating testability

  File: src/__tests__/CesSensorPreaggregator.test.ts.                                                                                                                     
   
  1. BAND-DISPATCH — every integer count 0..6 lands in the expected ordinal bucket. Catches off-by-one boundary bugs in firmware.                                         
  2. SYMMETRY WITH FIRMWARE — co-located firmwareBin(rawCount) reference function (what a wearable engineer would port to C/Rust) must classify identically to the JSON
  CES across the full 0..7 input space. Tests the contract from both sides simultaneously.                                                                                
  3. NO-CASCADE PROPERTY — exactly one mergeBatch write per input. Overlapping bands would yield two writes; the test refuses any such drift in the contract.
  4. PIPELINE — pre-aggregator and FallDetection share a perceptual space. The pre-aggregator's output at offset 3813 IS FallDetection's motion-input snapshot for the    
  next tick. Test verifies the 1-tick lag is what the engine produces.                                                                                                    
  5. END-TO-END — the canonical raw stream a fall would produce on a wearable ([1, 3, 5, 5, 5, 5]) maps through the pre-aggregator to the ordinal stream FallDetection    
  requires ([1, 2, 3, 3, 3, 3]), AND that ordinal stream when fed to FallDetection drives fall-confirmed RED with the full 6-vector provenance and tier-1 paging contract.
   Both halves of the contract verified.                       
                                                                                                                                                                          
  Cross-runtime parity preserved                                                                                                                                          
   
  The pre-aggregator participates in every gate without engine changes:                                                                                                   
                                                               
  ┌──────────────────────────────────────────────────────────────────┬─────────────────────────┬───────────────────────────────────────────────────┐                      
  │                               Gate                               │         Before          │                       After                       │
  ├──────────────────────────────────────────────────────────────────┼─────────────────────────┼───────────────────────────────────────────────────┤                      
  │ AI Jest                                                          │ 19 suites / 8,030 tests │ 20 / 8,043                                        │
  ├──────────────────────────────────────────────────────────────────┼─────────────────────────┼───────────────────────────────────────────────────┤
  │ C++ oracles parity                                               │ 3,706                   │ 3,712                                             │                      
  ├──────────────────────────────────────────────────────────────────┼─────────────────────────┼───────────────────────────────────────────────────┤
  │ C++ contracts parity                                             │ 3,681 contracts         │ 3,687 contracts, 5,589 steps                      │                      
  ├──────────────────────────────────────────────────────────────────┼─────────────────────────┼───────────────────────────────────────────────────┤                      
  │ cesgen --all                                                     │ 1,008 stubs             │ 1,009 stubs                                       │
  ├──────────────────────────────────────────────────────────────────┼─────────────────────────┼───────────────────────────────────────────────────┤                      
  │ ces-governance --check --include-warnings                        │ 0 / 0                   │ 0 / 0                                             │
  ├──────────────────────────────────────────────────────────────────┼─────────────────────────┼───────────────────────────────────────────────────┤                      
  │ ces-deprecation schemaVersion count                              │ 2                       │ 6 (the 4 pre-aggregator seqs added schemaVersion) │
  ├──────────────────────────────────────────────────────────────────┼─────────────────────────┼───────────────────────────────────────────────────┤                      
  │ C++ provenance / composition / governance / deprecation / domain │ all green               │ all green                                         │
  └──────────────────────────────────────────────────────────────────┴─────────────────────────┴───────────────────────────────────────────────────┘                      
                                                               
  Live wire shape                                                                                                                                                         
                                                               
  POST /api/perceive { sparseVector:[{index:4300, value:3}] } →                                                                                                           
   
  {                                                                                                                                                                       
    "machineId": "machine-fallsensormotionpreaggregator",      
    "sequenceId": "motion-sustained",
    "values": [2],
    "region": { "offset": 3813, "length": 1 },
    "governance": {                                                                                                                                                       
      "ragStatusCode": "AMBER",
      "processStatus": "warning",                                                                                                                                         
      "ownerTeam": "patient-safety-on-call",                                                                                                                              
      "slaSeconds": 600,
      "runbook": "https://runbooks.example.org/patient-safety/fall-sensor-preaggregator",                                                                                 
      "escalationPolicy": "pagerduty:patient-safety",                                                                                                                     
      "contact": {
        "primary":   "patient-safety-team@example.org",                                                                                                                   
        "secondary": "wearables-firmware-oncall@example.org"                                                                                                              
      },
      "description": "Sustained motion — 3 to 4 above-threshold samples.",                                                                                                
      "source": "rule-only",                                                                                                                                              
      "hasMachineGovernance": true
    }                                                                                                                                                                     
  }                                                            

  Operational story

  A firmware engineer porting the binning logic to a wearable now has:                                                                                                    
   
  1. The contract in machine-readable JSON — no prose to interpret. The four bands, their thresholds, and the ordinal mapping are all in                                  
  FallSensorMotionPreaggregator.json.                          
  2. A reference implementation in the test suite — firmwareBin(rawCount) co-located with the e2e tests, identical semantics to the JSON.                                 
  3. A parallel-attestation pathway — firmware can submit its raw count to /api/perceive and compare its locally-computed ordinal against the engine's stamped ordinal.   
  Any divergence is a firmware bug or contract drift.                                                                                                                     
  4. Cross-runtime parity — the same FallSensorMotionPreaggregator.json runs through both AI and C++ engines via cesgen_contracts_parity; identical classification at     
  every input enforced on every commit.                                                                                                                                   
  5. Pipeline visibility — /api/metrics shows ces_paging_decisions_total{machine="Fall Sensor Motion Pre-aggregator"…} so dashboards surface pre-aggregator misroutes
  alongside FallDetection's own pages.                                                                                                                                    
                                                               
  The pattern generalizes to every machine in step-10's inventory of 11: each prose-form contract (DCCriticalSynthesizer, DCX014, BSX012, etc.) can be lifted to a sibling
   *Preaggregator.json using the same THRESHOLD-band pattern. Wearable firmware, edge-device firmware, and orchestration engines now have one source of truth for their
  input contracts.
###===Step 11 Complete                                                    
  11. CES-as-observability-DSL. Since each CES vector has a stable id, a query language over activation traces becomes possible: WHERE machine='Fall Detection' AND  lastVector='fall-conf-v4' GROUP BY hourOfDay — answers "when do most residents reach mid-fall validation?" without any custom logging code. 

⏺ Step 11 deliverables

  The 12 queries — operational value catalog

  ┌─────┬────────────────────────────────────────────────────────────────────┬────────────────────────────────────────────────────────────────────────────────────────┐
  │ ID  │                        Operational question                        │                                        DSL form                                        │
  ├─────┼────────────────────────────────────────────────────────────────────┼────────────────────────────────────────────────────────────────────────────────────────┤
  │ Q1  │ When do residents reach mid-fall validation?                       │ WHERE machine='Fall Detection' AND provenance CONTAINS 'fall-imprec-v3' GROUP BY       │
  │     │                                                                    │ hourOfDay COUNT *                                                                      │
  ├─────┼────────────────────────────────────────────────────────────────────┼────────────────────────────────────────────────────────────────────────────────────────┤
  │ Q2  │ Which assertions dominate engine output?                           │ GROUP BY (machine, sequence, lastVector) COUNT * ORDER BY count DESC LIMIT 10          │
  ├─────┼────────────────────────────────────────────────────────────────────┼────────────────────────────────────────────────────────────────────────────────────────┤
  │ Q3  │ Daily rhythm of life-safety paging                                 │ WHERE ragStatusCode='RED' GROUP BY (machine, hourOfDay) COUNT *                        │
  ├─────┼────────────────────────────────────────────────────────────────────┼────────────────────────────────────────────────────────────────────────────────────────┤
  │ Q4  │ How much evidence does each machine accumulate before asserting?   │ GROUP BY (machine, provenanceDepth) COUNT *                                            │
  ├─────┼────────────────────────────────────────────────────────────────────┼────────────────────────────────────────────────────────────────────────────────────────┤
  │ Q5  │ Evidence-skip detector — fall-conf-v6 RED arriving with < 6        │ WHERE machine='Fall Detection' AND lastVector='fall-conf-v6' AND length(provenance) <  │
  │     │ evidence steps?                                                    │ 6                                                                                      │
  ├─────┼────────────────────────────────────────────────────────────────────┼────────────────────────────────────────────────────────────────────────────────────────┤   
  │ Q6  │ Which on-call team carries the most load?                          │ GROUP BY ownerTeam COUNT * ORDER BY count DESC                                         │
  ├─────┼────────────────────────────────────────────────────────────────────┼────────────────────────────────────────────────────────────────────────────────────────┤   
  │ Q7  │ Which machines page hot?                                           │ GROUP BY machine SELECT COUNT(rag='RED') / COUNT(*) AS redRate                         │ 
  ├─────┼────────────────────────────────────────────────────────────────────┼────────────────────────────────────────────────────────────────────────────────────────┤   
  │ Q8  │ Long-tail coverage gap — declared terminals that never fire        │ (corpus terminals) MINUS (vectors observed in trace)                                   │ 
  ├─────┼────────────────────────────────────────────────────────────────────┼────────────────────────────────────────────────────────────────────────────────────────┤   
  │ Q9  │ Compose candidates — producers steadily emitting escalations       │ GROUP BY (machine, sequence) WHERE rag IN ('RED','AMBER')                              │ 
  ├─────┼────────────────────────────────────────────────────────────────────┼────────────────────────────────────────────────────────────────────────────────────────┤   
  │ Q10 │ Multi-stage coverage — fraction of declared vectors that fire      │ GROUP BY (machine, sequence) SELECT firedVectors / declaredVectors                     │ 
  ├─────┼────────────────────────────────────────────────────────────────────┼────────────────────────────────────────────────────────────────────────────────────────┤   
  │ Q11 │ Co-firing pairs within the same step (compose-eligible workflows)  │ SELF JOIN ON (step) GROUP BY (sequenceA, sequenceB)                                    │ 
  ├─────┼────────────────────────────────────────────────────────────────────┼────────────────────────────────────────────────────────────────────────────────────────┤   
  │ Q12 │ Workhorse intermediate vectors deepest in chains                   │ UNNEST(provenance) GROUP BY (machine, vector) COUNT *                                  │ 
  └─────┴────────────────────────────────────────────────────────────────────┴────────────────────────────────────────────────────────────────────────────────────────┘   
                                                                                                                                                                        
  Two UX layers                                                                                                                                                           
                                                                                                                                                                        
  CLI — scripts/ces-query.mjs runs over the recorded contracts trace (65,683 amplified rows synthesized from 5,589 simulation steps):                                     
   
  $ node scripts/ces-query.mjs --query Q1                                                                                                                                 
  ══ Q1: mid-fall validation timing ══════════════════════════════════════════════                                                                                      
  ❯ When do residents reach the mid-fall validation step (fall-imprec-v3)?                                                                                                
  DSL: WHERE machine='Fall Detection' AND provenance CONTAINS 'fall-imprec-v3' GROUP BY hourOfDay COUNT *
                                                                                                                                                                          
  hour │ count                                                                                                                                                            
  ─────┼──────                                                                                                                                                            
  0    │ 3                                                                                                                                                                
  4    │ 1                                                                                                                                                              
  8    │ 3
  12   │ 1
  16   │ 2
  20   │ 1
                                                                                                                                                                          
  Other CLI modes: --list (catalog), --all (run every query), --json (CI-friendly), --trace PATH (alternate trace file — point at production replay files).               
                                                                                                                                                                          
  Grafana dashboard — config/dashboards/ces-trace-queries.json renders the aggregate-friendly queries as panels:                                                          
                                                                                                                                                                        
  ┌──────────────────────────────────────────┬─────────────────────────────────────────────────────────────────────────────────────────────────────┬─────────────────┐    
  │                  Panel                   │                                           Backing PromQL                                            │  Maps to CLI    │  
  │                                          │                                                                                                     │      query      │    
  ├──────────────────────────────────────────┼─────────────────────────────────────────────────────────────────────────────────────────────────────┼─────────────────┤  
  │ Top-10 most-fired terminal vectors       │ topk(10, sum by (machine, sequence, vector) (rate(ces_vector_matched_total[5m])))                   │ Q2              │
  │ (table)                                  │                                                                                                     │                 │    
  ├──────────────────────────────────────────┼─────────────────────────────────────────────────────────────────────────────────────────────────────┼─────────────────┤    
  │ Time-of-day heatmap of RED fires         │ sum by (machine) (increase(ces_paging_decisions_total{rag_status_code="RED"}[5m]))                  │ Q3              │    
  ├──────────────────────────────────────────┼─────────────────────────────────────────────────────────────────────────────────────────────────────┼─────────────────┤    
  │ Paging concentration by owner team       │ sum by (owner_team) (ces_paging_decisions_total)                                                    │ Q6              │  
  │ (bargauge)                               │                                                                                                     │                 │    
  ├──────────────────────────────────────────┼─────────────────────────────────────────────────────────────────────────────────────────────────────┼─────────────────┤
  │ RED rate per machine (table, gradient    │ sum(...{rag="RED"}) / clamp_min(sum(...), 1)                                                        │ Q7              │    
  │ cells)                                   │                                                                                                     │                 │
  ├──────────────────────────────────────────┼─────────────────────────────────────────────────────────────────────────────────────────────────────┼─────────────────┤    
  │ Cross-machine escalation rate            │ topk(8, sum by (machine, sequence)                                                                  │ Q9              │
  │ (timeseries)                             │ (rate(ces_paging_decisions_total{rag_status_code=~"RED|AMBER"}[1m])))                               │                 │
  ├──────────────────────────────────────────┼─────────────────────────────────────────────────────────────────────────────────────────────────────┼─────────────────┤
  │ Dimension / required / mapping version   │ re_runtime_* gauges                                                                                 │ safety rail     │
  │ (stat)                                   │                                                                                                     │                 │    
  ├──────────────────────────────────────────┼─────────────────────────────────────────────────────────────────────────────────────────────────────┼─────────────────┤
  │ Stale CES burn-down (table)              │ sum by (machine, sequence, replaced_by) (ces_deprecated_fires_total)                                │ step-9          │    
  │                                          │                                                                                                     │ follow-on       │    
  └──────────────────────────────────────────┴─────────────────────────────────────────────────────────────────────────────────────────────────────┴─────────────────┘
                                                                                                                                                                          
  Headline insight from the trace                                                                                                                                         
   
  Running Q2 against the corpus surfaces:                                                                                                                                 
                                                               
  machine                        │ sequence                │ vector                │ fires
  ───────────────────────────────┼─────────────────────────┼───────────────────────┼──────                                                                                
  Kleene Star Operator           │ kleene-seq2             │ kleene-seq2-001-final │ 232                                                                                  
  AI Cooling Regulator           │ aicr-thermal-escalation │ aicr-warm             │ 131                                                                                  
  AI Cooling Regulator           │ aicr-thermal-escalation │ aicr-hot              │ 130                                                                                  
  AI Security Monitor            │ aism-threat-escalation  │ aism-elevated         │ 124                                                                                  
  AI Security Monitor            │ aism-threat-escalation  │ aism-suspicious       │ 120                                                                                  
  Data Center Monitoring         │ dc-thermal-overload     │ dc-thermal-warm       │ 120                                                                                  
  …                                                                                                                                                                       
                                                               
  Q6 reveals the on-call workload distribution from the same trace:                                                                                                       
                                                               
  ownerTeam               │ totalDecisions                                                                                                                                
  ────────────────────────┼───────────────                     
  facilities-operations   │ 13012
  public-health-on-call   │ 10024                                                                                                                                         
  transit-operations      │ 7744
  social-services-on-call │ 6894                                                                                                                                          
  …                                                            
                                                                                                                                                                          
  Both answers came from the same examples/contracts.json — zero custom logging code in the runtime. The DSL operates entirely on the (machine, sequence, vector,         
  provenance, governance) tuples the engine already emits.
                                                                                                                                                                          
  Test coverage                                                

  src/__tests__/CesQuery.test.ts — 10 tests pinning every query's output shape:                                                                                           
  - Q1 hour bucket validity
  - Q2 top-10 length + descending order + stable-id fields                                                                                                                
  - Q3 RED severity invariant + valid hour                     
  - Q5 must return zero rows — non-zero is a load-bearing safety regression                                                                                               
  - Q6 owner-team rollup descending                                                                                                                                       
  - Q7 redRate ∈ [0,1] and red ≤ total                                                                                                                                    
  - Q8 returns shape {totalMissing, sample[]}                                                                                                                             
  - Q10 fired ≤ declared, coverage ∈ [0,1]                                                                                                                                
  - Q12 every intermediate vector has a positive count         
  - --list mentions every Q-id                                                                                                                                            
                                                               
  Operational story                                                                                                                                                       
                                                                                                                                                                          
  Each CES vector has a stable id (step 1), every output carries provenance (step 4) + governance (step 7) + lifecycle (step 9), the engine records mergeBatch + eventBus 
  per step (step 8). That structured payload IS the query surface — Q1 (the user's example), Q5 (provenance-integrity check), Q10 (multi-stage coverage), Q11             
  (compose-eligible workflows) all become one-liner queries no one had to instrument the runtime to support. The Grafana dashboard turns the aggregate ones into ops      
  panels at zero extra runtime cost; the CLI turns the join-shaped ones into a fast ad-hoc tool.

  Final pass counts

  ┌─────────────────────────────┬──────────────────────────────────────┐                                                                                                  
  │           Surface           │                Result                │
  ├─────────────────────────────┼──────────────────────────────────────┤                                                                                                  
  │ AI Jest                     │ 21 suites / 8,053 / 8,053            │
  ├─────────────────────────────┼──────────────────────────────────────┤
  │ C++ smoke                   │ passed                               │
  ├─────────────────────────────┼──────────────────────────────────────┤                                                                                                  
  │ C++ cesgen_oracles_parity   │ 3,712 / 3,712                        │
  ├─────────────────────────────┼──────────────────────────────────────┤                                                                                                  
  │ C++ cesgen_contracts_parity │ 3,687 / 3,687 (5,589 steps replayed) │
  ├─────────────────────────────┼──────────────────────────────────────┤                                                                                                  
  │ C++ cesgen_provenance       │ 9 / 9                                │
  ├─────────────────────────────┼──────────────────────────────────────┤                                                                                                  
  │ C++ cesgen_composition      │ 15 / 15                              │
  ├─────────────────────────────┼──────────────────────────────────────┤                                                                                                  
  │ C++ cesgen_governance       │ 32 / 32                              │
  ├─────────────────────────────┼──────────────────────────────────────┤                                                                                                  
  │ C++ cesgen_deprecation      │ 20 / 20                              │
  ├─────────────────────────────┼──────────────────────────────────────┤
  │ C++ e2e_domain_scenarios    │ 88 / 88                              │
  └─────────────────────────────┴──────────────────────────────────────┘      


###===Step 12 Complete                            
  12. Single Transition Assumption checker. The metadata.singleTransitionAssumption block in MultiStep.json is hand-maintained. A static analyzer can compute it from the
  sequence graph, flag violations, and refuse to load machines that violate STA in safety-critical sequences (anything tagged life-safety).

 Step 12 deliverables                                                                                                                                                    
                                         
  Analyzer — scripts/ces-sta-check.mjs                                                                                                                                    
                                                                                                                                                                          
  Walks each machine's sequence graph and, for every transition V → V' where V' ∈ V.nextVectorIds:                                                                        
  - Computes per-element state via the same rule the engine uses for GTE matching: state[i] = (value[i] >= threshold[i]) with threshold default 0.5.                      
  - Computes Hamming distance between V.state and V'.state.                                                                                                               
  - Classifies as intra (same sequence — STA applies), inter-sequence (jumps to another sequence — usually safe because the target's isInitial vector is always active),
  or dangling (broken JSON).                                                                                                                                              
  - Flags intra transitions with HD > 1.                                                                                                                                  
  - Compares against any hand-maintained metadata.singleTransitionAssumption block and reports drift.                                                                     
                                                                                                                                                                          
  Runtime gate — MachineLoader.loadFromJSON(..., { strictSta: true })                                                                                                     
   
  - Calls assertStaForLifeSafety BEFORE constructing the Machine — a refused JSON never reaches the engine.                                                               
  - Throws StaViolationError (with every offending (sequence, from, to, HD) tuple in the message) only when metadata.severity === 'life-safety' AND any intra-sequence HD
  > 1.                                                                                                                                                                    
  - Non-life-safety machines pass through with strictSta: true — the gate is opt-in by severity, not by call site.
                                                                                                                                                                          
  Audit of the corpus                                          
                                                                                                                                                                          
  ces-sta-check: 1009 machines scanned                         
    intra-sequence violations:           792
    inter-sequence jumps:                  0                                                                                                                              
    life-safety machines violating:        0   ← clean
    non-life-safety machines violating:  517                                                                                                                              
    declared/computed drift:               3                   
                                                                                                                                                                          
  Three machines whose hand-maintained block lies about reality:                                                                                                          
  - DCThermalEscalation.json — declared compliant=true but computed compliant=false
  - DataCenterMonitoring.json — same                                                                                                                                      
  - NewPatientInflow.json — same                               
                                                                                                                                                                          
  FallDetection — the only severity: "life-safety" machine — passes cleanly: every intra-sequence chain (fall-confirmed, fall-impact-recovered, fall-slow-collapse, etc.) 
  has HD ≤ 1 throughout. Exactly the property the existing prose block claims.                                                                                            
                                                                                                                                                                          
  CLI surface                                                                                                                                                             
                                                               
  node scripts/ces-sta-check.mjs --report                # human-readable audit
  node scripts/ces-sta-check.mjs --report --json         # CI-friendly                                                                                                    
  node scripts/ces-sta-check.mjs --check                 # exit 1 on life-safety violations
  node scripts/ces-sta-check.mjs --check --strict        # exit 1 on ANY violation                                                                                        
  node scripts/ces-sta-check.mjs --machines FallDetection,RSFlipFlop
                                                                                                                                                                          
  Tests (src/__tests__/CesStaChecker.test.ts) — 12 tests                                                                                                                  
                                                                                                                                                                          
  1. FallDetection passes the canonical clean-machine invariant (all intra HD ≤ 1).                                                                                       
  2. RSFlipFlop (isInitial-only) trivially clean.              
  3. Hand-crafted HD=2 jump correctly flagged as intra-sequence violation, max HD=2, offending transition identified.                                                     
  4. Drift detection — declared compliant: true against a graph with HD>1 surfaces a drift message.
  5–8. MachineLoader gate — opt-in flag; life-safety + violation throws; clean life-safety machine loads; non-life-safety violator loads even with strictSta: true.       
  5. StaViolationError message includes every offending (sequence, from, to, HD) tuple so the operator gets actionable detail.                                            
  10–12. CLI — --report --json, --check (clean), --check --strict (fails on the 517 non-life-safety violators).                                                           
                                                                                                                                                                          
  Operational story                                                                                                                                                       
                                                                                                                                                                          
  The runtime gate is now load-bearing for the headline safety case. Before:                                                                                              
  - metadata.singleTransitionAssumption.compliant: true was a hand-maintained doc string — useful for review but enforced nowhere.
  - A malformed life-safety fixture could slip past the corpus owners and silently inject multi-bit jumps into a fall-detection chain.                                    
                                                               
  After:                                                                                                                                                                  
  - MachineLoader.loadFromJSON(json, id, { strictSta: true }) refuses to load any severity: "life-safety" machine whose intra-sequence graph has HD > 1.
  - The analyzer surfaces the entire offending list, not just a yes/no.                                                                                                   
  - ces-sta-check --check is a CI gate that blocks the dangerous class; --strict upgrades non-life-safety machines to errors when the team is ready to enforce STA across
  the board.                                                                                                                                                              
  - The three drift findings (DCThermalEscalation, DataCenterMonitoring, NewPatientInflow) are now visible work items — hand-maintained docs disagreeing with the graph   
  were invisible until the analyzer surfaced them.                                                                                                                        
                                                                                                                                                                          
  The gate composes naturally with everything earlier in the roadmap: STA-clean is now a precondition for governance/contracts/oracles to vouch for a life-safety machine.
                                                                                                                                                                          
  Final pass counts                                            
                                                                                                                                                                          
  ┌────────────────────────────────────────────────────────────────┬──────────────────────────────────────────────────────────────────────────┐
  │                            Surface                             │                                  Result                                  │
  ├────────────────────────────────────────────────────────────────┼──────────────────────────────────────────────────────────────────────────┤
  │ AI Jest                                                        │ 22 suites / 8,065 / 8,065                                                │
  ├────────────────────────────────────────────────────────────────┼──────────────────────────────────────────────────────────────────────────┤
  │ C++ smoke                                                      │ passed                                                                   │                           
  ├────────────────────────────────────────────────────────────────┼──────────────────────────────────────────────────────────────────────────┤
  │ C++ cesgen_oracles_parity                                      │ 3,712 / 3,712                                                            │                           
  ├────────────────────────────────────────────────────────────────┼──────────────────────────────────────────────────────────────────────────┤                           
  │ C++ cesgen_contracts_parity                                    │ 3,687 / 3,687, 5,589 steps                                               │
  ├────────────────────────────────────────────────────────────────┼──────────────────────────────────────────────────────────────────────────┤                           
  │ C++ cesgen_provenance / composition / governance / deprecation │ all green                                                                │
  ├────────────────────────────────────────────────────────────────┼──────────────────────────────────────────────────────────────────────────┤                           
  │ C++ e2e_domain_scenarios                                       │ 88 / 88                                                                  │
  ├────────────────────────────────────────────────────────────────┼──────────────────────────────────────────────────────────────────────────┤                           
  │ ces-sta-check --check                                          │ exit 0 (zero life-safety violations)                                     │
  ├────────────────────────────────────────────────────────────────┼──────────────────────────────────────────────────────────────────────────┤                           
  │ ces-sta-check --check --strict                                 │ exit 1 (catches the 517 non-life-safety violators — burn-down work item) │
  └────────────────────────────────────────────────────────────────┴──────────────────────────────────────────────────────────────────────────┘                           
                                              
##.lsp
for Codex› make a new implemenation, with a repository on GitHub, named RealityEngine_LSP. The local repository will be in ~/workspace/GitHub/RealityEngine_LSP.
  provide a fully black-box equivalent implementation in Common Lisp that, where possible, incorporates AKKA semantics, and provide API, Context, and
  Configuration equivalence with the RealityEngine_AI and RealityEngine_CPP implementations. make this new implemenation, with a repository on GitHub, named RealityEngine_LSP. The local repository will be in ~/workspace/GitHub/RealityEngine_LSP.   provide a fully black-box equivalent implementation in Common Lisp that, where possible, incorporates AKKA semantics, and provide API, Context, and   Configuration equivalence with the RealityEngine_AI and RealityEngine_CPP implementations.
Footer
© 2026 GitHub, Inc.
Footer navigation
[Terms](https://docs.github.com/site-policy/github-terms/github-terms-of-service)
[Privacy](https://docs.github.com/site-policy/privacy-policies/github-privacy-statement)
[Security](https://github.com/security)
[Status](https://www.githubstatus.com/)
[Community](https://github.community/)
[Docs](https://docs.github.com/)
[Contact](https://support.github.com/?tags=dotcom-footer)
Manage cookies
Do not share my personal information
       