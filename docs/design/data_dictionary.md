# Phase IV — Physical Data Dictionary, Table Justifications & Referential Actions

**Project:** StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System  
**Course:** INSY 8311 — Database Development with PL/SQL (AUCA)  
**Student:** UDAHEMUKA Manzi Lin Shalom (ID: `20251SEN193`, Group D)  
**Target PDB:** `grpd_20251sen193_lin_ssafe_db` (Tablespaces: `STRUCTURASAFE_DATA`, `STRUCTURASAFE_IDX`, `STRUCTURASAFE_TEMP`)

---

## 1. Table Justifications & Column-Level Data Dictionary

### Table 1: `PERMIT_TYPES`
- **Purpose:** Stores the official catalog of municipal building permit categories (e.g., new construction, additions/alterations, sign erection, demolitions).
- **Normalization (3NF):** Created specifically to eliminate the transitive dependency `Permit_Number -> Permit_Type -> Permit_Type_Definition` observed in the raw CSV, so category labels are stored once rather than repeated across 198,900 permit rows.
- **Keys:** Uses the natural numeric municipal code (`permit_type_id`, values `1..8`) as the primary key because codes are short, stable statutory identifiers; `permit_type_definition` carries a `UNIQUE` constraint (`uq_ptypes_def`) to prevent duplicate category names.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| `permit_type_id` | `NUMBER(4)` | No | `pk_permit_types`, `nn_ptypes_id` | Official municipal code uniquely identifying each permit category (`1`–`8`). |
| `permit_type_definition` | `VARCHAR2(100)` | No | `nn_ptypes_def`, `uq_ptypes_def` | Human-readable category label; `UNIQUE` prevents inconsistent duplicates of the same permit class. |
| `created_at` | `DATE` | No | `nn_ptypes_created`, `DEFAULT SYSDATE` | Audit timestamp capturing when the category code was registered in the catalog. |

---

### Table 2: `CONSTRUCTION_TYPES`
- **Purpose:** Stores standardized structural material and fire-resistance building classifications (e.g., `constr type 1`, `wood frame (5)`).
- **Normalization (3NF):** Created to eliminate the transitive dependencies `Property_ID -> Existing_Constr_Type -> Existing_Constr_Type_Desc` and `Property_ID -> Proposed_Constr_Type -> Proposed_Constr_Type_Desc` from property records.
- **Keys:** Natural code `construction_type_id` (`NUMBER(4)`) is the PK because municipal building codes already assign stable numeric class codes; `type_description` is enforced `UNIQUE` (`uq_ctypes_desc`) so each class code maps to one canonical label.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| `construction_type_id` | `NUMBER(4)` | No | `pk_construction_types`, `nn_ctypes_id` | Standardized structural classification code referenced by existing and proposed building attributes. |
| `type_description` | `VARCHAR2(100)` | No | `nn_ctypes_desc`, `uq_ctypes_desc` | Official description of the structural system (e.g., wood frame, Type I steel/concrete). |
| `created_at` | `DATE` | No | `nn_ctypes_created`, `DEFAULT SYSDATE` | Timestamp recording when the structural class entered the reference table. |

---

### Table 3: `NEIGHBORHOOD_ZONES`
- **Purpose:** Stores municipal geographic planning zones combining supervisor district, neighborhood analysis boundary, and postal zipcode.
- **Normalization (3NF):** Extracted from property rows to remove repeated district/neighborhood/zipcode combinations and eliminate transitive geographic dependencies (`Zipcode`/`Neighborhood` repeated on every parcel).
- **Keys:** Uses a sequence-backed surrogate PK (`zone_id`) because individual raw attributes (`supervisor_district`, `neighborhood_name`, `zipcode`) contain ~1,700 nulls in legacy records and none is unique on its own; a composite `UNIQUE` constraint (`uq_zones_dist_nbr_zip`) prevents duplicate combinations.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| `zone_id` | `NUMBER(10)` | No | `pk_neighborhood_zones`, `nn_zones_id`, `DEFAULT seq` | Surrogate primary key cleanly identifying each unique `(district, neighborhood, zipcode)` combination even when one field is null. |
| `supervisor_district` | `NUMBER(4)` | Yes | `ck_zones_district` (`BETWEEN 1 AND 20`) | Municipal administrative district number; check constraint blocks invalid out-of-range district integers while allowing nulls for unmapped filings. |
| `neighborhood_name` | `VARCHAR2(100)` | Yes | — | Official neighborhood analysis boundary name trimmed and standardized during ETL cleaning. |
| `zipcode` | `VARCHAR2(10)` | Yes | `ck_zones_has_info` | Five-digit postal code (`VARCHAR2` preserves leading zeros if ever present); `ck_zones_has_info` ensures at least one geographic attribute is non-null. |

