# Dataset Card — San Francisco Building Permits (`StructuraSafe`)

**File Location:** `data/dataset_card.md`  
**Raw Data File:** `data/raw/Building_Permits.csv` *(untouched original download)*  

---

## 1. Dataset Overview & Metadata

| Attribute | Details |
|---|---|
| **Dataset Name** | San Francisco Building Permits (`Building_Permits.csv`) |
| **Source Link** | [https://www.kaggle.com/datasets/aparnashastry/building-permit-applications-data](https://www.kaggle.com/datasets/aparnashastry/building-permit-applications-data) *(Originally published by City & County of San Francisco Department of Building Inspection — SFDBI)* |
| **Licence** | Open Data Commons Public Domain Dedication & License (PDDL) / Creative Commons (educational and academic use permitted) |
| **Format** | CSV (Comma-Separated Values, UTF-8 text) |
| **Size** | **198,900 records** (198,901 lines including header) &times; **43 columns** (~18.9 MB compressed `.zip` / ~179 MB raw CSV in `data/raw/`) |
| **Date Collected / Downloaded** | `2026-12-11` (Historical permit records spanning `2013–2018`) |
| **Privacy / Anonymization** | Verified free of personal identifiable information (PII): contains zero personal names, phone numbers, email addresses, or national/government ID numbers. |
| **What One Record Represents** | One building permit filing line item (`Record ID`) for a specific municipal parcel/street address (`Block`, `Lot`, `Street Number`, `Street Name`, `Unit`), detailing the permit category, work description, lifecycle status dates, structural/fire flags, cost valuations, building story/unit counts, and geographic coordinates. *(Note: `181,495` unique permit numbers exist across `198,900` rows because `17,405` rows represent multi-address/multi-unit filings such as `M893328` sharing one `Permit Number` with distinct `Record ID` keys.)* |

---

## 2. Data Quality Assessment (Phase II Audit — Raw File Unedited)

Per Phase II guidelines, **no values have been modified or cleaned in `data/raw/Building_Permits.csv`**. All cleaning and type conversions will be executed in **Phase IV** during ETL loading into Oracle.

### 2.1 Observed Structural & Formatting Issues (Verified Directly in Raw CSV)
1. **All Dates Stored as Text (`MM/DD/YYYY`):** `Permit Creation Date`, `Current Status Date`, `Filed Date`, `Issued Date`, `Completed Date`, `First Construction Document Date`, and `Permit Expiration Date` are stored as text strings requiring `TO_DATE(..., 'MM/DD/YYYY')` in Phase IV.
2. **Numeric Fields Stored as Text:** `Estimated Cost`, `Revised Cost`, `Number of Existing Stories`, `Number of Proposed Stories`, `Existing Units`, `Proposed Units`, `Plansets`, `Permit Type`, and `Record ID` are stored as raw text strings.
3. **Composite Non-Atomic `Location` Field:** Coordinates are stored as a single formatted string `"(latitude, longitude)"` (e.g., `"(37.785719256680785, -122.40852313194863)"`), requiring string splitting into atomic `Latitude` and `Longitude` columns.
4. **Repeating `Permit Number` Across Multiple Rows:** Multi-address/multi-unit permits (e.g., `M893328` on `884` and `888 North Point St`, lines 198871–198872) share the same `Permit Number` with distinct `Record ID` values (**17,405 extra occurrences**).
5. **Transitive Descriptive Redundancy:** `Permit Type Definition`, `Existing Construction Type Description`, and `Proposed Construction Type Description` repeat across rows alongside their numeric codes.
6. **Inconsistent Sparse Flag Encodings:** Boolean indicators (`Structural Notification`, `Voluntary Soft-Story Retrofit`, `Fire Only Permit`, `TIDF Compliance`, `Site Permit`) use `'Y'` when true and empty string (`""`) instead of `'N'` when false.
7. **Free-Text Spelling Artifacts:** `Description` contains informal abbreviations and typos (e.g., `"street space pmerit"`, `"stroefront"`, `"{bs}403.9"`, `"adn"`).

### 2.2 Full-File Quality Counts (Exact Audit Across All 198,900 Records)

| Quality Metric / Column | Observed Issue Type | Exact Count (out of 198,900) | Phase IV Cleaning Plan |
|---|---|---:|---|
| Exact duplicate full rows | Full row duplication | **0** | Verified zero full-row duplicates |
| Duplicate `Record ID` values | Primary key uniqueness check | **0** | Enforce `PK` on `Record_ID` (`PERMIT_PROPERTY_LINKS`) |
| Unique `Permit Number` values | Distinct permit headers | **181,495** | Store distinct master rows in `PERMIT_APPLICATIONS` |
| Repeated `Permit Number` rows | Multi-parcel/multi-unit filings | **17,405** | Resolve M:N via `PERMIT_PROPERTY_LINKS` junction table |
| Distinct `Current Status` values | Lifecycle status vocabulary | **14** | Standardize uppercase (`complete`: 97,077; `issued`: 83,559; `filed`: 12,043; `withdrawn`: 1,754; `cancelled`: 1,536; `expired`: 1,370; `approved`: 733; `reinstated`: 563; `suspend`: 193; `revoked`: 50; `plancheck`: 16; `appeal`: 2; `disapproved`: 2; `incomplete`: 2) |
| Distinct `Neighborhoods` spellings | Boundary naming catalog | **41** | Deduplicate into `NEIGHBORHOOD_ZONES` lookup table |
| Missing `Issued Date` | Unissued / filed / withdrawn permits | **14,940** | Convert non-nulls to `DATE`; allow `NULL` |
| Missing `Completed Date` | Active / incomplete permits | **101,709** | Convert non-nulls to `DATE`; allow `NULL` |
| Missing `Permit Expiration Date` | Unissued / non-expiring permits | **51,880** | Convert non-nulls to `DATE`; allow `NULL` |
| Blank `Structural Notification` | Sparse boolean (`''` instead of `'N'`) | **191,978** | Normalize blank $\rightarrow$ `'N'` (`6,922` marked `'Y'`) |
| Blank `Fire Only Permit` | Sparse boolean (`''` instead of `'N'`) | **180,073** | Normalize blank $\rightarrow$ `'N'` (`18,827` marked `'Y'`) |
| Missing `Estimated Cost` | Unvalued filings | **38,066** | Convert text to `NUMBER`, handle `NULL` |
| Missing `Revised Cost` | Permits without cost revision | **6,066** | Convert text to `NUMBER`, handle `NULL` |
| Missing `Number of Proposed Stories` | Non-structural / street-space permits | **42,868** | Convert text to `NUMBER`, allow `NULL` |
| Missing `Existing Construction Type` | Sign / street-space permits | **43,366** | Allow `NULL` FK to `CONSTRUCTION_TYPES` |
| Missing `Proposed Construction Type` | Sign / street-space permits | **43,162** | Allow `NULL` FK to `CONSTRUCTION_TYPES` |
| Missing `Supervisor District` | Unmapped boundary records | **1,717** | Cross-fill via `Zipcode` lookup where possible |
| Missing `Neighborhoods - Analysis Boundaries` | Unmapped neighborhood string | **1,725** | Allow `NULL` in `NEIGHBORHOOD_ZONES` |
| Missing `Zipcode` | Missing postal code | **1,716** | Allow `NULL` in `NEIGHBORHOOD_ZONES` |
| Missing `Location` | Missing `"(lat, lon)"` coordinate string | **1,700** | Split non-nulls into `Latitude` and `Longitude` |
