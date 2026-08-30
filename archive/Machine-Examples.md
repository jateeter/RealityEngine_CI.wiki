# Machine Examples

Machine definitions live in `data/` as JSON files. Load via the Visualizer or API:

```bash
curl -sk https://localhost:3000/api/machines/json/RSFlipFlop
```

---

## RS Flip-Flop

A classic Set/Reset latch implemented as two CES machines. Demonstrates:
- Inter-machine output→input region overlap
- Persistent perceptual space carrying Q output between steps
- `gte` comparator matching on 0/1 input signals

See [[RS_FLIP_FLOP]] for the full walkthrough.

---

## NAND Gate

Logical NAND implemented as a CES machine. Demonstrates:
- Multi-input vector matching
- Terminal vector output assertion

See [[NAND-GATE-PROOF]] for the logical proof.

---

## Multi-Step

Demonstrates a CES that requires a specific sequence of inputs across multiple steps before asserting output. Shows deferred activation chaining through `nextVectorIds`.

Load: `curl -sk https://localhost:3000/api/machines/json/MultiStep`

---

## Kleene Star

Demonstrates the Kleene star (zero-or-more repetition) pattern in a CES graph — an `isInitial` vector that accepts any number of matching inputs before reaching the terminal.

Load: `curl -sk https://localhost:3000/api/machines/json/KleeneStar`

---

## Data Center Monitoring Suite

A set of machines (`data/DataCenterMonitoring.json`, `DCCoolingControlFF.json`, etc.) that model a realistic multi-sensor data center monitoring system with thermal escalation, memory pressure, network burst detection, and critical alert synthesis.

Load via the **Load from JSON** toolbar button in the Machine Selection view.

See [[DATA_CENTER_MONITORING]] for design notes.

---

## AI Operations Suite

Six machines monitoring AI infrastructure health across power efficiency, cooling, capacity throttling, security, model wellness, and hardware resilience. Each uses a 4D input space with 6D output for multi-level alert escalation into the perceptual space.

Files: `AIPowerEfficiency.json`, `AICoolingRegulator.json`, `AICapacityThrottler.json`, `AISecurityMonitor.json`, `AIModelWellness.json`, `AIHardwareResilience.json`

Perceptual offsets: inputs 120–143, outputs 150–185 (non-overlapping regions).

---

## Elder Care Suite

Four machines modeling the full lifecycle of eldercare operations — from patient intake through daily monitoring, wellness assessment, and care transitions. All machines use 8D input spaces with GTE matching and allocate non-overlapping regions of the perceptual space.

### NewPatientInflow

Evaluates new patient candidates for assisted living admission through a structured intake workflow. Classifies each candidate as ACCEPTED or PROVISIONAL_REJECT with reason codes (medical scope, financial, no vacancy).

**Regex:** `(CONTACT)+ · PRESCREENED · (MED_FUNC_CLEAR · (FIN_CLEAR · (VACANCY_CONF · ADMITTED | VACANCY_BARRIER) | FIN_BARRIER) | MED_BARRIER)`  
**File:** `examples/machines/NewPatientInflow.json` | **Perceptual:** input 0–7, output 8–15  
**Sequences:** 4 | **Test cases:** 7

### DailyPatientCare

Monitors ongoing daily care activities and detects anomalies including falls, bathroom non-use, missed medications, and nighttime wandering. Produces eight distinct output events covering both routine completions and critical alerts.

**Regex (simplified):** `(RISE)+ · BATH · BREAKFAST · MED_AM → MORNING_COMPLETE | (DINNER)+ · BATH_PM · MED_PM · SETTLE → EVENING_COMPLETE | (RISE)+ · FALL · (CALL_BTN → FALL_CONFIRMED | STILL → UNRESPONSIVE_FALL) | ...`  
**File:** `examples/machines/DailyPatientCare.json` | **Perceptual:** input 186–193, output 194–201  
**Sequences:** 7 | **Test cases:** 8

### PatientWellness

Holistic wellness monitoring across six dimensions (mental acuity, anxiety, stress, socialization, nutrition, exercise) with age-group norm calibration for the 65–74, 75–84, and 85+ cohorts. Produces a four-level wellness metric (OPTIMAL / GOOD / ALERT / CRITICAL) for longitudinal tracking.

**File:** `examples/machines/PatientWellness.json` | **Perceptual:** input 202–209, output 210–217  
**Sequences:** 5 | **Test cases:** 10

See [[PATIENT_WELLNESS]] for full documentation including age-group norm tables and sequence diagrams.

### CareTransitionWorkflow

Models patient readiness for living situation changes across three scenarios: (1) home/community to acute hospital for life-threatening emergencies, (2) hospital to rehabilitation facility as a transitional environment, (3) rehabilitation facility to assisted living for long-term next-phase-of-life care. Includes a fourth sequence for transfer blockages and a fifth for emergency re-escalation from post-acute facilities back to hospital. Full external communications matrix documents the actors, messages, and systems involved at each workflow step.

**File:** `examples/machines/CareTransitionWorkflow.json` | **Perceptual:** input 218–225, output 226–233  
**Sequences:** 5 | **Test cases:** 8

See [[CARE_TRANSITION_WORKFLOW]] for full documentation including the communications matrix and barrier resolution pathways.

### WellnessAnalytics

Analytics layer that consumes PatientWellness four-level metric outputs and detects longitudinal anomaly patterns. Uses a cumulative HD=1-compliant encoding to chain with PatientWellness one-hot outputs (which cannot be directly connected due to HD=2 one-hot transitions). Routes clinical decisions to NewPatientInflow (community-dwelling patients) or CareTransitionWorkflow (facility residents) based on sustained deterioration, rapid decline velocity, or CRITICAL level. Also emits a WELLNESS_IMPROVING signal when a resident recovers from ALERT.

**File:** `examples/machines/WellnessAnalytics.json` | **Perceptual:** input 234–241, output 242–249  
**Sequences:** 6 | **Test cases:** 8

See [[WELLNESS_ANALYTICS]] for full documentation including the integration layer mapping, cumulative encoding rationale, and sequence divergence map.

### FacilitiesMaintenance

Integrates janitorial, hygiene, and living space maintenance workflows into the eldercare patient health pipeline. Each scheduled maintenance visit is an observational opportunity — facilities staff serve as a frontline sensing layer, detecting hygiene deficits, fall hazards, nutritional gaps, and patient wellness concerns between clinical rounds. Produces two completion signals (daily, weekly) and four clinical alert outputs that feed DailyPatientCare, WellnessAnalytics, and CareTransitionWorkflow.

**File:** `examples/machines/FacilitiesMaintenance.json` | **Perceptual:** input 44–51, output 250–255  
**Sequences:** 6 | **Test cases:** 8

See [[FACILITIES_MAINTENANCE]] for full documentation including the observational training framework, integration layer protocol, and sequence divergence map.
