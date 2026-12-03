/*
================================================================================
SUPPLIER PERFORMANCE INTELLIGENCE & SCORECARD
FINAL SQL SERVER DATA WAREHOUSE BUILD
Platform: Microsoft SQL Server 2019+ / SSMS
Database: SupplierPerformanceDW
Execution: Run this file from top to bottom after setting the four CSV paths.
IMPORTANT: This is a rebuild script. It DROPS and recreates project schemas.
Use only in a dedicated project database. Back up before rerunning on populated DB.
================================================================================

LOAD STRATEGY
1) The four Python-cleaned source CSVs are loaded to NVARCHAR staging.
2) Typed DW dimensions/facts are built from staging.
3) Power BI uses the dw star schema; rpt views support reconciliation.
4) QA/reconciliation result sets are emitted at the end.

CSV PATHS: edit the four variables in Section 2. The SQL Server service account
must have read permission to those paths. BULK INSERT reads from the SQL Server
host, not necessarily the SSMS client machine.

BUSINESS CONVENTIONS
- OTIF = same PO is on time AND fully received.
- Fully received = received_qty >= ordered_qty.
- Late days average includes late POs only.
- Quantity fulfillment can exceed 100% (over-receipts are not capped).
- Inventory is historical snapshot exposure, not current balance.
- Blocked quantity rate = SUM(blocked_qty)/SUM(on_hand_qty)*100.
- Scrap material value USD = scrap_qty * Parts Master Standard Unit Cost.
- USD is a project reporting assumption; cost is estimated material value, not
  audited accounting loss. Current master cost is used for historical incidents.
- Baseline and Adjusted forecasts have zero exact shared Date-Site-Part keys;
  do not interpret their separate aggregates as paired accuracy comparison.
- PO source has no explicit cancellation/status field. A missing receipt date
  triggers a source validation error; business eligibility needs confirmation.
- THROW stops its batch. The client may continue after GO: configure the client
  to stop on errors or execute and check batches explicitly before continuing.
================================================================================
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

/*==============================================================================
  0. DATABASE AND SCHEMAS
==============================================================================*/
USE master;
GO
/* Destructive rebuild: close sessions and drop ONLY the dedicated project DB. */
IF DB_ID(N'SupplierPerformanceDW') IS NOT NULL
BEGIN
    ALTER DATABASE SupplierPerformanceDW SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE SupplierPerformanceDW;
END;
GO
CREATE DATABASE SupplierPerformanceDW;
GO
USE SupplierPerformanceDW;
GO
CREATE SCHEMA stg;
GO
CREATE SCHEMA dw;
GO
CREATE SCHEMA rpt;
GO
CREATE SCHEMA audit;
GO

/*==============================================================================
  1. STAGING TABLES — preserve source values as text before typed conversion
==============================================================================*/
CREATE TABLE stg.PartsMaster
(
    part_id NVARCHAR(100) NULL, part_family NVARCHAR(200) NULL,
    criticality_class NVARCHAR(30) NULL, unit_cost NVARCHAR(100) NULL,
    lead_time_days NVARCHAR(100) NULL, supplier_id_primary NVARCHAR(100) NULL,
    supplier_risk_class NVARCHAR(100) NULL, is_repairable NVARCHAR(30) NULL,
    shelf_life_days NVARCHAR(100) NULL
);
CREATE TABLE stg.PurchaseOrders
(
    po_id NVARCHAR(100) NULL, supplier_id NVARCHAR(100) NULL,
    site_id NVARCHAR(100) NULL, part_id NVARCHAR(100) NULL,
    order_date NVARCHAR(100) NULL, promised_date NVARCHAR(100) NULL,
    receipt_date NVARCHAR(100) NULL, ordered_qty NVARCHAR(100) NULL,
    received_qty NVARCHAR(100) NULL
);
CREATE TABLE stg.QualityIncidents
(
    incident_id NVARCHAR(100) NULL, incident_date NVARCHAR(100) NULL,
    part_id NVARCHAR(100) NULL, supplier_id NVARCHAR(100) NULL,
    site_id NVARCHAR(100) NULL, defect_severity NVARCHAR(100) NULL,
    defect_type NVARCHAR(200) NULL, scrap_qty NVARCHAR(100) NULL
);
CREATE TABLE stg.SupplyChainHistory
(
    [date] NVARCHAR(100) NULL, site_id NVARCHAR(100) NULL,
    part_id NVARCHAR(100) NULL, planned_maintenance NVARCHAR(30) NULL,
    consumption_qty NVARCHAR(100) NULL, on_hand_qty NVARCHAR(100) NULL,
    backorder_qty NVARCHAR(100) NULL, blocked_qty NVARCHAR(100) NULL,
    forecast_qty NVARCHAR(100) NULL, forecast_type NVARCHAR(100) NULL,
    forecast_uplift_pct NVARCHAR(100) NULL
);
GO

/*==============================================================================
  2. CSV LOAD — EDIT THESE PATHS
==============================================================================*/
DECLARE @PartsPath NVARCHAR(4000) = N'D:\DEPI\Final_Project(DEPI)\New folder\Team_Python_Final\processed_data\cleaned_source_data\parts_master_cleaned.csv';
DECLARE @POPath NVARCHAR(4000) = N'D:\DEPI\Final_Project(DEPI)\New folder\Team_Python_Final\processed_data\cleaned_source_data\purchase_orders_cleaned.csv';
DECLARE @QualityPath NVARCHAR(4000) = N'D:\DEPI\Final_Project(DEPI)\New folder\Team_Python_Final\processed_data\cleaned_source_data\quality_incidents_cleaned.csv';
DECLARE @HistoryPath NVARCHAR(4000) = N'D:\DEPI\Final_Project(DEPI)\New folder\Team_Python_Final\processed_data\cleaned_source_data\supply_chain_history_cleaned.csv';

