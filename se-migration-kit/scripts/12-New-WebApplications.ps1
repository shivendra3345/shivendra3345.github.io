<#
.SYNOPSIS
  Creates the web applications (claims-based, Windows authentication) on the new farm, with a temporary content database each, plus managed accounts and managed paths.
.DESCRIPTION
  Microsoft: create a web application on the new farm for each web application on the old farm, with the same URL (name, port, host header)
  and the same authentication method, BEFORE attaching content databases. Do not create site collections in them.
  Subscription Edition supports claims-based authentication for content web applications. If a 2016 web application still uses classic-mode
  authentication, convert it to claims on the 2016 farm first (see docs\01-Planning-and-Prerequisites.md).
  Not covered by this script (do them by hand, matching the old farm): quota templates, web application policies, user policies, self-service site creation,
  outgoing e-mail per web application, web.config changes, certificates and IIS bindings for SSL sites.
.EXAMPLE
  .\12-New-WebApplications.ps1 -ConfigPath C:\SEKit\farm-config.json -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param([Parameter(Mandatory)][string]$ConfigPath)
. "$PSScriptRoot\Common.ps1"
$log = Start-KitLog -Name 'new-webapps'
try {
    Assert-Administrator
    $cfg = Read-KitConfig -Path $ConfigPath
    Add-SharePointSnapin

    foreach ($m in @($cfg.managedAccounts)) {
        if (-not (Get-SPManagedAccount -Identity $m.account -ErrorAction SilentlyContinue)) {
            if ($PSCmdlet.ShouldProcess($m.account, 'New-SPManagedAccount')) {
                $c = Get-Credential -UserName $m.account -Message "Password for managed account $($m.account)"
                New-SPManagedAccount -Credential $c | Out-Null
                Write-Ok "Managed account $($m.account) registered."
            }
        } else { Write-Ok "Managed account $($m.account) already registered." }
    }

    foreach ($w in @($cfg.webApplications)) {
        Write-Step "Web application $($w.name) ($($w.url))"
        if (Get-SPWebApplication -Identity $w.url -ErrorAction SilentlyContinue) { Write-Ok 'Already exists; skipped.'; continue }
        $uri = [uri]$w.url
        $disableKerberos = ($w.authentication -eq 'NTLM')
        if ($PSCmdlet.ShouldProcess($w.url, 'New-SPWebApplication')) {
            $provider = New-SPAuthenticationProvider -UseWindowsIntegratedAuthentication -DisableKerberos:$disableKerberos
            $params = @{
                Name = $w.name; ApplicationPool = $w.applicationPool; ApplicationPoolAccount = (Get-SPManagedAccount -Identity $w.applicationPoolAccount)
                AuthenticationProvider = $provider; DatabaseName = $w.tempContentDatabase; DatabaseServer = $cfg.target.sqlServer
                Port = $w.port; Url = $w.url; HostHeader = $uri.Host
            }
            if ($w.ssl) { $params['SecureSocketsLayer'] = $true }
            New-SPWebApplication @params | Out-Null
            Write-Ok 'Created.'
            if ($w.ssl) { Write-Warn "Bind the certificate for $($uri.Host) in IIS (or with Set-SPWebApplication / the certificate management page) before users browse to it." }
        }
        foreach ($p in @($w.managedPaths)) {
            if (-not $p) { continue }
            if ($PSCmdlet.ShouldProcess("$($w.url)/$($p.path)", 'New-SPManagedPath')) {
                if (-not (Get-SPManagedPath -WebApplication $w.url -Identity $p.path -ErrorAction SilentlyContinue)) {
                    if ($p.explicit) { New-SPManagedPath -RelativeURL $p.path -WebApplication $w.url -Explicit | Out-Null } else { New-SPManagedPath -RelativeURL $p.path -WebApplication $w.url | Out-Null }
                    Write-Ok "Managed path /$($p.path) created."
                }
            }
        }
    }
    Write-Warn 'Add a /personal managed path on the My Site host web application if you use My Sites. Reapply quotas, policies and web.config changes by hand.'
}
catch { Write-Fail $_.Exception.Message; throw }
finally { Stop-KitLog }
