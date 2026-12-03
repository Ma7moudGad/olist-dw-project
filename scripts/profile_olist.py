
from pathlib import Path
import pandas as pd

# ==========================================
# PROJECT CONFIGURATION
# ==========================================

BASE_DIR = Path(__file__).resolve().parent.parent
RAW_DIR = BASE_DIR / "raw"
REPORTS_DIR = BASE_DIR / "reports"

CHUNK_SIZE = 100_000

DATASET_URL = (
    "https://www.kaggle.com/datasets/"
    "olistbr/brazilian-ecommerce"
)

SOURCE_FILES = [
    "olist_customers_dataset.csv",
    "olist_geolocation_dataset.csv",
    "olist_order_items_dataset.csv",
    "olist_order_payments_dataset.csv",
    "olist_order_reviews_dataset.csv",
    "olist_orders_dataset.csv",
    "olist_products_dataset.csv",
    "olist_sellers_dataset.csv",
    "product_category_name_translation.csv",
]

# Store all identified data-quality issues here.
DQ_ISSUES = []


# ==========================================
# HELPER FUNCTIONS
# ==========================================

def add_issue(
    table,
    issue,
    affected_records,
    rule,
    recommended_action
):
    """Add a data-quality finding to the consolidated log."""

    DQ_ISSUES.append({
        "table_name": table,
        "issue": issue,
        "affected_records": int(affected_records),
        "validation_rule": rule,
        "recommended_action": recommended_action
    })


def read_csv(filename, **kwargs):
    """Read a source CSV file."""

    return pd.read_csv(RAW_DIR / filename, **kwargs)


def save_report(data, filename):
    """Save a DataFrame inside the reports folder."""

    pd.DataFrame(data).to_csv(
        REPORTS_DIR / filename,
        index=False
    )

    print(f"[OK] {filename} created.")


# ==========================================
# VALIDATE SOURCE FILES
# ==========================================

def validate_source_files():

    print("\nChecking source files...")

    if not RAW_DIR.exists():
        raise FileNotFoundError(
            f"Raw directory not found: {RAW_DIR}"
        )

    missing_files = []

    for filename in SOURCE_FILES:

        file_path = RAW_DIR / filename

        if file_path.exists():
            print(f"[OK] {filename}")
        else:
            print(f"[MISSING] {filename}")
            missing_files.append(filename)

    if missing_files:
        raise FileNotFoundError(
            f"Missing source files: {missing_files}"
        )

    print("\nAll 9 source files are available.")


# ==========================================
# PART 1: TABLE PROFILING AND MISSING VALUES
# ==========================================

def profile_tables():

    print("\nProfiling source tables...")

    table_results = []
    missing_results = []

    for filename in SOURCE_FILES:

        file_path = RAW_DIR / filename

        print(f"\nProcessing: {filename}")

        columns = pd.read_csv(
            file_path,
            nrows=0
        ).columns.tolist()

        total_rows = 0

        null_counts = {
            column: 0 for column in columns
        }

        # Read large files in chunks.
        for chunk in pd.read_csv(
            file_path,
            chunksize=CHUNK_SIZE
        ):

            total_rows += len(chunk)

            chunk_nulls = chunk.isna().sum()

            for column in columns:
                null_counts[column] += int(
                    chunk_nulls[column]
                )

        table_results.append({
            "table_name": filename,
            "row_count": total_rows,
            "column_count": len(columns)
        })

        for column in columns:

            missing_count = null_counts[column]

            percentage = (
                missing_count / total_rows * 100
                if total_rows else 0
            )

            missing_results.append({
                "table_name": filename,
                "column_name": column,
                "missing_count": missing_count,
                "missing_percentage": round(
                    percentage, 2
                )
            })

            if missing_count > 0:

                add_issue(
                    filename,
                    f"Missing values in {column}",
                    missing_count,
                    f"{column} should be populated where required.",
                    "Review business rules before handling nulls."
                )

        print(f"Rows: {total_rows:,}")
        print(f"Columns: {len(columns)}")

    save_report(
        table_results,
        "table_profile.csv"
    )

    save_report(
        missing_results,
        "missing_values.csv"
    )


