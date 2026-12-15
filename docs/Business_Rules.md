# Olist Business Rules — v1 (Proposed for Approval)

**Owner:** Ahmed Wael | **Prepared:** 2026-12-15  
**Reviewers required:** Hany (DAX/Power BI), Abdelrahman (Facts/SSIS), Mahmoud (staging/DDL).  
**Status:** Draft. Source schema is confirmed; KPI inclusion conventions and certain formulas require explicit team sign-off.

## 1. Warehouse grains and relationships — confirmed in DDL v1

| Object | Business grain / key | Rule |
|---|---|---|
| `fact.Fact_Orders` | One row per `order_id` | Carries `order_status`, purchase/delivery dates, `delivery_days`, `is_late`, and selected `review_score`. |
| `fact.Fact_OrderItems` | One row per (`order_id`, `order_item_id`) | Price, freight and `net_amount`; product/seller keys. |
| `fact.Fact_Payments` | One row per (`order_id`, `payment_sequential`) | Payment type and payment amount. |
| `dim.Dim_Customer` | One row per `customer_unique_id` | Latest order's location; `stg.CustomerMap` maps source `customer_id` to `CustomerKey`. |
| `dim.Dim_Product`, `dim.Dim_Seller`, `dim.Dim_PaymentType` | Unique product, seller, and payment type | Unknown surrogate member `-1` used for failed dimension lookups. |
| `stg.GeoDedup` | One row per ZIP prefix | Average coordinates; no separate geography dimension. |

Facts are joined on `order_id`, not by multiplying item and payment rows. The Fact_Orders-to-Fact_OrderItems filter direction is single-direction; category/seller measures requiring filter propagation to orders use an explicit `CROSSFILTER` or `TREATAS` pattern. Avoid bidirectional relationships globally.

## 2. Status, dates, and population — approval needed

**Proposed shared convention (not yet approved):**

- Keep **all valid source orders** (including `canceled`, `unavailable`, and not-yet-delivered) in `fact.Fact_Orders` to support order-status analysis.
- **Orders** = distinct `order_id` in current filter context, all statuses unless a visual or measure explicitly filters statuses. This follows the team's current Measure Register draft.
- **Revenue, freight, net sales, item count:** currently the register sums item facts without filtering statuses. If business stakeholders intend **recognized/delivered sales**, Hany and Abdelrahman must explicitly agree on status filters and implement the same filters in SSIS/SQL/Python/DAX. Do **not** label all-item sums as net of cancellations unless exclusions/refunds are actually implemented.
- Main reporting date = `fact.Fact_Orders.purchase_date`, sourced from `order_purchase_timestamp`. Use the Power BI marked Date table with its active purchase-date relationship.
- A separate measure can count **delivered orders by delivery date** through an inactive date relationship and `USERELATIONSHIP`.
- Delivery KPIs use only orders with `order_status = 'delivered'` **and a valid non-null customer-delivery date**. Null/non-delivered orders are retained, not assigned zero delivery days or treated as late.
- `canceled`/`unavailable` orders without delivery dates are expected lifecycle cases; review orders labeled delivered but missing delivery timestamps as possible data errors.

## 3. KPI definitions

| KPI | Proposed calculation | Unit / population |
|---|---|---|
| Total Revenue | `SUM(fact.Fact_OrderItems.price)` | BRL; item-based, status treatment pending approval. |
| Total Freight | `SUM(fact.Fact_OrderItems.freight_value)` | BRL; same population as revenue. |
| Orders | `COUNT(DISTINCT fact.Fact_Orders.order_id)` | Orders, default all statuses. |
| Items Sold | `COUNT(*)` from `fact.Fact_OrderItems` | Item rows, rather than sum of `order_item_id`. |
| Average Order Value (AOV) | `Total Revenue / Orders`, divide-by-zero safely | BRL/order; only meaningful when numerator and denominator refer to same status population; team to approve. |
| Average Delivery Days | Average stored `delivery_days` over eligible delivered orders | Days; derive from purchase-to-customer-delivery date; confirm whole-day rounding convention. |
| Late Orders | Distinct eligible delivered orders with `is_late = 1` | Order count. |
| On-Time % | Eligible delivered orders with `is_late = 0` / eligible delivered orders | Percentage; `delivered_customer_date <= estimated_delivery_date` means on-time; clarify timestamp vs calendar-date comparison. |
| Avg Review Score | Average non-null `fact.Fact_Orders.review_score` | 1–5; latest selected review per order, not every raw review row. |
| % 5-Star Reviews | Orders with selected review score = 5 / orders with a selected non-null score | Percentage. |
| Repeat Customer Rate | Distinct `customer_unique_id` with more than one distinct order / distinct customers with at least one order in scope | Percentage; review how Date/category filters should affect denominator. |
| Total Payment Value | `SUM(fact.Fact_Payments.payment_value)` | BRL; reconciliation metric, **not** automatically equal to item revenue + freight (vouchers/payment differences may exist). |

