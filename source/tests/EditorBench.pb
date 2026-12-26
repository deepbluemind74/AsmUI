; EditorBench.pb - misst, wie lange der Editor vom Tastendruck bis zum fertigen Bild braucht. Kein Test, nur Messwerte.
; Vorher tools\Test.ps1 ausführen, das baut den Prüfkörper.
;   pbcompiler tests\EditorBench.pb /CONSOLE /DPIWINDOWAWARE /OUTPUT build\test\EditorBench.exe
#GUARD = 0
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window0/AsmUI.pbi"
XIncludeFile "Window.pbi"

#Rounds = 60

Global view, window, editor, frequency.q, StartTime.q, Dim Times.d(#Rounds - 1), Taken

Procedure Begin()
  QueryPerformanceCounter_(@StartTime)
EndProcedure

Procedure Done() ; bis das Bild fertig ist
  Protected stop.q
  UpdateWindow_(window) : GdiFlush_() : QueryPerformanceCounter_(@stop)
  Times(Taken) = (stop - StartTime) * 1000.0 / frequency : Taken + 1
EndProcedure

Procedure.s Result() ; Median und längste Zeit
  Protected text$
  SortArray(Times(), #PB_Sort_Descending, 0, Taken - 1)
  text$ = RSet(StrD(Times(Taken / 2), 2), 9) + RSet(StrD(Times(0), 2), 9) : Taken = 0
  ProcedureReturn text$
EndProcedure

Procedure Hold(control)
  Protected Dim state.a(255)
  state(#VK_CONTROL) = control * $80 : SetKeyboardState_(@state(0))
EndProcedure

Procedure Press(key, control = #False)
  Hold(control) : SendMessage_(window, #WM_KEYDOWN, key, 1) : Hold(#False)
EndProcedure

Procedure Wheel(delta)
  Protected point.POINT
  point\x = 50 : point\y = 50 : ClientToScreen_(window, @point)
  SendMessage_(window, #WM_MOUSEWHEEL, (delta & $FFFF) << 16, (point\x & $FFFF) | (point\y & $FFFF) << 16)
EndProcedure

; line = Zeichen je Absatz, 0 = ein einziger
Procedure Bench(size, line, wrap)
  Protected i, place, text$, set.d, name$
  text$ = "Der schnelle braune Fuchs springt über den faulen Hund, und Grüße an Zoë. "
  While Len(text$) < size : text$ + text$ : Wend : text$ = Left(text$, size)
  i = line : While i And i < size : PokeU(@text$ + i * 2, 10) : i + line : Wend
  Begin() : AUI::ControlSetText(editor, text$) : AUI::EditorSetWrap(editor, wrap) : Done() : set = Times(0) : Taken = 0
  text$ = "" : name$ = RSet(Str(size), 9) + RSet(Str(line), 6) + StringField("  nein,    ja", wrap + 1, ",")
  For place = 0 To 2
    AUI::TextFieldSelect(editor, size / 2 * place, 0) : UpdateWindow_(window)
    For i = 1 To #Rounds : Begin() : SendMessage_(window, #WM_CHAR, 'x', 1) : Done() : Next
    name$ + Result()
  Next
  AUI::TextFieldSelect(editor, size / 2, 0) : UpdateWindow_(window)
  For i = 1 To #Rounds : Begin() : Press(#VK_RETURN) : Done() : Next : name$ + Result()
  For i = 1 To #Rounds : Begin() : Press(#VK_DOWN) : Done() : Next : name$ + Result()
  For i = 1 To #Rounds : Begin() : Wheel(-120) : Done() : Next : name$ + Result()
  For i = 1 To 10 : Press(#VK_HOME, #True) : UpdateWindow_(window) : Begin() : Press(#VK_END, #True) : Done() : Next : name$ + Result()
  For i = 1 To 10 : Begin() : AUI::ControlResize(editor, 0, 0, 780 + i, 580) : Done() : Next : name$ + Result()
  For i = 1 To #Rounds : Begin() : AUI::EditorAppend(editor, "Noch eine Zeile" + #LF$) : Done() : Next : name$ + Result()
  PrintN(name$ + RSet(StrD(set, 1), 9))
  text$ = "" : AUI::ControlSetText(editor, "")
EndProcedure

Define wrap, line
QueryPerformanceFrequency_(@frequency)
OpenTestWindow(0, 820, 620)
AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, 820, 620) : window = AUI::ViewWindow(view)
editor = AUI::EditorCreate(view, 0, 0, 780, 580, "") : AUI::ControlFocus(editor) : Pump()
PrintN("Zeiten in ms vom Tastendruck bis zum fertigen Bild: Median und längste")
PrintN("  Zeichen Zeile Umbr. Tippen Anfang    Tippen Mitte      Tippen Ende       Eingabetaste      Pfeil ab          Mausrad           Strg+Ende         Größe             Anhängen          Setzen")
For wrap = 1 To 0 Step -1
  Bench(1000, 80, wrap) : Bench(32000, 80, wrap) : Bench(1000000, 80, wrap) : Bench(16000000, 80, wrap)
  Bench(1000000, 0, wrap) : Bench(16000000, 0, wrap)
Next
AUI::Shutdown()
