# Phase V — PL/SQL Business Logic Design & Architecture (`StructuraSafe`)

**Project Name:** StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System  
**Student Name:** UDAHEMUKA Manzi Lin Shalom  
**Student ID:** 20251SEN193  
**Group:** Group D (`grpd`)  
**Course:** INSY 8311 — Database Development with PL/SQL (AUCA)  
**Target PDB:** `grpd_20251sen193_lin_ssafe_db` (Schema: `LIN_ADMIN`)

---

## Inventory of Phase V PL/SQL Objects

| Run Order | Object Name | Script Path | Type | Purpose Summary |
|---|---|---|---|---|
| 01 | `fn_calc_permit_fee` | `plsql/functions/01_fn_calc_permit_fee.sql` | Function (Calculation) | Computes regulatory permit fee with base rate, structural notification surcharge, and minimum fee floor |
| 02 | `fn_validate_contractor` | `plsql/functions/02_fn_validate_contractor.sql` | Function (Validation) | Verifies contractor exists, holds `ACTIVE` status, and has non-expired accreditation (`license_expiry >= as_of_date`) |
| 03 | `fn_is_milestone_ready` | `plsql/functions/03_fn_is_milestone_ready.sql` | Function (Validation) | Enforces sequential prerequisite rule checking prior mandatory milestones in `INSPECTION_TYPES` have `PASSED` |
| 04 | `fn_get_permit_compliance_score` | `plsql/functions/04_fn_get_permit_compliance_score.sql` | Function (Lookup + Calc) | Computes a 0–100 structural safety & compliance readiness score across milestones and open violations |
| 05 | `sp_register_permit_application` | `plsql/procedures/05_sp_register_permit_application.sql` | Procedure (`IN`, `OUT`, `IN OUT`) | Validates contractor, assesses fee, creates permit + parcel link + audit log atomically |
| 06 | `sp_record_inspection_result` | `plsql/procedures/06_sp_record_inspection_result.sql` | Procedure (`IN`, `OUT`, `IN OUT`) | Enforces milestone order, records outcome, logs critical defects, triggers `STOP_WORK_ORDER` + reinspection |
| 07 | `sp_issue_occupancy_certificate` | `plsql/procedures/07_sp_issue_occupancy_certificate.sql` | Procedure (`IN`, `OUT`) | Enforces 100% milestone completion, zero unpaid fines, and settled permit fee before certifying occupancy |
| 08 | `sp_batch_assess_late_fines` | `plsql/procedures/08_sp_batch_assess_late_fines.sql` | Procedure (Explicit Cursor + `BULK COLLECT` + `FORALL`) | Scans overdue unpaid violations in batches of 100, applies late penalties, and writes audit logs in bulk |
| 09 | `pkg_compliance_engine` | `plsql/packages/09_pkg_compliance_engine.sql` | Package (Spec + Body + Private Helpers) | Centralizes compliance rules, constants, exceptions, scheduling, stop-work lifting, district sweep, and private audit writer |

---

## Design Questions & Answers

### 1. Which business problem does each of your procedures and functions solve, and why should that logic live in the database rather than in the application?

**Functions:**
- **`fn_calc_permit_fee`:** Eliminates inconsistent manual or frontend fee estimation by applying one authoritative municipal fee formula (`MAX(estimated_cost * (base_rate + structural_surcharge), min_fee)`) verified against `PERMIT_TYPES`.
- **`fn_validate_contractor`:** Prevents unlicensed, suspended, or expired civil engineers (`CONTRACTORS_ENGINEERS`) from being assigned to new construction permits.
- **`fn_is_milestone_ready`:** Prevents contractors or clerks from skipping structural engineering phases (e.g., logging *Structural Concrete & Framing* before *Excavation & Foundation* holds a verified `PASSED` inspection).
- **`fn_get_permit_compliance_score`:** Summarizes each building permit's current compliance health (`0–100`) directly from `INSPECTION_TYPES`, `INSPECTION_RECORDS`, and `STRUCTURAL_VIOLATIONS` so dashboards, SQL views, and procedures evaluate readiness identically.

