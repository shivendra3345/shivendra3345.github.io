<#
.SYNOPSIS
  Backs up the databases listed in "databasesToCopy" on the SharePoint 2016 SQL Server, ready to restore on the new farm.
.DESCRIPTION
  Run it on a machine that can reach the 2016 SQL Server (the SQL account you use needs backup rights, and the share must be writable
  by the SQL Server service account). Microsoft's procedure uses read-only databases for the final copy. This script can do that:
    -SetReadOnly   sets each content and service database to READ_ONLY (users are disconnected) before the backup. USE ONLY AT CUTOVER.
  Without -SetReadOnly it takes COPY_ONLY backups of the running databases, which is right for rehearsals.
  Search databases are never set to read-only (Microsoft: handle them in the service application phase).
  The configuration and admin content databases are never copied (upgrading them is not supported).
.EXAMPLE
  .\03-Backup-SourceDatabases.ps1 -ConfigPath C:\SEKit\farm-config.json                 # rehearsal
  .\03-Backup-SourceDatabases.ps1 -ConfigPath C:\SEKit\farm-config.json -SetReadOnly    # cutover
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)][string]$ConfigPath,
    [switch]$SetReadOnly,
    [switch]$Verify,
    [switch]$Force
)
. "$PSScriptRoot\Common.ps1"
$log = Start-KitLog -Name 'backup-source'
try {
    $cfg = Read-KitConfig -Path $ConfigPath
    $server = $cfg.source.sqlServer; $share = $cfg.source.backupShare
    if (-not $share) { throw "Set source.backupShare in the config file." }
    $names = @($cfg.databasesToCopy)
    if ($names.Count -eq 0) { throw 'databasesToCopy is empty.' }
    foreach ($n in $names) { if ($n -match '(?i)^(SharePoint_Config|SharePoint_AdminContent|.*_Config|.*AdminContent.*)$') { throw "'$n' looks like a configuration or admin content database. These are not copied." } }

    if ($SetReadOnly) {
        Write-Warn "-SetReadOnly will disconnect everyone from $($names.Count) database(s) on $server. Users will lose access to the 2016 farm until you set them back."
        if (-not (Confirm-KitAction -Message 'Freeze the source databases now?' -Force:$Force)) { throw 'Cancelled.' }
    }
    foreach ($db in $names) {
        $isSearch = $db -match '(?i)search'
        $exists = Invoke-KitSql -Server $server -Query "SELECT name, is_read_only FROM sys.databases WHERE name = $(ConvertTo-SqlText $db)"
        if (@($exists).Count -eq 0) { Write-Fail "$db not found on $server"; continue }
        if ($SetReadOnly -and -not $isSearch -and -not [bool]$exists[0].is_read_only) {
            if ($PSCmdlet.ShouldProcess($db, 'SET READ_ONLY')) {
                Write-Step "Setting $db read-only"
                Invoke-KitSql -Server $server -NonQuery -Query "ALTER DATABASE $(ConvertTo-SqlName $db) SET READ_ONLY WITH ROLLBACK IMMEDIATE"
            }
        }
        $file = Join-Path $share ($db + '.bak')
        if ($PSCmdlet.ShouldProcess($db, "BACKUP to $file")) {
            Write-Step "Backing up $db to $file"
            Invoke-KitSql -Server $server -NonQuery -Query "BACKUP DATABASE $(ConvertTo-SqlName $db) TO DISK = $(ConvertTo-SqlText $file) WITH COPY_ONLY, COMPRESSION, CHECKSUM, INIT, STATS = 10"
            if ($Verify) {
                Invoke-KitSql -Server $server -NonQuery -Query "RESTORE VERIFYONLY FROM DISK = $(ConvertTo-SqlText $file) WITH CHECKSUM"
                Write-Ok "$db backup verified"
            } else { Write-Ok "$db backed up" }
        }
    }
    Write-Ok 'Done. To put the 2016 databases back to read-write after a failed cutover: ALTER DATABASE [name] SET READ_WRITE.'
}
catch { Write-Fail $_.Exception.Message; throw }
finally { Stop-KitLog }
