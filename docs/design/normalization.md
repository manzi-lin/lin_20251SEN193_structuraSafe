# Phase II — Step-by-Step Normalization & Raw Field Mapping

**Project:** StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System  
**Course:** INSY 8311 & Database Development with PL/SQL  
**Student:** UDAHEMUKA Manzi Lin Shalom (ID: 20251SEN193)  
**Raw Dataset:** `data/raw/Building_Permits.csv` (198,900 records, 43 raw fields)  

---

## 1. Identified Entities (12 Normalized 3NF Tables)
1. **`PERMIT_TYPES`** — Lookup catalog of municipal permit categories (`Permit_Type` $\rightarrow$ `Permit_Type_Definition`).
2. **`CONSTRUCTION_TYPES`** — Lookup catalog of structural construction classifications (`Construction_Type_ID` $\rightarrow$ `Type_Description`).
3. **`NEIGHBORHOOD_ZONES`** — Geographic planning boundary lookup (`Supervisor_District`, `Neighborhood_Name`, `Zipcode`).
4. **`BUILDING_PROPERTIES`** — Physical parcel and structural specifications (Block, Lot, atomic Street address, Latitude, Longitude, Stories, Units, Uses).
5. **`CONTRACTORS_ENGINEERS`** — Accredited civil engineers and contractors (anonymized registration IDs, license numbers, expiry dates).
6. **`PERMIT_APPLICATIONS`** — Core permit header holding filing/issuance/completion dates, lifecycle status, structural flags, and cost valuations.
7. **`PERMIT_PROPERTY_LINKS`** — Junction entity resolving the M:N relationship between `PERMIT_APPLICATIONS` and `BUILDING_PROPERTIES` (stores raw `Record ID`, since one permit such as `M893328` can span multiple street numbers/units, and one parcel holds multiple historical permits).
8. **`INSPECTION_TYPES`** — Sequential regulatory inspection milestones (Phase 1: Foundation, Phase 2: Framing, Phase 3: MEP & Fire, Phase 4: Final Occupancy).
9. **`INSPECTION_RECORDS`** — Junction/event entity resolving M:N between `PERMIT_APPLICATIONS` and `INSPECTION_TYPES` (field audit results).
10. **`STRUCTURAL_VIOLATIONS`** — Defect citations logged against failed inspections, with severity tiers and fines.
11. **`OCCUPANCY_CERTIFICATES`** — Final clearance certificates issued strictly after all mandatory milestones pass with zero open defects.
12. **`AUDIT_LOG_EVENTS`** — Immutable tracking ledger for database triggers and compliance state changes.

---

## 2. Step-by-Step Normalization (`UNF → 1NF → 2NF → 3NF`)

Below are **5 real rows** extracted directly from `data/raw/Building_Permits.csv` (lines 2, 4, 5, 198871, and 198872):

### Step 0: Unnormalized Form (UNF)
Each raw CSV row mixes permit header data, parcel address details, repeating descriptive definitions, and a non-atomic `Location` string containing two coordinates (`"(lat, lon)"`), while a single `Permit Number` (`M893328`) repeats across multiple street numbers (`884` and `888 North Point St`).

| Permit Number | Permit Type | Permit Type Definition | Current Status | Filed Date | Block | Lot | Street Num | Street Name | Zipcode | Neighborhoods - Analysis Boundaries | Supervisor District | Proposed Constr Type | Proposed Constr Desc | Location | Record ID |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 201505065519 | 4 | sign - erect | expired | 05/06/2015 | 0326 | 023 | 140 | Ellis | 94102 | Tenderloin | 3 | *NULL* | *NULL* | (37.785719, -122.408523) | 1380611233945 |
| 201605278609 | 3 | additions alterations or repairs | withdrawn | 05/27/2016 | 0595 | 203 | 1647 | Pacific | 94109 | Russian Hill | 3 | 1 | constr type 1 | (37.794657, -122.422326) | 1424856504716 |
| 201611072166 | 8 | otc alterations permit | complete | 11/07/2016 | 0156 | 011 | 1230 | Pacific | 94109 | Nob Hill | 3 | 5 | wood frame (5) | (37.795959, -122.415574) | 1443574295566 |
| M893328 | 8 | otc alterations permit | issued | 02/23/2018 | 0025 | 024 | 884 | North Point | 94109 | Russian Hill | 2 | *NULL* | *NULL* | (37.805750, -122.421815) | 1498326347379 |
| M893328 | 8 | otc alterations permit | issued | 02/23/2018 | 0025 | 024 | 888 | North Point | 94109 | Russian Hill | 2 | *NULL* | *NULL* | (37.805750, -122.421815) | 1498327347381 |

