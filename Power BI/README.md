# Power BI Dashboard

The Power BI report presents supplier delivery, quality, historical inventory exposure and forecast coverage for the supplied synthetic aerospace dataset.

## Contents

```text
Power BI/
├── Supplier_Performance_Intelligence_Dashboards.pbix
├── Executive Overview.png
├── Supplier Performance.png
├── Inventory Risk.png
├── Forecast Performance.png
└── README.md
```

The PNGs are saved page images for review and documentation. They do not by themselves demonstrate a current refresh or filter interaction. Preserve any additional image assets needed by the PBIX or project documentation when preparing the final upload.

## Open and refresh

1. Build and validate the SQL warehouse using the [SQL instructions](../SQL/README.md).
2. Open `Supplier_Performance_Intelligence_Dashboards.pbix` in Power BI Desktop.
3. Configure the source to the intended SQL Server instance and database and use authorized credentials.
4. Refresh the report; investigate any connection, permission or data errors.
5. With filters reset, compare order counts and KPI numerators and denominators with Python and SQL.
6. Test supplier, site and date filters as applicable, reset the filters and record the test results if evidence is required.

The report uses the SQL `dw` star schema for interactive analysis. SQL `rpt` views support tabular reconciliation.

## Report pages

| Page | Use |
| --- | --- |
| Executive Overview | Review the portfolio and identify issues for follow-up |
| Supplier Performance | Investigate delivery, OTIF and quality in supplier context |
| Inventory Risk | Review exposure by part and site using an explicit snapshot date |
| Forecast Performance | Inspect scenario coverage and scenario-specific measures |

## Reading the results

OTIF requires the same order to be on time and fully received. A lower rate can prompt investigation, but it does not establish the cause of delay or authorize an automatic supplier decision.

Inventory measures represent historical snapshots. Estimated scrap material value applies current unit cost to historical incidents and assumes USD; it is not an audited accounting loss. Forecast scenarios have zero matched Date–Site–Part keys, so their aggregate error measures cannot establish a fair paired comparison.

The team reported running the report. Capture dated refresh and filter-test evidence and obtain user acceptance if required by the instructor.
