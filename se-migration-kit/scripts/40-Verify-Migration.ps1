<#
.SYNOPSIS
  Compares the new Subscription Edition farm with the 2016 inventory (inventory.json from 01-Inventory-2016.ps1). Read-only.
.DESCRIPTION
  Checks: every site collection from 2016 exists; subsite counts match; storage is within a tolerance; content databases do not need upgrade;
  farm solutions installed on the new farm; web application list. It does NOT replace user testing, a search crawl check or permission spot checks.
.EXAMPLE
  .\40-Verify-Migration.ps1 -InventoryPath C:\SEKit\inventory\inventory.json -TolerancePercent 10
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$InventoryPath,
    [int]$TolerancePercent = 10,
    [string]$OutputPath = (Join-Path (Split-Path -Parent $PSScriptRoot) 'reports')
)
. "$PSScriptRoot\Common.ps1"
$log = Start-KitLog -Name 'verify-migration'
try {
    Add-SharePointSnapin
    New-Item -ItemType Directory -Force -Path $OutputPath | Out-Null
    if (-not (Test-Path -LiteralPath $InventoryPath)) { throw "Inventory file not found: $InventoryPath" }
    $inv = Get-Content -Raw -LiteralPath $InventoryPath | ConvertFrom-Json
    $problems = New-Object System.Collections.Generic.List[object]
    function Add-Problem([string]$Area, [string]$Item, [string]$Detail) { $problems.Add([pscustomobject]@{ Area = $Area; Item = $Item; Detail = $Detail }); Write-Fail "$Area  $Item  $Detail" }

    Write-Step 'Content databases'
    foreach ($db in Get-SPContentDatabase) {
        if ($db.NeedsUpgradeIncludeChildren) { Add-Problem 'Database' $db.Name 'still needs upgrade' }
        if ($db.IsReadOnly) { Add-Problem 'Database' $db.Name 'is read-only' }
    }

    Write-Step 'Site collections'
    $now = @{}
    foreach ($s in Get-SPSite -Limit All) {
        try { $now[$s.Url.TrimEnd('/').ToLowerInvariant()] = [pscustomobject]@{ Webs = $s.AllWebs.Count; StorageMB = [math]::Round($s.Usage.Storage / 1MB, 1) } } finally { $s.Dispose() }
    }
    $checked = 0
    foreach ($old in @($inv.SiteCollections)) {
        $key = ([string]$old.Url).TrimEnd('/').ToLowerInvariant()
        if (-not $now.ContainsKey($key)) { Add-Problem 'Site' $old.Url 'missing on the new farm'; continue }
        $checked++
        $n = $now[$key]
        if ([int]$n.Webs -ne [int]$old.Webs) { Add-Problem 'Site' $old.Url "subsites: 2016 had $($old.Webs), now $($n.Webs)" }
        $o = [double]$old.StorageMB
        if ($o -gt 20) { $diff = [math]::Abs($n.StorageMB - $o) / $o * 100; if ($diff -gt $TolerancePercent) { Add-Problem 'Site' $old.Url ("storage: 2016 {0} MB, now {1} MB ({2:N0}% different)" -f $o, $n.StorageMB, $diff) } }
    }
    $extra = @($now.Keys | Where-Object { $oldUrls = @($inv.SiteCollections | ForEach-Object { ([string]$_.Url).TrimEnd('/').ToLowerInvariant() }); $oldUrls -notcontains $_ })
    foreach ($e in $extra) { Write-Warn "New farm has a site collection that was not in the 2016 inventory: $e" }
    Write-Ok "$checked of $(@($inv.SiteCollections).Count) site collection(s) found and compared."

    Write-Step 'Farm solutions'
    $installed = @(Get-SPSolution | ForEach-Object { $_.Name })
    foreach ($s in @($inv.Solutions)) { if ($installed -notcontains $s.Name) { Add-Problem 'Solution' $s.Name 'was on the 2016 farm and is not installed on the new farm' } }

    Write-Step 'Web applications'
    $wa = @(Get-SPWebApplication | ForEach-Object { $_.Url.TrimEnd('/').ToLowerInvariant() })
    foreach ($w in @($inv.WebApplications | Where-Object { -not $_.IsAdministrationWebApplication })) { if ($wa -notcontains ([string]$w.Url).TrimEnd('/').ToLowerInvariant()) { Add-Problem 'WebApplication' $w.Url 'missing on the new farm' } }

    Write-Step 'Service applications'
    Get-SPServiceApplication | ForEach-Object { Write-Host ("  {0,-45} {1}" -f $_.DisplayName, $_.Status) }

    $file = Join-Path $OutputPath 'verify-problems.csv'
    $problems | Export-Csv -NoTypeInformation -Path $file
    if ($problems.Count) { Write-Fail "$($problems.Count) problem(s). See $file" } else { Write-Ok 'No differences found in the checks above.' }
    Write-Warn 'Still to check by people: sign-in, permissions on key sites, documents and versions, workflows, forms, alerts, search results after a full crawl, My Sites and profiles.'
}
catch { Write-Fail $_.Exception.Message; throw }
finally { Stop-KitLog }
