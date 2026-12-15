"""Independent Olist source validation and KPI baseline (no SQL Server required).

Run from repository root: python scripts/ground_truth_kpis.py
Reads nine original CSVs from raw/ and writes CSVs under reports/validation/.
Source files are never modified. All sales metrics are PRELIMINARY and should
be compared only to ETL/Power BI measures using exactly the same business rules.
"""
from __future__ import annotations

from decimal import Decimal
from pathlib import Path
import csv
import hashlib
import json
import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "raw"
OUT = ROOT / "reports" / "validation"
RULES_VERSION = "v1-draft-unapproved"
FILES = {
    "Orders": "olist_orders_dataset.csv",
    "OrderItems": "olist_order_items_dataset.csv",
    "Payments": "olist_order_payments_dataset.csv",
    "Reviews": "olist_order_reviews_dataset.csv",
    "Customers": "olist_customers_dataset.csv",
    "Products": "olist_products_dataset.csv",
    "Sellers": "olist_sellers_dataset.csv",
    "Geolocation": "olist_geolocation_dataset.csv",
    "CategoryTranslation": "product_category_name_translation.csv",
}


def write_rows(filename: str, rows: list[dict]) -> None:
    target = OUT / filename
    pd.DataFrame(rows).to_csv(target, index=False)
    print(f"Created {target.relative_to(ROOT)} ({len(rows)} rows)")


def load() -> dict[str, pd.DataFrame]:
    missing = [name for name in FILES.values() if not (RAW / name).is_file()]
    if missing:
        raise FileNotFoundError("Missing raw files: " + ", ".join(missing))
    result = {}
    for table, name in FILES.items():
        # Avoid loading the million-row geolocation table: chunked count and distinct ZIP in main.
        if table != "Geolocation":
            result[table] = pd.read_csv(RAW / name, dtype=str, keep_default_na=True)
    return result


def geo_stats() -> tuple[int, int]:
    total = 0
    zip_prefixes: set[str] = set()
    path = RAW / FILES["Geolocation"]
    for part in pd.read_csv(path, dtype=str, usecols=["geolocation_zip_code_prefix"], chunksize=100_000):
        total += len(part)
        zip_prefixes.update(part["geolocation_zip_code_prefix"].dropna().tolist())
    return total, len(zip_prefixes)


def prepare(t: dict[str, pd.DataFrame]):
    orders = t["Orders"].copy()
    items = t["OrderItems"].copy()
    payments = t["Payments"].copy()
    reviews = t["Reviews"].copy()
    customers = t["Customers"]
    for col in ["order_purchase_timestamp", "order_delivered_customer_date", "order_estimated_delivery_date"]:
        orders[col] = pd.to_datetime(orders[col], errors="coerce")
    for col in ["price", "freight_value"]:
        items[col] = pd.to_numeric(items[col], errors="raise")
    payments["payment_value"] = pd.to_numeric(payments["payment_value"], errors="raise")
    reviews["review_score"] = pd.to_numeric(reviews["review_score"], errors="coerce")
    for col in ["review_answer_timestamp", "review_creation_date"]:
        reviews[col] = pd.to_datetime(reviews[col], errors="coerce")
    # DDL specifies latest review per order. Tie-break choice must be approved by ETL owner.
    latest = reviews.sort_values(["review_answer_timestamp", "review_creation_date", "review_id"], kind="stable", na_position="first").drop_duplicates("order_id", keep="last")
    orders = orders.merge(customers[["customer_id", "customer_unique_id", "customer_state"]], on="customer_id", how="left", validate="many_to_one")
    orders = orders.merge(latest[["order_id", "review_score"]], on="order_id", how="left", validate="one_to_one")
    # One row per order. Latest order for customer location follows the agreed model.
    current_state = orders.sort_values(["order_purchase_timestamp", "order_id"], kind="stable").drop_duplicates("customer_unique_id", keep="last").set_index("customer_unique_id")["customer_state"]
    orders["state"] = orders["customer_unique_id"].map(current_state)
    orders["year"] = orders["order_purchase_timestamp"].dt.year
    orders["delivery_days"] = (orders["order_delivered_customer_date"].dt.normalize() - orders["order_purchase_timestamp"].dt.normalize()).dt.days
    orders["delivery_eligible"] = orders["order_status"].eq("delivered") & orders["delivery_days"].notna() & orders["delivery_days"].ge(0)
    orders["on_time_eligible"] = orders["delivery_eligible"] & orders["order_estimated_delivery_date"].notna()
    orders["is_late"] = orders["order_delivered_customer_date"].dt.normalize() > orders["order_estimated_delivery_date"].dt.normalize()
    return orders, items, payments


