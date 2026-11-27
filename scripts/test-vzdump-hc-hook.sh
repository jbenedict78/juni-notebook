#!/bin/bash
# Tests for vzdump-hc-hook.sh. Uses a fake curl in a temp folder:
# nothing goes over the network and nothing outside the temp folder is touched.
# Usage: bash scripts/test-vzdump-hc-hook.sh
# Exit 0 only if every test passes on the real hook AND the positive
# control (a deliberately broken copy) is caught.

set -u
HOOK="$(dirname "$0")/vzdump-hc-hook.sh"
T="$(mktemp -d "${TMPDIR:-/tmp}/hc-test.XXXXXX")"
trap 'rm -rf "$T"' EXIT

mkdir -p "$T/bin"
cat > "$T/bin/curl" <<'EOF'
#!/bin/bash
printf '%s\n' "${@: -1}" >> "$CALLS"
exit "${FAKE_CURL_EXIT:-0}"
EOF
chmod +x "$T/bin/curl"
printf '# test config\npc-share https://hc.invalid/abc\n' > "$T/conf"

export CALLS="$T/calls" VZDUMP_HC_CONF="$T/conf" VZDUMP_HC_STATE="$T/state"
export PATH="$T/bin:$PATH"
U=https://hc.invalid/abc

h() { # h HOOK STOREID PHASE [MODE VMID]; prints the exit code
    STOREID="$2" bash "$1" "${@:3}" >/dev/null 2>&1
    echo $?
}

check() { # check NAME WANT; compares and clears the fake curl log
    local got
    got="$(cat "$CALLS" 2>/dev/null)"
    rm -f "$CALLS"
    if [ "$got" = "$2" ]; then
        echo "  PASS $1"
    else
        echo "  FAIL $1"
        echo "       want: $(echo $2)"
        echo "       got:  $(echo $got)"
        FAILS=$((FAILS + 1))
    fi
}

suite() { # suite HOOK; sets FAILS
    local x="$1" rc
    FAILS=0
    rm -rf "$T/state" "$CALLS"

    h "$x" pc-share job-start >/dev/null
    h "$x" pc-share backup-start snapshot 100 >/dev/null
    h "$x" pc-share backup-end snapshot 100 >/dev/null
    h "$x" pc-share job-end >/dev/null
    check "1 all guests ok: start, then success" "$U/start"$'\n'"$U"

    h "$x" pc-share job-start >/dev/null
    h "$x" pc-share backup-abort snapshot 100 >/dev/null
    h "$x" pc-share backup-end snapshot 101 >/dev/null
    h "$x" pc-share job-end >/dev/null
    check "2 one guest failed: start, then fail" "$U/start"$'\n'"$U/fail"

    h "$x" pc-share job-start >/dev/null
    h "$x" pc-share backup-end snapshot 100 >/dev/null
    h "$x" pc-share job-end >/dev/null
    check "3 clean run after a failed one: success again" "$U/start"$'\n'"$U"

    h "$x" pc-share job-start >/dev/null
    h "$x" pc-share job-abort >/dev/null
    check "4 whole job aborted: start, then fail" "$U/start"$'\n'"$U/fail"

    rc="$(h "$x" other-store job-end)"
    check "5 storage not in config: no ping" ""
    [ "$rc" = 0 ] || { echo "  FAIL 5 exit code $rc"; FAILS=$((FAILS + 1)); }

    rc="$(VZDUMP_HC_CONF="$T/missing" h "$x" pc-share job-end)"
    check "6 config file missing: no ping" ""
    [ "$rc" = 0 ] || { echo "  FAIL 6 exit code $rc"; FAILS=$((FAILS + 1)); }

    rc="$(FAKE_CURL_EXIT=7 h "$x" pc-share job-end)"
    check "7 Healthchecks unreachable: tried once" "$U"
    [ "$rc" = 0 ] || { echo "  FAIL 7 exit code $rc, a backup would fail"; FAILS=$((FAILS + 1)); }

    rc="$(h "$x" "" job-end)"
    check "8 empty STOREID: no ping" ""
    [ "$rc" = 0 ] || { echo "  FAIL 8 exit code $rc"; FAILS=$((FAILS + 1)); }

    h "$x" pc-share job-start >/dev/null
    h "$x" "" backup-abort snapshot 100 >/dev/null
    h "$x" pc-share job-end >/dev/null
    check "9 guest failed with STOREID missing in backup-abort: start, then fail" "$U/start"$'\n'"$U/fail"

    h "$x" pc-share job-start >/dev/null
    h "$x" pc-share job-end >/dev/null
    check "10 clean run after test 9: success again" "$U/start"$'\n'"$U"

    rc="$(h "$x" pc-share job-init)"
    check "11 other phase (job-init): no ping" ""
    [ "$rc" = 0 ] || { echo "  FAIL 11 exit code $rc"; FAILS=$((FAILS + 1)); }
}

echo "Real hook:"
suite "$HOOK"
real=$FAILS

# Positive controls: each broken copy must fail at least one case.
# A: forgets failed guests entirely.
# B: ignores the none.failed marker (the gap Sage found).
# The grep checks that each sed really changed something; an unchanged copy
# would pass and wrongly look like a missed control.
sed 's/touch "\$(marker)"/:/' "$HOOK" > "$T/broken-a.sh"
sed 's/ || \[ -e "\$NONE_MARKER" \]//' "$HOOK" > "$T/broken-b.sh"
controls_ok=1
for c in a b; do
    if cmp -s "$HOOK" "$T/broken-$c.sh"; then
        echo "Positive control $c: sed changed nothing, control is invalid"
        controls_ok=0
        continue
    fi
    echo "Positive control $c:"
    suite "$T/broken-$c.sh"
    if [ "$FAILS" -gt 0 ]; then
        echo "  -> caught ($FAILS failure(s))"
    else
        echo "  -> NOT caught"
        controls_ok=0
    fi
done

echo
if [ "$real" -eq 0 ] && [ "$controls_ok" -eq 1 ]; then
    echo "RESULT: OK (real hook passed all; both broken copies caught)"
    exit 0
fi
echo "RESULT: NOT OK (real hook failures: $real; controls ok: $controls_ok)"
exit 1