# ==========================================
# PART 2: DUPLICATE KEY CHECKS
# ==========================================

def check_duplicates():

    print("\nChecking duplicate keys...")

    checks = [
        ("olist_customers_dataset.csv", ["customer_id"]),
        ("olist_orders_dataset.csv", ["order_id"]),
        ("olist_products_dataset.csv", ["product_id"]),
        ("olist_sellers_dataset.csv", ["seller_id"]),
        ("olist_order_reviews_dataset.csv", ["review_id"]),
        (
            "olist_order_items_dataset.csv",
            ["order_id", "order_item_id"]
        ),
        (
            "olist_order_payments_dataset.csv",
            ["order_id", "payment_sequential"]
        ),
        (
            "product_category_name_translation.csv",
            ["product_category_name"]
        ),
    ]

    results = []

    for filename, key_columns in checks:

        df = read_csv(
            filename,
            usecols=key_columns,
            dtype=str
        )

        duplicate_count = int(
            df.duplicated(
                subset=key_columns
            ).sum()
        )

        results.append({
            "table_name": filename,
            "key_columns": ", ".join(key_columns),
            "duplicate_key_count": duplicate_count,
            "status": (
                "PASS" if duplicate_count == 0
                else "REVIEW"
            )
        })

        print(
            f"{filename}: "
            f"{duplicate_count:,} duplicate keys"
        )

        if duplicate_count > 0:

            add_issue(
                filename,
                "Duplicate key values",
                duplicate_count,
                f"{', '.join(key_columns)} should uniquely identify records.",
                "Investigate duplicates before loading the target table."
            )

    save_report(
        results,
        "duplicate_checks.csv"
    )


# ==========================================
# PART 3: ORPHAN FOREIGN KEY CHECKS
# ==========================================

def load_key_set(filename, column):

    df = read_csv(
        filename,
        usecols=[column],
        dtype=str
    )

    return set(
        df[column].dropna()
    )


def check_orphans():

    print("\nChecking orphan foreign keys...")

    customers = load_key_set(
        "olist_customers_dataset.csv",
        "customer_id"
    )

    orders = load_key_set(
        "olist_orders_dataset.csv",
        "order_id"
    )

    products = load_key_set(
        "olist_products_dataset.csv",
        "product_id"
    )

    sellers = load_key_set(
        "olist_sellers_dataset.csv",
        "seller_id"
    )

    checks = [
        (
            "olist_orders_dataset.csv",
            "customer_id",
            customers
        ),
        (
            "olist_order_items_dataset.csv",
            "order_id",
            orders
        ),
        (
            "olist_order_items_dataset.csv",
            "product_id",
            products
        ),
        (
            "olist_order_items_dataset.csv",
            "seller_id",
            sellers
        ),
        (
            "olist_order_payments_dataset.csv",
            "order_id",
            orders
        ),
        (
            "olist_order_reviews_dataset.csv",
            "order_id",
            orders
        ),
    ]

    results = []

    for filename, column, parent_keys in checks:

        df = read_csv(
            filename,
            usecols=[column],
            dtype=str
        )

        child_keys = df[column].dropna()

        orphan_count = int(
            (~child_keys.isin(parent_keys)).sum()
        )

        results.append({
            "child_table": filename,
            "foreign_key": column,
            "parent_key_count": len(parent_keys),
            "orphan_count": orphan_count,
            "status": (
                "PASS" if orphan_count == 0
                else "REVIEW"
            )
        })

        print(
            f"{filename}.{column}: "
            f"{orphan_count:,} orphan records"
        )

        if orphan_count > 0:

            add_issue(
                filename,
                f"Orphan foreign key: {column}",
                orphan_count,
                f"{column} must exist in its parent table.",
                "Investigate and quarantine invalid references."
            )

    save_report(
        results,
        "orphan_checks.csv"
    )


