<#
.SYNOPSIS
  Tests and attaches (Mount-SPContentDatabase) the restored content databases to their web applications, in the configured order, and reports the result.
.DESCRIPTION
  Microsoft's order for content: install every customization on the front-end servers first; for a web application with several databases
  attach the database holding the root site collection first; for My Sites attach the My Site host database before the My Site databases.
  Do not create site collections in the web application until all databases are attached. Attach ONE database first and check the upgrade log.
  Test-SPContentDatabase output is saved. Errors stop the run unless -ContinueOnError is used. Mount-SPContentDatabase does the upgrade
  (site collections are upgraded as part of it unless -SkipSiteUpgrade is used; they are then upgraded when first browsed).
  Permissions: db_owner on the databases, securityadmin on the SQL instance, local Administrators, and SharePoint shell admin (Add-SPShellAdmin).
.EXAMPLE
  .\30-Test-And-Mount-ContentDatabases.ps1 -ConfigPath C:\SEKit\farm-config.json -Only WSS_Content_Intranet_Root
  .\30-Test-And-Mount-ContentDatabases.ps1 -ConfigPath C:\SEKit\farm-config.json
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)][string]$ConfigPath,
    [string[]]$Only,
    [switch]$SkipTest,
    [switch]$SkipSiteUpgrade,
    [switch]$ContinueOnError,
    [string]$OutputPath = (Join-Path (Split-Path -Parent $PSScriptRoot) 'reports')
)
. "$PSScriptRoot\Common.ps1"
$log = Start-KitLog -Name 'mount-contentdb'
try {
    Assert-Administrator
    $cfg = Read-KitConfig -Path $ConfigPath
    Add-SharePointSnapin
    New-Item -ItemType Directory -Force -Path $OutputPath | Out-Null
    $list = Get-DatabaseListFromConfig -Config $cfg
    if ($Only) { $list = @($list | Where-Object { $Only -contains $_.name }) }
    $summary = New-Object System.Collections.Generic.List[object]
    $logDir = Join-Path $env:CommonProgramFiles 'Microsoft Shared\Web Server Extensions\16\LOGS'

    foreach ($entry in $list) {
        $name = $entry.name; $url = $entry.webApplication
        Write-Step "$name -> $url"
        $row = [ordered]@{ Database = $name; WebApplication = $url; Tested = ''; TestErrors = 0; Mounted = $false; Sites = 0; NeedsUpgrade = ''; UpgradeErrors = ''; UpgradeWarnings = ''; Message = '' }
        try {
            if (-not (Get-SPWebApplication -Identity $url -ErrorAction SilentlyContinue)) { throw "Web application $url does not exist. Create it first (12-New-WebApplications.ps1)." }
            $ro = Invoke-KitSql -Server $cfg.target.sqlServer -Query "SELECT is_read_only FROM sys.databases WHERE name = $(ConvertTo-SqlText $name)"
            if (@($ro).Count -eq 0) { throw "Database $name is not on $($cfg.target.sqlServer)." }
            if ([bool]$ro[0].is_read_only) { throw "Database $name is read-only. Set it to read-write (SharePoint cannot upgrade a read-only database)." }

            if (-not $SkipTest) {
                $res = @(Test-SPContentDatabase -Name $name -DatabaseServer $cfg.target.sqlServer -WebApplication $url)
                $res | Select-Object @{ n = 'Database'; e = { $name } }, Category, Error, UpgradeBlocking, Message, Remedy |
                    Export-Csv -NoTypeInformation -Path (Join-Path $OutputPath "testdb-$name.csv")
                $errs = @($res | Where-Object { [string]$_.Category -eq 'Error' }).Count
                $row.Tested = 'yes'; $row.TestErrors = $errs
                if ($errs) { Write-Fail "$errs error(s) from Test-SPContentDatabase. See $OutputPath\testdb-$name.csv"; if (-not $ContinueOnError) { throw "Test-SPContentDatabase found $errs error(s) in $name. Fix them (usually missing solutions, features or assemblies) or use -ContinueOnError." } }
                else { Write-Ok "Test passed ($(@($res).Count) message(s))" }
            }

            if ($PSCmdlet.ShouldProcess($name, "Mount-SPContentDatabase into $url")) {
                $before = Get-Date
                if ($SkipSiteUpgrade) { Mount-SPContentDatabase -Name $name -DatabaseServer $cfg.target.sqlServer -WebApplication $url -SkipSiteUpgrade | Out-Null }
                else { Mount-SPContentDatabase -Name $name -DatabaseServer $cfg.target.sqlServer -WebApplication $url | Out-Null }
                $row.Mounted = $true
                $db = Get-SPContentDatabase -Identity $name
                $row.Sites = $db.CurrentSiteCount; $row.NeedsUpgrade = [string]$db.NeedsUpgradeIncludeChildren
                Write-Ok "Mounted. $($db.CurrentSiteCount) site collection(s)."
                # Summary lines at the bottom of the newest upgrade logs written since the mount began
                $logs = @(Get-ChildItem -Path $logDir -Filter 'Upgrade-*.log' -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -ge $before -and $_.Name -notmatch '-error\.log$' } | Sort-Object LastWriteTime -Descending | Select-Object -First 1)
                if ($logs.Count) {
                    $tail = Get-Content -Path $logs[0].FullName -Tail 15
                    $e = ($tail | Select-String -Pattern '(\d+) errors?' | Select-Object -Last 1); $w = ($tail | Select-String -Pattern '(\d+) warnings?' | Select-Object -Last 1)
                    if ($e) { $row.UpgradeErrors = $e.Matches[0].Groups[1].Value }
                    if ($w) { $row.UpgradeWarnings = $w.Matches[0].Groups[1].Value }
                    Write-Host "  Upgrade log: $($logs[0].FullName)"
                    if ($row.UpgradeErrors -and [int]$row.UpgradeErrors -gt 0) { Write-Warn "Upgrade log reports $($row.UpgradeErrors) error(s). Open the -error.log file next to it." }
                }
            }
        }
        catch {
            $row.Message = $_.Exception.Message
            Write-Fail $row.Message
            if (-not $ContinueOnError) { $summary.Add([pscustomobject]$row); $summary | Export-Csv -NoTypeInformation -Path (Join-Path $OutputPath 'mount-summary.csv'); throw }
        }
        $summary.Add([pscustomobject]$row)
    }
    $summary | Export-Csv -NoTypeInformation -Path (Join-Path $OutputPath 'mount-summary.csv')
    $summary | Format-Table -AutoSize | Out-String | Write-Host
    Write-Ok "Summary written to $OutputPath\mount-summary.csv. Next: Central Administration > Upgrade and Migration > Check upgrade status, then 40-Verify-Migration.ps1."
}
catch { Write-Fail $_.Exception.Message; throw }
finally { Stop-KitLog }
