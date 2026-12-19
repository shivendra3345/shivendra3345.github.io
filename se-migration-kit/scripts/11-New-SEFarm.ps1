<#
.SYNOPSIS
  Creates the SharePoint Server Subscription Edition farm (configuration database, Central Administration) on THIS server.
.DESCRIPTION
  Run it after SharePoint Server Subscription Edition has been installed on this server (the Preparation Tool, then Setup) and patched.
  This is the PowerShell equivalent of the SharePoint Products Configuration Wizard, which Microsoft's guide uses. If you prefer the wizard, use it
  and skip this script.
  The farm passphrase and the farm account password are never stored: you are asked for them (or the passphrase is read from the
  environment variable named in the config file: farm.passphraseEnv).
  After creating the farm, join the other servers with the Configuration Wizard (Connect to an existing farm) or PowerShell
  (Connect-SPConfigurationDatabase), and start the services each server needs.
.EXAMPLE
  .\11-New-SEFarm.ps1 -ConfigPath C:\SEKit\farm-config.json -WhatIf
  .\11-New-SEFarm.ps1 -ConfigPath C:\SEKit\farm-config.json
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param([Parameter(Mandatory)][string]$ConfigPath)
. "$PSScriptRoot\Common.ps1"
$log = Start-KitLog -Name 'new-sefarm'
try {
    Assert-Administrator
    $cfg = Read-KitConfig -Path $ConfigPath
    Add-SharePointSnapin
    $f = $cfg.farm
    $existing = $null
    try { $existing = Get-SPFarm -ErrorAction Stop } catch { }
    if ($existing) { throw "This server is already in a farm ($($existing.Name)). Nothing was changed." }

    $pass = $null
    if ($f.passphraseEnv -and (Test-Path "Env:$($f.passphraseEnv)")) { $pass = ConvertTo-SecureString -String (Get-Item "Env:$($f.passphraseEnv)").Value -AsPlainText -Force }
    else { $pass = Read-Host -AsSecureString -Prompt 'Farm passphrase (keep it safe: you need it to add servers)' }
    $cred = Get-Credential -UserName $f.farmAccount -Message 'Farm (setup/farm) account'
    $roles = 'SingleServerFarm', 'WebFrontEnd', 'WebFrontEndWithDistributedCache', 'Application', 'ApplicationWithSearch', 'DistributedCache', 'Search', 'Custom'
    if ($roles -notcontains $f.localServerRole) { throw "farm.localServerRole must be one of: $($roles -join ', ')" }

    Write-Step "Creating configuration database $($f.configDatabase) on $($cfg.target.sqlServer) (role $($f.localServerRole))"
    if ($PSCmdlet.ShouldProcess($cfg.target.sqlServer, "New-SPConfigurationDatabase $($f.configDatabase)")) {
        New-SPConfigurationDatabase -DatabaseName $f.configDatabase -DatabaseServer $cfg.target.sqlServer `
            -AdministrationContentDatabaseName $f.adminContentDatabase -Passphrase $pass -FarmCredentials $cred -LocalServerRole $f.localServerRole
        Write-Ok 'Configuration database created.'

        Write-Step 'Initializing the farm'
        Install-SPHelpCollection -All
        Initialize-SPResourceSecurity
        Install-SPService
        Install-SPFeature -AllExistingFeatures
        New-SPCentralAdministration -Port $f.centralAdminPort -WindowsAuthProvider $f.centralAdminAuth
        Install-SPApplicationContent
        Write-Ok "Central Administration is on port $($f.centralAdminPort)."
        Write-Host ''
        Write-Warn 'Reapply the farm settings by hand, as Microsoft describes: outgoing and incoming e-mail, farm administrators, blocked file types, and the Workflow Auto Cleanup timer job (match the 2016 farm).'
    }
}
catch { Write-Fail $_.Exception.Message; throw }
finally { Stop-KitLog }
