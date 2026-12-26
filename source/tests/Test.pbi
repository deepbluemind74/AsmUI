; Test.pbi - gemeinsame Hilfen der Testprogramme
;
; Jede Prüfung schreibt eine Zeile "ok" oder "FAIL". Die letzte Zeile "RESULT" gibt es nur, wenn
; das Programm bis zum Ende gelaufen ist; tools\Test.ps1 verlangt sie. Rückgabewert: 0 = alles in
; Ordnung, 1 = Prüfung fehlgeschlagen, 3 = Absturz.

CompilerIf #PB_Compiler_IsMainFile
  CompilerError "Test.pbi ist nur eine Include-Datei. Bitte eine der Dateien *Tests.pb starten."
CompilerEndIf

EnableExplicit

Global TestPassed, TestFailed, TestLast$

Procedure Check(ok, name$, detail$ = "")
  TestLast$ = name$
  If ok
    TestPassed + 1
    PrintN("ok    " + name$)
  Else
    TestFailed + 1
    PrintN("FAIL  " + name$ + detail$)
  EndIf
EndProcedure

Procedure CheckQuad(actual.q, expected.q, name$)
  Check(Bool(actual = expected), name$, ": $" + Hex(actual) + " statt $" + Hex(expected))
EndProcedure

Procedure TestCrash()
  PrintN("CRASH nach '" + TestLast$ + "': " + ErrorMessage() + ", Adresse $" + Hex(ErrorAddress()))
  End 3
EndProcedure

Procedure TestEnd()
  PrintN("RESULT ok=" + Str(TestPassed) + " fail=" + Str(TestFailed))
  CompilerIf #PB_Compiler_Debugger ; aus der PureBasic-IDE gestartet: Fenster offen lassen
    Input()
  CompilerEndIf
  End Bool(TestFailed > 0 Or TestPassed = 0)
EndProcedure

; --- Ergebnisse des ABI-Wächters (src\abi\guard.inc) ----------------------------------------------

CompilerIf #GUARD
  Import ""
    AUI_GuardRecords.i()
  EndImport

  Structure GuardRecord
    *name
    *types
    calls.l
    mask.l
  EndStructure

  ; Fehlermaske als Text, zum Beispiel "rbx xmm7"
  Procedure.s GuardText(mask.q)
    Protected bit, text$, names$ = "Richtungsflag,MXCSR,x87/MMX,rbx,rsp,rbp,rsi,rdi,Stack des Aufrufers,,,,r12,r13,r14,r15"
    For bit = 0 To 31
      If mask >> bit & 1
        If bit < 16
          text$ + " " + StringField(names$, bit + 1, ",")
        Else
          text$ + " xmm" + Str(bit - 16)
        EndIf
      EndIf
    Next
    If text$ = "" : text$ = " nichts" : EndIf
    ProcedureReturn Mid(text$, 2)
  EndProcedure

  Procedure GuardFind(name$)
    Protected *record.GuardRecord = AUI_GuardRecords()
    While *record\name
      If PeekS(*record\name, -1, #PB_Ascii) = name$ : ProcedureReturn *record : EndIf
      *record + SizeOf(GuardRecord)
    Wend
    PrintN("FAIL  Funktion " + name$ + " fehlt in der Tabelle des Wächters")
    End 1
  EndProcedure

  ; Vergleicht die Fehlermaske einer Funktion und setzt sie zurück
  Procedure CheckMask(function$, expected.q, name$)
    Protected *record.GuardRecord = GuardFind(function$)
    Protected mask.q = *record\mask & $FFFFFFFF
    *record\mask = 0
    Check(Bool(mask = expected), name$, ": gemeldet " + GuardText(mask) + ", erwartet " + GuardText(expected))
  EndProcedure

  ; Zum Schluss: Jede öffentliche Funktion wurde aufgerufen und hat die ABI eingehalten.
  ; skip$ = Anfänge von Namen, die ein anderes Testprogramm prüft, mit Komma getrennt
  Procedure CheckAllFunctions(skip$ = "")
    Protected *record.GuardRecord = AUI_GuardRecords(), name$, prefix$, i, used
    While *record\name
      name$ = PeekS(*record\name, -1, #PB_Ascii) : used = #True
      For i = 1 To CountString(skip$, ",") + 1
        prefix$ = StringField(skip$, i, ",")
        If prefix$ And Left(name$, Len(prefix$)) = prefix$ : used = #False : EndIf
      Next
      If used
        Check(Bool(*record\calls > 0), name$ + " wurde getestet")
        CheckMask(name$, 0, name$ + " hält die ABI ein")
      EndIf
      *record + SizeOf(GuardRecord)
    Wend
  EndProcedure
CompilerEndIf

SetErrorMode_(#SEM_FAILCRITICALERRORS | #SEM_NOGPFAULTERRORBOX) ; ein Absturz darf kein Fenster öffnen
OpenConsole()
OnErrorCall(@TestCrash())
