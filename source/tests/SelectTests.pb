; SelectTests.pb - prüft Listen mit Mehrfachauswahl und mit Bildern
;
; Das Modell der Auswahl stammt aus Versuchen mit der Liste von Windows (SysListView32): Umschalt wählt
; vom Anker bis zur Zeile, Strg ändert einzelne oder bewegt nur den Fokus. Hilfen stehen in Window.pbi und
; Control.pbi.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

CompilerIf Not Defined(ROUNDS, #PB_Constant)
  #ROUNDS = 6
CompilerEndIf
CompilerIf Not Defined(SEED, #PB_Constant)
  #SEED = 20261224
CompilerEndIf

#Row = 28
#Enabled = 2
#Shift = 1 : #Ctrl = 2

Structure Entry : text$ : on.l : picture.l : EndStructure

Global list, ThreadResult, Focus, Anchor
Global NewList M.Entry()

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

; Umschalt und Strg für die folgenden Nachrichten
Procedure Hold(keys)
  Protected Dim state.a(255)
  state(#VK_SHIFT) = Bool(keys & #Shift) * $80 : state(#VK_CONTROL) = Bool(keys & #Ctrl) * $80 : SetKeyboardState_(@state(0))
EndProcedure

Procedure Press(key, keys = 0)
  Hold(keys) : Send(#WM_KEYDOWN, key) : If key = #VK_SPACE : Send(#WM_CHAR, ' ') : EndIf : Hold(0)
EndProcedure

Procedure Tap(row, keys = 0)
  Hold(keys) : Click(60, 42 + row * #Row + 10 - AUI::TestList(list, 0)) : Hold(0)
EndProcedure

; Gewählte Zeilen, dann Fokus und Anker: "1 2 5 auf 5 ab 1"
Procedure.s State()
  Protected i, all$
  For i = 0 To AUI::ListCount(list) - 1 : If AUI::ListIsSelected(list, i) : all$ + Str(i) + " " : EndIf : Next
  ProcedureReturn all$ + "auf " + Str(AUI::ControlGetValue(list)) + " ab " + Str(AUI::TestList(list, 5))
EndProcedure

; Dasselbe mit ListNextSelected
Procedure.s Walk(handle)
  Protected i = -1, all$
  Repeat : i = AUI::ListNextSelected(handle, i) : If i < 0 : ProcedureReturn all$ : EndIf : all$ + Str(i) + " " : ForEver
EndProcedure

Procedure.s Expected()
  Protected all$
  ForEach M() : If M()\on : all$ + Str(ListIndex(M())) + " " : EndIf : Next
  ProcedureReturn all$ + "auf " + Str(Focus) + " ab " + Str(Anchor)
EndProcedure

Procedure Range(first, last, add = #False)
  If first > last : Swap first, last : EndIf
  ForEach M() : If ListIndex(M()) >= first And ListIndex(M()) <= last : M()\on = #True : ElseIf add = #False : M()\on = #False : EndIf : Next
EndProcedure

; Dieselbe Eingabe im Modell. kind: 0 = Klick, 1 = Taste, 2 = Ziehen, 3 = Leertaste
Procedure Act(kind, row, keys)
  Protected from = Anchor
  If from < 0 : from = Focus : If from < 0 : from = row : EndIf : EndIf
  If kind = 2 And keys & #Ctrl : ProcedureReturn : EndIf
  If kind = 0 And keys = #Shift | #Ctrl : Range(from, row, #True)
  ElseIf kind = 2 Or keys & #Shift : Range(from, row)
  ElseIf kind = 1 And keys = #Ctrl : Focus = row : ProcedureReturn
  ElseIf keys = #Ctrl : SelectElement(M(), row) : M()\on ! 1 : from = row
  ElseIf kind = 3 : SelectElement(M(), row) : M()\on = #True
  Else : from = row : Range(row, row) : EndIf
  Anchor = from : Focus = row
EndProcedure

Procedure Fill(handle, count)
  Protected i
  AUI::ListClear(handle) : For i = 0 To count - 1 : AUI::ListAdd(handle, Chr('A' + i % 26) + Str(i)) : Next
EndProcedure

Procedure ForeignThread(handle)
  ThreadResult = AUI::ListSetMultiSelect(handle, 1) + AUI::ListSelect(handle, 0, 1) + AUI::ListIsSelected(handle, 0) + AUI::ListSelectedCount(handle) + AUI::ListSetPicture(handle, 0, 0) + AUI::ListNextSelected(handle, -1) + 1
  If AUI::LastError() <> AUI::#ErrorCode_WrongThread : ThreadResult = -1 : EndIf
EndProcedure

Procedure Reds(left, top, right, bottom)
  Protected x, y, n
  For y = top To bottom - 1 : For x = left To right - 1 : n + Bool(Pixel(x, y) = $FF0000) : Next : Next : ProcedureReturn n
EndProcedure

Define a, b, c, i, j, k, n, x, y, ok, error, before, thread, detail$, before$, other, combo, red, ink, count, keys, box.RECT, box2.RECT, popup
AUI::Init() : OpenTestWindow(0, #W, #H)
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96) : Pump()
Ground = AUI::ThemeBackground() : Ground = Red(Ground) << 16 | Green(Ground) << 8 | Blue(Ground)
red = AUISvg::Parse("<svg width='16' height='16'><rect width='16' height='16' fill='#f00'/></svg>") : ink = AUISvg::Parse("<svg width='16' height='16'><rect width='16' height='16' fill='currentColor'/></svg>") : Check(Bool(red And ink), "Bilder")

; --- Einfache Auswahl mit den neuen Funktionen ---

list = AUI::ListCreate(view, 50, 40, 200, 144) : other = AUI::ButtonCreate(view, 300, 40, 80, 30, "B") : Fill(list, 10)
CheckQuad(AUI::ListSelectedCount(list), 0, "anfangs keiner") : CheckQuad(AUI::ListNextSelected(list, -1), -1, "ListNextSelected ohne Auswahl") : CheckError(AUI::#ErrorCode_None, "ListNextSelected ohne Auswahl")
CheckQuad(AUI::ListSelect(list, 3, 1), 1, "ListSelect") : CheckQuad(AUI::ControlGetValue(list), 3, "ist der Wert") : AUI::ListSelect(list, 5, 7) : CheckText(Walk(list), "5 ", "ein zweiter ersetzt den ersten") : CheckQuad(AUI::ListSelectedCount(list), 1, "Zahl")
AUI::ListSelect(list, 3, 0) : CheckText(Walk(list), "5 ", "einen anderen abwählen ändert nichts") : CheckQuad(AUI::ListIsSelected(list, 5) - AUI::ListIsSelected(list, 4), 1, "ListIsSelected") : AUI::ListSelect(list, 5, 0) : CheckQuad(AUI::ControlGetValue(list), -1, "abgewählt")
AUI::ListSelect(list, 2, 1) : CheckQuad(AUI::ListSelect(list, -1, 1), 0, "alle geht hier nicht") : CheckError(AUI::#ErrorCode_InvalidIndex, "alle geht hier nicht") : CheckQuad(AUI::ListSelect(list, -1, 0), 1, "alle abwählen") : CheckText(Walk(list), "", "alle abwählen") : CheckQuad(AUI::ListNextSelected(list, 9999999), -1, "weit dahinter")
AUI::ControlFocus(list) : Press(#VK_DOWN, #Shift) : Press(#VK_DOWN, #Shift) : Press(#VK_SPACE) : CheckText(Walk(list), "1 ", "Umschalt wählt hier nur eine") : CheckEvents(2, AUI::#Event_Change, list, "zwei Pfeile, die Leertaste tut nichts")

; --- Einschalten, Fehler ---

CheckQuad(AUI::ListSetMultiSelect(list, 5), 1, "ListSetMultiSelect") : CheckText(State(), "1 auf 1 ab 1", "der gewählte bleibt") : CheckQuad(AUI::ListSetMultiSelect(list, 1), 1, "noch einmal") : CheckText(State(), "1 auf 1 ab 1", "noch einmal ändert nichts")
AUI::ListSelect(list, 4, 1) : AUI::ListSelect(list, 7, 1) : AUI::ListSelect(list, 4, 1) : CheckText(State(), "1 4 7 auf 1 ab 1", "ListSelect wählt dazu") : AUI::ListSetMultiSelect(list, 1) : CheckText(State(), "1 4 7 auf 1 ab 1", "noch einmal eingeschaltet, alles bleibt") : CheckText(Walk(list), "1 4 7 ", "ListNextSelected") : CheckQuad(AUI::ListSelectedCount(list), 3, "Zahl") : CheckText(AUI::ControlGetText(list), "B1", "ControlGetText: der mit dem Fokus")
AUI::ListSelect(list, 4, 0) : CheckText(Walk(list), "1 7 ", "abwählen") : AUI::ListSelect(list, -1, 1) : CheckQuad(AUI::ListSelectedCount(list), 10, "alle") : AUI::ListSelect(list, -1, 0) : CheckQuad(AUI::ListSelectedCount(list), 0, "keiner")
AUI::ListSelect(list, -1, 1) : AUI::ControlSetValue(list, 6) : CheckText(State(), "6 auf 6 ab 6", "ControlSetValue wählt nur diesen") : AUI::ControlSetValue(list, -1) : CheckText(State(), "auf -1 ab -1", "ControlSetValue -1") : AUI::ControlSetValue(list, 99) : CheckText(State(), "9 auf 9 ab 9", "ControlSetValue begrenzt")
CheckEvents(0, 0, 0, "das Programm löst kein Ereignis aus")
AUI::ListSelect(list, 3, 1) : AUI::ListSetMultiSelect(list, 0) : CheckText(Walk(list), "9 ", "beim Ausschalten bleibt der mit dem Fokus") : AUI::ListSetMultiSelect(list, 1) : AUI::ListSelect(list, 9, 0) : AUI::ListSelect(list, 3, 1) : AUI::ListSelect(list, 5, 1) : AUI::ListSetMultiSelect(list, 0) : CheckText(Walk(list), "3 ", "ist er nicht gewählt, der erste") : AUI::ListSetMultiSelect(list, 1) : CheckText(State(), "3 auf 3 ab 3", "wieder eingeschaltet, nichts blieb zurück")
combo = AUI::ComboCreate(view, 300, 100, 150, 30) : Fill(combo, 3)
CheckQuad(AUI::ListSetMultiSelect(combo, 1), 0, "ComboBox") : CheckError(AUI::#ErrorCode_WrongType, "ComboBox") : CheckQuad(AUI::ListSetMultiSelect(other, 1), 0, "Button") : CheckError(AUI::#ErrorCode_WrongType, "Button") : CheckQuad(AUI::ListSetMultiSelect(4711, 1), 0, "falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "falsches Handle")
CheckQuad(AUI::ListSelect(4711, 0, 1), 0, "ListSelect, falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "ListSelect, falsches Handle") : CheckQuad(AUI::ListSelect(other, 0, 1), 0, "ListSelect, Button") : CheckError(AUI::#ErrorCode_WrongType, "ListSelect, Button")
For i = 0 To 1
  AUI::ListSetMultiSelect(list, i) : n = AUI::ListCount(list)
  CheckQuad(AUI::ListSelect(list, n, 1) + AUI::ListSelect(list, -2, 1) + AUI::ListSelect(list, $7FFFFFFF, 0), 0, "ListSelect, falsche Nummer") : CheckError(AUI::#ErrorCode_InvalidIndex, "ListSelect, falsche Nummer") : CheckQuad(AUI::ListIsSelected(list, n) + AUI::ListIsSelected(list, -1), 0, "ListIsSelected, falsche Nummer") : CheckError(AUI::#ErrorCode_InvalidIndex, "ListIsSelected, falsche Nummer")
  CheckQuad(AUI::ListNextSelected(list, -500), 3, "ListNextSelected beginnt vor dem ersten") : CheckQuad(AUI::ListNextSelected(list, 3) + AUI::ListNextSelected(list, $7FFFFFFF), -2, "ListNextSelected am Ende")
Next
CheckQuad(AUI::ListIsSelected(4711, 0), 0, "ListIsSelected, falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "ListIsSelected, falsches Handle") : CheckQuad(AUI::ListSelectedCount(other), 0, "ListSelectedCount, Button") : CheckError(AUI::#ErrorCode_WrongType, "ListSelectedCount, Button")
CheckQuad(AUI::ListNextSelected(4711, -1), -1, "ListNextSelected, falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "ListNextSelected, falsches Handle") : CheckQuad(AUI::ListNextSelected(other, -1), -1, "ListNextSelected, Button") : CheckError(AUI::#ErrorCode_WrongType, "ListNextSelected, Button")
AUI::ListSelect(combo, 2, 1) : CheckText(AUI::ControlGetText(combo) + Walk(combo), "C22 ", "ListSelect wählt in der ComboBox") : CheckQuad(AUI::ListSelectedCount(combo), 1, "ListSelectedCount, ComboBox")
thread = CreateThread(@ForeignThread(), list) : WaitThread(thread, 10000) : CheckQuad(ThreadResult, 0, "fremder Thread wird abgewiesen") : Pump() : Clicks = 0
c = AUI::ListCreate(view, 0, 300, 50, 50) : AUI::ListSetMultiSelect(c, 1) : CheckQuad(AUI::ListSelect(c, -1, 1) + AUI::ListSelect(c, -1, 0), 2, "leere Liste, alle") : CheckQuad(AUI::ListSelectedCount(c), 0, "leere Liste") : a = list : list = c : AUI::ControlFocus(c) : Press(#VK_SPACE) : Press(#VK_END, #Shift) : Press(#VK_DOWN) : Press(#VK_UP) : Press('A', #Ctrl) : CheckText(State(), "auf -1 ab -1", "Tasten in der leeren Liste") : CheckEvents(0, 0, 0, "leere Liste") : AUI::ObjectFree(c) : list = a

; --- Maus und Tasten ---

AUI::ControlFocus(list) : AUI::ControlSetValue(list, 0) : AUI::ControlSetValue(list, -1) : Pump() : Clicks = 0
Tap(1) : CheckText(State(), "1 auf 1 ab 1", "Klick") : CheckEvents(1, AUI::#Event_Change, list, "Klick") : Tap(3, #Ctrl) : CheckText(State(), "1 3 auf 3 ab 3", "Strg+Klick") : CheckEvents(1, AUI::#Event_Change, list, "Strg+Klick") : Tap(3, #Ctrl) : CheckText(State(), "1 auf 3 ab 3", "Strg+Klick wählt ab") : CheckEvents(1, AUI::#Event_Change, list, "zweimal schnell ist kein Doppelklick")
Tap(0, #Shift) : CheckText(State(), "0 1 2 3 auf 0 ab 3", "Umschalt+Klick") : Tap(4, #Shift) : CheckText(State(), "3 4 auf 4 ab 3", "der Anker bleibt") : Tap(0, #Ctrl) : Tap(1, #Shift | #Ctrl) : CheckText(State(), "0 1 3 4 auf 1 ab 0", "Strg+Umschalt+Klick") : Pump() : Clicks = 0
Press(#VK_DOWN, #Ctrl) : CheckText(State(), "0 1 3 4 auf 2 ab 0", "Strg+Pfeil bewegt nur den Fokus") : CheckEvents(0, 0, 0, "das ist kein Ereignis") : Press(#VK_SPACE) : CheckText(State(), "0 1 2 3 4 auf 2 ab 0", "Leertaste wählt dazu") : Press(#VK_SPACE) : CheckEvents(1, AUI::#Event_Change, list, "nur einmal") : Press(#VK_SPACE, #Ctrl) : CheckText(State(), "0 1 3 4 auf 2 ab 2", "Strg+Leertaste schaltet um") : CheckEvents(1, AUI::#Event_Change, list, "Strg+Leertaste")
Press(#VK_DOWN) : CheckText(State(), "3 auf 3 ab 3", "Pfeil") : Press(#VK_DOWN, #Shift) : Press(#VK_DOWN, #Shift) : CheckText(State(), "3 4 5 auf 5 ab 3", "Umschalt+Pfeil") : Press(#VK_HOME, #Shift | #Ctrl) : CheckText(State(), "0 1 2 3 auf 0 ab 3", "Strg+Umschalt+Pos1") : Press(#VK_END, #Shift) : CheckText(State(), "3 4 5 6 7 8 9 auf 9 ab 3", "Umschalt+Ende") : Press(#VK_END) : CheckText(State(), "9 auf 9 ab 9", "Ende wählt auch dort nur diese") : Pump() : Clicks = 0
Press(#VK_UP, #Ctrl) : Press(#VK_UP, #Ctrl) : Press(#VK_SPACE, #Shift) : CheckText(State(), "7 8 9 auf 7 ab 9", "Umschalt+Leertaste") : Press(#VK_RETURN) : CheckEvents(2, AUI::#Event_Click, list, "Eingabetaste") : Press(#VK_PRIOR) : CheckText(State(), "3 auf 3 ab 3", "Bild auf") : Press(#VK_NEXT, #Shift) : CheckText(State(), "3 4 5 6 7 auf 7 ab 3", "Umschalt+Bild ab")
Press(#VK_HOME) : Press(#VK_DOWN, #Shift) : Press(#VK_UP) : CheckText(State(), "0 auf 0 ab 0", "nach oben") : Press(#VK_DOWN, #Shift) : Press(#VK_UP, #Ctrl) : Press(#VK_UP) : CheckText(State(), "0 1 auf 0 ab 0", "oben ändert der Pfeil nichts") : Press(#VK_END) : Press(#VK_UP, #Shift) : Press(#VK_DOWN, #Ctrl) : Press(#VK_DOWN) : CheckText(State(), "8 9 auf 9 ab 9", "unten auch nicht")
Send(#WM_CHAR, 'C') : CheckText(State(), "2 auf 2 ab 2", "Tippen wählt nur diese") : Press(#VK_SPACE) : CheckText(State(), "2 auf 2 ab 2", "die Leertaste gehört noch zum Gesuchten") : Press(#VK_SPACE, #Ctrl) : CheckText(State(), "auf 2 ab 2", "mit Strg nicht") : Send(#WM_CHAR, 'E') : CheckText(State(), "4 auf 4 ab 4", "danach beginnt eine neue Suche") : Pump() : Clicks = 0
Press('A', #Ctrl) : CheckText(State(), "0 1 2 3 4 5 6 7 8 9 auf 4 ab 4", "Strg+A") : Press('A', #Ctrl) : CheckEvents(1, AUI::#Event_Change, list, "Strg+A") : Press(#VK_DOWN) : Press('A') : Press('A', #Ctrl | #Shift) : CheckText(State(), "5 auf 5 ab 5", "nur mit Strg allein") : AUI::ListSetMultiSelect(list, 0) : Press('A', #Ctrl) : CheckText(Walk(list), "5 ", "nur bei Mehrfachauswahl") : AUI::ListSetMultiSelect(list, 1) : Pump() : Clicks = 0
Dim alt.a(255) : alt(#VK_CONTROL) = $80 : alt(#VK_MENU) = $80 : AUI::ControlSetValue(list, 5) : SetKeyboardState_(@alt(0)) : Send(#WM_KEYDOWN, 'A') : Hold(0) : CheckText(State(), "5 auf 5 ab 5", "AltGr+A ist nicht Strg+A")
c = AUI::ListCreate(view, 0, 300, 50, 50) : a = list : list = c : AUI::ListAdd(c, "a 1") : AUI::ListAdd(c, "a 2") : AUI::ListSetMultiSelect(c, 1) : AUI::ControlFocus(c) : Send(#WM_CHAR, 'a') : Press(#VK_SPACE) : Send(#WM_CHAR, '2') : CheckText(State(), "1 auf 1 ab 1", "Leerzeichen im Gesuchten") : AUI::ObjectFree(c) : list = a : AUI::ControlFocus(list) : Pump() : Clicks = 0
; Ziehen
AUI::ControlSetValue(list, 0) : Pump() : Clicks = 0
Mouse(view, #WM_LBUTTONDOWN, 60, 50) : Mouse(view, #WM_MOUSEMOVE, 60, 50 + 2 * #Row) : CheckText(State(), "0 1 2 auf 2 ab 0", "Ziehen wählt einen Bereich") : Mouse(view, #WM_MOUSEMOVE, 60, 50 + #Row) : CheckText(State(), "0 1 auf 1 ab 0", "beim Ziehen zurück wird er kleiner") : CheckEvents(2, AUI::#Event_Change, list, "Ziehen") : Hold(#Ctrl) : Mouse(view, #WM_MOUSEMOVE, 60, 50 + 3 * #Row) : CheckText(State(), "0 1 auf 1 ab 0", "mit Strg zieht es nicht") : Hold(0) : Mouse(view, #WM_MOUSEMOVE, 60, 1000) : CheckText(State(), "0 1 2 3 4 5 6 7 8 9 auf 9 ab 0", "über den Rand") : Mouse(view, #WM_LBUTTONUP, 60, 50) : Pump() : Clicks = 0
Delay(GetDoubleClickTime_() + 50) : PostMessage_(window, #WM_NULL, 0, 0) : Pump() : AUI::ControlSetValue(list, 0) : Tap(2) : Tap(2) : CheckEvents(2, AUI::#Event_Click, list, "Doppelklick")
AUI::ControlEnable(list, #False) : Tap(1, #Ctrl) : CheckText(State(), "2 auf 2 ab 2", "gesperrt") : AUI::ControlEnable(list, #True) : AUI::ControlFocus(list)
; Einträge kommen und gehen
AUI::ListSelect(list, 5, 1) : AUI::ListInsert(list, 0, "neu") : AUI::ListInsert(list, 4, "neu") : CheckText(State(), "3 7 auf 3 ab 3", "Einfügen verschiebt") : AUI::ListRemove(list, 0) : CheckText(State(), "2 6 auf 2 ab 2", "Entfernen davor") : AUI::ListRemove(list, 2) : CheckText(State(), "5 auf -1 ab -1", "gewählten entfernt") : CheckQuad(AUI::ListSelectedCount(list), 1, "einer bleibt") : AUI::ListSetText(list, 5, "anders") : CheckText(State(), "5 auf -1 ab -1", "ListSetText lässt die Auswahl") : AUI::ListRemove(list, 5) : CheckQuad(AUI::ListSelectedCount(list), 0, "keiner mehr") : CheckText(Walk(list), "", "keiner mehr")
AUI::ListSelect(list, -1, 1) : AUI::ListClear(list) : CheckText(State(), "auf -1 ab -1", "ListClear") : CheckQuad(AUI::ListSelectedCount(list), 0, "ListClear") : AUI::ListAdd(list, "x") : CheckText(State(), "auf -1 ab -1", "danach ist nichts gewählt") : CheckEvents(0, 0, 0, "alles ohne Ereignis")

; --- Bild der Auswahl ---

Fill(list, 4) : AUI::ControlSetValue(list, 0) : AUI::ListSelect(list, 2, 1) : AUI::ControlFocus(other) : ShotAway()
For i = 0 To 3 : c = #White : If i = 0 Or i = 2 : c = #FillPressed : EndIf : CheckPixel(180, 48 + i * #Row, c, "Zeile " + Str(i)) : c = #White : If i = 0 Or i = 2 : c = #Accent : EndIf : CheckPixel(53, 56 + i * #Row, c, "Strich " + Str(i)) : Next
AUI::ControlFocus(list) : Press(#VK_DOWN, #Ctrl) : ShotAway() : CheckPixel(150, 42 + #Row, #Ink, "Rahmen um die Zeile mit dem Fokus") : CheckPixel(150, 41 + 2 * #Row, #Ink, "auch unten") : CheckPixel(150, 42 + 3 * #Row, #White, "um keine andere") : CheckPixel(150, 48 + #Row, #White, "sie selbst ist nicht gewählt") : Tap(2, #Ctrl) : Tap(2, #Ctrl) : ShotAway() : CheckPixel(150, 42 + #Row, #White, "mit der Maus ohne Rahmen") : Press(#VK_DOWN, #Ctrl) : AUI::ControlFocus(other) : ShotAway() : CheckPixel(150, 42 + 3 * #Row, #White, "ohne Fokus auch")
Mouse(view, #WM_MOUSEMOVE, 60, 56 + 3 * #Row) : UpdateWindow_(window) : Capture(window, #Wide, #High) : CheckPixel(180, 48 + 3 * #Row, #FillHover, "unter der Maus hervorgehoben") : CheckPixel(53, 56 + 3 * #Row, #FillHover, "ohne Strich")
c = AUI::ListCreate(view, 300, 200, 100, 88) : Fill(c, 3) : AUI::ControlFocus(c) : Press(#VK_DOWN) : ShotAway() : CheckPixel(380, 202, #FillPressed, "einfache Auswahl: ohne Rahmen um die Zeile") : AUI::ObjectFree(c)
AUI::ControlEnable(list, #False) : ShotAway() : CheckPixel(180, 48, $DEDEDE, "gesperrt und gewählt") : CheckPixel(180, 48 + #Row, #FillDisabled, "gesperrt") : AUI::ControlEnable(list, #True)

; --- Bilder ---

ShotAway() : Ink(58, 44, 240, 68, #FillPressed, @box) : CheckQuad(AUI::ListSetPicture(list, 1, red), 1, "ListSetPicture") : ShotAway() : Ink(58, 44, 240, 68, #FillPressed, @box2) : CheckQuad(box2\left - box\left, 24, "alle Texte rücken ein") : CheckQuad(Reds(50, 42, 240, 184), 256, "ein Bild mit 16 x 16") : CheckQuad(Reds(60, 76, 76, 92), 256, "mittig in seiner Zeile")
AUI::ObjectFree(red) : red = AUISvg::Parse("<svg width='16' height='16'><rect width='16' height='16' fill='#f00'/></svg>") : AUI::ListInsert(list, 0, "davor") : ShotAway() : CheckQuad(Reds(60, 104, 76, 120), 256, "das Bild zieht mit, auch wenn es freigegeben ist") : AUI::ListSetText(list, 2, "anders") : ShotAway() : CheckQuad(Reds(60, 104, 76, 120), 256, "ListSetText lässt das Bild")
AUI::ListSetPicture(list, 2, ink) : ShotAway() : CheckQuad(Reds(50, 42, 240, 184), 0, "ein anderes ersetzt es") : CheckPixel(68, 112, #Ink, "currentColor ist die Textfarbe") : CheckQuad(AUI::TestList(list, 4), 1, "ein Eintrag mit Bild") : CheckQuad(AUI::TestList(list, 3), 1, "ein gerastertes Bild") : AUI::ControlEnable(list, #False) : ShotAway() : Check(Bool(Pixel(68, 112) <> #Ink And Pixel(68, 112) <> #White), "gesperrt nur schwach") : AUI::ControlEnable(list, #True)
AUI::ThemeSet(AUI::#Theme_Dark) : ShotAway() : CheckPixel(68, 112, $F3F3F3, "dunkles Design") : AUI::ThemeSet(AUI::#Theme_Light) : AUI::TestSetDpi(view, 192) : AUI::ListSetPicture(list, 0, red) : ShotAway() : CheckQuad(Reds(100, 84, 400, 140), 1024, "192 DPI: 32 x 32") : AUI::TestSetDpi(view, 96)
AUI::ListSetPicture(list, 0, 0) : AUI::ListSetPicture(list, 0, 0) : CheckQuad(AUI::TestList(list, 4), 1, "keins mehr") : AUI::ListRemove(list, 2) : CheckQuad(AUI::TestList(list, 4), 0, "mit dem Eintrag entfernt") : AUI::ListRemove(list, 0) : AUI::ListInsert(list, 0, "A0") : AUI::ListSelect(list, 0, 1) : ShotAway() : Ink(58, 44, 240, 68, #FillPressed, @box2) : CheckQuad(box2\left, box\left, "ohne Bilder wieder ohne Einzug")
CheckQuad(AUI::ListSetPicture(list, 99, red), 0, "ListSetPicture, falsche Nummer") : CheckError(AUI::#ErrorCode_InvalidIndex, "ListSetPicture, falsche Nummer") : CheckQuad(AUI::ListSetPicture(list, 0, 4711), 0, "ListSetPicture, falsches Bild") : CheckError(AUI::#ErrorCode_InvalidHandle, "ListSetPicture, falsches Bild") : CheckQuad(AUI::ListSetPicture(list, 0, list), 0, "ListSetPicture, kein Bild") : CheckError(AUI::#ErrorCode_WrongType, "ListSetPicture, kein Bild") : CheckQuad(AUI::ListSetPicture(other, 0, red), 0, "ListSetPicture, Button") : CheckError(AUI::#ErrorCode_WrongType, "ListSetPicture, Button") : CheckQuad(AUI::ListSetPicture(4711, 0, red), 0, "ListSetPicture, falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "ListSetPicture, falsches Handle")
; ComboBox
AUI::ListSetPicture(combo, 2, red) : ShotAway() : CheckQuad(Reds(310, 107, 326, 123), 256, "ComboBox zugeklappt") : AUI::ControlFocus(combo) : Key(#VK_F4) : popup = AUI::TestPopup(view, 0) : UpdateWindow_(popup) : Capture(popup, 150, 88) : n = 0 : For i = 0 To 150 * 88 - 1 : n + Bool(PeekL(*Image + i * 4) & $FFFFFF = $FF0000) : Next : CheckQuad(n, 256, "aufgeklappt")
AUI::ListSetPicture(combo, 0, red) : CheckQuad(AUI::TestPopup(view, 0), 0, "eine Änderung klappt sie zu") : Key(#VK_F4) : popup = AUI::TestPopup(view, 0) : UpdateWindow_(popup) : Capture(popup, 150, 88) : n = 0 : For i = 0 To 150 * 88 - 1 : n + Bool(PeekL(*Image + i * 4) & $FFFFFF = $FF0000) : Next : CheckQuad(n, 512, "danach zwei Bilder") : Key(#VK_ESCAPE) : AUI::ControlSetValue(combo, 1) : ShotAway() : CheckQuad(Reds(300, 100, 450, 130), 0, "der gewählte hat keins") : Pump() : Clicks = 0

; --- Zufällige Eingaben gegen das Modell ---

RandomSeed(#SEED) : ok = #True : AUI::ControlResize(list, 50, 40, 200, 5 * #Row + 4) : AUI::ControlFocus(list)
For j = 1 To #ROUNDS
  AUI::ListClear(list) : ClearList(M()) : Focus = -1 : Anchor = -1 : Pump() : Clicks = 0
  For i = 1 To 250
    k = Random(15) : count = ListSize(M()) : If count < 4 : k = 0 : EndIf : n = 0 : If count : n = Random(count - 1) : EndIf
    keys = Random(3) : before$ = Expected()
    Select k
      Case 0 : n = Random(count) : AUI::ListInsert(list, n, "E" + Str(i))
        If n = count : LastElement(M()) : AddElement(M()) : Else : SelectElement(M(), n) : InsertElement(M()) : EndIf : M()\text$ = "E" + Str(i) : If Focus >= n : Focus + 1 : EndIf : If Anchor >= n : Anchor + 1 : EndIf
      Case 1 : If Random(1) : AUI::ListRemove(list, n) : SelectElement(M(), n) : DeleteElement(M()) : If Focus = n : Focus = -1 : ElseIf Focus > n : Focus - 1 : EndIf : If Anchor = n : Anchor = -1 : ElseIf Anchor > n : Anchor - 1 : EndIf : EndIf
      Case 2 : c = Random(1) : AUI::ListSelect(list, n, c) : SelectElement(M(), n) : M()\on = c
      Case 3 : If Random(3) = 0 : c = Random(1) : AUI::ListSelect(list, -1, c) : ForEach M() : M()\on = c : Next : Else : AUI::ControlSetValue(list, n) : Range(n, n) : Focus = n : Anchor = n : EndIf
      Case 4 : c = Random(1) : If c : AUI::ListSetPicture(list, n, red) : Else : AUI::ListSetPicture(list, n, 0) : EndIf : SelectElement(M(), n) : M()\picture = c : If Random(1) : AUI::ListSetText(list, n, "T" + Str(i)) : M()\text$ = "T" + Str(i) : EndIf
      Case 5 To 9 ; Klick, manchmal gezogen
        y = 42 + Random(5 * #Row - 1) : n = (y - 42 + AUI::TestList(list, 0)) / #Row
        If n < count
          Hold(keys) : Mouse(view, #WM_LBUTTONDOWN, 60, y) : Act(0, n, keys)
          If k > 7 : keys = Random(3) : Hold(keys) : y = Random(300) : n = Round((y - 42 + AUI::TestList(list, 0)) / #Row, #PB_Round_Down) : If n < 0 : n = 0 : ElseIf n > count - 1 : n = count - 1 : EndIf : Mouse(view, #WM_MOUSEMOVE, 61, y) : Act(2, n, keys) : EndIf
          Mouse(view, #WM_LBUTTONUP, 61, y) : Hold(0) : k = 5
        EndIf
      Case 10, 11 : n = Focus : If n < 0 : n = 0 : EndIf : Press(#VK_SPACE, keys) : Act(3, n, keys)
      Default ; Tasten
        c = Random(5) : Press(PeekI(?Keys + c * 8), keys) : n = Focus
        Select c : Case 0 : n + 1 : Case 1 : n - 1 : Case 2 : If n < 0 : n = 0 : EndIf : n + 4 : Case 3 : n - 4 : Case 4 : n = 0 : Case 5 : n = count - 1 : EndSelect
        If (c = 0 And n = count) Or (c = 1 And n = -1) : Else : If n < 0 : n = 0 : ElseIf n > count - 1 : n = count - 1 : EndIf : Act(1, n, keys) : EndIf
    EndSelect
    detail$ = "" : Pump(1) : If State() <> Expected() : detail$ = State() + " statt " + Expected() : EndIf
    If Walk(list) + "auf " + Str(Focus) + " ab " + Str(Anchor) <> Expected() Or AUI::ListSelectedCount(list) <> CountString(Walk(list), " ") : detail$ + ", Gang " + Walk(list) + " Zahl " + Str(AUI::ListSelectedCount(list)) : EndIf
    ; Ein Ereignis gibt es genau dann, wenn der Benutzer die Auswahl ändert; ein Doppelklick kommt dazu
    If k > 4 And k <> 5 : c = Bool(StringField(before$, 1, "a") <> StringField(Expected(), 1, "a")) : If Clicks <> c : detail$ + ", " + Str(Clicks) + " Ereignisse statt " + Str(c) : EndIf : EndIf : If k < 5 And Clicks : detail$ + ", Ereignis vom Programm" : EndIf : Clicks = 0
    If Random(3) = 0 And detail$ = ""
      ShotAway() : c = 0
      ForEach M()
        y = 42 + ListIndex(M()) * #Row - AUI::TestList(list, 0) : If y < 42 Or y > 42 + 4 * #Row : Continue : EndIf
        x = #White : If M()\on : x = #FillPressed : EndIf : n = 236 : If AUI::TestBar(list) : n = 226 : EndIf : c | M()\picture
        If Pixel(n, y + 5) <> x : detail$ = "Farbe der Zeile " + Str(ListIndex(M())) : EndIf
        If Reds(60, y, 76, y + #Row) <> 256 * M()\picture : detail$ = "Bild der Zeile " + Str(ListIndex(M())) : EndIf
        If AUI::ListGetText(list, ListIndex(M())) <> M()\text$ : detail$ = "Text der Zeile " + Str(ListIndex(M())) : EndIf
      Next
    EndIf
    If detail$ : detail$ = ": Runde " + Str(j) + ", Schritt " + Str(i) + ", Art " + Str(k) + ", Tasten " + Str(keys) + ", vorher " + before$ + ": " + detail$ : ok = #False : Break 2 : EndIf
  Next
Next
Check(ok, Str(#ROUNDS * 250) + " zufällige Eingaben gleich Modell", detail$) : Pump() : Clicks = 0

; --- Viele Einträge, Speichermangel, Lecks ---

AUI::ListClear(list) : For i = 1 To 100000 : AUI::ListAdd(list, "Z" + i) : Next : AUI::ControlSetValue(list, 0) : Press(#VK_END, #Shift) : CheckQuad(AUI::ListSelectedCount(list), 100000, "100.000 auf einmal") : AUI::ListSelect(list, 50000, 0) : CheckQuad(AUI::ListNextSelected(list, 49999), 50001, "einer fehlt") : Press(#VK_HOME) : CheckText(Walk(list), "0 ", "nur der erste") : AUI::ListClear(list) : Pump() : Clicks = 0
Fill(list, 3) : AUI::ListSetPicture(list, 1, red) : AUI::ListSelect(list, 1, 1) : AUI::TestFailAlloc(1) : CheckQuad(AUI::ListSetText(list, 1, "neu"), 0, "ListSetText ohne Speicher") : AUI::TestFailAlloc(0) : CheckText(AUI::ListGetText(list, 1), "B1", "der alte Text bleibt") : CheckQuad(AUI::TestList(list, 4) + AUI::ListIsSelected(list, 1), 2, "Bild und Auswahl auch")
For i = 1 To 12 : AUI::ListSetPicture(list, 1, 0) : AUI::ListSetPicture(list, 1, red) : InvalidateRect_(window, 0, 0) : AUI::TestFailAlloc(i) : UpdateWindow_(window) : AUI::TestFailAlloc(0) : Next : ShotAway() : CheckQuad(Reds(60, 76, 76, 92), 256, "nach Speichermangel beim Zeichnen stimmt das Bild wieder")
before = AUI::TestCounter(0) : For i = 1 To 200 : c = AUI::ListCreate(view, 400, 0, 100, 100) : AUI::ListSetMultiSelect(c, 1) : For k = 0 To 3 : AUI::ListAdd(c, "x" + k) : AUI::ListSetPicture(c, k, red) : AUI::ListSelect(c, k, 1) : Next : If i % 20 = 0 : Shot() : EndIf : AUI::ListRemove(c, 1) : AUI::ObjectFree(c) : Next : CheckQuad(AUI::TestCounter(0), before, "200 angelegt und freigegeben")
AUI::ObjectFree(red) : AUI::ObjectFree(ink) : CheckQuad(AUI::Shutdown(), 0, "Shutdown: kein Leck")

CheckAllFunctions("Font,Animation,Drop,Drag,Custom,Paint,Path,Outline,Tabs,Group,NumberField,Knob,ScrollArea,Option,Board,Image,Picture,ErrorSet,Test,Row,Column,Layout,Version,Event,View,Label,Checkbox,Switch,Slider,Progress,Control,TextField,Theme,Combo,Menu,ListEnableMenu,ListMenuRow,ListTextPointer,ListCount,Table,ListSetData,ListGetData,Editor")
TestEnd()

DataSection
  Keys:
  Data.i #VK_DOWN, #VK_UP, #VK_NEXT, #VK_PRIOR, #VK_HOME, #VK_END
EndDataSection
