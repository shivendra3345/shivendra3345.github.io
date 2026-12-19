<#
.SYNOPSIS
  Read-only inventory of the SharePoint 2016 farm. Run it in the SharePoint Management Shell on a 2016 server.
.DESCRIPTION
  Writes inventory.json and several CSV files to the output folder. Nothing in the farm is changed.
  The JSON file is used later by 40-Verify-Migration.ps1 to compare the new farm with the old one.
.EXAMPLE
  .\01-Inventory-2016.ps1 -OutputPath C:\SEKit\inventory
#>
[CmdletBinding()]
param(
    [string]$OutputPath = (Join-Path (Split-Path -Parent $PSScriptRoot) 'inventory')
)
. "$PSScriptRoot\Common.ps1"
$log = Start-KitLog -Name 'inventory-2016'
try {
    Add-SharePointSnapin
    New-Item -ItemType Directory -Force -Path $OutputPath | Out-Null
    $minimum = [version]'16.0.4351.1000'

    Write-Step 'Farm'
    $farm = Get-SPFarm
    $build = $farm.BuildVersion
    if ($build -lt $minimum) { Write-Fail "Farm build $build is below the required $minimum. Patch the 2016 farm and run the configuration wizard first." } else { Write-Ok "Farm build $build (minimum $minimum)." }
    $servers = @(Get-SPServer | Where-Object { $_.Role -ne 'Invalid' } | ForEach-Object {
        [pscustomobject]@{ Name = $_.Name; Role = [string]$_.Role; Status = [string]$_.Status }
    })
    $servers | Export-Csv -NoTypeInformation -Path (Join-Path $OutputPath 'servers.csv')

    Write-Step 'Web applications'
    $webApps = @(Get-SPWebApplication -IncludeCentralAdministration | ForEach-Object {
        $wa = $_
        $providers = @(Get-SPAuthenticationProvider -WebApplication $wa -ErrorAction SilentlyContinue | ForEach-Object { $_.DisplayName }) -join '; '
        [pscustomobject]@{
            Name = $wa.DisplayName; Url = $wa.Url; Claims = [bool]$wa.UseClaimsAuthentication; Providers = $providers
            AppPool = $wa.ApplicationPool.Name; AppPoolAccount = $wa.ApplicationPool.Username
            ContentDatabases = ($wa.ContentDatabases | ForEach-Object { $_.Name }) -join '; '
            IsAdministrationWebApplication = [bool]$wa.IsAdministrationWebApplication
        }
    })
    $webApps | Export-Csv -NoTypeInformation -Path (Join-Path $OutputPath 'webapplications.csv')
    foreach ($w in $webApps | Where-Object { -not $_.Claims -and -not $_.IsAdministrationWebApplication }) {
        Write-Warn "Web application $($w.Url) uses classic-mode authentication. Convert it to claims on the 2016 farm before the migration (see docs\01-Planning)."
    }

    Write-Step 'Managed paths and alternate access mappings'
    $paths = @()
    foreach ($wa in Get-SPWebApplication) {
        foreach ($p in Get-SPManagedPath -WebApplication $wa) { $paths += [pscustomobject]@{ WebApplication = $wa.Url; Path = $p.Name; Type = [string]$p.Type } }
    }
    $paths | Export-Csv -NoTypeInformation -Path (Join-Path $OutputPath 'managedpaths.csv')
    @(Get-SPAlternateURL | ForEach-Object { [pscustomobject]@{ Incoming = $_.IncomingUrl; Zone = [string]$_.Zone; Public = $_.PublicUrl } }) |
        Export-Csv -NoTypeInformation -Path (Join-Path $OutputPath 'alternateaccessmappings.csv')

    Write-Step 'Content databases'
    $dbs = @(Get-SPContentDatabase | ForEach-Object {
        [pscustomobject]@{
            Name = $_.Name; Server = $_.NormalizedDataSource; WebApplication = $_.WebApplication.Url; Sites = $_.CurrentSiteCount
            SizeGB = [math]::Round($_.DiskSizeRequired / 1GB, 2); ReadOnly = [bool]$_.IsReadOnly; NeedsUpgrade = [bool]$_.NeedsUpgrade
            CompatibilityBuild = [string]$_.Version
        }
    })
    $dbs | Export-Csv -NoTypeInformation -Path (Join-Path $OutputPath 'contentdatabases.csv')
    $dbs | Format-Table Name, WebApplication, Sites, SizeGB -AutoSize | Out-String | Write-Host

    Write-Step 'Site collections (this can take a while on a large farm)'
    $sites = New-Object System.Collections.Generic.List[object]
    foreach ($s in Get-SPSite -Limit All) {
        try {
            $sites.Add([pscustomobject]@{
                Url = $s.Url; ContentDatabase = $s.ContentDatabase.Name; Webs = $s.AllWebs.Count; StorageMB = [math]::Round($s.Usage.Storage / 1MB, 1)
                Owner = $s.Owner.LoginName; LastContentModified = $s.LastContentModifiedDate; CompatibilityLevel = $s.CompatibilityLevel; ReadOnly = [bool]$s.ReadOnly
            })
        } catch { Write-Warn "Could not read $($s.Url): $($_.Exception.Message)" }
        finally { $s.Dispose() }
    }
    $sites | Export-Csv -NoTypeInformation -Path (Join-Path $OutputPath 'sitecollections.csv')
    Write-Ok "$($sites.Count) site collection(s)."

    Write-Step 'Farm solutions and features in use (these must be installed on the new farm first)'
    $solutions = @(Get-SPSolution | ForEach-Object {
        [pscustomobject]@{ Name = $_.Name; Deployed = [bool]$_.Deployed; Scope = [string]$_.ContainsWebApplicationResource; WebApplications = ($_.DeployedWebApplications | ForEach-Object { $_.Url }) -join '; '; Id = $_.SolutionId }
    })
    $solutions | Export-Csv -NoTypeInformation -Path (Join-Path $OutputPath 'solutions.csv')
    if ($solutions.Count) { Write-Warn "$($solutions.Count) farm solution(s) found. Install each one on the new farm before attaching content databases." } else { Write-Ok 'No farm solutions.' }

    Write-Step 'Service applications and their databases'
    $apps = @(Get-SPServiceApplication | ForEach-Object {
        $db = ''
        try { if ($_.PSObject.Properties.Name -contains 'Database' -and $_.Database) { $db = $_.Database.Name } } catch { }
        [pscustomobject]@{ Name = $_.DisplayName; Type = $_.TypeName; Status = [string]$_.Status; Database = $db }
    })
    $apps | Export-Csv -NoTypeInformation -Path (Join-Path $OutputPath 'serviceapplications.csv')
    $apps | Format-Table -AutoSize | Out-String | Write-Host
    @(Get-SPDatabase | ForEach-Object { [pscustomobject]@{ Name = $_.Name; Type = $_.TypeName; Server = $_.NormalizedDataSource; SizeGB = [math]::Round($_.DiskSizeRequired / 1GB, 2) } }) |
        Export-Csv -NoTypeInformation -Path (Join-Path $OutputPath 'alldatabases.csv')

    $inventory = [pscustomobject]@{
        Created = (Get-Date).ToString('s'); FarmBuild = [string]$build; Servers = $servers; WebApplications = $webApps; ContentDatabases = $dbs
        SiteCollections = $sites; Solutions = $solutions; ServiceApplications = $apps
    }
    $inventory | ConvertTo-Json -Depth 6 | Set-Content -Encoding UTF8 -Path (Join-Path $OutputPath 'inventory.json')
    Write-Ok "Inventory written to $OutputPath"
}
catch { Write-Fail $_.Exception.Message; throw }
finally { Stop-KitLog }
