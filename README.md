# Olist E-Commerce Data Warehouse & BI Analytics

![SQL Server](https://img.shields.io/badge/SQL_Server-CC2927?style=for-the-badge&logo=microsoftsqlserver&logoColor=white)
![SSIS](https://img.shields.io/badge/SSIS-0078D4?style=for-the-badge&logo=microsoft&logoColor=white)
![Power BI](https://img.shields.io/badge/Power_BI-F2C811?style=for-the-badge&logo=powerbi&logoColor=black)
![DAX](https://img.shields.io/badge/DAX-14532D?style=for-the-badge)
![Python](https://img.shields.io/badge/Python-3776AB?style=for-the-badge&logo=python&logoColor=white)

An end-to-end **ETL, Star Schema Data Warehouse, and Interactive Business Intelligence** solution built on the Brazilian E-Commerce Public Dataset by Olist (2016–2018), delivering 100% cross-layer KPI parity across **SQL Server**, **Python**, and **Power BI**.

---

## Architecture & Pipeline Flow

The pipeline follows a four-schema warehouse architecture (`stg` → `dim` / `fact` → `etl`) orchestrated by five parameterized SSIS packages, feeding a single-direction Power BI star schema with 23 DAX measures and a freight-subsidy What-If simulator.

```mermaid
flowchart LR
    A["Raw Olist CSVs<br/>(9 Files · 2016–2018)"] --> B["10_Extract_Staging<br/>TRUNCATE & Bulk Load<br/>+ GeoDedup"]
    B --> C["20_Load_Dimensions<br/>Unknown (-1) · Dedup<br/>+ CustomerMap"]
    C --> D["30_Load_Facts<br/>Lookups · Splits<br/>Delivery & Net Amount"]
    D --> E["90_Validation<br/>Counts · Keys · Orphans<br/>+ AuditLog"]
    D -.->|"Rejected Rows"| F[("etl.ErrorRows")]
    E --> G[("SQL Server: OlistDW<br/>Star Schema")]
    G --> H["Power BI Desktop<br/>Power Query · 23 DAX Measures<br/>What-If Analysis · 4-Page Report"]
```

---

## Key Metrics (Cross-Layer Validated)

All core KPIs were independently cross-checked across **Power BI (DAX)**, **SQL Server (`05_dax_checks.sql`)**, and **Python (`ground_truth_kpis.csv`)**:

| KPI | Value | Notes |
|---|---|---|
| **Orders (Distinct)** | `99,441` | All order statuses |
| **Items Sold** | `112,650` | Order-item grain |
| **Total Revenue** | `$13,591,643.70` | Product sales (`SUM(price)`) |
| **Total Freight** | `$2,251,909.54` | Total shipping charges |
| **Net Sales** | `$15,843,553.24` | `Revenue + Freight` |
| **Total Payment Value** | `$16,008,872.12` | Payment reconciliation metric |
| **Average Order Value (AOV)** | `$136.68` | Divide-by-zero safe |
| **Avg Delivery Days** | `12.50 days` | Over `96,470` eligible delivered orders |
| **On-Time Delivery %** | `91.89%` | SQL & Power BI timestamp rule (`7,826` late)* |
| **Avg Review Score** | `4.09 / 5.00` | `57.77%` 5-star reviews (`98,673` rated orders) |
| **Unique Customers** | `96,096` | `3.12%` repeat customer rate (`2,997` repeat) |

> *Note: The Python ground-truth script yields `93.23%` on-time delivery solely due to calendar-date vs. full-timestamp comparison on same-day deliveries. The warehouse and report enforce the stricter timestamp rule.*

---

## Core Features

- **Star Schema Data Warehouse (`OlistDW`):**
  - **4 Schemas:** `stg` (11 raw & helper tables), `dim` (4 conformed dimensions with `-1` Unknown Members), `fact` (3 multi-grain fact tables: `Fact_Orders`, `Fact_OrderItems`, `Fact_Payments`), and `etl` (`AuditLog`, `ErrorRows`).
  - **No Redundant `Dim_Geography`:** 1,000,163 geolocation rows compressed into 19,015 unique ZIP centroids (`stg.GeoDedup`) and embedded directly into `Dim_Customer` and `Dim_Seller`.
  - **Customer Deduplication:** Resolves 99,441 order-level `customer_id` records to 96,096 real customers (`customer_unique_id`) using `stg.CustomerMap` and latest-order location.
- **Repeatable, Parameterized SSIS ETL:**
  - `00_Master.dtsx` orchestrates FK-ordered `DELETE` cleanup, staging `TRUNCATE`, dimension/fact loading, and post-load validation with zero hard-coded paths (`Project.params`).
  - Explicit `Conditional Split` routing quarantines invalid records into `etl.ErrorRows` with reason codes and `RunID` metadata while preserving legitimate nulls.
- **Power BI Data Model & Advanced DAX:**
  - Strictly **single-direction one-to-many** relationships (7 active + 2 inactive date relationships activated via `USERELATIONSHIP`).
  - **23 DAX Measures** + **2 Calculated Columns** (`Delivery Performance Bucket`, `Customer Value Segment`), using `CROSSFILTER` to calculate `Late % by Category` without bidirectional relationships.
  - 4 interactive pages (`Executive Overview`, `Detailed Analysis`, `Time & Performance`, and `What-If Analysis`).
- **Freight Subsidy What-If Analysis:**
  - Parameterized `Freight Discount %` slider (`0%`–`30%`, step `5%`) quantifying subsidy cost under constant order volume:
    - **15% Discount:** `-$337.79K` (`-2.13%` Net Sales → `$15.51M`)
    - **30% Discount:** `-$675.57K` (`-4.26%` Net Sales → `$15.17M`)

---

## Dashboard & Model Previews

| Executive Overview | Detailed Analysis |
| :---: | :---: |
| ![Executive Overview](docs/screenshots/01_executive_overview.png) | ![Detailed Analysis](docs/screenshots/02_detailed_analysis.png) |

| Time & Performance | What-If Analysis (15% Subsidy) |
| :---: | :---: |
| ![Time & Performance](docs/screenshots/03_time_performance.png) | ![What-If Analysis](docs/screenshots/04_what_if_15pct.png) |

<details>
<summary>View Data Model & Relationships</summary>

| Star Schema Model View | Manage Relationships |
| :---: | :---: |
| ![Full Model View](docs/screenshots/Full-Model-View.png) | ![All Relationships](docs/screenshots/All-Relationships.png) |

</details>

---

## Quickstart & Setup

### Prerequisites
- **SQL Server** (2019+ / Express) & **SSMS**
- **Visual Studio** with **SQL Server Integration Services (SSIS)** extension
- **Power BI Desktop**
- **Python 3.9+** *(optional, for profiling and ground-truth verification)*

### Configuration Parameters
No server names or file paths are hard-coded. Update these parameters for your local environment:

| Layer | Parameter | Example Value |
|---|---|---|
| **SSIS (`Project.params`)** | `ServerName` | `.\SQLEXPRESS01` |
| **SSIS (`Project.params`)** | `DataPath` | `C:\Olist\data\` |
| **Power BI (Manage Parameters)** | `ServerName` | `.\SQLEXPRESS01` |
| **Power BI (Manage Parameters)** | `DatabaseName` | `OlistDW` |

### Local Run Steps
1. **Create the Database:**
   - Execute `sql/01_create_database.sql` in SSMS to initialize `OlistDW` with all four schemas.
2. **Run the SSIS Pipeline:**
   - Place the 9 Olist CSV files in your configured `DataPath`.
   - Open `ssis/OlistDW_ETL/OlistDW_ETL.slnx`, update `Project.params` (or run `scripts/fix-connection.ps1`), ensure **64-bit runtime** is enabled, and execute `00_Master.dtsx`.
3. **Verify Data Quality & Parity:**
   - Run `sql/validation/01_row_counts.sql` through `05_dax_checks.sql` in SSMS.
   - Compare outputs against `docs/expected_row_counts.csv` and `docs/ground_truth_kpis.csv`.
4. **Open & Refresh Power BI:**
   - Open `powerbi/Olist_Analytics.pbix` in Power BI Desktop → *Transform data → Manage Parameters* (or *Data source settings*) → update `ServerName` and `DatabaseName` → click **Refresh**.

---

## Project Structure

```text
olist-dw-project/
├── docs/
│   ├── Business_Rules.md                 # KPI & grain specifications
│   ├── DQ_Log.md                         # Detailed data quality findings (DQ-01 to DQ-11)
│   ├── DQ_Summary.md                     # Executive DQ summary
│   ├── PowerBI_Documentation.md          # Power Query, Data Model, DAX & What-If guide
│   ├── VALIDATION_README.md              # Cross-layer validation instructions
│   ├── expected_row_counts.csv           # Expected row counts across all 18 tables
│   ├── ground_truth_kpis.csv             # Independent Python KPI baseline
│   ├── source_duplicate_checks.csv       # Raw source duplicate audit results
│   └── screenshots/                      # Dashboard & Star Schema previews
├── powerbi/
│   └── Olist_Analytics.pbix              # Final Power BI report
├── scripts/
│   ├── fix-connection.ps1                # Helper script for SSIS connection parameters
│   ├── ground_truth_kpis.py              # Independent Python KPI computation
│   ├── prepare_extracts.py               # Source extract preparation utility
│   └── profile_olist.py                  # Source profiling & DQ checks
├── sql/
│   ├── 01_create_database.sql            # Full DDL (stg, dim, fact, etl schemas)
│   └── validation/
│       ├── 01_row_counts.sql
│       ├── 02_duplicate_keys.sql
│       ├── 03_orphan_keys.sql
│       ├── 04_rejected_rows.sql
│       └── 05_dax_checks.sql
├── ssis/
│   └── OlistDW_ETL/
│       ├── Project.params                # Environment configuration
│       ├── cmgr_OlistDW_OLEDB.conmgr     # Project-level OLE DB connection manager
│       ├── 00_Master.dtsx                # Master orchestrator + audit envelope
│       ├── 10_Extract_Staging.dtsx       # Staging load + GeoDedup
│       ├── 20_Load_Dimensions.dtsx       # Dimensions + Unknown (-1) + CustomerMap
│       ├── 30_Load_Facts.dtsx            # Facts + Split/ErrorRows routing
│       └── 90_Validation.dtsx            # Automated post-load checks
└── README.md
```

---

## Validation & Usage Examples

Run the SQL validation suite in SSMS to confirm zero duplicates, zero orphans, and exact KPI parity:

```sql
-- Verify all 18 staging, dimension, and fact table row counts
:r .\sql\validation\01_row_counts.sql

-- Inspect latest SSIS execution audit trail & repeatability
SELECT RunID, PackageName, TaskName, Status, RowsExtracted, RowsLoaded, RowsRejected
FROM etl.AuditLog
ORDER BY StartTime DESC;
```

Inspect the independent Python ground-truth KPIs from PowerShell:

```powershell
Get-Content docs\ground_truth_kpis.csv | Select-Object -First 5
```

---

## Key Business Insights

- **Black Friday Concentration:** Revenue spikes sharply in November 2017 — carrier capacity and seller stock should scale ahead of Q4.
- **Regional Delivery Gap:** São Paulo averages `8.70 days` (`95.51%` on-time), while remote states (`AL`, `RR`, `AP`) average `24.5–29.3 days` — making targeted freight subsidies far more efficient than blanket discounts.
- **Processing Bottlenecks:** Orders stuck in `processing` drop average review scores from `4.09` to `1.32`, highlighting the need for automated dispatch SLAs.
- **Payment Mix & Retention:** Credit cards drive `78.34%` of payment value (`$12.54M`), while repeat purchases sit at only `3.12%` — creating a clear opportunity for post-delivery loyalty vouchers.