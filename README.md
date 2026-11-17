# StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System

**Course:** INSY 8311 — Database Development with PL/SQL  
**Academic Year:** 2026–2027 (Semester I)  
**Institution:** Adventist University of Central Africa (AUCA)  
**Instructor:** Eric Maniraguha  

---

## 1. Project Information
- **Project Title:** StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
- **Student Name:** Lin Shalom
- **Student ID:** 20251SEN193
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
- **Volume:** Over 198,000 historical municipal construction records (sample of 1,500–3,000 loaded into Oracle).
- **Licence:** Creative Commons / Open Data Commons (allows educational use).
- **Privacy:** Verified free of personal identifiable information (PII).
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

## 8. Directory Structure
```text
lin_20251SEN193_structuraSafe/
├── README.md
├── data/
│   ├── README.md
│   └── raw_building_permits.csv
├── docs/
│   ├── research/
│   │   └── research_log.md
│   ├── proposal/
│   │   └── project_proposal.md
│   └── presentation/
│       └── presentation_outline.md
├── sql/
│   ├── schema/
│   └── plsql/
└── innovation/
    └── app.py
```