**Net Sales is an unresolved definition requiring approval.** DDL v1 has item-level `net_amount`, while the current Measure Register defines Net Sales as `SUM(Fact_OrderItems[Net Amount])` but describes it as after discounts/cancellations. The source CSV does **not** include a standard item-discount/refund field. Do not invent deductions. Abdelrahman must document how `net_amount` is populated; Hany should update the label accordingly. The What-If calculation must use the same agreed baseline.

### Review and delivery selection

- Raw `review_id` is not unique (814 duplicate occurrences). The warehouse stores **one selected score per order**: latest review per `order_id` according to `review_answer_timestamp`; use `review_creation_date` and a deterministic ID tie-breaker if needed. Confirm final SSIS sort precedence, especially null timestamps.
- Keep review comments null where absent; they are not required to calculate score-based KPIs.
- `delivery_days`: require a non-null purchase date and a valid delivery date no earlier than purchase. **Pending decision:** SQL `DATEDIFF(day, purchase_date, delivered_customer_date)` counts date boundaries; elapsed 24-hour periods can differ. Use one agreed approach everywhere.
- `is_late`: for eligible delivered orders, 1 when delivered after estimated date, else 0; for ineligible orders store null. Use date-only or timestamp precision consistently once approved.

## 4. Cleaning, lookups and error handling

| Condition | Proposed handling |
|---|---|
| Null review title/message | Retain null. No row rejection. |
| Null product category | Retain product; set descriptive category to `Unknown`; never drop linked item. |
| Missing English category translation | Preserve Portuguese category; use `Unknown` or source label as English fallback after approval. |
| Null weight or dimensions | Keep null attributes; do not invent zero or discard product. |
| Failed required dimension lookup | Use `-1` Unknown member if the record remains analytically valid; log incidence. |
| Invalid required fact key/date or conversion error | Quarantine to `etl.ErrorRows` with RunID, source, business key and error reason; do not silently discard. |
| Geolocation duplicates | Aggregate by ZIP prefix into `stg.GeoDedup`: average latitude/longitude. |
| Multi-location customer | Select location from latest order for `dim.Dim_Customer`. |
| Missing approval or delivery dates | Retain if consistent with order status; flag inconsistent delivered orders. |

## 5. ETL and validation controls

- Full reload run order from DDL v1: **DELETE** facts (`Fact_OrderItems`, `Fact_Payments`, `Fact_Orders`) before deleting dimensions, respecting foreign keys; staging is TRUNCATED prior to extraction.
- Business keys must remain unique; no duplication after a second full reload.
- Audit counts should reconcile: extracted = loaded + rejected **where operations are one-to-one**. For explicit joins, deduplication and aggregations, document how counts change instead of asserting a false one-to-one equality.
- Data types for IDs/ZIP-prefixes must preserve leading zeros; use text rather than numeric interpretations.
- Compare SQL validation and DAX measures to independently calculated `scripts/ground_truth_kpis.py`, including year and customer-state slices.
- Filter on item-level Category or Seller only with correct order-grain distinctness; never sum `delivery_days` or review scores per item or payment.

## 6. Freight Discount % What-If — proposed

- Parameter: Freight Discount %; `Scenario Freight = Total Freight * (1 - discount)`.
- Draft Measure Register defines `Scenario Net Sales = Net Sales - (Total Freight * discount)`, `Net Sales Difference = Scenario Net Sales - Original Net Sales`, and `Net Sales % Change = Net Sales Difference / Original Net Sales`.
- **Review semantics:** This scenario models a reduction in realized net sales when the seller absorbs a freight discount; if the goal is customer total paid or freight subsidy expense instead, rename and redefine consistently. Do not alter actual recorded source amounts.

## 7. Approval checklist

- [ ] Hany and Abdelrahman approve status inclusion rules for Orders, Revenue, Freight, AOV and Items Sold.
- [ ] Abdelrahman documents actual `net_amount` formula and review-selection tie-breaker.
- [ ] Team agrees on delivery-days rounding and date versus timestamp lateness.
- [ ] Hany aligns Measure Register names with the actual DDL names (`fact.*`, snake_case columns) and the approved rules.
- [ ] Team confirms whether repeat-customer rate counts filtered-period customers or all-time history.
- [ ] Approved version/date recorded here before ground-truth and final DAX verification.

**References:** GitHub `sql/01_create_database.sql`, Drive `Measure-Register`, `Individual_Roadmap_Ahmed_Wael.pdf`, and Olist source dataset linked above.
