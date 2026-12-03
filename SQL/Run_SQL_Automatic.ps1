<#
Run from the SQL folder of a downloaded repository:
  powershell -ExecutionPolicy Bypass -File .\Run_SQL_Automatic.ps1 -ServerInstance "localhost\SQLEXPRESS"

The SQL Server instance MUST run on this Windows machine. Uses Windows
authentication. This launcher refuses to overwrite an existing database.
The database must not exist. It does not delete or alter the source SQL file.
To check repository files without connecting to SQL Server:
  powershell -ExecutionPolicy Bypass -File .\Run_SQL_Automatic.ps1 -PrepareOnly
#>
[CmdletBinding()]
param(
    [string] $ServerInstance,
    [switch] $PrepareOnly
)

$ErrorActionPreference = 'Stop'
$sqlFolder = $PSScriptRoot
$projectFolder = Split-Path -Parent $sqlFolder
$dataFolder = Join-Path $projectFolder 'Python\processed_data\cleaned_source_data'
$buildFile = Join-Path $sqlFolder '01_Scripts\SupplierPerformanceDW_FINAL_BUILD.sql'
$validationFile = Join-Path $sqlFolder '05_Validation\Run_Post_Deployment_Validation.sql'
$requiredFiles = [ordered]@{
    PartsPath = 'parts_master_cleaned.csv'
    POPath = 'purchase_orders_cleaned.csv'
    QualityPath = 'quality_incidents_cleaned.csv'
    HistoryPath = 'supply_chain_history_cleaned.csv'
}

foreach ($file in @($buildFile, $validationFile)) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
        throw "Missing required SQL file: $file"
    }
}
$sourceSql = [System.IO.File]::ReadAllText($buildFile)
$preparedSql = $sourceSql
$dropPattern = "(?is)IF\s+DB_ID\(N'SupplierPerformanceDW'\)\s+IS\s+NOT\s+NULL\s+BEGIN\s+ALTER\s+DATABASE\s+SupplierPerformanceDW\s+SET\s+SINGLE_USER\s+WITH\s+ROLLBACK\s+IMMEDIATE\s*;\s*DROP\s+DATABASE\s+SupplierPerformanceDW\s*;\s*END\s*;"
$dropMatches = [regex]::Matches($preparedSql, $dropPattern)
if ($dropMatches.Count -ne 1) {
    throw "The expected rebuild block was not found exactly once; refusing to run. No database changes made."
}
$safeBlock = "IF DB_ID(N'SupplierPerformanceDW') IS NOT NULL THROW 51020, 'SupplierPerformanceDW already exists; automatic build refuses to overwrite it.', 1;"
$preparedSql = [regex]::Replace($preparedSql, $dropPattern, $safeBlock)
foreach ($item in $requiredFiles.GetEnumerator()) {
    $path = Join-Path $dataFolder $item.Value
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        throw "Missing cleaned CSV: $path"
    }
    $fullPath = (Resolve-Path -LiteralPath $path).ProviderPath
    $escapedPath = $fullPath.Replace("'", "''")
    $pattern = '(?im)^(\s*DECLARE\s+@' + [regex]::Escape($item.Key) + '\s+NVARCHAR\s*\(\s*4000\s*\)\s*=\s*)N''(?:''''|[^''])*''(\s*;)'
    $matchesFound = [regex]::Matches($preparedSql, $pattern)
    if ($matchesFound.Count -ne 1) {
        throw "Expected exactly one declaration for @$($item.Key); found $($matchesFound.Count). No database changes made."
    }
    $replacement = [System.Text.RegularExpressions.MatchEvaluator]{
        param($match)
        return $match.Groups[1].Value + "N'" + $escapedPath + "'" + $match.Groups[2].Value
    }.GetNewClosure()
    $preparedSql = [regex]::Replace($preparedSql, $pattern, $replacement)
}
Write-Host 'PASS: four cleaned files and SQL scripts found; path declarations prepared.'
if ($PrepareOnly) {
    Write-Host 'PrepareOnly: no SQL Server connection and no database changes.'
    exit 0
}

if ([string]::IsNullOrWhiteSpace($ServerInstance)) {
    throw 'Specify a local SQL Server instance with -ServerInstance, for example localhost\SQLEXPRESS.'
}
$sqlcmd = Get-Command sqlcmd.exe -ErrorAction SilentlyContinue
if ($null -eq $sqlcmd) { throw 'sqlcmd.exe is required and was not found on PATH.' }

# A client-side path is not necessarily meaningful on a remote SQL Server host.
$checkQuery = "SET NOCOUNT ON; SELECT CAST(SERVERPROPERTY('MachineName') AS nvarchar(128)) + '|' + CASE WHEN DB_ID(N'SupplierPerformanceDW') IS NULL THEN 'ABSENT' ELSE 'EXISTS' END;"
$checkOutput = & $sqlcmd.Source -S $ServerInstance -E -b -h -1 -W -Q $checkQuery 2>&1
if ($LASTEXITCODE -ne 0) { throw "SQL Server preflight failed: $($checkOutput -join ' ')" }
$checkLines = @($checkOutput | ForEach-Object { $_.ToString().Trim() } | Where-Object { $_ -match '^[^|]+\|(ABSENT|EXISTS)$' })
if ($checkLines.Count -ne 1) { throw "Could not interpret SQL Server preflight: $($checkOutput -join ' ')" }
$serverMachine, $dbState = $checkLines[0] -split '\|', 2
if ($serverMachine -ine $env:COMPUTERNAME) {
    throw "SQL Server machine '$serverMachine' is not this computer '$env:COMPUTERNAME'. This launcher supports local SQL Server only."
}
if ($dbState -ne 'ABSENT') {
    throw 'SupplierPerformanceDW already exists. No build was run; use a separate disposable instance or arrange a backup and a separate approved rebuild.'
}

Write-Host "Target instance: $ServerInstance on $serverMachine"
Write-Host 'The build will create SupplierPerformanceDW. SQL Server service needs read access to the cleaned CSVs.'
Write-Host 'Preflight does not prove SQL Server service access; a permission failure can leave a partial database.'
$confirmation = Read-Host 'Type CREATE to continue'
if ($confirmation -cne 'CREATE') { throw 'Cancelled. No build was run.' }

$tempSql = Join-Path ([System.IO.Path]::GetTempPath()) ('SupplierPerformance_' + [guid]::NewGuid().ToString('N') + '.sql')
try {
    [System.IO.File]::WriteAllText($tempSql, $preparedSql, (New-Object System.Text.UTF8Encoding $false))
    & $sqlcmd.Source -S $ServerInstance -E -b -r 1 -f 65001 -i $tempSql
    if ($LASTEXITCODE -ne 0) { throw "Build failed with exit code $LASTEXITCODE. Review output; a partial database may exist." }
    & $sqlcmd.Source -S $ServerInstance -E -b -r 1 -f 65001 -i $validationFile
    if ($LASTEXITCODE -ne 0) { throw "Post-deployment validation failed with exit code $LASTEXITCODE." }
    Write-Host 'Build and post-deployment validation completed. Reconcile report measures with Python.'
}
finally {
    if (Test-Path -LiteralPath $tempSql -PathType Leaf) { Remove-Item -LiteralPath $tempSql -Force }
}