---

### Table 4: `CONTRACTORS_ENGINEERS`
- **Purpose:** Stores accredited civil engineers and licensed contractors authorized to oversee permitted building work.
- **Normalization (3NF):** Separates contractor accreditation attributes (`license_no`, `specialization`, `license_expiry`, `account_status`) from individual permit applications so contractor updates do not require scanning permits, eliminating transitive dependency `Permit_Number -> Contractor_ID -> License_Expiry`.
- **Keys:** Uses surrogate PK `contractor_id` (`NUMBER(10)`) so internal foreign keys never break if a regulatory board reissues a license format; `license_no` is enforced `UNIQUE` (`uq_contr_license`) as the natural regulatory identifier.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| `contractor_id` | `NUMBER(10)` | No | `pk_contractors_engineers`, `nn_contr_id`, `DEFAULT seq` | Surrogate PK guaranteeing stable references across permit records. |
| `license_no` | `VARCHAR2(30)` | No | `nn_contr_license`, `uq_contr_license` | Official engineering board accreditation license number; `UNIQUE` prevents duplicate contractor registrations. |
| `engineer_code` | `VARCHAR2(30)` | No | `nn_contr_eng_code` | Anonymized institutional identifier for the responsible professional (preserves PII compliance). |
| `specialization` | `VARCHAR2(60)` | No | `nn_contr_spec` | Engineering discipline (`Structural`, `Civil`, `Fire Safety`, `MEP`, `General Building`) used for inspector/work assignment. |
| `license_expiry` | `DATE` | No | `nn_contr_expiry` | Expiration date of the contractor's license; checked by PL/SQL rules before permit activation. |
| `account_status` | `VARCHAR2(20)` | No | `nn_contr_status`, `ck_contr_status`, `DEFAULT 'ACTIVE'` | Restricts standing to `('ACTIVE', 'SUSPENDED', 'EXPIRED')` so suspended practitioners can be blocked immediately. |

---