def metrics(orders: pd.DataFrame, items: pd.DataFrame, payments: pd.DataFrame) -> dict:
    # Pre-aggregate on order id so year/state filtered reports do not duplicate item/payment records.
    ids = set(orders["order_id"])
    i = items.loc[items["order_id"].isin(ids)]
    p = payments.loc[payments["order_id"].isin(ids)]
    eligible = orders[orders["delivery_eligible"]]
    eligible_on_time = orders[orders["on_time_eligible"]]
    valid_ratings = orders[orders["review_score"].between(1, 5)]
    customer_counts = orders.groupby("customer_unique_id")["order_id"].nunique()
    unique_customers = len(customer_counts)
    repeat_customers = int((customer_counts > 1).sum())
    late = int(eligible_on_time["is_late"].sum())
    revenue = round(float(i["price"].sum()), 2)
    freight = round(float(i["freight_value"].sum()), 2)
    n_orders = int(orders["order_id"].nunique())
    return {
        "order_count": n_orders,
        "item_count": int(len(i)),
        "payment_row_count": int(len(p)),
        "total_revenue": revenue,
        "total_freight": freight,
        "price_plus_freight_scenario": round(revenue + freight, 2),
        "total_payment_value": round(float(p["payment_value"].sum()), 2),
        "aov": round(revenue / n_orders, 4) if n_orders else None,
        "eligible_delivery_count": int(len(eligible)),
        "avg_delivery_days": round(float(eligible["delivery_days"].mean()), 4) if len(eligible) else None,
        "eligible_on_time_count": int(len(eligible_on_time)),
        "late_orders": late,
        "on_time_pct": round(100 * (len(eligible_on_time) - late) / len(eligible_on_time), 4) if len(eligible_on_time) else None,
        "rated_orders": int(len(valid_ratings)),
        "avg_review_score": round(float(valid_ratings["review_score"].mean()), 4) if len(valid_ratings) else None,
        "five_star_pct": round(100 * int((valid_ratings["review_score"] == 5).sum()) / len(valid_ratings), 4) if len(valid_ratings) else None,
        "unique_customers": unique_customers,
        "repeat_customers": repeat_customers,
        "repeat_customer_rate_pct": round(100 * repeat_customers / unique_customers, 4) if unique_customers else None,
    }


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    t = load()
    geo_count, geo_unique = geo_stats()
    rows = [{"table_name": f"stg.{name}", "expected_rows": geo_count if name == "Geolocation" else len(df)} for name, df in t.items()]
    rows.append({"table_name": "stg.Geolocation", "expected_rows": geo_count})
    # These transformed row counts assume no ETL rejects; -1 unknown member is expected in dimensions.
    expected = {
        "stg.GeoDedup": geo_unique,
        "stg.CustomerMap": t["Customers"]["customer_id"].nunique(),
        "dim.Dim_Customer": t["Customers"]["customer_unique_id"].nunique() + 1,
        "dim.Dim_Product": t["Products"]["product_id"].nunique() + 1,
        "dim.Dim_Seller": t["Sellers"]["seller_id"].nunique() + 1,
        "dim.Dim_PaymentType": t["Payments"]["payment_type"].nunique() + 1,
        "fact.Fact_Orders": t["Orders"]["order_id"].nunique(),
        "fact.Fact_OrderItems": len(t["OrderItems"]),
        "fact.Fact_Payments": len(t["Payments"]),
    }
    rows.extend({"table_name": key, "expected_rows": int(value)} for key, value in expected.items())
    write_rows("expected_row_counts.csv", rows)
    o, i, p = prepare(t)
    out = [{"scope": "overall", "scope_value": "ALL", **metrics(o, i, p)}]
    for year, group in o.groupby("year", dropna=False):
        out.append({"scope": "year", "scope_value": str(year), **metrics(group, i, p)})
    for state, group in o.groupby("state", dropna=False):
        out.append({"scope": "state", "scope_value": str(state), **metrics(group, i, p)})
    for row in out:
        row["business_rules_version"] = RULES_VERSION
    write_rows("ground_truth_kpis.csv", out)
    checks = [
        ("Orders.order_id", t["Orders"], ["order_id"]),
        ("Customers.customer_id", t["Customers"], ["customer_id"]),
        ("Products.product_id", t["Products"], ["product_id"]),
        ("Sellers.seller_id", t["Sellers"], ["seller_id"]),
        ("OrderItems.order_id+order_item_id", t["OrderItems"], ["order_id", "order_item_id"]),
        ("Payments.order_id+payment_sequential", t["Payments"], ["order_id", "payment_sequential"]),
        ("Reviews.review_id", t["Reviews"], ["review_id"]),
    ]
    write_rows("source_duplicate_checks.csv", [{"key": label, "duplicate_occurrences": int(df.duplicated(keys).sum())} for label, df, keys in checks])
    for key, count in expected.items():
        print(f"EXPECTED {key}: {count:,}")
    print("\nOverall baseline:")
    print(pd.DataFrame(out).iloc[0].to_string())
    print("\nNOTE: KPI status/revenue/net_amount/date and review tie-break rules must be approved before final PASS/FAIL comparisons.")


if __name__ == "__main__":
    main()
