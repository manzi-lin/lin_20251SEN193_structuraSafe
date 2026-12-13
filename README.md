# StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System

**Course:** INSY 8311 — Database Development with PL/SQL  
**Academic Year:** 2026–2027 (Semester I)  
**Institution:** Adventist University of Central Africa (AUCA)  
**Instructor:** Eric Maniraguha  

---

## 1. Project Information
- **Project Title:** StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
- **Student Name:** UDAHEMUKA Manzi Lin Shalom
- **Student ID:** 20251SEN193
- **Class Group:** Group D (`grpd`)
- **Target Oracle PDB:** `grpd_20251sen193_lin_ssafe_db` (Admin Schema: `lin_admin`, Read-Only User: `ssafe_viewer`)
- **Repository Name:** `lin_20251SEN193_structuraSafe`
- **GitHub URL:** https://github.com/manzi-lin/lin_20251SEN193_structuraSafe
- **Domain:** Civil Engineering, Urban Construction & Municipal Safety Regulation

---

## 2. Problem Statement
Rapid urbanization and building construction booms demand rigorous municipal oversight to safeguard structural integrity and public safety. In many urban centers, construction auditing relies on fragmented manual paperwork or siloed document systems (such as generic permitting portals) where inspection logs exist merely as retrospective notes rather than active enforcement gates. As a result, developers occasionally proceed to advanced construction stages without passing prerequisite foundational or structural inspections, and occupancy certificates are sometimes issued despite unresolved structural flaws. StructuraSafe bridges this gap by implementing an enterprise-grade Oracle PL/SQL database that embeds structural milestone inspection hierarchies and automated stop-work rules directly within the database transaction layer.

---

## 3. Project Objectives
### Main Objective:
To design, model, and deploy a robust, 3NF-normalized Oracle PL/SQL relational database system that automates the verification of mandatory building inspection milestones and enforces structural safety compliance prior to occupancy clearance.

### Specific Objectives:
1. **Milestone Integrity Enforcement:** Implement database triggers that strictly block the progression of construction permits and prevent occupancy certificate issuance unless all mandatory structural inspection phases (foundation, framing, MEP, fire safety) have documented `PASSED` evaluations.
2. **Automated Stop-Work Sanctions:** Build automated event triggers that immediately freeze project permit status to `STOP_WORK_ORDER` upon detection of critical structural violations (e.g., rebar non-compliance, concrete load failure).
3. **Automated Fee & Penalty Assessment:** Develop PL/SQL stored functions and procedures using cursors to compute building permit fees by zoning classification and calculate progressive late fines for overdue inspection remediation.
4. **Interactive Innovation Layer:** Connect an interactive Python (Streamlit) web application to the live Oracle database to provide municipal civil inspectors with digital field inspection logging and dynamic compliance heatmaps.

---

## 4. Real-World Data Source
- **Dataset:** San Francisco Municipal Building Permits and Structural Compliance Dataset (Kaggle / San Francisco Open Data Portal).
- **Direct Kaggle URL:** https://www.kaggle.com/datasets/aparnashastry/building-permit-applications-data
- **Volume:** **198,900 records × 43 columns** (~18.9 MB compressed / ~179 MB raw CSV in `data/raw/Building_Permits.csv`; 2,356 master permits and 2,546 parcel links modeled in core 3NF tables).
- **Licence:** Open Data Commons Public Domain Dedication & License (PDDL) / Creative Commons (educational use allowed).
- **Privacy:** Verified free of personal identifiable information (PII).
- **Dataset Card & Quality Audit:** [data/dataset_card.md](data/dataset_card.md)
- **Attributes:** Permit Number, Permit Type, Current Status, Filed Date, Issued Date, Completed Date, Structural Notification, Proposed Stories, Estimated Cost, Street Name, Zipcode, Record ID.

---

## 5. Planned Database Architecture (3NF Entities)
1. `CONTRACTORS_ENGINEERS`: Registered civil engineers and contractors with accreditation license validity.
2. `BUILDING_PROJECTS`: Project details, cadastral parcel UPI, zoning tier, gross floor area, and structural risk rating.
3. `PERMIT_APPLICATIONS`: Application records, fee calculations, payment receipts, and overall lifecycle status.
4. `INSPECTION_TYPES`: Catalog of mandatory sequential milestones (Phase 1: Excavation & Foundation, Phase 2: Structural Concrete/Framing, Phase 3: MEP & Fire Protection, Phase 4: Final Occupancy Inspection).
5. `INSPECTION_RECORDS`: Field inspection logs, inspector identifiers, inspection dates, and result statuses.
6. `STRUCTURAL_VIOLATIONS`: Defect descriptions, severity tiers (`LOW`, `MEDIUM`, `HIGH`, `CRITICAL_STOP_WORK`), remediation deadlines, and penalty amounts.
7. `OCCUPANCY_CERTIFICATES`: Official clearance records granted only upon 100% compliance.
8. `AUDIT_LOG_EVENTS`: Comprehensive audit trail tracking permit status modifications, inspection grade overrides, and administrative actions.

---

## 6. Planned PL/SQL Features
- **Triggers:**
  - `TRG_CHECK_MILESTONE_PREREQUISITE`: Blocks logging an inspection for Phase $N$ if Phase $N-1$ does not hold a verified `PASSED` record.
  - `TRG_BLOCK_OCCUPANCY_CERTIFICATE`: Enforces a hard constraint preventing `INSERT` into `OCCUPANCY_CERTIFICATES` if any mandatory milestone is incomplete or if open structural violations exist.
  - `TRG_AUTO_STOP_WORK_ORDER`: Fires on insertion of any `CRITICAL_STOP_WORK` citation to automatically update `PERMIT_APPLICATIONS.Permit_Status` to `'STOP_WORK_ORDER'`.
- **Stored Procedures & Functions:**
  - `FN_CALCULATE_PERMIT_FEE`: Computes regulatory permit fees based on building zoning and gross floor area.
  - `SP_SCHEDULE_REINSPECTION`: Automatically enqueues a follow-up inspection when a site fails an audit.
  - `SP_EVALUATE_PROJECT_COMPLIANCE`: Cursor-driven procedure returning an aggregate structural safety score and list of pending defects.
