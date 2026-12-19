# 04. Copy and attach the content databases

## 1. Which databases
Copy the **content databases** (`WSS_Content...`) and the **service application databases** you are upgrading (see doc 03). **Never copy** the farm configuration database or the Central Administration content database: upgrading them is not supported. List the names in `databasesToCopy` in `farm-config.json`.

## 2. Make the copies (script 03)
**Rehearsal** (production keeps running): `.\03-Backup-SourceDatabases.ps1 -ConfigPath ... -Verify`. This takes `COPY_ONLY, COMPRESSION, CHECKSUM` backups to `source.backupShare`.

**Final copy** (cutover): Microsoft's procedure sets the old farm and its databases to read-only, then copies.
1. Put the 2016 web applications in read-only or take them offline (a maintenance page, or `Set-SPSite -LockState ReadOnly` per site; or stop the web application at the load balancer).
2. `.\03-Backup-SourceDatabases.ps1 -ConfigPath ... -SetReadOnly -Verify`. It sets each content and service database to `READ_ONLY` (users are disconnected), backs it up and verifies the backup. Search databases are not set read-only.
3. If you must roll back: `ALTER DATABASE [name] SET READ_WRITE` on the 2016 SQL Server.

Before backing up, check each database for consistency errors (`DBCC CHECKDB`) and fix them. Keep the original backup files: never delete them until you have signed off.

**Permissions:** the account needs `db_owner` on the databases and rights to back up; the SQL Server service accounts need read/write on the share.

## 3. Restore on the new SQL Server (script 20)
```powershell
.\20-Restore-Databases.ps1 -ConfigPath ... -Only WSS_Content_Intranet_Root     # one first, as Microsoft advises
.\20-Restore-Databases.ps1 -ConfigPath ...                                      # then the rest
```
The script reads the logical file names from the backup, restores to the SQL default data and log folders (or `target.dataPath` and `target.logPath`) and then sets each database **read-write**. SharePoint **cannot upgrade a read-only database**. Add `-Overwrite` to replace an existing copy during rehearsals.

## 4. Service databases first
Do doc 03 now (script 21). Microsoft's order is: copy databases, upgrade service applications, then create web applications and attach content.

## 5. Check before attaching (every content database)
```powershell
Test-SPContentDatabase -Name WSS_Content_Intranet_Root -WebApplication https://intranet.contoso.com
```
`-WebApplication` is the SE web application that will host the sites. Fix errors; read warnings. A missing customization is the most common reason an upgrade fails or sites misbehave.

## 6. Attach (script 30)
```powershell
.\30-Test-And-Mount-ContentDatabases.ps1 -ConfigPath ... -Only WSS_Content_Intranet_Root -WhatIf
.\30-Test-And-Mount-ContentDatabases.ps1 -ConfigPath ... -Only WSS_Content_Intranet_Root
.\30-Test-And-Mount-ContentDatabases.ps1 -ConfigPath ...
```
It tests each database, runs `Mount-SPContentDatabase -Name ... -DatabaseServer ... -WebApplication ...`, reads the upgrade log summary and writes `reports\mount-summary.csv`.

Rules from Microsoft:
- Use **`Mount-SPContentDatabase`** (PowerShell). Attaching in Central Administration is not supported for the upgrade.
- If one web application has several content databases, attach the one with the **root site collection first**, then the others in any order. List them in that order in the config.
- For My Sites: attach the **My Site host** database before the My Site databases.
- **Do not create new site collections** in the web application until every database has been restored and attached.
- To run upgrades in parallel, use separate PowerShell windows and start them several minutes apart (this kit runs them one at a time, which is safer).
- The same site collection cannot be attached twice in one farm. To copy one site collection use `Backup-SPSite` and `Restore-SPSite`.
- The temporary content database created with each web application can be removed after you have attached the real ones.
- `-SkipSiteUpgrade` delays upgrading site collections until they are browsed (or you run `Upgrade-SPSite`). By default site collections are upgraded during the attach.

## 7. Check the upgrade
- **Central Administration → Upgrade and Migration → Check upgrade status**: shows each session, with error and warning counts.
- `Get-SPContentDatabase | ft Name, NeedsUpgradeIncludeChildren` should show `False` everywhere.
- Logs: `%COMMONPROGRAMFILES%\Microsoft Shared\web server extensions\16\LOGS` (the folder is "16" in SE too). `Upgrade-YYYYMMDD-HHMMSS-SSS-<GUID>.log` is the full log and `...-error.log` has the errors and warnings. Read the summary at the bottom of each file.
- Per site collection: `Get-SPSiteUpgradeSessionInfo -Site <url>`; site collection administrators can see *Site Settings → Site collection upgrade → Review Site Collection Upgrade Status*.

## 8. Site collections in SE
SE has no *compatibility mode* for site collections: there is one version and sites must be running the latest. A site collection is upgraded by the database attach (default), when first browsed (if you used `-SkipSiteUpgrade`), or manually with `Upgrade-SPSite` (a legacy option). Upgrade the **My Site host first, then My Sites**.

## 9. After attaching
- Run `40-Verify-Migration.ps1`.
- Remove temporary databases. Remove the default content database that each web application created if you did not reuse it.
- Run a **full search crawl** (doc 03).
- Take a backup of the new farm.

## References
- Copy databases to the new farm: https://learn.microsoft.com/en-us/sharepoint/upgrade-and-update/copy-databases-to-the-new-farm-for-upgrade-to-sharepoint-server-subscription-edition
- Upgrade content databases to SE: https://learn.microsoft.com/en-nz/sharePoint/upgrade-and-update/upgrade-content-databases-subscription-edition
- Upgrade a site collection (SE): https://learn.microsoft.com/sharepoint/upgrade-and-update/upgrade-a-site-collection-subscription-edition
- Verify upgrade for databases (SE): https://learn.microsoft.com/sharepoint/upgrade-and-update/verify-upgrade-for-databases-subscription-edition
