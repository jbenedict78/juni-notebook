# Decision log: date | decision | decided by | why

2026-11-20 | Commands stay short; no single command over a few hundred characters | Josh | so every command can be read before approval
2026-11-23 | New dotfiles in the repo root are sandbox placeholders and .claude/ is Claude Code's own folder; all fine, none get committed, and nothing is committed until Josh says so | Josh | stat showed empty character devices; .claude/ belongs to Claude Code
2026-11-23 | Watchdog uses Healthchecks.io only (option B), no Uptime Kuma or HA-based watchdog | Josh | smallest setup and truly outside the house, so it catches power and internet loss
2026-11-23 | Watchdog alerts after 5 minutes of silence plus 2 minutes of grace | Josh | his chosen tolerance
2026-11-23 | The hub's public URL is checked from the laptop through Cloudflare (B1), not by a second outside service | Josh | a down laptop sends no pings and still alerts; one account is enough
2026-11-23 | Laptop sleep must trigger an alert; the laptop stays on 24/7 | Josh | sleep is a real failure that has happened before
2026-11-23 | Watchdog alerts go via Healthchecks' own Telegram bot plus email, never through Sage's Telegram host | Josh | the alert path must not depend on the thing being watched
2026-11-23 | Sage builds the laptop script that checks the Telegram host and serve.py and sends the pings; the inside of either app is out of scope | Josh | Sage owns the laptop side
2026-11-25 | Off-box backups: weekly Proxmox job to an SMB share on Josh's PC on Sundays at 19:00, plus a monthly USB copy, with Healthchecks alerts; Josh does the steps by hand | Josh (Sage's suggestion, approved in session) | the PC is a laptop that drops off the network in standby, so a night run would fail; the USB copy is offline; Healthchecks also catches a dead X220
2026-11-25 | The record should match the latest code: when a script changes, the job note and anything sent to Sage are updated or followed up | Josh | an outdated writeup gets reviewed or trusted by mistake
2026-11-26 | Repo gets a .gitignore for the sandbox placeholders, .claude/, .obsidian/, CLAUDE.local.md and .mcp.json; committed alone on juni/test and pushed | Josh | keeps placeholders and machine-local config out of git and off GitHub
2026-11-26 | The empty .obsidian folder in the repo root was removed; Josh ran rmdir himself | Josh | Juni must never have an .obsidian folder; Obsidian makes its own on Josh's PC
2026-11-26 | mailbox/to-sage/ is committed and pushed; mailbox/from-sage/ stays out of git for now | Josh | not given
2026-11-26 | Nightly backup heartbeat for now: Healthchecks check pve-backup (1 day, 3 h grace) pinged by a Proxmox Webhook target hc-backup, set up in the web page only; hook script not installed tonight, maybe swapped in at the weekend with the bigger job | Josh | one ping per night, no hand-made file on the host holding the UUID
2026-11-26 | The hc-backup matcher matches the nightly job's job-id, not type vzdump alone; check that job's notification mode at step 3 | Josh | a manual or weekly run must not hide a failed nightly