- **Packages:**
  - `PKG_PERMIT_LIFECYCLE`: Encapsulates procedures for application review, fee settlement, permit activation, and certificate sign-off.
  - `PKG_INSPECTION_AUDITING`: Encapsulates inspection dispatching, defect logging, and fine penalty calculations.
- **Custom Exceptions:**
  - `E_UNRESOLVED_VIOLATIONS`: Raised when attempting to issue occupancy permits for non-compliant structures.
  - `E_EXPIRED_CONTRACTOR_LICENSE`: Raised when assigning a contractor whose accreditation has lapsed.

---

## 7. Innovation Layer (8 Marks)
- **Technology:** Python (Streamlit) connected live to the Oracle Database via `oracledb`.
- **Functionality:**
  - **Inspector Field Portal:** Allows civil inspectors to pull up active site permits, record inspection findings, and upload pass/fail results that trigger PL/SQL backend procedures.
  - **Municipal Compliance Dashboard:** Visualizes real-time metrics, active stop-work orders, overdue remediation citations, and permit compliance distributions across urban zones.

---

## 8. Phase I – Business Process Modeling

### Selected Business Process
**Building Permit Approval, Sequential Milestone Inspection & Structural Compliance Enforcement Process**  
This process governs how urban construction projects progress from initial permit filing and contractor license verification through sequential on-site engineering inspections (Foundation, Structural Framing, MEP/Fire Safety, and Final Audit) to legal Occupancy Certification. Database triggers enforce milestone sequencing, automatically trigger `STOP_WORK_ORDER` locks on critical defects, and prevent premature occupancy clearance while unresolved violations exist.

