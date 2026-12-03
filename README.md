# Supplier Performance Intelligence & Scorecard

DEPI Professional Data Analytics capstone. This project analyzes aerospace supplier delivery and quality, historical inventory exposure, and forecast coverage. Python prepares and validates four extracts; SQL Server builds a dimensional warehouse; Power BI presents interactive results.

## Contents

- `Team_Python_Final/`: source notebooks, requirements, data, outputs, and tests.
- `Supplier_Performance_SQL_FINAL/`: SQL build, validation, data model, and technical documentation.
- `Power_BI_Final/`: Power BI report and page screenshots.
- `docs/`: project-wide DEPI documentation, data model, infographic, and release checklist.

## Run and validate

1. Python 3.11+: from `Team_Python_Final/`, create an environment, `pip install -r requirements.txt`, then run `notebooks/Supplier_Performance_Analysis_Professional_FINAL.ipynb` from top to bottom. Run `python tests/test_release_reconciliation.py` and `python tests/test_delivery_boundaries.py`.
2. SQL Server 2019+ and SSMS: use the cleaned CSVs; edit the four file paths in `Supplier_Performance_SQL_FINAL/01_Scripts/SupplierPerformanceDW_FINAL_BUILD.sql` to paths readable by the SQL Server service account. **The build drops and recreates SupplierPerformanceDW; use only an isolated disposable project database.** Check each batch for errors and stop before continuing after a failed batch; `THROW` followed by `GO` may not stop the client from submitting later batches. Run `05_Validation/Run_Post_Deployment_Validation.sql` and inspect Messages and all results.
3. Open `Power_BI_Final/Supplier_Performance_Intelligence_Dashboards.pbix` in Power BI Desktop. Configure its SQL Server source to the target instance if necessary; refresh and validate the dashboard against SQL.

## Key results and interpretation

311,134 source rows across four datasets; 40 suppliers; 29,666 purchase orders; 44.15% on-time delivery; 39.74% OTIF; 368 quality incidents. OTIF means the same order is on time and fully received (`received_qty >= ordered_qty`).

Inventory metrics are historical snapshots, not automatically current stock. Baseline and Adjusted forecasts have zero exact Date-Site-Part overlap, so WAPE figures are scenario-specific, not a paired accuracy comparison. Scrap value is an estimate using current unit cost and a USD reporting assumption. Shelf life is missing for 274 of 300 parts.

## Release status

The user reported successful execution of Python, SQL, and Power BI. `docs/evidence/SQL_Post_Deployment_Pass.png` shows load checks and post-deployment validation passing. Proposed team assignments and milestones appear in the proposal and timeline; actual completion and user acceptance remain to be confirmed. See `docs/06_Submission_Checklist.md`. Use a private repository until permission to publish the raw and derived data is confirmed.
