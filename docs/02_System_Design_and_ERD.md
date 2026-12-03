# System design and SQL ERD

The implemented pipeline is CSV extracts → Python cleaning and analytical reference → SQL Server staging, dimensional facts and audit → Power BI semantic model and report. Reporting views support reconciliation. Power BI can consume the `dw` model, while its actual relationships and refresh configuration should be checked in the delivered PBIX.

## Warehouse entity relationship diagram

This diagram covers all eight tables in the `dw` schema and all 17 declared foreign-key links. Each parent dimension row can relate to many fact rows. A part's primary supplier is optional. The three PO date links have distinct roles.

```mermaid
erDiagram
    DimSupplier o|--o{ DimPart : "PrimarySupplierKey (optional)"
    DimSupplier ||--o{ FactPurchaseOrder : SupplierKey
    DimSite ||--o{ FactPurchaseOrder : SiteKey
    DimPart ||--o{ FactPurchaseOrder : PartKey
    DimDate ||--o{ FactPurchaseOrder : OrderDateKey
    DimDate ||--o{ FactPurchaseOrder : PromisedDateKey
    DimDate ||--o{ FactPurchaseOrder : ReceiptDateKey
    DimSupplier ||--o{ FactQualityIncident : SupplierKey
    DimSite ||--o{ FactQualityIncident : SiteKey
    DimPart ||--o{ FactQualityIncident : PartKey
    DimDate ||--o{ FactQualityIncident : IncidentDateKey
    DimSite ||--o{ FactInventorySnapshot : SiteKey
    DimPart ||--o{ FactInventorySnapshot : PartKey
    DimDate ||--o{ FactInventorySnapshot : DateKey
    DimSite ||--o{ FactForecast : SiteKey
    DimPart ||--o{ FactForecast : PartKey
    DimDate ||--o{ FactForecast : DateKey
    DimSupplier {
      int SupplierKey PK
      varchar supplier_id UK
    }
    DimSite {
      int SiteKey PK
      varchar site_id UK
    }
    DimPart {
      int PartKey PK
      varchar part_id UK
      int PrimarySupplierKey FK
    }
    DimDate {
      int DateKey PK
      date FullDate UK
    }
    FactPurchaseOrder {
      bigint PurchaseOrderKey PK
      varchar po_id UK
      int SupplierKey FK
      int SiteKey FK
      int PartKey FK
      int OrderDateKey FK
      int PromisedDateKey FK
      int ReceiptDateKey FK
    }
    FactQualityIncident {
      bigint IncidentKey PK
      varchar incident_id UK
      int IncidentDateKey FK
      int PartKey FK
      int SupplierKey FK
      int SiteKey FK
    }
    FactInventorySnapshot {
      bigint InventorySnapshotKey PK
      int DateKey FK
      int SiteKey FK
      int PartKey FK
    }
    FactForecast {
      bigint ForecastKey PK
      int DateKey FK
      int SiteKey FK
      int PartKey FK
      varchar forecast_type
    }
```

The actual script declares **17 foreign keys**: 1 on DimPart, 6 on purchase orders, 4 on quality incidents, 3 on inventory, and 3 on forecasts. Unique business constraints: `po_id`, `incident_id`, inventory `(DateKey, SiteKey, PartKey)`, forecast `(DateKey, SiteKey, PartKey, forecast_type)`.

The `stg` schema has four landing tables and `audit` has LoadAudit and DataQualityIssue; these have no declared FKs in the build. The six `rpt` objects are views, not entity tables. For a whole-system architecture include these layers alongside the warehouse ERD; do not invent relationships between them.

## Data flow and behavior

Source CSVs → Python standardization and tests → cleaned CSVs → SQL bulk load → audit checks → dimensions/facts → reporting and dashboard. Failure in load counts or source quality stops subsequent build batches as designed; confirm results in the target environment.

## Scope notes

No API, cloud hosting, authentication system or deployment pipeline is evidenced by these project files. Formal use-case, sequence, activity and UI mockup diagrams may be needed if the instructor requires every generic diagram in the DEPI guide. Those artifacts should be based on the actual project rather than an invented application.