---

### Step 1: First Normal Form (1NF)
**Dependency Removed:** Removed **non-atomic values and repeating groups** by splitting the composite `Location` field into atomic `Latitude` and `Longitude` columns, ensuring one row per `(Permit Number, Record ID)` pair with a defined composite key `(Permit Number, Record ID)`.

| Permit Number (PK1) | Record ID (PK2) | Permit Type | Permit Type Definition | Current Status | Filed Date | Block | Lot | Street Num | Street Name | Zipcode | Neighborhood | Sup Dist | Proposed Constr Type | Proposed Constr Desc | Latitude | Longitude |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 201505065519 | 1380611233945 | 4 | sign - erect | expired | 05/06/2015 | 0326 | 023 | 140 | Ellis | 94102 | Tenderloin | 3 | *NULL* | *NULL* | 37.785719 | -122.408523 |
| 201605278609 | 1424856504716 | 3 | additions alterations or repairs | withdrawn | 05/27/2016 | 0595 | 203 | 1647 | Pacific | 94109 | Russian Hill | 3 | 1 | constr type 1 | 37.794657 | -122.422326 |
| 201611072166 | 1443574295566 | 8 | otc alterations permit | complete | 11/07/2016 | 0156 | 011 | 1230 | Pacific | 94109 | Nob Hill | 3 | 5 | wood frame (5) | 37.795959 | -122.415574 |
| M893328 | 1498326347379 | 8 | otc alterations permit | issued | 02/23/2018 | 0025 | 024 | 884 | North Point | 94109 | Russian Hill | 2 | *NULL* | *NULL* | 37.805750 | -122.421815 |
| M893328 | 1498327347381 | 8 | otc alterations permit | issued | 02/23/2018 | 0025 | 024 | 888 | North Point | 94109 | Russian Hill | 2 | *NULL* | *NULL* | 37.805750 | -122.421815 |

---

### Step 2: Second Normal Form (2NF)
**Dependency Removed:** Removed **partial dependencies** on the composite key `(Permit Number, Record ID)` by moving permit-level attributes (`Permit Type`, `Current Status`, `Filed Date`, `Estimated Cost`, etc.) into `PERMIT_APPLICATIONS` (keyed by `Permit_Number`) and parcel-specific attributes into `BUILDING_PROPERTIES` (keyed by `Property_ID`), linked via the junction table `PERMIT_PROPERTY_LINKS` (keyed by `Record_ID`).

#### `PERMIT_APPLICATIONS` (Pre-3NF)
| Permit_Number (PK) | Permit_Type | Permit_Type_Definition | Current_Status | Filed_Date | Estimated_Cost | Plansets |
|---|---|---|---|---|---|---|
| 201505065519 | 4 | sign - erect | expired | 05/06/2015 | 4000 | 2 |
| 201605278609 | 3 | additions alterations or repairs | withdrawn | 05/27/2016 | 20000 | 2 |
| 201611072166 | 8 | otc alterations permit | complete | 11/07/2016 | 2000 | 2 |
| M893328 | 8 | otc alterations permit | issued | 02/23/2018 | *NULL* | 1 |

#### `BUILDING_PROPERTIES` (Pre-3NF)
| Property_ID (PK) | Block | Lot | Street_Number | Street_Name | Zipcode | Neighborhood | Sup_Dist | Proposed_Constr_Type | Proposed_Constr_Desc | Latitude | Longitude |
|---|---|---|---|---|---|---|---|---|---|---|---|
| PROP-001 | 0326 | 023 | 140 | Ellis | 94102 | Tenderloin | 3 | *NULL* | *NULL* | 37.785719 | -122.408523 |
| PROP-002 | 0595 | 203 | 1647 | Pacific | 94109 | Russian Hill | 3 | 1 | constr type 1 | 37.794657 | -122.422326 |
| PROP-003 | 0156 | 011 | 1230 | Pacific | 94109 | Nob Hill | 3 | 5 | wood frame (5) | 37.795959 | -122.415574 |
| PROP-004 | 0025 | 024 | 884 | North Point | 94109 | Russian Hill | 2 | *NULL* | *NULL* | 37.805750 | -122.421815 |
| PROP-005 | 0025 | 024 | 888 | North Point | 94109 | Russian Hill | 2 | *NULL* | *NULL* | 37.805750 | -122.421815 |

