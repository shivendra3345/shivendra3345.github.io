# 07. Using LOOP Migrate alongside the database-attach upgrade

The database-attach upgrade is Microsoft's route for moving a whole 2016 farm to SE. **LOOP Migrate** is a separate Windows program that copies content between sites through SharePoint's APIs. It is not part of Microsoft's procedure and it does not replace it. Where it helps:

| Situation | Why LOOP Migrate |
|---|---|
| Only some sites move, or the new farm has a different structure | It copies chosen lists and libraries, with a dry run and a pilot copy |
| You want to clean up as you move | Excludes, name clean-up, and an assessment of what will not copy cleanly |
| Changes made on 2016 after you took the final copy | Re-run copies only what changed (incremental) |
| Rollback or "copy back" of work done on the new farm | Copy a list or library back to a 2016 site |
| 2016 to SharePoint **Online** instead of SE | Sources 2013, 2016, 2019 and SE, target SharePoint Online |
| File shares, Google Drive, Dropbox, Box, CSV, Excel and SQL tables into SharePoint | New sources in version 1.1 |

## Using it for a 2016 to SE content copy
- Source `platform: "onprem"`, `compat: "legacy"` (2013 and 2016 can only be sources); target `platform: "onprem"` pointing at SE (`compat: "modern"`).
- NTLM sign-in on both sides, passwords in environment variables. People are mapped as Windows claims (`targetDomain`, `targetWindowsUsers`).
- Create the target site first. Run `preflight`, `assess`, `dryrun`, `pilot`, `full`, `validate`.
- Pages are copied as files (no modern Site Pages API on a server target). Workflows and Power Automate flows are not copied.
- This path has been tested only against simulated servers. Pilot it.

## Download
The installer (Windows) is on https://spsolutions.tech in the LOOP Migrate section. Assessments, reports and dry runs need no licence key; copying needs a key (ask hello@spsolutions.tech).

## When not to use it
If the goal is "everything in the farm, exactly as is, including workflows, web parts, page layouts and settings carried in the database", use the database-attach upgrade. A content copy cannot carry what lives only in the databases and farm configuration.
