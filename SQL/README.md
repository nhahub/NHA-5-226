# SQL Server Warehouse

This folder contains the SQL build and validation for the supplier performance warehouse. It loads the cleaned Python datasets, creates a dimensional model and exposes reporting views for reconciliation.

## Contents

```text
SQL/
├── 01_Scripts/
│   └── SupplierPerformanceDW_FINAL_BUILD.sql
├── 02_Documentation/
│   └── SupplierPerformanceDW_SQL_Final_Technical_Documentation.docx
├── 05_Validation/
│   └── Run_Post_Deployment_Validation.sql
├── Modeling.png
└── README.md
```

The cleaned CSVs are available in `../Python/processed_data/cleaned_source_data/` when that folder is uploaded. The build uses paths on the SQL Server host; edit the script's four path variables to the actual locations accessible to the SQL Server service account.

## Warehouse layers

- `stg`: landing tables for the four source-level CSVs.
- `dw`: supplier, site, part and date dimensions plus purchase-order, quality, inventory and forecast facts.
- `audit`: load counts and data-quality issues.
- `rpt`: views for tabular reporting and reconciliation.

The SQL model declares 17 foreign-key links across the dimensional warehouse. Purchase orders use separate order, promised and receipt date roles. The optional part-to-primary-supplier relationship describes an association; it does not prove the cause of an inventory issue.

## Build and validate

**Warning:** `SupplierPerformanceDW_FINAL_BUILD.sql` drops and recreates `SupplierPerformanceDW`. Use only an isolated project database, verify the target and preserve any data you need before running it.

1. Produce or locate the four cleaned CSVs in the Python workstream.
2. Open `01_Scripts/SupplierPerformanceDW_FINAL_BUILD.sql` in SSMS.
3. Update the four CSV paths to locations readable by the SQL Server service account.
4. Execute the build against the intended SQL Server instance. Inspect Messages and stop if any batch fails: `THROW` followed by `GO` does not necessarily prevent the client submitting later batches.
5. Run `05_Validation/Run_Post_Deployment_Validation.sql`; inspect all results and reconcile counts and delivery numerators with Python.

The saved project SQL validation screenshot records passing source-count and selected post-deployment checks. It does not establish that every possible relationship or Power BI refresh was tested. Re-run the checks in the target environment.

## Reporting definitions

Calculate overall rates using summed eligible numerators and denominators, rather than an unweighted average of supplier percentages. OTIF requires an on-time and fully received order; full receipt means `received_qty >= ordered_qty`.

Historical inventory snapshots are not automatically current inventory. Forecast scenario records lack shared Date–Site–Part keys, so aggregate scenario errors are not a paired model comparison.
