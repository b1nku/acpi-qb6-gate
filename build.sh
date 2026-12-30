#!/bin/sh
# Build the _QB6 gate from an acpidump taken on this machine, on the BIOS it
# will run with, before any override is installed.
#
# Usage: build.sh ACPIDUMP OUTDIR
# Writes OUTDIR/dsdt.aml, OUTDIR/qb6-gate.aml and OUTDIR/fingerprint, then
# runs both versions in acpiexec and compares how often NPCF gets notified.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
dump=$(realpath "$1")
out=$(realpath -m "$2")
work=$out/work
mkdir -p "$work"
cd "$work"

acpixtract -a "$dump" >/dev/null
python3 -I "$here/patch-dsdt.py" dsdt.dat "$out/dsdt.aml"
iasl -p "$out/qb6-gate" "$here/qb6-gate.asl" | grep -E 'Errors|Compilation'
"$here/qb6-gate-fingerprint" facp.dat > "$out/fingerprint"

# Simulation: the battery-update case repeated, then plug/unplug and the
# FTBL == 2 / 50% branch. Firmware: a notify per call. Gate: per change.
iasl -p qb6-test "$here/test/qb6-test.asl" >/dev/null
count() { acpiexec -b 'execute \QB6T' "$@" qb6-test.aml 2>&1 | grep -c 'Notify on \[NPCF\]' || true; }
orig=$(count dsdt.dat ssdt*.dat)
gate=$(count "$out/dsdt.aml" ssdt*.dat "$out/qb6-gate.aml")
echo "acpiexec: firmware notified NPCF $orig times, gate $gate times (expected 9 and 5)"
[ "$orig" = 9 ] && [ "$gate" = 5 ]
cat "$out/fingerprint"
