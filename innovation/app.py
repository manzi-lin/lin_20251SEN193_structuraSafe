# =============================================================================
# Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
# Student Name : UDAHEMUKA Manzi Lin Shalom
# Student ID   : 20251SEN193
# Group        : Group D
# Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
# Script       : innovation/app.py
# Purpose      : Phase VII Innovation Layer - Live Streamlit Portal & Security
#                Monitor connected directly to Oracle 21c PDB via oracledb.
#                All business rules, triggers, audit logging, and SQLi checks
#                execute natively inside Oracle PL/SQL (no rules duplicated in Python).
# =============================================================================

import os
import pandas as pd
import plotly.express as px
import streamlit as st
import oracledb

st.set_page_config(
    page_title="StructuraSafe | Live Oracle PL/SQL Portal",
    page_icon="🏗️",
    layout="wide",
    initial_sidebar_state="expanded",
)

# -----------------------------------------------------------------------------
# Custom Clean Theme Styling
# -----------------------------------------------------------------------------
st.markdown(
    """
    <style>
    .pdb-banner {
        background: linear-gradient(90deg, #0f172a 0%, #1e293b 100%);
        color: #f8fafc;
        padding: 14px 20px;
        border-radius: 10px;
        border-left: 6px solid #f59e0b;
        margin-bottom: 16px;
    }
    .pdb-banner h2 {
        margin: 0 0 4px 0;
        color: #fbbf24;
        font-size: 1.35rem;
    }
    .pdb-banner p {
        margin: 0;
        color: #cbd5e1;
        font-size: 0.9rem;
    }
    </style>
    """,
    unsafe_allow_html=True,
)


def get_connection(user: str, password: str, dsn: str):
    """Open a live thin-mode Oracle connection to the StructuraSafe PDB."""
    return oracledb.connect(user=user.strip(), password=password, dsn=dsn.strip())


def query_df(conn, sql: str, params: dict | None = None) -> pd.DataFrame:
    """Execute a parameterized SELECT query cleanly and return a DataFrame."""
    with conn.cursor() as cur:
        cur.execute(sql, params or {})
        cols = [d[0] for d in cur.description]
        rows = cur.fetchall()
    return pd.DataFrame(rows, columns=cols)


def format_ora_error(err: Exception) -> str:
    """Extract clean Oracle ORA- error details for user feedback."""
    return str(err).strip()


# -----------------------------------------------------------------------------
# Sidebar: Live Oracle Connection Settings (Zero Hardcoded Passwords)
# -----------------------------------------------------------------------------
st.sidebar.title("Oracle PDB Connection")
st.sidebar.caption("Connects live to `GRPD_20251SEN193_LIN_SSAFE_DB` using `oracledb` thin mode.")

default_user = os.getenv("SSAFE_DB_USER", "lin_admin")
default_dsn = os.getenv("SSAFE_DB_DSN", "localhost:1521/grpd_20251sen193_lin_ssafe_db")
default_pwd = os.getenv("SSAFE_DB_PASSWORD", "")

db_user = st.sidebar.selectbox(
    "Database Role / Account",
    options=["lin_admin", "ssafe_viewer"],
    index=0 if default_user.lower() == "lin_admin" else 1,
    help="Switch between LIN_ADMIN (full schema + PL/SQL) and SSAFE_VIEWER (least-privilege read-only user).",
)
db_dsn = st.sidebar.text_input("Oracle DSN", value=default_dsn)
db_password = st.sidebar.text_input(
    "Database Password",
    value=default_pwd,
    type="password",
    placeholder="Enter Oracle password",
)

if not db_password:
    st.markdown(
        """
        <div class="pdb-banner">
            <h2>StructuraSafe — Urban Building Permit Inspection &amp; Compliance System</h2>
            <p>Phase VII Live Innovation Layer &bull; Student: UDAHEMUKA Manzi Lin Shalom (20251SEN193, Group D)</p>
        </div>
        """,
        unsafe_allow_html=True,
    )
    st.info(
        "Enter your Oracle password in the left sidebar (or set `SSAFE_DB_PASSWORD` in your environment) "
        "to connect live to PDB **`grpd_20251sen193_lin_ssafe_db`**."
    )
    st.stop()

try:
    conn = get_connection(db_user, db_password, db_dsn)