### Table 5: `BUILDING_PROPERTIES`
- **Purpose:** Stores physical parcel and building specifications (cadastral `Block`/`Lot`, street address, atomic coordinates, story/unit counts, and construction classes).
- **Normalization (3NF):** Created during 2NF decomposition to remove partial dependencies of parcel details on `(Permit_Number, Record_ID)` and cleaned in 1NF by splitting composite raw `Location` strings `"(lat, lon)"` into atomic `latitude` and `longitude`. Transitive lookups are offloaded via FKs to `CONSTRUCTION_TYPES` and `NEIGHBORHOOD_ZONES`.
- **Keys:** Surrogate PK `property_id` (`NUMBER(12)`) cleanly replaces an awkward 7-column composite address key in child junction tables; composite `UNIQUE` (`uq_bprop_addr_unit`) guarantees each distinct `(block, lot, street_number, street_number_suffix, street_name, unit, unit_suffix)` exists only once.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| `property_id` | `NUMBER(12)` | No | `pk_building_properties`, `nn_bprop_id`, `DEFAULT seq` | Surrogate PK avoiding a wide 7-column foreign key in `PERMIT_PROPERTY_LINKS`. |
| `block` | `VARCHAR2(15)` | No | `nn_bprop_block`, `uq_bprop_addr_unit` | Cadastral block code stored as text to preserve leading zeros (e.g., `'0326'`). |
| `lot` | `VARCHAR2(15)` | No | `nn_bprop_lot`, `uq_bprop_addr_unit` | Cadastral lot code stored as text to preserve leading zeros and suffixes (`'018A'`). |
| `street_number` | `NUMBER(10)` | No | `nn_bprop_st_num`, `ck_bprop_st_num`, `uq_bprop_addr_unit` | Positive street number (`>= 0`) for address sorting and parcel uniqueness. |
| `street_number_suffix` | `VARCHAR2(10)` | Yes | `uq_bprop_addr_unit` | Optional fractional/letter suffix (e.g., `'A'`, `'1/2'`) distinguishing sub-entrances on the same lot. |
| `street_name` | `VARCHAR2(100)` | No | `nn_bprop_st_name`, `uq_bprop_addr_unit` | Standardized (`INITCAP`) street name required for municipal parcel lookup. |
| `street_suffix` | `VARCHAR2(15)` | Yes | — | Street type suffix (`St`, `Av`, `Bl`, `Ct`); nullable for alleys or unnamed lanes. |
| `unit` | `VARCHAR2(25)` | Yes | `uq_bprop_addr_unit` | Apartment/suite identifier stored as text (`'0'`, `'301'`, `'PH-A'`); nullable for single-building parcels. |
| `unit_suffix` | `VARCHAR2(15)` | Yes | `uq_bprop_addr_unit` | Optional unit sub-designation; nullable when absent. |
| `latitude` | `NUMBER(12,8)` | Yes | `ck_bprop_lat` (`BETWEEN -90 AND 90`) | Atomic WGS84 latitude parsed from raw `Location`; range-checked to prevent invalid coordinates. |
| `longitude` | `NUMBER(12,8)` | Yes | `ck_bprop_lon` (`BETWEEN -180 AND 180`) | Atomic WGS84 longitude parsed from raw `Location`; range-checked for spatial integrity. |
| `existing_use` | `VARCHAR2(80)` | Yes | — | Current occupancy classification prior to construction (e.g., `apartments`, `1 family dwelling`). |
| `proposed_use` | `VARCHAR2(80)` | Yes | — | Planned post-construction occupancy classification; nullable when unchanged. |
| `existing_stories` | `NUMBER(5,1)` | Yes | `ck_bprop_ex_stories` (`>= 0`) | Existing floor count (`NUMBER(5,1)` supports split-level/mezzanine `.5` entries; must be non-negative). |
| `proposed_stories` | `NUMBER(5,1)` | Yes | `ck_bprop_pr_stories` (`>= 0`) | Proposed floor count; nullable for non-structural sign/street-space permits. |
| `existing_units` | `NUMBER(7,1)` | Yes | `ck_bprop_ex_units` (`>= 0`) | Existing unit count (`>= 0`); nullable when unrecorded. |
| `proposed_units` | `NUMBER(7,1)` | Yes | `ck_bprop_pr_units` (`>= 0`) | Planned unit count (`>= 0`); nullable when unrecorded. |
| `existing_constr_type_id` | `NUMBER(4)` | Yes | `fk_bprop_ex_constr` (`ON DELETE SET NULL`) | FK to `CONSTRUCTION_TYPES` for the existing structure; nullable for non-structural permits. |
| `proposed_constr_type_id` | `NUMBER(4)` | Yes | `fk_bprop_pr_constr` (`ON DELETE SET NULL`) | FK to `CONSTRUCTION_TYPES` for the proposed structure; nullable for non-structural permits. |
| `zone_id` | `NUMBER(10)` | Yes | `fk_bprop_zone` (`ON DELETE SET NULL`) | FK to `NEIGHBORHOOD_ZONES` locating the parcel; nullable for ~1,700 unmapped raw records. |

---

