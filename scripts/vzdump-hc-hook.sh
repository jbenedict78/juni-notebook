#!/bin/bash
# vzdump hook script: pings Healthchecks.io for each backup job.
# Draft by Juni, 2026-11-25, for notes/jobs/backups.md (step 5).
# Josh reads it and installs it as root. Juni does not install or run it on the host.
#
# How vzdump calls it (check against
# /usr/share/doc/pve-manager/examples/vzdump-hook-script.pl on the host):
#   job phases:    job-start | job-end | job-abort          (no more args)
#   backup phases: backup-start | backup-end | backup-abort MODE VMID
#   STOREID is set to the job's target storage in every phase.
#   job-end still runs when one guest failed, so a failed guest is
#   remembered in backup-abort and reported at job-end.
#
# Config: /etc/vzdump-hc.conf, owner root, mode 600. One line per storage:
#   STOREID  PING-URL
# for example:
#   pc-share     https://hc-ping.com/<uuid of x220-offbox-weekly>
# Lines starting with # are ignored. The URLs never go in Juni's repo.
#
# The script always exits 0, so a Healthchecks outage can never fail a backup.

set -u
PATH="${PATH:-/usr/sbin:/usr/bin:/sbin:/bin}"

CONF="${VZDUMP_HC_CONF:-/etc/vzdump-hc.conf}"
STATE_DIR="${VZDUMP_HC_STATE:-/run/vzdump-hc}"
PHASE="${1:-}"
STOREID="${STOREID:-}"

log() { echo "vzdump-hc-hook: $*"; }

url_for() {
    # Print the ping URL for storage $1, or nothing.
    local id url
    [ -r "$CONF" ] || return 0
    while read -r id url _; do
        case "$id" in ''|'#'*) continue ;; esac
        if [ "$id" = "$1" ]; then
            printf '%s\n' "$url"
            return 0
        fi
    done < "$CONF"
}

ping_hc() {
    # $1 is the suffix: "" for success, "/start" or "/fail".
    local base
    base="$(url_for "$STOREID")"
    if [ -z "$base" ]; then
        log "no ping URL for storage '$STOREID'; not pinging"
        return 0
    fi
    curl -fsS -m 10 --retry 5 -o /dev/null "${base}$1" \
        || log "ping '${1:-success}' failed for storage '$STOREID'"
}

marker() { printf '%s/%s.failed\n' "$STATE_DIR" "${STOREID:-none}"; }

# If STOREID is missing in backup-abort, the marker lands at none.failed.
# job-end counts either marker as a failure, so a failed guest is never
# reported as success. (Found by Sage's review, 2026-11-25.)
NONE_MARKER="$STATE_DIR/none.failed"
any_marker() { [ -e "$(marker)" ] || [ -e "$NONE_MARKER" ]; }
clear_markers() { rm -f "$(marker)" "$NONE_MARKER"; }

# Known limit: two jobs running at the same time can mix up failures.
# Two jobs to the same storage share one marker. And none.failed is shared
# by ALL jobs, so in the fallback case (STOREID missing in backup-abort)
# two jobs to different storages can clear or inherit each other's failure.
# Not expected: the schedules do not overlap, and vzdump is believed to take
# one lock per node so jobs run one after another (not checked; step 5.1).
# Other phases (job-init, backup-start, backup-end, log-end, pre-stop,
# pre-restart, post-restart, and any new ones) are ignored on purpose.

case "$PHASE" in
    job-start)
        mkdir -p "$STATE_DIR"
        clear_markers
        ping_hc /start
        ;;
    backup-abort)
        mkdir -p "$STATE_DIR"
        touch "$(marker)"
        ;;
    job-end)
        if any_marker; then
            ping_hc /fail
        else
            ping_hc ""
        fi
        clear_markers
        ;;
    job-abort)
        ping_hc /fail
        clear_markers
        ;;
esac

exit 0
