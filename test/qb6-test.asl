/* acpiexec scenario for build.sh: nine _QB6 calls, five real changes. */
DefinitionBlock ("", "SSDT", 2, "TEST", "QB6TEST", 1)
{
    External (_SB_.PC00.LPCB.EC0._QB6, MethodObj)
    External (_SB_.PC00.LPCB.EC0.ACIN, FieldUnitObj)
    External (_SB_.PC00.LPCB.EC0.FTBL, FieldUnitObj)
    External (_SB_.PC00.LPCB.EC0.RSOC, FieldUnitObj)
    External (_SB_.NPCF.DBAC, IntObj)
    Method (\QB6T)
    {
        Debug = "battery, first"
        \_SB.PC00.LPCB.EC0._QB6 ()
        Debug = "battery, repeat x2"
        \_SB.PC00.LPCB.EC0._QB6 ()
        \_SB.PC00.LPCB.EC0._QB6 ()
        Debug = "plugged in"
        \_SB.PC00.LPCB.EC0.ACIN = One
        \_SB.PC00.LPCB.EC0._QB6 ()
        Debug = "plugged, repeat"
        \_SB.PC00.LPCB.EC0._QB6 ()
        Debug = "unplugged"
        \_SB.PC00.LPCB.EC0.ACIN = Zero
        \_SB.PC00.LPCB.EC0._QB6 ()
        Debug = "FTBL=2, RSOC=80 (above 50%)"
        \_SB.PC00.LPCB.EC0.FTBL = 0x02
        \_SB.PC00.LPCB.EC0.RSOC = 80
        \_SB.PC00.LPCB.EC0._QB6 ()
        \_SB.PC00.LPCB.EC0._QB6 ()
        Debug = "RSOC=40 (below 50%)"
        \_SB.PC00.LPCB.EC0.RSOC = 40
        \_SB.PC00.LPCB.EC0._QB6 ()
        Debug = "done"
    }
}