except Exception as conn_err:
    st.error(f"Could not connect to Oracle PDB `{db_dsn}` as `{db_user}`:\n\n`{format_ora_error(conn_err)}`")
    st.stop()

# Fetch Live Session Identity & Rule Window Status
try:
    session_df = query_df(
        conn,
        """
        SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb_name,
               USER AS db_user,
               TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SS (DY)') AS db_time
        FROM   dual
        """,
    )
    pdb_name = session_df.iloc[0]["PDB_NAME"]
    active_user = session_df.iloc[0]["DB_USER"]
    db_time = session_df.iloc[0]["DB_TIME"]
except Exception as err:
    st.error(f"Failed to read session context: {format_ora_error(err)}")
    conn.close()
    st.stop()

dml_window_status = "RESTRICTED VIEWER (No DML Grants)"
if active_user == "LIN_ADMIN":
    try:
        with conn.cursor() as cur:
            dml_window_status = cur.callfunc("lin_admin.fn_check_weekday_or_holiday", str)
    except Exception as e:
        dml_window_status = f"Check error: {format_ora_error(e)}"

st.markdown(
    f"""
    <div class="pdb-banner">
        <h2>StructuraSafe Live Oracle PL/SQL Portal</h2>
        <p>
            <strong>PDB:</strong> <code>{pdb_name}</code> &nbsp;|&nbsp;
            <strong>Connected User:</strong> <code>{active_user}</code> &nbsp;|&nbsp;
            <strong>DB Clock:</strong> <code>{db_time}</code> &nbsp;|&nbsp;
            <strong>Phase VI DML Gate:</strong> <code>{dml_window_status}</code>
        </p>
    </div>
    """,
    unsafe_allow_html=True,
)

# -----------------------------------------------------------------------------
# Navigation Tabs
# -----------------------------------------------------------------------------
tab_dash, tab_insp, tab_sqli, tab_sec, tab_analytics = st.tabs(
    [
        "1. Compliance Dashboard",
        "2. Inspector Field Portal (PL/SQL)",
        "3. Safe Permit Search (SQLi Defense)",
        "4. Security, RBAC & Audit Log",
        "5. Window Analytics (Phase V)",
    ]
)

# =============================================================================
# TAB 1: COMPLIANCE DASHBOARD
# =============================================================================
with tab_dash:
    st.subheader("Municipal Building Compliance & Stop-Work Overview")

    try:
        kpi_df = query_df(
            conn,
            """
            SELECT COUNT(*) AS total_permits,
                   SUM(CASE WHEN current_status = 'STOP_WORK_ORDER' THEN 1 ELSE 0 END) AS stop_work_cnt,
                   SUM(CASE WHEN current_status = 'COMPLETE' THEN 1 ELSE 0 END) AS complete_cnt,
                   SUM(NVL(assessed_permit_fee, 0)) AS total_assessed_fees
            FROM   lin_admin.permit_applications
            """,
        )
        zone_df = query_df(
            conn,
            """
            SELECT supervisor_district, neighborhood_name, total_permits,
                   total_estimated_cost, stop_work_permits, failed_inspections,
                   total_violation_fines
            FROM   lin_admin.vw_neighborhood_safety_summary
            ORDER BY stop_work_permits DESC, failed_inspections DESC, total_permits DESC
            """,
        )
        stop_df = query_df(
            conn,
            """
            SELECT permit_number, current_status, failed_milestone,
                   violation_id, severity_level,
                   TO_CHAR(remediation_deadline, 'YYYY-MM-DD') AS remediation_deadline,
                   fine_amount, fine_status
            FROM   lin_admin.vw_active_stop_work_orders
            ORDER BY fine_amount DESC, permit_number
            """,
        )

        c1, c2, c3, c4 = st.columns(4)
        c1.metric("Total Permits in PDB", f"{int(kpi_df.iloc[0]['TOTAL_PERMITS']):,}")
        c2.metric("Active STOP_WORK_ORDER", f"{int(kpi_df.iloc[0]['STOP_WORK_CNT']):,}")
        c3.metric("Completed Permits", f"{int(kpi_df.iloc[0]['COMPLETE_CNT']):,}")
        c4.metric("Open Stop/Defect Rows", f"{len(stop_df):,}")

        districts = ["All"] + sorted(zone_df["SUPERVISOR_DISTRICT"].dropna().unique().tolist())
        sel_dist = st.selectbox("Filter by Supervisor District", districts)
        filtered_zone = zone_df if sel_dist == "All" else zone_df[zone_df["SUPERVISOR_DISTRICT"] == sel_dist]

        col_chart1, col_chart2 = st.columns(2)
        with col_chart1:
            top_zones = filtered_zone.head(12)
            fig_zone = px.bar(
                top_zones,
                x="NEIGHBORHOOD_NAME",
                y="FAILED_INSPECTIONS",
                color="STOP_WORK_PERMITS",
                title="Top Neighborhoods by Failed Inspections & Stop-Work Orders",
                labels={"NEIGHBORHOOD_NAME": "Neighborhood", "FAILED_INSPECTIONS": "Failed Inspections"},
                color_continuous_scale="OrRd",
            )
            st.plotly_chart(fig_zone, use_container_width=True)

        with col_chart2:
            status_df = query_df(
                conn,
                """
                SELECT current_status, COUNT(*) AS permit_count
                FROM   lin_admin.permit_applications
                GROUP BY current_status
                ORDER BY permit_count DESC
                """,
            )
            fig_stat = px.pie(
                status_df.head(8),
                names="CURRENT_STATUS",
                values="PERMIT_COUNT",
                title="Permit Lifecycle Status Distribution (Top 8)",
                hole=0.4,
            )
            st.plotly_chart(fig_stat, use_container_width=True)

        st.markdown("#### Active Stop-Work Orders & Unpaid Violations (`vw_active_stop_work_orders`)")
        st.dataframe(stop_df.head(50), use_container_width=True, hide_index=True)

    except Exception as err:
        st.error(f"Dashboard query error: {format_ora_error(err)}")


