• Recommended Hook
  The right place to hook MQTT is the Perception Engine, not the Reality Engine.

  Reason: RE already expects an assembled perceptual vector via /api/perceive; PE already owns source registration, sensor updates, vector assembly, TTL, and
  push cadence. MQTT is just another PE input transport.

  Current best-fit surfaces:

  - _CPP PE: include/reality/reality.hpp:478, PerceptionEngine::update_sensor_value, assemble_vector, /api/signals, /api/sensors/:sensorId, /api/sources, /
    api/push.
  - _LSP PE mirrors this concept in /Users/johnt/workspace/GitHub/RealityEngine_LSP/src/perception.lisp:3 and /Users/johnt/workspace/GitHub/RealityEngine_LSP/
    src/perception-service.lisp:178.
  - _AI RE already accepts dense/sparse/domain vectors at /api/perceive, but does not look like the primary source-management layer.

  So the first implementation should be:

  MQTT broker -> MQTT adapter inside PE -> PE sensor source table -> PE assemble_vector -> POST /api/perceive -> RE

  Do not initially wire MQTT directly to RE. That bypasses TTL, source identity, sensor typing, and future mapping governance.

  Current Model
  The _CPP PE already has the right abstraction:

  SourceConfig has:

  - kind == "sensor"
  - sensorId
  - region { offset, length }
  - lastValue
  - lastUpdated
  - ttlMs

  Assembly behavior:

  - PerceptionEngine::assemble_vector() overlays active source values into their configured vector ranges.
  - Sensor values expire to zero after TTL in _CPP.
  - /api/signals can create/update sensor sources and optionally triggerPush.
  - /api/push sends the assembled vector into RE.

  That means MQTT should mostly call the same internal operation as /api/signals, not invent a parallel path.

  Mapping Contract
  The missing piece is not transport; it is a durable mapping registry.

  Introduce a PE config file, for example:

  {
    "mqtt": {
      "brokerUrl": "mqtt://localhost:1883",
      "clientId": "realityengine-pe",
      "subscriptions": [
        {
          "topic": "building/+/room/+/iaq",
          "sensorIdTemplate": "iaq:${topic.1}:${topic.3}",
          "nameTemplate": "IAQ ${topic.1}/${topic.3}",
          "region": { "offset": 1967, "length": 4 },
          "ttlMs": 30000,
          "payload": {
            "type": "json",
            "fields": [
              { "path": "$.temperature_f", "normalize": { "type": "range", "min": 55, "max": 95, "invert": false } },
              { "path": "$.pm25", "normalize": { "type": "range", "min": 0, "max": 150, "invert": true } },
              { "path": "$.structural_alarm", "normalize": { "type": "boolean" } },
              { "path": "$.utility_status", "normalize": { "type": "enum", "ok": 1, "risk": 0.5, "shutoff": 0 } }
            ]
          },
          "push": { "mode": "debounced", "intervalMs": 500 }
        }
      ]
    }
  }

  The mapping rule should produce a SourceConfig sensor and update lastValue. The region.length must equal the produced vector length.

  How To Map Specific MQTT Patterns
  Use this hierarchy:

  1. Topic pattern identifies the source family.
     Example: building/42/room/17/iaq.
  2. Captures become identity.
     Example: sensorId = iaq:42:17.
  3. Payload fields become normalized vector dimensions.
     Example: [temp_stability_norm, air_quality_norm, structural_safety_norm, utility_reliability_norm].
  4. Region comes from an explicit mapping registry, ideally aligned with machine metadata:
      - perceptualMapping.input.offset
      - perceptualMapping.input.length
      - metadata.sensorNormalization
      - metadata.inputSemantics
  5. PE owns freshness.
     If MQTT stops, TTL expires and PE emits zeros or a configured stale vector.

  This matches existing machines like HomeEnvironmentSafetyMonitor, whose input range is [1967:1971] and whose metadata already describes four normalized
  sensor dimensions.

  Roadmap

  1. Add a generic MQTT client module to PE.
      - _CPP: likely MqttBridge owned by PerceptionService.
      - _LSP: equivalent actor/service loop later, after _CPP proves the contract.
      - Keep MQTT optional and disabled unless config/env is present.
  2. Define mqtt-mappings.json.
      - Topic filters.
      - Sensor ID templates.
      - Region mappings.
      - Payload extraction rules.
      - Normalization rules.
      - TTL, QoS, retained-message policy, push mode.
  3. Reuse the existing sensor path.
      - MQTT message resolves to {sensorId, region, values, ttlMs}.
      - Internally call the same logic as /api/signals.
      - Do not special-case MQTT downstream.
  4. Add validation.
      - Region length equals transformed value count.
      - Values are finite.
      - Values clamp to [0,1].
      - Warn or reject overlapping regions unless explicitly allowed.
  5. Add push policy.
      - Start with debounced push after MQTT update.
      - Also support manual /api/push.
      - Avoid pushing on every broker message under high-rate telemetry.
  6. Add observability.
      - /api/mqtt/status
      - /api/mqtt/mappings
      - per-topic counters: received, mapped, rejected, stale, lastError.
      - expose source freshness in /api/sources.
  7. Add tests.
      - Mapping parser tests.
      - JSON payload extraction tests.
      - normalization tests.
      - MQTT adapter test using a fake in-process message dispatcher before adding broker integration tests.
  8. Bring _LSP to parity.
      - _LSP currently has source/sensor shape, but its sensor TTL behavior is weaker than _CPP.
      - First align TTL/source behavior, then port the mapping contract.

  Important Design Rule
  MQTT topics should not directly encode RE vector offsets long-term. Use a mapping registry as the authority. Topics describe the outside world; PE mappings
  decide how that world projects into perceptual space.

