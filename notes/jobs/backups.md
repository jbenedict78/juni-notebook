# Job: off-box backups and failure alerts

- **Goal:** a weekly copy of the HA and Juni backups that lives off the X220, a monthly offline copy, and backup failures that reach Josh's phone.
- **Scope:** plan only. No changes by Juni. Josh does every step by hand. (Josh, 2026-11-25; first suggested by Sage, given to Juni by Josh in session.)
- **Decision (Josh, 2026-11-25):** option A on Sundays at 19:00, plus option B monthly, with the Healthchecks alert. Sage suggested this after she pointed out that Josh's PC is the laptop that drops off the network in standby, so a 02:00 or 03:30 copy to it would fail most nights. Josh approved it in session ("Permission granted"). See `decisions.md`.
- **Changes:** none by Juni. The steps Josh will do by hand are below.
- **How to undo:** each part has its own undo, listed under its steps.
- **Result:** plan written 2026-11-25 and updated with Josh's choice. Nothing checked against the server: `juni-pve backups` returned `error: cannot reach the broker (PermissionError)`. Sage says this is expected for now: juni-pve runs inside Juni's sandbox, which cannot reach the broker, and Proxmox has no broker token yet. The fix is in Sage's cycle 2 spec. Inferred, not checked.

## Today (Josh's description, not checked)

- Proxmox backs up HA and Juni every night at 02:30 to the X220's own second SSD.
- It keeps 7 daily and 4 weekly backups.
- Nothing leaves the X220. The NAS is down.
- Failure alerts go to root's local mail on the X220, which nobody reads.
- Proxmox VE version: 9.2.32, updated 11-20 (from Sage, not checked by Juni).

## Risk

1. Every backup lives in the same laptop as the thing it protects, so if the X220 is lost, stolen, burnt, or the second SSD fails, HA and Juni are gone along with all 11 copies.
2. A failed or skipped backup sends its only alert to root's local mail, so it could fail for weeks without anyone knowing.

## Options considered

- **A. SMB share on Josh's PC.** Chosen, Sundays 19:00. Josh's PC is a laptop that drops off the network in standby, so the job runs at a time Josh is usually at it.
- **B. USB disk plugged in once a month.** Chosen as the offline copy that ransomware and mistakes cannot reach.
- **C. Encrypted copy to cloud storage (rclone, for example Backblaze B2).** Not chosen for now. It is the only option that survives fire or theft of both machines. Worth revisiting later.

## Alerts

Healthchecks.io, which Josh already uses for the watchdog, with alerts to its Telegram bot plus email. A missing ping alerts too, so this also catches a dead X220.

| Check | Pinged by | Period | Grace |
|---|---|---|---|
| `x220-backups-nightly` | nightly 02:30 job | 1 day | 3 hours |
| `x220-offbox-weekly` | Sunday 19:00 job to the PC | 7 days | 1 day (in case the PC is off one Sunday evening, you get a nudge Monday evening) |
| `x220-usb-monthly` | the monthly USB job | 31 days | 3 days (doubles as a reminder to plug in the disk) |

Proxmox VE 9 also has built-in notifications (Datacenter, Notifications) with SMTP, Gotify and webhook targets. These are optional, on top of Healthchecks: they say why a job failed, but they stay silent if the box is dead.

Not juni-tell and not Sage's Telegram host: Juni runs on the X220 and is backed up by these jobs, so Juni cannot be the alarm for them.

Each Healthchecks ping URL works like a password. Keep them in a root-only file on the host, never in this repo.

## Steps for Josh, by hand

### 0. Before you start

- In Proxmox, run Backup now for HA and Juni to the second SSD, so you have a fresh copy before you touch anything.
- Check the version (top bar or `pveversion`) and tell Juni what it says, so the note has a checked number.

### 1. Share on the PC (option A, Windows 11)

Written from general Windows 11 knowledge, not checked on your PC.