# =============================================================================
# TAB 2: INSPECTOR FIELD PORTAL (LIVE PL/SQL PROCEDURES & FUNCTIONS)
# =============================================================================
with tab_insp:
    st.subheader("Civil Inspector Field Portal — Live PL/SQL Enforcement")
    st.caption(
        "All actions invoke stored procedures & triggers inside Oracle (`LIN_ADMIN`). "
        "Business rules (milestone sequence, occupancy gating, and weekday/holiday DML locks) remain enforced in PL/SQL."
    )

    if active_user != "LIN_ADMIN":
        st.warning(
            f"Logged in as restricted read-only user **`{active_user}`**. "
            "Write procedures (`sp_record_inspection_result`, `sp_issue_occupancy_certificate`) require `LIN_ADMIN`, "
            "or you can test unauthorized DML blocking in Tab 4."
        )
    else:
        try:
            sample_permits = query_df(
                conn,
                """
                SELECT pa.permit_number || ' | ' || pa.current_status || ' | Fee: ' || pa.fee_status AS label,
                       pa.permit_number
                FROM   lin_admin.permit_applications pa
                ORDER BY CASE WHEN pa.current_status IN ('ISSUED', 'FILED', 'APPROVED') THEN 0 ELSE 1 END,
                         pa.permit_creation_date DESC
                FETCH FIRST 40 ROWS ONLY
                """,
            )
            permit_map = dict(zip(sample_permits["LABEL"], sample_permits["PERMIT_NUMBER"]))
        except Exception as err:
            st.error(f"Failed to load permits: {format_ora_error(err)}")
            permit_map = {}

        col_sel, col_custom = st.columns([2, 1])
        with col_sel:
            chosen_label = st.selectbox("Select Active Permit", list(permit_map.keys())) if permit_map else None
        with col_custom:
            manual_permit = st.text_input("Or Enter Permit Number Directly", value="")

        target_permit = manual_permit.strip() if manual_permit.strip() else (permit_map[chosen_label] if chosen_label else "")

        if target_permit:
            # Show Live Compliance Score + Milestone Readiness using Phase V Functions
            try:
                with conn.cursor() as cur:
                    comp_score = cur.callfunc("lin_admin.fn_get_permit_compliance_score", float, [target_permit])
                detail_df = query_df(
                    conn,
                    """
                    SELECT permit_number, permit_type_definition, current_status, fee_status,
                           assessed_permit_fee, site_address, neighborhood_name, contractor_license,
                           certificate_number
                    FROM   lin_admin.vw_permit_compliance_report
                    WHERE  permit_number = :pno
                    """,
                    {"pno": target_permit},
                )
                readiness_df = query_df(
                    conn,
                    """
                    SELECT it.inspection_type_id,
                           it.phase_sequence_order,
                           it.type_name,
                           lin_admin.fn_is_milestone_ready(:pno, it.inspection_type_id) AS readiness_state,
                           NVL((SELECT MAX(ir.result_status)
                                FROM   lin_admin.inspection_records ir
                                WHERE  ir.permit_number = :pno
                                  AND  ir.inspection_type_id = it.inspection_type_id), 'NOT_RECORDED') AS latest_result
                    FROM   lin_admin.inspection_types it
                    ORDER BY it.phase_sequence_order
                    """,
                    {"pno": target_permit},
                )

                m1, m2, m3 = st.columns(3)
                m1.metric("Target Permit", target_permit)
                m2.metric("Live Compliance Score (`fn_get_permit_compliance_score`)", f"{comp_score:.1f} / 100")
                if not detail_df.empty:
                    m3.metric("Permit Status / Fee", f"{detail_df.iloc[0]['CURRENT_STATUS']} ({detail_df.iloc[0]['FEE_STATUS']})")

                st.dataframe(readiness_df, use_container_width=True, hide_index=True)

            except Exception as err:
                st.warning(f"Permit lookup note: {format_ora_error(err)}")

            st.divider()
            col_form1, col_form2 = st.columns(2)

            # Form A: Record Milestone Inspection Result
            with col_form1:
                st.markdown("#### Record Milestone Inspection (`sp_record_inspection_result`)")
                with st.form("form_record_inspection"):
                    insp_type_id = st.selectbox(
                        "Inspection Phase",
                        options=[1, 2, 3, 4],
                        format_func=lambda x: {
                            1: "1 - Excavation & Foundation",
                            2: "2 - Structural Framing & Concrete",
                            3: "3 - MEP & Fire Protection",
                            4: "4 - Final Occupancy Inspection",
                        }[x],
                    )
                    inspector_code = st.text_input("Inspector Code", value="INSP-LIN-01")
                    result_status = st.selectbox("Result Status", ["PASSED", "FAILED", "CONDITIONAL"])
                    audit_notes = st.text_input("Field Notes", value="Verified live via StructuraSafe Streamlit portal.")
                    sev_level = st.selectbox(
                        "Violation Severity (if FAILED/CONDITIONAL)",
                        ["NONE", "LOW", "MEDIUM", "HIGH", "CRITICAL_STOP_WORK"],
                    )
                    viol_desc = st.text_input("Violation Description (optional)", value="")
                    fine_amt = st.number_input("Fine Amount ($)", min_value=0.0, value=0.0, step=100.0)
                    submitted_insp = st.form_submit_button("Execute sp_record_inspection_result")

                if submitted_insp:
                    try:
                        with conn.cursor() as cur:
                            p_insp_id = cur.var(oracledb.NUMBER)
                            p_new_stat = cur.var(oracledb.STRING, 100)
                            cur.callproc(
                                "lin_admin.sp_record_inspection_result",
                                [
                                    target_permit,
                                    insp_type_id,
                                    inspector_code,
                                    result_status,
                                    audit_notes,
                                    None if sev_level == "NONE" else sev_level,
                                    viol_desc if viol_desc.strip() else None,
                                    fine_amt if fine_amt > 0 else None,
                                    p_insp_id,
                                    p_new_stat,
                                ],
                            )
                        conn.commit()
                        st.success(
                            f"PL/SQL Procedure Succeeded! `INSPECTION_ID = {int(p_insp_id.getvalue())}`, "
                            f"Permit Status = `{p_new_stat.getvalue()}`"
                        )
                    except oracledb.DatabaseError as ora_err:
                        conn.rollback()
                        st.error(f"Blocked by Oracle PL/SQL Rule / Trigger:\n\n`{format_ora_error(ora_err)}`")

            # Form B: Issue Occupancy Certificate
            with col_form2:
                st.markdown("#### Issue Occupancy Certificate (`sp_issue_occupancy_certificate`)")
                with st.form("form_issue_cert"):
                    approver_code = st.text_input("Chief Engineer Code", value="CHIEF-ENG-01")
                    submitted_cert = st.form_submit_button("Execute sp_issue_occupancy_certificate")

                if submitted_cert:
                    try:
                        with conn.cursor() as cur:
                            p_cert_no = cur.var(oracledb.STRING, 80)
                            p_score_out = cur.var(oracledb.NUMBER)
                            cur.callproc(
                                "lin_admin.sp_issue_occupancy_certificate",
                                [target_permit, approver_code, p_cert_no, p_score_out],
                            )
                        conn.commit()
                        st.success(
                            f"Certificate Issued! `Certificate = {p_cert_no.getvalue()}`, "
                            f"Compliance Score = `{p_score_out.getvalue()}`"
                        )
                    except oracledb.DatabaseError as ora_err:
                        conn.rollback()
                        st.error(f"Occupancy Gate Rejected Request:\n\n`{format_ora_error(ora_err)}`")

                st.markdown("#### Calculate Permit Fee (`fn_calc_permit_fee`)")
                with st.form("form_calc_fee"):
                    est_cost_in = st.number_input("Estimated Project Cost ($)", min_value=0.0, value=250000.0, step=10000.0)
                    ptype_in = st.selectbox("Permit Type ID", [1, 2, 3, 4, 5, 6, 7, 8], index=0)
                    struct_in = st.selectbox("Structural Notification?", ["Y", "N"], index=0)
                    calc_clicked = st.form_submit_button("Compute via fn_calc_permit_fee")
                if calc_clicked:
                    with conn.cursor() as cur:
                        fee_val = cur.callfunc("lin_admin.fn_calc_permit_fee", float, [est_cost_in, ptype_in, struct_in])
                    st.info(f"Oracle Computed Permit Fee: **${fee_val:,.2f}**")