**Procedures & Package:**
- **`sp_register_permit_application`:** Solves fragmented permit intake where a permit header might be saved without checking contractor accreditation, linking the `BUILDING_PROPERTIES` parcel, calculating fees, or logging the intake audit entry.
- **`sp_record_inspection_result`:** Solves the core public-safety vulnerability where inspectors log field findings in isolated sheets while dangerous projects continue construction; critical defects (`CRITICAL_STOP_WORK`) automatically record the violation, halt the permit (`STOP_WORK_ORDER`), and create an audit event.
- **`sp_issue_occupancy_certificate`:** Solves premature building occupancy sign-offs by hard-blocking `OCCUPANCY_CERTIFICATES` creation whenever any mandatory milestone is incomplete, any structural violation remains `UNPAID`, or municipal permit fees are still `UNPAID`.
- **`sp_batch_assess_late_fines`:** Automates periodic enforcement against overdue structural violations across thousands of rows without application-to-DB round trips.
- **`pkg_compliance_engine`:** Groups related enforcement actions (reinspection scheduling, fine settlement & lifting `STOP_WORK_ORDER`, district compliance sweeps, private audit trail logging, and central policy constants) into a single trusted compliance module.

**Why this logic MUST live in the database rather than in the application:**
1. **Single Enforcement Gate Across All Clients:** StructuraSafe can be accessed simultaneously by SQL\*Plus administrators, the Streamlit inspector portal, scheduled batch jobs, and municipal reporting clerks. Putting compliance rules inside Oracle ensures no client tool can bypass milestone ordering or occupancy blocks.
2. **Data Integrity Next to Data (`ACID` + Concurrency):** Locking, `SAVEPOINT` rollbacks, sequence generation, and referential checks happen inside the same database transaction with zero network latency between reads and writes.
3. **Audit Tamper-Resistance:** Placing `pr_write_audit_log` inside the private body of `pkg_compliance_engine` guarantees compliance ledger events are recorded consistently alongside every state change.

---

### 2. How will your code keep working if the data type or size of a column changes later?

Every parameter, local variable, and record buffer in all Phase V functions, procedures, and package subprograms is anchored directly to Phase IV table columns using **`%TYPE`** and **`%ROWTYPE`** instead of hardcoded scalar lengths (such as `VARCHAR2(30)` or `NUMBER(14,2)`).  

Examples in our codebase:
- `p_permit_number IN permit_applications.permit_number%TYPE`
- `p_estimated_cost IN permit_applications.estimated_cost%TYPE`
- `v_result_status inspection_records.result_status%TYPE`
- `v_insp_rec inspection_records%ROWTYPE`
- `TYPE t_viol_tab IS TABLE OF c_overdue_violations%ROWTYPE;`

If `PERMIT_APPLICATIONS.permit_number` later expands from `VARCHAR2(30)` to `VARCHAR2(60)`, or `STRUCTURAL_VIOLATIONS.fine_amount` grows from `NUMBER(10,2)` to `NUMBER(14,2)`, Oracle automatically tracks the dependency and adapts variable sizes upon automatic/manual recompilation without requiring code edits.

---

### 3. Which values in your code might change in the future, and how will you avoid writing them directly into the code?

Municipal regulations change frequently over time:
- Minimum base permit fee (`$150`) and valuation fee percentage (`1.5%`)
- Structural engineering surcharge (`+0.5%` when `structural_notification = 'Y'`)
- Number and sequence order of mandatory inspection phases (currently 4 phases in `INSPECTION_TYPES`, though the city could add Phase 5 *Seismic Retrofit Verification*)
- Late-payment penalty rate (`10%` per batch cycle), default critical stop-work fine (`$5,000`), reinspection lead days (`7` days), and violation remediation window (`14` days)

How StructuraSafe avoids hardcoding these in business logic:
1. **Dynamic Table-Driven Lookups:** `fn_is_milestone_ready`, `fn_get_permit_compliance_score`, and `sp_issue_occupancy_certificate` never hardcode `"4 milestones"` or specific IDs `1..4`. Instead, they query `INSPECTION_TYPES WHERE mandatory_flag = 'Y' AND phase_sequence_order < v_phase_order`. Adding a 5th mandatory inspection row automatically updates milestone validation and scoring with zero PL/SQL rewrites.
2. **Centralized Package Constants (`pkg_compliance_engine`):** Shared numeric rules (`gc_min_permit_fee`, `gc_base_fee_rate`, `gc_struct_surcharge_rate`, `gc_remediation_grace_days`, `gc_default_lead_days`, `gc_critical_fine_default`, `gc_late_penalty_rate`) are declared once in `pkg_compliance_engine`'s specification rather than duplicated across procedures.
3. **Parameterized Defaults:** Subprograms accept optional `IN` parameters (e.g., `p_penalty_pct IN NUMBER DEFAULT 0.10`, `p_lead_days IN NUMBER DEFAULT 7`) so callers can override municipal rates per permit program without modifying subprogram code.

---

### 4. Which Oracle errors can each subprogram raise, and how will you turn them into messages a user can understand?