# ==========================================
# PART 4: REVIEW DUPLICATE INVESTIGATION
# ==========================================

def investigate_review_duplicates():

    print("\nInvestigating review duplicates...")

    df = read_csv(
        "olist_order_reviews_dataset.csv"
    )

    exact_duplicates = int(
        df.duplicated().sum()
    )

    repeated_ids = df[
        df.duplicated(
            subset=["review_id"],
            keep=False
        )
    ]

    duplicate_id_count = int(
        df.duplicated(
            subset=["review_id"]
        ).sum()
    )

    distinct_repeated_ids = int(
        repeated_ids["review_id"].nunique()
    )

    multiple_reviews = df[
        df.duplicated(
            subset=["order_id"],
            keep=False
        )
    ]

    multiple_review_orders = int(
        multiple_reviews["order_id"].nunique()
    )

    extra_review_rows = int(
        df.duplicated(
            subset=["order_id"]
        ).sum()
    )

    print(
        f"Exact duplicate rows: {exact_duplicates:,}"
    )

    print(
        f"Rows with repeated review IDs: {len(repeated_ids):,}"
    )

    print(
        f"Duplicate review ID occurrences: {duplicate_id_count:,}"
    )

    print(
        f"Distinct repeated review IDs: {distinct_repeated_ids:,}"
    )

    print(
        f"Orders with multiple review records: "
        f"{multiple_review_orders:,}"
    )

    print(
        f"Additional review rows for repeated orders: "
        f"{extra_review_rows:,}"
    )

    repeated_ids.to_csv(
        REPORTS_DIR / "repeated_review_ids.csv",
        index=False
    )

    if exact_duplicates > 0:

        add_issue(
            "olist_order_reviews_dataset.csv",
            "Exact duplicate review records",
            exact_duplicates,
            "Entire review records should not be repeated.",
            "Investigate before removing exact duplicates."
        )

    if duplicate_id_count > 0:

        add_issue(
            "olist_order_reviews_dataset.csv",
            "Repeated review IDs",
            duplicate_id_count,
            "review_id is expected to uniquely identify a review.",
            "Investigate repeated IDs before loading reviews."
        )

    print("[OK] repeated_review_ids.csv created.")


# ==========================================
# PART 5: CUSTOMER ANALYSIS
# ==========================================

def analyze_customers():

    print("\nAnalyzing customer identifiers...")

    df = read_csv(
        "olist_customers_dataset.csv",
        usecols=[
            "customer_id",
            "customer_unique_id"
        ],
        dtype=str
    )

    unique_customer_ids = int(
        df["customer_unique_id"].nunique()
    )

    repeated_rows = int(
        df.duplicated(
            subset=["customer_unique_id"]
        ).sum()
    )

    repeated_customer_groups = df[
        df.duplicated(
            subset=["customer_unique_id"],
            keep=False
        )
    ]

    distinct_repeated_customers = int(
        repeated_customer_groups[
            "customer_unique_id"
        ].nunique()
    )

    print(
        f"Customer records: {len(df):,}"
    )

    print(
        f"Distinct customer_unique_id values: "
        f"{unique_customer_ids:,}"
    )

    print(
        f"Additional records for repeat customers: "
        f"{repeated_rows:,}"
    )

    print(
        f"Customers appearing in multiple records: "
        f"{distinct_repeated_customers:,}"
    )

    results = [{
        "customer_records": len(df),
        "distinct_customer_unique_ids": unique_customer_ids,
        "additional_repeat_customer_records": repeated_rows,
        "distinct_repeat_customers": distinct_repeated_customers
    }]

    save_report(
        results,
        "customer_analysis.csv"
    )


# ==========================================
# PART 6: PRODUCT CATEGORY CHECKS
# ==========================================

