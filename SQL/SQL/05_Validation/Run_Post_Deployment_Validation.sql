/* Run after SupplierPerformanceDW_FINAL_BUILD.sql. Any non-zero issue count requires investigation. */
USE SupplierPerformanceDW;
GO

SELECT SourceTable, LoadedRows, ExpectedRows, LoadStatus
FROM audit.LoadAudit
ORDER BY AuditID;

SELECT SourceName, IssueType, IssueCount, Severity
FROM audit.DataQualityIssue
WHERE IssueCount > 0
ORDER BY CASE Severity WHEN 'ERROR' THEN 1 WHEN 'WARNING' THEN 2 ELSE 3 END, SourceName, IssueType;

IF EXISTS (SELECT 1 FROM audit.LoadAudit WHERE LoadStatus <> 'PASS')
    THROW 51010, 'Post-deployment validation failed: unexpected source row count.', 1;

IF EXISTS (SELECT 1 FROM audit.DataQualityIssue WHERE Severity = 'ERROR' AND IssueCount > 0)
    THROW 51011, 'Post-deployment validation failed: source data-quality error.', 1;

IF EXISTS
(
    SELECT 1
    FROM dw.FactPurchaseOrder f LEFT JOIN dw.DimPart p ON p.PartKey=f.PartKey
    WHERE p.PartKey IS NULL
)
    THROW 51012, 'Post-deployment validation failed: orphaned purchase-order part.', 1;

IF EXISTS
(
    SELECT 1
    FROM dw.FactQualityIncident f LEFT JOIN dw.DimSupplier s ON s.SupplierKey=f.SupplierKey
    WHERE s.SupplierKey IS NULL
)
    THROW 51013, 'Post-deployment validation failed: orphaned quality supplier.', 1;

SELECT 'PASS: SQL warehouse validation completed.' AS ValidationResult;