#### `PERMIT_PROPERTY_LINKS` (Junction Table — 2NF/3NF)
| Record_ID (PK) | Permit_Number (FK) | Property_ID (FK) |
|---|---|---|
| 1380611233945 | 201505065519 | PROP-001 |
| 1424856504716 | 201605278609 | PROP-002 |
| 1443574295566 | 201611072166 | PROP-003 |
| 1498326347379 | M893328 | PROP-004 |
| 1498327347381 | M893328 | PROP-005 |

---

### Step 3: Third Normal Form (3NF)
**Dependencies Removed:**
1. Removed the **transitive dependency** `Permit_Number → Permit_Type → Permit_Type_Definition` by extracting `PERMIT_TYPES`.
2. Removed the **transitive dependency** `Property_ID → Existing/Proposed_Constr_Type → Constr_Type_Description` by extracting `CONSTRUCTION_TYPES`.
3. Removed the **transitive geographic dependency** between `Neighborhood_Name`, `Supervisor_District`, and `Zipcode` by extracting `NEIGHBORHOOD_ZONES`.

#### `PERMIT_TYPES` (3NF)
| Permit_Type_ID (PK) | Permit_Type_Definition |
|---|---|
| 3 | additions alterations or repairs |
| 4 | sign - erect |
| 8 | otc alterations permit |

#### `CONSTRUCTION_TYPES` (3NF)
| Construction_Type_ID (PK) | Type_Description |
|---|---|
| 1 | constr type 1 |
| 3 | constr type 3 |
| 5 | wood frame (5) |

#### `NEIGHBORHOOD_ZONES` (3NF)
| Zone_ID (PK) | Supervisor_District | Neighborhood_Name | Zipcode |
|---|---|---|---|
| ZN-001 | 3 | Tenderloin | 94102 |
| ZN-002 | 3 | Russian Hill | 94109 |
| ZN-003 | 3 | Nob Hill | 94109 |
| ZN-004 | 2 | Russian Hill | 94109 |

#### `PERMIT_APPLICATIONS` (3NF)
| Permit_Number (PK) | Permit_Type_ID (FK) | Current_Status | Filed_Date | Estimated_Cost | Plansets |
|---|---|---|---|---|---|
| 201505065519 | 4 | expired | 05/06/2015 | 4000 | 2 |
| 201605278609 | 3 | withdrawn | 05/27/2016 | 20000 | 2 |
| 201611072166 | 8 | complete | 11/07/2016 | 2000 | 2 |
| M893328 | 8 | issued | 02/23/2018 | *NULL* | 1 |

#### `BUILDING_PROPERTIES` (3NF)
| Property_ID (PK) | Block | Lot | Street_Number | Street_Name | Proposed_Constr_Type_ID (FK) | Zone_ID (FK) | Latitude | Longitude |
|---|---|---|---|---|---|---|---|---|
| PROP-001 | 0326 | 023 | 140 | Ellis | *NULL* | ZN-001 | 37.785719 | -122.408523 |
| PROP-002 | 0595 | 203 | 1647 | Pacific | 1 | ZN-002 | 37.794657 | -122.422326 |
| PROP-003 | 0156 | 011 | 1230 | Pacific | 5 | ZN-003 | 37.795959 | -122.415574 |
| PROP-004 | 0025 | 024 | 884 | North Point | *NULL* | ZN-004 | 37.805750 | -122.421815 |
| PROP-005 | 0025 | 024 | 888 | North Point | *NULL* | ZN-004 | 37.805750 | -122.421815 |

*(Operational compliance tables `CONTRACTORS_ENGINEERS`, `INSPECTION_TYPES`, `INSPECTION_RECORDS`, `STRUCTURAL_VIOLATIONS`, `OCCUPANCY_CERTIFICATES`, and `AUDIT_LOG_EVENTS` extend this 3NF core with foreign keys back to `PERMIT_APPLICATIONS`.)*

