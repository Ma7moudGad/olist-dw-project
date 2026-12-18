# Independent Olist Validation — Ahmed Wael

Source: original nine Olist CSVs in `raw/` (do not commit or modify). Schema: `sql/01_create_database.sql` (DDL v1, H2). **No ETL run or SQL Server results were supplied**; the SQL files are prepared checks, not certification.

## Run Python on macOS

```bash
python -m pip install pandas
python scripts/ground_truth_kpis.py
```

It writes into `reports/validation/` (local output, normally Git-ignored):
- `expected_row_counts.csv`: expected raw and transformed table sizes (the latter assume no rejected records and include `-1` Unknown members).
- `ground_truth_kpis.csv`: overall, yearly and customer-state KPI results.
- `source_duplicate_checks.csv`: primary-business-key duplicate occurrences in the source files.

## Run SQL on Windows

After loading `OlistDW` with SSIS, have Abdelrahman execute files `sql/validation/01_...` through `05_...` in SQL Server Management Studio. They are **read-only**; none runs the ETL or alters the database. Save the actual results (prefer CSV with column headings) and include the `RunID` and run date. Compare counts and KPIs to Python outputs. For full reload idempotency, compare counts and KPI results after two complete successful ETL runs.

## Important interpretation

- Rejected rows and dedup/aggregate transformations can make row counts differ. A count difference is `REVIEW`, not proof of failure. Reconcile affected records with `etl.ErrorRows` and package audit logs.
- `net_amount` is in the DDL but its formula isn't specified. Do not assume price + freight (or price minus freight). Compare Net Sales only after its rule is approved and the ground-truth code is extended with that same rule.
- Review selection: DDL says latest review per order. Python uses `review_answer_timestamp`, `review_creation_date`, `review_id` tie-breaks; this must match SSIS.
- Python uses calendar-day difference and date-level lateness. Confirm with Fact owner before treating discrepancies as failures.
- Revenue currently includes **all** item rows (regardless of order status), matching the draft Measure Register. Obtain approval for cancellation handling.
- Customer state is from the latest order for each unique customer, consistent with the data-model note; this differs from order-at-purchase state.
- The Measure Register's `Unique Customers` may count all dimension customers rather than only those with orders in a filtered context; compare repeat-customer rates only after aligning the denominator with the DAX owner.
- Source ZIP prefixes and business identifiers are loaded as strings to retain leading zeros.
- Overall Python numbers have not yet been executed or verified against a local copy in this package; run locally and review generated outputs before sharing.
