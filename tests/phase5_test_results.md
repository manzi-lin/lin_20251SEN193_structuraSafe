# Phase V — PL/SQL Test Plan & Recorded Results (`StructuraSafe`)

**Project Name:** StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System  
**Student Name:** UDAHEMUKA Manzi Lin Shalom  
**Student ID:** 20251SEN193  
**Group:** Group D (`grpd`)  
**Target PDB:** `grpd_20251sen193_lin_ssafe_db`  
**Test Scripts:**  
- [01_plsql_unit_tests.sql](01_plsql_unit_tests.sql)  
- [02_transaction_rollback_tests.sql](02_transaction_rollback_tests.sql)  
- [03_run_analytics.sql](03_run_analytics.sql)  
- **Spool Evidence Log:** [phase5_tests_output.txt](../screenshots/phase5_tests_output.txt)

---

## Testing Questions Answered

### 1. Which normal inputs should succeed, and do they?
Yes. Every subprogram succeeds cleanly on valid domain data:
- `fn_calc_permit_fee(100000, <valid_type>, 'Y')` returns **`2000`** (`1.5% + 0.5%` structural review surcharge).
- `fn_validate_contractor(<active_id>, SYSDATE)` returns **`'VALID'`**.
- `fn_is_milestone_ready(<active_permit>, 1)` returns **`'READY'`**.
- `fn_get_permit_compliance_score(<completed_permit>)` returns **`100`**.
- `sp_register_permit_application` inserts `PERMIT_APPLICATIONS`, `PERMIT_PROPERTY_LINKS`, and `AUDIT_LOG_EVENTS`, returning `p_assessed_fee` (`OUT`) and formatted message (`IN OUT`).
- `sp_record_inspection_result` records sequential `PASSED` phases `1 → 2 → 3 → 4` and automatically escalates `CRITICAL_STOP_WORK` failures to `'STOP_WORK_ORDER'`.
- `sp_issue_occupancy_certificate` certifies compliant permits, updates status to `'COMPLETE'`, and outputs `p_cert_number` + `p_compliance_score = 100`.
- `sp_batch_assess_late_fines` applies 10% late surcharges across overdue unpaid violations in chunks of 100 via `BULK COLLECT` + `FORALL`, updating `p_rows_updated` and `p_running_total_added`.
- `pkg_compliance_engine` (`is_permit_occupiable`, `resolve_violation_and_lift_stop`, `schedule_reinspection`, `run_district_compliance_sweep`) executes all workflow transitions cleanly.

### 2. Which edge cases sit on the boundaries of your business rules, and how does your code behave there?
- **Minimum Fee Floor (`$0` / `NULL` Valuation):** `fn_calc_permit_fee(0, ...)` and `sp_register_permit_application(..., estimated_cost => 0)` enforce the minimum regulatory base fee **`$150`**.
- **Exact License Expiration Date Boundary:** `fn_validate_contractor(id, license_expiry)` returns **`'VALID'`** on the expiry date itself, and **`'EXPIRED'`** on `license_expiry + 1`.
- **Zero-Day Reinspection Lead Time:** `pkg_compliance_engine.schedule_reinspection(..., p_lead_days => 0)` schedules same-day reinspection (`TRUNC(SYSDATE)`).
- **`STOP_WORK_ORDER` Score Cap:** `fn_get_permit_compliance_score` caps any halted permit at **`<= 25`** regardless of prior passed phases.
- **Empty Batch Cutoff Date:** `sp_batch_assess_late_fines(DATE '2000-01-01', ...)` cleanly closes the cursor and returns **`p_rows_updated = 0`** without error.

### 3. Which invalid inputs must be rejected, and what error does each one raise?
- Negative valuation (`-500`) → `ORA-20001` (`fn_calc_permit_fee`).
- Expired / suspended contractor during permit registration → `ORA-20004` (`sp_register_permit_application`).
- Skipping Phase 1 to inspect Phase 2 → `ORA-20010` (`sp_record_inspection_result`).
- `FAILED` inspection without severity or description → `ORA-20012` (`sp_record_inspection_result`).
- Non-existent permit compliance score lookup → `ORA-20006` (`fn_get_permit_compliance_score`).
- Certifying occupancy with `UNPAID` permit fee → `ORA-20022` (`sp_issue_occupancy_certificate`).
- Negative late-penalty percentage (`-0.25`) → `ORA-20030` (`sp_batch_assess_late_fines`).
- Partial underpayment of structural fine (`$100` against `$5,500`) → `ORA-20041` (`pkg_compliance_engine.resolve_violation_and_lift_stop`).
- Invalid Supervisor District (`99`) → `ORA-20043` (`pkg_compliance_engine.run_district_compliance_sweep`).
- Direct external call to private helper `pkg_compliance_engine.pr_write_audit_log` → `ORA-06550` / `PLS-00302` (`component must be declared`).