DECLARE @sql NVARCHAR(MAX);
SET @sql = N'BULK INSERT stg.PartsMaster FROM ''' + REPLACE(@PartsPath,'''','''''') +
 N''' WITH (FORMAT=''CSV'', FIRSTROW=2, ROWTERMINATOR=''0x0a'', CODEPAGE=''65001'', TABLOCK, KEEPNULLS);';
EXEC sys.sp_executesql @sql;
SET @sql = N'BULK INSERT stg.PurchaseOrders FROM ''' + REPLACE(@POPath,'''','''''') +
 N''' WITH (FORMAT=''CSV'', FIRSTROW=2, ROWTERMINATOR=''0x0a'', CODEPAGE=''65001'', TABLOCK, KEEPNULLS);';
EXEC sys.sp_executesql @sql;
SET @sql = N'BULK INSERT stg.QualityIncidents FROM ''' + REPLACE(@QualityPath,'''','''''') +
 N''' WITH (FORMAT=''CSV'', FIRSTROW=2, ROWTERMINATOR=''0x0a'', CODEPAGE=''65001'', TABLOCK, KEEPNULLS);';
EXEC sys.sp_executesql @sql;
SET @sql = N'BULK INSERT stg.SupplyChainHistory FROM ''' + REPLACE(@HistoryPath,'''','''''') +
 N''' WITH (FORMAT=''CSV'', FIRSTROW=2, ROWTERMINATOR=''0x0a'', CODEPAGE=''65001'', TABLOCK, KEEPNULLS);';
EXEC sys.sp_executesql @sql;
GO

/*==============================================================================
  3. AUDIT TABLES + SOURCE PROFILING
==============================================================================*/
CREATE TABLE audit.LoadAudit
(
    AuditID INT IDENTITY(1,1) PRIMARY KEY,
    SourceTable SYSNAME NOT NULL,
    LoadedRows BIGINT NOT NULL,
    ExpectedRows BIGINT NULL,
    LoadStatus VARCHAR(20) NOT NULL,
    AuditDtm DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME()
);
INSERT audit.LoadAudit(SourceTable,LoadedRows,ExpectedRows,LoadStatus)
SELECT 'PartsMaster',COUNT_BIG(*),300,CASE WHEN COUNT_BIG(*)=300 THEN 'PASS' ELSE 'REVIEW' END FROM stg.PartsMaster
UNION ALL SELECT 'PurchaseOrders',COUNT_BIG(*),29666,CASE WHEN COUNT_BIG(*)=29666 THEN 'PASS' ELSE 'REVIEW' END FROM stg.PurchaseOrders
UNION ALL SELECT 'QualityIncidents',COUNT_BIG(*),368,CASE WHEN COUNT_BIG(*)=368 THEN 'PASS' ELSE 'REVIEW' END FROM stg.QualityIncidents
UNION ALL SELECT 'SupplyChainHistory',COUNT_BIG(*),280800,CASE WHEN COUNT_BIG(*)=280800 THEN 'PASS' ELSE 'REVIEW' END FROM stg.SupplyChainHistory;
GO

/* A partial or over-sized load invalidates every downstream reconciliation. */
IF EXISTS (SELECT 1 FROM audit.LoadAudit WHERE LoadStatus <> 'PASS')
BEGIN
    SELECT * FROM audit.LoadAudit WHERE LoadStatus <> 'PASS';
    THROW 51000, 'Source row-count validation failed. Correct the CSV path or file before continuing.', 1;
END;
GO

CREATE TABLE audit.DataQualityIssue
(
    IssueID BIGINT IDENTITY(1,1) PRIMARY KEY,
    SourceName SYSNAME NOT NULL,
    IssueType VARCHAR(80) NOT NULL,
    IssueCount BIGINT NOT NULL,
    Severity VARCHAR(20) NOT NULL,
    DetectedDtm DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME()
);
INSERT audit.DataQualityIssue(SourceName,IssueType,IssueCount,Severity)
SELECT 'PartsMaster','Duplicate part_id',COUNT_BIG(*),'ERROR'
FROM (SELECT part_id FROM stg.PartsMaster GROUP BY part_id HAVING COUNT(*)>1) d
UNION ALL SELECT 'PurchaseOrders','Duplicate po_id',COUNT_BIG(*),'ERROR'
FROM (SELECT po_id FROM stg.PurchaseOrders GROUP BY po_id HAVING COUNT(*)>1) d
UNION ALL SELECT 'QualityIncidents','Duplicate incident_id',COUNT_BIG(*),'ERROR'
FROM (SELECT incident_id FROM stg.QualityIncidents GROUP BY incident_id HAVING COUNT(*)>1) d
UNION ALL SELECT 'PurchaseOrders','Invalid required date or quantity',COUNT_BIG(*),'ERROR'
FROM stg.PurchaseOrders
WHERE TRY_CONVERT(date,order_date) IS NULL OR TRY_CONVERT(date,promised_date) IS NULL
   OR TRY_CONVERT(date,receipt_date) IS NULL
   OR TRY_CONVERT(int,ordered_qty) IS NULL OR TRY_CONVERT(int,received_qty) IS NULL
UNION ALL SELECT 'QualityIncidents','Invalid incident date or scrap quantity',COUNT_BIG(*),'ERROR'
FROM stg.QualityIncidents
WHERE TRY_CONVERT(date,incident_date) IS NULL OR TRY_CONVERT(int,scrap_qty) IS NULL
UNION ALL SELECT 'SupplyChainHistory','Invalid date or numeric quantity',COUNT_BIG(*),'ERROR'
FROM stg.SupplyChainHistory
WHERE TRY_CONVERT(date,[date]) IS NULL OR TRY_CONVERT(int,consumption_qty) IS NULL
   OR TRY_CONVERT(int,on_hand_qty) IS NULL OR TRY_CONVERT(int,backorder_qty) IS NULL
   OR TRY_CONVERT(int,blocked_qty) IS NULL OR TRY_CONVERT(int,forecast_qty) IS NULL
 UNION ALL SELECT 'PurchaseOrders','Invalid quantity domain',COUNT_BIG(*),'ERROR'
 FROM stg.PurchaseOrders
 WHERE TRY_CONVERT(int,ordered_qty) <= 0 OR TRY_CONVERT(int,received_qty) < 0
 UNION ALL SELECT 'QualityIncidents','Negative scrap quantity',COUNT_BIG(*),'ERROR'
 FROM stg.QualityIncidents WHERE TRY_CONVERT(int,scrap_qty) < 0
 UNION ALL SELECT 'SupplyChainHistory','Invalid inventory or forecast domain',COUNT_BIG(*),'ERROR'
 FROM stg.SupplyChainHistory
 WHERE TRY_CONVERT(int,consumption_qty) < 0 OR TRY_CONVERT(int,on_hand_qty) < 0
    OR TRY_CONVERT(int,backorder_qty) < 0 OR TRY_CONVERT(int,blocked_qty) < 0
    OR TRY_CONVERT(int,forecast_qty) < 0 OR TRY_CONVERT(int,blocked_qty) > TRY_CONVERT(int,on_hand_qty)
UNION ALL SELECT 'PartsMaster','Invalid unit_cost',COUNT_BIG(*),'ERROR'
FROM stg.PartsMaster WHERE TRY_CONVERT(decimal(18,2),unit_cost) IS NULL
 UNION ALL SELECT 'PartsMaster','Invalid part master domain',COUNT_BIG(*),'ERROR'
 FROM stg.PartsMaster
 WHERE NULLIF(LTRIM(RTRIM(part_id)),'') IS NULL OR TRY_CONVERT(decimal(18,2),unit_cost) < 0
    OR TRY_CONVERT(int,lead_time_days) < 0
 UNION ALL SELECT 'PurchaseOrders','Unknown part_id',COUNT_BIG(*),'ERROR'
 FROM stg.PurchaseOrders po
 LEFT JOIN stg.PartsMaster p ON LTRIM(RTRIM(p.part_id))=LTRIM(RTRIM(po.part_id))
 WHERE p.part_id IS NULL
 UNION ALL SELECT 'QualityIncidents','Unknown part_id',COUNT_BIG(*),'ERROR'
 FROM stg.QualityIncidents qi
 LEFT JOIN stg.PartsMaster p ON LTRIM(RTRIM(p.part_id))=LTRIM(RTRIM(qi.part_id))
 WHERE p.part_id IS NULL
 UNION ALL SELECT 'SupplyChainHistory','Unknown part_id',COUNT_BIG(*),'ERROR'
 FROM stg.SupplyChainHistory h
 LEFT JOIN stg.PartsMaster p ON LTRIM(RTRIM(p.part_id))=LTRIM(RTRIM(h.part_id))
 WHERE p.part_id IS NULL
UNION ALL SELECT 'PartsMaster','Missing shelf_life_days',COUNT_BIG(*),'INFO'
FROM stg.PartsMaster WHERE NULLIF(LTRIM(RTRIM(shelf_life_days)),'') IS NULL;
GO

/* Raise an error on invalid fields; client must stop subsequent GO batches. */
IF EXISTS (SELECT 1 FROM audit.DataQualityIssue WHERE Severity='ERROR' AND IssueCount>0)
BEGIN
    SELECT * FROM audit.DataQualityIssue WHERE Severity='ERROR' AND IssueCount>0;
    THROW 51001, 'Source validation failed. Review audit.DataQualityIssue before continuing.', 1;
END;
GO

/*==============================================================================
  4. CONFORMED DIMENSIONS
==============================================================================*/
CREATE TABLE dw.DimSupplier
(
    SupplierKey INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimSupplier PRIMARY KEY,
    supplier_id VARCHAR(100) NOT NULL CONSTRAINT UQ_DimSupplier_supplier_id UNIQUE
);
INSERT dw.DimSupplier(supplier_id)
SELECT supplier_id FROM
(
    SELECT NULLIF(LTRIM(RTRIM(supplier_id_primary)),'') supplier_id FROM stg.PartsMaster
    UNION SELECT NULLIF(LTRIM(RTRIM(supplier_id)),'') FROM stg.PurchaseOrders
    UNION SELECT NULLIF(LTRIM(RTRIM(supplier_id)),'') FROM stg.QualityIncidents
) s WHERE supplier_id IS NOT NULL;

CREATE TABLE dw.DimSite
(
    SiteKey INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimSite PRIMARY KEY,
    site_id VARCHAR(100) NOT NULL CONSTRAINT UQ_DimSite_site_id UNIQUE
);
INSERT dw.DimSite(site_id)
SELECT site_id FROM
(
    SELECT NULLIF(LTRIM(RTRIM(site_id)),'') site_id FROM stg.PurchaseOrders
    UNION SELECT NULLIF(LTRIM(RTRIM(site_id)),'') FROM stg.QualityIncidents
    UNION SELECT NULLIF(LTRIM(RTRIM(site_id)),'') FROM stg.SupplyChainHistory
) s WHERE site_id IS NOT NULL;

CREATE TABLE dw.DimPart
(
    PartKey INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimPart PRIMARY KEY,
    part_id VARCHAR(100) NOT NULL CONSTRAINT UQ_DimPart_part_id UNIQUE,
    part_family VARCHAR(200) NULL,
    criticality_class VARCHAR(30) NULL,
    unit_cost_usd DECIMAL(18,2) NULL,
    lead_time_days INT NULL,
    PrimarySupplierKey INT NULL,
    supplier_risk_class VARCHAR(100) NULL,
    is_repairable BIT NULL,
    shelf_life_days INT NULL,
    CONSTRAINT FK_DimPart_PrimarySupplier FOREIGN KEY(PrimarySupplierKey) REFERENCES dw.DimSupplier(SupplierKey)
);
INSERT dw.DimPart(part_id,part_family,criticality_class,unit_cost_usd,lead_time_days,
                  PrimarySupplierKey,supplier_risk_class,is_repairable,shelf_life_days)
SELECT LTRIM(RTRIM(p.part_id)),
       NULLIF(LTRIM(RTRIM(p.part_family)),''),
       NULLIF(LTRIM(RTRIM(p.criticality_class)),''),
       TRY_CONVERT(decimal(18,2),p.unit_cost),
       TRY_CONVERT(int,p.lead_time_days),
       s.SupplierKey,
       NULLIF(LTRIM(RTRIM(p.supplier_risk_class)),''),
       CASE UPPER(LTRIM(RTRIM(p.is_repairable))) WHEN 'YES' THEN 1 WHEN 'NO' THEN 0 END,
       TRY_CONVERT(int,NULLIF(LTRIM(RTRIM(p.shelf_life_days)),''))
FROM stg.PartsMaster p
LEFT JOIN dw.DimSupplier s ON s.supplier_id=LTRIM(RTRIM(p.supplier_id_primary));

CREATE TABLE dw.DimDate
(
    DateKey INT NOT NULL CONSTRAINT PK_DimDate PRIMARY KEY,
    FullDate DATE NOT NULL CONSTRAINT UQ_DimDate_FullDate UNIQUE,
    [Year] SMALLINT NOT NULL, [Quarter] TINYINT NOT NULL,
    [Month] TINYINT NOT NULL, MonthName VARCHAR(20) NOT NULL,
    [Day] TINYINT NOT NULL, DayName VARCHAR(20) NOT NULL
);
DECLARE @MinDate DATE, @MaxDate DATE;
SELECT @MinDate=MIN(d),@MaxDate=MAX(d) FROM
(
    SELECT TRY_CONVERT(date,order_date) d FROM stg.PurchaseOrders
    UNION ALL SELECT TRY_CONVERT(date,promised_date) FROM stg.PurchaseOrders
    UNION ALL SELECT TRY_CONVERT(date,receipt_date) FROM stg.PurchaseOrders
    UNION ALL SELECT TRY_CONVERT(date,incident_date) FROM stg.QualityIncidents
    UNION ALL SELECT TRY_CONVERT(date,[date]) FROM stg.SupplyChainHistory
) x WHERE d IS NOT NULL;
;WITH dates AS
(
    SELECT @MinDate AS dt
    UNION ALL SELECT DATEADD(day,1,dt) FROM dates WHERE dt<@MaxDate
)
INSERT dw.DimDate(DateKey,FullDate,[Year],[Quarter],[Month],MonthName,[Day],DayName)
SELECT CONVERT(int,CONVERT(char(8),dt,112)),dt,YEAR(dt),DATEPART(quarter,dt),
       MONTH(dt),DATENAME(month,dt),DAY(dt),DATENAME(weekday,dt)
FROM dates OPTION(MAXRECURSION 0);
GO

/*==============================================================================
  5. FACT TABLES — grains are declared in table comments/documentation
==============================================================================*/
CREATE TABLE dw.FactPurchaseOrder
(
    PurchaseOrderKey BIGINT IDENTITY(1,1) PRIMARY KEY,
    po_id VARCHAR(100) NOT NULL UNIQUE,
    SupplierKey INT NOT NULL REFERENCES dw.DimSupplier(SupplierKey),
    SiteKey INT NOT NULL REFERENCES dw.DimSite(SiteKey),
    PartKey INT NOT NULL REFERENCES dw.DimPart(PartKey),
    OrderDateKey INT NOT NULL REFERENCES dw.DimDate(DateKey),
    PromisedDateKey INT NOT NULL REFERENCES dw.DimDate(DateKey),
    ReceiptDateKey INT NOT NULL REFERENCES dw.DimDate(DateKey),
    ordered_qty INT NOT NULL, received_qty INT NOT NULL,
    delay_days INT NOT NULL,
    is_on_time BIT NOT NULL, is_late BIT NOT NULL,
    is_fully_received BIT NOT NULL, is_otif BIT NOT NULL
);
INSERT dw.FactPurchaseOrder
(po_id,SupplierKey,SiteKey,PartKey,OrderDateKey,PromisedDateKey,ReceiptDateKey,
 ordered_qty,received_qty,delay_days,is_on_time,is_late,is_fully_received,is_otif)
SELECT LTRIM(RTRIM(po.po_id)),s.SupplierKey,si.SiteKey,p.PartKey,
       CONVERT(int,CONVERT(char(8),TRY_CONVERT(date,po.order_date),112)),
       CONVERT(int,CONVERT(char(8),TRY_CONVERT(date,po.promised_date),112)),
       CONVERT(int,CONVERT(char(8),TRY_CONVERT(date,po.receipt_date),112)),
       TRY_CONVERT(int,po.ordered_qty),TRY_CONVERT(int,po.received_qty),
       DATEDIFF(day,TRY_CONVERT(date,po.promised_date),TRY_CONVERT(date,po.receipt_date)),
       CASE WHEN TRY_CONVERT(date,po.receipt_date)<=TRY_CONVERT(date,po.promised_date) THEN 1 ELSE 0 END,
       CASE WHEN TRY_CONVERT(date,po.receipt_date)>TRY_CONVERT(date,po.promised_date) THEN 1 ELSE 0 END,
       CASE WHEN TRY_CONVERT(int,po.received_qty)>=TRY_CONVERT(int,po.ordered_qty) THEN 1 ELSE 0 END,
       CASE WHEN TRY_CONVERT(date,po.receipt_date)<=TRY_CONVERT(date,po.promised_date)
             AND TRY_CONVERT(int,po.received_qty)>=TRY_CONVERT(int,po.ordered_qty) THEN 1 ELSE 0 END
FROM stg.PurchaseOrders po
JOIN dw.DimSupplier s ON s.supplier_id=LTRIM(RTRIM(po.supplier_id))
JOIN dw.DimSite si ON si.site_id=LTRIM(RTRIM(po.site_id))
JOIN dw.DimPart p ON p.part_id=LTRIM(RTRIM(po.part_id));

CREATE TABLE dw.FactQualityIncident
(
    IncidentKey BIGINT IDENTITY(1,1) PRIMARY KEY,
    incident_id VARCHAR(100) NOT NULL UNIQUE,
    IncidentDateKey INT NOT NULL REFERENCES dw.DimDate(DateKey),
    PartKey INT NOT NULL REFERENCES dw.DimPart(PartKey),
    SupplierKey INT NOT NULL REFERENCES dw.DimSupplier(SupplierKey),
    SiteKey INT NOT NULL REFERENCES dw.DimSite(SiteKey),
    defect_severity VARCHAR(100) NULL,
    defect_type VARCHAR(200) NULL,
    scrap_qty INT NOT NULL,
    est_scrap_material_value_usd DECIMAL(18,2) NULL
);
INSERT dw.FactQualityIncident
(incident_id,IncidentDateKey,PartKey,SupplierKey,SiteKey,defect_severity,defect_type,scrap_qty,est_scrap_material_value_usd)
SELECT LTRIM(RTRIM(q.incident_id)),
       CONVERT(int,CONVERT(char(8),TRY_CONVERT(date,q.incident_date),112)),
       p.PartKey,s.SupplierKey,si.SiteKey,
       NULLIF(LTRIM(RTRIM(q.defect_severity)),''),NULLIF(LTRIM(RTRIM(q.defect_type)),''),
       TRY_CONVERT(int,q.scrap_qty),
       TRY_CONVERT(int,q.scrap_qty)*p.unit_cost_usd
FROM stg.QualityIncidents q
JOIN dw.DimPart p ON p.part_id=LTRIM(RTRIM(q.part_id))
JOIN dw.DimSupplier s ON s.supplier_id=LTRIM(RTRIM(q.supplier_id))
JOIN dw.DimSite si ON si.site_id=LTRIM(RTRIM(q.site_id));

CREATE TABLE dw.FactInventorySnapshot
(
    InventorySnapshotKey BIGINT IDENTITY(1,1) PRIMARY KEY,
    DateKey INT NOT NULL REFERENCES dw.DimDate(DateKey),
    SiteKey INT NOT NULL REFERENCES dw.DimSite(SiteKey),
    PartKey INT NOT NULL REFERENCES dw.DimPart(PartKey),
    planned_maintenance BIT NULL,
    consumption_qty INT NOT NULL, on_hand_qty INT NOT NULL,
    backorder_qty INT NOT NULL, blocked_qty INT NOT NULL,
    CONSTRAINT UQ_FactInventorySnapshot UNIQUE(DateKey,SiteKey,PartKey)
);
INSERT dw.FactInventorySnapshot
(DateKey,SiteKey,PartKey,planned_maintenance,consumption_qty,on_hand_qty,backorder_qty,blocked_qty)
SELECT CONVERT(int,CONVERT(char(8),TRY_CONVERT(date,h.[date]),112)),
       si.SiteKey,p.PartKey,
       CASE UPPER(LTRIM(RTRIM(h.planned_maintenance))) WHEN 'TRUE' THEN 1 WHEN 'FALSE' THEN 0 END,
       TRY_CONVERT(int,h.consumption_qty),TRY_CONVERT(int,h.on_hand_qty),
       TRY_CONVERT(int,h.backorder_qty),TRY_CONVERT(int,h.blocked_qty)
FROM stg.SupplyChainHistory h
JOIN dw.DimSite si ON si.site_id=LTRIM(RTRIM(h.site_id))
JOIN dw.DimPart p ON p.part_id=LTRIM(RTRIM(h.part_id));

CREATE TABLE dw.FactForecast
(
    ForecastKey BIGINT IDENTITY(1,1) PRIMARY KEY,
    DateKey INT NOT NULL REFERENCES dw.DimDate(DateKey),
    SiteKey INT NOT NULL REFERENCES dw.DimSite(SiteKey),
    PartKey INT NOT NULL REFERENCES dw.DimPart(PartKey),
    forecast_type VARCHAR(100) NOT NULL,
    forecast_qty INT NOT NULL,
    actual_consumption INT NOT NULL,
    forecast_uplift_pct DECIMAL(12,4) NULL,
    CONSTRAINT UQ_FactForecast UNIQUE(DateKey,SiteKey,PartKey,forecast_type)
);
INSERT dw.FactForecast(DateKey,SiteKey,PartKey,forecast_type,forecast_qty,actual_consumption,forecast_uplift_pct)
SELECT CONVERT(int,CONVERT(char(8),TRY_CONVERT(date,h.[date]),112)),
       si.SiteKey,p.PartKey,LTRIM(RTRIM(h.forecast_type)),
       TRY_CONVERT(int,h.forecast_qty),TRY_CONVERT(int,h.consumption_qty),
       TRY_CONVERT(decimal(12,4),h.forecast_uplift_pct)
FROM stg.SupplyChainHistory h
JOIN dw.DimSite si ON si.site_id=LTRIM(RTRIM(h.site_id))
JOIN dw.DimPart p ON p.part_id=LTRIM(RTRIM(h.part_id));
GO

/*==============================================================================
  6. REPORTING VIEWS — stable Power BI interface
==============================================================================*/
CREATE VIEW rpt.vw_SupplierDelivery AS
SELECT s.supplier_id,
       COUNT_BIG(*) AS Total_Orders,
       SUM(CONVERT(bigint,f.is_on_time)) AS On_Time_Orders,
       SUM(CONVERT(bigint,f.is_late)) AS Late_Orders,
       SUM(CONVERT(bigint,f.is_fully_received)) AS Fully_Received_Orders,
       SUM(CONVERT(bigint,f.is_otif)) AS OTIF_Orders,
       SUM(CONVERT(bigint,f.ordered_qty)) AS Total_Ordered_Qty,
       SUM(CONVERT(bigint,f.received_qty)) AS Total_Received_Qty,
       CAST(AVG(CASE WHEN f.delay_days>0 THEN CONVERT(decimal(12,4),f.delay_days) END) AS DECIMAL(12,2)) AS Average_Late_Days,
       CAST(100.0*SUM(CONVERT(decimal(18,4),f.is_on_time))/NULLIF(COUNT_BIG(*),0) AS DECIMAL(9,2)) AS On_Time_Rate_Pct,
       CAST(100.0*SUM(CONVERT(decimal(18,4),f.is_late))/NULLIF(COUNT_BIG(*),0) AS DECIMAL(9,2)) AS Late_Rate_Pct,
       CAST(100.0*SUM(CONVERT(decimal(18,4),f.is_fully_received))/NULLIF(COUNT_BIG(*),0) AS DECIMAL(9,2)) AS Order_Fulfillment_Rate_Pct,
       CAST(100.0*SUM(CONVERT(decimal(18,4),f.is_otif))/NULLIF(COUNT_BIG(*),0) AS DECIMAL(9,2)) AS OTIF_Rate_Pct,
       CAST(100.0*SUM(CONVERT(decimal(28,4),f.received_qty))/NULLIF(SUM(CONVERT(decimal(28,4),f.ordered_qty)),0) AS DECIMAL(12,2)) AS Quantity_Fulfillment_Rate_Pct
FROM dw.FactPurchaseOrder f JOIN dw.DimSupplier s ON s.SupplierKey=f.SupplierKey
GROUP BY s.supplier_id;
GO

CREATE VIEW rpt.vw_SupplierQuality AS
WITH po AS
(
 SELECT SupplierKey,COUNT_BIG(*) Total_Orders
 FROM dw.FactPurchaseOrder GROUP BY SupplierKey
),
q AS
(
 SELECT SupplierKey,COUNT_BIG(*) Total_Incidents,SUM(CONVERT(bigint,scrap_qty)) Total_Scrap_Qty,
        SUM(est_scrap_material_value_usd) Estimated_Scrap_Material_Value_USD,
        SUM(CASE WHEN defect_severity='Critical' THEN CONVERT(bigint,1) ELSE 0 END) Critical_Incidents,
        SUM(CASE WHEN defect_severity='Major' THEN CONVERT(bigint,1) ELSE 0 END) Major_Incidents,
        SUM(CASE WHEN defect_severity='Minor' THEN CONVERT(bigint,1) ELSE 0 END) Minor_Incidents,
        COUNT(DISTINCT PartKey) Affected_Parts,COUNT(DISTINCT SiteKey) Affected_Sites,
        MIN(IncidentDateKey) First_Incident_DateKey,MAX(IncidentDateKey) Last_Incident_DateKey
 FROM dw.FactQualityIncident GROUP BY SupplierKey
)
SELECT s.supplier_id,q.Total_Incidents,q.Total_Scrap_Qty,
       q.Estimated_Scrap_Material_Value_USD,q.Critical_Incidents,q.Major_Incidents,q.Minor_Incidents,
       q.Affected_Parts,q.Affected_Sites,
       d1.FullDate First_Incident_Date,d2.FullDate Last_Incident_Date,
       po.Total_Orders,
       CAST(100.0*q.Total_Incidents/NULLIF(po.Total_Orders,0) AS DECIMAL(12,2)) Incidents_Per_100_POs,
       CAST(100.0*q.Total_Scrap_Qty/NULLIF(po.Total_Orders,0) AS DECIMAL(12,2)) Scrap_Qty_Per_100_POs,
       CAST(q.Estimated_Scrap_Material_Value_USD/NULLIF(po.Total_Orders,0) AS DECIMAL(18,2)) Estimated_Scrap_Cost_Per_PO
FROM dw.DimSupplier s
JOIN q ON q.SupplierKey=s.SupplierKey
LEFT JOIN po ON po.SupplierKey=s.SupplierKey
LEFT JOIN dw.DimDate d1 ON d1.DateKey=q.First_Incident_DateKey
LEFT JOIN dw.DimDate d2 ON d2.DateKey=q.Last_Incident_DateKey;
GO

CREATE VIEW rpt.vw_SupplierInventoryExposure AS
WITH x AS
(
 SELECT p.PrimarySupplierKey SupplierKey,COUNT_BIG(*) Total_Records,
        SUM(CASE WHEN f.on_hand_qty=0 THEN CONVERT(bigint,1) ELSE 0 END) Zero_On_Hand_Records,
        SUM(CASE WHEN f.backorder_qty>0 THEN CONVERT(bigint,1) ELSE 0 END) Backorder_Records,
        SUM(CASE WHEN f.blocked_qty>0 THEN CONVERT(bigint,1) ELSE 0 END) Blocked_Stock_Records,
        SUM(CONVERT(decimal(28,4),f.on_hand_qty)) Total_On_Hand_Qty,
        SUM(CONVERT(decimal(28,4),f.backorder_qty)) Total_Backorder_Qty,
        SUM(CONVERT(decimal(28,4),f.blocked_qty)) Total_Blocked_Qty
 FROM dw.FactInventorySnapshot f JOIN dw.DimPart p ON p.PartKey=f.PartKey
 WHERE p.PrimarySupplierKey IS NOT NULL
 GROUP BY p.PrimarySupplierKey
)
SELECT s.supplier_id,x.Total_Records,x.Zero_On_Hand_Records,x.Backorder_Records,x.Blocked_Stock_Records,
       x.Total_On_Hand_Qty,x.Total_Backorder_Qty,x.Total_Blocked_Qty,
       CAST(100.0*x.Zero_On_Hand_Records/NULLIF(x.Total_Records,0) AS DECIMAL(12,2)) Zero_On_Hand_Rate_Pct,
       CAST(100.0*x.Backorder_Records/NULLIF(x.Total_Records,0) AS DECIMAL(12,2)) Backorder_Record_Rate_Pct,
       CAST(100.0*x.Blocked_Stock_Records/NULLIF(x.Total_Records,0) AS DECIMAL(12,2)) Blocked_Stock_Record_Rate_Pct,
       CAST(100.0*x.Total_Blocked_Qty/NULLIF(x.Total_On_Hand_Qty,0) AS DECIMAL(12,2)) Blocked_Quantity_Rate_Pct
FROM x JOIN dw.DimSupplier s ON s.SupplierKey=x.SupplierKey;
GO

CREATE VIEW rpt.vw_PartInventoryRisk AS
SELECT p.part_id,p.part_family,p.criticality_class,p.supplier_risk_class,
       s.supplier_id Primary_Supplier,
       COUNT_BIG(*) Snapshot_Records,
       SUM(CONVERT(bigint,f.on_hand_qty)) Total_On_Hand_Qty,
       SUM(CONVERT(bigint,f.backorder_qty)) Total_Backorder_Qty,
       SUM(CONVERT(bigint,f.blocked_qty)) Total_Blocked_Qty,
       CAST(100.0*SUM(CONVERT(decimal(28,4),f.blocked_qty))/NULLIF(SUM(CONVERT(decimal(28,4),f.on_hand_qty)),0) AS DECIMAL(12,2)) Blocked_Quantity_Rate_Pct,
       SUM(CASE WHEN f.on_hand_qty=0 THEN CONVERT(bigint,1) ELSE 0 END) Zero_On_Hand_Records
FROM dw.FactInventorySnapshot f
JOIN dw.DimPart p ON p.PartKey=f.PartKey
LEFT JOIN dw.DimSupplier s ON s.SupplierKey=p.PrimarySupplierKey
GROUP BY p.part_id,p.part_family,p.criticality_class,p.supplier_risk_class,s.supplier_id;
GO

CREATE VIEW rpt.vw_ForecastTypeSummary AS
SELECT forecast_type,COUNT_BIG(*) Forecast_Records,
       SUM(CONVERT(bigint,forecast_qty)) Total_Forecast_Qty,
       SUM(CONVERT(bigint,actual_consumption)) Total_Actual_Consumption,
       SUM(ABS(CONVERT(bigint,actual_consumption)-CONVERT(bigint,forecast_qty))) Sum_Absolute_Error,
       CAST(100.0*SUM(ABS(CONVERT(decimal(28,4),actual_consumption)-CONVERT(decimal(28,4),forecast_qty)))
         /NULLIF(SUM(ABS(CONVERT(decimal(28,4),actual_consumption))),0) AS DECIMAL(12,2)) WAPE_Pct
FROM dw.FactForecast GROUP BY forecast_type;
GO

CREATE VIEW rpt.vw_SupplierScorecard AS
SELECT d.supplier_id,d.Total_Orders,d.On_Time_Orders,d.Late_Orders,d.Fully_Received_Orders,
       d.OTIF_Orders,d.Total_Ordered_Qty,d.Total_Received_Qty,d.Average_Late_Days,
       d.On_Time_Rate_Pct,d.Late_Rate_Pct,d.Order_Fulfillment_Rate_Pct,d.OTIF_Rate_Pct,
       d.Quantity_Fulfillment_Rate_Pct,
       q.Total_Incidents,q.Total_Scrap_Qty,q.Estimated_Scrap_Material_Value_USD,
       q.Critical_Incidents,q.Major_Incidents,q.Minor_Incidents,
       q.Incidents_Per_100_POs,q.Scrap_Qty_Per_100_POs,q.Estimated_Scrap_Cost_Per_PO,
       i.Total_Records Inventory_Records,i.Total_On_Hand_Qty,i.Total_Backorder_Qty,i.Total_Blocked_Qty,
       i.Zero_On_Hand_Rate_Pct,i.Backorder_Record_Rate_Pct,i.Blocked_Stock_Record_Rate_Pct,
       i.Blocked_Quantity_Rate_Pct
FROM rpt.vw_SupplierDelivery d
LEFT JOIN rpt.vw_SupplierQuality q ON q.supplier_id=d.supplier_id
LEFT JOIN rpt.vw_SupplierInventoryExposure i ON i.supplier_id=d.supplier_id;
GO

/*==============================================================================
  7. QA / RECONCILIATION OUTPUTS
==============================================================================*/
-- Row counts at declared grains
SELECT 'stg.PartsMaster' ObjectName,COUNT_BIG(*) ActualRows,300 ExpectedRows FROM stg.PartsMaster
UNION ALL SELECT 'stg.PurchaseOrders',COUNT_BIG(*),29666 FROM stg.PurchaseOrders
UNION ALL SELECT 'stg.QualityIncidents',COUNT_BIG(*),368 FROM stg.QualityIncidents
UNION ALL SELECT 'stg.SupplyChainHistory',COUNT_BIG(*),280800 FROM stg.SupplyChainHistory
UNION ALL SELECT 'dw.DimSupplier',COUNT_BIG(*),40 FROM dw.DimSupplier
UNION ALL SELECT 'dw.DimSite',COUNT_BIG(*),6 FROM dw.DimSite
UNION ALL SELECT 'dw.DimPart',COUNT_BIG(*),300 FROM dw.DimPart
UNION ALL SELECT 'dw.FactPurchaseOrder',COUNT_BIG(*),29666 FROM dw.FactPurchaseOrder
UNION ALL SELECT 'dw.FactQualityIncident',COUNT_BIG(*),368 FROM dw.FactQualityIncident
UNION ALL SELECT 'dw.FactInventorySnapshot',COUNT_BIG(*),280800 FROM dw.FactInventorySnapshot
UNION ALL SELECT 'dw.FactForecast',COUNT_BIG(*),280800 FROM dw.FactForecast;
GO

-- Delivery reconciliation
SELECT COUNT_BIG(*) Total_Orders,
       SUM(CONVERT(bigint,is_on_time)) On_Time_Orders,
       SUM(CONVERT(bigint,is_late)) Late_Orders,
       SUM(CONVERT(bigint,is_fully_received)) Fully_Received_Orders,
       SUM(CONVERT(bigint,is_otif)) OTIF_Orders,
       SUM(CONVERT(bigint,ordered_qty)) Total_Ordered_Qty,
       SUM(CONVERT(bigint,received_qty)) Total_Received_Qty,
       CAST(AVG(CASE WHEN delay_days>0 THEN CONVERT(decimal(12,4),delay_days) END) AS decimal(12,2)) Average_Late_Days
FROM dw.FactPurchaseOrder;
GO

-- Quality and USD valuation reconciliation
SELECT COUNT_BIG(*) Total_Incidents,SUM(CONVERT(bigint,scrap_qty)) Total_Scrap_Qty,
       SUM(est_scrap_material_value_usd) Estimated_Scrap_Material_Value_USD
FROM dw.FactQualityIncident;
GO

-- Forecast type coverage and warning: do not claim paired model comparison.
SELECT forecast_type,COUNT_BIG(*) Forecast_Records,
       MIN(d.FullDate) Min_Date,MAX(d.FullDate) Max_Date
FROM dw.FactForecast f JOIN dw.DimDate d ON d.DateKey=f.DateKey
GROUP BY forecast_type;
GO
WITH b AS (SELECT DateKey,SiteKey,PartKey FROM dw.FactForecast WHERE forecast_type='Baseline'),
     a AS (SELECT DateKey,SiteKey,PartKey FROM dw.FactForecast WHERE forecast_type='Adjusted')
SELECT COUNT_BIG(*) Exact_Shared_Date_Site_Part_Keys
FROM b INNER JOIN a ON a.DateKey=b.DateKey AND a.SiteKey=b.SiteKey AND a.PartKey=b.PartKey;
GO

-- Referential integrity should return zero orphan rows.
SELECT 'PO Part orphan' CheckName,COUNT_BIG(*) IssueCount
FROM dw.FactPurchaseOrder f LEFT JOIN dw.DimPart d ON d.PartKey=f.PartKey WHERE d.PartKey IS NULL
UNION ALL SELECT 'Quality Supplier orphan',COUNT_BIG(*)
FROM dw.FactQualityIncident f LEFT JOIN dw.DimSupplier d ON d.SupplierKey=f.SupplierKey WHERE d.SupplierKey IS NULL
UNION ALL SELECT 'Inventory Part orphan',COUNT_BIG(*)
FROM dw.FactInventorySnapshot f LEFT JOIN dw.DimPart d ON d.PartKey=f.PartKey WHERE d.PartKey IS NULL;
GO

-- Power BI contract: use the read-only dw star schema for interactive filtering.
-- Use rpt views for reconciliation and tabular QA, not as a substitute for fact-grain tables.
SELECT TABLE_SCHEMA,TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA='dw' AND TABLE_TYPE='BASE TABLE'
ORDER BY TABLE_NAME;
GO

/* Review queries: expected to run after all validation checks return zero errors. */
USE SupplierPerformanceDW;
GO

SELECT TOP 20 *
FROM rpt.vw_SupplierScorecard
ORDER BY supplier_id;

SELECT
    COUNT(*) AS Supplier_Count
FROM rpt.vw_SupplierScorecard;


SELECT TOP 5 * FROM rpt.vw_SupplierDelivery;
SELECT TOP 5 * FROM rpt.vw_SupplierQuality;
SELECT TOP 5 * FROM rpt.vw_SupplierInventoryExposure;
SELECT TOP 5 * FROM rpt.vw_PartInventoryRisk;
SELECT TOP 5 * FROM rpt.vw_ForecastTypeSummary;
SELECT TOP 5 * FROM rpt.vw_SupplierScorecard;





USE SupplierPerformanceDW;
GO

SELECT
    fk.name AS RelationshipName,

    OBJECT_SCHEMA_NAME(fk.parent_object_id)
        + '.' +
    OBJECT_NAME(fk.parent_object_id) AS FromTable,

    pc.name AS FromColumn,

    OBJECT_SCHEMA_NAME(fk.referenced_object_id)
        + '.' +
    OBJECT_NAME(fk.referenced_object_id) AS ToTable,

    rc.name AS ToColumn

FROM sys.foreign_keys fk

INNER JOIN sys.foreign_key_columns fkc
    ON fk.object_id = fkc.constraint_object_id

INNER JOIN sys.columns pc
    ON pc.object_id = fkc.parent_object_id
    AND pc.column_id = fkc.parent_column_id

INNER JOIN sys.columns rc
    ON rc.object_id = fkc.referenced_object_id
    AND rc.column_id = fkc.referenced_column_id

ORDER BY FromTable, RelationshipName;



SELECT
    COUNT_BIG(*) AS Total_Records,
    SUM(on_hand_qty) AS Total_On_Hand_Qty,
    SUM(backorder_qty) AS Total_Backorder_Qty,
    SUM(blocked_qty) AS Total_Blocked_Qty,

    SUM(CASE WHEN on_hand_qty = 0
        THEN 1 ELSE 0 END) AS Zero_On_Hand_Records,

    SUM(CASE WHEN backorder_qty > 0
        THEN 1 ELSE 0 END) AS Backorder_Records,

    CAST(
        100.0 * SUM(blocked_qty) /
        NULLIF(SUM(on_hand_qty), 0)
        AS DECIMAL(10,4)
    ) AS Blocked_Quantity_Rate_Pct

FROM dw.FactInventorySnapshot;
