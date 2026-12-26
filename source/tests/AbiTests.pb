; AbiTests.pb - prüft proc.inc, api.inc und guard.inc an den Funktionen aus fixtures\AbiFixture.asm

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/AbiFixture.pbi"

Define what, *record.GuardRecord

; --- Parameter und Rückgabewerte ---

CheckQuad(Fixture::Params(1, 20, 300.0, 4000.0, 50000, 600000.0, 7000000.0, 80000000, "A"), 65087654321, "neun Parameter aller Typen")
CheckQuad(Fixture::Params(-1, -20, -300.0, -4000.0, -50000, -600000.0, -7000000.0, -80000000, "A"), 64912345679, "neun negative Parameter")
CheckQuad(Fixture::ReturnLong(-5), -5, "Rückgabe .l negativ")
CheckQuad(Fixture::ReturnLong($7FFFFFFF), $7FFFFFFF, "Rückgabe .l Maximum")
CheckQuad(Fixture::ReturnQuad($123456789ABCDEF0), $123456789ABCDEF0, "Rückgabe .i mit 64 Bit")
Check(Bool(Fixture::ReturnFloat(-1.5) = -1.5), "Rückgabe .f")
Check(Bool(Fixture::ReturnDouble(1e300) = 1e300), "Rückgabe .d")

; --- Füllwerte des Wächters ---

CheckQuad(Fixture::RawLong(7), $BAD0C0DE00000007, "obere Hälfte eines .l im Register ist ungültig")
CheckQuad(Fixture::RawStackLong(1, 2, 3, 4, 7), $BAD0C0DE00000007, "obere Hälfte eines .l auf dem Stack ist ungültig")
CheckQuad(Fixture::UnusedRegister(7), $BAD0C0DE00000001, "freies Parameterregister ist ungültig")
CheckQuad(Fixture::FloatInteger(1.0), $BAD0C0DE00000000, "Register zu einem .d-Parameter ist ungültig")
CheckQuad(Fixture::Uninitialized(), $BAD0C0DEBAD0C0DE, "uninitialisierte lokale Variable fällt auf")

; --- Stackframes und Unwind-Daten ---

CheckQuad(Fixture::FrameAlignment(), 0, "Stack in neun Framevarianten auf 16 Byte ausgerichtet")

Procedure CheckUnwind(which, minimumSteps, name$)
  Protected result.q = Fixture::UnwindSteps(which)
  Protected steps = result >> 32 & $FFFFFFFF, mask.q = result & $FFFFFFFF
  Check(Bool(mask = 0 And steps >= minimumSteps), "Unwind nach jedem Befehl, " + name$, ": Fehlermaske $" + Hex(mask) + ", " + Str(steps) + " Befehle geprüft")
EndProcedure

CheckUnwind(0, 4, "ohne Register")
CheckUnwind(1, 4, "Frame mit 0 Byte")
CheckUnwind(2, 14, "rbx, r12 und xmm6")
CheckUnwind(3, 55, "alle Register und großer Frame")

; --- Der Wächter erkennt jeden Verstoß, und nur den ---

Procedure CheckDamage(what, expected.q, name$)
  Fixture::Destroy(what)
  CheckMask("Destroy", expected, "erkannt: " + name$)
  Fixture::NestedDestroy(what)
  CheckMask("Destroy", expected, "erkannt im verschachtelten Aufruf: " + name$)
  CheckMask("NestedDestroy", 0, "behoben: " + name$)
EndProcedure

Fixture::PreserveAll()
CheckMask("PreserveAll", 0, "kein Fehlalarm, wenn alle Register gesichert werden")
CheckDamage(-1, 0, "gar nichts")
CheckDamage(41, 0, "nichts, der Shadow Space gehört der Funktion")

For what = 0 To 31
  Select what
    Case 0 To 8, 12 To 15, 22 To 31
      CheckDamage(what, 1 << what, GuardText(1 << what))
  EndSelect
Next
CheckDamage(40, 1 << 2, "x87-Steuerwort")

*record = GuardFind("ReturnDouble")
what = *record\calls
Check(Bool(Fixture::NestedReturn(2.25) = 2.25), "Rückgabewert über zwei Wächter")
CheckQuad(*record\calls, what + 1, "Aufrufe werden gezählt")

CheckAllFunctions()
TestEnd()