### Table 6: `PERMIT_APPLICATIONS`
- **Purpose:** Master operational header for each municipal construction permit, holding dates, lifecycle status, structural safety flags, cost valuations, and assessed fees.
- **Normalization (3NF):** Created in 2NF by separating permit-level attributes from parcel-level attributes so multi-address permits (like `M893328`) store their filing dates, description, and cost once instead of repeating across rows. Lookup definitions are normalized out via `permit_type_id`.
- **Keys:** Uses the official municipal `permit_number` (`VARCHAR2(30)`) as a natural PK because `permit_number` uniquely identifies 181,495 distinct municipal permits after 2NF deduplication and appears on all legal inspection/certificate filings.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| `permit_number` | `VARCHAR2(30)` | No | `pk_permit_applications`, `nn_papp_permit_no` | Official alphanumeric municipal permit identifier (natural PK). |
| `permit_type_id` | `NUMBER(4)` | No | `nn_papp_ptype_id`, `fk_papp_ptype` (`NO ACTION`) | Mandatory FK to `PERMIT_TYPES`; `NO ACTION` protects historical permits from category deletion. |
| `contractor_id` | `NUMBER(10)` | Yes | `fk_papp_contr` (`ON DELETE SET NULL`) | Optional FK to `CONTRACTORS_ENGINEERS` (nullable for legacy raw imports without contractor assignment). |
| `description` | `VARCHAR2(1000)` | Yes | — | Trimmed engineering scope description; sized up to `1000` bytes to capture detailed permit narratives cleanly. |
| `permit_creation_date` | `DATE` | No | `nn_papp_crt_dt` | Date the permit record was logged into the system (`MM/DD/YYYY` converted to `DATE`). |
| `filed_date` | `DATE` | Yes | — | Formal application filing date; nullable when absent in early drafts. |
| `issued_date` | `DATE` | Yes | — | Official permit approval/issuance date; `NULL` while in `FILED`/`WITHDRAWN` states. |
| `completed_date` | `DATE` | Yes | `ck_papp_dates` | Final completion date; `ck_papp_dates` enforces `completed_date >= issued_date` when both exist. |
| `first_constr_doc_date` | `DATE` | Yes | — | Date the first construction blueprint/document was recorded. |
| `permit_expiration_date` | `DATE` | Yes | — | Statutory expiration date beyond which work requires renewal. |
| `current_status` | `VARCHAR2(30)` | No | `nn_papp_status`, `ck_papp_status`, `DEFAULT 'FILED'` | Standardized uppercase status constrained to the 14 municipal lifecycle states plus `'STOP_WORK_ORDER'`. |
| `current_status_date` | `DATE` | Yes | — | Date of the latest lifecycle transition. |
| `estimated_cost` | `NUMBER(14,2)` | Yes | `ck_papp_est_cost` (`>= 0`) | Initial construction cost valuation; must be non-negative. |
| `revised_cost` | `NUMBER(14,2)` | Yes | `ck_papp_rev_cost` (`>= 0`) | Revised plan-review cost valuation; must be non-negative. |
| `plansets` | `NUMBER(5)` | Yes | `ck_papp_plansets` (`>= 0`) | Number of engineering plan sets submitted (`>= 0`). |
| `structural_notification` | `CHAR(1)` | No | `nn_papp_struct_notif`, `ck_papp_struct_notif`, `DEFAULT 'N'` | Normalized boolean flag (`'Y'`/`'N'`) showing whether structural engineering oversight is required. |
| `voluntary_soft_story_retrofit` | `CHAR(1)` | No | `nn_papp_soft_story`, `ck_papp_soft_story`, `DEFAULT 'N'` | Normalized seismic retrofit indicator (`'Y'`/`'N'`). |
| `fire_only_permit` | `CHAR(1)` | No | `nn_papp_fire_only`, `ck_papp_fire_only`, `DEFAULT 'N'` | Normalized fire-protection-only permit indicator (`'Y'`/`'N'`). |
| `tidf_compliance` | `CHAR(1)` | Yes | `ck_papp_tidf` (`IN ('Y', 'N')`) | Transit Impact Development Fee compliance flag (`'Y'`/`'N'`); nullable when not applicable. |
| `site_permit` | `CHAR(1)` | No | `nn_papp_site_permit`, `ck_papp_site_permit`, `DEFAULT 'N'` | Preliminary site permit indicator (`'Y'`/`'N'`). |
| `assessed_permit_fee` | `NUMBER(12,2)` | No | `nn_papp_fee`, `ck_papp_fee`, `DEFAULT 0` | Permit fee calculated from valuation/area; defaults to `0` and must be `>= 0`. |
| `fee_status` | `VARCHAR2(20)` | No | `nn_papp_fee_stat`, `ck_papp_fee_stat`, `DEFAULT 'UNPAID'` | Restricts fee state to `('UNPAID', 'PAID', 'WAIVED')`. |

---

