# acpi-qb6-gate

Stops the RTX 5080 Laptop GPU in the ASUS ROG Zephyrus G16 GU605CW from
waking every 2–3 minutes on battery.

## Why it wakes

Every battery update (EC query 0x3F) is followed by EC query 0xB6. The
firmware's `_QB6` calls `SPAB`, which rewrites the Dynamic Boost flags
`\_SB.NPCF.DBAC/DBDC` and **always** sends `Notify(NPCF, 0xC0)`. The NVIDIA
driver handles that notify (`nv_acpi_nvpcf_event`) by waking the GPU, which
then idles about 20 s before suspending again. Measured: about +13 W while awake, about
25 wakes an hour, so about 2 W on average. BIOS 310 and 314 have identical ACPI tables.

## The fix

- `patch-dsdt.py`: renames the DSDT's `_QB6` to `XQB6`. That's 3 bytes: the name,
  the OEM revision +1 and the checksum.
- `qb6-gate.asl`: a new `_QB6` with the same logic, but it only calls `SPAB`
  when DBAC/DBDC would change: on plug/unplug, and when crossing 50% in the
  FTBL == 2 case. Profile changes and the ASUS WMI Dynamic Boost call
  notify on their own and are untouched.
- Loaded as ACPI table upgrades from the early initramfs (`CONFIG_ACPI_TABLE_UPGRADE`).

## Safety

The DSDT holds RAM addresses that the firmware fills in at boot (GNVS, ABNV,
EXBU), so the patched copy is only valid for the firmware and memory layout
it was dumped from. `qb6-gate-fingerprint` records the BIOS version, the ACPI
memory regions and a FADT hash.
- The mkinitcpio hook leaves the override out if they no longer match.
- `qb6-gate-check.service` rebuilds the initramfs on the first boot after a
  mismatch, so at most one boot runs with stale tables.
- Even so, remove it before a BIOS update.

Rescue: boot a Limine snapshot entry (older initramfs), or remove the hook
config and run `limine-mkinitcpio`.

## Build (from a fresh dump, on the target BIOS, without the override active)

    sudo acpidump -o ~/acpi314.dat
    ./build.sh ~/acpi314.dat out

## Install

    /etc/initcpio/qb6-gate/{dsdt.aml,qb6-gate.aml,fingerprint}   from out/
    /usr/local/bin/qb6-gate-fingerprint, /usr/local/bin/qb6-gate-check
    /etc/initcpio/install/qb6-gate            (initcpio-install-qb6-gate)
    /etc/mkinitcpio.conf.d/90-qb6-gate.conf
    /etc/systemd/system/qb6-gate-check.service (enabled)
    then limine-mkinitcpio

## Uninstall

    rm /etc/mkinitcpio.conf.d/90-qb6-gate.conf, run limine-mkinitcpio
