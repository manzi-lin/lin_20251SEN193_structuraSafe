# PROJECT PROPOSAL: STRUCTURASAFE
## Urban Building Permit Inspection & Structural Safety Compliance System

**Course:** INSY 8311 & Database Development with PL/SQL  
**Academic Year:** 2026–2027 (Semester I)  
**Instructor:** Eric Maniraguha  
**Institution:** Adventist University of Central Africa (AUCA) — Faculty of Information Technology  
**Student Name:** Lin Shalom  
**Student ID:** 20251SEN193  
**GitHub Repository:** https://github.com/manzi-lin/lin_20251SEN193_structuraSafe  

---

### 1. Title
**StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System**

### 2. Problem Statement
Urban development in growing metropolitan regions is characterized by rapid commercial and multi-residential construction. Ensuring structural safety requires rigorous adherence to building codes through multi-stage milestone inspections: excavation and foundation, structural concrete and framing, mechanical/electrical/plumbing (MEP), and final life-safety fire inspections. 

In practice, municipal building oversight faces severe structural enforcement challenges:
1. **Unenforced Milestone Dependencies:** In existing administrative systems (e.g., standard document portals), inspection logs are recorded as disconnected retrospective notes. Developers sometimes pour concrete or erect higher floors before the prerequisite foundational inspections have formally passed.
2. **Premature Occupancy Clearance:** Due to decoupled databases, occupancy certificates are occasionally granted while critical safety citations or structural defect notices remain unresolved.
3. **Manual and Delayed Sanctions:** Issuing stop-work orders currently requires bureaucratic delays, allowing non-compliant construction to continue on-site and endangering human life.

### 3. Proposed Solution
**StructuraSafe** is an enterprise Oracle relational database system with an intelligent PL/SQL programming layer designed to govern the full lifecycle of municipal construction permitting and structural inspection compliance. StructuraSafe enforces business rules at the core database level rather than leaving them to fragile application frontends:
- **Hierarchical Phase Dependency:** PL/SQL database triggers programmatically block the entry of subsequent inspection phases until prerequisite milestone stages have been certified as `PASSED`.
- **Automated Stop-Work Sanctions:** When an inspector records a critical structural defect (e.g., substandard rebar diameter or concrete compressive strength failure), an automated database trigger immediately updates the building's permit status to `STOP_WORK_ORDER` and generates an audit citation.
- **Strict Occupancy Gating:** The issuance of a Certificate of Occupancy is constrained by atomic database rules: insertion into the clearance table is rejected if any mandatory inspection is missing or if any outstanding violation remains open.

### 4. Data Source
The project utilizes the **San Francisco Municipal Building Permits and Structural Compliance Dataset** (sourced from Kaggle / San Francisco Open Data Portal):
- **Volume:** Over 198,000 historical municipal construction records (sample of 1,500–3,000 records loaded into Oracle PDB).
- **Attributes:** Permit Number, Permit Type, Current Status, Filed Date, Issued Date, Completed Date, Structural Notification, Proposed Stories, Estimated Cost, Street Name, Zipcode, Record ID.
- **Compliance:** Licenced for educational use (Creative Commons / Open Data Commons), verified anonymized, and devoid of personal identifiable information (PII).

### 5. Planned Tables (3NF Normalization)
The database structure is normalized to Third Normal Form (3NF) to eliminate update and deletion anomalies:
1. `CONTRACTORS_ENGINEERS`: Stores certified engineers and contractors (`Contractor_ID` [PK], `License_No`, `Full_Name`, `Specialization`, `License_Expiry`, `Status`).
2. `BUILDING_PROJECTS`: Master project entity (`Project_ID` [PK], `Project_Title`, `Parcel_UPI`, `Zoning_Type`, `Risk_Category`, `Gross_Floor_Area_M2`, `Contractor_ID` [FK]).
3. `PERMIT_APPLICATIONS`: Application lifecycle (`Permit_ID` [PK], `Project_ID` [FK], `Application_Date`, `Permit_Type`, `Permit_Fee`, `Fee_Status`, `Permit_Status`, `Issue_Date`).
4. `INSPECTION_TYPES`: Catalog of mandatory sequential phases (`Type_ID` [PK], `Type_Name`, `Phase_Sequence_Order`, `Mandatory_Flag`, `Description`).
5. `INSPECTION_RECORDS`: Field inspection logs (`Inspection_ID` [PK], `Permit_ID` [FK], `Type_ID` [FK], `Inspector_ID`, `Scheduled_Date`, `Inspection_Date`, `Result_Status`, `Notes`).
6. `STRUCTURAL_VIOLATIONS`: Defect tracking (`Violation_ID` [PK], `Inspection_ID` [FK], `Severity_Level`, `Description`, `Remediation_Deadline`, `Fine_Amount`, `Fine_Status`).
7. `OCCUPANCY_CERTIFICATES`: Final clearance entity (`Certificate_ID` [PK], `Permit_ID` [FK, Unique], `Certificate_Number`, `Issue_Date`, `Approved_By`).
8. `AUDIT_LOG_EVENTS`: Security and state changes (`Audit_ID` [PK], `Entity_Name`, `Action_Type`, `Record_ID`, `Changed_By`, `Timestamp`, `Old_Value`, `New_Value`).