### Table 7: `PERMIT_PROPERTY_LINKS` (Junction Table)
- **Purpose:** Resolves the many-to-many relationship between `PERMIT_APPLICATIONS` and `BUILDING_PROPERTIES` (one permit such as `M893328` can cover multiple units/addresses, and one building property holds multiple permits over time).
- **Normalization (3NF):** Eliminates repeating permit headers caused by multi-address filings (`17,405` multi-row filings in the raw dataset) while preserving zero non-key attributes (pure junction entity in BCNF/3NF).
- **Keys:** Uses the exact raw `record_id` (`NUMBER(15)`) verified 100% unique across all `198,900` rows as PK, plus a composite `UNIQUE` constraint (`uq_pplink_perm_prop`) on `(permit_number, property_id)` to prevent duplicate links.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| `record_id` | `NUMBER(15)` | No | `pk_permit_property_links`, `nn_pplink_rec_id` | Preserves the exact unique municipal `Record ID` from the source CSV for full traceability. |
| `permit_number` | `VARCHAR2(30)` | No | `nn_pplink_permit`, `fk_pplink_permit` (`ON DELETE CASCADE`), `uq_pplink_perm_prop` | References parent permit; `ON DELETE CASCADE` removes links automatically if a permit is deleted. |
| `property_id` | `NUMBER(12)` | No | `nn_pplink_prop`, `fk_pplink_prop` (`NO ACTION`), `uq_pplink_perm_prop` | References physical parcel; `NO ACTION` prevents deleting a property still referenced by permits. |

---

### Table 8: `INSPECTION_TYPES`
- **Purpose:** Reference catalog defining the mandatory sequential structural inspection milestones (`1: Excavation & Foundation`, `2: Structural Concrete & Framing`, `3: MEP & Fire Safety`, `4: Final Occupancy Audit`).
- **Normalization (3NF):** Normalizes milestone names and sequence numbers out of `INSPECTION_RECORDS` so stage definitions and compulsory rules are maintained in one authoritative table.
- **Keys:** Surrogate PK `inspection_type_id` (`NUMBER(4)`), plus two `UNIQUE` constraints (`uq_itype_name` on `type_name` and `uq_itype_seq` on `phase_sequence_order`) so no two milestones share the same sequence step or name.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| `inspection_type_id` | `NUMBER(4)` | No | `pk_inspection_types`, `nn_itype_id`, `DEFAULT seq` | Surrogate PK for each regulatory inspection stage. |
| `type_name` | `VARCHAR2(80)` | No | `nn_itype_name`, `uq_itype_name` | Unique milestone stage title (e.g., `Excavation & Foundation`). |
| `phase_sequence_order` | `NUMBER(2)` | No | `nn_itype_seq`, `uq_itype_seq`, `ck_itype_seq` (`BETWEEN 1 AND 10`) | Strict integer ordering (`1..4`) used by triggers to enforce prerequisite milestone progression. |
| `mandatory_flag` | `CHAR(1)` | No | `nn_itype_mand`, `ck_itype_mand`, `DEFAULT 'Y'` | Binary `'Y'`/`'N'` flag indicating whether passing this phase is required before occupancy clearance. |
| `description` | `VARCHAR2(300)` | Yes | — | Technical engineering checklist scope verified during this phase. |

---

