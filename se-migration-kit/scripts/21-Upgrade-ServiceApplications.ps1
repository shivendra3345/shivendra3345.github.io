<#
.SYNOPSIS
  Creates the service applications on the new farm on top of the restored 2016 service databases (the "services database upgrade").
.DESCRIPTION
  Follows Microsoft's "Upgrade service applications to SharePoint Server Subscription Edition". Order: Business Data Connectivity,
  Managed Metadata, Secure Store, then (after Managed Metadata) User Profile, then Search.
  Microsoft says: do NOT use the Farm Configuration Wizard to enable these service applications.
  Prerequisites:
    - The service databases are restored and read-write (20-Restore-Databases.ps1).
    - You know the Secure Store passphrase from the 2016 farm (or have refreshed the key there).
    - The service application pool exists, or it is created here from serviceApplications.applicationPool/applicationPoolAccount.
  Select what to do with -Include. Search is NOT in the default set: read docs\03-Service-Applications.md first. A Search upgrade also needs
  the Search Administration database copied while the 2016 search application is paused, and it gives you an EMPTY index that must be re-crawled.
.EXAMPLE
  .\21-Upgrade-ServiceApplications.ps1 -ConfigPath C:\SEKit\farm-config.json -Include BDC,MMS,SSS -WhatIf
  .\21-Upgrade-ServiceApplications.ps1 -ConfigPath C:\SEKit\farm-config.json -Include BDC,MMS,SSS,UPA
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)][string]$ConfigPath,
    [ValidateSet('BDC', 'MMS', 'SSS', 'UPA', 'Search')][string[]]$Include = @('BDC', 'MMS', 'SSS')
)
. "$PSScriptRoot\Common.ps1"
$log = Start-KitLog -Name 'upgrade-serviceapps'
try {
    Assert-Administrator
    $cfg = Read-KitConfig -Path $ConfigPath
    Add-SharePointSnapin
    $sa = $cfg.serviceApplications

    function Start-InstanceByType {
        [CmdletBinding(SupportsShouldProcess = $true)]
        param([string]$TypeName)
        $inst = @(Get-SPServiceInstance -Server $env:COMPUTERNAME | Where-Object { $_.TypeName -eq $TypeName })
        if ($inst.Count -eq 0) { Write-Warn "Service instance '$TypeName' not found on this server."; return }
        foreach ($i in $inst) {
            if ($i.Status -ne 'Online') {
                if ($PSCmdlet.ShouldProcess($TypeName, 'Start-SPServiceInstance')) { Start-SPServiceInstance -Identity $i | Out-Null; Write-Ok "Started $TypeName" }
            } else { Write-Ok "$TypeName already running" }
        }
    }

    $pool = Get-SPServiceApplicationPool -Identity $sa.applicationPool -ErrorAction SilentlyContinue
    if (-not $pool) {
        if (-not (Get-SPManagedAccount -Identity $sa.applicationPoolAccount -ErrorAction SilentlyContinue)) { throw "Register the managed account $($sa.applicationPoolAccount) first (script 12 does it if it is in managedAccounts)." }
        if ($PSCmdlet.ShouldProcess($sa.applicationPool, 'New-SPServiceApplicationPool')) { $pool = New-SPServiceApplicationPool -Name $sa.applicationPool -Account (Get-SPManagedAccount -Identity $sa.applicationPoolAccount); Write-Ok "Application pool $($sa.applicationPool) created." }
    }
    # Database must exist and be read-write before attaching
    function Assert-Db([string]$Name) {
        $r = Invoke-KitSql -Server $cfg.target.sqlServer -Query "SELECT is_read_only FROM sys.databases WHERE name = $(ConvertTo-SqlText $Name)"
        if (@($r).Count -eq 0) { throw "Database '$Name' is not on $($cfg.target.sqlServer). Restore it first (20-Restore-Databases.ps1)." }
        if ([bool]$r[0].is_read_only) { throw "Database '$Name' is read-only. SharePoint cannot upgrade it. Set it to read-write." }
    }

    if ($Include -contains 'BDC') {
        Write-Step 'Business Data Connectivity'
        Start-InstanceByType 'Business Data Connectivity Service'
        Assert-Db $sa.businessDataConnectivity.database
        if ($PSCmdlet.ShouldProcess($sa.businessDataConnectivity.name, 'New-SPBusinessDataCatalogServiceApplication')) {
            New-SPBusinessDataCatalogServiceApplication -Name $sa.businessDataConnectivity.name -ApplicationPool $pool -DatabaseName $sa.businessDataConnectivity.database -DatabaseServer $cfg.target.sqlServer | Out-Null
            Write-Ok 'BDC created (its proxy is added to the default group automatically).'
        }
    }
    if ($Include -contains 'MMS') {
        Write-Step 'Managed Metadata'
        Start-InstanceByType 'Managed Metadata Web Service'
        Assert-Db $sa.managedMetadata.database
        if ($PSCmdlet.ShouldProcess($sa.managedMetadata.name, 'New-SPMetadataServiceApplication')) {
            $mms = New-SPMetadataServiceApplication -Name $sa.managedMetadata.name -ApplicationPool $pool -DatabaseName $sa.managedMetadata.database -DatabaseServer $cfg.target.sqlServer
            New-SPMetadataServiceApplicationProxy -Name $sa.managedMetadata.proxyName -ServiceApplication $mms -DefaultProxyGroup | Out-Null
            Write-Ok 'Managed Metadata service application and proxy created.'
        }
    }
    if ($Include -contains 'SSS') {
        Write-Step 'Secure Store'
        Start-InstanceByType 'Secure Store Service'
        Assert-Db $sa.secureStore.database
        $p = $null
        if ($sa.secureStorePassphraseEnv -and (Test-Path "Env:$($sa.secureStorePassphraseEnv)")) { $p = (Get-Item "Env:$($sa.secureStorePassphraseEnv)").Value }
        else { $sec = Read-Host -AsSecureString -Prompt 'Secure Store passphrase from the 2016 farm'; $p = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)) }
        if ($PSCmdlet.ShouldProcess($sa.secureStore.name, 'New-SPSecureStoreServiceApplication')) {
            $sss = New-SPSecureStoreServiceApplication -Name $sa.secureStore.name -ApplicationPool $pool -DatabaseName $sa.secureStore.database -DatabaseServer $cfg.target.sqlServer -AuditingEnabled
            $sssp = New-SPSecureStoreServiceApplicationProxy -Name $sa.secureStore.proxyName -ServiceApplication $sss -DefaultProxyGroup
            Update-SPSecureStoreApplicationServerKey -Passphrase $p -ServiceApplicationProxy $sssp
            Write-Ok 'Secure Store created and its key unlocked with the 2016 passphrase. Test a Secure Store target application that uses a stored credential.'
        }
        $p = $null
    }
    if ($Include -contains 'UPA') {
        Write-Step 'User Profile (needs Managed Metadata first)'
        Start-InstanceByType 'User Profile Service'
        foreach ($d in $sa.userProfile.profileDatabase, $sa.userProfile.socialDatabase, $sa.userProfile.syncDatabase) { Assert-Db $d }
        if ($PSCmdlet.ShouldProcess($sa.userProfile.name, 'New-SPProfileServiceApplication')) {
            New-SPProfileServiceApplication -Name $sa.userProfile.name -ApplicationPool $pool -ProfileDBName $sa.userProfile.profileDatabase -SocialDBName $sa.userProfile.socialDatabase -ProfileSyncDBName $sa.userProfile.syncDatabase | Out-Null
            $upa = Get-SPServiceApplication | Where-Object { $_.TypeName -eq 'User Profile Service Application' } | Select-Object -First 1
            $proxy = New-SPProfileServiceApplicationProxy -Name ($sa.userProfile.name + ' Proxy') -ServiceApplication $upa
            Add-SPServiceApplicationProxyGroupMember -Member $proxy -Identity '' | Out-Null
            Write-Ok 'User Profile service application created. Subscription Edition does not use the SharePoint-hosted profile synchronization: set up Active Directory import and re-check profile properties.'
        }
    }
    if ($Include -contains 'Search') {
        Write-Step 'Search (restore of the Search Administration database; the new index is empty)'
        Assert-Db $sa.search.adminDatabase
        $inst = Get-SPEnterpriseSearchServiceInstance -Local
        if ($PSCmdlet.ShouldProcess($sa.search.name, 'Restore-SPEnterpriseSearchServiceApplication')) {
            Start-SPServiceInstance $inst | Out-Null
            $ssa = Restore-SPEnterpriseSearchServiceApplication -Name $sa.search.name -ApplicationPool $pool -DatabaseName $sa.search.adminDatabase -DatabaseServer $cfg.target.sqlServer -AdminSearchServiceInstance $inst
            $ssap = New-SPEnterpriseSearchServiceApplicationProxy -Name ($sa.search.name + ' Proxy') -SearchApplication $ssa
            Add-SPServiceApplicationProxyGroupMember -Member $ssap -Identity '' | Out-Null
            $ssa.ForceResume(0x02)
            Write-Ok 'Search service application restored and resumed.'
            Write-Warn 'Build the search topology (components) and run a FULL crawl after the content databases are attached: the new index is empty.'
        }
    }
    Write-Step 'Verify: every proxy should be in the default proxy group'
    Get-SPServiceApplicationProxy | Format-Table Name, TypeName, @{ n = 'InDefaultGroup'; e = { (Get-SPServiceApplicationProxyGroup -Default).Proxies -contains $_ } } -AutoSize | Out-String | Write-Host
}
catch { Write-Fail $_.Exception.Message; throw }
finally { Stop-KitLog }
