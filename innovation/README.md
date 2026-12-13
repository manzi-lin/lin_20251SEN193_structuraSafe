# StructuraSafe Innovation Layer — Live Oracle PL/SQL Streamlit Portal

**Student:** UDAHEMUKA Manzi Lin Shalom (`20251SEN193`, Group D)  
**Course:** INSY 8311 — Database Development with PL/SQL (AUCA)  
**Target PDB:** `grpd_20251sen193_lin_ssafe_db`

---

## 1. Overview & Phase 0 Alignment
As proposed in Phase 0 ([project_proposal.md](../docs/proposal/project_proposal.md)), the StructuraSafe Innovation Layer is a **Python + Streamlit** web portal (`innovation/app.py`) connected live to the Oracle 21c Pluggable Database via the official **`oracledb`** driver (thin mode).

### Key Design Principle: Business Rules Stay in Oracle PL/SQL
Python handles UI presentation and parameterized calls only—all validation, fee formulas, milestone sequencing, weekday/holiday DML locks, SQL injection filtering, and audit logging remain enforced inside Oracle PL/SQL procedures, functions, views, and triggers:

| Portal Tab | Oracle Objects Invoked Live | Purpose |
|---|---|---|
| **1. Compliance Dashboard** | `PERMIT_APPLICATIONS`, `VW_NEIGHBORHOOD_SAFETY_SUMMARY`, `VW_ACTIVE_STOP_WORK_ORDERS` | Real-time district KPIs, stop-work hotspots, and lifecycle charts |
| **2. Inspector Field Portal** | `fn_get_permit_compliance_score`, `fn_is_milestone_ready`, `fn_calc_permit_fee`, `sp_record_inspection_result`, `sp_issue_occupancy_certificate` | Live milestone scoring, sequential inspection recording, and occupancy gating |
| **3. Safe Permit Search** | `sp_search_permit_safe`, `VW_PERMIT_COMPLIANCE_REPORT` | Regex whitelist + parameterized bind-variable lookup immune to SQL injection |
| **4. Security, RBAC & Audit** | `DML_AUDIT_LOG`, `HOLIDAYS`, `pkg_audit_security` | Real-time `ALLOWED`/`DENIED` audit monitoring, `SSAFE_VIEWER` RBAC verification, and live trigger enforcement test |
| **5. Window Analytics** | `DENSE_RANK()`, `NTILE(4)`, `SUM() OVER`, `AVG() OVER` | High-risk neighborhood ranking and 3-month rolling fee trends |

---

## 2. Software Versions & Prerequisites
- **Python:** 3.10+
- **Streamlit:** `>= 1.36.0`
- **Oracle Driver:** `oracledb >= 2.2.0` (thin mode; no separate Oracle Instant Client installation required)
- **Visualization & Data:** `pandas >= 2.2.0`, `plotly >= 5.22.0`
- **Oracle Database:** Oracle 21c (`grpd_20251sen193_lin_ssafe_db` open in `READ WRITE` mode, Oracle Listener running on port `1521`)

---

## 3. Setup & How to Run

### Step 1: Install Python Dependencies
From the repository root (`lin_20251SEN193_structuraSafe`):

```powershell
pip install -r innovation\requirements.txt
```

### Step 2: Configure Connection (No Passwords Committed)
Either enter your password directly in the Streamlit sidebar at runtime, or set temporary session environment variables in PowerShell:

```powershell
$env:SSAFE_DB_USER = "lin_admin"
$env:SSAFE_DB_PASSWORD = "<your_password>"
$env:SSAFE_DB_DSN = "localhost:1521/grpd_20251sen193_lin_ssafe_db"
```

> **Security Note:** Never hardcode or commit real database passwords to GitHub. See [`.env.example`](.env.example) for placeholder format (`<your_password>`).

### Step 3: Launch the Streamlit App

```powershell
streamlit run innovation\app.py
```

The browser opens automatically at `http://localhost:8501`.

---

## 4. Demonstrating Innovation Security Live
1. **Least-Privilege Account Test:** Switch **Database Role / Account** in the sidebar to `ssafe_viewer` (password: `<your_ssafe_viewer_password>`). Compliance dashboard views and `sp_search_permit_safe` continue working, while **Tab 4** blocks `DML_AUDIT_LOG` (`ORA-00942`) and blocks `INSERT` attempts (`ORA-01031`).
2. **SQL Injection Defense:** In **Tab 3**, click **`Tautology Attack (' OR '1'='1)`** or **`Stacked DDL Attack`** and run the search -> `sp_search_permit_safe` immediately rejects the payload with `ORA-20650` and logs a `DENIED / SQLI_CHECK` record in `DML_AUDIT_LOG`.
3. **PL/SQL Trigger Rule Enforcement:** In **Tab 2** (on weekdays or public holidays) or via the **Simulate Weekday INSERT** demo button in **Tab 4**, attempting DML raises `ORA-20601` / `ORA-20602` from the Phase VI triggers and persists the `DENIED` audit entry via `PRAGMA AUTONOMOUS_TRANSACTION`.

---

## 5. Screenshots
Captured screenshots of the running application connected live to `GRPD_20251SEN193_LIN_SSAFE_DB` are stored in [`innovation/screenshots/`](screenshots/):
- `innovation_01_dashboard.png` — Live KPI dashboard and neighborhood failure analysis
- `innovation_02_inspector_portal.png` — Live PL/SQL compliance score, inspection portal & occupancy gate
- `innovation_03_sqli_and_audit.png` — Live SQLi `ORA-20650` / trigger `ORA-20601` block and `DML_AUDIT_LOG` feed
