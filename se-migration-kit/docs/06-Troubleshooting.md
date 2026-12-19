# 06. Troubleshooting

Start with the logs: the kit's own (`logs\`), the upgrade logs in `%COMMONPROGRAMFILES%\Microsoft Shared\web server extensions\16\LOGS`, the ULS logs, and the Windows event log.

| Symptom | Likely cause | What to do |
|---|---|---|
| `Mount-SPContentDatabase` fails with a version message | Database below 16.0.4351.1000 | On 2016 install the latest update and run the wizard; take a new copy |
| "database is read-only" / cannot upgrade | Database restored read-only | `ALTER DATABASE [x] SET READ_WRITE` (script 20 does it) |
| `Test-SPContentDatabase` shows *MissingFeature / MissingSetupFile / MissingAssembly / MissingWebPart* | Customization not installed on SE | Install the solution on every front-end server, deploy it, test again |
| *SiteOrphan / ConfigurationOrphan* | Orphaned site or web | Repair or remove on the 2016 farm and recopy; or accept after review |
| Attach is very slow | Large database, slow storage or many sites | Rehearse to measure; run several attaches in parallel windows started minutes apart; move the data files to faster storage; shrink content first |
| Attach says the site collection already exists | Same site attached twice, or a site created by hand in the web application | Never create site collections before attaching; use `Backup-SPSite` / `Restore-SPSite` for single sites |
| Users see "access denied" for everyone | Wrong authentication provider or user-policy mismatch | Check the web application's authentication provider and policies against the 2016 farm; check claims conversion |
| Secure Store: "The key is not set" / credentials fail | Wrong passphrase | Run `Update-SPSecureStoreApplicationServerKey` with the 2016 passphrase; if unknown, refresh the key on 2016 and recopy |
| Search returns nothing | Index is empty | Build the topology and run a full crawl of every content source |
| Profile properties missing, sync not running | Old sync service is not part of current versions | Use Active Directory Import; recheck properties and audiences |
| Workflows missing or stopped | Workflow Auto Cleanup timer job difference, or missing workflow platform | Match the timer job to 2016; review SharePoint 2013 workflow platform and third-party engines |
| Browsing a restored site gives HTTP 500 | Missing customization, web.config difference, or certificate/binding problem | Compare the web.config, installed solutions and IIS bindings with the 2016 farm; read the ULS log with the correlation ID |
| Kerberos prompts or double hops fail | SPNs and delegation not moved | Recreate SPNs for the new service accounts and host names at cutover |
| Upgrade log shows warnings only | Often expected (obsolete features, 2010-era elements) | Read each; decide per item; keep the log with the project records |

## Useful commands
```powershell
Get-SPContentDatabase | ft Name, WebApplication, CurrentSiteCount, NeedsUpgradeIncludeChildren
Get-SPSiteUpgradeSessionInfo -Site https://intranet.contoso.com/sites/x
Get-SPSolution | ft Name, Deployed, ContainsWebApplicationResource
Get-SPServiceApplication | ft DisplayName, TypeName, Status
Get-SPLogEvent -StartTime (Get-Date).AddMinutes(-30) | ? { $_.Level -eq 'Unexpected' } | select -First 20
```

## When to stop and ask
Stop and get help (a Microsoft support case or your SharePoint partner) if a content database fails to attach twice for the same reason you cannot explain, if data looks missing, or before you do anything on the 2016 production databases other than setting them read-write again.
