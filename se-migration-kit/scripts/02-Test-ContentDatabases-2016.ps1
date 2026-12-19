<#
.SYNOPSIS
  Runs Test-SPContentDatabase against every content database on the SharePoint 2016 farm, so problems are fixed BEFORE the upgrade.
.DESCRIPTION
  Read-only. Writes testdb-results.csv with every error and warning. Missing features, missing solutions, orphaned sites and
  missing assemblies are the usual causes of a failed or noisy upgrade. Fix the Errors; read the Warnings.
.EXAMPLE
  .\02-Test-ContentDatabases-2016.ps1 -OutputPath C:\SEKit\inventory
#>
[CmdletBinding()]
param(
    [string]$OutputPath = (Join-Path (Split-Path -Parent $PSScriptRoot) 'inventory'),
    [string]$DatabaseName
)
. "$PSScriptRoot\Common.ps1"
$log = Start-KitLog -Name 'test-contentdb-2016'
try {
    Add-SharePointSnapin
    New-Item -ItemType Directory -Force -Path $OutputPath | Out-Null
    $rows = New-Object System.Collections.Generic.List[object]
    $targets = @(Get-SPContentDatabase)
    if ($DatabaseName) { $targets = @($targets | Where-Object { $_.Name -eq $DatabaseName }) }
    foreach ($db in $targets) {
        Write-Step "Testing $($db.Name) ($($db.WebApplication.Url))"
        $result = @(Test-SPContentDatabase -Name $db.Name -WebApplication $db.WebApplication.Url -ServerInstance $db.NormalizedDataSource)
        $errors = @($result | Where-Object { [string]$_.Category -eq 'Error' }).Count
        $warnings = @($result | Where-Object { [string]$_.Category -ne 'Error' }).Count
        foreach ($r in $result) {
            $rows.Add([pscustomobject]@{ Database = $db.Name; Category = [string]$r.Category; Error = [string]$r.Error; UpgradeBlocking = [string]$r.UpgradeBlocking; Message = ([string]$r.Message).Trim(); Remedy = ([string]$r.Remedy).Trim() })
        }
        if ($errors) { Write-Fail "$($db.Name): $errors error(s), $warnings warning(s)" } elseif ($warnings) { Write-Warn "$($db.Name): $warnings warning(s)" } else { Write-Ok "$($db.Name): clean" }
    }
    $file = Join-Path $OutputPath 'testdb-results.csv'
    $rows | Export-Csv -NoTypeInformation -Path $file
    Write-Ok "Results written to $file"
    $rows | Group-Object Category, Error | Sort-Object Count -Descending | Select-Object -First 15 Count, Name | Format-Table -AutoSize | Out-String | Write-Host
}
catch { Write-Fail $_.Exception.Message; throw }
finally { Stop-KitLog }
