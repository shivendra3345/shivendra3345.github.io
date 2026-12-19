# 08. What this kit covers, and what it does not

## Available in this kit
- A runbook for Microsoft's database-attach upgrade from SharePoint Server 2016 to Subscription Edition, from planning to decommissioning.
- Read-only inventory of the 2016 farm (build, servers, web applications and authentication, managed paths, AAMs, content databases, site collections, solutions, service applications, all databases).
- Pre-upgrade testing of every 2016 content database (`Test-SPContentDatabase`), with a CSV of findings.
- A prerequisites checker for new SE servers (OS, memory, disk, SQL Server settings, permissions, share access).
- Creation of the SE farm (PowerShell equivalent of the Configuration Wizard).
- Creation of claims-based Windows-authentication web applications, managed accounts and managed paths from a config file.
- Database backup (rehearsal and cutover with read-only), restore (with read-write), and verification of backups.
- Service application creation on restored databases: Business Data Connectivity, Managed Metadata, Secure Store, User Profile, and (optional, with care) Search administration.
- Test and attach of content databases in the right order, with upgrade-log summaries and a CSV report.
- A comparison of the new farm with the 2016 inventory (sites, subsites, storage, solutions, web applications, databases needing upgrade).
- A cutover run-sheet, rollback plan, troubleshooting table and checklist.

## Not covered (you do these by hand or with other tools)
- **Installing SharePoint SE** (Preparation Tool, Setup, cumulative updates, language packs) and **joining additional servers**: follow Microsoft's install guide. Script 11 only creates the farm.
- **Windows Server and SQL Server installation and tuning**, availability groups, clustering, TDE and backups of the new farm.
- **Certificates, IIS bindings, DNS, load balancers, Kerberos SPNs and delegation.**
- **Customizations**: this kit lists solutions but cannot install, test or port them.
- **Search topology** and the full re-crawl. The index is never copied.
- **Classic-mode authentication**: the kit does not script creating classic-mode web applications. It documents converting to claims on 2016 first.
- **Quota templates, web application policies, `web.config` changes, self-service site creation, outgoing e-mail per web application, farm settings.** Listed in doc 02 to be reapplied by hand.
- **Office Online Server, Project Server, Workflow Manager and other separate products.**
- **User Profile synchronisation** (set up Active Directory Import).
- **Hybrid configuration**, SharePoint Online, Microsoft 365 integration.
- **Not upgradeable by Microsoft:** the configuration database, Central Administration content, PowerPoint Broadcast sites.

## Test status (be honest with your stakeholders)
- Documents were written from Microsoft Learn pages (links in each document).
- **The PowerShell scripts have not been run against a real SharePoint farm or SQL Server by their author.** They were checked for balanced brackets and quotes only; no PowerShell parser or SharePoint environment was available. Expect to adjust parameters, account names, paths and sometimes cmdlet details for your environment. Use `-WhatIf` and rehearse.
- They use only cmdlets that are documented for SharePoint Server (and `System.Data.SqlClient` for SQL). They do not modify the 2016 farm, except `03-Backup-SourceDatabases.ps1 -SetReadOnly`, which sets databases read-only on purpose at the final copy.
- SQL and Windows Server version support changes: check Microsoft's requirements pages before buying or building.