| Subprogram | Anticipated Oracle & Business Errors | User-Friendly Error Handling (`RAISE_APPLICATION_ERROR` / Return) |
|---|---|---|
| `fn_calc_permit_fee` | Negative cost (`-20001`), unknown `permit_type_id` (`NO_DATA_FOUND`), numeric overflow (`VALUE_ERROR`) | Raises `-20001`: `"Permit fee calculation failed: estimated cost cannot be negative."` or `-20002`: `"Invalid permit_type_id: category does not exist in PERMIT_TYPES."` |
| `fn_validate_contractor` | Missing ID (`NO_DATA_FOUND`), expired date, `SUSPENDED` status | Returns clean domain status (`'VALID'`, `'EXPIRED'`, `'SUSPENDED'`, `'NOT_FOUND'`) for SQL usability; never exposes raw `ORA-01403`. |
| `fn_is_milestone_ready` | Unknown permit/inspection type (`NO_DATA_FOUND`), stopped/cancelled permit | Returns deterministic compliance code (`'READY'`, `'MISSING_PREREQUISITE'`, `'PERMIT_STOPPED'`, `'INVALID_INPUT'`). |
| `fn_get_permit_compliance_score` | Unknown permit (`NO_DATA_FOUND`), `ZERO_DIVIDE` if catalog empty | Raises `-20003` (`"Permit number not found for compliance scoring."`) and guards denominator against division by zero. |
| `sp_register_permit_application` | Expired/invalid contractor (`-20004`), duplicate permit PK (`DUP_VAL_ON_INDEX` / `ORA-00001`), bad parcel FK (`ORA-02291`) | Rolls back to `SAVEPOINT sp_before_reg` and translates into `-20004` (`"Contractor accreditation is missing, suspended, or expired."`), `-20005` (`"Duplicate permit number already exists."`), or `-20006` (`"Referenced parcel property_id was not found."`). |
| `sp_record_inspection_result` | Out-of-order milestone (`-20010`), stopped/cancelled permit (`-20011`), invalid `result_status` (`ORA-02290`), missing critical description (`-20012`) | Logs `'BLOCKED_ATTEMPT'` safely before raising `-20010` (`"Prerequisite mandatory inspection milestone has not PASSED yet."`); converts `ORA-02290` check failures into clear status instructions. |
| `sp_issue_occupancy_certificate` | Unpassed mandatory phases (`-20020`), open `UNPAID` violations (`-20021`), unpaid permit fee (`-20022`), duplicate certificate (`DUP_VAL_ON_INDEX`) | Rolls back to `SAVEPOINT` and tells the inspector *which* barrier blocked occupancy (missing phase count, unpaid violation total, or `UNPAID` permit fee balance). |
| `sp_batch_assess_late_fines` | Invalid negative/excessive penalty % (`-20030`), `BULK_ERRORS` (`ORA-24381`) during `FORALL` | Captures `FORALL ... SAVE EXCEPTIONS`, rolls back or reports failing violation IDs cleanly without crashing silently. |
| `pkg_compliance_engine` | Invalid violation ID (`NO_DATA_FOUND`), insufficient fine payment (`-20031`), invalid district (`-20032`) | Wraps internal errors via `PRAGMA EXCEPTION_INIT` exceptions and descriptive `-200xx` application messages. |

---

### 5. Where should each COMMIT happen: inside the procedure or in the program that calls it? Why?

**Answer:** `COMMIT` happens **in the calling program / transaction script**, **NOT hardcoded inside individual business procedures** (except where an autonomous compliance block is explicitly required, and even then only isolated audit writes).

**Why:**
1. **Composable Multi-Step Transactions:** A municipal workflow might call `sp_register_permit_application`, schedule an initial inspection via `pkg_compliance_engine.schedule_reinspection`, and link multiple parcels in one logical unit of work. If `sp_register_permit_application` issued an internal `COMMIT`, a failure in the second step could no longer roll back the partial intake cleanly.
2. **Procedure-Level `SAVEPOINT` Protection:** Every state-changing procedure starts with **`SAVEPOINT sp_<proc_name>`** and executes **`ROLLBACK TO sp_<proc_name>`** in its `EXCEPTION` block. This guarantees that each procedure leaves data completely untouched if it fails mid-way, while letting the outer caller decide when to `COMMIT` the complete unit of work or `ROLLBACK` across several calls.

---

### 6. What does each window-function result tell you about your business, and what decision could someone make from it?

