Life-safety partitioning report                                                                                                                                         
  
  Classifier rule (final, tightened)                                                                                                                                      
                                                               
  A sequence is strong (life-safety) iff:                                                                                                                                 
  - A life-threat keyword appears in sequence-local text (sequence name/description OR a triggerConfig rule's description for it), AND
  - The sequence has at least one rule with ragStatusCode === 'RED' or processStatus === 'error'.                                                                         
                                                               
  A sequence is medium (safety-significant) iff any of:                                                                                                                   
  - Life-threat keyword + AMBER but no RED (escalation possible)
  - Safety-significant keyword + RED                                                                                                                                      
  - Owner team is patient-safety / public-health / crisis AND a RED rule fires
                                                                                                                                                                          
  Machine-prose mentions of life-threat words alone are not sufficient — they corroborate but don't escalate. This eliminated a 200-machine over-match (200 HSPH workflows
   that mention "crisis" generically).                                                                                                                                    
                                                                                                                                                                          
  Machine-level partition (1,009 total)                                                                                                                                   
                                                               
  ┌─────────────────────────────┬───────┬─────────────────────────────────────────────────────┐                                                                           
  │            Tier             │ Count │                       Meaning                       │
  ├─────────────────────────────┼───────┼─────────────────────────────────────────────────────┤
  │ Strong — life-safety        │ 21    │ At least one sequence is life-safety class          │
  ├─────────────────────────────┼───────┼─────────────────────────────────────────────────────┤
  │ Medium — safety-significant │ 214   │ Patient-safety or public-health team with RED rules │                                                                           
  ├─────────────────────────────┼───────┼─────────────────────────────────────────────────────┤                                                                           
  │ Weak — operations           │ 774   │ No life-safety or safety-significant sequence       │                                                                           
  └─────────────────────────────┴───────┴─────────────────────────────────────────────────────┘                                                                           
                                                               
  Sequence-level partition (3,817 sequences total)                                                                                                                        
   
  ┌────────┬───────┬────────┐                                                                                                                                             
  │  Tier  │ Count │ Share  │                                  
  ├────────┼───────┼────────┤
  │ Strong │ 40    │ 1.0 %  │
  ├────────┼───────┼────────┤
  │ Medium │ 228   │ 6.0 %  │
  ├────────┼───────┼────────┤                                                                                                                                             
  │ Weak   │ 3,549 │ 93.0 % │
  └────────┴───────┴────────┘                                                                                                                                             
                                                               
  Per-domain partition (strong / medium / weak / total)

  ┌────────────────────┬────────┬────────┬──────┬───────┬──────────────────────────────────────────────────────────────────────┐                                          
  │       Domain       │ Strong │ Medium │ Weak │ Total │                                 Read                                 │
  ├────────────────────┼────────┼────────┼──────┼───────┼──────────────────────────────────────────────────────────────────────┤                                          
  │ health-personal    │     11 │      9 │    4 │    24 │ 83 % at least safety-significant — the densest life-safety domain    │
  ├────────────────────┼────────┼────────┼──────┼───────┼──────────────────────────────────────────────────────────────────────┤
  │ community-services │      8 │      3 │   92 │   103 │ 11 % — concentrated in mobile-crisis / behavioral-crisis workflows   │                                          
  ├────────────────────┼────────┼────────┼──────┼───────┼──────────────────────────────────────────────────────────────────────┤                                          
  │ data-center        │      1 │      0 │   58 │    59 │ DCX009 fire-suppression-readiness                                    │                                          
  ├────────────────────┼────────┼────────┼──────┼───────┼──────────────────────────────────────────────────────────────────────┤                                          
  │ ai-services        │      1 │      1 │    6 │     8 │ AIHardwareResilience                                                 │
  ├────────────────────┼────────┼────────┼──────┼───────┼──────────────────────────────────────────────────────────────────────┤                                          
  │ health-services    │      0 │    200 │    0 │   200 │ every machine has RED + public-health ownership → safety-significant │
  ├────────────────────┼────────┼────────┼──────┼───────┼──────────────────────────────────────────────────────────────────────┤                                          
  │ transportation     │      0 │      1 │  149 │   150 │ Emergency-detour related                                             │
  ├────────────────────┼────────┼────────┼──────┼───────┼──────────────────────────────────────────────────────────────────────┤                                          
  │ built-space        │      0 │      0 │  150 │   150 │ facilities ops                                                       │
  ├────────────────────┼────────┼────────┼──────┼───────┼──────────────────────────────────────────────────────────────────────┤                                          
  │ life-balance       │      0 │      0 │  100 │   100 │ coaching / habit                                                     │
  ├────────────────────┼────────┼────────┼──────┼───────┼──────────────────────────────────────────────────────────────────────┤                                          
  │ legal-services     │      0 │      0 │  100 │   100 │ back-office workflows                                                │
  ├────────────────────┼────────┼────────┼──────┼───────┼──────────────────────────────────────────────────────────────────────┤                                          
  │ agriculture        │      0 │      0 │   59 │    59 │ none classified                                                      │
  ├────────────────────┼────────┼────────┼──────┼───────┼──────────────────────────────────────────────────────────────────────┤                                          
  │ digital-logic      │      0 │      0 │   56 │    56 │ test / demo machines                                                 │
  └────────────────────┴────────┴────────┴──────┴───────┴──────────────────────────────────────────────────────────────────────┘                                          
                                                               
  Tagged this pass (9 machines, 22 sequences)                                                                                                                             
   
  ┌─────────────────────────────────────┬────────────────────┬─────────────────────────────────────────────────────────────┬────────────────┐                             
  │               Machine               │       Domain       │                          Sequence                           │    Keyword     │
  ├─────────────────────────────────────┼────────────────────┼─────────────────────────────────────────────────────────────┼────────────────┤
  │ FallDetection                       │ health-personal    │ fall-confirmed, fall-slow-collapse                          │ fall           │
  ├─────────────────────────────────────┼────────────────────┼─────────────────────────────────────────────────────────────┼────────────────┤
  │ DailyPatientCare                    │ health-personal    │ daily-fall-unresponsive                                     │ fall           │                             
  ├─────────────────────────────────────┼────────────────────┼─────────────────────────────────────────────────────────────┼────────────────┤                             
  │ FacilitiesMaintenance               │ health-personal    │ maint-safety-concern                                        │ fall           │                             
  ├─────────────────────────────────────┼────────────────────┼─────────────────────────────────────────────────────────────┼────────────────┤                             
  │ CareTransitionWorkflow              │ health-personal    │ transition-acute-emergency, transition-emergency-escalation │ cardiac / fall │
  ├─────────────────────────────────────┼────────────────────┼─────────────────────────────────────────────────────────────┼────────────────┤                             
  │ CSX009 intake crisis benefit intake │ community-services │ 4 seqs                                                      │ crisis         │
  ├─────────────────────────────────────┼────────────────────┼─────────────────────────────────────────────────────────────┼────────────────┤                             
  │ CSX022 mobile crisis co-response    │ community-services │ 4 seqs                                                      │ crisis         │
  ├─────────────────────────────────────┼────────────────────┼─────────────────────────────────────────────────────────────┼────────────────┤                             
  │ CSX025 youth crisis pathway         │ community-services │ 4 seqs                                                      │ crisis         │
  ├─────────────────────────────────────┼────────────────────┼─────────────────────────────────────────────────────────────┼────────────────┤                             
  │ CSX026 post-crisis follow up        │ community-services │ 4 seqs                                                      │ crisis         │
  ├─────────────────────────────────────┼────────────────────┼─────────────────────────────────────────────────────────────┼────────────────┤                             
  │ CSX030 behavioral crisis executive  │ community-services │ 4 seqs                                                      │ crisis         │
  └─────────────────────────────────────┴────────────────────┴─────────────────────────────────────────────────────────────┴────────────────┘                             
                                                               
  All 9 are STA-clean — every intra-sequence transition has Hamming distance ≤ 1. They satisfy MachineLoader(...., { strictSta: true }) automatically.                    
   
  Remediation list — 12 machines flagged as life-safety candidates but failing STA                                                                                        
                                                               
  These are the dangerous machines: the classifier identified them as life-safety scenarios but their state graph violates the Single Transition Assumption — exactly the 
  failure mode where a multi-bit input jump silently aborts the chain.
                                                                                                                                                                          
  ┌──────────────────────────────────┬─────────────────────┬────────────────────────────────────────────────────┬────────────────────────────────────────────────────┐    
  │             Machine              │     Intra HD>1      │                   First offender                   │                        Risk                        │ 
  │                                  │     transitions     │                                                    │                                                    │    
  ├──────────────────────────────────┼─────────────────────┼────────────────────────────────────────────────────┼────────────────────────────────────────────────────┤ 
  │ AdolescentMentalHealthMonitor    │                   2 │ amh-stable → amh-stressed HD=4                     │ Mental-health crisis chain skipped under volatile  │ 
  │                                  │                     │                                                    │ inputs                                             │    
  ├──────────────────────────────────┼─────────────────────┼────────────────────────────────────────────────────┼────────────────────────────────────────────────────┤    
  │ CaseWorkerCapacityMonitor        │                   1 │ cw-adequate → cw-strained HD=4                     │ Resource-saturation alert mis-fires                │    
  ├──────────────────────────────────┼─────────────────────┼────────────────────────────────────────────────────┼────────────────────────────────────────────────────┤    
  │ HomeChronicDiseaseMonitor        │                   1 │ cd-controlled → cd-slipping HD=4                   │ Decline detection skipped                          │ 
  ├──────────────────────────────────┼─────────────────────┼────────────────────────────────────────────────────┼────────────────────────────────────────────────────┤    
  │ HomeChronicPainMonitor           │                   2 │ cp-managed → cp-worsening HD=3                     │ Pain-management escalation mis-fires               │ 
  ├──────────────────────────────────┼─────────────────────┼────────────────────────────────────────────────────┼────────────────────────────────────────────────────┤    
  │ HomeEnvironmentSafetyMonitor     │                   2 │ henv-sound → henv-deteriorating HD=4               │ Home-safety alerts skipped                         │ 
  ├──────────────────────────────────┼─────────────────────┼────────────────────────────────────────────────────┼────────────────────────────────────────────────────┤    
  │ HomeFoodSecurityMonitor          │                   1 │ hf-adequate → hf-strained HD=3                     │ Food-insecurity escalation mis-fires               │ 
  ├──────────────────────────────────┼─────────────────────┼────────────────────────────────────────────────────┼────────────────────────────────────────────────────┤    
  │ HomeMentalHealthAccessMonitor    │                   2 │ mh-stable → mh-distressed HD=4                     │ Mental-health access loss skipped                  │ 
  ├──────────────────────────────────┼─────────────────────┼────────────────────────────────────────────────────┼────────────────────────────────────────────────────┤    
  │ HomeSocialIsolationMonitor       │                   2 │ si-connected → si-withdrawing HD=4                 │ Isolation escalation mis-fires                     │ 
  ├──────────────────────────────────┼─────────────────────┼────────────────────────────────────────────────────┼────────────────────────────────────────────────────┤    
  │ ServiceDeliveryIntegrityMonitor  │                   2 │ si-ok → si-strained HD=4                           │ Service-delivery failures undetected               │ 
  ├──────────────────────────────────┼─────────────────────┼────────────────────────────────────────────────────┼────────────────────────────────────────────────────┤    
  │ ServiceIntakeAssessmentMonitor   │                   1 │ ia-standard → ia-complex HD=4                      │ Intake escalation skipped                          │ 
  ├──────────────────────────────────┼─────────────────────┼────────────────────────────────────────────────────┼────────────────────────────────────────────────────┤    
  │ AgYieldOptimizationAI            │                   1 │ ag-yield-approaching-clean → ag-yield-peak HD=2    │ Less critical (yield) but still a graph defect     │ 
  ├──────────────────────────────────┼─────────────────────┼────────────────────────────────────────────────────┼────────────────────────────────────────────────────┤    
  │ DCX009                           │                   1 │ dcx-009-projection-6-12h →                         │ Fire-suppression readiness telemetry — should be   │ 
  │ fire-suppression-readiness       │                     │ dcx-009-projection-12-18h HD=2                     │ life-safety                                        │
  └──────────────────────────────────┴─────────────────────┴────────────────────────────────────────────────────┴────────────────────────────────────────────────────┘    
   
  These 12 are the operational work item: fix the state graph (either insert intermediate vectors so each transition is HD=1, or split the chain into multiple sequences) 
  and re-run identify-life-safety --apply. The graph fix is mechanical — for an HD=N transition, insert N-1 intermediate vectors that change one bit at a time.
                                                                                                                                                                          
  Operational story                                            

  Before:
  - 1 machine tagged life-safety (FallDetection).
  - 1,008 machines untagged. Any of the 12 remediation-list machines could ship with a HD>1 chain and silently lose a mental-health crisis or chronic-disease decline     
  alert.
                                                                                                                                                                          
  After:                                                       
  - 9 machines tagged life-safety (all STA-clean), eligible for strictSta: true runtime gate.                                                                             
  - 12 machines surfaced for remediation — visible work item, not hidden risk.                                                                                            
  - 214 machines marked safety-significant — review queue, not immediate STA enforcement.
  - The 774 operations machines untouched — no false enforcement.                                                                                                         
                                                                 
  The classifier is conservative on purpose. Re-running identify-life-safety --include-medium after remediation would promote the safety-significant tier into life-safety
   enforcement when each team is ready. The remediation list IS the burn-down work for the next safety-engineering cycle.                                                 
                                                                                                                                                                          
  Final pass counts                                                                                                                                                       
                                                               
  ┌────────────────────────────────────────────────────────────────────────────────────────────────┬────────────────────────────────────────────────┐                     
  │                                            Surface                                             │                     Result                     │
  ├────────────────────────────────────────────────────────────────────────────────────────────────┼────────────────────────────────────────────────┤
  │ AI Jest                                                                                        │ 22 suites / 8,065 / 8,065                      │
  ├────────────────────────────────────────────────────────────────────────────────────────────────┼────────────────────────────────────────────────┤
  │ ces-sta-check --check                                                                          │ exit 0 (9 life-safety machines, all STA-clean) │
  ├────────────────────────────────────────────────────────────────────────────────────────────────┼────────────────────────────────────────────────┤                     
  │ cesgen --all --check                                                                           │ clean                                          │
  ├────────────────────────────────────────────────────────────────────────────────────────────────┼────────────────────────────────────────────────┤                     
  │ cesgen-oracles --check                                                                         │ 3,706 oracles verified                         │
  ├────────────────────────────────────────────────────────────────────────────────────────────────┼────────────────────────────────────────────────┤                     
  │ cesgen-contracts --check                                                                       │ 3,681 contracts verified                       │
  ├────────────────────────────────────────────────────────────────────────────────────────────────┼────────────────────────────────────────────────┤                     
  │ backfill-governance --check                                                                    │ 1,009 machines verified                        │
  ├────────────────────────────────────────────────────────────────────────────────────────────────┼────────────────────────────────────────────────┤                     
  │ C++ smoke / oracles / contracts / provenance / composition / governance / deprecation / domain │ all green                                      │
  └────────────────────────────────────────────────────────────────────────────────────────────────┴────────────────────────────────────────────────┘                     
                                    