1. Make a local user just for this. In Terminal (Admin): `net user x220backup * /add`. It asks for a password: use a long one and keep it in your vault. This works on Home and Pro alike. Then hide it from the sign-in screen if you like. Not your own login, and not a Microsoft account.
2. Make the folder, for example `C:\x220-backups` (or another drive with room for about 4 weekly copies of HA plus Juni).
3. Right-click the folder, then Properties, Sharing, Advanced Sharing. Tick "Share this folder", share name `x220-backups`. In Permissions, remove Everyone and add `x220backup` with Change and Read.
4. On the Security tab, give `x220backup` Modify on the folder.
5. Make sure your home Wi-Fi or Ethernet is set to Private network (Settings, Network and internet, your connection, Network profile type: Private), or Windows blocks file sharing.
6. On Sunday evenings, be at the PC, or set Settings, System, Power and battery, "When plugged in, put my device to sleep after" to a value long enough to cover 19:00.
7. Undo: stop sharing the folder, then `net user x220backup /delete` in Terminal (Admin). The files stay until you delete them.

### 2. Storage and weekly job in Proxmox (option A)

1. Datacenter, Storage, Add, SMB/CIFS. ID `pc-share`, server = the PC's house address, share = the folder, user `x220backup`, content: Backup only.
2. Datacenter, Backup, Add. Nodes: the X220. Storage: `pc-share`. Schedule: `sun 19:00`. Selection: HA and Juni. Mode: snapshot. Compression: zstd. Retention: keep-weekly 4 (or keep-last 4).
3. Undo: delete the weekly job, then Datacenter, Storage, remove `pc-share` (removing storage does not delete files on the PC).

### 3. Monthly USB copy (option B)

1. Pick a USB disk used only for this. Format it once on the X220 (ext4) and label it, for example `x220usb`. Formatting wipes the disk, so check it is the right one.
2. Add it as a Directory storage in Proxmox, for example `usb-monthly`, with content Backup and "is mountpoint" set so Proxmox will not write to the internal disk when the USB disk is unplugged.
3. Once a month: plug it in, mount it, then Backup now for HA and Juni to `usb-monthly`. Wait for both to finish OK, then unmount, unplug, and keep the disk away from the X220. If the hook script is set in `/etc/vzdump.conf` (step 5), Backup now runs it too, and it pings `x220-usb-monthly` by itself.
4. Retention on the USB storage: keep-last 3 (about three months).
5. Undo: stop doing it. Remove the `usb-monthly` storage entry if you want the clutter gone.

### 4. Healthchecks

1. Make the three checks in the table above, with alerts going to the Telegram bot and email you already use.
2. Copy their ping URLs into a root-only file on the X220, for example `/etc/vzdump-hc.conf`, mode 600. Never into this repo.

### 5. Hook script (pings Healthchecks)

Draft: `scripts/vzdump-hc-hook.sh`. Tests: `scripts/test-vzdump-hc-hook.sh`, with 11 cases, a fake curl and no network, plus two positive controls (broken copies that must be caught). It picks the check by the job's storage ID, so one script serves all three jobs. A failed guest is reported as a failure even if STOREID is missing in `backup-abort` (fix after Sage's review). Known limit: two jobs running at once can mix up failures. Jobs to the same storage share one marker. And in the fallback case (STOREID missing in `backup-abort`), the `none.failed` marker is shared by all jobs, so even jobs to different storages can clear or inherit each other's failure. Not expected: the schedules do not overlap, and vzdump is believed to run one job at a time per node (not checked). (Josh spotted the cross-storage case, 2026-11-25.)

1. Check the phases against `/usr/share/doc/pve-manager/examples/vzdump-hook-script.pl` on the host. Juni wrote it from memory: `job-end` runs even when one guest fails, which is why the script remembers `backup-abort`. Also check whether STOREID is set in `backup-abort` (if it is, `none.failed` never appears), and whether vzdump runs only one job at a time on the node (look for a "global lock" line in a backup task log). The script is safe either way, apart from the known limit.
2. Put the config in `/etc/vzdump-hc.conf` (root, mode 600), one line per storage: `ID URL`. Use the second-SSD storage ID with the nightly check URL, `pc-share` with the weekly one, and `usb-monthly` with the monthly one.
3. Copy the script to `/usr/local/bin/vzdump-hc-hook`, owner root, mode 755.
4. Add `script: /usr/local/bin/vzdump-hc-hook` to `/etc/vzdump.conf`, so every job and every Backup now runs it.
5. Undo: remove the `script:` line, then the script and the config file.

