# Dashboard user manual

1. Open `Power_BI_Final/Supplier_Performance_Intelligence_Dashboards.pbix` in Power BI Desktop. If prompted for source settings, point the report to the intended SQL Server warehouse and use authorized credentials.
2. Use the Executive Overview, Supplier Performance, Inventory Risk, and Forecast Performance tabs. Apply the visible year, site, supplier, part or scenario filters applicable to each page; reset filters using the page control where available.
3. Supplier delivery: on-time means receipt by promised date; OTIF additionally requires full receipt. View totals and supplier-level values before drawing conclusions.
4. Inventory figures represent historical snapshot exposure; they are not automatically the current balance. Supplier attribution via primary supplier describes association, not proven cause.
5. Compare forecast WAPE within the relevant scenario. The two forecast types do not share exact Date-Site-Part observations, so their aggregate WAPE values do not prove one model is superior.
6. Scrap material value is an estimated measure using the current part cost and a USD reporting assumption; it is not an audited accounting loss.

Refresh only after verifying SQL Server connection and permissions. Reconcile the unfiltered report totals with SQL and Python after refresh.