==== Result ====
 Summary                                                                                                                                                                 
                                                                                                                                                                          
  Uniform /api/metrics Prometheus coverage across all three runtimes                                                                                                      
                                                                                                                                                                          
  ┌──────┬─────────┬───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┐  
  │ Repo │ Commit  │                                                                      Change                                                                       │  
  ├──────┼─────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┤  
  │ _AI  │ edd524b │ CesCoverageRegistry.toPrometheusText accepts baseLabels; route handler passes runtime="ai". Adds LSP scrape job to config/prometheus.yml. New     │  
  │      │         │ cross-runtime-parity.json dashboard.                                                                                                              │  
  ├──────┼─────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┤  
  │ _CPP │ c22d528 │ to_prometheus_text accepts baseLabels; server passes {{"runtime","cpp"}}. New prom_labels_v helper; legacy prom_labels overload removed.          │  
  ├──────┼─────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┤  
  │ _LSP │ d84a2bc │ New CES coverage counters on reality-state; record-machine-coverage / record-merge-coverage bump on each step; new prometheus-text-of emitter     │  
  │      │         │ mirrors AI byte-for-byte with runtime="lsp"; mounted at GET /api/metrics.                                                                         │  
  └──────┴─────────┴───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┘  
                                                                                                                                                                          
  Metric names emitted by all three (identical labels + types):                                                                                                           
  - Gauges: ces_machines_total, ces_sequences_total, ces_vectors_total, ces_unfired_sequences, ces_unfired_vectors, ces_machine_sequence_count, ces_machine_vector_count, 
  ces_registry_uptime_seconds, re_runtime_dimension, re_runtime_required_dimension, re_runtime_mapping_version                                                            
  - Counters: ces_vector_matched_total, ces_vector_activated_total, ces_sequence_outputs_total, ces_machine_steps_total, ces_paging_decisions_total,                      
  ces_deprecated_fires_total                                                                                                                                              
                                                                                                                                                                          
  Deploy config (RealityEngine_AI/config/):                                                                                                                               
  - prometheus.yml — three scrape jobs (reality-engine-ai on host:3000, reality-engine-cpp on host:3299, reality-engine-lsp on host:3199), each with runtime external     
  label as belt-and-braces backup to the in-metric label.                                                                                                                 
  - dashboards/cross-runtime-parity.json — new Grafana dashboard with a runtime templating variable and 10 panels: machine/sequence/vector counts, vector-match rate,
  sequence-output rate, paging-decisions-per-minute, deprecated-fires-per-minute, unfired sequences, perceptual-space dimension, paging-by-team×runtime table. All panels 
  group by runtime so semantic drift between AI/CPP/LSP appears as visual separation.                                                                                     
   
  Tests:                                                                                                                                                                  
  - _AI: 23 suites / 8085 tests pass                        
  - _CPP: smoke + STA + cesgen_* + e2e binaries all pass                                                                                                                  
  - _LSP: core tests + new Prom emission assertions pass
                                                                                                                                                                          
  Existing dashboard ces-coverage.json already used runtime=~"$runtime" filters, so LSP appears in its dropdown automatically.                                            
    

