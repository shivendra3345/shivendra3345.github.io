# 02. Build the Subscription Edition farm

Everything here happens on the **new** servers. Use a rehearsal farm first; keep the same steps for production.

## 1. Prepare Windows and SQL Server
1. Install a supported Windows Server, join the domain, apply updates, set the time zone and a static address.
2. Install the SQL Server version SE supports. Set **max degree of parallelism = 1** (`sp_configure 'max degree of parallelism', 1; RECONFIGURE;`). Give the setup account `dbcreator` and `securityadmin` (or `sysadmin`) for installation.
3. Run `scripts\10-Check-Prerequisites-SE.ps1 -ConfigPath ...\farm-config.json` on each SharePoint server. It reports PASS/WARN/FAIL for the operating system, memory, disk, the SQL Server connection and its settings, and the backup share. It does not replace Microsoft's requirements pages.

## 2. Install SharePoint Server Subscription Edition
1. Run Microsoft's **SharePoint Products Preparation Tool** (it installs the required software, including the Visual C++ 2015-2022 x64 runtime). Restart when asked, and run it again until it finishes.
2. Run **Setup** (`setup.exe`) and enter the product key.
3. Install **language packs** if you use them.
4. Install the latest **cumulative update** for SE. Install it on every server before running the Configuration Wizard.

## 3. Create the farm
Choose one:
- **Configuration Wizard** (Microsoft's path): run the SharePoint Products Configuration Wizard, *Create a new server farm*, enter the SQL Server, farm account and passphrase, pick the server role and the Central Administration port.
- **Script**: `scripts\11-New-SEFarm.ps1 -ConfigPath ...\farm-config.json -WhatIf`, then without `-WhatIf`. You will be asked for the farm account credentials and the passphrase (or set the environment variable named in `farm.passphraseEnv`). It runs `New-SPConfigurationDatabase` and the initialisation commands.

**Keep the passphrase safe.** You need it to add servers.

Then join the other servers (Configuration Wizard, *Connect to an existing farm*), start the service instances each server should run, and set up the distributed cache and search roles you planned.

## 4. Reapply farm settings by hand (Microsoft)
These are not part of the databases you copy:
- Outgoing and incoming e-mail settings, and the farm administrators group
- Blocked file types
- The **Workflow Auto Cleanup** timer job: set it to match the 2016 farm. If it was disabled on 2016 and is enabled on the new farm you may lose workflow associations.
- Diagnostic logging, usage and health data collection, antivirus settings, farm-level timer job schedules
- Alternate access mappings or host names you will use
- SSL certificates (import and bind them in IIS)

## 5. Install every customization
Install the farm solutions, fonts, third-party products, language packs and custom files that the 2016 farm used, **before** any content database is attached. Deploy each solution (`Add-SPSolution`, `Install-SPSolution`) to the right web applications after they exist (next step), then check with `Get-SPSolution`.

## 6. Create the web applications
Microsoft's order puts web application creation after the service application database upgrade, but before attaching content. For each web application on 2016 create one on SE with the **same name, port, host header, URL and authentication method**, and recreate managed paths, quota templates, e-mail settings, self-service site creation and web application policies. Create the `/personal` managed path on the My Site host web application.

`scripts\12-New-WebApplications.ps1 -ConfigPath ... -WhatIf` creates claims-based Windows-authentication web applications, each with a temporary content database (delete these after attaching the real ones), registers managed accounts and creates managed paths. It does not create site collections: do not create any in these web applications; attach the databases instead.

**Run script 21 (service applications) before script 12**, following Microsoft's order, unless you are only rehearsing.

## 7. Test the empty farm
Browse Central Administration, create a throw-away site collection in a **test** web application (not the ones you will attach into), check that search, e-mail and timer jobs work, then remove it.

## References
- Create the SE farm for a database attach upgrade: https://learn.microsoft.com/en-in/sharePoint/upgrade-and-update/create-the-sharepoint-server-subscription-edition-farm-for-a-database-attach-upgrade
- Install overview for SE: https://learn.microsoft.com/en-nz/sharePoint/install/install-overview-spserver-se
