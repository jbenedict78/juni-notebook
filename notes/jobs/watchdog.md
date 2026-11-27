# Job: outside watchdog

Status: PLAN AGREED. Nothing installed, opened or changed yet. Next step is Josh's: create the Healthchecks account.

- **Goal:** Alert Josh when the Telegram host or the family hub on his laptop goes quiet, including when the laptop freezes, sleeps, loses power or loses internet.
- **Plan:** Healthchecks.io (hosted dead-man's switch) with three checks. The public-URL check is done from the laptop (B1). Decided by Josh, 2026-11-23; see `decisions.md`.
- **Changes:** None yet.
- **How to undo:** See "Undo" below.
- **Result:** Not started.

## Facts and decisions from Josh (2026-11-23)
- One laptop, two apps: Sage's Telegram host, and the family hub (`serve.py`), published through Cloudflare.
- The laptop is meant to stay on 24/7. Sleep is a real failure (it has happened before), so sleep must alert.
- Alert after 5 minutes of silence, with 2 minutes of grace.
- Power loss and internet loss at home must alert. They do, because no pings arrive.
- Alerts go through Healthchecks' own Telegram bot, plus email. Never through Sage's Telegram host.
- One outside account only: Healthchecks. No second monitor service.
- Sage builds the laptop side: one script that checks the Telegram host and `serve.py`, and sends the pings. The inside of either app is out of scope for this job.

## Steps
1. **Josh:** create the Healthchecks account (L3, Josh's).
2. **Josh:** add the alert channels, Healthchecks' Telegram bot and email, and send a test alert on each.
3. **Josh:** create the three checks below, each with period 5 min and grace 2 min.
4. **Sage:** write the laptop script and timer. Josh reads them before they run, and Josh installs them. The ping URLs live only on the laptop, never in this repo.
5. **Josh and Juni:** run the tests below, and write the results here.

## The checks
Healthchecks alerts once the last ping is more than period + grace old. So an alert comes about 7 minutes after the last good ping.

1. **telegram-host:** pinged every minute, only if the script finds the Telegram host alive.
2. **hub-local:** pinged every minute, only if `serve.py` answers on the laptop.
3. **hub-public (B1):** pinged every minute, only if the hub's public Cloudflare URL gives a good answer when fetched from the laptop.
   - Catches: tunnel down, DNS problems, internet loss, a hung hub, a frozen or sleeping laptop.
   - Known gap, accepted by Josh: a fault only outside users see, while the laptop's own path still works.

## What gets installed or opened
- **On the laptop (Sage writes it, Josh installs it):** one script plus a timer.
- **Outbound only:** HTTPS from the laptop to Healthchecks and to the hub's public URL. No inbound ports, and no changes to the Cloudflare config.
- **Outside account:** Healthchecks (Josh's).
- **Juni's sandbox:** nothing needs opening.
- **Nothing changes** in HA, Proxmox or the network.

## Undo
1. Stop and remove the laptop timer and its script.
2. Pause the three checks in Healthchecks. Deleting them, or the account, is Josh's.

## How we'd test it (lesson 3: break it first)
Each test has a pass rule written before we run it. Write down the actual alert text and time, from both Telegram and email, not "it worked".
1. **Positive control:** stop the timer. All three checks must alert within about 7 minutes.
2. **Hub hung:** pause `serve.py` (e.g. `kill -STOP` on its PID) with the laptop up. `hub-local` and `hub-public` must alert; `telegram-host` must not.
3. **Telegram host hung:** pause the host process. `telegram-host` must alert; the hub checks must not.
4. **Tunnel down:** stop the Cloudflare tunnel only. `hub-public` must alert; `hub-local` must not.
5. **Sleep:** put the laptop to sleep. All checks must alert.
6. **Internet loss:** unplug the network, or turn off the router's WAN. All checks must alert.
7. **Power loss:** shut the laptop down hard. All checks must alert.
8. **Recovery:** after each test, a "back up" message must arrive, and nothing stays stuck in alert.
9. **No false alarm:** a normal reboot that finishes inside the grace time must not alert.
10. **Alert path:** with Sage's Telegram host stopped, alerts must still arrive on Telegram and email.
11. **Odd cases:** run the script twice at once (no double trouble). Then a hub reply that is an error page, not the real page: it must not count as alive.

## Test run (started 2026-11-23)
What Josh reported (not checked by me):
- Live since 1:05 PM. The laptop pings every minute for 3 checks: `telegram-host`, `family-hub` (the plan called it hub-local), and `hub-public`.
- A failing app check sends an alert after about 2 to 3 minutes. Missed pings alert after 7 minutes (5 + 2).
- Alerts come to Josh's Telegram from @HealthchecksBot, and also by email. A "DOWN | TEST" email from healthchecks.io arrived today (seen 1:28 PM, as Josh reported it). Record both channels for each test.
- The timer is the Windows scheduled task `SageHealthchecksHeartbeat`, at the top level of the Task Scheduler Library. Off: `Disable-ScheduledTask -TaskName SageHealthchecksHeartbeat`; on: `Enable-ScheduledTask -TaskName SageHealthchecksHeartbeat` (normal PowerShell, no admin). Or right-click the task in Task Scheduler and pick Disable or Enable.

Rules: one test at a time, plan first, run only on Josh's "go". Any test that stops the Telegram host (3, 5, 6, 7, 9, 10) runs only with Josh at the laptop.

Order, lowest risk first (updated 2026-11-23):
1 (stop timer, done), 2 (hub stopped, running), 2b (hub frozen), 11a (run twice), then the tests that need Josh at the laptop: 3, 10, 9, 5, 6, 7. Test 4 (tunnel) is on hold until Sage finds how the tunnel starts. Test 8 (recovery) is part of each test.

### Results
**Test 1, positive control (stop timer)**: PASSED on timing and channels. Times as reported by Josh.
- Last ping: 1:33:44 PM.
- 3 DOWN alerts (telegram-host, family-hub, hub-public): 1:40:46 PM, on Telegram and email. That's 7 min 2 s after the last ping, as expected (5 + 2 min).
- Task enabled again: exact time not given.
- 3 UP alerts: 1:41:45 to 1:41:47 PM.
- Exact alert text: not recorded.

### Facts and corrections (Josh and Sage, 2026-11-23, after test 1)
- `serve.py` (the watched one, port 8780, PID 28884) runs hidden. `hub_watchdog.py` (python.exe, PID 20180) restarts it every 3 min. This is Sage's correction, relayed by Josh. It replaces Josh's earlier note that it runs in a terminal window and stops with Ctrl+C.
- A second `serve.py` on port 8790 is NOT watched. Leave it alone.
- `hub-public` checks only the Cloudflare edge and the tunnel. Access answers at the edge before the request reaches `serve.py`.
- `family-hub` holds failures for 90 s, so its alert comes about 2 to 3 min after a failure. The local check has a 3 s timeout.
- `cloudflared` is not a service. 4 copies of `cloudflared tunnel run family-hub` are running, and their parent windows are gone. Test 4 is ON HOLD until Sage finds how the tunnel normally starts.

### Open concern (inferred, not checked)
If Access answers at the edge, `hub-public` may stay green even with the tunnel down. Then it only proves the laptop can reach Cloudflare. Test 4 is the test that shows this. Until then, don't trust the B1 "Catches" list on "tunnel down" and "hung hub".

**Test 2, hub stopped, with the self-restart suspended**: PASSED, as reported by Josh (2026-11-23).
- Steps:
  0. Check the command lines of PIDs 20180 and 28884.
  a. Suspend 20180 (`hub_watchdog.py`).
  b. `Stop-Process -Id 28884`.
  c. Wait for the alert.
  d. Resume 20180.
- Pass if:
  - `family-hub` alerts DOWN within 5 min of step b, on Telegram and email.
  - `telegram-host` and `hub-public` stay up the whole time.
  - After step d, `serve.py` restarts within 3 min, and `family-hub` comes back UP within 6 min.
- Step 0: Josh confirmed PID 20180 is `hub_watchdog.py` and PID 28884 is `serve.py` on port 8780.
- Final: PASSED, as reported by Josh ("it all passed"). This covers the self-restart check too. The new `serve.py` PID and creation time, the phone arrival times and the alert text were not given to me, so they're not recorded.
- Times as reported by Josh (Healthchecks "sent" times):
  - `serve.py` stopped (step b): 1:56:50 PM.
  - `family-hub` DOWN sent: 1:59:44 PM, 2 min 54 s after the stop. That's within the 2 to 3 min expected and the 5 min limit.
  - `hub_watchdog.py` resumed (step d): 2:00:37 PM.
  - `family-hub` UP sent: 2:00:44 PM, only 7 s after the resume.
  - `telegram-host` and `hub-public` stayed green the whole time.
  - Not recorded: which channels (Telegram, email) each alert came on, the arrival times, the exact alert text, and the new `serve.py` PID and its start time.
  - (Superseded by "Final" above.) UP came 7 s after the resume, faster than the up-to-3-min restart expected. Josh reported the self-restart passed. The new process's start time was not checked by me.

**Test 2b, hub frozen, with the self-restart suspended**: PASSED. Results from Sage, from the heartbeat log and the hub watchdog log, relayed by Josh (2026-11-23). I have not seen the logs myself.
- `family-hub` DOWN alert sent: 2:10:44 PM. Only `family-hub` went down.
- The heartbeat script never hung. `telegram-host` and `hub-public` stayed up.
- The hub is back: all 3 checks OK at 2:12:44 PM.
- Not given: the freeze time, the resume time, the alert text, the arrival times. So the time from freeze to alert isn't known.
- Plan as run:
  - Step 0 (Josh): `hub_watchdog.py` is still PID 20180. `serve.py` on port 8780 is now PID 16952.
  - Steps:
    a. Suspend 20180.
    b. Suspend 16952, and note the time.
    c. Wait up to 5 min.
    d. Resume 16952, then resume 20180.
    e. Wait up to 3 min for UP.
  - Pass if:
    - `family-hub` alerts DOWN within 5 min of step b.
    - `telegram-host` and `hub-public` stay up the whole time. If all 3 go down, the heartbeat script hangs on a frozen hub: a bug for Sage.
    - `family-hub` comes back UP within 3 min of step d.

**Test 11a, two heartbeat runs at once**: PASSED. Sage ran it and reported the results; Josh relayed them (2026-11-23). I have not seen the logs myself.
- Started both runs of the task's own action at once: 2:17:39 PM.
- Log: two lines at 14:17:39, both "all 3 OK, sent ok". No error, no cut-off line.
- No leftover process.
- The next scheduled runs, at 14:17:44 and 14:18:44, were OK.
- `state.json` is valid.
- Note: both runs did the full work, so there's no lock. They didn't clash this time, but one run can't prove they never will, for example two writes to `state.json` at the same moment. If that ever matters, Sage could add a lock or write `state.json` atomically.