# =============================================================================
# TAB 3: SQL INJECTION SAFE SEARCH
# =============================================================================
with tab_sqli:
    st.subheader("Parameterized & Whitelisted Permit Search (`sp_search_permit_safe`)")
    st.markdown(
        "Calls `lin_admin.sp_search_permit_safe` inside Oracle (strict regex `^[A-Za-z0-9\\-]{1,30}$` "
        "+ parameterized bind variable `:bv_permit_no` + autonomous audit logging). Accessible to both `LIN_ADMIN` and `SSAFE_VIEWER`."
    )

    c_p1, c_p2, c_p3 = st.columns(3)
    if c_p1.button("Sample Valid Permit (`M893328`)"):
        st.session_state["sqli_input"] = "M893328"
    if c_p2.button("Tautology Attack (`' OR '1'='1`)"):
        st.session_state["sqli_input"] = "201802151371' OR '1'='1"
    if c_p3.button("Stacked DDL Attack (`; DROP TABLE ...`)"):
        st.session_state["sqli_input"] = "M893328; DROP TABLE permit_applications--"

    permit_query = st.text_input(
        "Enter Permit Number or SQLi Test Payload",
        value=st.session_state.get("sqli_input", "M893328"),
    )

    if st.button("Run Safe Search Procedure", type="primary"):
        try:
            with conn.cursor() as cur:
                out_cnt = cur.var(oracledb.NUMBER)
                out_msg = cur.var(oracledb.STRING, 500)
                cur.callproc("lin_admin.sp_search_permit_safe", [permit_query, out_cnt, out_msg])
            st.success(out_msg.getvalue())

            if int(out_cnt.getvalue() or 0) > 0:
                res_df = query_df(
                    conn,
                    """
                    SELECT permit_number, permit_type_definition, current_status,
                           site_address, neighborhood_name, assessed_permit_fee, fee_status
                    FROM   lin_admin.vw_permit_compliance_report
                    WHERE  permit_number = :bv_pno
                    """,
                    {"bv_pno": permit_query.strip()},
                )
                st.dataframe(res_df, use_container_width=True, hide_index=True)
        except oracledb.DatabaseError as ora_err:
            st.error(f"SQL Injection / Malformed Payload Blocked by Oracle:\n\n`{format_ora_error(ora_err)}`")


