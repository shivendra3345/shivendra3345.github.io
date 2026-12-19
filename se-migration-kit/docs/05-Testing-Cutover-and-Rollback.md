# 05. Testing, cutover and rollback

## 1. Test on the rehearsal farm
Use a hosts-file entry on test PCs, or a temporary DNS name, to browse the new farm with the production URL while the old farm stays live.

**Technical checks**
- [ ] `40-Verify-Migration.ps1` reports no differences (sites, subsites, storage, solutions, web applications)
- [ ] Check upgrade status shows no errors that matter; every warning understood
- [ ] Timer jobs run; no persistent errors in the ULS logs or the Windows event log
- [ ] Search: full crawl complete, results correct, permissions trimmed correctly
- [ ] Managed Metadata terms visible; Secure Store credentials work; BDC external lists load; profiles and audiences correct
- [ ] Alerts, e-mail enabled lists, workflows, InfoPath forms, Office document open/save (Office Online Server is a separate product; connect it if you use it)
- [ ] Antivirus, backups and monitoring set up on the new farm

**People checks**
- [ ] Representative users from each department sign in and do their normal work
- [ ] Permissions spot checks: someone who should not see a site cannot; owners can manage
- [ ] Documents with versions and metadata open; large libraries browse acceptably; views and filters work
- [ ] Mobile and external access (if any)

Record every defect, its cause and its fix. Re-rehearse after fixing until a full run needs no manual surprises.

## 2. Time the cutover
During rehearsal write down how long each step takes: freeze, backup, copy, restore, service upgrade, each attach, verification, crawl. That gives the length of the freeze window and tells you how to split databases or run parallel attaches.

## 3. Cutover run-sheet
| # | Step | Owner | Done |
|---|---|---|---|
| 1 | Announce the freeze; confirm change approval | PM | |
| 2 | Last rehearsal-to-production differences checked (solutions, settings, certificates) | Farm admin | |
| 3 | Put the 2016 web applications read-only or offline | Farm admin | |
| 4 | `03-Backup-SourceDatabases.ps1 -SetReadOnly -Verify` | DBA | |
| 5 | Restore on the SE SQL Server (`20-Restore-Databases.ps1 -Overwrite`) | DBA | |
| 6 | Service applications (`21-Upgrade-ServiceApplications.ps1`) | Farm admin | |
| 7 | Web applications exist; solutions deployed | Farm admin | |
| 8 | Attach content (`30-Test-And-Mount-ContentDatabases.ps1`); read the logs | Farm admin | |
| 9 | `40-Verify-Migration.ps1`; smoke test with testers (hosts file) | Testers | |
| 10 | Switch DNS / load balancer to the SE farm; check certificates | Network | |
| 11 | Start the full crawl; confirm search results | Farm admin | |
| 12 | Announce go-live; monitor | PM | |
| 13 | Keep the 2016 farm read-only for the safety period | Farm admin | |

## 4. Rollback
The 2016 farm was never changed except that its databases were set read-only. If the new farm is not acceptable:
1. Point DNS or the load balancer back to the 2016 farm.
2. On the 2016 SQL Server: `ALTER DATABASE [name] SET READ_WRITE` for each database you froze.
3. Take the 2016 web applications out of read-only, and tell users.
4. Anything users created on the new farm after go-live is **not** on the old one. Decide in advance how long you will allow before rolling back is no longer practical, and how you would copy that work back (LOOP Migrate can copy lists and libraries to another site).

## 5. After go-live
- Daily checks for the first week: upgrade/health analyser, event logs, search, timer jobs.
- Re-run `40-Verify-Migration.ps1` after a week.
- Decommission the 2016 servers only after the agreed period and after final backups; keep the final database backups for your retention policy.
- Document the new environment, accounts, certificates and the patch routine (Microsoft ships SE updates on a regular schedule).
