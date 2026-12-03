"""Release-gate checks for the supplied cleaned source data and scorecards.

Run from the Team_Python_Final folder:
    python tests/test_release_reconciliation.py
"""
from pathlib import Path

import pandas as pd


ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "processed_data" / "cleaned_source_data"
SCORECARDS = ROOT / "processed_data"


def read_csv(name: str) -> pd.DataFrame:
    return pd.read_csv(DATA / name)


def classify_delivery(po: pd.DataFrame) -> pd.DataFrame:
    on_time = po["receipt_date"].le(po["promised_date"])
    full = po["received_qty"].ge(po["ordered_qty"])
    return po.assign(is_on_time=on_time, is_fully_received=full, is_otif=on_time & full)


def validate_supplier_coverage(expected: pd.DataFrame, actual: pd.DataFrame) -> None:
    expected_suppliers = set(expected["supplier_id"])
    actual_suppliers = set(actual["supplier_id"])
    assert expected_suppliers == actual_suppliers, {
        "missing_from_scorecard": sorted(expected_suppliers - actual_suppliers),
        "unexpected_in_scorecard": sorted(actual_suppliers - expected_suppliers),
    }


def main() -> None:
    parts = read_csv("parts_master_cleaned.csv")
    po = read_csv("purchase_orders_cleaned.csv")
    quality = read_csv("quality_incidents_cleaned.csv")
    history = read_csv("supply_chain_history_cleaned.csv")

    expected_rows = {"parts": 300, "purchase_orders": 29_666, "quality": 368, "history": 280_800}
    actual_rows = {"parts": len(parts), "purchase_orders": len(po), "quality": len(quality), "history": len(history)}
    assert actual_rows == expected_rows, actual_rows
    assert sum(actual_rows.values()) == 311_134

    assert parts["part_id"].is_unique
    assert po["po_id"].is_unique
    assert quality["incident_id"].is_unique
    known_parts = set(parts["part_id"])
    assert set(po["part_id"]).issubset(known_parts)
    assert set(quality["part_id"]).issubset(known_parts)
    assert set(history["part_id"]).issubset(known_parts)

    po["order_date"] = pd.to_datetime(po["order_date"])
    po["promised_date"] = pd.to_datetime(po["promised_date"])
    po["receipt_date"] = pd.to_datetime(po["receipt_date"])
    expected_delivery = (
        classify_delivery(po)
        .groupby("supplier_id", as_index=False)
        .agg(Total_Orders=("po_id", "size"), On_Time_Orders=("is_on_time", "sum"), Fully_Received_Orders=("is_fully_received", "sum"), OTIF_Orders=("is_otif", "sum"))
    )
    delivered = pd.read_csv(SCORECARDS / "supplier_delivery_scorecard.csv")
    validate_supplier_coverage(expected_delivery, delivered)
    merged = expected_delivery.merge(delivered, on="supplier_id", how="outer", suffixes=("_expected", "_actual"), validate="one_to_one")
    for column in ["Total_Orders", "On_Time_Orders", "Fully_Received_Orders", "OTIF_Orders"]:
        assert (merged[f"{column}_expected"] == merged[f"{column}_actual"]).all(), column

    print("PASS: 311,134 source rows, keys, foreign-key references, and delivery scorecard reconcile.")


if __name__ == "__main__":
    main()