### Table 9: `INSPECTION_RECORDS`
- **Purpose:** Event/junction entity recording individual on-site civil/structural inspections performed against a permit at a specific milestone stage.
- **Normalization (3NF):** Resolves the M:N relationship between `PERMIT_APPLICATIONS` and `INSPECTION_TYPES` (each permit undergoes multiple milestone stages, and reinspections after failure create distinct dated inspection events). All non-key attributes depend strictly on `inspection_id`.
- **Keys:** Surrogate PK `inspection_id` (`NUMBER(12)`) is required because a failed milestone may be reinspected multiple times for the same `(permit_number, inspection_type_id)` pair.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| `inspection_id` | `NUMBER(12)` | No | `pk_inspection_records`, `nn_irec_id`, `DEFAULT seq` | Surrogate PK allowing multiple scheduled/reinspection visits per permit and phase. |
| `permit_number` | `VARCHAR2(30)` | No | `nn_irec_permit`, `fk_irec_permit` (`ON DELETE CASCADE`) | References `PERMIT_APPLICATIONS`; cascades cleanup if an uncompleted draft permit is removed. |
| `inspection_type_id` | `NUMBER(4)` | No | `nn_irec_itype`, `fk_irec_itype` (`NO ACTION`) | References `INSPECTION_TYPES`; `NO ACTION` prevents deleting a milestone definition once field audits exist. |
| `inspector_code` | `VARCHAR2(30)` | No | `nn_irec_inspector` | Anonymized code of the municipal inspector assigned to the site visit. |
| `scheduled_date` | `DATE` | No | `nn_irec_sched_dt` | Target date the audit was scheduled. |
| `inspection_date` | `DATE` | Yes | `ck_irec_dates` | Actual on-site audit date (`NULL` while `SCHEDULED`); `ck_irec_dates` ensures `inspection_date >= scheduled_date`. |
| `result_status` | `VARCHAR2(20)` | No | `nn_irec_result`, `ck_irec_result`, `DEFAULT 'SCHEDULED'` | Restricts audit outcomes to `('SCHEDULED', 'PASSED', 'FAILED', 'CONDITIONAL', 'CANCELLED')`. |
| `audit_notes` | `VARCHAR2(500)` | Yes | — | Field engineer observations and compliance comments. |

---

### Table 10: `STRUCTURAL_VIOLATIONS`
- **Purpose:** Stores safety deficiency citations, severity tiers, remediation deadlines, and monetary fines logged during failed inspections.
- **Normalization (3NF):** Separates multiple possible defects per inspection event (1NF/2NF compliance) without embedding violation arrays inside `INSPECTION_RECORDS`. Every column depends strictly on `violation_id`.
- **Keys:** Uses surrogate PK `violation_id` (`NUMBER(12)`) because one failed site inspection can uncover multiple structural violations simultaneously.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| `violation_id` | `NUMBER(12)` | No | `pk_structural_violations`, `nn_viol_id`, `DEFAULT seq` | Surrogate PK uniquely identifying each cited code deficiency. |
| `inspection_id` | `NUMBER(12)` | No | `nn_viol_insp_id`, `fk_viol_irec` (`ON DELETE CASCADE`) | References the field inspection that uncovered the defect; cascades removal if that inspection record is deleted. |
| `severity_level` | `VARCHAR2(25)` | No | `nn_viol_severity`, `ck_viol_severity` | Restricts severity to `('LOW', 'MEDIUM', 'HIGH', 'CRITICAL_STOP_WORK')` to drive automatic stop-work triggers. |
| `violation_description` | `VARCHAR2(500)` | No | `nn_viol_desc` | Specific engineering defect or building-code clause breached. |
| `remediation_deadline` | `DATE` | No | `nn_viol_deadline` | Statutory deadline by which corrective remediation must be verified. |
| `fine_amount` | `NUMBER(10,2)` | No | `nn_viol_fine_amt`, `ck_viol_fine_amt`, `DEFAULT 0` | Assessed financial penalty; check constraint guarantees `>= 0`. |
| `fine_status` | `VARCHAR2(20)` | No | `nn_viol_fine_stat`, `ck_viol_fine_stat`, `DEFAULT 'UNPAID'` | Restricts resolution status to `('UNPAID', 'PAID', 'RESOLVED')` for occupancy clearance gating. |

---

