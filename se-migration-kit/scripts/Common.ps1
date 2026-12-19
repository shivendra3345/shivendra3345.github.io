# Shared helpers for the SharePoint 2016 -> Subscription Edition migration kit.
# Dot-source this file from the other scripts:  . "$PSScriptRoot\Common.ps1"
# Windows PowerShell 5.1 (the SharePoint Management Shell). No extra modules are needed.

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$script:KitLogStarted = $false

function Start-KitLog {
    param([Parameter(Mandatory)][string]$Name)
    $dir = Join-Path (Split-Path -Parent $PSScriptRoot) 'logs'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $file = Join-Path $dir ('{0}-{1:yyyyMMdd-HHmmss}.log' -f $Name, (Get-Date))
    try { Start-Transcript -Path $file -Append | Out-Null; $script:KitLogStarted = $true } catch { Write-Host "Could not start a log file: $($_.Exception.Message)" -ForegroundColor Yellow }
    Write-Host "Log file: $file"
    return $file
}

function Stop-KitLog {
    if ($script:KitLogStarted) { try { Stop-Transcript | Out-Null } catch { } $script:KitLogStarted = $false }
}

function Write-Step { param([string]$Message) Write-Host ('[{0:HH:mm:ss}] {1}' -f (Get-Date), $Message) -ForegroundColor Cyan }
function Write-Ok   { param([string]$Message) Write-Host ('[{0:HH:mm:ss}]   OK    {1}' -f (Get-Date), $Message) -ForegroundColor Green }
function Write-Warn { param([string]$Message) Write-Host ('[{0:HH:mm:ss}]   WARN  {1}' -f (Get-Date), $Message) -ForegroundColor Yellow }
function Write-Fail { param([string]$Message) Write-Host ('[{0:HH:mm:ss}]   FAIL  {1}' -f (Get-Date), $Message) -ForegroundColor Red }

function Test-IsAdministrator {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Assert-Administrator {
    if (-not (Test-IsAdministrator)) { throw 'Run this script from an elevated (Run as administrator) SharePoint Management Shell.' }
}

function Read-KitConfig {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { throw "Config file not found: $Path. Copy config\farm-config.sample.json to a new file and edit it." }
    $cfg = Get-Content -Raw -LiteralPath $Path | ConvertFrom-Json
    foreach ($section in 'source', 'target', 'farm') {
        if (-not ($cfg.PSObject.Properties.Name -contains $section)) { throw "The config file has no '$section' section." }
    }
    return $cfg
}

function Add-SharePointSnapin {
    if (-not (Get-PSSnapin -Name Microsoft.SharePoint.PowerShell -ErrorAction SilentlyContinue)) {
        Add-PSSnapin -Name Microsoft.SharePoint.PowerShell -ErrorAction Stop
    }
}

function ConvertTo-SqlName { param([string]$Name) return '[' + $Name.Replace(']', ']]') + ']' }
function ConvertTo-SqlText { param([string]$Text) return "N'" + $Text.Replace("'", "''") + "'" }

# Runs T-SQL with Windows authentication through System.Data.SqlClient (present with Windows PowerShell).
# -NonQuery returns nothing; otherwise returns the first result set as an array of rows.
function Invoke-KitSql {
    param(
        [Parameter(Mandatory)][string]$Server,
        [Parameter(Mandatory)][string]$Query,
        [string]$Database = 'master',
        [switch]$NonQuery,
        [int]$TimeoutSeconds = 0
    )
    $cs = 'Server={0};Database={1};Integrated Security=SSPI;Connect Timeout=30;Application Name=SE-Migration-Kit' -f $Server, $Database
    $conn = New-Object System.Data.SqlClient.SqlConnection($cs)
    try {
        $conn.Open()
        $cmd = $conn.CreateCommand()
        $cmd.CommandText = $Query
        $cmd.CommandTimeout = $TimeoutSeconds
        if ($NonQuery) { [void]$cmd.ExecuteNonQuery(); return }
        $table = New-Object System.Data.DataTable
        $adapter = New-Object System.Data.SqlClient.SqlDataAdapter($cmd)
        [void]$adapter.Fill($table)
        return ,@($table.Rows)
    }
    finally { $conn.Dispose() }
}

function Confirm-KitAction {
    param([Parameter(Mandatory)][string]$Message, [switch]$Force)
    if ($Force) { return $true }
    $answer = Read-Host "$Message (type YES to continue)"
    return ($answer -ceq 'YES')
}

function Get-DatabaseListFromConfig {
    # Returns the content database entries in the configured order (the one with the root site collection first).
    param([Parameter(Mandatory)]$Config)
    if (-not ($Config.PSObject.Properties.Name -contains 'contentDatabases') -or @($Config.contentDatabases).Count -eq 0) {
        throw "The config file has no 'contentDatabases' list."
    }
    return @($Config.contentDatabases)
}