### 4. How did you record each test so a reader can compare the expected result with the actual result?
Both `tests/01_plsql_unit_tests.sql` and `tests/02_transaction_rollback_tests.sql` log structured `PASS | FAIL` assertions comparing `Expected` vs. `Actual` outputs alongside exact `ORA-20xxx` error codes, spooled directly from `grpd_20251sen193_lin_ssafe_db` into [phase5_tests_output.txt](../screenshots/phase5_tests_output.txt).

| Test ID | Subprogram | Category | Expected Result | Actual Observed Result (from `phase5_tests_output.txt`) | Status |
|---|---|---|---|---|---|
| `FN1-NORMAL` | `fn_calc_permit_fee` | Normal | Returns `2000` (`100000 * 2.0%`) | `Actual=2000` | PASS |
| `FN1-EDGE` | `fn_calc_permit_fee` | Boundary | Returns `150` minimum fee floor on `$0` cost | `Actual=150` | PASS |
| `FN1-INVALID` | `fn_calc_permit_fee` | Invalid | Raises `ORA-20001` on `-500` cost | `ORA-20001: Permit fee calculation failed: estimated cost cannot be negative.` | PASS |
| `FN2-NORMAL` | `fn_validate_contractor` | Normal | Returns `'VALID'` on exact expiry date | `Actual=VALID` | PASS |
| `FN2-EDGE` | `fn_validate_contractor` | Boundary | Returns `'EXPIRED'` on `license_expiry + 1` | `Actual=EXPIRED` | PASS |
| `FN2-INVALID1` | `fn_validate_contractor` | Invalid | Returns `'SUSPENDED'` on suspended license | `Actual=SUSPENDED` | PASS |
| `FN2-INVALID2` | `fn_validate_contractor` | Invalid | Returns `'NOT_FOUND'` on ID `999999` | `Actual=NOT_FOUND` | PASS |
| `SP5-NORMAL` | `sp_register_permit_application` | Normal | Inserts permit + link + audit; `OUT fee = 1600` | `[UT-INTAKE-01] Registered permit PH5-UT-PERM-01 with assessed fee $1,600.00` | PASS |
| `SP5-EDGE` | `sp_register_permit_application` | Boundary | Enforces `OUT fee = 150` on `$0` cost | `[UT-EDGE-ZERO] Registered permit PH5-UT-PERM-02 with assessed fee $150.00` | PASS |
| `SP5-INVALID` | `sp_register_permit_application` | Invalid | Raises `ORA-20004` on expired contractor | `ORA-20004: Registration failed: contractor status is EXPIRED (must be VALID/ACTIVE).` | PASS |
| `FN3-NORMAL` | `fn_is_milestone_ready` | Normal | Phase 1 returns `'READY'` | `Actual=READY` | PASS |
| `FN3-BLOCKED` | `fn_is_milestone_ready` | Boundary | Phase 2 without Phase 1 returns `'MISSING_PREREQUISITE'` | `Actual=MISSING_PREREQUISITE` | PASS |
| `FN3-STOPPED` | `fn_is_milestone_ready` | Boundary | Halted permit returns `'PERMIT_STOPPED'` | `Actual=PERMIT_STOPPED` | PASS |
| `SP6-INVALID1` | `sp_record_inspection_result` | Invalid | Skipping Phase 1 raises `ORA-20010` | `ORA-20010: Inspection blocked: prior mandatory milestone(s) have not PASSED for permit PH5-UT-PERM-01.` | PASS |
| `SP6-NORMAL` | `sp_record_inspection_result` | Normal | Passes Phases `1..4` and returns `IN OUT inspection_id` | `Phases 1..4 PASSED sequentially; last insp_id=3463` | PASS |
| `SP6-CRITICAL` | `sp_record_inspection_result` | Edge | `CRITICAL_STOP_WORK` flips permit to `'STOP_WORK_ORDER'` | `Critical failure escalated PH5-UT-PERM-02 to STOP_WORK_ORDER` | PASS |
| `FN4-EDGE` | `fn_get_permit_compliance_score` | Boundary | `STOP_WORK_ORDER` score capped `<= 25` | `Score=0` | PASS |
| `FN4-INVALID` | `fn_get_permit_compliance_score` | Invalid | Unknown permit raises `ORA-20006` | `ORA-20006: Compliance scoring failed: permit_number "DOES-NOT-EXIST" does not exist.` | PASS |
| `SP7-INVALID` | `sp_issue_occupancy_certificate` | Invalid | `UNPAID` permit fee raises `ORA-20022` | `ORA-20022: Occupancy blocked: permit PH5-UT-PERM-01 has unpaid permit fees (UNPAID).` | PASS |
| `SP7-NORMAL` | `sp_issue_occupancy_certificate` | Normal | Grants `OC-YYYY-...`, sets `'COMPLETE'`, score `100` | `Issued OC-2026-PH5-UT-PERM-01 with compliance score=100` | PASS |
| `SP8-EDGE` | `sp_batch_assess_late_fines` | Boundary | Cutoff `2000-01-01` updates `0` rows | `Past cutoff DATE 2000-01-01 updated rows=0` | PASS |
| `SP8-NORMAL` | `sp_batch_assess_late_fines` | Normal | Bulk-updates overdue fines + audit rows (`FORALL`) | `Bulk updated rows=598; Total added=$159350` | PASS |
| `SP8-INVALID` | `sp_batch_assess_late_fines` | Invalid | Negative penalty `%` raises `ORA-20030` | `ORA-20030: Late fine assessment rejected: p_penalty_pct must be > 0 and <= 1.0` | PASS |
| `PKG-OCC-YES/NO` | `pkg_compliance_engine.is_permit_occupiable` | Normal/Edge | Returns `'YES'` vs `'BLOCKED: ...'` | `YES` / `BLOCKED: Permit status is STOP_WORK_ORDER` | PASS |
| `PKG-RES-INV/OK` | `pkg_compliance_engine.resolve_violation_and_lift_stop` | Invalid/Normal | Rejects underpayment (`ORA-20041`); settles fine & restores `'REINSTATED'` | `ORA-20041` / `Restored=YES; RCPT-8801 [SETTLED $5,500.00]` | PASS |
| `PKG-REINSP` | `pkg_compliance_engine.schedule_reinspection` | Normal | Inserts `'SCHEDULED'` inspection & returns ID | `Scheduled reinspection ID=3465` | PASS |
| `PKG-SWEEP-OK/INV` | `pkg_compliance_engine.run_district_compliance_sweep` | Normal/Invalid | Computes avg district score; rejects district `99` (`ORA-20043`) | `District 2 evaluated=330 permits; Avg Score=38.01` / `ORA-20043` | PASS |
| `PKG-PRIVATE` | `pkg_compliance_engine.pr_write_audit_log` | Encapsulation | Raises `PLS-00302` (`ORA-06550`), proving private hiding | `ORA-06550 / PLS-00302: component 'PR_WRITE_AUDIT_LOG' must be declared` | PASS |

### 5. How can you prove that a transaction which fails part-way leaves your data unchanged?
Executed in [02_transaction_rollback_tests.sql](02_transaction_rollback_tests.sql):
- **Test A (Multi-Step Rollback Proof):** Takes exact `BEFORE` counts across `PERMIT_APPLICATIONS`, `PERMIT_PROPERTY_LINKS`, `INSPECTION_RECORDS`, and `AUDIT_LOG_EVENTS`, sets `SAVEPOINT sp_tx_demo`, succeeds Step 1 (`sp_register_permit_application` for `'TX-ROLLBACK-99'`), fails Step 2 (`sp_record_inspection_result` skipping Phase 1 → `ORA-20010`), runs `ROLLBACK TO sp_tx_demo`, and asserts `AFTER` row counts match `BEFORE` row counts with **zero leftover rows**.
- **Test B (`COMMIT` + Sub-call `SAVEPOINT` Isolation):** Proves a failed sub-call (`ORA-20015` negative fine inside `sp_record_inspection_result`) rolls back solely to its internal `SAVEPOINT sp_before_insp` while keeping valid prior work intact until explicit caller `COMMIT`.
