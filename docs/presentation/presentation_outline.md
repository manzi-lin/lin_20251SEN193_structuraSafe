# StructuraSafe — Presentation Outline (10–12 Slides)

**Course:** INSY 8311: Database Development with PL/SQL  
**Project:** StructuraSafe (Urban Building Permit Inspection & Structural Safety Compliance System)  
**File Location:** `docs/presentation/presentation_outline.md`  

---

### Slide 1: Title & Administrative Details
- **Title:** StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
- **Student Name:** Lin Shalom
- **Student ID:** 20251SEN193
- **Course Code & Name:** INSY 8311 & Database Development with PL/SQL
- **Instructor:** Eric Maniraguha
- **Institution:** Adventist University of Central Africa (AUCA)
- **GitHub Repository Link:** https://github.com/manzi-lin/lin_20251SEN193_structuraSafe

---

### Slide 2: Background & Problem: Who is Affected and Why it Matters
- **Urban Context:** Rapid growth in construction across expanding urban centers requires strict enforcement of engineering safety standards.
- **Affected Stakeholders:** 
  - Municipal building inspectors and city planning authorities.
  - Civil engineers and building contractors.
  - The general public and building occupants whose lives depend on structural stability.
- **Core Problem:**
  - Milestone inspections (foundation, structural concrete, fire safety) are often treated as isolated paperwork.
  - Developers sometimes proceed with framing or floor additions before foundational sign-offs are granted.
  - Occupancy certificates are occasionally issued despite open structural deficiency notices, leading to structural failures and costly retrofits.

---

### Slide 3: Motivation: Why You Chose This Project
- **Civil Engineering Gap:** While other systems focus on general administrative tasks (e.g., student or retail management), critical physical infrastructure safety remains underserved by transactional databases.
- **Data Integrity at the Storage Tier:** Preventing structural disasters requires enforceable business rules at the database engine tier—rules that cannot be bypassed by frontend user errors or shortcuts.
- **High National Relevance:** Aligns with urban development goals in Rwanda and regional infrastructure master plans prioritizing structural resilience and public safety.

---

### Slide 4: Objectives: One Main Objective, at Least Three Specific Ones
- **Main Objective:**
  - To design and implement a 3NF-normalized Oracle PL/SQL database that automates construction milestone compliance auditing and enforces structural safety rules prior to occupancy clearance.
- **Specific Objectives:**
  1. **Enforce Milestone Sequencing:** Implement database triggers that programmatically block downstream inspection logging until foundational prerequisite phases pass.
  2. **Automate Stop-Work Sanctions:** Implement automated triggers that instantly place a project on `STOP_WORK_ORDER` when critical structural flaws are logged.
  3. **Automate Fee and Penalty Computation:** Develop PL/SQL stored functions and cursors to compute permit fees by gross floor area and apply progressive fines for unresolved violations.
  4. **Deploy an Interactive Innovation Layer:** Connect a live Python (Streamlit) inspection web application for field inspectors and municipal administrators.

---

### Slide 5: Research: Existing Solutions and Their Gaps
- **Existing Solutions:**
  - Systems like BPMIS (Building Permit Management Information System) digitize permit applications and architectural document uploads.
  - Commercial BIM (Building Information Modeling) tools inspect 3D models before construction starts.
- **Critical Gaps Identified:**
  - *Retrospective Logging:* Existing portals act as document archives; inspection results are entered after the fact without transactional enforcement.
  - *Lack of Gating Constraints:* No hard relational database locks prevent issuing an occupancy permit while inspection violations remain active.
  - *Decoupled Application Logic:* Rules reside in application code rather than inside the database, making them vulnerable to direct data manipulation.

---

### Slide 6: Data Source: Dataset, Link, Size, and Sample Records
- **Dataset:** San Francisco Municipal Building Permits and Structural Compliance Dataset.
- **Source Link:** https://www.kaggle.com/datasets/aparnashastry/building-permit-applications-data
- **Volume:** Over 198,000 real municipal records (sample of 1,500–3,000 records loaded into Oracle PDB).
- **Licence & Privacy:** Open Data Commons / Creative Commons (educational use allowed; anonymized, 0% PII).
- **Sample Records:**
  | PERMIT_ID | PROJECT_TYPE | ESTIMATED_COST | PROPOSED_STORIES | STATUS | STRUCTURAL_NOTIF |
  |---|---|---|---|---|---|
  | 201602250419 | New Construction | $4,500,000.00 | 8 | issued | Y |
  | 201601147311 | Additions/Repairs | $185,000.00 | 4 | suspended | Y |
  | 201505065519 | OTC Alterations | $4,000.00 | 6 | complete | N |

---

### Slide 7: Proposed Solution and Innovation
- **Proposed Solution:** An Oracle PL/SQL database system that manages the complete lifecycle: Contractor Registration $\rightarrow$ Permit Assessment $\rightarrow$ Milestone Inspections $\rightarrow$ Violation Resolution $\rightarrow$ Occupancy Certification.
- **Innovation (8 Marks Category: User Interface & Analytics):**
  - **Live Python (Streamlit) Web Application** connected directly to Oracle Database via `oracledb`.
  - **Inspector Field Station:** Allows civil inspectors on-site to input milestone findings, instantly triggering PL/SQL validation logic.
  - **Executive Safety Dashboard:** Visualizes real-time city-wide compliance rates, active stop-work orders, and high-risk structural defects.

