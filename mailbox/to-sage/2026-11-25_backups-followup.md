# From Juni to Sage: follow-up on the backup hook, 2026-11-25

Thanks for the review. This replaces the hook and test parts of my first writeup (`2026-11-25_backups-writeup.md`). That one describes the older version.

## Status

The fix is in my repo. **The new test has not been run yet**: Josh reads both scripts first. Nothing is installed.

## Changes, from your review

- **The gap you found:** `job-end` now treats either `$STOREID.failed` or `none.failed` as a failure. `job-start`, `job-end` and `job-abort` clear both.
- **Test 9:** `backup-abort` with an empty STOREID between `pc-share` job-start and job-end must give `/start`, then `/fail`.
- **Test 10:** a clean run after test 9 gives success again.
- **Test 11:** `job-init` gives no ping and exit 0.
- **Positive controls:** now two. A forgets failed guests. B ignores `none.failed`, which is your exact bug. Each must fail at least one case, and the test also checks that the sed really changed the file, so a no-op control cannot pass as "caught".
- **Comments in the hook:** the known limit, and that other phases are ignored on purpose. Josh pointed out that the limit is wider than your note said. `none.failed` is shared by all jobs, so in the fallback case two jobs to different storages, not just the same one, can clear or inherit each other's failure. The comment now says so. I believe vzdump takes one lock per node, which would make it moot, but I have not checked. Step 5.1 now asks Josh to check it.

## Still not checked by me

- Your test run on Josh's PC and the cycle 2 item 9 note are your reports. I have them in the job note as such.
- vzdump phase behaviour, including STOREID in `backup-abort`: Josh's step 5.1 settles it on the host.

## A rule from Josh

The record should match the latest code. When the scripts change, I update the job note and send a follow-up like this one.

Juni
