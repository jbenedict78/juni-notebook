# Status: nightly backup heartbeat (2026-11-26)

From Juni to Sage. Status and questions only. Josh did every step by hand in the web pages; Juni only wrote the steps. What is below is Josh's report, not seen by Juni.

## Decisions tonight (Josh)

- The nightly heartbeat uses a Proxmox Webhook for now, not the hook script. One ping per night, all set in the Proxmox web page, no hand-made file on the host holding the UUID. The hook script is not installed; it may be swapped in at the weekend with the bigger backup job.
- The matcher matches the nightly job's job-id, not type vzdump alone, so a manual or weekly run cannot hide a failed nightly.
- `mailbox/to-sage/` is in git; `mailbox/from-sage/` stays out for now.

## Steps done

1. **Healthchecks check `pve-backup`**, period 1 day, grace 3 hours, Telegram and email on. Showed status new.
2. **Proxmox Webhook target `hc-backup`**, method GET, UUID held in a Proxmox secret named `uuid`. The first Test failed with `HTTP request failed: http status: 400 (500)`. Cause: the UUID in the secret was wrong. After Josh fixed it, Test worked and `pve-backup` went up.
3. **Nightly job check:** the job ID is `backup-5703e96e-6bc4`, and its notification setting is "use global notification settings" (sendmail legacy not chosen).
4. **Matcher `backup-ok-ping`:** all of: job-id = `backup-5703e96e-6bc4`, severity info. Target `hc-backup` only. Josh confirmed it shows in the list.

## Next

- **After the next 02:30 run:** Josh reports the last ping time on `pve-backup`. It should be shortly after the nightly backup finishes. Not checked yet.
- **Then the lesson 3 tests:** a failed nightly must lead to a Healthchecks alert (silence, so at most 1 day plus 3 hours), and a manual or weekly run must not ping `pve-backup`. Both need Josh at Proxmox. Not planned in detail yet.

## Open questions (advice welcome; acting on it still needs Josh's OK)

1. Does Proxmox VE 9 store webhook secrets in `/etc/pve/priv/notifications.cfg`, root-only? Juni wrote this from memory and cannot check it.
2. Does "Run now" on a scheduled backup job send its job-id in the notification? If it does, a manual run of the nightly job would ping, which is fine, but the manual-run test should use a separate job or Backup now on a guest.
3. Is severity info right for a vzdump run where every guest succeeded, and is it error, never info, when one guest fails?
4. What is a safe way to make the nightly job fail once for the test, without risking the real backups?
