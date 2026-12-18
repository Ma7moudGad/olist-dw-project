# Olist Data Quality Log — v1

**Owner:** Ahmed Wael | **Prepared:** 2026-12-15  
**Status:** Measured source findings; the proposed ETL actions require team agreement and verification after the ETL run.

Source: *Brazilian E-Commerce Public Dataset by Olist* — https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce . Counts are from `profile_olist.py` output CSVs in the team's Drive `reports` folder. **Counts represent different populations and overlap:** they must not be added together as a total of defective records. `data_quality_issues.csv` has 18 generated entries, some of which describe the same underlying problem; this log consolidates them into separately understandable categories.

| ID | Finding and source | Measured extent | Example / affected field | Impact | Proposed action and reasoning | Classification |
|---|---|---:|---|---|---|---|
| DQ-01 | Missing review comment titles — `olist_order_reviews_dataset.csv` | **87,656** / 99,224 (88.34%) | `review_comment_title = NULL` | Text-analysis coverage incomplete; numeric review score remains valid. | **Retain null**; free-text comments are optional. Do not reject scored review. | Expected / optional |
| DQ-02 | Missing review messages — reviews | **58,247** / 99,224 (58.70%) | `review_comment_message = NULL` | Limits NLP/comment analysis, not score-based KPI. | **Retain null**; no fabricated message. | Expected / optional |
| DQ-03 | Missing approval timestamps — `olist_orders_dataset.csv` | **160** / 99,441 (0.16%) | `order_approved_at = NULL` | May reflect order lifecycle or inconsistent delivered records. | **Retain and inspect by status**; flag delivered rows for investigation and reject only if an approved fact rule requires it. | Needs status cross-check |
| DQ-04 | Missing carrier-delivery timestamps — orders | **1,783** / 99,441 (1.79%) | `order_delivered_carrier_date = NULL` | Carrier timing and stage analytics incomplete. | **Retain null**, inspect inconsistent delivered statuses; do not infer dates. | Conditional / investigate |
| DQ-05 | Missing customer-delivery timestamps — orders | **2,965** / 99,441 (2.98%) | `order_delivered_customer_date = NULL` | Cannot compute actual delivery time or on-time flag for these records. | **Retain orders**; exclude ineligible rows from delivery KPIs and flag delivered-with-null for validation. | Conditional / investigate |
| DQ-06 | Missing product category / metadata — `olist_products_dataset.csv` | **610** / 32,951 (1.85%) missing category; same null count for name length, description length and photos quantity | `product_category_name = NULL`; `product_photos_qty = NULL` | Missing descriptive attributes and category reporting. | **Retain product**, map missing category to `Unknown`; retain missing ancillary metadata as null. Do not remove order items. | Confirmed incompleteness |
| DQ-07 | Missing product weight and dimensions — products | **2** / 32,951 (0.01%) missing in each of `product_weight_g`, `product_length_cm`, `product_height_cm`, `product_width_cm` | `product_weight_g = NULL` | Physical-size/shipping analysis incomplete for these products. | **Retain null**, investigate with owning team; no invented zero. | Confirmed incompleteness |
| DQ-08 | Repeated review business IDs — `olist_order_reviews_dataset.csv` | **814 duplicate-ID occurrences**, across **789 distinct repeated IDs**; **1,603 rows** belong to repeated-ID groups | `review_id` appearing on multiple rows | Cannot use `review_id` as a unique raw primary key; naïve joins multiply review counts. | **Investigate and select per order**; don't delete blindly. Current design takes latest review by `order_id` for Fact_Orders. | Confirmed non-unique key |
| DQ-09 | Multiple review records per order — reviews | **547 orders** with >1 review, **551 additional** review rows by order | Repeated `order_id` in reviews | Could duplicate Fact_Orders if joined without reduction, skewing scores and metrics. | **Keep latest review per order** using approved timestamp/tie-break rule; leave history in staging. | Grain mismatch / required dedup |
| DQ-10 | Product categories without translation — `product_category_name_translation.csv` vs products | **2 distinct source category names** | `pc_gamer`; `portateis_cozinha_e_preparadores_de_alimentos` | Category labeling in English incomplete. | **Retain original Portuguese name**, assign agreed English fallback (e.g., `Unknown`); no product rejection. | Coverage gap |
| DQ-11 | Cancelled orders missing delivery dates — orders | **619** of **625** cancelled orders | `order_status = 'canceled'` and `order_delivered_customer_date = NULL` | Incorrect denominator if treated as on-time or zero-day delivery. | **Retain in Fact_Orders**, **exclude from delivery performance**. Expected business event; not defective solely due to null delivery. | Expected lifecycle |

## Verified controls without defects

| Check | Result | Interpretation |
|---|---:|---|
| Exact duplicate full review records | **0** | Repeated review IDs do not imply exact duplicate rows. |
| Duplicate keys: customers, orders, products, sellers, order items, payments, translation | **0 each** | Eight key checks run; only reviews fail unique-key expectation. |
| Orphan FKs in six tested relationships | **0 each** | Tested orders-to-customers, items-to-orders/products/sellers, payments-to-orders and reviews-to-orders. |
| Distinct `customer_unique_id` | **96,096**, in 99,441 customer records | Repeated customers are an intended business feature, **not** duplicate customer IDs. |
| Additional rows for returning customers | **3,345**; **2,997** distinct repeat customers | Use `customer_unique_id` as dimension key and for repeat-customer KPIs. |

## Coverage limits / follow-up

The current script does **not yet quantify**: exact full-row duplicates for every input; status breakdown; delivered-before-purchase timestamps; delivered orders missing approval; monthly/yearly distribution; geolocation rows per ZIP prefix and coordinates outside Brazil. Do not list these as zero or resolved. Once quantified, add new DQ IDs with observed counts and examples.

## ETL handling and verification

- The above actions are **recommended**, not assertions that SSIS already implements them.
- Required or unconvertible fact data should be logged in `etl.ErrorRows` with an error reason; `dim` lookup failures may map to Unknown surrogate key `-1` according to DDL v1.
- `stg.GeoDedup` must aggregate coordinates per ZIP prefix; the amount of geolocation duplication remains to be measured.
- After package `90_Validation` runs, record `etl.ErrorRows` totals, load/reject counts, and how each relevant DQ ID was resolved. Do not equate the 18 automatically generated profile findings with 18 ETL rejections.

## Evidence and traceability

- `reports/missing_values.csv` — raw column null counts/percentages.
- `reports/duplicate_checks.csv`, `reports/repeated_review_ids.csv` — key duplicates and repeated review evidence.
- `reports/orphan_checks.csv` — six tested referential checks.
- `reports/customer_analysis.csv`, `reports/untranslated_categories.csv`, `reports/cancelled_without_delivery.csv` — focused analyses.
- `reports/data_quality_issues.csv` — generated 18-entry issue list, consolidated here.
- GitHub `scripts/profile_olist.py`, `sql/01_create_database.sql`; Drive team `Measure-Register` and individual roadmap.
