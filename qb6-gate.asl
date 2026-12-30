/*
 * Replacement for the firmware's EC query _QB6 on the ASUS ROG Zephyrus G16
 * GU605CW (BIOS 310 and 314, DSDT "_ASUS_ Notebook" 0x01072009).
 *
 * The firmware's _QB6 runs with every battery update (EC query 0x3F, about
 * every 2-3 minutes) and calls SPAB, which always sends Notify(NPCF, 0xC0).
 * The NVIDIA driver handles that notify by waking the dGPU, which then
 * stays up about 20 s for nothing: on battery SPAB just writes the same
 * Dynamic Boost flags (DBAC/DBDC) again.
 *
 * This version makes the same decision as the original, but only calls
 * SPAB when DBAC/DBDC would actually change: on plug/unplug and when the
 * battery crosses 50% in the FTBL == 2 case. Every other firmware path that
 * changes NPCF (power profiles, the ASUS WMI Dynamic Boost call) notifies on
 * its own and is untouched.
 *
 * Needs the DSDT with the original method renamed _QB6 -> XQB6
 * (patch-dsdt.py); otherwise this table fails to load (AE_ALREADY_EXISTS).
 */
DefinitionBlock ("", "SSDT", 2, "B1NKU", "QB6GATE", 0x00000001)
{
    External (_SB_.PC00.LPCB.EC0, DeviceObj)
    External (_SB_.PC00.LPCB.EC0.FTBL, FieldUnitObj)
    External (_SB_.PC00.LPCB.EC0.ACIN, FieldUnitObj)
    External (_SB_.PC00.LPCB.EC0.RSOC, FieldUnitObj)
    External (_SB_.PC00.LPCB.EC0.NDF9, FieldUnitObj)
    External (_SB_.PC00.LPCB.EC0.SPAB, MethodObj)
    External (_SB_.NPCF, DeviceObj)
    External (_SB_.NPCF.DBAC, IntObj)
    External (_SB_.NPCF.DBDC, IntObj)

    Scope (\_SB.PC00.LPCB.EC0)
    {
        Method (_QB6, 0, NotSerialized)  // _Qxx: EC Query
        {
            /* Same branches as the firmware's _QB6 (now XQB6). Local0 = SPAB argument. */
            Local0 = Zero
            If ((FTBL == 0x02))
            {
                If ((ACIN == One))
                {
                    Local0 = One
                }
                ElseIf ((RSOC > 0x32))
                {
                    Local0 = One
                }
                Else
                {
                    NDF9 = Zero
                }
            }
            ElseIf ((ACIN == One))
            {
                Local0 = One
            }

            /* SPAB(One) sets DBAC = DBDC = Zero; SPAB(Zero) sets them to One. */
            If (Local0)
            {
                Local1 = Zero
            }
            Else
            {
                Local1 = One
            }

            If (CondRefOf (\_SB.NPCF))
            {
                If (((\_SB.NPCF.DBAC != Local1) || (\_SB.NPCF.DBDC != Local1)))
                {
                    SPAB (Local0)
                }
            }
        }
    }
}