Roadmap summary — what shipped                                                                                                                                          
   
  ┌──────────────────────┬───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┬────────┐
  │         Item         │                                                               Where                                                               │ Status │
  ├──────────────────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┼────────┤
  │ 2.                   │ _CPP include/reality/mqtt_mapping.hpp + src/mqtt_mapping.cpp + config/mqtt-mappings.example.json — topic filters (+/#), sensor-id │        │
  │ mqtt-mappings.json   │  templates with {n} captures, region, extract rules (csv-float / json pointer / raw / single-float), normalize rules (passthrough │ ✅     │
  │ schema               │  / minmax / linear + clamp), TTL, QoS, retained-message policy, push mode.                                                        │        │
  ├──────────────────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┼────────┤
  │ 3. Reuse the sensor  │ Bridge resolves {sensorId, region, values, ttlMs} per message and feeds PerceptionService::feed_mqtt_signal — same                │ ✅     │
  │ path                 │ engine.update_sensor_value/add_source calls as POST /api/signals. Nothing downstream knows MQTT is involved.                      │        │
  ├──────────────────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┼────────┤
  │ 4. Validation        │ Length-mismatch rejected (region.length != transformed count), NaN/Inf rejected, optional [0,1] clamp, overlap warnings unless    │ ✅     │
  │                      │ MQTT_ALLOW_REGION_OVERLAP=1.                                                                                                      │        │
  ├──────────────────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┼────────┤
  │ 5. Push policy       │ Debounced (default) coalesces pushes per-mapping debounceMs ms after last update, single condition-variable timer; Manual defers  │ ✅     │
  │                      │ to POST /api/push; Immediate fires synchronously.                                                                                 │        │
  ├──────────────────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┼────────┤
  │ 6. Observability     │ GET /api/mqtt/status (connection + bridge + client stats), GET /api/mqtt/mappings (rules + per-rule counters:                     │ ✅     │
  │                      │ received/mapped/rejected/stale/lastError/lastErrorAtMs). /api/sources already exposes lastUpdated+ttlMs.                          │        │
  ├──────────────────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┼────────┤
  │                      │ tests/mqtt_mapping_tests.cpp — wildcards, JSON pointer (nested + missing), CSV (single/multi/indexed), minmax clamp, linear,      │        │
  │ 7. Tests             │ length validation, NaN rejection, overlap detection, env loader (inline JSON + legacy back-compat), end-to-end via in-process     │ ✅     │
  │                      │ dispatcher (no broker).                                                                                                           │        │
  ├──────────────────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┼────────┤
  │                      │ sensor-stale-p + sample-source drops stale sensors from assembled vector; source-json adds ageMs/stale; src/mqtt-mapping.lisp     │        │
  │ 8. _LSP parity       │ ports the registry/match/template/decode/overlap surface so the contract matches CPP byte-for-byte. MQTT broker driver            │ ✅     │
  │                      │ intentionally deferred until ingest is exercised in real deployments.                                                             │        │
  └──────────────────────┴───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┴────────┘

  Design rule honored. Topic strings carry no offset information anywhere in the pipeline; the registry is the sole authority for how broker telemetry projects into
  perceptual space.

  Backwards compatibility. Existing MQTT_TOPIC_MAP deployments auto-convert into the v2 registry on startup so this is a non-breaking change.

  Commits pushed:
  - _CPP → e58a6d5 (1465 + / 236 − across 9 files)
  - _LSP → 6cc96d6 (531 + / 11 − across 4 files)

  Tests green across both runtimes (bin/mqtt_mapping_tests: OK; LSP core tests including new TTL + mapping cases: OK).

                                
=== exmaple (Latteral)
 Live integration with yuma.lateraledge.cloud:1883                                                                                                                       
                                                                                                                                                                          
  What's on the broker                                                                                                                                                  
                                                                                                                                                                          
  20-second # probe surfaced 69 unique topics, 185 messages, organized into three families:                                                                          
                                                                                                                                                                          
  LATERAL/AmbientSuite/{DEV0000009..016,025}/SensorReadings/v1                                                                                                            
  LATERAL/DOSuite/{DEV0000017..024}/SensorReadings/v1                                                                                                                     
  LATERAL/WaterSuite/{DEV0000001..008}/SensorReadings/v1                                                                                                                  
  Plus an EdgeX Foundry shadow surface (edgex/events/...) carrying the same readings in base64-wrapped CBOR.                                                              
                                                                                                                                                                          
  Payload shapes                                                                                                                                                          
                                                                                                                                                                          
  ┌─────────┬───────────────────────────────────────────────────────────────────────────────────────────────────────────────┐                                             
  │  Suite  │                                                    Sample                                                     │                                             
  ├─────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────┤                                             
  │ Ambient │ {"data":{"aTemp":89.4,"aHum":23.94,"aCO2":783,"aRAW_VOC":30465,"aIDX_VOC":140,"aRAW_NOx":16220,"aIDX_NOx":1}} │                                             
  ├─────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────┤                                             
  │ DO      │ {"data":{"wDOTemp":81,"wDO":11}}                                                                              │                                             
  ├─────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────┤                                             
  │ Water   │ {"data":{"wTemp":87.1,"wpH":6.9,"wEC":1,"wTDS":273,"wORP":240,"wTurbidity":38}}                               │                                             
  └─────────┴───────────────────────────────────────────────────────────────────────────────────────────────────────────────┘                                             
                                                                                                                                                                          
  Demo mapping (config/mqtt-mappings.yuma.json)                                                                                                                           
                                                                                                                                                                          
  13 rules, one per (device, field): each uses extract.type=json with an RFC-6901 pointer and minmax normalization keyed to the sensor's physical range — e.g. pH         
  normalized over [0,14], ORP over [-1500,1500] mV, CO₂ over [400,5000] ppm.                                                                                              
                                                                                                                                                                          
  Live run — bin/mqtt_demo yuma.lateraledge.cloud 1883 ... 25                                                                                                             
                                                                                                                                                                          
  messagesMapped:    33      (3 emissions × 11 healthy mappings)                                                                                                     
  messagesRejected:   6      (3 emissions × 2 schema-mismatched mappings)                                                                                                 
  messagesUnmatched:  0                                                                                                                                                   
  pushesTriggered:    3      (debounce coalesced 33 ingests → 3 pushes)                                                                                                   
                                                                                                                                                                          
  11 sensors became live /api/sources entries with ageMs/stale decoration. Per-mapping lastError clearly identified the 2 stale rules: "json pointer \"/data/aIDX_VOC\" 
  not found" — DEV0000009 omits the SGP-class measurements the spec implied. Validation + observability surface working exactly as the roadmap required.                  
                                                                                                                                                                     
  Real bug surfaced by the live integration                                                                                                                               
                                                                                                                                                                          
  When 5 ambient rules + 6 water rules + 2 DO rules all share their respective device topic filters, my matcher returned only the first hit per topic. Every PUBLISH on   
  LATERAL/AmbientSuite/DEV0000009/SensorReadings/v1 carries 5 fields, so 4 of the 5 ambient mappings sat idle in the first run.                                           
                                                                                                                                                                          
  Fix shipped across all three runtimes:                                                                                                                                  
  - _CPP 94e054c — MappingRegistry::match_all, bridge fan-out, push-policy across fan-out (Immediate wins, else smallest debounce window), live demo tools, mappings JSON 
  - _AI  b82cbe9 — MappingRegistry.matchAll, bridge fan-out, Jest fan-out test (25→26 tests)                                                                              
  - _LSP cea1071 — mqtt-match-all-topics, shared %mqtt-try-filter helper                                                                                                  
                                                                                                                                                                          
  After fix, second live run: all 11 well-formed mappings flow, 2 schema-mismatched mappings reject cleanly. The PE projects 11 real sensors from a remote IoT mesh into  
  perceptual-space cells [0,1) [1,2) [2,3) [8,9) [9,10) [16,17) [17,18) [18,19) [19,20) [20,21) [21,22) — exactly the operator-declared layout in mqtt-mappings.yuma.json,
   with all values normalized into [0,1] and ready for any CES machine that subscribes to those offsets.                                                                
                                                                                                                                                                          
  Tests:                                                                                           
  - _AI: 26 tests pass (24 + 2 new fan-out)                                                                                                                               
  - _CPP: mqtt_mapping_tests OK (new test_match_all_fan_out)                                                                                                         
  - _LSP: core tests OK                                                                                                                                                   
                                           
         
=== the final end2end example (w/o actuation)
  Live agriculture demonstration — yuma → PE → CES → certified output                                                                                                     
                                                                         
  Pipeline shipped: broker topic → mapping rule → status bit → ag machine input region → CES initial event → governance-stamped output.                                   
                                                                                                                                                                          
  Mapping authority                                                                                                                                                       
                                                                                                                                                                          
  config/mqtt-mappings.yuma-agriculture.json — 16 rules that route 5 live yuma sensor families into 4 agriculture machines, one bit per cell. Every offset lives in the   
  registry; topics describe the outside world only.                                                                                                                       
                                                                                                                                                                          
  ┌───────────────────────┬─────────────────────┬─────────────────┬───────────────┬────────────────────┐                                                                  
  │      MQTT Sensor      │        Band         │   Status Bit    │   Lands at    │       Drives       │                                                                  
  ├───────────────────────┼─────────────────────┼─────────────────┼───────────────┼────────────────────┤                                                                  
  │ wpH (water pH)        │ [6.5, 8.5]          │ "pH OK"         │ cell 40       │ AGX001 input bit 0 │                                                                  
  ├───────────────────────┼─────────────────────┼─────────────────┼───────────────┼────────────────────┤                                                                  
  │ wEC                   │ [0.5, 3.0] mS/cm    │ "EC OK"         │ cell 41       │ AGX001 input bit 1 │                                                                  
  ├───────────────────────┼─────────────────────┼─────────────────┼───────────────┼────────────────────┤                                                                  
  │ wORP                  │ [200, 600] mV       │ "ORP OK"        │ cell 42       │ AGX001 input bit 2 │                                                                  
  ├───────────────────────┼─────────────────────┼─────────────────┼───────────────┼────────────────────┤                                                                  
  │ wTurbidity            │ [0, 100] NTU        │ "Turbidity OK"  │ cell 43       │ AGX001 input bit 3 │                                                                  
  ├───────────────────────┼─────────────────────┼─────────────────┼───────────────┼────────────────────┤                                                                  
  │ wDO                   │ [5, 25] mg/L        │ "DO OK"         │ cell 84       │ AGX005 input bit 0 │
  ├───────────────────────┼─────────────────────┼─────────────────┼───────────────┼────────────────────┤
  │ wDOTemp               │ [60, 85] °F         │ "DO Temp OK"    │ cell 85       │ AGX005 input bit 1 │                                                                  
  ├───────────────────────┼─────────────────────┼─────────────────┼───────────────┼────────────────────┤                                                                  
  │ wDO                   │ [3, 5] mg/L         │ "DO Watch"      │ cell 86       │ AGX005 input bit 2 │                                                                  
  ├───────────────────────┼─────────────────────┼─────────────────┼───────────────┼────────────────────┤                                                                  
  │ wDOTemp               │ [85, 95] °F         │ "DO Temp Watch" │ cell 87       │ AGX005 input bit 3 │
  ├───────────────────────┼─────────────────────┼─────────────────┼───────────────┼────────────────────┤                                                                  
  │ aTemp/aHum (×2 bands) │ nominal/watch       │ VPD pattern     │ cells 184–187 │ AGX026             │
  ├───────────────────────┼─────────────────────┼─────────────────┼───────────────┼────────────────────┤                                                                  
  │ aCO2/aTemp (×4 bands) │ enrich/watch/danger │ CO2 safety      │ cells 228–231 │ AGX032             │
  └───────────────────────┴─────────────────────┴─────────────────┴───────────────┴────────────────────┘                                                                  
                                                                                   
  band normalize mode                                                                                                                                                     
                                                                                   
  New NormalizeMode::Band shipped to all three runtimes — 1.0 when value ∈ [min,max], 0.0 otherwise. Lets MQTT sensors feed status bits directly to initial-event elements
   without an upstream conditioner CES. Test coverage added in CPP (5 cases), AI inherits the same code path through Jest's existing extract/normalize harness.
                                                                                                                                                                          
  Live results (25-second run)                                                     
                                                                                                                                                                          
  AGX001  region=[1,1,1,1] → MATCH agx-001-urgent-stabilize  (NORMAL state — sequence head)
  AGX005  region=[1,0,0,1] → MATCH agx-005-preventive-maintenance                                                                                                         
                              ▶ OUTPUT agx-005-maintenance-output values=[0,0,1,0] 
                              ▶ GOVERNANCE { ragStatusCode:GREEN, processStatus:info,                                                                                     
                                  ownerTeam:agriculture-operations,
                                  runbook:https://runbooks.example.org/agriculture/agx005_...,                                                                            
                                  escalationPolicy:pagerduty:ag-ops,               
                                  contact:{primary,secondary},
                                  description:"Preventive maintenance required" }                                                                                         
  AGX032  region=[1,0,0,1] → MATCH agx-032-preventive-maintenance                                                                                                         
                              ▶ OUTPUT agx-032-maintenance-output values=[0,0,1,0]                                                                                        
                              ▶ GOVERNANCE { ragStatusCode:GREEN, processStatus:info, ... }                                                                               
  AGX026  region=[1,1,0,0] → no initial-event match  (live readings land in undefined state)                                                                              
                                                                                                                                                                          
  What the audit trail certifies                                                                                                                                          
                                                                                   
  Every fired output carries the resolved PagingDecision-shaped governance object:                                                                                        
                                                                                                                                                                          
  {                                                      
    "sequenceId": "agx-005-preventive-maintenance",                                                                                                                       
    "ragStatusCode": "GREEN",                                                                                                                                             
    "processStatus": "info",                                                                                                                                              
    "ownerTeam": "agriculture-operations",                                                                                                                                
    "runbook": "https://runbooks.example.org/agriculture/agx005_aquaculture-dissolved-oxygen-control",
    "escalationPolicy": "pagerduty:ag-ops",                                                                                                                               
    "contact": {                                                                   
      "primary": "agriculture-operations-primary@example.org",                                                                                                            
      "secondary": "agriculture-operations-secondary@example.org"                  
    },                                                   
    "description": "Preventive maintenance required."
  }                                                                                                                                                                       
                                                         
  This object is derived entirely from machine.metadata.governance + machine.metadata.triggerConfig.rules — the CES JSON is the sole source of truth. Alerting code,      
  dashboard rules, on-call rotations all consume it without ability to override. That uniformity is the certification.
                                                                                                                                                                          
  The complete auditable chain for one fire:                                                                                                                              
                                                         
  [1] broker:     yuma.lateraledge.cloud:1883 topic=LATERAL/DOSuite/DEV0000017/SensorReadings/v1                                                                          
  [2] payload:    {"data":{"wDOTemp":81,"wDO":11}}                                 
  [3] mapping:    rule "agx005-do-ok" extract /data/wDO normalize band[5,25] → 1.0 → cell 84
                  rule "agx005-do-temp-ok" extract /data/wDOTemp normalize band[60,85] → 0.0 → cell 85                                                                    
                  rule "agx005-do-watch"   extract /data/wDO normalize band[3,5]  → 0.0 → cell 86
                  rule "agx005-temp-watch" extract /data/wDOTemp normalize band[85,95] → 1.0 → cell 87                                                                    
  [4] PE source:  agx005.do.level.ok, .do.temp.ok, .do.watch, .do.temp.watch  (ageMs/stale tracked)                                                                       
  [5] machine:    AGX005 input region [84,88) = [1,0,0,1]
  [6] CES match:  initial event agx-005-service-due (elements [1,0,0,1])                                                                                                  
  [7] output:     agx-005-maintenance-output values=[0,0,1,0]                                                                                                             
  [8] provenance: [agx-005-service-due]                  
  [9] governance: { ragStatusCode:GREEN, processStatus:info, ownerTeam:agriculture-operations,                                                                            
                    runbook, escalationPolicy, contact, sla }                                                                                                             
  [10] metrics:   ces_paging_decisions_total{owner_team="agriculture-operations",                                                                                         
                    process_status="info", rag_status_code="GREEN",                                                                                                       
                    machine_id="machine-agx005..."} += 1                                                                                                                  
                                                                                                                                                                          
  Step 10 is what scrapes into the cross-runtime Grafana dashboard via the unified /api/metrics we shipped earlier — closing the loop from broker telemetry to operational
   dashboard.  

the final wrap-up:
  All three steps shipped                                                                                                                                                 
                                                                                                                                                                          
  Step 1 — Mount on a route                                                                                                                                               
                                                                                                                                                                          
  - store.currentView gains 'universe'                  
  - App.tsx routes it to pages/UniverseView.tsx (back-nav header)                                                                                                         
  - MachineSelectionView gains a 🌐 Universe nav button alongside Interconnect / Tobias / Files                                                                           
                                                     
  Step 2 — WebSocket live ingest                                                                                                                                          
                                                                                   
  - PE ingestMqttSignal broadcasts mqtt-ingest events per accepted PUBLISH carrying {sensorId, mappingId, topic, offset, length, values, ttlMs, timestamp} — emitted      
  alongside the 50 ms-debounced state-update broadcast.                                                                                                                   
  - VB opens a WS client to ${PERCEPTION_ENGINE_URL}/ws with auto-reconnect (mirrors the existing connectToREStream pattern). Forwards mqtt-ingest and                    
  mqtt-mappings-reloaded events to its own clients.  
  - Store handles mqtt-ingest, maintains a 120-entry recentMqttIngests ring buffer.                                                                                       
  - MqttIngestStream component renders the live feed — timestamp + sensorId + topic + region + values + mappingId, rows fade older toward the bottom. Mounted in          
  UniverseMonitor between bridge stats and source freshness so the operator's eye flows: bridge state → live events → source state → governance routing.                  
                                                                                                                                                                          
  Step 3 — Mapping editor                                                                                                                                                 
                                                         
  - PE bootMqttBridge(config, registry) extracted as a reusable boot — preserves mqttBrokerConfig across reloads. New PUT /api/mqtt/mappings validates via                
  MappingRegistry.fromJson, runs validateOverlaps, swaps the bridge in place. Returns warnings non-fatally; 400 on schema error, 409 when no broker config exists.        
  - VB passes through PUT /api/perception/mqtt/mappings.
  - MqttMappingsEditor component: opens from the MqttBridgePanel "Edit Mappings" button. Strips runtime counters, edits as JSON textarea, validates client-side, posts via
   perceptionEngineApi.putMqttMappings, surfaces warnings + errors inline. The bridge restarts in <100 ms once the operator hits Save & Reload.                           
                                                                                                                                                                          
  Final shape of the universe view                                                                                                                                        
                                                                                   
  Universe Monitor                                  [Trigger Push]                                                                                                        
  broker → mapping → perceptual space → CES → governed output
                                                                                                                                                                          
  ┌─ MQTT Bridge  [CONNECTED]  mqtt://yuma:1883   [Edit Mappings] ─┐               
  │  16 mappings · 1.2k received · 990 mapped · 0 unmatched        │                                                                                                      
  │  ┌─Mapping────────┬─Topic────────────┬─Region──┬─Counters──┐  │
  │  │ agx001-ph-ok   │ LATERAL/W…/v1    │ [40-40] │  ✓ 247    │  │                                                                                                       
  │  │ agx005-do-ok   │ LATERAL/D…/v1    │ [84-84] │  ✓ 198    │  │                
  │  └────────────────────────────────────────────────────────────┘ │
  ├─ Live MQTT Ingest                              WebSocket ──────┤                                                                                                      
  │  07:43:21.481  agx005.do.level.ok   LATERAL/…  [84-84]  [1.000]│
  │  07:43:21.482  agx005.do.temp.ok    LATERAL/…  [85-85]  [0.000]│                                                                                                      
  │  07:43:21.483  agx005.do.watch      LATERAL/…  [86-86]  [0.000]│               
  │  07:43:21.484  agx005.do.temp.watch LATERAL/…  [87-87]  [1.000]│                                                                                                      
  ├─ Sensor Sources  11 sensors  freshness derived from ttlMs ────┤                                                                                                       
  │  [FRESH]  agx005.do.level.ok    region [84-84]  age=1.2s ttl=60s│                                                                                                     
  │  [AGING]  agx032.co2.ok         region [228-228] age=35s ttl=60s│                                                                                                     
  │  [STALE]  agx026.temp.ok        region [184-184] age=75s ttl=60s│                                                                                                     
  ├─ Paging Decisions  top 12 of 47 ──────────────────────────────┤                                                                                                       
  │  [GREEN] info  agriculture-operations  agx005…   ai     142   │                                                                                                       
  │  [AMBER] warn  patient-safety-on-call  falldet…  cpp    18    │                                                                                                       
  │  [RED]   error agriculture-operations  agx018…   ai     7     │                                                                                                       
  └─────────────────────────────────────────────────────────────────┘                                                                                                     
                                                                                                                                                                          
  Files committed:                                                                                                                                                        
  - New: pages/UniverseView.tsx, components/MqttIngestStream.tsx, components/MqttMappingsEditor.tsx                                                                       
  - Modified: App.tsx, store.ts, api.ts, views/MachineSelectionView.tsx, components/MqttBridgePanel.tsx, components/UniverseMonitor.tsx,                                  
  perception-engine/backend/src/{server.ts, MqttBridge.ts}, visualizer/backend/src/server.ts                                                                              
                                                                                                                                                                          
  12 files / +568 / −40. All three type-checks clean. Jest 26/26.                                                                                                         
                                                                                                                                                                          
  Commit: _AI 160471a.                                                                                                                                                    
                                                                                                                                                                          
✻ Crunched for 3m 25s                                                              
                                                                                                                                                                          
※ recap: Building MQTT-driven monitoring/control for the PE/RE universe across three runtimes; the visualizer's Universe view now has a live ingest feed, sensor 
  freshness, paging decisions, and a mapping editor, all pushed. Next: pick whether to hook the live ingest into the existing machine-interconnect graph or move on to LSP
   parity for the bridge endpoints.  