### 6. Planned PL/SQL Features
- **Triggers:**
  - `TRG_CHECK_MILESTONE_PREREQUISITE`: Enforces that Phase $N$ cannot be logged unless Phase $N-1$ is recorded as `PASSED`.
  - `TRG_BLOCK_OCCUPANCY_CERTIFICATE`: Raises an application error if an occupancy certificate is attempted for any permit with incomplete mandatory milestones or active violations.
  - `TRG_AUTO_STOP_WORK_ORDER`: Immediately transitions `PERMIT_APPLICATIONS.Permit_Status` to `'STOP_WORK_ORDER'` upon insertion of a `CRITICAL_STOP_WORK` violation.
- **Procedures & Functions:**
  - `FN_CALCULATE_PERMIT_FEE`: Computes regulatory assessment fees dynamically using zoning tier multipliers and total square meters.
  - `SP_SCHEDULE_REINSPECTION`: Automatically generates and schedules a priority reinspection record for failed audits.
  - `SP_EVALUATE_PROJECT_COMPLIANCE`: Cursor-based procedure analyzing all inspection stages for a project and producing a compliance summary.
- **Packages:**
  - `PKG_PERMIT_LIFECYCLE`: Manages application intake, fee verification, status transitions, and occupancy clearances.
  - `PKG_INSPECTION_AUDITING`: Governs inspector dispatching, violation escalations, penalty fine calculations, and audit logs.
- **Custom Exceptions:**
  - `E_UNRESOLVED_VIOLATIONS`: Prevents permit elevation while unresolved safety citations exist.
  - `E_EXPIRED_CONTRACTOR_LICENSE`: Halts project assignment if an engineer's professional license has expired.

### 7. Innovation Layer (8 Marks)
The database will be integrated with an interactive **Python (Streamlit)** web application connected directly to Oracle Database via the official `oracledb` driver:
- **Civil Inspector Field Interface:** Enables on-site municipal inspectors to query active projects, submit milestone inspection results in real time, and trigger backend PL/SQL validation procedures.
- **Municipal Compliance Dashboard:** Provides executive-level visualizations of structural compliance rates, active stop-work orders, violation hot-spots across city zones, and inspector audit histories.
- **Demonstration:** A live working connection will be showcased during Phase VII, proving that business rules are enforced directly by Oracle PL/SQL triggers and procedures.

---

### 8. References (APA)
- City of Kigali One-Stop Center. (2023). *Building Permit Management Information System (BPMIS)*. Rwanda Housing Authority. https://bpmis.gov.rw
- City of San Francisco Department of Building Inspection & Shastry, A. (2020). *Building Permit Applications and Structural Inspections Dataset*. Kaggle Datasets. https://www.kaggle.com/datasets/aparnashastry/building-permit-applications-data
- Eastman, C., Lee, J., Sacks, R., & Liston, K. (2018). *BIM Handbook: A Guide to Building Information Modeling for Owners, Designers, Engineers, Contractors, and Facility Managers* (3rd ed.). John Wiley & Sons. https://doi.org/10.1002/9781119287568
- National Institute of Statistics of Rwanda & Ministry of Infrastructure. (2022). *Rwanda Construction Sector & Urban Development Statistical Report 2022/2023*. Kigali: MININFRA / NISR. https://www.statistics.gov.rw
- Oracle Corporation. (2024). *Oracle Database PL/SQL Language Reference, 19c / 21c Database Documentation*. Redwood City, CA: Oracle Corporation. https://docs.oracle.com/en/database/oracle/oracle-database/19/lnpls/
- Zhang, J., & El-Gohary, N. M. (2016). Automated information extraction to support building code compliance checking. *Journal of Computing in Civil Engineering*, 30(2), 04015014. https://doi.org/10.1061/(ASCE)CP.1943-5487.0000494