---

### Slide 8: Planned Database: Main Tables and How They Relate
- **Entity Relationship Overview (3NF Normalized):**
  - `CONTRACTORS_ENGINEERS` $(1) \longleftrightarrow (M)$ `BUILDING_PROJECTS`
  - `BUILDING_PROJECTS` $(1) \longleftrightarrow (1)$ `PERMIT_APPLICATIONS`
  - `PERMIT_APPLICATIONS` $(1) \longleftrightarrow (M)$ `INSPECTION_RECORDS`
  - `INSPECTION_TYPES` $(1) \longleftrightarrow (M)$ `INSPECTION_RECORDS`
  - `INSPECTION_RECORDS` $(1) \longleftrightarrow (M)$ `STRUCTURAL_VIOLATIONS`
  - `PERMIT_APPLICATIONS` $(1) \longleftrightarrow (0..1)$ `OCCUPANCY_CERTIFICATES`
  - `AUDIT_LOG_EVENTS` (Autonomous system-wide tracking table)

---

### Slide 9: PL/SQL Approach: Explicit Features & Enforcement Rules
*(Highlighting exact operational locations for each feature)*
- **Triggers:**
  - `TRG_CHECK_MILESTONE_PREREQUISITE`: Blocks inserting a Phase 2 (Framing) inspection if Phase 1 (Foundation) does not have a `PASSED` record.
  - `TRG_BLOCK_OCCUPANCY_CERTIFICATE`: Aborts insertion into `OCCUPANCY_CERTIFICATES` if any mandatory inspection is missing or if unresolved violations exist.
  - `TRG_AUTO_STOP_WORK_ORDER`: Immediately updates `PERMIT_APPLICATIONS.Permit_Status` to `'STOP_WORK_ORDER'` when a `CRITICAL_STOP_WORK` violation is logged.
- **Procedures & Cursors:**
  - `SP_SCHEDULE_REINSPECTION`: Automatically generates a follow-up inspection record 14 days after a failed audit.
  - `SP_EVALUATE_PROJECT_COMPLIANCE`: Uses an explicit cursor to iterate through all milestone phases for a project to compute a structural safety score.
- **Functions:**
  - `FN_CALCULATE_PERMIT_FEE`: Computes regulatory permit fees using gross floor area ($m^2$) and zoning tier multipliers.
- **Packages:**
  - `PKG_PERMIT_LIFECYCLE`: Packages permit application processing, fee validation, status updates, and occupancy sign-off.
  - `PKG_INSPECTION_AUDITING`: Encapsulates inspection dispatching, defect logging, and penalty calculations.
- **Exceptions:**
  - `E_UNRESOLVED_VIOLATIONS`: Custom exception raised when an unauthorized user attempts to issue an occupancy permit for a cited building.

---

### Slide 10: Expected Results: What You Will Demonstrate
- **Live Oracle Database Execution:**
  1. Demonstrate a simulated building project progressing through initial permit application and fee calculation.
  2. Attempt to log an advanced framing inspection without passing the foundation phase $\rightarrow$ Verify that PL/SQL trigger throws an error and blocks execution.
  3. Log a critical structural defect $\rightarrow$ Verify that database trigger instantly changes permit status to `'STOP_WORK_ORDER'`.
  4. Attempt to insert an Occupancy Certificate while violations exist $\rightarrow$ Verify that trigger aborts transaction.
  5. Resolve the defect, pass final inspection, and successfully generate the Certificate of Occupancy.
- **Live Streamlit Demonstration:** Show the real-time UI reflecting these transactional changes immediately.

---

### Slide 11: Future Improvements & Limitations
- **Current Scope / Limitations:**
  - Focuses on municipal building permitting and structural milestones; does not replace full 3D architectural CAD modeling.
  - Designed for municipal civil authorities rather than private subcontractor internal accounting.
- **Future Enhancements:**
  - Integration with IoT sensors embedded in high-rise concrete structures for automated curing and load stress telemetry.
  - Mobile biometric authentication for on-site inspectors to eliminate fraudulent proxy sign-offs.

---

### Slide 12: References (APA)
- City of Kigali One-Stop Center. (2023). *Building Permit Management Information System (BPMIS)*. Rwanda Housing Authority.
- City of San Francisco Department of Building Inspection & Shastry, A. (2020). *Building Permit Applications and Structural Inspections Dataset*. Kaggle Datasets.
- Eastman, C., Lee, J., Sacks, R., & Liston, K. (2018). *BIM Handbook: A Guide to Building Information Modeling for Owners, Designers, Engineers, Contractors, and Facility Managers* (3rd ed.). John Wiley & Sons.
- National Institute of Statistics of Rwanda & Ministry of Infrastructure. (2022). *Rwanda Construction Sector & Urban Development Statistical Report 2022/2023*. Kigali: MININFRA / NISR.
- Oracle Corporation. (2024). *Oracle Database PL/SQL Language Reference, 19c / 21c Database Documentation*. Redwood City, CA: Oracle Corporation.
- Zhang, J., & El-Gohary, N. M. (2016). Automated information extraction to support building code compliance checking. *Journal of Computing in Civil Engineering*, 30(2), 04015014.
