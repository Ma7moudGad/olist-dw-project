
from pathlib import Path
import pandas as pd

# ==========================================
# PROJECT CONFIGURATION
# ==========================================

BASE_DIR = Path(__file__).resolve().parent.parent

RAW_DIR = BASE_DIR / "raw"
PREPARED_DIR = BASE_DIR / "prepared"

DATASET_ID = "olistbr/brazilian-ecommerce"

DATASET_URL = (
    "https://www.kaggle.com/datasets/"
    + DATASET_ID
)

REQUIRED_FILES = [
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


# ==========================================
# VALIDATE SOURCE DATA
# ==========================================

def validate_source_files():

    print("\nChecking Olist source files...")

    if not RAW_DIR.exists():
        raise FileNotFoundError(
            f"Raw directory not found: {RAW_DIR}"
        )

    missing_files = []

    for filename in REQUIRED_FILES:

        file_path = RAW_DIR / filename

        if file_path.exists():
            print(f"[OK] {filename}")
        else:
            print(f"[MISSING] {filename}")
            missing_files.append(filename)

    if missing_files:
        raise FileNotFoundError(
            f"Missing files: {missing_files}"
        )

    print("\nAll 9 source files are available.")

    return True


# ==========================================
# PART 2: CSV TO EXCEL CONVERSION
# ==========================================

def prepare_excel_files():

    print("\nPreparing Excel extracts...")
    
    files = {
        "olist_sellers_dataset.csv": "sellers.xlsx",
        "product_category_name_translation.csv":
            "product_category_name_translation.xlsx"
    }

    for source_file, output_file in files.items():

        source_path = RAW_DIR / source_file
        output_path = PREPARED_DIR / output_file

        print(f"\nProcessing: {source_file}")

        # Read original CSV
        df = pd.read_csv(source_path)

        original_rows = len(df)
        original_columns = list(df.columns)

        # Export to Excel
        df.to_excel(
            output_path,
            index=False,
            engine="openpyxl"
        )

        # Verify exported Excel
        exported_df = pd.read_excel(output_path)

        assert len(exported_df) == original_rows, (
            f"Row count mismatch: {output_file}"
        )

        assert list(exported_df.columns) == original_columns, (
            f"Column mismatch: {output_file}"
        )

        print(f"[OK] Exported: {output_file}")
        print(f"Rows: {original_rows:,}")
        print(f"Columns: {len(original_columns)}")
        print("Verification: PASSED")
# ==========================================
# PART 3: SPLIT ORDERS BY YEAR
# ==========================================

def split_orders_by_year():

    print("\nSplitting orders by year...")

    source_path = RAW_DIR / "olist_orders_dataset.csv"

    df = pd.read_csv(
        source_path,
        parse_dates=["order_purchase_timestamp"]
    )

    original_rows = len(df)
    exported_rows = 0

    # Get all available years
    years = sorted(
        df["order_purchase_timestamp"].dt.year.dropna().unique()
    )

    for year in years:

        yearly_df = df[
            df["order_purchase_timestamp"].dt.year == year
        ]

        output_path = PREPARED_DIR / f"orders_{year}.csv"

        yearly_df.to_csv(
            output_path,
            index=False
        )

        exported_rows += len(yearly_df)

        print(f"[OK] Created orders_{year}.csv")
        print(f"Rows: {len(yearly_df):,}")

    # Verify all valid-date orders were exported
    expected_rows = df["order_purchase_timestamp"].notna().sum()

    assert exported_rows == expected_rows, (
        "Exported row count does not match valid-date orders."
    )

    print("\nOrders splitting completed.")
    print(f"Original rows: {original_rows:,}")
    print(f"Exported rows: {exported_rows:,}")
    print(f"Rows without purchase date: {original_rows - exported_rows:,}")
    print("Verification: PASSED")
# ==========================================
# MAIN
# ==========================================
def main():

    PREPARED_DIR.mkdir(parents=True, exist_ok=True)

    print("Olist Data Preparation")
    print("======================")
    print(f"Dataset: {DATASET_URL}")

    validate_source_files()
    prepare_excel_files()
    split_orders_by_year()


if __name__ == "__main__":
    main()