### Table 11: `OCCUPANCY_CERTIFICATES`
- **Purpose:** Official legal clearance certificates authorizing human occupancy once all mandatory inspection phases pass and zero unpaid/unresolved violations remain.
- **Normalization (3NF):** Separated from `PERMIT_APPLICATIONS` (1:0..1 relationship) so nullable certificate fields (`certificate_number`, `issue_date`, `approved_by_code`) do not sit empty on uncompleted permits and clearance issuance can be cleanly gated by database triggers.
- **Keys:** Surrogate PK `certificate_id` (`NUMBER(12)`), plus `UNIQUE` on `permit_number` (`uq_ocert_permit`, enforcing strict 1:1 per permit) and `UNIQUE` on `certificate_number` (`uq_ocert_cert_no`).

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| `certificate_id` | `NUMBER(12)` | No | `pk_occupancy_certificates`, `nn_ocert_id`, `DEFAULT seq` | Surrogate PK for certificate indexing and sequence control. |
| `permit_number` | `VARCHAR2(30)` | No | `nn_ocert_permit`, `uq_ocert_permit`, `fk_ocert_permit` (`NO ACTION`) | Enforces one certificate per permit (`UNIQUE`) and `NO ACTION` prevents deleting a certified permit. |
| `certificate_number` | `VARCHAR2(40)` | No | `nn_ocert_cert_no`, `uq_ocert_cert_no` | Official serialized municipal certificate code (`CERT-YYYY-NNNNN`). |
| `issue_date` | `DATE` | No | `nn_ocert_issue_dt`, `DEFAULT SYSDATE` | Legal effective date of occupancy sign-off. |
| `approved_by_code` | `VARCHAR2(30)` | No | `nn_ocert_approved_by` | Anonymized authorization code of the Chief Structural Engineer approving sign-off. |

---

### Table 12: `AUDIT_LOG_EVENTS`
- **Purpose:** System-wide immutable compliance ledger capturing status transitions, trigger interventions (`BLOCKED_ATTEMPT`), and administrative changes.
- **Normalization (3NF):** Standalone ledger storing atomic event snapshots (`entity_name`, `action_type`, `record_ref`, `old_value`, `new_value`) with zero transitive dependencies.
- **Keys:** Surrogate PK `audit_id` (`NUMBER(14)`) generated strictly in chronological sequence for immutable ordering.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| `audit_id` | `NUMBER(14)` | No | `pk_audit_log_events`, `nn_audit_id`, `DEFAULT seq` | Sequential surrogate PK providing strict chronological audit ordering. |
| `entity_name` | `VARCHAR2(50)` | No | `nn_audit_entity` | Target table affected by the monitored operation. |
| `action_type` | `VARCHAR2(25)` | No | `nn_audit_action`, `ck_audit_action` | Constrained to `('INSERT', 'UPDATE', 'DELETE', 'BLOCKED_ATTEMPT')` for compliance auditing. |
| `record_ref` | `VARCHAR2(60)` | No | `nn_audit_rec_ref` | String representation of the affected row's PK (`permit_number`, `inspection_id`, etc.). |
| `changed_by` | `VARCHAR2(60)` | No | `nn_audit_changed_by`, `DEFAULT USER` | Captures the active Oracle database username (`USER`) automatically. |
| `event_timestamp` | `TIMESTAMP` | No | `nn_audit_ts`, `DEFAULT SYSTIMESTAMP` | Sub-second timestamp recording exact event time. |
| `old_value` | `VARCHAR2(500)` | Yes | — | Previous state/value prior to modification (`NULL` on `INSERT`). |
| `new_value` | `VARCHAR2(500)` | Yes | — | New state/value or trigger rejection reason logged (`NULL` on `DELETE`). |

---

### Staging Table (Part C — ETL): `STG_BUILDING_PERMITS`
- **Purpose:** Temporary all-text staging landing table holding all **198,900 raw CSV rows** (`43` raw fields) loaded untouched via SQL*Loader (`sqlldr`) so zero rows are rejected due to format mismatches before cleaning in `06_clean.sql`.
- **Columns:** All 43 columns mirror `data/raw/Building_Permits.csv` headers in order using `VARCHAR2(100..4000)` text types (nullable, no constraints during initial load).

---

## 2. Task 4 — Oracle Referential Actions Rules & Key-Update Strategy

