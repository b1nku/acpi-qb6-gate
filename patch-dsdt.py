#!/usr/bin/env python3
"""Rename the DSDT's EC query method _QB6 to XQB6 for qb6-gate.asl.

Usage: patch-dsdt.py dsdt.dat dsdt-patched.aml

Refuses unless the input is the GU605CW DSDT it was written for: valid
checksum, OEM "_ASUS_"/"Notebook", exactly one "_QB6" name that sits in a
Method definition, and no "XQB6" yet. Same length, so nothing else moves.
Bumps the OEM revision by one and fixes the checksum.
"""
import struct
import sys

EXPECTED_OEM = (b"_ASUS_", b"Notebook")


def fail(msg):
    sys.exit(f"patch-dsdt: {msg}")


def main():
    if len(sys.argv) != 3:
        fail("usage: patch-dsdt.py dsdt.dat dsdt-patched.aml")
    data = bytearray(open(sys.argv[1], "rb").read())

    if data[:4] != b"DSDT":
        fail("not a DSDT")
    length = struct.unpack_from("<I", data, 4)[0]
    if length != len(data):
        fail(f"header length {length} != file size {len(data)}")
    if sum(data) & 0xFF:
        fail("input checksum is wrong")
    oem_id, oem_table = bytes(data[10:16]), bytes(data[16:24])
    if (oem_id, oem_table) != EXPECTED_OEM:
        fail(f"unexpected OEM {oem_id!r} {oem_table!r}")

    if data.count(b"XQB6"):
        fail("XQB6 already present (already patched?)")
    if data.count(b"_QB6") != 1:
        fail(f"expected one _QB6, found {data.count(b'_QB6')}")
    at = data.index(b"_QB6")

    # MethodOp (0x14) followed by a 1-4 byte PkgLength, then the name.
    for back in range(2, 6):
        if data[at - back] == 0x14 and (data[at - back + 1] >> 6) == back - 2:
            break
    else:
        fail(f"_QB6 at {at:#x} is not a Method definition")

    data[at:at + 4] = b"XQB6"
    rev = struct.unpack_from("<I", data, 24)[0]
    struct.pack_into("<I", data, 24, rev + 1)
    data[9] = 0
    data[9] = (-sum(data)) & 0xFF

    open(sys.argv[2], "wb").write(data)
    print(f"renamed _QB6 -> XQB6 at {at:#x}, OEM revision {rev:#x} -> {rev + 1:#x}")


main()