# =============================================================================
# TAB 4: SECURITY, RBAC & LIVE AUDIT LOG MONITOR
# =============================================================================
with tab_sec:
    st.subheader("Phase VI Security Enforcement & Real-Time Audit Monitor")

    col_demo1, col_demo2 = st.columns(2)

    with col_demo1:
        st.markdown("#### Live RBAC Least-Privilege Test (`INSERT` Check)")
        st.caption("Proves `SSAFE_VIEWER` is blocked with `ORA-01031` while views stay readable.")
        if st.button("Attempt Direct INSERT into PERMIT_APPLICATIONS"):
            try:
                with conn.cursor() as cur:
                    cur.execute(
                        """
                        INSERT INTO lin_admin.permit_applications (permit_number, permit_type_id, permit_creation_date)
                        VALUES ('APP-RBAC-TEST', 1, TRUNC(SYSDATE))
                        """
                    )
                conn.rollback()
                st.info("INSERT succeeded (expected only when logged in as LIN_ADMIN on a non-holiday weekend; rolled back cleanly).")
            except oracledb.DatabaseError as ora_err:
                conn.rollback()
                st.error(f"Blocked by Oracle Security Layer:\n\n`{format_ora_error(ora_err)}`")

    with col_demo2:
        st.markdown("#### Live Trigger Rule Demo (Simulated Monday `2026-12-14`)")
        st.caption("Uses `pkg_audit_security.set_test_date` inside `LIN_ADMIN` to prove trigger block + autonomous audit persistence.")
        if active_user != "LIN_ADMIN":
            st.info("Switch sidebar user to `lin_admin` to run the simulated-date trigger check.")
        else:
            if st.button("Simulate Weekday INSERT -> Verify ORA-20601 & Audit Log"):
                try:
                    with conn.cursor() as cur:
                        cur.callproc("lin_admin.pkg_audit_security.set_test_date", [pd.Timestamp("2026-12-14").to_pydatetime()])
                        try:
                            cur.execute(
                                """
                                INSERT INTO lin_admin.permit_applications (permit_number, permit_type_id, permit_creation_date)
                                VALUES ('APP-MON-BLOCK', 1, TRUNC(SYSDATE))
                                """
                            )
                            conn.rollback()
                        except oracledb.DatabaseError as trig_err:
                            conn.rollback()
                            st.error(f"Trigger Denied Weekday INSERT:\n\n`{format_ora_error(trig_err)}`")
                        finally:
                            cur.callproc("lin_admin.pkg_audit_security.clear_test_date")
                except Exception as err:
                    st.error(f"Demo error: {format_ora_error(err)}")

    st.divider()
    st.markdown("#### Live Security Audit Trail (`LIN_ADMIN.DML_AUDIT_LOG`)")
    try:
        audit_df = query_df(
            conn,
            """
            SELECT audit_log_id,
                   db_user,
                   TO_CHAR(event_timestamp, 'YYYY-MM-DD HH24:MI:SS') AS event_time,
                   TO_CHAR(checked_business_date, 'YYYY-MM-DD') AS rule_date,
                   day_of_week,
                   table_name,
                   operation_type,
                   action_result,
                   record_key,
                   reason_message
            FROM   lin_admin.dml_audit_log
            ORDER BY audit_log_id DESC
            FETCH FIRST 50 ROWS ONLY
            """,
        )
        hol_df = query_df(
            conn,
            """
            SELECT holiday_id, TO_CHAR(holiday_date, 'YYYY-MM-DD (DY)') AS holiday_day,
                   holiday_name, holiday_scope
            FROM   lin_admin.holidays
            ORDER BY holiday_date
            """,
        )

        a1, a2 = st.columns([2, 1])
        with a1:
            if not audit_df.empty:
                summary_audit = (
                    audit_df.groupby(["TABLE_NAME", "ACTION_RESULT"], as_index=False)
                    .size()
                    .rename(columns={"size": "COUNT"})
                )
                fig_aud = px.bar(
                    summary_audit,
                    x="TABLE_NAME",
                    y="COUNT",
                    color="ACTION_RESULT",
                    barmode="group",
                    title="Audited Attempts by Table & Result",
                    color_discrete_map={"ALLOWED": "#16a34a", "DENIED": "#dc2626"},
                )
                st.plotly_chart(fig_aud, use_container_width=True)
            st.dataframe(audit_df, use_container_width=True, hide_index=True)

        with a2:
            st.markdown("**Protected Public Holidays (`HOLIDAYS`)**")
            st.dataframe(hol_df, use_container_width=True, hide_index=True)

    except oracledb.DatabaseError as sec_err:
        st.warning(
            f"Access Restricted for `{active_user}`: `DML_AUDIT_LOG` and `HOLIDAYS` are protected from non-admin accounts.\n\n"
            f"`{format_ora_error(sec_err)}`"
        )


