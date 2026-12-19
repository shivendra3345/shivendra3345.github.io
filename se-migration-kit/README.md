# SharePoint 2016 to Subscription Edition: Migration Kit

A runbook, PowerShell scripts, a configuration template and checklists for upgrading **SharePoint Server 2016** to **SharePoint Server Subscription Edition (SE)** the way Microsoft recommends: a **database-attach upgrade** into a new SE farm.

Published by SP Solutions (https://spsolutions.tech). Version 1.0.

> **Read this first**
> - The scripts and documents were written from Microsoft's published guidance. **The scripts have not been run against a real SharePoint farm by their author.** Rehearse the whole procedure on a copy of your data in a test environment before you touch production, and read every script before you run it. Most scripts support `-WhatIf`.
> - Provided as is, with no warranty. You are responsible for your backups, your change control and your production environment.
> - Check Microsoft's current pages (links at the end of each document) for supported Windows Server and SQL Server versions and for any change since this kit was written.

## What Microsoft's approach is, in one paragraph
You do **not** upgrade the 2016 servers in place. You build a **new** SE farm, copy the 2016 content and service databases to the new SQL Server (read-only copies, then restore), upgrade the service applications, create matching web applications, install every customization, then **attach** the content databases, which upgrades them. The 2016 farm stays untouched until you are sure, so rollback is a DNS change. Configuration and Central Administration content databases are never copied.

## What is in the kit

| Folder | Contents |
|---|---|
| `docs/` | The runbook, in the order you do things (start with `00-Overview-and-Approach.md`) |
| `scripts/` | PowerShell scripts for each stage, with `Common.ps1` helpers and `00-Run-Order.txt` |
| `config/` | `farm-config.sample.json`: copy to `farm-config.json` and edit. It contains no passwords |
| `checklists/` | `migration-checklist.md`: a tick-list for the whole project |

## How to use it
1. Read `docs/00-Overview-and-Approach.md` and `docs/08-What-Is-and-Is-Not-Covered.md`.
2. Run the inventory and database tests on the 2016 farm (scripts 01 and 02). Fix what they find.
3. Build the SE farm and the supporting pieces (docs 02, scripts 10 to 12).
4. Copy the databases, upgrade the service applications, attach the content databases (docs 03 and 04, scripts 20, 21, 30).
5. Verify, test with users, rehearse, then cut over (docs 05, script 40).
6. Keep `docs/06-Troubleshooting.md` open while you work.

Run PowerShell scripts from an elevated **SharePoint Management Shell** (Windows PowerShell 5.1) on a farm server. Each script writes a log to `logs\`.

## Optional: LOOP Migrate
For work that the database-attach upgrade does not do (moving only part of the content, restructuring, a copy of changes after cutover, moving to SharePoint Online), see `docs/07-Using-LOOP-Migrate-Alongside.md`. The LOOP Migrate installer is available from https://spsolutions.tech.

## Support
Provided as is, free of charge, with no warranty. Questions: hello@spsolutions.tech.
