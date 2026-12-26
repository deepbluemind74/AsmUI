; NumberTests.pb - prüft Zahlenfeld und Drehregler: Tippen, Pfeile, Mausrad, Drehen, Zeichnen
;
; Zwei Modelle in PureBasic rechnen bei zufälligen Eingaben mit: Text, Cursor und Wert des Zahlenfelds und
; der Winkel am Drehregler. Hilfen stehen in Window.pbi und Control.pbi. Alles, was das Zahlenfeld vom
; Textfeld hat, prüft FieldTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

Import "user32.lib"
  CreateWindowStationW.i(name.i, flags.l, access.l, security.i)
EndImport

Global field, knob, ThreadResult, KeysDown = -1
Global M$, MCaret, MAnchor, MValue, MLow, MHigh, MEvents

; --- Eingaben direkt an das Fenster ---

Procedure Hold(shift, control)
  Protected Dim state.a(255), keys = shift | control << 1
  If keys = KeysDown : ProcedureReturn : EndIf
  KeysDown = keys : state(#VK_SHIFT) = shift * $80 : state(#VK_CONTROL) = control * $80
  SetKeyboardState_(@state(0))
EndProcedure

Procedure Press(key, shift = #False, control = #False)
  Hold(shift, control) : Send(#WM_KEYDOWN, key)
EndProcedure

Procedure Type(text$)
  Protected i
  Hold(#False, #False)
  For i = 1 To Len(text$) : Send(#WM_CHAR, Asc(Mid(text$, i))) : Next
EndProcedure

; Leert das Feld und tippt
Procedure Enter(text$)
  Press('A', #False, #True) : Press(#VK_DELETE) : Type(text$)
EndProcedure

Procedure Wheel(delta, x = 140, y = 115)
  Protected point.POINT : point\x = x : point\y = y : ClientToScreen_(window, @point)
  ProcedureReturn SendMessage_(window, #WM_MOUSEWHEEL, (delta & $FFFF) << 16, (point\x & $FFFF) | (point\y & $FFFF) << 16)
EndProcedure

; Text, Wert, Cursor und Auswahl
Procedure.s Fields()
  Protected start = AUI::TextFieldSelectionStart(field), length = AUI::TextFieldSelectionLength(field)
  ProcedureReturn #DQUOTE$ + AUI::ControlGetText(field) + #DQUOTE$ + " " + Str(AUI::ControlGetValue(field)) + " " + Str(start) + "+" + Str(length)
EndProcedure

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

; Die echte Maus steht nicht über dem Fenster, Windows meldet deshalb gleich, sie habe es verlassen
Procedure NoLeave(code, wParam, *message.MSG)
  If code >= 0 And *message\message = #WM_MOUSELEAVE : *message\message = #WM_NULL : EndIf
  ProcedureReturn CallNextHookEx_(0, code, wParam, *message)
EndProcedure

Procedure ForeignThread(unused)
  ThreadResult = AUI::NumberFieldCreate(view, 0, 0, 1, 1, 0, 1) + AUI::KnobCreate(view, 0, 0, 1, 1, 0, 1)
EndProcedure

; --- Modell des Zahlenfelds ---

; Zahl im Text, -1 << 40 = keine
Procedure.q Number(text$)
  If text$ = "" Or text$ = "-" : ProcedureReturn -1 << 40 : EndIf
  ProcedureReturn Val(text$)
EndProcedure

Procedure.q Limit(value.q)
  If value > MHigh : value = MHigh : EndIf
  If value < MLow : value = MLow : EndIf
  ProcedureReturn value
EndProcedure

Procedure Typed()
  Protected value.q = Number(M$)
  If value <> -1 << 40 And Limit(value) = value And value <> MValue : MValue = value : MEvents + 1 : EndIf
EndProcedure

; Ersetzt die Auswahl, wenn dabei eine Zahl entstehen kann
Procedure Insert(text$)
  Protected low = MCaret, high = MAnchor, all$, i, ok = #True
  If low > high : Swap low, high : EndIf
  all$ = Left(M$, low) + text$ + Mid(M$, high + 1)
  If Len(all$) > 11 : ok = #False : EndIf
  For i = 1 To Len(all$)
    If FindString("0123456789", Mid(all$, i, 1)) = 0 And (i > 1 Or Left(all$, 1) <> "-" Or MLow >= 0) : ok = #False : EndIf
  Next
  If ok : M$ = all$ : MCaret = low + Len(text$) : MAnchor = MCaret : Typed() : EndIf
EndProcedure

Procedure Erase(back)
  Protected low = MCaret, high = MAnchor
  If low > high : Swap low, high : EndIf
  If low = high : If back : low - 1 : Else : high + 1 : EndIf : EndIf
  If low < 0 Or high > Len(M$) : ProcedureReturn : EndIf
  M$ = Left(M$, low) + Mid(M$, high + 1) : MCaret = low : MAnchor = low : Typed()
EndProcedure

Procedure Count(delta)
  Protected value.q = Number(M$) : If value = -1 << 40 : value = MValue : EndIf
  M$ = Str(Limit(Limit(value) + delta)) : MAnchor = 0 : MCaret = Len(M$) : Typed()
EndProcedure

; Setzt den Text neu, wenn er nicht schon so dasteht
Procedure Show(value.q)
  If M$ <> Str(value) : M$ = Str(value) : MCaret = Len(M$) : MAnchor = MCaret : EndIf
EndProcedure

Procedure Settle()
  Protected value.q = Number(M$) : If value = -1 << 40 : value = MValue : EndIf
  value = Limit(value) : Show(value) : If value <> MValue : MValue = value : MEvents + 1 : EndIf
EndProcedure

Procedure.s Model()
  If MCaret < MAnchor : ProcedureReturn #DQUOTE$ + M$ + #DQUOTE$ + " " + Str(MValue) + " " + Str(MCaret) + "+" + Str(MAnchor - MCaret) : EndIf
  ProcedureReturn #DQUOTE$ + M$ + #DQUOTE$ + " " + Str(MValue) + " " + Str(MAnchor) + "+" + Str(MCaret - MAnchor)
EndProcedure

; --- Modell des Drehreglers, Mitte bei 140, 140 ---

Procedure.d Angle(x, y)
  Protected dx.d = 2 * x + 1 - 280, dy.d = 2 * y + 1 - 280
  If dx * dx + dy * dy < 64 : ProcedureReturn 999 : EndIf
  ProcedureReturn Degree(ATan2(-dy, dx))
EndProcedure

Procedure AngleValue(turn.d, low, high)
  If turn < -135 : turn = -135 : ElseIf turn > 135 : turn = 135 : EndIf
  ProcedureReturn low + Round((turn + 135) / 270 * (high - low), #PB_Round_Nearest)
EndProcedure

; Breite der obersten minus der untersten Zeile eines kleinen Pfeils: Der obere wird nach unten breiter
Procedure Taper(handle, lower)
  Protected x, y, first, last, top = -1, bottom, right = AUI::TestGet(handle, 3), up = AUI::TestGet(handle, 2), middle = (up + AUI::TestGet(handle, 4)) / 2
  If lower : up = middle - 3 : middle + 12 : EndIf
  For y = up + 3 To middle - 1 : first = 0
    For x = right - 20 To right - 4 : If Pixel(x, y) & $FF < $C0 : last = x : If first = 0 : first = x : EndIf : EndIf : Next
    If first : If top < 0 : top = last - first : EndIf : bottom = last - first : EndIf
  Next : If top < 0 : ProcedureReturn 0 : EndIf : ProcedureReturn top - bottom
EndProcedure

Define a, b, c, i, j, k, n, x, y, ok, before, error, detail$, text$, thread, value, slider, other, drag, turn.d, last.d, angle.d, delta.d
Define box.RECT, more.RECT, message.MSG, mutex, station, oldStation

; --- Fehler ---

OpenTestWindow(0, #W, #H)
CheckQuad(AUI::NumberFieldCreate(0, 0, 0, 1, 1, 0, 1), 0, "Zahlenfeld ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "Zahlenfeld ohne Init")
CheckQuad(AUI::KnobCreate(0, 0, 0, 1, 1, 0, 1), 0, "Drehregler ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "Drehregler ohne Init")
AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
value = GetSysColor_(#COLOR_BTNFACE) : Ground = RGB(Blue(value), Green(value), Red(value))
CheckQuad(AUI::NumberFieldCreate(4711, 0, 0, 1, 1, 0, 1), 0, "View, die es nicht gibt") : CheckError(AUI::#ErrorCode_InvalidHandle, "View, die es nicht gibt")
CheckQuad(AUI::KnobCreate(4711, 0, 0, 1, 1, 0, 1), 0, "Drehregler auch") : CheckError(AUI::#ErrorCode_InvalidHandle, "Drehregler auch")
k = AUI::NumberFieldCreate(view, 20, 20, 120, 30, -5, 5) : AUI::ControlSetValue(k, 0) : ShotAway() : Check(Bool(Taper(k, 0) < 0), "der obere Pfeil zeigt nach oben", ": " + Str(Taper(k, 0))) : Check(Bool(Taper(k, 1) > 0), "der untere nach unten", ": " + Str(Taper(k, 1))) : AUI::ObjectFree(k)
field = AUI::NumberFieldCreate(view, 100, 100, 120, 30, 5, 50) : Check(field, "NumberFieldCreate") : CheckText(Fields(), ~"\"5\" 5 1+0", "beginnt beim kleinsten Wert")
CheckQuad(AUI::ControlSetText(field, "7"), 0, "ControlSetText") : CheckError(AUI::#ErrorCode_WrongType, "ControlSetText")
CheckQuad(AUI::TextFieldSetPassword(field, 1), 0, "kein Passwort") : CheckError(AUI::#ErrorCode_WrongType, "kein Passwort")
knob = AUI::KnobCreate(view, 300, 100, 80, 80, -10, 10) : Check(knob, "KnobCreate") : CheckQuad(AUI::ControlGetValue(knob), -10, "beginnt beim kleinsten Wert")
CheckQuad(AUI::ControlSetText(knob, "x"), 0, "Drehregler ohne Text") : CheckError(AUI::#ErrorCode_WrongType, "Drehregler ohne Text")
CheckQuad(AUI::TextFieldSelect(knob, 0, 0), 0, "Drehregler ist kein Feld") : CheckError(AUI::#ErrorCode_WrongType, "Drehregler ist kein Feld")
before = AUI::TestCounter(0) : thread = CreateThread(@ForeignThread(), 0) : WaitThread(thread, 10000)
Check(Bool(ThreadResult = 0 And AUI::TestCounter(0) = before), "fremder Thread wird abgewiesen") : AUI::ObjectFree(knob)

; --- Zahlenfeld: vom Programm ---

CheckQuad(AUI::ControlSetValue(field, 42), 1, "ControlSetValue") : CheckText(Fields(), ~"\"42\" 42 2+0", "ControlSetValue")
AUI::ControlSetValue(field, 99) : CheckText(Fields(), ~"\"50\" 50 2+0", "zu groß") : AUI::ControlSetValue(field, -99) : CheckText(Fields(), ~"\"5\" 5 1+0", "zu klein")
CheckQuad(AUI::ControlSetRange(field, 10, 20), 1, "ControlSetRange") : CheckText(Fields(), ~"\"10\" 10 2+0", "ein neuer Bereich begrenzt")
AUI::ControlSetRange(field, 30, -5) : CheckText(Fields(), ~"\"30\" 30 2+0", "größter Wert kleiner als der kleinste")
AUI::ControlSetRange(field, -2147483648, 2147483647) : AUI::ControlSetValue(field, -2147483648) : CheckText(Fields(), ~"\"-2147483648\" -2147483648 11+0", "kleinste Zahl") : AUI::ControlSetValue(field, 2147483647) : CheckText(Fields(), ~"\"2147483647\" 2147483647 10+0", "größte Zahl")
AUI::ControlFocus(field) : Press(#VK_UP) : CheckText(Fields(), ~"\"2147483647\" 2147483647 0+10", "weiter geht es nicht") : AUI::ControlSetValue(field, -2147483640) : Press(#VK_NEXT) : CheckText(Fields(), ~"\"-2147483648\" -2147483648 0+11", "nach unten auch nicht")
AUI::ControlSetValue(field, 0) : CheckText(Fields(), ~"\"0\" 0 1+0", "Null") : Pump() : Clicks = 0 : AUI::ControlSetValue(field, 7) : CheckEvents(0, 0, 0, "ControlSetValue meldet nichts")

; --- Tippen ---

AUI::ControlSetRange(field, 10, 200) : Enter("") : CheckText(Fields(), ~"\"\" 10 0+0", "leer: der Wert bleibt") : Type("1") : CheckText(Fields(), ~"\"1\" 10 1+0", "zu klein: der Wert bleibt") : CheckEvents(0, 0, 0, "bis hier kein Ereignis")
Type("5") : CheckText(Fields(), ~"\"15\" 15 2+0", "erlaubt: der Wert folgt") : CheckEvents(1, AUI::#Event_Change, field, "erlaubt") : Type("0") : CheckText(Fields(), ~"\"150\" 150 3+0", "Null hinten") : Type("0") : CheckText(Fields(), ~"\"1500\" 150 4+0", "zu groß: der Wert bleibt")
Press(#VK_RETURN) : CheckText(Fields(), ~"\"200\" 200 3+0", "die Eingabetaste nimmt den nächsten erlaubten") : CheckEvents(2, AUI::#Event_Change, field, "die Eingabetaste") : Type("a.,+ -") : CheckText(Fields(), ~"\"200\" 200 3+0", "nur Ziffern, ohne negative Werte auch kein Minus") : CheckEvents(0, 0, 0, "nur Ziffern")
Enter("") : Press(#VK_RETURN) : CheckText(Fields(), ~"\"200\" 200 3+0", "leer: der letzte Wert kommt zurück") : Enter("0042") : CheckText(Fields(), ~"\"0042\" 42 4+0", "führende Nullen") : Press(#VK_RETURN) : CheckText(Fields(), ~"\"42\" 42 2+0", "verschwinden") : Pump() : Clicks = 0
AUI::ControlSetRange(field, -100, 100) : Enter("-") : CheckText(Fields(), ~"\"-\" 42 1+0", "nur das Vorzeichen") : Type("7") : CheckText(Fields(), ~"\"-7\" -7 2+0", "negativ") : Type("-") : CheckText(Fields(), ~"\"-7\" -7 2+0", "Minus nur vorn") : Press(#VK_HOME) : Type("5-") : CheckText(Fields(), ~"\"-7\" -7 0+0", "davor kommt nichts") : Press(#VK_DELETE) : CheckText(Fields(), ~"\"7\" 7 0+0", "Minus löschen") : Type("-") : CheckText(Fields(), ~"\"-7\" -7 1+0", "und wieder davor")
AUI::ControlSetRange(field, -2147483648, 2147483647) : AUI::ControlSetValue(field, 1) : Enter("-99999999999999") : Check(Bool(AUI::ControlGetText(field) = "-9999999999"), "höchstens elf Zeichen") : Press(#VK_RETURN) : CheckQuad(AUI::ControlGetValue(field), -2147483648, "weit daneben") : Pump() : Clicks = 0
AUI::ControlSetRange(field, 10, 200) : AUI::ControlSetValue(field, 20) : other = AUI::ButtonCreate(view, 10, 10, 50, 30, "") : Enter("3") : AUI::ControlFocus(other) : CheckText(Fields(), ~"\"10\" 10 2+0", "ohne Fokus wird aufgeräumt") : CheckEvents(1, AUI::#Event_Change, field, "ohne Fokus wird aufgeräumt")
AUI::ControlFocus(field) : Enter("7") : AUI::ControlSetRange(field, 0, 5) : CheckText(Fields(), ~"\"5\" 5 1+0", "neuer Bereich beim Tippen") : AUI::ControlSetRange(field, 10, 200) : Pump() : Clicks = 0

; --- Rückgängig und Zwischenablage ---

AUI::ControlSetValue(field, 20) : Press(#VK_UP) : Press(#VK_UP) : Press(#VK_UP) : CheckText(Fields(), ~"\"23\" 23 0+2", "drei Schritte") : Press('Z', #False, #True) : CheckText(Fields(), ~"\"20\" 20 2+0", "Rückgängig macht sie auf einmal zurück") : CheckEvents(4, AUI::#Event_Change, field, "der Wert folgt auch dabei") : Press('Y', #False, #True) : CheckQuad(AUI::ControlGetValue(field), 23, "Wiederholen")
mutex = CreateMutex_(0, 0, "AsmUI-Test-Clipboard") : oldStation = GetProcessWindowStation_() ; wie in FieldTests.pb
If WaitForSingleObject_(mutex, 15000) <> #WAIT_TIMEOUT : station = CreateWindowStationW(0, 0, $2000000, 0) : EndIf
If station And SetProcessWindowStation_(station)
  Restore Pastes
  Repeat
    Read.s text$ : Read.s detail$ : If text$ = "" : Break : EndIf
    AUI::ControlSetRange(field, -500, 5000) : AUI::ControlSetValue(field, 20) : Press('A', #False, #True) : SetClipboardText(text$) : Press('V', #False, #True) : CheckText(AUI::ControlGetText(field), detail$, "Einfügen von '" + RemoveString(text$, #CRLF$) + "'")
  ForEver
  AUI::ControlSetValue(field, 20) : Press(#VK_HOME) : SetClipboardText("-3") : Press('V', #False, #True) : CheckText(AUI::ControlGetText(field), "-320", "Einfügen vor die Zahl") : Press('V', #False, #True) : CheckText(AUI::ControlGetText(field), "-320", "in die Zahl nicht")
  AUI::ControlSetRange(field, 0, 5000) : AUI::ControlSetValue(field, 20) : Press('A', #False, #True) : Press('V', #False, #True) : CheckText(AUI::ControlGetText(field), "20", "Minus, wo es keine negativen gibt")
  Press('C', #False, #True) : Check(Bool(GetClipboardText() = "20"), "Kopieren") : ClearClipboard() : SetProcessWindowStation_(oldStation) : CloseWindowStation_(station)
Else
  PrintN("NOT TESTED  Zwischenablage, sie ließ sich nicht abtrennen")
EndIf
ReleaseMutex_(mutex) : CloseHandle_(mutex) : AUI::ControlSetRange(field, 10, 200) : Pump() : Clicks = 0
DataSection
  Pastes:
  Data.s "35", "35", "  35 ", "35", "35" + #CRLF$, "35", "-40", "-40", "3,5", "20", "1.234", "20", "3 5", "20", "abc", "20", "12345678901234", "20", "7€", "20", "--3", "20", "", ""
EndDataSection

; --- Pfeile: Tasten, Maus, Mausrad ---

AUI::ControlSetValue(field, 100) : AUI::ControlFocus(field) : Press(#VK_UP) : CheckText(Fields(), ~"\"101\" 101 0+3", "Pfeil hoch, die Zahl ist markiert") : Press(#VK_DOWN) : Press(#VK_DOWN) : CheckQuad(AUI::ControlGetValue(field), 99, "Pfeil runter") : Press(#VK_PRIOR) : CheckQuad(AUI::ControlGetValue(field), 109, "Bild auf") : Press(#VK_NEXT) : Press(#VK_NEXT) : CheckQuad(AUI::ControlGetValue(field), 89, "Bild ab") : CheckEvents(6, AUI::#Event_Change, field, "jeder Schritt ein Ereignis")
Enter("5000") : Press(#VK_DOWN) : CheckQuad(AUI::ControlGetValue(field), 199, "von einer zu großen Zahl geht es vom Ende aus weiter") : Enter("") : Press(#VK_UP) : CheckQuad(AUI::ControlGetValue(field), 200, "aus einem leeren Feld vom Wert aus") : Pump() : Clicks = 0 : Press(#VK_UP) : CheckEvents(0, 0, 0, "am Ende kein Ereignis")
AUI::ControlSetValue(field, 100) : Click(208, 105) : CheckText(Fields(), ~"\"101\" 101 0+3", "Klick auf den oberen Pfeil") : Click(208, 125) : Click(208, 125) : CheckQuad(AUI::ControlGetValue(field), 99, "Klick auf den unteren") : CheckEvents(3, AUI::#Event_Change, field, "Klicks")
AUI::ControlFocus(other) : Click(208, 105) : CheckQuad(AUI::TestFocus(view), field, "ein Klick auf den Pfeil gibt den Fokus") : Click(115, 115) : CheckQuad(AUI::ControlGetValue(field), 100, "Klick in den Text zählt nicht") : CheckQuad(AUI::TextFieldSelectionLength(field), 0, "sondern setzt den Cursor") : Mouse(view, #WM_LBUTTONDOWN, 208, 105) : Mouse(view, #WM_MOUSEMOVE, 110, 105) : CheckQuad(AUI::TextFieldSelectionLength(field), 3, "vom Pfeil aus gezogen wählt keinen Text") : Mouse(view, #WM_LBUTTONUP, 110, 105)
; Gehalten: erst nach einer Pause, dann schneller. Steht die Maus daneben, pausiert es
AUI::ControlSetValue(field, 100) : Mouse(view, #WM_LBUTTONDOWN, 208, 105) : Send(#WM_TIMER, 2, 0) : Send(#WM_TIMER, 2, 0) : CheckQuad(AUI::ControlGetValue(field), 103, "gehalten zählt er weiter") : Mouse(view, #WM_MOUSEMOVE, 208, 125) : Send(#WM_TIMER, 2, 0) : CheckQuad(AUI::ControlGetValue(field), 103, "auf dem anderen Pfeil nicht")
Mouse(view, #WM_MOUSEMOVE, 208, 300) : Send(#WM_TIMER, 2, 0) : CheckQuad(AUI::ControlGetValue(field), 103, "daneben auch nicht") : Mouse(view, #WM_MOUSEMOVE, 208, 105) : Send(#WM_TIMER, 2, 0) : CheckQuad(AUI::ControlGetValue(field), 104, "zurück geht es weiter") : Mouse(view, #WM_LBUTTONUP, 208, 105) : Send(#WM_TIMER, 2, 0) : CheckQuad(AUI::ControlGetValue(field), 104, "losgelassen ist Schluss")
Mouse(view, #WM_LBUTTONDOWN, 101, 115) : Mouse(view, #WM_MOUSEMOVE, 150, 115) : CheckQuad(AUI::TextFieldSelectionLength(field), 3, "danach wählt Ziehen wieder Text aus") : Mouse(view, #WM_LBUTTONUP, 150, 115)
Mouse(view, #WM_LBUTTONDOWN, 208, 105) : ReleaseCapture_() : Mouse(view, #WM_LBUTTONDOWN, 101, 115) : Mouse(view, #WM_MOUSEMOVE, 150, 115) : CheckQuad(AUI::TextFieldSelectionLength(field), 3, "auch nach einem Abbruch") : Mouse(view, #WM_LBUTTONUP, 150, 115)
Define hook = SetWindowsHookEx_(#WH_GETMESSAGE, @NoLeave(), 0, GetCurrentThreadId_())
AUI::ControlSetValue(field, 100) : Mouse(view, #WM_LBUTTONDOWN, 208, 125) : k = ElapsedMilliseconds() : Repeat : Pump(1) : Delay(5) : Until ElapsedMilliseconds() - k > 300 : CheckQuad(AUI::ControlGetValue(field), 99, "nach 0,3 Sekunden noch nicht") : Repeat : Pump(1) : Delay(5) : Until AUI::ControlGetValue(field) < 96 Or ElapsedMilliseconds() - k > 3000
Check(Bool(AUI::ControlGetValue(field) < 96), "dann von selbst") : ReleaseCapture_() : Pump() : n = AUI::ControlGetValue(field) : k = ElapsedMilliseconds() : Repeat : Pump(1) : Delay(5) : Until ElapsedMilliseconds() - k > 200 : CheckQuad(AUI::ControlGetValue(field), n, "ohne Mausbindung ist Schluss") : Check(Bool(PeekMessage_(@message, window, #WM_TIMER, #WM_TIMER, 0) = 0), "der Timer ist aus") : UnhookWindowsHookEx_(hook)
Mouse(view, #WM_LBUTTONDOWN, 208, 125) : AUI::ObjectFree(field) : Pump() : CheckEvents(Clicks, ClickType, ClickHandle, "mit gehaltenem Pfeil freigeben") : Send(#WM_TIMER, 2, 0) : field = AUI::NumberFieldCreate(view, 100, 100, 120, 30, 10, 200) : AUI::ControlFocus(field) : Clicks = 0
AUI::ControlSetValue(field, 100) : Wheel(120) : CheckQuad(AUI::ControlGetValue(field), 101, "Mausrad hoch") : Wheel(-240) : CheckQuad(AUI::ControlGetValue(field), 99, "Mausrad runter") : Wheel(-60) : CheckQuad(AUI::ControlGetValue(field), 99, "halbe Raste") : Wheel(-60) : CheckQuad(AUI::ControlGetValue(field), 98, "die zweite halbe") : AUI::ControlFocus(other) : Wheel(120) : CheckQuad(AUI::ControlGetValue(field), 98, "ohne Fokus nicht")
AUI::ControlFocus(field) : Enter("7") : Wheel(60) : CheckText(AUI::ControlGetText(field), "7", "eine halbe Raste lässt die Eingabe in Ruhe") : Wheel(-60)
Enter("200") : Press(#VK_UP) : Press('Z', #False, #True) : CheckText(AUI::ControlGetText(field), "", "am Ende entsteht kein leerer Schritt für Rückgängig") : Enter("98") : AUI::ControlFocus(other)
; Gesperrt und nur lesen
AUI::ControlEnable(field, 0) : Click(208, 105) : CheckQuad(AUI::ControlGetValue(field), 98, "gesperrt") : AUI::ControlEnable(field, 1) : AUI::TextFieldSetReadOnly(field, 1) : Click(208, 105) : CheckQuad(AUI::ControlGetValue(field), 98, "nur lesen: Pfeil") : CheckQuad(AUI::TestFocus(view), field, "nur lesen: Fokus") : Press(#VK_UP) : Type("5") : Wheel(120) : CheckQuad(AUI::ControlGetValue(field), 98, "nur lesen: Tasten und Mausrad")
CheckQuad(AUI::ControlSetValue(field, 50), 1, "nur lesen: das Programm darf") : CheckText(AUI::ControlGetText(field), "50", "nur lesen: das Programm darf") : AUI::TextFieldSetReadOnly(field, 0) : Pump() : Clicks = 0
; Ein Pfeil, der nichts mehr ändert, ist auch kein Schritt für Strg+Z
AUI::ControlSetValue(field, 199) : AUI::ControlFocus(field) : Press(#VK_UP) : Press(#VK_UP) : Press(#VK_UP) : Press('Z', #False, #True) : CheckText(AUI::ControlGetText(field), "199", "Strg+Z nach einem Pfeil ohne Wirkung") : Hold(#False, #False)
AUI::ControlSetValue(field, 150) : Mouse(view, #WM_LBUTTONDOWN, 105, 115) : Mouse(view, #WM_MOUSEMOVE, 180, 115) : Mouse(view, #WM_LBUTTONUP, 180, 115) : CheckQuad(AUI::TextFieldSelectionLength(field), 3, "mit der Maus gezogen wählt Text") : Pump() : Clicks = 0

; --- Zahlenfeld zeichnen ---

AUI::ControlSetRange(field, 0, 9) : AUI::ControlSetValue(field, 5) : AUI::ControlFocus(other) : ShotAway() : Ink(197, 102, 218, 115, #Fill, @box) : Check(Bool(box\right And Abs(box\left + box\right - 2 * 207) <= 2), "Pfeil hoch mittig", Edges(@box)) : Ink(197, 115, 218, 128, #Fill, @more) : Check(Bool(more\right And more\left = box\left And more\right = box\right), "Pfeil runter darunter", Edges(@more))
Check(Bool(box\bottom - box\top = more\bottom - more\top And box\bottom - box\top >= 4), "gleich groß", Edges(@box) + Edges(@more)) : n = 0 : For x = 197 To 217 : n + Bool(Red(Pixel(x, 106 + (box\bottom - 106) / 2)) < $90) : Next
; Am Ende des Bereichs sieht der Pfeil gesperrt aus
Procedure Darkest(top, bottom)
  Protected x, y, result = 255
  For y = top To bottom - 1 : For x = 197 To 217 : If Red(Pixel(x, y)) < result : result = Red(Pixel(x, y)) : EndIf : Next : Next
  ProcedureReturn result
EndProcedure
n = Darkest(102, 115) : k = Darkest(116, 128) : Check(Bool(Abs(n - k) < 30), "beide gleich dunkel", ": " + Str(n) + ", " + Str(k)) : AUI::ControlSetValue(field, 9) : ShotAway() : Check(Bool(Darkest(102, 115) > n + 40 And Darkest(116, 128) < n + 30), "oben ist Schluss") : AUI::ControlSetValue(field, 0) : ShotAway() : Check(Bool(Darkest(102, 115) < n + 30 And Darkest(116, 128) > n + 40), "unten ist Schluss")
AUI::ControlSetValue(field, 5) : ShotAway() : n = Darkest(102, 115) : AUI::ControlEnable(field, 0) : ShotAway() : Check(Bool(Darkest(102, 115) > n + 40), "gesperrt: auch die Pfeile") : AUI::ControlEnable(field, 1) : AUI::TextFieldSetReadOnly(field, 1) : ShotAway() : Check(Bool(Darkest(102, 115) > n + 40), "nur lesen: auch die Pfeile") : AUI::TextFieldSetReadOnly(field, 0)
Mouse(view, #WM_MOUSEMOVE, 208, 105) : AUI::ControlFocus(field) : AUI::ControlFocus(other) : UpdateWindow_(window) : Capture(window, #Wide, #High) : CheckPixel(200, 104, #FillHover, "bleibt hell, wenn der Fokus wechselt")
AUI::ControlSetValue(field, 5) : Mouse(view, #WM_MOUSEMOVE, 208, 105) : UpdateWindow_(window) : Capture(window, #Wide, #High) : CheckPixel(200, 104, #FillHover, "Maus über dem oberen") : CheckPixel(200, 125, #White, "nur dort") : Mouse(view, #WM_LBUTTONDOWN, 208, 105) : UpdateWindow_(window) : Capture(window, #Wide, #High) : CheckPixel(200, 104, #FillPressed, "gedrückt") : Mouse(view, #WM_LBUTTONUP, 208, 105) : AUI::ControlFocus(other) : ShotAway() : CheckPixel(200, 104, #White, "wieder normal")
AUI::ControlSetRange(field, 0, 2147483647) : AUI::ControlSetValue(field, 1111111111) : AUI::ControlResize(field, 100, 100, 70, 30) : ShotAway() : Ink(108, 105, 138, 125, #White, @box) : Check(box\right, "Ziffern") : Ink(142, 105, 146, 125, #White, @box) : CheckQuad(box\right, 0, "sie enden vor den Pfeilen")
AUI::ControlResize(field, 100, 100, 10, 5) : ShotAway() : AUI::ControlResize(field, 100, 100, 0, 0) : ShotAway() : AUI::ControlResize(field, 100, 100, 120, 30) : AUI::TestSetDpi(view, 144) : ShotAway() : Ink(296, 155, 326, 172, #Fill, @box) : Check(Bool(box\right And box\bottom - box\top >= 6), "150 %: Pfeil wächst mit", Edges(@box)) : AUI::TestSetDpi(view, 96)
AUI::ObjectFree(field) : Pump() : Clicks = 0

; --- Zahlenfeld: zufällige Eingaben gegen das Modell ---

RandomSeed(20261224) : ok = #True : detail$ = ""
For j = 1 To 40
  MLow = Random(60) - 40 : MHigh = MLow + Random(300) : field = AUI::NumberFieldCreate(view, 100, 100, 120, 30, MLow, MHigh) : AUI::ControlFocus(field) : Press(#VK_END) : M$ = Str(MLow) : MValue = MLow : MCaret = Len(M$) : MAnchor = MCaret : MEvents = 0 : Pump() : Clicks = 0
  For i = 1 To 100
    k = Random(16)
    Select k
      Case 0 To 4 : text$ = Mid("0123456789-", Random(10) + 1, 1) : Type(text$) : Insert(text$)
      Case 5, 6 : Press(#VK_BACK) : Erase(#True)
      Case 7 : Press(#VK_DELETE) : Erase(#False)
      Case 8 : Press(#VK_HOME) : MCaret = 0 : MAnchor = 0
      Case 9 : Press(#VK_END, #True) : MCaret = Len(M$)
      Case 10 : n = Random(3) : Press(Val(StringField("33,34,38,40", n + 1, ","))) : Count(Val(StringField("10,-10,1,-1", n + 1, ",")))
      Case 11 : n = Random(1) : Click(208, 105 + n * 20) : Count(1 - n * 2)
      Case 12 : Press(#VK_RETURN) : Settle()
      Case 13 : AUI::ControlFocus(other) : AUI::ControlFocus(field) : Press(#VK_END) : Settle() : MCaret = Len(M$) : MAnchor = MCaret
      Case 14 : n = Random(500) - 100 : AUI::ControlSetValue(field, n) : MValue = Limit(n) : Show(MValue)
      Case 15 : n = Random(1) * 2 - 1 : Wheel(n * 120) : Count(n)
      Case 16 : MLow = Random(60) - 40 : MHigh = MLow + Random(300) : AUI::ControlSetRange(field, MLow, MHigh) : MValue = Limit(MValue) : Show(MValue)
    EndSelect
    If Fields() <> Model() : ok = #False : detail$ = ": " + Fields() + " statt " + Model() + ", Runde " + Str(j) + ", Schritt " + Str(i) + ", Art " + Str(k) : Break 2 : EndIf
  Next
  Pump() : If Clicks <> MEvents : ok = #False : detail$ = ": " + Str(Clicks) + " Ereignisse statt " + Str(MEvents) + " in Runde " + Str(j) : Break : EndIf
  AUI::ObjectFree(field)
Next
Check(ok, "4000 zufällige Eingaben gleich Modell", detail$) : Pump() : Clicks = 0

; --- Drehregler: Maus, Tasten, Mausrad ---

knob = AUI::KnobCreate(view, 100, 100, 80, 80, 0, 100) : slider = AUI::SliderCreate(view, 300, 100, 100, 30, 0, 100)
Click(140, 105) : CheckQuad(AUI::ControlGetValue(knob), 50, "Klick oben") : CheckEvents(1, AUI::#Event_Change, knob, "Klick oben") : CheckQuad(AUI::TestFocus(view), knob, "er bekommt den Fokus") : Click(105, 139) : CheckQuad(AUI::ControlGetValue(knob), 17, "links") : Click(175, 139) : CheckQuad(AUI::ControlGetValue(knob), 83, "rechts") : Click(170, 170) : CheckQuad(AUI::ControlGetValue(knob), 100, "rechts unten") : Click(110, 170) : CheckQuad(AUI::ControlGetValue(knob), 0, "links unten")
Pump() : Clicks = 0 : Click(140, 140) : CheckQuad(AUI::ControlGetValue(knob), 0, "genau in der Mitte ändert sich nichts") : CheckEvents(0, 0, 0, "genau in der Mitte")
; Durch die Lücke gezogen springt er nicht vom größten auf den kleinsten Wert
Mouse(view, #WM_LBUTTONDOWN, 170, 170) : Mouse(view, #WM_MOUSEMOVE, 145, 178) : Mouse(view, #WM_MOUSEMOVE, 125, 178) : Mouse(view, #WM_MOUSEMOVE, 110, 170) : CheckQuad(AUI::ControlGetValue(knob), 100, "durch die Lücke bleibt er am Ende") : Mouse(view, #WM_MOUSEMOVE, 125, 178) : Mouse(view, #WM_MOUSEMOVE, 145, 178) : Mouse(view, #WM_MOUSEMOVE, 175, 139) : CheckQuad(AUI::ControlGetValue(knob), 83, "und kommt auf demselben Weg zurück") : Mouse(view, #WM_LBUTTONUP, 175, 140)
Pump() : Clicks = 0 : Mouse(view, #WM_MOUSEMOVE, 105, 140) : CheckEvents(0, 0, 0, "ohne Maustaste") : AUI::ControlEnable(knob, 0) : Click(140, 105) : CheckQuad(AUI::ControlGetValue(knob), 83, "gesperrt") : AUI::ControlEnable(knob, 1)
; Tasten wie beim Slider
RandomSeed(7) : ok = #True
For i = 1 To 300
  If i % 50 = 1 : x = Random(200) - 100 : y = x + Random(150) : AUI::ControlSetRange(knob, x, y) : AUI::ControlSetRange(slider, x, y) : AUI::ControlSetValue(knob, x + 3) : AUI::ControlSetValue(slider, x + 3) : EndIf
  k = Random(#VK_DOWN, #VK_PRIOR) : AUI::ControlFocus(knob) : Send(#WM_KEYDOWN, k) : AUI::ControlFocus(slider) : Send(#WM_KEYDOWN, k) : If AUI::ControlGetValue(knob) <> AUI::ControlGetValue(slider) : ok = #False : EndIf
Next
Check(ok, "300 Tasten wie beim Slider") : ok = #True
For i = 1 To 300
  If i % 50 = 1 : x = Random(200) - 100 : y = x + Random(1500) : AUI::ControlSetRange(knob, x, y) : AUI::ControlSetRange(slider, x, y) : AUI::ControlSetValue(knob, x + 30) : AUI::ControlSetValue(slider, x + 30) : EndIf
  k = Random(600) - 300 : AUI::ControlFocus(knob) : Wheel(k) : AUI::ControlFocus(slider) : Wheel(k, 350, 115) : If AUI::ControlGetValue(knob) <> AUI::ControlGetValue(slider) : ok = #False : EndIf
Next
Check(ok, "300-mal Mausrad wie beim Slider") : Pump() : Clicks = 0
AUI::ControlSetRange(knob, 0, 100) : AUI::ControlSetValue(knob, 50) : Wheel(120) : CheckQuad(AUI::ControlGetValue(knob), 50, "Mausrad ohne Fokus") : AUI::ControlFocus(knob) : Wheel(120) : CheckQuad(AUI::ControlGetValue(knob), 52, "eine Raste ist ein Fünfzigstel") : CheckEvents(1, AUI::#Event_Change, knob, "Mausrad") : Mouse(view, #WM_LBUTTONDOWN, 170, 170) : AUI::ControlSetValue(knob, 40) : Mouse(view, #WM_MOUSEMOVE, 170, 170) : CheckQuad(AUI::ControlGetValue(knob), 40, "eine Bewegung ohne Bewegung ändert nichts") : Mouse(view, #WM_LBUTTONUP, 170, 170) : AUI::ControlSetRange(knob, 0, 10) : AUI::ControlSetValue(knob, 5) : Wheel(-120) : CheckQuad(AUI::ControlGetValue(knob), 4, "mindestens aber 1")
AUI::ControlSetRange(knob, -2147483648, 2147483647) : Click(170, 170) : CheckQuad(AUI::ControlGetValue(knob), 2147483647, "größter Bereich") : Click(110, 170) : CheckQuad(AUI::ControlGetValue(knob), -2147483648, "größter Bereich") : Wheel(120) : Wheel(-240) : CheckQuad(AUI::ControlGetValue(knob), -2147483648, "nichts läuft über") : AUI::ControlSetRange(knob, 5, 5) : Click(140, 105) : CheckQuad(AUI::ControlGetValue(knob), 5, "leerer Bereich") : ShotAway()

; Zufällig gedreht
RandomSeed(20261224) : ok = #True : detail$ = "" : Pump() : Clicks = 0
For j = 1 To 60
  x = Random(100) - 50 : y = x + Random(400) : AUI::ControlSetRange(knob, x, y) : drag = #False
  For i = 1 To 50
    a = 100 + Random(120) - 20 : b = 100 + Random(120) - 20 : angle = Angle(a, b)
    If i = 1 : a = 105 + Random(70) : b = 105 + Random(70) : angle = Angle(a, b) : Mouse(view, #WM_LBUTTONDOWN, a, b) : Else : Mouse(view, #WM_MOUSEMOVE, a, b) : EndIf
    If angle = 999 : Continue : EndIf
    If drag
      delta = angle - last : If delta > 180 : delta - 360 : ElseIf delta < -180 : delta + 360 : EndIf
      If Abs(Abs(delta) - 180) < 0.01 : Break : EndIf ; genau gegenüber, beide Wege sind gleich lang
      turn + delta : If turn > 315 : turn = 315 : ElseIf turn < -315 : turn = -315 : EndIf
    Else
      turn = angle : drag = #True
    EndIf
    last = angle : value = AUI::ControlGetValue(knob)
    If value <> AngleValue(turn, x, y) And value <> AngleValue(turn - 0.001, x, y) And value <> AngleValue(turn + 0.001, x, y) : ok = #False : detail$ = ": " + Str(value) + " statt " + Str(AngleValue(turn, x, y)) + ", Runde " + Str(j) + ", Schritt " + Str(i) : Break 2 : EndIf
  Next
  Mouse(view, #WM_LBUTTONUP, 0, 0)
Next
Check(ok, "3000 zufällige Bewegungen gleich Modell", detail$) : AUI::ObjectFree(slider) : AUI::ObjectFree(other) : AUI::ObjectFree(knob) : Pump() : Clicks = 0

; --- Drehregler zeichnen ---

knob = AUI::KnobCreate(view, 100, 100, 120, 80, 0, 100) : ShotAway() : Ink(0, 0, #Wide, #High, Ground, @box) : Check(Bool(box\left = 120 And box\right = 200 And box\top = 100), "rund in der Mitte der Fläche", Edges(@box)) : CheckPixel(160, 101, #Rail, "Schiene oben") : CheckPixel(160, 178, #Ground, "unten eine Lücke") : CheckPixel(121, 140, #Rail, "links") : CheckPixel(198, 140, #Rail, "rechts") : CheckPixel(160, 140, #Fill, "Knopf") : CheckPixel(160, 107, #Ground, "Abstand dazwischen")
AUI::ControlSetValue(knob, 50) : ShotAway() : CheckPixel(121, 140, #Accent, "links gefüllt") : CheckPixel(198, 140, #Rail, "rechts nicht") : Check(Bool(Red(Pixel(160, 118)) < $60), "Zeiger nach oben") : CheckPixel(160, 160, #Fill, "nur dorthin") : AUI::ControlSetValue(knob, 100) : ShotAway() : CheckPixel(198, 140, #Accent, "rechts gefüllt") : CheckPixel(160, 118, #Fill, "Zeiger ist weg")
AUI::ControlEnable(knob, 0) : ShotAway() : CheckPixel(198, 140, #AccentDisabled, "gesperrt") : AUI::ControlEnable(knob, 1) : AUI::ControlFocus(knob) : Send(#WM_KEYUP, #VK_SHIFT) : ShotAway() : Check(Bool(Red(Pixel(160, 109)) < $60), "Fokus: dunkler Rand", ": " + Hex(Pixel(160, 109)))
AUI::ControlFocus(0) : AUI::ControlSetValue(knob, 0) : ShotAway() : n = 0 : For y = 100 To 180 : For x = 120 To 200 : n + Bool(Pixel(x, y) = #Accent) : Next : Next : CheckQuad(n, 0, "am Anfang ist nichts gefüllt")
Define *plain = AllocateMemory(#Wide * #High * 4) : CopyMemory(*Image, *plain, #Wide * #High * 4) : AUI::ControlSetRange(knob, 7, 7) : ShotAway() : Check(CompareMemory(*plain, *Image, #Wide * #High * 4), "leerer Bereich sieht aus wie der Anfang") : AUI::ControlSetRange(knob, 0, 100)
AUI::ControlResize(knob, 100, 100, 5, 5) : ShotAway() : AUI::ControlResize(knob, 100, 100, 0, 0) : ShotAway() : AUI::ControlResize(knob, 100, 100, 80, 80)
For i = 120 To 240 Step 24 : AUI::TestSetDpi(view, i) : ShotAway() : Ink(0, 0, #Wide, #High, Ground, @box) : n = MulDiv_(100, i, 96) : Check(Bool(box\left = n And box\top = n And box\right = MulDiv_(180, i, 96)), Str(i) + " DPI", Edges(@box)) : Next : AUI::TestSetDpi(view, 96) : AUI::ObjectFree(knob)

; --- Speichermangel und Lebensdauer ---

field = AUI::NumberFieldCreate(view, 100, 100, 120, 30, 0, 1000) : AUI::ControlSetValue(field, 500) : AUI::ControlFocus(field) : Shot()
For c = 0 To 1
  For k = 0 To 1
    i = 0 : ok = #True
    Repeat
      i + 1 : before = AUI::TestCounter(0) : If c : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
      If k : a = AUI::KnobCreate(view, 0, 0, 40, 40, 0, 1) : Else : a = AUI::NumberFieldCreate(view, 0, 0, 40, 40, 0, 1) : EndIf
      error = AUI::LastError() : AUI::TestFailCom(0) : AUI::TestFailAlloc(0) : If a = 0 And (error <> 6 + c Or AUI::TestCounter(0) <> before) : ok = #False : EndIf
    Until a Or i > 30
    If k = 0 And AUI::ControlGetText(a) <> "0" : ok = #False : EndIf
    Check(Bool(ok And a And (c Or i > 1)), StringField("Speichermangel,COM-Fehler", c + 1, ",") + " beim Anlegen von " + StringField("Zahlenfeld,Drehregler", k + 1, ","), " (" + Str(i) + ")") : AUI::ObjectFree(a)
  Next
  ; Setzen und Zählen: entweder ganz oder gar nicht
  For k = 0 To 3
    i = 0 : ok = #True
    Repeat
      AUI::ControlSetRange(field, 0, 1000) : AUI::ControlSetValue(field, 500) : AUI::TextFieldSelect(field, 3, 0) : i + 1 : If c : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf : a = 1
      Select k
        Case 0 : a = AUI::ControlSetValue(field, 600)
        Case 1 : a = AUI::ControlSetRange(field, 600, 1000)
        Case 2 : Press(#VK_UP)
        Case 3 : Type("7")
      EndSelect
      AUI::TestFailCom(0) : AUI::TestFailAlloc(0) : n = AUI::ControlGetValue(field) : text$ = AUI::ControlGetText(field)
      If k = 3 ; 5007 liegt nicht im Bereich
        If n <> 500 Or (text$ <> "500" And text$ <> "5007") : ok = #False : EndIf
      ElseIf Str(n) <> text$ Or (k < 2 And a <> Bool(n = 600)) Or (n <> 500 And n <> 600 And n <> 501)
        ok = #False
      EndIf
      If k = 1 And n = 500 : AUI::ControlSetValue(field, 400) : If AUI::ControlGetValue(field) <> 400 : ok = #False : EndIf : EndIf ; der alte Bereich gilt noch
    Until n <> 500 Or text$ <> "500" Or i > 30
    Check(Bool(ok And i <= 30), StringField("Speichermangel,COM-Fehler", c + 1, ",") + " bei " + StringField("ControlSetValue,ControlSetRange,Pfeil,Tippen", k + 1, ","), " (" + Str(i) + ")")
  Next
Next
Shot() : before = AUI::TestCounter(0) : For i = 1 To 500 : a = AUI::NumberFieldCreate(view, 0, 0, 40, 40, 0, i) : b = AUI::KnobCreate(view, 0, 0, 40, 40, 0, i) : AUI::ControlSetValue(a, i) : AUI::ObjectFree(a) : AUI::ObjectFree(b) : Next : CheckQuad(AUI::TestCounter(0), before, "500 angelegt und freigegeben")
AUI::KnobCreate(view, 300, 100, 80, 80, 0, 5) : Mouse(view, #WM_LBUTTONDOWN, 208, 105) : Shot() : CheckQuad(AUI::Shutdown(), 0, "Shutdown mit gehaltenem Pfeil: kein Leck")

CheckAllFunctions("Font,Animation,Drop,Drag,NumberFieldSet,Custom,Paint,Path,Outline,Tabs,Group,ScrollArea,List,Combo,Menu,Board,Image,Picture,ErrorSet,Test,Row,Column,Layout,Version,Event,View,Label,Option,Checkbox,Switch,Slider,Progress,Control,TextField,Theme,Table,Editor")
TestEnd()
