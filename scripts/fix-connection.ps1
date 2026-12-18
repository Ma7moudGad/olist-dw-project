param([string]$Server = "")

$gitRoot = git rev-parse --show-toplevel 2>$null
$baseDir = if ($gitRoot) { $gitRoot.Trim().Replace('/','\').TrimEnd('\') } else { (Get-Location).Path.TrimEnd('\') }

$targetPath = Join-Path $baseDir "ssis\OlistDW_ETL\cmgr_OlistDW_OLEDB.conmgr"
if (Test-Path -LiteralPath $targetPath) {
    $conmgr = Get-Item -LiteralPath $targetPath
} else {
    $conmgr = Get-ChildItem -Path $baseDir -Recurse -Filter "*.conmgr" |
        Where-Object {
            $_.FullName -notmatch '\\(obj|bin)\\' -and
            ((Get-Content -LiteralPath $_.FullName -Raw) -match "913FDABC-F0DB-46FE-99B0-EA2F39A931F5")
        } |
        Select-Object -First 1
}

if (-not $conmgr) {
    Write-Host "ERROR: cmgr_OlistDW_OLEDB.conmgr not found under: $baseDir" -ForegroundColor Red
    exit 1
}

if (-not $Server) {
    $svc = Get-Service | Where-Object { $_.Status -eq 'Running' -and ($_.Name -like 'MSSQL$*' -or $_.Name -eq 'MSSQLSERVER') } | Select-Object -First 1
    if ($svc) {
        $Server = if ($svc.Name -eq 'MSSQLSERVER') { "." } else { ".\" + $svc.Name.Substring(6) }
    } elseif (Get-Command sqllocaldb -ErrorAction SilentlyContinue) {
        sqllocaldb start MSSQLLocalDB | Out-Null
        $info = sqllocaldb info MSSQLLocalDB
        $match = $info | Select-String 'Instance pipe name:\s*(.+)' | Select-Object -First 1
        $Server = if ($match) { $match.Matches[0].Groups[1].Value.Trim() } else { "(localdb)\MSSQLLocalDB" }
    } else {
        $Server = Read-Host "Enter SQL Server name (e.g. .\SQLEXPRESS)"
    }
}

$provider = if (Test-Path "Registry::HKEY_CLASSES_ROOT\MSOLEDBSQL.1") { "MSOLEDBSQL.1" }
            elseif (Test-Path "Registry::HKEY_CLASSES_ROOT\MSOLEDBSQL19.1") { "MSOLEDBSQL19.1" }
            elseif (Test-Path "Registry::HKEY_CLASSES_ROOT\SQLNCLI11.1") { "SQLNCLI11.1" }
            else { "SQLOLEDB.1" }

$extra = if ($provider -eq "MSOLEDBSQL19.1") { "Use Encryption for Data=Optional;Trust Server Certificate=True;" } else { "" }
$connStr = "Data Source=$Server;Initial Catalog=OlistDW;Provider=$provider;Integrated Security=SSPI;Auto Translate=False;$extra"

$xml = [xml](Get-Content -LiteralPath $conmgr.FullName -Raw -Encoding UTF8)
$ns = New-Object System.Xml.XmlNamespaceManager($xml.NameTable)
$ns.AddNamespace("DTS", "www.microsoft.com/SqlServer/Dts")
$inner = $xml.SelectSingleNode("//DTS:ObjectData/DTS:ConnectionManager", $ns)
$attr = $inner.Attributes["DTS:ConnectionString"]
if (-not $attr) { $attr = $inner.Attributes["ConnectionString", "www.microsoft.com/SqlServer/Dts"] }
if (-not $attr) {
    Write-Host "ERROR: DTS:ConnectionString attribute not found in $($conmgr.FullName)" -ForegroundColor Red
    exit 1
}
$attr.Value = $connStr
$xml.Save($conmgr.FullName)

$objPath = Join-Path (Split-Path $conmgr.FullName -Parent) ("obj\Development\" + $conmgr.Name)
if (Test-Path -LiteralPath $objPath) {
    $xml.Save($objPath)
}

if ($gitRoot) {
    $rel = $conmgr.FullName.Substring($baseDir.Length + 1).Replace('\','/')
    git -C $baseDir update-index --skip-worktree -- $rel
}

Write-Host "Done. Updated: $($conmgr.FullName)" -ForegroundColor Green
Write-Host "Connected to: $Server | Provider: $provider" -ForegroundColor Green
Write-Host "Now open the .sln / .slnx file in Visual Studio and run." -ForegroundColor Cyan
