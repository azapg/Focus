#!/bin/bash
set -euo pipefail
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
sandbox=$(mktemp -d)
trap 'rm -rf -- "$sandbox"' EXIT

# Source the production functions with only external effects stubbed. The
# real admin gate, systemd and resolver commands never run in this test.
source <(sed -n '/^fail()/,/^main() {/p' "$root/pkgbuild/dns-lease" | sed '$d')
state=$sandbox
lease=$state/lease
recovery=focus-dns-recovery.path
boot=sample-boot
clock=100
uptime_seconds() { printf '%s\n' "$clock"; }
systemctl() {
    printf 'systemctl %s\n' "$*" >> "$sandbox/calls"
    [[ ! -e $sandbox/service-fails ]]
}
nextdns() {
    printf 'nextdns %s\n' "$*" >> "$sandbox/calls"
    case "$*" in
        'config list') printf 'auto-activate true\nsetup-router false\nprofile 012abc\n' ;;
        'activate') [[ ! -e $sandbox/restore-fails ]] ;;
        'deactivate') [[ ! -e $sandbox/pause-fails ]] ;;
    esac
}
curl() { printf '%s\n' '{"status":"ok","protocol":"DOH","profile":"fixture"}'; }
sleep() {
    clock=$((clock + 3))
    if grep -qx "nextdns activate" "$sandbox/calls"; then
        rm -f "$sandbox/restore-fails"
    fi
}
exec 9>"$state/lock"

start_pause 1 012abc
test "$(cat "$lease")" == 'sample-boot 160 paused'
grep -qx 'nextdns deactivate' "$sandbox/calls"
if ( start_pause 1 012abc ); then
    printf '%s\n' 'An overlapping pause was accepted.' >&2
    exit 1
fi

clock=158
touch "$sandbox/restore-fails"
recover_when_due
test "$clock" -ge 160
test ! -e "$lease"
test "$(grep -c 'nextdns activate' "$sandbox/calls")" -eq 2

if ( start_pause 5 abcdef ); then
    printf '%s\n' 'A pause was accepted for a different profile.' >&2
    exit 1
fi
start_pause 60 012abc
test "$(cat "$lease")" == "sample-boot $((clock + 3600)) paused"
restore
test ! -e "$lease"

start_pause 10 012abc
boot=other-boot
clock=2
recover_when_due
test ! -e "$lease"

touch "$sandbox/pause-fails"
if ( start_pause 1 012abc ); then
    printf '%s\n' 'A failed resolver switch reported success.' >&2
    exit 1
fi
test ! -e "$lease"

touch "$sandbox/service-fails"
if ( start_pause 1 012abc ); then
    printf '%s\n' 'A pause started without a verifier.' >&2
    exit 1
fi
test ! -e "$lease"
printf '%s\n' 'PASS: duplicate pause, expiry, failed restore and retry, early resume, reboot, and failed pause.'
