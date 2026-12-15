# Olist Data Quality Summary — v1

**Project:** Olist E-Commerce Orders & Delivery Performance (Idea 5)  
**Owner:** Ahmed Wael — Data Prep Engineer / SQL-Python QA  
**Prepared:** 2026-12-15  
**Status:** Profiling evidence confirmed; ETL handling and remaining checks pending approval.

## Dataset and method

Source: *Brazilian E-Commerce Public Dataset by Olist*, published by Olist on Kaggle: https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce . The 9 original CSVs were profiled with `scripts/profile_olist.py`. Counts below are from the team's Google Drive `reports/` CSVs (not estimates). The GitHub repository contains the profiling script and DDL v1.

| Original source CSV | Rows | Columns |
|---|---:|---:|
| olist_customers_dataset.csv | 99,441 | 5 |
| olist_geolocation_dataset.csv | 1,000,163 | 5 |
| olist_order_items_dataset.csv | 112,650 | 7 |
| olist_order_payments_dataset.csv | 103,886 | 5 |
| olist_order_reviews_dataset.csv | 99,224 | 7 |
| olist_orders_dataset.csv | 99,441 | 8 |
| olist_products_dataset.csv | 32,951 | 9 |
| olist_sellers_dataset.csv | 3,095 | 4 |
| product_category_name_translation.csv | 71 | 2 |

## Key results

| Finding | Count | Meaning / proposed treatment |
|---|---:|---|
| Missing review titles | 87,656 (88.34% of review rows) | Optional free text; retain null, do not reject the review. |
| Missing review messages | 58,247 (58.70%) | Optional free text; retain null. |
| Missing order approval timestamp | 160 (0.16% of orders) | Review by order status; keep null, flag suspicious delivered cases for investigation. |
| Missing carrier-delivered timestamp | 1,783 (1.79%) | Often incomplete shipment history; keep null and investigate inconsistent statuses. |
| Missing customer-delivery timestamp | 2,965 (2.98%) | Keep undelivered/cancelled orders in orders fact; exclude from delivery KPIs. |
| Products missing category and text metadata | 610 (1.85% of products) | Retain products with `Unknown` category; do not remove valid order items. |
| Products missing weight and each dimensional attribute | 2 (0.01% of products) | Keep attributes null; investigate if shipping analysis requires them. |
| Duplicate `review_id` occurrences | 814 (789 distinct repeated review IDs) | The review key is not unique; resolve review selection at `order_id` grain. |
| Orders with more than one review row | 547 (551 extra review rows) | Select latest review per order with a deterministic tie-breaker. |
| Product categories lacking English translation | 2 distinct category names | Retain Portuguese source name; use an agreed fallback in English field. |
| Cancelled orders missing customer-delivery date | 619 of 625 cancelled orders | Expected lifecycle state, not automatic data corruption; exclude from delivery KPIs. |
| Distinct `customer_unique_id` | 96,096 vs. 99,441 customer records | Repeated source customer identities are normal; dimension grain is `customer_unique_id`. |
| Orphans in 6 tested foreign-key relationships | 0 | Checks passed for orders/customers, items/orders/products/sellers, payments/orders, reviews/orders. |

**Duplicate controls:** Tested primary/composite business keys were unique in customers, orders, products, sellers, order items, payments, and category translation. Only review IDs had duplicate occurrences. Exact duplicate full review rows: **0**.

## ETL and reporting implications

- `stg.GeoDedup` must reduce geolocation to one row per ZIP prefix (average latitude/longitude), as specified in DDL v1. Actual distinct ZIP-prefix and out-of-Brazil coordinate counts have **not yet been established** by the current profiling script.
- `dim.Dim_Customer` is deduplicated by `customer_unique_id`; `stg.CustomerMap` resolves individual `customer_id` values to the dimension key.
- `fact.Fact_Orders` contains delivery days, lateness, and the selected review score once per order, preventing item-level multiplication.
- `etl.ErrorRows` is for invalid/unloadable records. Legitimate null review comments, missing product categories, and expected undelivered orders are **not** automatically rejects.

## Pending validation before H1 sign-off

1. Check date anomalies: delivery before purchase, missing approval among delivered orders, status/date inconsistencies.
2. Profile all order statuses and monthly/yearly distributions; 2016 and 2018 are partial years.
3. Quantify repeated geolocation ZIP prefixes, exact full-row duplicates in other files, and invalid/out-of-Brazil coordinates.
4. Confirm source-extract filenames and the roadmap's **two** order split files (`olist_orders_2016_2017.csv`, `olist_orders_2018.csv`), since the current script outputs three yearly files under other names.
5. Obtain Hany and Abdelrahman's approval of the KPI inclusion rules in `docs/Business_Rules.md`.

**Evidence:** Drive `reports/table_profile.csv`, `missing_values.csv`, `duplicate_checks.csv`, `orphan_checks.csv`, `customer_analysis.csv`, `untranslated_categories.csv`, `data_quality_issues.csv`; GitHub `scripts/profile_olist.py`, `sql/01_create_database.sql`.
