# acpi-qb6-gate

Stops the NVIDIA dGPU in the ASUS ROG Zephyrus G16 **GU605CW** (2025, RTX
50 series) from waking up every 2–3 minutes on battery under Linux.
On the author's machine that was about 25 wakes an hour at about +13 W each,
roughly **2 W of average drain**: 10–15% of battery runtime.

> **⚠️ Read before using.** This replaces one of your firmware's ACPI tables
> at boot. Nothing is written to the BIOS chip, and removing it is one file
> and an initramfs rebuild, but:
> - **Build it from your own ACPI dump**, on the BIOS version you run. Never
>   use tables built on another machine or BIOS version: the DSDT contains
>   memory addresses the firmware fills in at boot, and they differ between
>   BIOS versions (they moved by 16 KB between GU605CW BIOS 310 and 314).
> - **Remove it before updating the BIOS**, then rebuild from a fresh dump.
>   A built-in guard drops the override after one boot on changed firmware,
>   but don't rely on it.
> - Tested on one GU605CW (BIOS 314, Arch-based CachyOS, mkinitcpio + Limine,
>   NVIDIA 620 open driver). Other ASUS models may have the same firmware
>   pattern; `patch-dsdt.py` refuses anything that doesn't match.

## Symptoms

On battery, with nothing using the NVIDIA GPU:

- **ROG Control Center** (asusctl/supergfxctl) keeps popping up **"dGPU status
  changed"** notifications every few minutes.
- The battery drains faster than it should while idle, about 2 W extra.
- The dGPU flips between `active` and `suspended` every 2–3 minutes in
  `/sys/bus/pci/devices/0000:01:00.0/power/runtime_status`, in nvtop, or in
  ROG Control Center.
- The kernel log shows `nvidia 0000:01:00.0: Enabling HDA controller` at the
  same rhythm, roughly in step with battery percentage updates.
- **No process is using the GPU**: `nvidia-smi`/`fuser` show nothing holding
  it, and the wakes don't stop when you close apps. That's what sets this
  apart from the usual causes (a monitoring tool polling `nvidia-smi`, a
  browser or compositor keeping the GPU open): the wake comes from the
  firmware, not from userspace.

In other words: if you searched for "NVIDIA dGPU keeps waking up on battery",
"Zephyrus G16 Linux battery drain", or "dGPU won't stay suspended on ASUS
laptop", and your GPU is idle otherwise, this may be it.

## Does this affect you?

On battery, with nothing using the dGPU:

```sh
journalctl -k -f -g 'Enabling HDA'
```

If `nvidia 0000:01:00.0: Enabling HDA controller` shows up every 2–3 minutes,
each line is a dGPU wake. Then check that your DSDT has the same method:

```sh
sudo acpidump -o acpi.dat && acpixtract -a acpi.dat && iasl -d dsdt.dat
grep -n -A30 'Method (_QB6' dsdt.dsl
```

You should see `_QB6` calling `SPAB (One)` / `SPAB (Zero)`, and `SPAB` ending
in `Notify (NPCF, 0xC0)`.

## Why the GPU wakes

1. The embedded controller reports a battery update (EC query `0x3F`),
   immediately followed by EC query `0xB6`.
2. The firmware's `_QB6` method calls `SPAB`, which rewrites the Dynamic
   Boost flags `\_SB.NPCF.DBAC/DBDC` (AC vs. battery) and **always** sends
   `Notify(NPCF, 0xC0)`, even when nothing changed.
3. The NVIDIA driver handles that notify (`nv_acpi_nvpcf_event`) by waking
   the GPU. The GPU then idles about 20 s before runtime-suspending again.

## The fix

- `patch-dsdt.py` renames the DSDT's `_QB6` to `XQB6`. Same length, so only
  3 bytes change: the name, the OEM revision (+1) and the checksum. It
  refuses unless the input is an `_ASUS_ Notebook` DSDT with a valid
  checksum and exactly one `_QB6` method.
- `qb6-gate.asl` is a small SSDT with a new `_QB6`. It makes the same
  decision as the original, but calls `SPAB` only when DBAC/DBDC would
  actually change: on plug/unplug, and when crossing 50% charge in one
  firmware mode. Power-profile changes and the ASUS WMI Dynamic Boost call
  notify on their own and are untouched.
- Both are loaded as ACPI table upgrades from the early initramfs
  (`CONFIG_ACPI_TABLE_UPGRADE=y`, set in most distro kernels).

Verified with `acpiexec` against the real tables (`build.sh` runs it every
time): nine `_QB6` events give 9 notifies with the firmware and 5 with the
gate, one per real change. On hardware: one wake at unplug, then none.

## Safety guard

`qb6-gate-fingerprint` records what the patched DSDT depends on: the BIOS
version, the firmware's ACPI memory regions and a hash of the FADT.

- The mkinitcpio hook only adds the tables while the fingerprint matches.
- `qb6-gate-check.service` checks it at every boot. On a mismatch it
  rebuilds the initramfs, which then leaves the override out.

## Requirements

`acpica` (iasl, acpixtract, acpiexec), Python 3, mkinitcpio. The kernel is
tainted with "ACPI table overridden" while the override is active.

## Build

From an `acpidump` taken on the target BIOS, **without the override active**:

```sh
sudo acpidump -o acpi.dat
./build.sh acpi.dat out
```

This writes `out/dsdt.aml`, `out/qb6-gate.aml` and `out/fingerprint`, and
fails unless the acpiexec test gives the expected counts.

## Install

```sh
sudo install -Dm644 -t /etc/initcpio/qb6-gate out/dsdt.aml out/qb6-gate.aml out/fingerprint
sudo install -m755 -t /usr/local/bin qb6-gate-fingerprint qb6-gate-check
sudo install -m644 initcpio-install-qb6-gate /etc/initcpio/install/qb6-gate
sudo install -m644 qb6-gate-check.service /etc/systemd/system/
sudo systemctl enable qb6-gate-check.service
sudo /usr/local/bin/qb6-gate-fingerprint | diff - /etc/initcpio/qb6-gate/fingerprint && echo match
sudo install -m644 90-qb6-gate.conf /etc/mkinitcpio.conf.d/
sudo mkinitcpio -P        # or limine-mkinitcpio on Limine setups
```

After a reboot, `sudo dmesg | grep 'Table Upgrade'` should show
`override [DSDT-_ASUS_-Notebook]` and `install [SSDT-B1NKU-QB6GATE]`.

## Uninstall (and before every BIOS update)

```sh
sudo rm /etc/mkinitcpio.conf.d/90-qb6-gate.conf
sudo mkinitcpio -P        # or limine-mkinitcpio
```

The remaining files are inert. If a boot ever goes wrong, boot an older
initramfs (for example a snapshot entry) and run the two commands above.