# =============================================================================
# TAB 5: PHASE V WINDOW-FUNCTION ANALYTICS
# =============================================================================
with tab_analytics:
    st.subheader("Live Window-Function Analytics (`DENSE_RANK`, `NTILE`, `LAG`/`LEAD`)")

    try:
        rank_df = query_df(
            conn,
            """
            WITH zone_metrics AS (
                SELECT NVL(TO_CHAR(nz.supervisor_district), 'UNASSIGNED') AS supervisor_district,
                       NVL(nz.neighborhood_name, 'UNMAPPED') AS neighborhood_name,
                       COUNT(DISTINCT pa.permit_number) AS total_permits,
                       COUNT(DISTINCT CASE WHEN pa.current_status = 'STOP_WORK_ORDER' THEN pa.permit_number END) AS stop_work_permits,
                       COUNT(DISTINCT CASE WHEN ir.result_status = 'FAILED' THEN ir.inspection_id END) AS failed_inspections,
                       SUM(NVL(sv.fine_amount, 0)) AS total_fines
                FROM   lin_admin.building_properties bp
                LEFT JOIN lin_admin.neighborhood_zones nz ON nz.zone_id = bp.zone_id
                JOIN   lin_admin.permit_property_links ppl ON ppl.property_id = bp.property_id
                JOIN   lin_admin.permit_applications pa ON pa.permit_number = ppl.permit_number
                LEFT JOIN lin_admin.inspection_records ir ON ir.permit_number = pa.permit_number
                LEFT JOIN lin_admin.structural_violations sv ON sv.inspection_id = ir.inspection_id
                GROUP BY NVL(TO_CHAR(nz.supervisor_district), 'UNASSIGNED'),
                         NVL(nz.neighborhood_name, 'UNMAPPED')
            )
            SELECT DENSE_RANK() OVER (ORDER BY (stop_work_permits * 10 + failed_inspections * 2 + total_fines / 1000) DESC) AS risk_rank,
                   NTILE(4) OVER (ORDER BY total_fines DESC) AS fine_quartile,
                   supervisor_district,
                   neighborhood_name,
                   total_permits,
                   stop_work_permits,
                   failed_inspections,
                   ROUND(total_fines, 2) AS total_fines
            FROM   zone_metrics
            ORDER BY risk_rank, total_fines DESC
            FETCH FIRST 20 ROWS ONLY
            """,
        )
        st.dataframe(rank_df, use_container_width=True, hide_index=True)

        trend_df = query_df(
            conn,
            """
            WITH monthly_fin AS (
                SELECT TO_CHAR(TRUNC(pa.permit_creation_date, 'MM'), 'YYYY-MM') AS month_key,
                       COUNT(DISTINCT pa.permit_number) AS permits_filed,
                       SUM(NVL(pa.assessed_permit_fee, 0)) AS monthly_fees
                FROM   lin_admin.permit_applications pa
                WHERE  pa.permit_creation_date IS NOT NULL
                GROUP BY TRUNC(pa.permit_creation_date, 'MM')
            )
            SELECT month_key,
                   permits_filed,
                   ROUND(monthly_fees, 2) AS monthly_fees,
                   ROUND(SUM(monthly_fees) OVER (ORDER BY month_key ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW), 2) AS running_total_fees,
                   ROUND(AVG(monthly_fees) OVER (ORDER BY month_key ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2) AS rolling_3m_avg_fees
            FROM   monthly_fin
            ORDER BY month_key
            """,
        )
        fig_trend = px.line(
            trend_df,
            x="MONTH_KEY",
            y=["MONTHLY_FEES", "ROLLING_3M_AVG_FEES"],
            title="Monthly Assessed Permit Fees & 3-Month Rolling Average (`AVG() OVER`)",
            labels={"value": "Amount ($)", "MONTH_KEY": "Month"},
        )
        st.plotly_chart(fig_trend, use_container_width=True)
    except Exception as err:
        st.error(f"Analytics error: {format_ora_error(err)}")

conn.close()
