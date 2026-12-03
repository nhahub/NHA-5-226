# SQL Server: automatic CSV paths

`Run_SQL_Automatic.ps1` discovers cleaned CSV files from the downloaded repository. It prepares a temporary copy of the existing build script and uses `sqlcmd` to execute it. It does not edit the original SQL build script.

## Required layout

```text
Repository/
├── Python/processed_data/cleaned_source_data/
│   ├── parts_master_cleaned.csv
│   ├── purchase_orders_cleaned.csv
│   ├── quality_incidents_cleaned.csv
│   └── supply_chain_history_cleaned.csv
└── SQL/
    ├── Run_SQL_Automatic.ps1
    ├── 01_Scripts/SupplierPerformanceDW_FINAL_BUILD.sql
    └── 05_Validation/Run_Post_Deployment_Validation.sql
```

## Prerequisites and limits

- Windows, a **local** SQL Server 2019+ instance and `sqlcmd.exe` on PATH.
- Windows authentication and permissions to create the project database and run the supplied build and bulk imports.
- The SQL Server service account must be able to read the cleaned CSV files. Client access to a file is not proof that the service can read it. Do not store these files in a user-only or cloud-only location when the service lacks access.
- The build has fixed expected row counts for the supplied release dataset. A different dataset requires changes and validation; this tool does not adapt those rules.
- `SupplierPerformanceDW` must **not** already exist on the target instance. The launcher checks and replaces the original script's drop block with a refusal in its temporary copy. It will not intentionally delete an existing project database. For an existing database, use a separate disposable instance or arrange a backup and a separately authorized rebuild.
- The launcher supports a SQL Server on the same Windows computer only. Remote SQL Server requires a separately configured SQL Server-accessible location.

## Check repository paths without touching SQL Server

Open PowerShell in the `SQL` folder and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\Run_SQL_Automatic.ps1 -PrepareOnly
```

This checks files and prepares path substitutions in memory. It does not connect to SQL Server, build a database or prove the SQL Server service can access the files.

## Create the warehouse on a separate clean instance

```powershell
powershell -ExecutionPolicy Bypass -File .\Run_SQL_Automatic.ps1 -ServerInstance "localhost\SQLEXPRESS"
```

Replace the instance name with your own. Confirm the target instance and type `CREATE` only when you intend to create the database. The launcher stops after a `sqlcmd` error and runs the existing post-deployment validation after a successful build.

A permission or load failure may leave a partial database even though the command stops. Inspect output before taking further action. A successful script execution does not establish Power BI refresh or user acceptance. Reconcile the results with Python and refresh the report separately.

## Verification status

The path-preparation mode was tested on a local copy of the project layout. The automated build was not executed on SQL Server during preparation; the existing project database was left untouched. The transformations, dimensions, facts and metrics in the original build remain in place. Runtime results need verification on an appropriate disposable instance.
