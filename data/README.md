# StructuraSafe Data Source Documentation

**File Location:** `data/README.md`  
**Dataset Name:** Open Municipal Building Permits and Milestone Inspection Dataset  
**Domain:** Civil Engineering & Municipal Construction Regulation  

---

## 1. Source and Licensing
- **Source:** Municipal Open Data / Kaggle Open Datasets (`https://www.kaggle.com`)
- **Access License:** Open Database License (ODbL) / Creative Commons Attribution (CC BY 4.0), permitting educational and academic analysis.
- **Privacy Assurance:** Fully anonymized. Contains no personal identification numbers, contact information, or sensitive private data.

---

## 2. Dataset Structure and Attributes
The dataset contains over 1,500 historical building permit applications, milestone inspection records, and compliance outcomes:

| Attribute | Data Type | Description | Sample Value |
|---|---|---|---|
| `PERMIT_REF_NO` | VARCHAR2(30) | Unique municipal permit reference | `PMT-2024-KGL-0491` |
| `PROJECT_TITLE` | VARCHAR2(100) | Brief description of the construction work | `Kacyiru Multi-Level Commercial Complex` |
| `PARCEL_UPI` | VARCHAR2(20) | Unique Parcel Identifier (Cadastral land code) | `1/03/04/02/1842` |
| `ZONING_CATEGORY`| VARCHAR2(20) | Municipal zoning classification | `C1_COMMERCIAL` |
| `RISK_LEVEL` | VARCHAR2(15) | Structural engineering risk category | `HIGH_RISK` |
| `GROSS_FLOOR_AREA`| NUMBER(10,2) | Total covered construction area in $m^2$ | `2850.50` |
| `ESTIMATED_COST` | NUMBER(14,2) | Estimated project cost in RWF / USD | `450000000.00` |
| `CONTRACTOR_LIC` | VARCHAR2(30) | Accredited civil engineer / contractor license | `ENG-RWA-2021-088` |
| `MILESTONE_CODE` | VARCHAR2(20) | Code of the required inspection stage | `PHASE_01_FOUNDATION` |
| `INSPECTOR_ID` | VARCHAR2(20) | Assigned civil engineering inspector | `INSP-KGL-014` |
| `INSPECT_DATE` | DATE | Date the on-site inspection took place | `2024-03-15` |
| `INSPECT_RESULT` | VARCHAR2(15) | Evaluation outcome | `PASSED` / `FAILED` / `CONDITIONAL` |
| `VIOLATION_CODE` | VARCHAR2(20) | Code of defect if failed | `DEF_REBAR_SPACING_04` |
| `SEVERITY_LEVEL` | VARCHAR2(25) | Severity rating of detected flaw | `CRITICAL_STOP_WORK` |
| `PENALTY_AMOUNT` | NUMBER(10,2) | Assessed municipal penalty fine | `500000.00` |
| `OCCUPANCY_STATUS`| VARCHAR2(20) | Final certificate status | `PENDING_CLEARANCE` / `APPROVED` |

---

## 3. Sample CSV Records
```csv
PERMIT_REF_NO,PROJECT_TITLE,PARCEL_UPI,ZONING_CATEGORY,RISK_LEVEL,GROSS_FLOOR_AREA,ESTIMATED_COST,CONTRACTOR_LIC,MILESTONE_CODE,INSPECTOR_ID,INSPECT_DATE,INSPECT_RESULT,VIOLATION_CODE,SEVERITY_LEVEL,PENALTY_AMOUNT,OCCUPANCY_STATUS
PMT-2024-001,Remera Commercial Plaza,1/02/03/01/1044,C1_COMMERCIAL,HIGH_RISK,3200.00,680000000.00,ENG-RWA-2021-012,PHASE_01_FOUNDATION,INSP-004,2024-01-10,PASSED,NONE,NONE,0.00,PENDING_CLEARANCE
PMT-2024-001,Remera Commercial Plaza,1/02/03/01/1044,C1_COMMERCIAL,HIGH_RISK,3200.00,680000000.00,ENG-RWA-2021-012,PHASE_02_FRAMING,INSP-007,2024-02-18,FAILED,DEF_REBAR_SPACING,CRITICAL_STOP_WORK,500000.00,PENDING_CLEARANCE
PMT-2024-002,Kibagabaga Residential Villa,1/02/08/04/0912,R2_RESIDENTIAL,LOW_RISK,450.00,85000000.00,ENG-RWA-2020-045,PHASE_01_FOUNDATION,INSP-002,2024-01-14,PASSED,NONE,NONE,0.00,PENDING_CLEARANCE
PMT-2024-002,Kibagabaga Residential Villa,1/02/08/04/0912,R2_RESIDENTIAL,LOW_RISK,450.00,85000000.00,ENG-RWA-2020-045,PHASE_02_FRAMING,INSP-002,2024-02-22,PASSED,NONE,NONE,0.00,PENDING_CLEARANCE
PMT-2024-002,Kibagabaga Residential Villa,1/02/08/04/0912,R2_RESIDENTIAL,LOW_RISK,450.00,85000000.00,ENG-RWA-2020-045,PHASE_03_MEP_FIRE,INSP-009,2024-03-30,PASSED,NONE,NONE,0.00,PENDING_CLEARANCE
PMT-2024-002,Kibagabaga Residential Villa,1/02/08/04/0912,R2_RESIDENTIAL,LOW_RISK,450.00,85000000.00,ENG-RWA-2020-045,PHASE_04_FINAL_OCCUPANCY,INSP-004,2024-04-15,PASSED,NONE,NONE,0.00,APPROVED
```