- **Modeling Tool Used:** `diagrams.net (draw.io)` (BPMN 2.0 Swimlane Diagram across 5 actors: Contractor/Civil Engineer, Municipal Permitting Clerk, Civil/Structural Inspector, Chief Structural Engineer, and StructuraSafe Oracle PL/SQL DB)
- **Published Diagram Link (Viewable without permission):** [Open Interactive BPMN Diagram (draw.io)](https://viewer.diagrams.net/?tags=%7B%7D&lightbox=1&viewer-ui=classic&highlight=0000ff&edit=_blank&layers=1&nav=1&title=StructuraSafe_BPMN.drawio&dark=auto#R5V1bk6I4G/41VvVezBYgiF4q0r1+a6sLOvPNlRUhKDsobsDudn/9JkCQQ+j20AjaW1NbTYAAeZ887zGx0VTWb5btwEZTbXDdhsCRf03FtMESgTU+sM1Gs98QBN1HO8PfIaADC857k+cRbsTnN2ANwyt6O9sx7c0SN04gWtt+0FsLrLeNZg//Hffg4IPBxttCw7fdDT6gvSXfgb7J+u0Jge3q2TUhuc98Cx/Gi4IcvoC5D1tk2rBE9J35Q4Nu/xu9Js9FrTvbhF7qQt91Hd/ephsNd7PBb5pqAwi5r+nLLNdJP3ULljDXoBvAybf+sE1/Fbbi1+MOJ/6A9nJFHx2fWQDj1xK5u030wIbQ5CxeFkB4eg1oZ9H13gqY7muiKT/OdLSR6/qFpw8iUaDjJLARPachPJ5+bzwMCG78y7vbYhHme4we4vl7Ovreq712wAYf9YwVxu0Q7N0dudrz8ejSox6CHgbOhHbFZ5qeAYEjfpHeykX2v+7Gx+AOG3A/yI9Q15RSV+jkEdFleO45iuu4KHitJg+FTnMR3I7cXzBxpiXKYpucsXAfevQhPD0On8OL0XHiPqttAcsIZiAZghfg7CBjRpPhVIVGm2t0RDIjGXO5u90i94XMXgUfPWPS8Hx3A7OTuXDKK+5669hgY5BbJsg1oOdFLwWRD98Sonpf7AlqgO4a+miPj1eJqdKRpLDj18TE4sQIV2+0ITzcpw9BNK2XcdfHYhFfE8HxZNQSJDImwgHMbOSu/LUToSAFNyYgM0iLGIOBtOaiLVitD5Am5JHWaRqSZbKQpuALETB8fGU4lBgM9otNRkDdLO0NhKgcIPAdjgEETkoBoSlVKPlAbnOG7BOQSAgf34z1E5H968r2ob4FBjnzilVkGg8gmJH4wLLfoMkQvyRAvsUSvwhM2ObiM1Q3CRkAcAUASfRkGpYBZTb14K9uNPFItfB1bwSGMc2MIDTxG5eCB7GVgwNtip4ipVmhXSU2fOD9Oh4agUFARB2I4gN4HK92OCBZoED2x6mZ3SIUbFKROLYBPtIXE/ydXgIhDamnNKQ+0U6zwbA/GD3NJ9r4f6oy1QOVdICSqj0PpvPuZDIcKN3pYDzSy4GTLOTgxLfS5MI304Cit1QHKPHWATUB+ySaHiHMoEiD/+ywbdIoNlKSmJqFmGKCJr7uAT9ljlnL33nB2PbDRxJt2SGI6w76icPfrgc3OQ03SZRqBjf+5glMg2uI/WEfZgmqDy0MKC/LYdD3HXLtIzZsPCbW9Kk2U6YzrTucfx+Mhwy04VtvAW68INUIb3Bjzpv1t6TEAjCeZUmpJAhARmlsGLstdq72CRw9IbDxS7Ol2nlbqp1GRzvDRm2xYh9LuK6Pxbd4PCgsaIC2JFny6T6W2V6IFmQB4Xm3sQ17G1pOgW70Q/9dcSD6VZJ7JbP87AL3ap9xyapTSQwUJMBRukYyuLYYaJqzNdJ3iGyLCKPvGrs1/oisDko53EPbgBvMdClNpIWaSBmPplpXmY41fa6OngYjVdVSmkhZQePXoZO5+ra10b4sjcOdbE9LVSqc5WuRe8bA0spdL7A6PxVHIplRTPViAcPgpdOViQUtrg2YuAIO/rSD9Clymo/lyLuVlzdtouSRYQ9Jrpw8FtdgD1HiAMeMzkFLxP+lpd75XWKJ2QAGU8wa/JtYNGnKmOzQMnSTXkIUcH0ELD/JBepc/f9koKn9+YE25thbUke6+luaXvrvOFWlIOljW1XMMAffqthUPZo6Ps1ULUaV1ZZ5mf8MU9WCUIDCe6ZqjJMQh9XF+lpiGhFCpeYpXBJQLNy3aq0TplYJwOXYyw0+wCrBh+gUtYJF7pBkGmbO1pL80Qc++DZ1d8YqNFEfFG3WxwzCDYNBCFES3IIHNL4r7gbFLXFEUEEwdNBH8LVBIkCGi8wkw20WXkB0spJrwlfF9pCG5W3DFxjJO7CkvJ1DyJK89Ck9Rr7+bGuGb6a+2V5kkp/+ehGf9qED/cPLdREeweBlaY9lTCRGMq0lpNW03EnPJBpFr8zRY4QBSk2mLfhw0uSmkyAYkgRPd/TaLYhnIms20cxZCAFWUYVbUjZNoAUIJ7h7zVblGRSJTajNKxFqHAX60GB7JwIZsxINe2dT8NP9Fma9wD8w4bhoz3T8mJZZMokyGOkTVSEn5tOfEzU8yyVaNVUZa/0rZlbaaaDJGaQJ7aqBJt880LC2M3eBa6DbgZ7p7sxcHVesvTQYqsaDhzD582megEh31h9MB6OnjHMQ6WwWlriHSVfXVXz68bE7GKr96mLbHbFG+Fq+FkW2Gei6gUhDhKtDyhZ4HpkQlQUaeD6T+W9W6QwEdNK+Bp2ITV7kZKbQFx2heUyYEpoyYAp56BJjN2WhfLddh5X4JwkvJkl8mCrTsV5Etr/PdNiHwHRwpyXxBwNQuUhlXK9JAw5ClaYQgQ4j9V9q+sPgZY6pqiBYNLn26VaxZUJOZObBlJUNrSzaSi4uY4DgI3NYqt4cpvXPWV4Rr2SmvKtMjjSHX+zAzdd9d/vth0vSW9wYmUTQKRIYeN6OWDGpytOR69tGLhsSWLfvp+dL4ZF8EvXDHLtYPYQKbJHbgVBYyxxVaQRckS5VdiBAIV6KYfJBxZBuLzffXIuQEq2cLksZHQEiORPrrBREBCsMr7xUXWTxPM9MxacTKifoIgNIQGKBK1tYP0bACCqCJkM8aPpf+P9cv1cOFgSa5ThBKcmVGiYBoxQQinQtQqHpj/NdZ+L6RowwHDyqyk9lqIaVOQpwjAarTrFr+PZLEBxOVH6N5kp3qMyw1lFpf49qNr32HgNxQRCZO5jQgRc+H46f5up3dTS9XsQmjhfSFRetTDlQ5cncVv1gd5oeo+UZkxXwAuPmG0+OEETwn53t2WlwTbWnufKHqvw5fx4MVX06HmGMaaqm/jUb6INpFmVacZzmWgjiMzE/Ia3F+CqJa/laVEnEwM8NxGQmyCaZgxrFZDhO+D1DGXyFAg8po6D+43M548T6D5aYi6o/eo4bUAYrtBtGbJJBmq7vw/XWZ8Zm8oqFexhr3W8Yshxfkq3LqDrl5TRs5Ezglq/U5yZJ/aNpojaVHp1jiOToQo8ActXVeXRodVAMiCpLf7DaKFiCc5tqQ0G2bxvEbY7lHS6MqDSan608r9zD6YD62ZonujjqxnKRES6DOQTeAquyO5uO59ignMx/jLU/59hIVDW2zxKtaiEdxgtYMjcmzjCrChUSmQnr3DfRInXdccMi6KzvEyq5UszVPAqzKWo+u5y0Uns1hOFVzJdSYagbK2junLDsyU5uPfCgT+Y6dnD6s6GKfZWD43JKAroh9HjRvGLe6EPQ1CDge7yjU1fUqOTvsBLvcedk96NIhG0n2JrtDmdB/CVcXjxXxs+T4aA7Ugo8ZGWHPPIGZGDjopxsNU5sVZe06cUxy/VEORP5q9h/LijNqsoQOkDqvKKG4POCUExy3WeAM1K2WaE91KLaqjZ+NH+8EXwBpRyxOPM0r2exsGSTOy0AHC/XegL5eFxvOFaw3aMoswkmmJ9zRdWmg0cSzlUjSQicOp+NNFUfD7+r/URKkk1GIQqzhhDzAalo8YyuCMNcp05JCdZVram8Xy8IGfaSM4lQvtKdW+iaYmjm9vnKbzzl7pBBE1rJHV+Svj/uhwLPRf7KXbob4KiH1t5hIhAAHq4Zuu42Quvf0Pf3EZrBznezWbOky8//zqxYNhamBFm8x1uSRWaIAxbQ6cV7kLH2FAo/Dn/oEvrJOX8mUBAkmvMlPczVCF04T+jJrVy+lsyFvJpMbf8SLqu4dVg0L4CF8MVgQVfN3rbExfMkflgyXEN5p9ysQvcrYRwVyz/e+qCIFhY5Xhi5t48K6RIeWNQWGBcQwTtAiBfB3rbMW3fIBCnvqNBrOooJPjIQmjki+Am920eFfAET5Ev864KLEg1FMYeDsGJqsHlxg4LdW0dE+wJE5CtrvwAipBwiUhsNx9v83TowOhcAg1FDcP/AaN2+zOkqjLOE3rpHoccV2kyPUbgDkZ8ZMDzUGdZQ4J/pMhYDIFV5d2cuI82tnscE9+kzFiMhLqe7caGfGTCsNRdc0WmU79Np5M+MKibHpIbAuMQUpDvrMK2C5h2I/MyQ4WFHiBoK/BOtgncAkNwlIWMUcA+PwHZgWMZ14wA5M76YHJ0aQqS03JJ4ByI/M3h4KC2vocCv6CnQWuu7Mw/ODCHWGhcfEsEn4uJOPchLAoh0rtwiMi6oROJySEiuaeg6EN1BYFngLgAGHaIvBgw+DwywoSkHunfMzQPjzFBkikWrB4YJvFVcGFwxSjJLUa6DlGP6pk/oIhT8cBbtZ+vawQ9HnNLL4W0n5O7GoTZXonQR1eZ2KPd8DOXzHsDT/RhPe0Awb8KhOE4wwTSLZVPqpLwkEEwR+YUnZb6A4PBDcBr8Fhevf40J2ezIqflCV4R80nxstT+j+zrPxvMj9PWNy10xQk/TWlkfnHsI9xUpPTJXn6nY4tPrVuJfIrmfyXJJ3oIipYbzpbRyBukOfIjzExe1KVqqka0SZi1G8C34qWSyhvQLMWR2ZR/dfLskY+W87uvMv+fXoNdmLlZqrBQUoXMPwSbeeIzi3QL8O0gpCpcUp/P1NW/LjPjkGZvu6nsHeLikNJ2vb2rpOgyS+Nnp5LZYEPm2Rda5BosYyE7k5q0gJbgGua7PuIKqNQS2q2fXhOlegrOmDZYIrKMT0Q2WTUaZtPwH)
- **Exported Diagram PDF:** [business_process_diagram.pdf](docs/business_process/business_process_diagram.pdf)
- **Supporting One-Page Explanation:** [business_process_explanation.pdf](docs/business_process/business_process_explanation.pdf)

---

## 9. Phase II – Data Sourcing, Normalization & Logical Design
The untouched San Francisco Municipal Building Permits dataset (**198,900 records × 43 columns**) is stored and audited in `data/` without edits, normalized step by step (`UNF → 1NF → 2NF → 3NF`) into **12 related 3NF tables**, and modeled in crow's-foot notation.

- **Dataset Card & Quality Audit:** [dataset_card.md](data/dataset_card.md)
- **Step-by-Step Normalization & 43-Field Mapping:** [normalization.md](docs/design/normalization.md)
- **Data Dictionary (Logical + Physical Oracle Types & Referential Actions):** [data_dictionary.md](docs/design/data_dictionary.md)
- **Physical Crow's-Foot ERD Source:** [StructuraSafe_ERD.drawio](docs/design/StructuraSafe_ERD.drawio)

![StructuraSafe Crow's-Foot ERD](docs/design/erd.png)

---

## 10. Phase III – Database (PDB) Creation
Created and configured the Oracle Database 21c Pluggable Database environment for StructuraSafe with persistent saved state, dedicated project tablespaces, DBA user privileges, CDB-level `ARCHIVELOG` mode, and EM Express monitoring:

- **PDB Name:** `grpd_20251sen193_lin_ssafe_db` (29 chars, `READ WRITE`, state saved)
- **PDB Admin User:** `lin_admin` (`DBA` role inside the PDB, default tablespace `structurasafe_data`, temp tablespace `structurasafe_temp`, unlimited quota on data and index tablespaces)
- **Tablespaces:**
  - `structurasafe_data`: 100M, `AUTOEXTEND ON NEXT 10M MAXSIZE 1G`
  - `structurasafe_idx`: 50M, `AUTOEXTEND ON NEXT 10M MAXSIZE 500M`
  - `structurasafe_temp`: 50M, `AUTOEXTEND ON NEXT 10M MAXSIZE 500M`
- **EM Express HTTPS Port:** `5593` (`https://localhost:5593/em`)
- **Archive Logging:** Enabled `ARCHIVELOG` mode at the local CDB (`ORCL`) container level
- **Setup Scripts:**
  - [01_create_pdb.sql](database/setup/01_create_pdb.sql)
  - [02_create_user.sql](database/setup/02_create_user.sql)
  - [03_tablespaces.sql](database/setup/03_tablespaces.sql)
  - [04_archive_log.sql](database/setup/04_archive_log.sql)
  - [05_verify.sql](database/setup/05_verify.sql)
- **Verification Output & Screenshots:** [screenshots/](screenshots/)

---

## 11. Phase IV – Tables, Data Loading & Validation
Designed the physical 3NF schema in Crow's-Foot notation, built all 12 tables with explicit named constraints and tablespace separation, cleaned and loaded real municipal permit data via SQL*Loader and PL/SQL ETL scripts, and validated constraints, referential actions, views, and analytical queries inside `grpd_20251sen193_lin_ssafe_db`:

- **Design Deliverables:**
  - Physical Crow's-Foot ERD matching all 12 tables, columns, Oracle data types, keys, cardinalities, and delete rules: [StructuraSafe_ERD.drawio](docs/design/StructuraSafe_ERD.drawio) / [erd.png](docs/design/erd.png)
  - Extended 3NF Data Dictionary with Oracle types, column justifications, Task 4 Referential Actions table, `ON UPDATE CASCADE` handling explanation, and 11-FK decision matrix: [data_dictionary.md](docs/design/data_dictionary.md)
- **DDL Scripts (`database/ddl/`):**
  - [01_create_tables.sql](database/ddl/01_create_tables.sql) — 8 sequences (`seq_*`) and 12 parent-first tables in `STRUCTURASAFE_DATA` with explicit `nn_*` NOT NULL constraints (zero `SYS_C...` names)
  - [02_constraints.sql](database/ddl/02_constraints.sql) — Named `pk_*`, `uq_*`, 11 `fk_*` (with `ON DELETE CASCADE`, `ON DELETE SET NULL`, and `NO ACTION`), and `ck_*` constraints (`ENABLED` & `VALIDATED`)
  - [03_indexes.sql](database/ddl/03_indexes.sql) — 10 FK indexes, 3 composite indexes, and 1 function-based index (`idx_bprop_upper_street`) in `STRUCTURASAFE_IDX`
  - [04_views.sql](database/ddl/04_views.sql) — Reporting (`vw_permit_compliance_report`), summary `GROUP BY` (`vw_neighborhood_safety_summary`), `WITH READ ONLY` (`vw_active_stop_work_orders`), and `WITH CHECK OPTION` (`vw_scheduled_inspections`) views
- **Staging, Cleaning & Data Loading (`database/dml/`):**
  - [stg_building_permits.ctl](database/dml/stg_building_permits.ctl) & [05_staging_load.sql](database/dml/05_staging_load.sql) — Loaded all **198,900** raw CSV rows as text into `STG_BUILDING_PERMITS` via SQL*Loader (`0` rejected/bad rows)
  - [06_clean.sql](database/dml/06_clean.sql) — Cleaned and typed **198,900** rows into `STG_BUILDING_PERMITS_CLEAN`, repairing 11 inverted `completed_date < issued_date` anomalies and logging all 7 ETL cleaning steps in `ETL_CLEANING_LOG`
  - [07_load_tables.sql](database/dml/07_load_tables.sql) — Populated all 12 3NF tables in parent-to-child order: `PERMIT_TYPES` (8), `CONSTRUCTION_TYPES` (5), `NEIGHBORHOOD_ZONES` (158), `CONTRACTORS_ENGINEERS` (150), `BUILDING_PROPERTIES` (2,172), `PERMIT_APPLICATIONS` (2,356), `PERMIT_PROPERTY_LINKS` (2,546), `INSPECTION_TYPES` (4), `INSPECTION_RECORDS` (3,456), `STRUCTURAL_VIOLATIONS` (799), `OCCUPANCY_CERTIFICATES` (67), `AUDIT_LOG_EVENTS` (268)
- **Testing & Validation (`database/tests/` & `queries/`):**
  - [08_constraint_tests.sql](database/tests/08_constraint_tests.sql) — Demonstrated negative test rejections (`PK`, `UNIQUE`, `FK`, `NOT NULL`, `CHECK`) and `DEFAULT` values
  - [09_cascade_tests.sql](database/tests/09_cascade_tests.sql) — Demonstrated `ON DELETE SET NULL`, `ON DELETE CASCADE`, and `NO ACTION` (`ORA-02292`)
  - [10_validation.sql](database/tests/10_validation.sql) — Confirmed zero orphan rows across all 11 FKs and 100% `ENABLED` / `VALIDATED` table constraints
  - [test_queries.sql](queries/test_queries.sql) — Multi-table joins, `GROUP BY ... HAVING`, correlated `EXISTS` subqueries, view queries/DML protection checks, and execution plan tests
- **Test Output & Screenshots:** [phase4_tests_output.txt](screenshots/phase4_tests_output.txt) & [screenshots/](screenshots/)

---

## 12. Phase V – PL/SQL Development
Implemented all database-layer business logic, milestone enforcement gates, bulk cursor processing, package encapsulation, transaction controls, and analytical window queries inside `grpd_20251sen193_lin_ssafe_db`:

- **Design Answers & Inventory:** [plsql/README.md](plsql/README.md) (Questions 1–8 mapped to StructuraSafe architecture)
- **Standalone Functions (`plsql/functions/`):**
  - [01_fn_calc_permit_fee.sql](plsql/functions/01_fn_calc_permit_fee.sql) — Calculation function (`fn_calc_permit_fee`)
  - [02_fn_validate_contractor.sql](plsql/functions/02_fn_validate_contractor.sql) — Validation function (`fn_validate_contractor`)
  - [03_fn_is_milestone_ready.sql](plsql/functions/03_fn_is_milestone_ready.sql) — Dynamic prerequisite validation (`fn_is_milestone_ready`)
  - [04_fn_get_permit_compliance_score.sql](plsql/functions/04_fn_get_permit_compliance_score.sql) — Lookup & compliance score (`fn_get_permit_compliance_score`)
- **Standalone Procedures (`plsql/procedures/`):**
  - [05_sp_register_permit_application.sql](plsql/procedures/05_sp_register_permit_application.sql) — Atomic permit intake (`IN`, `OUT`, `IN OUT`)
  - [06_sp_record_inspection_result.sql](plsql/procedures/06_sp_record_inspection_result.sql) — Sequential inspection & auto `STOP_WORK_ORDER` (`IN`, `IN OUT`, `OUT`)
  - [07_sp_issue_occupancy_certificate.sql](plsql/procedures/07_sp_issue_occupancy_certificate.sql) — Final occupancy clearance gate (`IN`, `OUT`)
  - [08_sp_batch_assess_late_fines.sql](plsql/procedures/08_sp_batch_assess_late_fines.sql) — Explicit cursor + `BULK COLLECT LIMIT 100` + `FORALL` late-fee processor
- **Package (`plsql/packages/`):**
  - [09_pkg_compliance_engine.sql](plsql/packages/09_pkg_compliance_engine.sql) — `pkg_compliance_engine` spec + body grouping constants, shared exceptions, reinspection scheduling, violation settlement/reinstatement, bulk district sweep, and private hidden helpers (`pr_write_audit_log`, `fn_priv_count_open_defects`)
- **Window-Function Analytics (`plsql/analytics/`):**
  - [01_rank_high_risk_neighborhoods.sql](plsql/analytics/01_rank_high_risk_neighborhoods.sql) — `DENSE_RANK()`, `RANK()`, `NTILE(4)`
  - [02_lag_lead_inspection_turnaround.sql](plsql/analytics/02_lag_lead_inspection_turnaround.sql) — `LAG()`, `LEAD()` turnaround gap analysis
  - [03_running_total_monthly_fees_fines.sql](plsql/analytics/03_running_total_monthly_fees_fines.sql) — Cumulative running `SUM() OVER` & 3-month rolling `AVG() OVER`
  - [04_contractor_violation_share_ranking.sql](plsql/analytics/04_contractor_violation_share_ranking.sql) — Partitioned Top-3 risk contractors (`ROW_NUMBER()`, share %)
- **Testing & Evidence (`tests/` & `screenshots/`):**
  - [01_plsql_unit_tests.sql](tests/01_plsql_unit_tests.sql), [02_transaction_rollback_tests.sql](tests/02_transaction_rollback_tests.sql), [03_run_analytics.sql](tests/03_run_analytics.sql)
  - [phase5_test_results.md](tests/phase5_test_results.md) & [phase5_tests_output.txt](screenshots/phase5_tests_output.txt)

---

## 13. Phase VI – Advanced Programming and Auditing
Implemented weekday/holiday DML enforcement triggers, autonomous auditing, least-privilege database roles, SQL injection protection, and real Oracle 21c SQL Trace / TKPROF optimization analysis inside `grpd_20251sen193_lin_ssafe_db`:

- **Holiday Calendar & Audit Trail (`plsql/triggers/`):**
  - [01_create_holidays_and_audit.sql](plsql/triggers/01_create_holidays_and_audit.sql) — `HOLIDAYS` table (seeded with upcoming-month holidays across Dec 2026–Feb 2027) & `DML_AUDIT_LOG` (`ALLOWED` / `DENIED`, user, timestamp, table, operation, record key, reason)
  - [02_pkg_audit_security_and_fn.sql](plsql/triggers/02_pkg_audit_security_and_fn.sql) — `fn_check_weekday_or_holiday`, `pkg_audit_security`, `PRAGMA AUTONOMOUS_TRANSACTION` audit writer (`pr_log_dml_audit`), and controlled test-date helper
- **Compound & Simple Triggers:**
  - [03_trg_compound_permit_apps.sql](plsql/triggers/03_trg_compound_permit_apps.sql) — Compound Trigger (`trg_cmp_permit_app_guard`) on `PERMIT_APPLICATIONS` avoiding `ORA-04091` mutating-table errors
  - [04_simple_triggers_protected_tables.sql](plsql/triggers/04_simple_triggers_protected_tables.sql) — 6 Simple Triggers protecting `CONTRACTORS_ENGINEERS`, `BUILDING_PROPERTIES`, `PERMIT_PROPERTY_LINKS`, `INSPECTION_RECORDS`, `STRUCTURAL_VIOLATIONS`, and `OCCUPANCY_CERTIFICATES`
- **Access Control & SQL Injection Defense:**
  - [05_security_and_sqli_protection.sql](plsql/triggers/05_security_and_sqli_protection.sql) — Read-only role `rl_ssafe_inspector_ro`, restricted user `ssafe_viewer` (blocked with `ORA-01031` / `ORA-00942`), and `sp_search_permit_safe` (strict regex whitelist + bind variables + autonomous SQLi logging)
- **Audit Queries, Trace & Report:**
  - [audit_log_queries.sql](queries/audit_log_queries.sql) — Summary counts, full audit trail, denied attempts, and upcoming-month holiday window queries
  - [04_phase6_trigger_security_tests.sql](tests/04_phase6_trigger_security_tests.sql) & [05_trace_transactions.sql](tests/05_trace_transactions.sql) — Trigger, SQLi, RBAC, and trace runners
  - [tx1_unoptimized_tkprof.txt](trace/tx1_unoptimized_tkprof.txt) vs. [tx2_optimized_tkprof.txt](trace/tx2_optimized_tkprof.txt) — Genuine TKPROF comparison (`0.78s`, 252 parses, 5,011 gets → `0.06s`, 2 parses, 41 gets: **13× faster**)
  - [phase6_report.pdf](docs/phase6_report.pdf) & [phase6_tests_output.txt](screenshots/phase6_tests_output.txt)

---

## 14. Phase VII – Innovation Layer
As proposed in Phase 0 ([project_proposal.md](docs/proposal/project_proposal.md)), StructuraSafe includes a live **Python + Streamlit** web portal connected directly to Oracle Database 21c via the official **`oracledb`** driver (thin mode). All business validation, milestone sequencing, fee computation, SQL injection blocking, and weekday/holiday DML enforcement stay inside Oracle PL/SQL—the UI cannot bypass database triggers.

- **Tooling:** Python 3.12+, Streamlit, `oracledb`, Plotly, Pandas
- **Innovation Folder & Run Guide:** [innovation/](innovation/) · [innovation/README.md](innovation/README.md) · [innovation/app.py](innovation/app.py)
- **Key Live Modules:**
  1. **Compliance Dashboard:** Real-time permit KPIs, neighborhood stop-work hotspots (`vw_neighborhood_safety_summary`), and active violations (`vw_active_stop_work_orders`).
  2. **Inspector Field Portal:** Live calls to `fn_get_permit_compliance_score`, `fn_is_milestone_ready`, `fn_calc_permit_fee`, `sp_record_inspection_result`, and `sp_issue_occupancy_certificate`.
  3. **Safe Permit Search:** Parameterized & regex-whitelisted search via `sp_search_permit_safe` (`ORA-20650` SQLi blocking).
  4. **Security, RBAC & Audit Monitor:** Live `DML_AUDIT_LOG` feed, `SSAFE_VIEWER` least-privilege demonstration (`ORA-01031` / `ORA-00942`), and live weekday trigger simulation (`ORA-20601`).
  5. **Window Analytics:** Live `DENSE_RANK()`, `NTILE(4)`, and rolling 3-month fee charts.
- **Final Presentation:** [GroupD_20251SEN193_Lin_StructuraSafe_presentation.pptx](docs/presentation/GroupD_20251SEN193_Lin_StructuraSafe_presentation.pptx)

---

## 15. Data Pipeline, Challenges & Future Work

![StructuraSafe End-to-End Data Pipeline](docs/pipeline/data_pipeline.png)

*(Editable draw.io diagram source: [StructuraSafe_Data_Pipeline.drawio](docs/pipeline/StructuraSafe_Data_Pipeline.drawio))*

### Challenges Faced & How They Were Solved
1. **Raw Dataset Anomalies (Phases II & IV):** `Building_Permits.csv` contained `(lat, lon)` stored as a single composite text field, 17,405 repeated multi-parcel `Permit Number` rows, and 11 `completed_date < issued_date` inversions. Resolved via `REGEXP_SUBSTR` coordinate splitting, introducing `PERMIT_PROPERTY_LINKS` as an M:N bridge table, and logging 7 deterministic cleaning rules inside `ETL_CLEANING_LOG` (`06_clean.sql`).
2. **Mutating Table Errors (`ORA-04091`, Phase VI):** Row-level triggers on `PERMIT_APPLICATIONS` cannot query row counts from the table currently under DML. Resolved by implementing a **Compound Trigger** (`trg_cmp_permit_app_guard`) that captures affected keys in `AFTER EACH ROW` and reads post-DML counts in `AFTER STATEMENT`.
3. **Locale-Independent Date Enforcement & Weekday Testing (Phase VI):** `TO_CHAR(dt, 'DY')` varies with OS regional settings, and weekday/holiday enforcement must work reliably during weekend testing. Resolved by specifying `'NLS_DATE_LANGUAGE=ENGLISH'` and building a controlled session hook (`pkg_audit_security.set_test_date` / `clear_test_date`) that runs real DML statements against simulated dates while defaulting strictly to `SYSDATE` in production.
4. **SQL Trace Diagnostics & Driver Integration (Phases VI–VII):** Pinpointed exact PDB trace output under `C:\APP\KIGALI\diag\rdbms\orcl\orcl\trace\` to benchmark a genuine **13.0×** `TKPROF` improvement (`0.78s -> 0.06s`), and switched Streamlit execution to `python -m streamlit` thin mode (`oracledb`) with zero hardcoded passwords.

### Future Work
1. **Row-Level Security with Oracle VPD / FGAC:** Automatically scope inspectors so each field engineer only views or inspects permits inside their assigned `supervisor_district`.
2. **Fine-Grained Auditing (`DBMS_FGA`):** Add column-level audit policies on fee waivers and `fine_status` changes to complement `DML_AUDIT_LOG`.
3. **Interactive GIS Risk Mapping:** Plot `BUILDING_PROPERTIES` latitude/longitude markers directly on a neighborhood risk heatmap inside the Streamlit portal.
4. **Scheduled Compliance Alerts (`DBMS_SCHEDULER`):** Run a nightly background job that flags upcoming remediation deadlines and expired contractor licenses automatically.

---

## 16. How to Run (Step-by-Step From PDB Creation to Innovation Portal)

> Replace `<your_sys_password>`, `<your_lin_admin_password>`, and `<your_viewer_password>` with your local Oracle credentials. Run all commands from the repository root (`lin_20251SEN193_structuraSafe`).

### Step 1: Create PDB, Admin User, Tablespaces & Verify (Phase III)
Connect to the CDB root as `SYSDBA` and run:
```sql
sqlplus sys/<your_sys_password>@localhost:1521/orcl as sysdba
@database/setup/01_create_pdb.sql
@database/setup/02_create_user.sql
@database/setup/03_tablespaces.sql
@database/setup/04_archive_log.sql
@database/setup/05_verify.sql
```

### Step 2: Build 3NF Schema, Load & Validate Data (Phase IV)
1. Create tables, constraints, indexes, views, and staging table as `lin_admin`:
```sql
sqlplus lin_admin/<your_lin_admin_password>@localhost:1521/grpd_20251sen193_lin_ssafe_db
@database/ddl/01_create_tables.sql
@database/ddl/02_constraints.sql
@database/ddl/03_indexes.sql
@database/ddl/04_views.sql
@database/dml/05_staging_load.sql
```
2. Bulk-load the untouched CSV into staging via SQL\*Loader (from shell):
```powershell
sqlldr userid=lin_admin/<your_lin_admin_password>@localhost:1521/grpd_20251sen193_lin_ssafe_db control=database/dml/stg_building_permits.ctl log=database/dml/stg_building_permits.log
```
3. Clean, load 12 tables, and run Phase IV verification tests in SQL\*Plus:
```sql
@database/dml/06_clean.sql
@database/dml/07_load_tables.sql
@database/tests/08_constraint_tests.sql
@database/tests/09_cascade_tests.sql
@database/tests/10_validation.sql
@queries/test_queries.sql
```

### Step 3: Deploy PL/SQL Logic & Run Phase V Tests
```sql
@plsql/functions/01_fn_calc_permit_fee.sql
@plsql/functions/02_fn_validate_contractor.sql
@plsql/functions/03_fn_is_milestone_ready.sql
@plsql/functions/04_fn_get_permit_compliance_score.sql
@plsql/procedures/05_sp_register_permit_application.sql
@plsql/procedures/06_sp_record_inspection_result.sql
@plsql/procedures/07_sp_issue_occupancy_certificate.sql
@plsql/procedures/08_sp_batch_assess_late_fines.sql
@plsql/packages/09_pkg_compliance_engine.sql
@tests/01_plsql_unit_tests.sql
@tests/02_transaction_rollback_tests.sql
@tests/03_run_analytics.sql
```

### Step 4: Deploy Triggers, Auditing, Security & Run Phase VI Tests
```sql
@plsql/triggers/01_create_holidays_and_audit.sql
@plsql/triggers/02_pkg_audit_security_and_fn.sql
@plsql/triggers/03_trg_compound_permit_apps.sql
@plsql/triggers/04_simple_triggers_protected_tables.sql
@plsql/triggers/05_security_and_sqli_protection.sql
@tests/04_phase6_trigger_security_tests.sql
@queries/audit_log_queries.sql
@tests/05_trace_transactions.sql
```
*(After `05_trace_transactions.sql`, run `tkprof <trace_file.trc> trace\tx1_unoptimized_tkprof.txt sys=no sort=prsela,exeela,fchela` and similarly for `tx2`.)*

### Step 5: Launch the Live Streamlit Innovation Portal (Phase VII)
```powershell
pip install -r innovation\requirements.txt
$env:SSAFE_DB_USER = "lin_admin"
$env:SSAFE_DB_PASSWORD = "<your_lin_admin_password>"
$env:SSAFE_DB_DSN = "localhost:1521/grpd_20251sen193_lin_ssafe_db"
python -m streamlit run innovation\app.py
```

---

## 17. References (APA Format)
- City of Kigali One-Stop Center. (2023). *Building Permit Management Information System (BPMIS)*. Rwanda Housing Authority. https://bpmis.gov.rw
- City of San Francisco Department of Building Inspection & Shastry, A. (2020). *Building Permit Applications and Structural Inspections Dataset*. Kaggle Datasets. https://www.kaggle.com/datasets/aparnashastry/building-permit-applications-data
- Eastman, C., Lee, J., Sacks, R., & Liston, K. (2018). *BIM Handbook: A Guide to Building Information Modeling for Owners, Designers, Engineers, Contractors, and Facility Managers* (3rd ed.). John Wiley & Sons. https://doi.org/10.1002/9781119287568
- National Institute of Statistics of Rwanda & Ministry of Infrastructure. (2022). *Rwanda Construction Sector & Urban Development Statistical Report 2022/2023*. Kigali: MININFRA / NISR. https://www.statistics.gov.rw
- Oracle Corporation. (2024). *Oracle Database PL/SQL Language Reference, 21c Database Documentation*. Redwood City, CA: Oracle Corporation. https://docs.oracle.com/en/database/oracle/oracle-database/21/lnpls/
- Oracle Corporation. (2025). *python-oracledb Documentation: Thin and Thick Modes for Oracle Database*. Oracle GitHub. https://python-oracledb.readthedocs.io/
- Streamlit Inc. (2025). *Streamlit Documentation: Build Data Apps in Python*. Snowflake / Streamlit. https://docs.streamlit.io/
- Zhang, J., & El-Gohary, N. M. (2016). Automated information extraction to support building code compliance checking. *Journal of Computing in Civil Engineering*, 30(2), 04015014. https://doi.org/10.1061/(ASCE)CP.1943-5487.0000494

---

## 18. Directory Structure
```text
lin_20251SEN193_structuraSafe/
├── README.md
├── .gitignore
├── data/
│   ├── raw/
│   │   └── Building_Permits.csv
│   ├── dataset_card.md
│   └── README.md
├── database/
│   ├── setup/
│   │   ├── 01_create_pdb.sql
│   │   ├── 02_create_user.sql
│   │   ├── 03_tablespaces.sql
│   │   ├── 04_archive_log.sql
│   │   └── 05_verify.sql
│   ├── ddl/
│   │   ├── 01_create_tables.sql
│   │   ├── 02_constraints.sql
│   │   ├── 03_indexes.sql
│   │   └── 04_views.sql
│   ├── dml/
│   │   ├── stg_building_permits.ctl
│   │   ├── stg_building_permits.log
│   │   ├── 05_staging_load.sql
│   │   ├── 06_clean.sql
│   │   └── 07_load_tables.sql
│   └── tests/
│       ├── 08_constraint_tests.sql
│       ├── 09_cascade_tests.sql
│       └── 10_validation.sql
├── plsql/
│   ├── README.md
│   ├── functions/
│   │   ├── 01_fn_calc_permit_fee.sql
│   │   ├── 02_fn_validate_contractor.sql
│   │   ├── 03_fn_is_milestone_ready.sql
│   │   └── 04_fn_get_permit_compliance_score.sql
│   ├── procedures/
│   │   ├── 05_sp_register_permit_application.sql
│   │   ├── 06_sp_record_inspection_result.sql
│   │   ├── 07_sp_issue_occupancy_certificate.sql
│   │   └── 08_sp_batch_assess_late_fines.sql
│   ├── packages/
│   │   └── 09_pkg_compliance_engine.sql
│   ├── triggers/
│   │   ├── 01_create_holidays_and_audit.sql
│   │   ├── 02_pkg_audit_security_and_fn.sql
│   │   ├── 03_trg_compound_permit_apps.sql
│   │   ├── 04_simple_triggers_protected_tables.sql
│   │   └── 05_security_and_sqli_protection.sql
│   └── analytics/
│       ├── 01_rank_high_risk_neighborhoods.sql
│       ├── 02_lag_lead_inspection_turnaround.sql
│       ├── 03_running_total_monthly_fees_fines.sql
│       └── 04_contractor_violation_share_ranking.sql
├── queries/
│   ├── test_queries.sql
│   └── audit_log_queries.sql
├── trace/
│   ├── tx1_unoptimized_tkprof.txt
│   └── tx2_optimized_tkprof.txt
├── tests/
│   ├── 01_plsql_unit_tests.sql
│   ├── 02_transaction_rollback_tests.sql
│   ├── 03_run_analytics.sql
│   ├── 04_phase6_trigger_security_tests.sql
│   ├── 05_trace_transactions.sql
│   └── phase5_test_results.md
├── docs/
│   ├── research/
│   │   └── research_log.md
│   ├── proposal/
│   │   └── project_proposal.md
│   ├── business_process/
│   │   ├── business_process_diagram.pdf
│   │   └── business_process_explanation.pdf
│   ├── design/
│   │   ├── normalization.md
│   │   ├── StructuraSafe_ERD.drawio
│   │   ├── erd.png
│   │   └── data_dictionary.md
│   ├── pipeline/
│   │   ├── StructuraSafe_Data_Pipeline.drawio
│   │   └── data_pipeline.png
│   ├── presentation/
│   │   ├── presentation_outline.md
│   │   └── GroupD_20251SEN193_Lin_StructuraSafe_presentation.pptx
│   └── phase6_report.pdf
├── innovation/
│   ├── README.md
│   ├── app.py
│   ├── requirements.txt
│   ├── .env.example
│   └── screenshots/
│       ├── innovation_01_dashboard.png
│       ├── innovation_02_inspector_portal.png
│       └── innovation_03_sqli_and_audit.png
└── screenshots/
    ├── EM Express.png
    ├── EM_Express_Tablespaces.png
    ├── 05_verify_output.txt
    ├── phase4_tests_output.txt
    ├── phase5_tests_output.txt
    ├── phase6_tests_output.txt
    ├── phase4_01_constraint_tests.png
    ├── phase4_02_cascade_tests.png
    ├── phase4_03_validation.png
    ├── phase5_01_compile_and_units.png
    ├── phase5_02_rollback_proof.png
    ├── phase5_03_analytics_rank.png
    ├── phase5_04_analytics_trends.png
    ├── phase6_01_triggers_rules.png
    ├── phase6_02_sqli_and_privs.png
    ├── phase6_03_audit_log.png
    └── phase6_04_tkprof_compare.png
```
