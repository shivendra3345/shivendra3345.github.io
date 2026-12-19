# 00. Overview and approach

## 1. The supported path
Microsoft supports upgrading to SharePoint Server Subscription Edition from **SharePoint Server 2016 (RTM or later) and SharePoint Server 2019** using the **database-attach** method. There is no in-place upgrade from 2016.

**Minimum build:** every database must be at version **16.0.4351.1000 or higher**, otherwise the upgrade to SE is blocked. Patch the 2016 farm and run the Configuration Wizard (or `PSConfig`) on it first. SharePoint 2013 is not a supported starting point: upgrade it to 2016 or 2019 first.

## 2. The four stages (Microsoft)
| Stage | What happens | Kit |
|---|---|---|
| 1. Create the SE farm | Install SE on new servers, configure farm settings, test. Set the 2016 farm to read-only when you copy for real | scripts 10, 11, 12; doc 02 |
| 2. Copy databases | Back up content and service databases from the 2016 SQL Server, restore on the new one, set read-write | scripts 03, 20; doc 04 |
| 3. Upgrade services and content | Start service instances, create service applications on the copies, create web applications, install customizations, attach and upgrade content databases | scripts 21, 12, 30; docs 03, 04 |
| 4. Site collections | Upgrade My Site host, then My Sites; other site collections upgrade with the content database or when first browsed | doc 04 |

## 3. What is carried over and what is not
**Carried over by the attach:** content (sites, lists, libraries, files, versions, permissions, workflows' data), Managed Metadata, Business Data Connectivity, Secure Store, User Profile databases (through the services upgrade), Search *administration* settings.
**Not carried over:** the farm configuration database and Central Administration content, server-side customizations (you install them), IIS and web.config settings, certificates, farm settings (e-mail, blocked file types and so on), the search index (you re-crawl), PowerPoint Broadcast sites (cannot be upgraded), anything that depends on removed features.
See `08-What-Is-and-Is-Not-Covered.md` for the full list for this kit.

## 4. Why a new farm is good news
The 2016 farm is never modified (apart from setting databases read-only at the final copy), so you can rehearse as often as you like and roll back by switching DNS.

## 5. Typical project shape (adapt the durations to your size)
1. **Plan and clean up** (inventory, patch 2016, remove what you do not need, fix `Test-SPContentDatabase` errors).
2. **Build** the SE environment and install customizations.
3. **Rehearse** with a copy of production (copy, restore, upgrade, test). Time every step. Repeat until it is smooth.
4. **Cut over** in a planned window: freeze 2016, final copy, attach, verify, switch DNS.
5. **Support and decommission** after a safety period.

## 6. Roles
SharePoint farm administrator, SQL Server DBA, network/DNS and certificate owner, Active Directory administrator (service accounts), an application owner who tests, and a project manager. A small farm can be done by one person; the work is the same.

## 7. References (Microsoft Learn)
- Overview of the upgrade process to SharePoint Server Subscription Edition: https://learn.microsoft.com/sharepoint/upgrade-and-update/overview-of-the-upgrade-process-subscription-edition
- Upgrade databases from SharePoint Server 2019 and 2016 to SE: https://learn.microsoft.com/sharepoint/upgrade-and-update/upgrade-databases-subscription-edition
