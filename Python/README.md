# Python Analytics

This folder contains the reproducible analytics workstream for Supplier Performance Intelligence & Scorecard. It profiles and standardizes source data, calculates reference measures and checks delivery results before the SQL handoff.

## Contents

```text
Python/
├── raw_data/                 Four original CSV extracts
├── notebooks/                Analysis notebook and saved execution copy
├── processed_data/           Cleaned source data and analytical outputs
├── tests/                    Reconciliation and OTIF boundary checks
├── reports/                  Audit, valuation and traceability evidence
├── docs/                     Python technical documentation
├── requirements.txt
└── README.md
```

Retain the names and relative layout of the subfolders. The notebook can run from this folder or its `notebooks` directory. Saved outputs in the executed notebook may contain paths from the original execution environment; those paths are historical evidence, not required paths on your machine.

## Setup and execution

Requires Python 3.11 or newer. In a Windows terminal opened in the `Python` folder:

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
jupyter notebook
```

Open `notebooks/Supplier_Performance_Analysis_Professional_FINAL.ipynb` and run all cells in order. The notebook reads the four files in `raw_data/` and writes cleaned files and reference outputs under `processed_data/`. Review the results and audit reports before the SQL handoff.

The source files are `parts_master.csv`, `purchase_orders.csv`, `quality_incidents.csv` and `supply_chain_history.csv`. Keep them in `raw_data/` with those filenames.

## Validation

From this folder, run:

```powershell
python tests/test_release_reconciliation.py
python tests/test_delivery_boundaries.py
```

The first test checks source counts, selected keys and references, and reconciles delivery counts by supplier. The second covers under-, exact and over-receipt cases, a late order and supplier-coverage checks. Both returned PASS in a local run on 3 December 2026; rerun them after changes.

## Metric definitions

- **On time:** receipt date is on or before the promised date.
- **In full:** received quantity is greater than or equal to the ordered quantity.
- **OTIF:** both conditions hold for the same purchase order.
- **Quantity fulfillment:** total received quantity divided by total ordered quantity; this can exceed 100% if over-receipts occur.
- **Average late days:** average over late orders only.

## Interpretation and handoff

Use `processed_data/cleaned_source_data/` for SQL staging. Analytical scorecards are references for validation and do not replace source-grain facts. Keep missing shelf-life values as missing unless an authorized data owner supplies a rule or value. Inventory outputs are historical snapshots; they are not automatically the current stock balance.

Forecast scenario records have zero exact shared Date–Site–Part keys. Do not use their aggregate errors to claim a paired model comparison. Estimated scrap material value uses current unit cost and a USD reporting assumption; it is not audited accounting loss.

Source data is synthetic. Confirm publication permission for source and derived files before making them public.
