<#
.SYNOPSIS
  Checks a server before you install SharePoint Server Subscription Edition on it. Read-only.
.DESCRIPTION
  This is a quick sanity check, NOT a replacement for Microsoft's Preparation Tool or the requirements pages:
  https://learn.microsoft.com/sharepoint/install/system-requirements-for-sharepoint-subscription-edition
  It reports PASS / WARN / FAIL for the operating system, memory, disk, the SQL Server you will use, and its settings.
.EXAMPLE
  .\10-Check-Prerequisites-SE.ps1 -ConfigPath C:\SEKit\farm-config.json
#>
[CmdletBinding()]
param([Parameter(Mandatory)][string]$ConfigPath)
. "$PSScriptRoot\Common.ps1"
$log = Start-KitLog -Name 'check-prereqs-se'
$script:fails = 0; $script:warns = 0
function Result([string]$Level, [string]$Text) {
    switch ($Level) { 'PASS' { Write-Ok $Text } 'WARN' { $script:warns++; Write-Warn $Text } 'FAIL' { $script:fails++; Write-Fail $Text } }
}
try {
    $cfg = Read-KitConfig -Path $ConfigPath

    Write-Step 'This server'
    if (Test-IsAdministrator) { Result PASS 'Running as administrator' } else { Result FAIL 'Not running as administrator' }
    if ($PSVersionTable.PSVersion.Major -ge 5) { Result PASS "Windows PowerShell $($PSVersionTable.PSVersion)" } else { Result FAIL 'Windows PowerShell 5.1 or newer is needed' }
    $os = Get-CimInstance Win32_OperatingSystem
    $build = [int]$os.BuildNumber
    $supported = @{ 17763 = 'Windows Server 2019'; 20348 = 'Windows Server 2022'; 26100 = 'Windows Server 2025' }
    if ($supported.ContainsKey($build)) { Result PASS "$($supported[$build]) (build $build)" } else { Result FAIL "$($os.Caption) build $build is not 2019, 2022 or 2025. Check Microsoft's current requirements." }
    $ramGB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
    if ($ramGB -ge 16) { Result PASS "$ramGB GB memory" } else { Result WARN "$ramGB GB memory. Microsoft's minimum for a production farm server is 16 GB." }
    $sys = Get-PSDrive -Name ($env:SystemDrive.TrimEnd(':'))
    $freeGB = [math]::Round($sys.Free / 1GB, 0)
    if ($freeGB -ge 80) { Result PASS "$freeGB GB free on $env:SystemDrive" } else { Result WARN "$freeGB GB free on $env:SystemDrive. Microsoft lists 80 GB for the system drive." }
    $vc = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64' -ErrorAction SilentlyContinue
    if ($vc -and $vc.Installed -eq 1) { Result PASS "Visual C++ 2015-2022 x64 runtime $($vc.Version)" } else { Result WARN 'Visual C++ 2015-2022 x64 redistributable not found (the Preparation Tool installs it).' }
    $sp = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Shared Tools\Web Server Extensions\16.0' -ErrorAction SilentlyContinue
    if ($sp -and $sp.PSObject.Properties.Name -contains 'Location') { Result PASS "SharePoint binaries are installed ($($sp.Location))" } else { Write-Host '  SharePoint is not installed on this server yet (fine before installation).' }
    try { $dc = (Get-CimInstance Win32_ComputerSystem).PartOfDomain; if ($dc) { Result PASS 'Server is joined to a domain' } else { Result FAIL 'Server is not joined to a domain' } } catch { Result WARN 'Could not check domain membership' }

    Write-Step "SQL Server $($cfg.target.sqlServer)"
    try {
        $v = Invoke-KitSql -Server $cfg.target.sqlServer -Query "SELECT CAST(SERVERPROPERTY('ProductVersion') AS nvarchar(50)) AS v, CAST(SERVERPROPERTY('ProductMajorVersion') AS int) AS major, CAST(SERVERPROPERTY('Collation') AS nvarchar(100)) AS coll, CAST(SERVERPROPERTY('IsClustered') AS int) AS clustered"
        $major = [int]$v[0].major
        Result PASS "Connected. SQL Server version $($v[0].v)"
        if ($major -ge 15) { Result PASS "SQL Server major version $major (2019 or newer). Confirm it against Microsoft's database server requirements page." } else { Result FAIL "SQL Server major version $major is too old for Subscription Edition. Check Microsoft's database server requirements." }
        $maxdop = Invoke-KitSql -Server $cfg.target.sqlServer -Query "SELECT CAST(value_in_use AS int) AS v FROM sys.configurations WHERE name = 'max degree of parallelism'"
        if ([int]$maxdop[0].v -eq 1) { Result PASS 'Max degree of parallelism = 1' } else { Result FAIL "Max degree of parallelism = $($maxdop[0].v). SharePoint requires 1 on the SQL instance that hosts its databases." }
        if ($v[0].coll -match 'Latin1_General_CI_AS_KS_WS') { Result PASS "Server collation $($v[0].coll)" } else { Result WARN "Server collation is $($v[0].coll). SharePoint creates its own databases with Latin1_General_CI_AS_KS_WS; restored databases keep their own collation." }
        $dp = Invoke-KitSql -Server $cfg.target.sqlServer -Query "SELECT CAST(SERVERPROPERTY('InstanceDefaultDataPath') AS nvarchar(500)) AS d, CAST(SERVERPROPERTY('InstanceDefaultLogPath') AS nvarchar(500)) AS l"
        Write-Host "  Default data path: $($dp[0].d)"; Write-Host "  Default log path:  $($dp[0].l)"
        $sa = Invoke-KitSql -Server $cfg.target.sqlServer -Query "SELECT IS_SRVROLEMEMBER('sysadmin') AS a, IS_SRVROLEMEMBER('dbcreator') AS c, IS_SRVROLEMEMBER('securityadmin') AS s"
        if ([int]$sa[0].a -eq 1 -or ([int]$sa[0].c -eq 1 -and [int]$sa[0].s -eq 1)) { Result PASS 'Your account has the SQL rights needed to create the farm (dbcreator + securityadmin, or sysadmin)' } else { Result FAIL 'Your account needs dbcreator and securityadmin (or sysadmin) on the SQL instance to install SharePoint.' }
    } catch { Result FAIL "Cannot use SQL Server $($cfg.target.sqlServer): $($_.Exception.Message)" }

    Write-Step 'Backup share'
    if ($cfg.target.restoreShare) {
        if (Test-Path -LiteralPath $cfg.target.restoreShare) { Result PASS "Can read $($cfg.target.restoreShare)" } else { Result FAIL "Cannot reach $($cfg.target.restoreShare)" }
    } else { Result WARN 'target.restoreShare is empty' }

    Write-Host ''
    if ($script:fails) { Write-Fail "$($script:fails) check(s) failed, $($script:warns) warning(s). Fix the failures before installing." }
    elseif ($script:warns) { Write-Warn "No failures, $($script:warns) warning(s). Read each warning." }
    else { Write-Ok 'All checks passed.' }
}
catch { Write-Fail $_.Exception.Message; throw }
finally { Stop-KitLog }
