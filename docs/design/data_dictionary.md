# Phase II — Logical Data Dictionary (3NF Blueprint)

**Project:** StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System  
**Course:** INSY 8311 & Database Development with PL/SQL  
**Student:** UDAHEMUKA Manzi Lin Shalom (ID: 20251SEN193)  
**Note:** Per Phase II guidelines, Oracle physical data types and column sizes are intentionally omitted here and will be assigned during Phase IV physical implementation.

---

## 1. Entity Relationships, Cardinality & Optionality

| Parent Entity | Relationship | Child Entity | Cardinality & Optionality (Crow's-Foot) |
|---|---|---|---|
| `PERMIT_TYPES` | categorizes | `PERMIT_APPLICATIONS` | One-to-Many (`1` mandatory parent to `0..N` optional children) |
| `CONTRACTORS_ENGINEERS` | submits / oversees | `PERMIT_APPLICATIONS` | One-to-Many (`0..1` optional parent for legacy rows to `0..N` children) |
| `CONSTRUCTION_TYPES` | classifies existing structure | `BUILDING_PROPERTIES` | One-to-Many (`0..1` optional parent to `0..N` children) |
| `CONSTRUCTION_TYPES` | classifies proposed structure | `BUILDING_PROPERTIES` | One-to-Many (`0..1` optional parent to `0..N` children) |
| `NEIGHBORHOOD_ZONES` | locates | `BUILDING_PROPERTIES` | One-to-Many (`0..1` optional parent to `0..N` children) |
| `PERMIT_APPLICATIONS` | covers (junction) | `PERMIT_PROPERTY_LINKS` | One-to-Many (`1` mandatory parent to `1..N` mandatory children) |
| `BUILDING_PROPERTIES` | is referenced by (junction) | `PERMIT_PROPERTY_LINKS` | One-to-Many (`1` mandatory parent to `1..N` mandatory children) |
| `PERMIT_APPLICATIONS` | undergoes (junction) | `INSPECTION_RECORDS` | One-to-Many (`1` mandatory parent to `0..N` optional children) |
| `INSPECTION_TYPES` | defines milestone for | `INSPECTION_RECORDS` | One-to-Many (`1` mandatory parent to `0..N` optional children) |
| `INSPECTION_RECORDS` | triggers / records | `STRUCTURAL_VIOLATIONS` | One-to-Many (`1` mandatory parent to `0..N` optional children) |
| `PERMIT_APPLICATIONS` | receives | `OCCUPANCY_CERTIFICATES` | One-to-One (`1` mandatory parent to `0..1` optional child) |
| `AUDIT_LOG_EVENTS` | records system actions | *(System-wide ledger)* | Standalone immutable audit entity |

---

## 2. Entity & Column Definitions

### Entity 1: `PERMIT_TYPES`
Lookup catalog of official municipal building permit categories.

| Column Name | Key | Meaning | Required | Unique |
|---|---|---|---|---|
| `Permit_Type_ID` | PK | Official numeric code identifying the permit category | Yes | Yes |
| `Permit_Type_Definition` | — | Descriptive name of the permit type (e.g., new construction, demolitions) | Yes | Yes |

### Entity 2: `CONSTRUCTION_TYPES`
Lookup catalog classifying structural building materials and fire-resistance types.

| Column Name | Key | Meaning | Required | Unique |
|---|---|---|---|---|
| `Construction_Type_ID` | PK | Standardized code identifying structural construction classification | Yes | Yes |
| `Type_Description` | — | Descriptive label of the construction class (e.g., wood frame (5), constr type 1) | Yes | Yes |

### Entity 3: `NEIGHBORHOOD_ZONES`
Geographic planning zones grouping municipal supervisor districts, neighborhoods, and postal codes.

| Column Name | Key | Meaning | Required | Unique |
|---|---|---|---|---|
| `Zone_ID` | PK | Surrogate unique identifier for each district-neighborhood-zipcode zone | Yes | Yes |
| `Supervisor_District` | — | Municipal administrative supervisor district number | No | No |
| `Neighborhood_Name` | — | Official neighborhood analysis boundary name | No | No |
| `Zipcode` | — | Five-digit postal code of the zone | No | No |

### Entity 4: `CONTRACTORS_ENGINEERS`
Accredited civil engineers and building contractors authorized to supervise construction permits.

| Column Name | Key | Meaning | Required | Unique |
|---|---|---|---|---|
| `Contractor_ID` | PK | Unique identifier for each registered engineer or contractor | Yes | Yes |
| `License_No` | — | Official engineering/contractor accreditation license number | Yes | Yes |
| `Engineer_Code` | — | Anonymized reference code representing the responsible professional | Yes | No |
| `Specialization` | — | Engineering discipline (e.g., Structural, Civil, Fire Safety, MEP) | Yes | No |
| `License_Expiry` | — | Expiration date of the professional accreditation license | Yes | No |
| `Account_Status` | — | Active standing of the contractor (`ACTIVE`, `SUSPENDED`, `EXPIRED`) | Yes | No |

### Entity 5: `BUILDING_PROPERTIES`
Physical parcel and building structural characteristics normalized from raw permit filings.

| Column Name | Key | Meaning | Required | Unique |
|---|---|---|---|---|
| `Property_ID` | PK | Unique surrogate identifier for a distinct building parcel/unit address | Yes | Yes |
| `Block` | — | Municipal cadastral block identifier | Yes | No |
| `Lot` | — | Municipal cadastral lot identifier within the block | Yes | No |
| `Street_Number` | — | Street number of the building site | Yes | No |
| `Street_Number_Suffix` | — | Optional alphanumeric suffix attached to street number | No | No |
| `Street_Name` | — | Name of the street where the property is located | Yes | No |
| `Street_Suffix` | — | Standardized street suffix (e.g., St, Av, Bl) | No | No |
| `Unit` | — | Specific apartment or commercial unit number if applicable | No | No |
| `Unit_Suffix` | — | Optional suffix on the unit number | No | No |
| `Latitude` | — | Atomic geographic latitude extracted from composite raw Location | No | No |
| `Longitude` | — | Atomic geographic longitude extracted from composite raw Location | No | No |
| `Existing_Use` | — | Current occupancy use of the building prior to permitted work | No | No |
| `Proposed_Use` | — | Planned occupancy use after permitted work completion | No | No |
| `Existing_Stories` | — | Number of stories prior to proposed work | No | No |
| `Proposed_Stories` | — | Planned number of stories after permitted work | No | No |
| `Existing_Units` | — | Number of dwelling or commercial units prior to work | No | No |
| `Proposed_Units` | — | Planned number of dwelling or commercial units after work | No | No |
| `Existing_Constr_Type_ID` | FK | References `CONSTRUCTION_TYPES.Construction_Type_ID` for existing structure | No | No |
| `Proposed_Constr_Type_ID` | FK | References `CONSTRUCTION_TYPES.Construction_Type_ID` for proposed structure | No | No |
| `Zone_ID` | FK | References `NEIGHBORHOOD_ZONES.Zone_ID` locating the parcel | No | No |

### Entity 6: `PERMIT_APPLICATIONS`
Master construction permit records tracking filings, valuations, structural flags, fees, and lifecycle statuses.

| Column Name | Key | Meaning | Required | Unique |
|---|---|---|---|---|
| `Permit_Number` | PK | Official municipal building permit number | Yes | Yes |
| `Permit_Type_ID` | FK | References `PERMIT_TYPES.Permit_Type_ID` | Yes | No |
| `Contractor_ID` | FK | References `CONTRACTORS_ENGINEERS.Contractor_ID` overseeing the permit | No | No |
| `Description` | — | Detailed scope of proposed construction, alteration, or demolition work | No | No |
| `Permit_Creation_Date` | — | Date the permit record was initially created in the system | Yes | No |
| `Filed_Date` | — | Formal application filing date | No | No |
| `Issued_Date` | — | Date the active building permit was officially granted | No | No |
| `Completed_Date` | — | Date all permitted construction and final inspections were completed | No | No |
| `First_Constr_Doc_Date` | — | Date the first construction document was logged | No | No |
| `Permit_Expiration_Date` | — | Statutory expiration date of the issued permit | No | No |
| `Current_Status` | — | Current lifecycle state (`FILED`, `ISSUED`, `COMPLETE`, `STOP_WORK_ORDER`, etc.) | Yes | No |
| `Current_Status_Date` | — | Date of the most recent status transition | No | No |
| `Estimated_Cost` | — | Initial estimated cost of construction work | No | No |
| `Revised_Cost` | — | Updated valuation cost following plan review or scope changes | No | No |
| `Plansets` | — | Number of architectural/structural plan sets submitted | No | No |
| `Structural_Notification` | — | Indicator whether mandatory structural engineering inspections apply (`Y`/`N`) | Yes | No |
| `Voluntary_Soft_Story_Retrofit` | — | Indicator for seismic soft-story structural retrofit (`Y`/`N`) | Yes | No |
| `Fire_Only_Permit` | — | Indicator whether permit covers fire-protection systems only (`Y`/`N`) | Yes | No |
| `TIDF_Compliance` | — | Indicator for Transit Impact Development Fee compliance | No | No |
| `Site_Permit` | — | Indicator whether permit is a preliminary site permit (`Y`/`N`) | Yes | No |
| `Assessed_Permit_Fee` | — | Regulatory permit fee computed by PL/SQL function `FN_CALCULATE_PERMIT_FEE` | Yes | No |
| `Fee_Status` | — | Fee settlement state (`UNPAID`, `PAID`, `WAIVED`) | Yes | No |

### Entity 7: `PERMIT_PROPERTY_LINKS`
Junction table resolving the many-to-many relationship between permits and building properties using raw `Record ID`.

| Column Name | Key | Meaning | Required | Unique |
|---|---|---|---|---|
| `Record_ID` | PK | Original unique row identifier from raw CSV linking a permit to a property | Yes | Yes |
| `Permit_Number` | FK | References `PERMIT_APPLICATIONS.Permit_Number` | Yes | No |
| `Property_ID` | FK | References `BUILDING_PROPERTIES.Property_ID` | Yes | No |

### Entity 8: `INSPECTION_TYPES`
Catalog of mandatory sequential engineering inspection milestones.

| Column Name | Key | Meaning | Required | Unique |
|---|---|---|---|---|
| `Inspection_Type_ID` | PK | Unique identifier for the milestone inspection category | Yes | Yes |
| `Type_Name` | — | Name of milestone (e.g., Foundation, Structural Framing, MEP & Fire, Final) | Yes | Yes |
| `Phase_Sequence_Order` | — | Strict integer order (`1`, `2`, `3`, `4`) enforced by prerequisite triggers | Yes | Yes |
| `Mandatory_Flag` | — | Indicates whether this milestone is compulsory prior to occupancy (`Y`/`N`) | Yes | No |
| `Description` | — | Engineering scope verified during this inspection stage | No | No |

### Entity 9: `INSPECTION_RECORDS`
Junction/event table recording field audits performed against active permits and milestone phases.

| Column Name | Key | Meaning | Required | Unique |
|---|---|---|---|---|
| `Inspection_ID` | PK | Unique identifier for an individual site inspection event | Yes | Yes |
| `Permit_Number` | FK | References `PERMIT_APPLICATIONS.Permit_Number` | Yes | No |
| `Inspection_Type_ID` | FK | References `INSPECTION_TYPES.Inspection_Type_ID` | Yes | No |
| `Inspector_Code` | — | Anonymized identifier of the municipal civil/structural inspector | Yes | No |
| `Scheduled_Date` | — | Target date scheduled for the site audit (or reinspection) | Yes | No |
| `Inspection_Date` | — | Actual date the on-site inspection was executed | No | No |
| `Result_Status` | — | Audit outcome (`SCHEDULED`, `PASSED`, `FAILED`, `CONDITIONAL`, `CANCELLED`) | Yes | No |
| `Audit_Notes` | — | Technical observations recorded by the field inspector | No | No |

### Entity 10: `STRUCTURAL_VIOLATIONS`
Safety deficiency notices and statutory fines generated when an inspection fails.

| Column Name | Key | Meaning | Required | Unique |
|---|---|---|---|---|
| `Violation_ID` | PK | Unique identifier for each recorded structural violation | Yes | Yes |
| `Inspection_ID` | FK | References `INSPECTION_RECORDS.Inspection_ID` where the defect was found | Yes | No |
| `Severity_Level` | — | Risk tier (`LOW`, `MEDIUM`, `HIGH`, `CRITICAL_STOP_WORK`) | Yes | No |
| `Violation_Description` | — | Detailed description of structural defect or building code breach | Yes | No |
| `Remediation_Deadline` | — | Statutory deadline by which contractor must correct the violation | Yes | No |
| `Fine_Amount` | — | Monetary penalty assessed for the code violation | Yes | No |
| `Fine_Status` | — | Payment/resolution status (`UNPAID`, `PAID`, `RESOLVED`) | Yes | No |

### Entity 11: `OCCUPANCY_CERTIFICATES`
Official clearance certificates issued strictly after 100% milestone compliance.

| Column Name | Key | Meaning | Required | Unique |
|---|---|---|---|---|
| `Certificate_ID` | PK | Unique identifier for the occupancy certificate | Yes | Yes |
| `Permit_Number` | FK | References `PERMIT_APPLICATIONS.Permit_Number` (1:1 clearance) | Yes | Yes |
| `Certificate_Number` | — | Official municipal certificate registration code | Yes | Yes |
| `Issue_Date` | — | Date occupancy clearance was granted | Yes | No |
| `Approved_By_Code` | — | Anonymized code of the Chief Structural Engineer who authorized sign-off | Yes | No |

### Entity 12: `AUDIT_LOG_EVENTS`
System-wide immutable audit trail capturing database trigger enforcement and state transitions.

| Column Name | Key | Meaning | Required | Unique |
|---|---|---|---|---|
| `Audit_ID` | PK | Unique sequential identifier for the audit log entry | Yes | Yes |
| `Entity_Name` | — | Name of the table affected by the database action | Yes | No |
| `Action_Type` | — | Operation performed (`INSERT`, `UPDATE`, `DELETE`, `BLOCKED_ATTEMPT`) | Yes | No |
| `Record_Ref` | — | Primary key reference of the affected record | Yes | No |
| `Changed_By` | — | Database user or application account initiating the action | Yes | No |
| `Event_Timestamp` | — | Exact date and time the event occurred | Yes | No |
| `Old_Value` | — | Previous state or field value before modification | No | No |
| `New_Value` | — | New state, target value, or error message logged | No | No |