def check_product_categories():

    print("\nChecking product categories...")

    products = read_csv(
        "olist_products_dataset.csv",
        usecols=["product_id", "product_category_name"],
        dtype=str
    )

    translations = read_csv(
        "product_category_name_translation.csv",
        dtype=str
    )

    # Products without a category
    missing_category = products[
        products["product_category_name"].isna()
        | (
            products["product_category_name"]
            .str.strip()
            .eq("")
        )
    ]

    missing_count = len(missing_category)

    print(
        f"Products without categories: {missing_count:,}"
    )

    # Categories that do not have an English translation
    translated_categories = set(
        translations["product_category_name"].dropna()
    )

    product_categories = set(
        products["product_category_name"].dropna()
    )

    untranslated_categories = (
        product_categories - translated_categories
    )

    untranslated_count = len(
        untranslated_categories
    )

    print(
        f"Categories without English translation: "
        f"{untranslated_count:,}"
    )

    pd.DataFrame({
        "product_category_name": sorted(
            untranslated_categories
        )
    }).to_csv(
        REPORTS_DIR / "untranslated_categories.csv",
        index=False
    )

    if missing_count > 0:

        add_issue(
            "olist_products_dataset.csv",
            "Products without category",
            missing_count,
            "Product category should be populated where available.",
            "Use an Unknown category or quarantine according to project rules."
        )

    if untranslated_count > 0:

        add_issue(
            "product_category_name_translation.csv",
            "Categories without English translation",
            untranslated_count,
            "Every source category should have a translation.",
            "Keep the original category and map missing translations to a fallback label."
        )

    print("[OK] untranslated_categories.csv created.")


# ==========================================
# PART 7: CANCELLED ORDER CHECK
# ==========================================

def check_cancelled_orders():

    print("\nChecking cancelled orders...")

    orders = read_csv(
        "olist_orders_dataset.csv",
        usecols=[
            "order_id",
            "order_status",
            "order_delivered_customer_date"
        ]
    )

    cancelled = orders[
        orders["order_status"].eq("canceled")
    ]

    cancelled_without_delivery = cancelled[
        cancelled["order_delivered_customer_date"].isna()
    ]

    cancelled_count = len(cancelled)

    no_delivery_count = len(
        cancelled_without_delivery
    )

    print(
        f"Cancelled orders: {cancelled_count:,}"
    )

    print(
        f"Cancelled orders without delivery date: "
        f"{no_delivery_count:,}"
    )

    cancelled_without_delivery.to_csv(
        REPORTS_DIR / "cancelled_without_delivery.csv",
        index=False
    )

    # This is a business-rule observation:
    # cancelled orders normally do not have delivery dates.
    if no_delivery_count > 0:

        add_issue(
            "olist_orders_dataset.csv",
            "Cancelled orders without delivery date",
            no_delivery_count,
            "Review cancelled orders separately from delivered orders.",
            "Exclude cancelled orders from delivery performance calculations."
        )

    print("[OK] cancelled_without_delivery.csv created.")


# ==========================================
# PART 8: EXPORT CONSOLIDATED DQ LOG
# ==========================================

def export_dq_log():

    print("\nCreating consolidated Data Quality Log...")

    save_report(
        DQ_ISSUES,
        "data_quality_issues.csv"
    )

    print(
        f"Total documented findings: {len(DQ_ISSUES):,}"
    )


# ==========================================
# MAIN
# ==========================================

def main():

    REPORTS_DIR.mkdir(
        parents=True,
        exist_ok=True
    )

    DQ_ISSUES.clear()

    print("Olist Data Quality Profiling")
    print("============================")
    print(f"Dataset: {DATASET_URL}")

    validate_source_files()

    profile_tables()

    check_duplicates()

    check_orphans()

    investigate_review_duplicates()

    analyze_customers()

    check_product_categories()

    check_cancelled_orders()

    export_dq_log()

    print("\n================================")
    print("DATA QUALITY PROFILING COMPLETED")
    print("================================")

    print(f"Reports directory: {REPORTS_DIR}")


if __name__ == "__main__":
    main()