### 6. Prove the alerts can fail (lesson 3)

0. Before turning the hook on (end of step 5): run it by hand, `STOREID=pc-share /usr/local/bin/vzdump-hc-hook job-abort`, and the phone should alert. Then run it with `job-end` and the check should clear. This proves the config and the alert path without vzdump.
1. Positive control: turn off the PC share and run the weekly job by hand. **Unknown:** whether vzdump calls the hook at all when the storage is offline. If it does, `/fail` gives an alert within a minute. If it gives up before `job-start`, the only alert is Healthchecks' silence alert (up to 7 days plus 1 day of grace). Write down which happens. Then turn the share on, run it again, and check that the alert clears.
2. Silence test: pause the X220's nightly job for one night (or just watch the grace window). The missing ping should alert. Then turn the job back on.

### 7. Prove a restore works

1. Restore the newest HA backup from `pc-share` as a new VM ID, with its network cable unplugged in the VM's settings, and check that it boots to the HA login. Do the same once from the USB disk.
2. Delete the test VMs yourself afterwards.

### 8. Tell Juni what you saw

Juni writes it in Result above, then moves the task to Done.

## Notes

- 2026-11-25: Josh confirmed the "backup plan ready" Telegram note reached his phone. Josh's PC runs Windows 11.
- 2026-11-25: Josh says Sage is reviewing the scripts (copied to her by Josh). Her review is advice; Josh's own read and OK are still needed.
- 2026-11-25: Sage's review (`mailbox/from-sage/2026-11-25_sage-review-backup-hook.md`, advice only). She reports running the test on a scratch copy on Josh's PC: `RESULT: OK`, 8 of 8, and the control was caught (her run, not Juni's). Gap found: if STOREID is missing in `backup-abort`, a failed guest was reported as success. Juni's fix: `job-end` treats `none.failed` as a failure too, and `job-start` clears both markers. Added tests 9 to 11 (missing STOREID, a clean run afterwards, an ignored phase) and a second positive control. Known limit written in the script: two jobs at once to the same storage share one marker. Sage also says `juni-pve` was never added to the commands that run outside the sandbox (cycle 2 spec item 9). That is her report, not checked by Juni.
- 2026-11-25: Follow-up sent to Sage: `mailbox/to-sage/2026-11-25_backups-followup.md`. The first writeup is marked as describing the older version.

- 2026-11-25: Josh read both scripts and gave his OK. Juni ran `bash scripts/test-vzdump-hc-hook.sh` in the sandbox (fake curl, no network) on the current version (after the known-limit comment fix). Output: real hook 11 of 11 PASS. Control a caught (tests 2 and 9 failed, as intended). Control b caught (test 9 failed, as intended: the exact gap Sage found). Last line: `RESULT: OK (real hook passed all; both broken copies caught)`. This tests the script's logic only. Real vzdump behaviour on the host is not tested yet (steps 5.1 and 6).

- 2026-11-26: Josh changed the nightly heartbeat (see `decisions.md`). For now: Healthchecks check `pve-backup` (1 day, 3 h grace) instead of `x220-backups-nightly`, pinged by a Proxmox Webhook target `hc-backup` (GET `https://hc-ping.com/{{ secrets.uuid }}`, secret `uuid`), with matcher `backup-ok-ping` on the nightly job's job-id and severity info. Success pings only; a failure shows as silence. Hook script (step 5) not installed tonight; maybe swapped in at the weekend. Juni walks Josh through it one step at a time; the UUID never goes to Juni or into a note.
  - Step 1 (Josh): check `pve-backup` made, status new.
  - Step 2 (Josh): Webhook target `hc-backup` added. First Test failed: `HTTP request failed: http status: 400 (500)`. Cause (Josh): the UUID in the secret was wrong. After fixing it, Test worked and `pve-backup` showed up (Josh's report, not seen by Juni).
  - Step 3a (Josh): nightly job ID `backup-5703e96e-6bc4`. Notification setting: "use global notification settings", so it goes through the notification system and matchers apply (sendmail legacy not chosen).
  - Step 3b: matcher `backup-ok-ping` on `job-id = backup-5703e96e-6bc4` plus severity info, target `hc-backup`. Saved: Josh confirmed it shows in the list.
  - To check after the next 02:30 run: `pve-backup` shows a last ping from shortly after the nightly backup finished. Not checked yet.
  - Later (lesson 3): prove a failed nightly leads to a Healthchecks alert, and that a manual or weekly run does not ping `pve-backup`. See Sage's tests A, B and C below.

- 2026-11-26: Sage's answers to `mailbox/to-sage/2026-11-26_heartbeat-status.md`, pasted by Josh in session (advice only; her sources: pve.proxmox.com notifications and pmxcfs docs, pve-manager source at HEAD, pulled 2026-11-26; not checked by Juni):
  1. Webhook secrets live in `/etc/pve/priv/notifications.cfg`, root-only (pmxcfs sets access by path).
  2. "Run now" and "Backup now" never carry a job-id (the GUI drops it; only scheduled runs set it), so neither pings `pve-backup`. "Run now" still prunes like a real run. Not a test.
  3. Severity is `info` only when every guest is OK, `error` otherwise (`my $severity = $failed ? "error" : "info";`). A storage error before the run is also `error`. No failure path sends `info`.
  4. Safe failure test: a separate scheduled job for VMID 999, which does not exist. vzdump fails with "unable to find VM", writes no archive, prunes nothing.
  - Sage's test plan: **A** (failure, Proxmox side): new disabled test job, then `pvesh get /cluster/backup` for its id, `pvesh set /cluster/backup/<test-id> --vmid 999 --enabled 1`, matcher `test-ok-ping` (that job-id, severity info, target `hc-backup`). Expect a failed task and no new ping on `pve-backup`. Undo: delete the test job and the matcher. **B** (alert delivery): open the check's ping URL plus `/fail` in a browser; the alert should arrive at once; the next success ping clears it. **C** (success): Friday morning, a ping shortly after 02:30. **Optional upgrade:** a second webhook target on `/fail` with a matcher for job-id plus severity error, for an alert within minutes.
  - Juni's review:
    - Alert timing correction (Juni's earlier "about 05:30 the day after" was wrong, and so is Sage's "27 hours"): Josh's Test ping at about 21:30 on 11-26 started the period, so if the 11-27 02:30 run fails, the alert comes at about 00:30 on 11-28. After a normal success, a failed nightly alerts about 3 hours after its 02:30 slot.
    - Make Test A safe even if a step is missed: set the test job's Retention to Keep all backups, use Include selected VMs (not All), and check the job shows only `999` before it runs. Otherwise a missed `pvesh set` would back up a real guest and could prune real backups.
    - The optional `/fail` webhook is a new decision for Josh, since tonight he chose one ping per night.
  - Suggested order: B whenever Josh likes, C on Friday morning, A later when Josh is rested.

- 2026-12-01: Josh asked for a juni-pve check after a broker fix. He expected a clean "Proxmox off" with no PermissionError. `/usr/local/bin/juni-pve status` and `/usr/local/bin/juni-pve backups` both gave exit code 2 with: `refused: Proxmox is not set up in the broker (token file missing: /var/lib/juni-broker/pve_token); tell Josh in the session`. Clean refusal, no PermissionError, no traceback. Juni did not see the old error, so there is no before and after. Server facts in this job are still not checked: Proxmox reads need a token in the broker (Josh's job).

## Still open

- Josh does steps 0 to 7 on the host by hand, then tells Juni what he saw.
