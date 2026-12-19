<#
.SYNOPSIS
  Restores the backups made by 03-Backup-SourceDatabases.ps1 onto the new farm's SQL Server and sets them to read-write.
.DESCRIPTION
  Microsoft: restore the copies, check one first, and set them to read-write (SharePoint cannot upgrade a read-only database). Keep the original backups.
  By default an existing database with the same name is NOT overwritten; use -Overwrite (it replaces it, which is what you want on a rehearsal re-run).
  Restore ONE database first with -Only to check the process, then the rest.
.EXAMPLE
  .\20-Restore-Databases.ps1 -ConfigPath C:\SEKit\farm-config.json -Only WSS_Content_Intranet_Root
  .\20-Restore-Databases.ps1 -ConfigPath C:\SEKit\farm-config.json -Overwrite
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)][string]$ConfigPath,
    [string[]]$Only,
    [switch]$Overwrite
)
. "$PSScriptRoot\Common.ps1"
$log = Start-KitLog -Name 'restore-databases'
try {
    $cfg = Read-KitConfig -Path $ConfigPath
    $server = $cfg.target.sqlServer; $share = $cfg.target.restoreShare
    $names = @($cfg.databasesToCopy)
    if ($Only) { $names = @($names | Where-Object { $Only -contains $_ }) }
    if ($names.Count -eq 0) { throw 'No databases selected.' }

    $paths = Invoke-KitSql -Server $server -Query "SELECT CAST(SERVERPROPERTY('InstanceDefaultDataPath') AS nvarchar(500)) AS d, CAST(SERVERPROPERTY('InstanceDefaultLogPath') AS nvarchar(500)) AS l"
    $dataPath = if ($cfg.target.dataPath) { $cfg.target.dataPath } else { $paths[0].d }
    $logPath = if ($cfg.target.logPath) { $cfg.target.logPath } else { $paths[0].l }
    if (-not $dataPath -or -not $logPath) { throw 'Could not work out the data and log folders. Set target.dataPath and target.logPath in the config file.' }

    foreach ($db in $names) {
        $bak = Join-Path $share ($db + '.bak')
        if (-not (Test-Path -LiteralPath $bak)) { Write-Fail "Backup file not found: $bak"; continue }
        $exists = @(Invoke-KitSql -Server $server -Query "SELECT name FROM sys.databases WHERE name = $(ConvertTo-SqlText $db)").Count -gt 0
        if ($exists -and -not $Overwrite) { Write-Warn "$db already exists on $server. Skipped (use -Overwrite to replace it)."; continue }
        Write-Step "Restoring $db"
        $files = Invoke-KitSql -Server $server -Query "RESTORE FILELISTONLY FROM DISK = $(ConvertTo-SqlText $bak)"
        $moves = @(); $i = 0
        foreach ($fl in $files) {
            $i++
            $ext = if ($fl.Type -eq 'L') { '.ldf' } elseif ($i -eq 1) { '.mdf' } else { '.ndf' }
            $dir = if ($fl.Type -eq 'L') { $logPath } else { $dataPath }
            $target = Join-Path $dir ("{0}_{1}{2}" -f ($db -replace '[^\w\.-]', '_'), $i, $ext)
            $moves += "MOVE $(ConvertTo-SqlText $fl.LogicalName) TO $(ConvertTo-SqlText $target)"
        }
        $sql = "RESTORE DATABASE $(ConvertTo-SqlName $db) FROM DISK = $(ConvertTo-SqlText $bak) WITH " + ($moves -join ', ') + ', STATS = 10' + $(if ($Overwrite) { ', REPLACE' } else { '' })
        if ($PSCmdlet.ShouldProcess($db, 'RESTORE DATABASE')) {
            Invoke-KitSql -Server $server -NonQuery -Query $sql
            Invoke-KitSql -Server $server -NonQuery -Query "ALTER DATABASE $(ConvertTo-SqlName $db) SET READ_WRITE WITH ROLLBACK IMMEDIATE"
            $ro = Invoke-KitSql -Server $server -Query "SELECT is_read_only FROM sys.databases WHERE name = $(ConvertTo-SqlText $db)"
            if ([bool]$ro[0].is_read_only) { Write-Fail "$db is still read-only" } else { Write-Ok "$db restored and read-write" }
        }
    }
    Write-Warn 'Next: give the SharePoint farm and setup accounts access if needed, run Test-SPContentDatabase, then the service applications (21) and content databases (30).'
}
catch { Write-Fail $_.Exception.Message; throw }
finally { Stop-KitLog }