| Rule | Oracle support | What happens when the parent changes | When and why to apply it |
|---|---|---|---|
| **ON DELETE CASCADE** | Supported | Deleting a parent row automatically deletes all matching child rows that reference it via that foreign key. | Apply when child rows are purely dependent/subordinate details (such as junction links or defect lines) that have no valid meaning once their parent disappears. |
| **ON DELETE SET NULL** | Supported (FK column must be nullable) | Deleting a parent row keeps all child rows intact, setting their referencing foreign-key column value to `NULL`. | Apply when historical child records (e.g., building permits or parcels) must be preserved for audit/reporting even if an optional lookup or contractor is retired or removed. |
| **NO ACTION / RESTRICT** | `NO ACTION` is Oracle's default (no clause written). The `RESTRICT` keyword is not supported in Oracle; it exists in MySQL and PostgreSQL. | Oracle blocks the `DELETE` (or parent key `UPDATE`) with `ORA-02292: integrity constraint violated - child record found` whenever any referencing child row exists. | Apply on legal, financial, or statutory compliance records (e.g., permit types, occupancy certificates, linked properties) where deleting a referenced parent would destroy mandatory audit trails. |
| **ON UPDATE CASCADE** | Not supported in Oracle (available in MySQL, PostgreSQL, SQL Server) | Not applicable natively in Oracle; updating a referenced parent PK directly fails with `ORA-02292` if child rows reference the old key value. | Not used directly in Oracle; instead, design schemas around immutable primary keys or handle rare natural-key changes explicitly in PL/SQL. |

### Handling Key Updates in Oracle Without `ON UPDATE CASCADE`
In StructuraSafe, we prevent key-update problems primarily by using immutable surrogate sequence keys (`zone_id`, `contractor_id`, `property_id`, `inspection_id`, `violation_id`, `certificate_id`, `audit_id`) whose primary-key values never change after creation. When a rare natural primary key (such as a `permit_number` typo correction) must be updated in Oracle, it is executed inside an atomic PL/SQL transaction: insert the parent row with the new key, update all child foreign keys to point to the new key, and then delete the old parent row (or temporarily mark the FK constraints `DEFERRABLE INITIALLY DEFERRED` until `COMMIT`).

---

## 3. Task 4 — Foreign-Key Decision Table (All 11 Schema Foreign Keys)

| Foreign key name | Child table | Parent table | Rule chosen | Why this rule |
|---|---|---|---|---|
| `fk_papp_ptype` | `PERMIT_APPLICATIONS` | `PERMIT_TYPES` | `NO ACTION` | Municipal permit records must never be silently orphaned or purged if a permit category is still in use. |
| `fk_papp_contr` | `PERMIT_APPLICATIONS` | `CONTRACTORS_ENGINEERS` | `ON DELETE SET NULL` | Historical permit filings must stay on record even if a contractor retires or leaves the registry. |
| `fk_bprop_ex_constr` | `BUILDING_PROPERTIES` | `CONSTRUCTION_TYPES` | `ON DELETE SET NULL` | Property structural records remain valid if an obsolete existing construction classification code is retired. |
| `fk_bprop_pr_constr` | `BUILDING_PROPERTIES` | `CONSTRUCTION_TYPES` | `ON DELETE SET NULL` | Property parcel history remains intact if a proposed construction class entry is retired. |
| `fk_bprop_zone` | `BUILDING_PROPERTIES` | `NEIGHBORHOOD_ZONES` | `ON DELETE SET NULL` | Building parcels persist even if municipal planning district or neighborhood boundaries are reorganized. |
| `fk_pplink_permit` | `PERMIT_PROPERTY_LINKS` | `PERMIT_APPLICATIONS` | `ON DELETE CASCADE` | A junction link has no standalone meaning without its parent permit and should vanish if that permit is removed. |
| `fk_pplink_prop` | `PERMIT_PROPERTY_LINKS` | `BUILDING_PROPERTIES` | `NO ACTION` | Prevents accidentally deleting a physical building parcel while permit links still reference it. |
| `fk_irec_permit` | `INSPECTION_RECORDS` | `PERMIT_APPLICATIONS` | `ON DELETE CASCADE` | Inspection schedules tied strictly to an uncertified/deleted permit application are cleaned up automatically. |
| `fk_irec_itype` | `INSPECTION_RECORDS` | `INSPECTION_TYPES` | `NO ACTION` | Mandatory regulatory milestone definitions cannot be deleted once field audit records reference them. |
| `fk_viol_irec` | `STRUCTURAL_VIOLATIONS` | `INSPECTION_RECORDS` | `ON DELETE CASCADE` | A deficiency citation belongs exclusively to the inspection visit where it was recorded and cannot exist without it. |
| `fk_ocert_permit` | `OCCUPANCY_CERTIFICATES` | `PERMIT_APPLICATIONS` | `NO ACTION` | Legal occupancy clearance history protects its parent permit from accidental deletion. |
