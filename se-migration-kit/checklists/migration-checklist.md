# Migration checklist: SharePoint 2016 to Subscription Edition

## A. Plan (2016 farm)
- [ ] Project owner, DBA, farm admin, network, AD, testers named
- [ ] 01 inventory run; `inventory.json` saved
- [ ] 2016 patched to at least 16.0.4351.1000; Configuration Wizard run on all servers
- [ ] 02 database tests run; errors fixed; warnings reviewed
- [ ] Classic-mode web applications converted to claims and tested
- [ ] Customizations listed; SE-supported versions confirmed
- [ ] Unneeded content removed; recycle bins emptied
- [ ] Secure Store passphrase and service account list recorded
- [ ] Cutover window, rollback plan, communications agreed

## B. Build (new farm)
- [ ] Windows Server (2019/2022/2025) and a supported SQL Server installed and patched; MAXDOP = 1
- [ ] 10 prerequisites check passes on every SharePoint server
- [ ] Preparation Tool, Setup, language packs, latest cumulative update
- [ ] Farm created (11 or the wizard); other servers joined; roles and services started
- [ ] Farm settings reapplied (e-mail, blocked file types, Workflow Auto Cleanup, logging, antivirus)
- [ ] Customizations installed on every front-end server
- [ ] Certificates imported; IIS bindings planned

## C. Copy and upgrade (rehearsal, then production)
- [ ] 03 backups (rehearsal: COPY_ONLY; cutover: -SetReadOnly), verified
- [ ] 20 restore: one database first, then the rest; all read-write
- [ ] 21 service applications created on the restored databases; proxies in the default group
- [ ] 12 web applications created (same URL and authentication); managed paths; solutions deployed
- [ ] 30 Test-SPContentDatabase clean; Mount-SPContentDatabase (root database first; My Site host first)
- [ ] Check upgrade status: no errors; logs read; `NeedsUpgradeIncludeChildren` is False
- [ ] Temporary databases removed; no site collections created by hand
- [ ] Full search crawl complete

## D. Verify
- [ ] 40 verification report clean
- [ ] Technical checks (timer jobs, logs, search, services, alerts, workflows, forms)
- [ ] User acceptance testing signed off; defects closed
- [ ] Rehearsal timings recorded; freeze window agreed

## E. Cutover
- [ ] Freeze announced; 2016 read-only
- [ ] Final backup with -SetReadOnly; verified; restored
- [ ] Services, web applications, content attached; verification run
- [ ] DNS / load balancer switched; certificates valid; SPNs updated
- [ ] Search crawling; smoke tests passed
- [ ] Go-live announced

## F. After
- [ ] Monitoring and backups on the new farm
- [ ] Week-one review; verification re-run
- [ ] 2016 kept read-only for the agreed period; final backups archived
- [ ] 2016 servers and licences retired; documentation updated