1. **Query 1 — District & Neighborhood Structural Risk Ranking (`DENSE_RANK`, `RANK`, `NTILE(4)`):**
   - *Tells us:* Which San Francisco neighborhoods within each supervisor district carry the highest concentration of stop-work permits and unpaid violation fines (`Tier 1` top quartile).
   - *Decision:* Municipal chiefs can reallocate field structural inspectors and targeted surprise audits to `Tier 1` (`risk_quartile = 1`) neighborhoods where defect exposure is concentrated.
2. **Query 2 — Sequential Milestone Turnaround & Bottlenecks (`LAG`, `LEAD`):**
   - *Tells us:* The exact number of calendar days elapsed between consecutive inspection phases (`Foundation → Framing → MEP → Final`) for every permit and which next phase awaits scheduling.
   - *Decision:* Permitting managers can identify which milestone transition causes the longest approval bottleneck and adjust staffing or contractor pre-checklists accordingly.
3. **Query 3 — Cumulative Revenue & Rolling Valuation Trend (`SUM() OVER` running total, `AVG() OVER` 3-month window):**
   - *Tells us:* Month-by-month cumulative municipal fee collections alongside cumulative violation penalty assessments and 3-month smoothed construction valuation.
   - *Decision:* Finance & budget planners can forecast municipal compliance revenue, spot sudden dips in filing volume early, and track whether penalty recovery keeps pace with fee issuance.
4. **Query 4 — Top-Risk Contractors Per Specialization (`ROW_NUMBER() OVER (PARTITION BY ...)`, `SUM() OVER` share):**
   - *Tells us:* Within each engineering discipline (`Structural`, `Civil`, `MEP Systems`, `Fire Safety`, `General Building`), which contractors account for the highest percentage of failed inspections and accrued fines.
   - *Decision:* The Licensing Board can trigger targeted license audits or suspend the top offenders in each engineering discipline before their licenses come up for renewal.

---

### 7. How will you prove that every object you created compiled without errors?

After executing `01` through `09`, `tests/01_plsql_unit_tests.sql` queries Oracle's data dictionary views **`USER_OBJECTS`** and **`USER_ERRORS`**:
- `SELECT object_name, object_type, status FROM user_objects WHERE object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY') ORDER BY object_type, object_name;` — confirms 100% of objects show `STATUS = 'VALID'`.
- `SELECT COUNT(*) AS compilation_error_count FROM user_errors;` (plus full listing if non-zero) — confirms **`0` compilation errors** remain in `LIN_ADMIN` inside PDB `grpd_20251sen193_lin_ssafe_db`.

---

### 8. What naming convention will you use for procedures, functions, packages, cursors, exceptions, parameters and variables, and why does a convention matter?

| Element | Prefix / Pattern | Examples in `StructuraSafe` |
|---|---|---|
| Standalone Functions | `fn_<verb>_<subject>` | `fn_calc_permit_fee`, `fn_validate_contractor`, `fn_is_milestone_ready`, `fn_get_permit_compliance_score` |
| Standalone Procedures | `sp_<verb>_<subject>` | `sp_register_permit_application`, `sp_record_inspection_result`, `sp_issue_occupancy_certificate`, `sp_batch_assess_late_fines` |
| Packages | `pkg_<domain>` | `pkg_compliance_engine` |
| Private Package Helpers | `pr_<name>` / `fn_priv_<name>` | `pr_write_audit_log`, `fn_priv_count_open_defects` |
| Explicit Cursors | `c_<dataset>` | `c_overdue_violations`, `c_district_permits` |
| Package Constants | `gc_<name>` | `gc_min_permit_fee`, `gc_base_fee_rate`, `gc_remediation_grace_days` |
| Parameters | `p_<name>` | `p_permit_number`, `p_assessed_fee`, `p_status_msg` |
| Local Variables | `v_<name>` | `v_contractor_state`, `v_open_viol_cnt`, `v_phase_order` |
| Collection Types / Tables | `t_<name>` / `l_<name>` | `t_viol_tab`, `l_viol_batch` |
| User-Defined Exceptions | `e_<condition>` | `e_invalid_contractor`, `e_milestone_blocked`, `e_unresolved_violations` |
| Savepoints | `sp_<context>` | `sp_before_reg`, `sp_before_insp`, `sp_before_cert` |

**Why a convention matters:** In Oracle SQL/PL/SQL, column names take precedence over identically named local variables inside SQL statements (`WHERE permit_number = permit_number` evaluates as a tautology `1=1`, risking catastrophic full-table updates!). Prefixing parameters with `p_` and variables with `v_` eliminates name collisions completely, makes `IN`/`OUT` boundaries obvious, and ensures team maintainability across database phases.