---

## 3. Complete Raw-to-Target Field Mapping (All 43 Columns)

| # | Raw CSV Field (`Building_Permits.csv`) | Target 3NF Table | Target Column | Transformation / Cleaning Checklist (For Phase IV) |
|---|---|---|---|---|
| 1 | `Permit Number` | `PERMIT_APPLICATIONS` | `Permit_Number` | Trim whitespace, uppercase; deduplicate master permit rows (group multi-address filings via `PERMIT_PROPERTY_LINKS`). |
| 2 | `Permit Type` | `PERMIT_TYPES` / `PERMIT_APPLICATIONS` | `Permit_Type_ID` | Convert text integer to `NUMBER`; validate FK against `PERMIT_TYPES`. |
| 3 | `Permit Type Definition` | `PERMIT_TYPES` | `Permit_Type_Definition` | Trim whitespace, standardize lowercase/title case into lookup table. |
| 4 | `Permit Creation Date` | `PERMIT_APPLICATIONS` | `Permit_Creation_Date` | Convert `MM/DD/YYYY` text to `DATE` via `TO_DATE(..., 'MM/DD/YYYY')`. |
| 5 | `Block` | `BUILDING_PROPERTIES` | `Block` | Preserve leading zeros as text string; trim spaces. |
| 6 | `Lot` | `BUILDING_PROPERTIES` | `Lot` | Preserve leading zeros / alphanumeric suffixes (`018A`, `002R`) as text. |
| 7 | `Street Number` | `BUILDING_PROPERTIES` | `Street_Number` | Convert text to integer `NUMBER`; validate non-null. |
| 8 | `Street Number Suffix` | `BUILDING_PROPERTIES` | `Street_Number_Suffix` | Trim whitespace; allow `NULL` when absent. |
| 9 | `Street Name` | `BUILDING_PROPERTIES` | `Street_Name` | Standardize casing (`INITCAP`) and trim whitespace. |
| 10 | `Street Suffix` | `BUILDING_PROPERTIES` | `Street_Suffix` | Standardize abbreviations (`St`, `Av`, `Bl`, `Ct`, `Tr`); allow `NULL`. |
| 11 | `Unit` | `BUILDING_PROPERTIES` | `Unit` | Keep as text (contains `0`, `301`, etc.); allow `NULL`. |
| 12 | `Unit Suffix` | `BUILDING_PROPERTIES` | `Unit_Suffix` | Trim text; allow `NULL`. |
| 13 | `Description` | `PERMIT_APPLICATIONS` | `Description` | Trim whitespace, fix typos/encoding artifacts (`{bs}`), truncate/store cleanly. |
| 14 | `Current Status` | `PERMIT_APPLICATIONS` | `Current_Status` | Standardize uppercase (`COMPLETE`, `ISSUED`, `FILED`, `EXPIRED`, `WITHDRAWN`, `SUSPENDED`, `APPROVED`, `REINSTATED`). |
| 15 | `Current Status Date` | `PERMIT_APPLICATIONS` | `Current_Status_Date` | Convert `MM/DD/YYYY` text to `DATE`. |
| 16 | `Filed Date` | `PERMIT_APPLICATIONS` | `Filed_Date` | Convert `MM/DD/YYYY` text to `DATE`. |
| 17 | `Issued Date` | `PERMIT_APPLICATIONS` | `Issued_Date` | Convert `MM/DD/YYYY` text to `DATE`; handle `NULL` for unissued/filed permits. |
| 18 | `Completed Date` | `PERMIT_APPLICATIONS` | `Completed_Date` | Convert `MM/DD/YYYY` text to `DATE`; allow `NULL` for active permits. |
| 19 | `First Construction Document Date` | `PERMIT_APPLICATIONS` | `First_Constr_Doc_Date` | Convert `MM/DD/YYYY` text to `DATE`; allow `NULL`. |
| 20 | `Structural Notification` | `PERMIT_APPLICATIONS` | `Structural_Notification` | Normalize empty strings to `'N'` and `'Y'` to `'Y'` (`CHAR(1)` check `'Y'/'N'`). |
| 21 | `Number of Existing Stories` | `BUILDING_PROPERTIES` | `Existing_Stories` | Convert text to `NUMBER`; handle blank/decimal entries. |
| 22 | `Number of Proposed Stories` | `BUILDING_PROPERTIES` | `Proposed_Stories` | Convert text to `NUMBER`; allow `NULL` for sign/street-space permits. |
| 23 | `Voluntary Soft-Story Retrofit` | `PERMIT_APPLICATIONS` | `Voluntary_Soft_Story_Retrofit` | Normalize blank to `'N'`, `'Y'` to `'Y'`. |
| 24 | `Fire Only Permit` | `PERMIT_APPLICATIONS` | `Fire_Only_Permit` | Normalize blank to `'N'`, `'Y'` to `'Y'`. |
| 25 | `Permit Expiration Date` | `PERMIT_APPLICATIONS` | `Permit_Expiration_Date` | Convert `MM/DD/YYYY` text to `DATE`; handle `NULL`. |
| 26 | `Estimated Cost` | `PERMIT_APPLICATIONS` | `Estimated_Cost` | Convert text string to decimal `NUMBER`; validate `>= 0`. |
| 27 | `Revised Cost` | `PERMIT_APPLICATIONS` | `Revised_Cost` | Convert text string to decimal `NUMBER`; handle `NULL`. |
| 28 | `Existing Use` | `BUILDING_PROPERTIES` | `Existing_Use` | Standardize lowercase/trimmed text (e.g., `apartments`, `1 family dwelling`). |
| 29 | `Existing Units` | `BUILDING_PROPERTIES` | `Existing_Units` | Convert text to integer `NUMBER`; handle `NULL`. |
| 30 | `Proposed Use` | `BUILDING_PROPERTIES` | `Proposed_Use` | Standardize text; allow `NULL`. |
| 31 | `Proposed Units` | `BUILDING_PROPERTIES` | `Proposed_Units` | Convert text to integer `NUMBER`; handle `NULL`. |
| 32 | `Plansets` | `PERMIT_APPLICATIONS` | `Plansets` | Convert text to integer `NUMBER`; handle `NULL`. |
| 33 | `TIDF Compliance` | `PERMIT_APPLICATIONS` | `TIDF_Compliance` | Standardize text flag (`Y`/`N`/blank); allow `NULL`. |
| 34 | `Existing Construction Type` | `BUILDING_PROPERTIES` | `Existing_Constr_Type_ID` | Convert text to `NUMBER` FK referencing `CONSTRUCTION_TYPES`. |
| 35 | `Existing Construction Type Description` | `CONSTRUCTION_TYPES` | `Type_Description` | Deduplicate into `CONSTRUCTION_TYPES` lookup; **dropped from property row** to remove transitive dependency. |
| 36 | `Proposed Construction Type` | `BUILDING_PROPERTIES` | `Proposed_Constr_Type_ID` | Convert text to `NUMBER` FK referencing `CONSTRUCTION_TYPES`. |
| 37 | `Proposed Construction Type Description` | `CONSTRUCTION_TYPES` | `Type_Description` | Deduplicate into `CONSTRUCTION_TYPES` lookup; **dropped from property row** to remove transitive dependency. |
| 38 | `Site Permit` | `PERMIT_APPLICATIONS` | `Site_Permit` | Normalize blank to `'N'`, `'Y'` to `'Y'`. |
| 39 | `Supervisor District` | `NEIGHBORHOOD_ZONES` | `Supervisor_District` | Convert text to integer `NUMBER`; map missing districts via Zipcode in Phase IV. |
| 40 | `Neighborhoods - Analysis Boundaries` | `NEIGHBORHOOD_ZONES` | `Neighborhood_Name` | Trim whitespace, standardize spelling; handle `NULL`. |
| 41 | `Zipcode` | `NEIGHBORHOOD_ZONES` | `Zipcode` | Extract 5-digit text/code; handle `NULL`. |
| 42 | `Location` | `BUILDING_PROPERTIES` | `Latitude`, `Longitude` | Parse `"(lat, lon)"` string: strip parentheses, split on comma, convert both to numeric decimals (`NUMBER`). |
| 43 | `Record ID` | `PERMIT_PROPERTY_LINKS` | `Record_ID` | Convert text to integer `NUMBER` (PK of permit-property junction row). |
