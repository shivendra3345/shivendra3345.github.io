# 01. Planning and prerequisites

Do all of this on, or about, the **2016 farm**. None of it changes content.

## 1. Take stock (script 01)
Run `scripts\01-Inventory-2016.ps1` on a 2016 server. It writes `inventory.json` and CSV files: servers, web applications and their authentication, managed paths, alternate access mappings, content databases (sites, size), every site collection, farm solutions, service applications and all databases. Keep `inventory.json`: script 40 compares the new farm with it at the end.

Also list by hand what the scripts cannot see: third-party products and their licences, scheduled tasks and PowerShell run by hand, custom `web.config` changes, IIS settings, certificates, SMTP relays, DNS names and load balancer settings, Kerberos SPNs, integration with other systems, and who the business owners are.

## 2. Patch the 2016 farm
All databases must be at **16.0.4351.1000 or higher**. Install the latest cumulative update you are allowed to use, run the Configuration Wizard on every server, and check `Get-SPContentDatabase | Select Name, NeedsUpgradeIncludeChildren` shows nothing waiting.

## 3. Find and fix problems before copying (script 02)
Run `scripts\02-Test-ContentDatabases-2016.ps1`. It runs `Test-SPContentDatabase` for each content database and writes `testdb-results.csv`. Typical findings:

| Finding | What to do |
|---|---|
| Missing feature, solution, web part or assembly | Find the owner. Reinstall the solution on the new farm, or remove the dependency from the content |
| Orphaned sites or webs | Remove or repair them (`Remove-SPSite -Identity ... ` after checking, or `stsadm -o deletesite`) |
| Site definitions that no longer exist | Replace with a supported template or migrate the content |
| Very large lists | Reduce or index them |
| Large recycle bins | Empty them (saves time and space) |

Delete what nobody needs before you copy. Less data means a shorter freeze window.

## 4. Authentication
SE content web applications use **claims-based** authentication. If a 2016 web application still uses **classic-mode** (Windows) authentication, **convert it on the 2016 farm first** and test:
```powershell
Convert-SPWebApplication -Identity "https://webapp.contoso.com" -To Claims -RetainPermissions -Force
```
The conversion cannot be reversed. Do it in a rehearsal first. Microsoft's upgrade page says that, because claims is the default in SE, you must use PowerShell to create a web application that uses Windows classic authentication. This kit does not script that case: converting to claims on 2016 beforehand avoids it. If you have a special reason to stay on classic mode, follow Microsoft's current article (links below).

## 5. Customizations
Everything custom must be installed on the new farm's front-end servers **before** you attach content: solutions (.wsp), custom site definitions, CSS and images in the file system, web parts and assemblies, web services, features, `web.config` modifications, InfoPath form templates (.xsn) and data connections (.udcx). A frequent cause of failure is a missing customization. `Get-SPSolution` and the `solutions.csv` from script 01 are your start. Ask each solution vendor whether the version is supported on SE. Solutions that run only in the 2013 or 2010 hive (older SharePoint 2010 workflows, for example) need review.

## 6. Plan the new environment
- **Servers:** supported Windows Server for SE is currently **2019, 2022 or 2025** (Desktop Experience or Server Core). Hardware minimums for a production farm server: 4 cores, 16 GB RAM, an 80 GB system drive and a second drive for logs and data. See Microsoft's requirements page for the current numbers.
- **SQL Server:** use a version SE supports (check Microsoft's *Software requirements for database servers for SharePoint Server Subscription Edition* page; 2019 or newer is expected). Set **max degree of parallelism = 1** on the instance that hosts SharePoint databases. Use a SQL alias or a name you can repoint later.
- **Topology:** mirror the 2016 roles (web, application, distributed cache, search) or simplify. A rehearsal farm can be a single server.
- **Accounts:** farm account, application pool accounts, service application accounts, search crawl account, and an account you will use for installing. All domain accounts; follow least privilege.
- **Names and certificates:** the new farm will use the **same URLs** as the old one at cutover. During rehearsals use a hosts-file entry or a temporary DNS name for testing. Obtain certificates for HTTPS sites.
- **Storage:** space for backups (compressed copies of every database), the restored databases, and the growth from the upgrade.
- **Network:** the backup share must be reachable from both SQL Servers; SQL service accounts need read/write on it.

## 7. Decide the cutover method
Cutover means: freeze 2016 (read-only), take the final copy, restore, attach, verify, switch DNS. Decide the window, who approves, how users are told, and the point of no return. Write the rollback plan (see `05-Testing-Cutover-and-Rollback.md`).

## 8. Checklist before you start building
- [ ] Inventory done and saved
- [ ] 2016 patched to at least 16.0.4351.1000
- [ ] `Test-SPContentDatabase` errors fixed or accepted
- [ ] Classic-mode web applications converted to claims
- [ ] Every customization listed and its SE-supported version found
- [ ] Servers, SQL, accounts, certificates, DNS plan agreed
- [ ] Rehearsal schedule and cutover window agreed

## References
- Upgrade process overview (SE): https://learn.microsoft.com/sharepoint/upgrade-and-update/overview-of-the-upgrade-process-subscription-edition
- System requirements (SE): https://learn.microsoft.com/SharePoint/install/system-requirements-for-sharepoint-subscription-edition
- Software requirements for database servers (SE): search the same section of Microsoft Learn
- Classic-mode authentication: https://learn.microsoft.com/en-us/SharePoint/security-for-sharepoint-server/create-web-applications-that-use-classic-mode-authentication
