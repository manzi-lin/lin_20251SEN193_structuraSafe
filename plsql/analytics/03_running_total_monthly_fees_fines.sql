-- =============================================================================
-- Project Name : StructuraSafe: Urban Building Permit Inspection & Structural Safety Compliance System
-- Student Name : UDAHEMUKA Manzi Lin Shalom
-- Student ID   : 20251SEN193
-- Group        : Group D
-- Course       : INSY 8311 - Database Development with PL/SQL (AUCA)
-- Script       : plsql/analytics/03_running_total_monthly_fees_fines.sql
-- Purpose      : Window Analysis 3 (Running Total SUM OVER & 3-Month Moving AVG)
--                Computes cumulative permit fee revenue, cumulative structural
--                violation fines, and rolling 3-month construction cost trends.
-- Run As       : lin_admin (connected to PDB grpd_20251sen193_lin_ssafe_db)
-- =============================================================================

-- Business Question:
--   How do cumulative assessed permit fees, cumulative violation penalties, and
--   the 3-month rolling average project valuation evolve month over month?
-- Business Decision:
--   Forecast municipal permitting revenue and adjust enforcement collection
--   targets whenever cumulative fines outpace fee receipts.

SET LINESIZE 180
SET PAGESIZE 60

COLUMN filing_month FORMAT A10

WITH monthly_ledger AS (
    SELECT TRUNC(pa.permit_creation_date, 'MM') AS month_start,
           COUNT(DISTINCT pa.permit_number)     AS permits_filed,
           ROUND(AVG(pa.estimated_cost), 2)     AS avg_est_cost,
           SUM(pa.assessed_permit_fee)          AS monthly_fees,
           NVL(SUM(sv_totals.permit_fines), 0)  AS monthly_fines
    FROM   permit_applications pa
    LEFT JOIN (
        SELECT ir.permit_number,
               SUM(sv.fine_amount) AS permit_fines
        FROM   inspection_records ir
        JOIN   structural_violations sv
          ON   sv.inspection_id = ir.inspection_id
        GROUP BY ir.permit_number
    ) sv_totals
      ON   sv_totals.permit_number = pa.permit_number
    GROUP BY TRUNC(pa.permit_creation_date, 'MM')
)
SELECT TO_CHAR(ml.month_start, 'YYYY-MM') AS filing_month,
       ml.permits_filed,
       ml.monthly_fees,
       SUM(ml.monthly_fees) OVER (
           ORDER BY ml.month_start
           ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS running_total_fees,
       ml.monthly_fines,
       SUM(ml.monthly_fines) OVER (
           ORDER BY ml.month_start
           ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS running_total_fines,
       ROUND(AVG(NVL(ml.avg_est_cost, 0)) OVER (
           ORDER BY ml.month_start
           ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
       ), 2) AS rolling_3mo_avg_cost
FROM   monthly_ledger ml
ORDER BY ml.month_start;
