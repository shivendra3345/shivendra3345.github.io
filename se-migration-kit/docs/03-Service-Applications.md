# 03. Service applications

Microsoft lets you **upgrade** the databases of these service applications on the new farm: **Business Data Connectivity, Managed Metadata, Search, Secure Store and User Profile.** Do not use the Farm Configuration Wizard to enable them. All other service applications are created new in the normal way (the Configuration Wizard or PowerShell).

Order stated by Microsoft: start the service instances, create the service applications on the restored databases, create the proxies, and check the proxies are in the default group. **User Profile after Managed Metadata. Search after both.**

## 1. Before you start
- On 2016, record: the **Secure Store passphrase** (if unknown, refresh the key and back up the Secure Store database), the service application names, and the application pool accounts.
- Copy the service databases (script 03, then 20). Names in the sample config: `Managed Metadata Service_DB`, `Secure_Store_Service_DB`, `BDC_Service_DB`, `Profile DB`, `Social DB`, `Sync DB`, `Search_Service_Application_DB`. Use your own names.
- **Do not set the Search databases read-only** when copying them (Microsoft's copy page says so); the Search step is different, see below.
- Confirm each restored database is **read-write**.

## 2. Run it (script 21)
```powershell
.\21-Upgrade-ServiceApplications.ps1 -ConfigPath C:\SEKit\farm-config.json -Include BDC,MMS,SSS -WhatIf
.\21-Upgrade-ServiceApplications.ps1 -ConfigPath C:\SEKit\farm-config.json -Include BDC,MMS,SSS
.\21-Upgrade-ServiceApplications.ps1 -ConfigPath C:\SEKit\farm-config.json -Include UPA
```
What it does (the commands Microsoft documents):

| Service | Commands |
|---|---|
| Business Data Connectivity | `New-SPBusinessDataCatalogServiceApplication -Name ... -ApplicationPool $pool -DatabaseName ...` (the proxy is created and added to the default group for you) |
| Managed Metadata | `New-SPMetadataServiceApplication ...` then `New-SPMetadataServiceApplicationProxy ... -DefaultProxyGroup` |
| Secure Store | `New-SPSecureStoreServiceApplication ... -AuditingEnabled`, `New-SPSecureStoreServiceApplicationProxy ... -DefaultProxyGroup`, then `Update-SPSecureStoreApplicationServerKey -Passphrase ...` with the 2016 passphrase |
| User Profile | `New-SPProfileServiceApplication -ProfileDBName -SocialDBName -ProfileSyncDBName`, `New-SPProfileServiceApplicationProxy`, `Add-SPServiceApplicationProxyGroupMember` |

The script first starts the matching service instance on the server where you run it, checks the database exists and is read-write, and finishes by listing the proxies.

## 3. User Profile notes
Microsoft's procedure sets the Profile and Social databases read-only on the old farm before copying them. **SharePoint-hosted profile synchronization (the old synchronization service) is not available in current versions.** Use **Active Directory Import** and re-check profile properties, audiences and My Site settings after the upgrade.

## 4. Search: plan this separately
The search index is **never** carried over. What you can carry over is the Search Administration database (settings, content sources, scopes).
1. On 2016: pause the search service application, copy the Search Administration database (do not set it read-only), restore it on SE:
   `Suspend-SPEnterpriseSearchServiceApplication -Identity $ssa` (2016), then on SE:
   `Restore-SPEnterpriseSearchServiceApplication -Name ... -ApplicationPool $pool -DatabaseName ... -DatabaseServer ... -AdminSearchServiceInstance $inst`.
2. Create the proxy and add it to the default group; resume with `$ssa.ForceResume(0x02)`.
3. Build the search topology (components, index location) for your size.
4. After the content databases are attached, run a **full crawl** of every content source. Until it finishes, search results are empty or incomplete.
5. If you use a partitioned Links database, Microsoft documents `Move-SPEnterpriseSearchLinksDatabases`.
Script 21 has a `-Include Search` option for steps 1 and 2 on the new farm. **Treat it as a starting point and read Microsoft's Search section first.** Rebuilding search from scratch (new Search Service Application and re-crawl) is a legitimate, often simpler, choice if you do not need to keep the old settings.

## 5. Check
- Central Administration → Application Management → Manage service applications: each service shows *Started*.
- Open each service application's management page (term store, BDC models, Secure Store target applications, profile properties).
- Test a Secure Store target application that uses a stored credential and a BDC external list if you use them.
- `Get-SPServiceApplicationProxy` and `(Get-SPServiceApplicationProxyGroup -Default).Proxies` show each proxy in the default group.

## References
- Upgrade service applications to SE: https://learn.microsoft.com/sharepoint/upgrade-and-update/upgrade-service-applications-to-sharepoint-server-subscription-edition
- Overview of the services upgrade process: https://learn.microsoft.com/en-us/sharepoint/upgrade-and-update/overview-of-the-services-upgrade-process-subscription-edition
