"""Regression checks for under-, fully, and over-received orders."""
import pandas as pd
from test_release_reconciliation import classify_delivery, validate_supplier_coverage


def test_full_receipt_and_otif_boundaries():
    orders = pd.DataFrame({"ordered_qty": [10, 10, 10, 10], "received_qty": [9, 10, 11, 11],
                           "promised_date": pd.to_datetime(["2026-01-03"] * 4),
                           "receipt_date": pd.to_datetime(["2026-01-02", "2026-01-02", "2026-01-02", "2026-01-04"])})
    result = classify_delivery(orders)
    assert result["is_fully_received"].tolist() == [False, True, True, True]
    assert result["is_otif"].tolist() == [False, True, True, False]


def test_supplier_coverage_rejects_missing_and_unexpected():
    expected = pd.DataFrame({"supplier_id": ["A", "B"]})
    validate_supplier_coverage(expected, pd.DataFrame({"supplier_id": ["B", "A"]}))
    for ids in (["A"], ["A", "B", "C"]):
        try:
            validate_supplier_coverage(expected, pd.DataFrame({"supplier_id": ids}))
        except AssertionError:
            continue
        raise AssertionError(f"Supplier coverage mismatch was not detected: {ids}")


if __name__ == "__main__":
    test_full_receipt_and_otif_boundaries()
    test_supplier_coverage_rejects_missing_and_unexpected()
    print("PASS: receipt and OTIF boundary cases")
