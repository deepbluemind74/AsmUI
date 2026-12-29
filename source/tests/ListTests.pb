; ListTests.pb - prüft die Liste: Einträge, Auswahl, Scrollen, Maus, Tasten, Tippen, Bild
;
; Ein Modell in PureBasic rechnet bei zufälligen Änderungen Einträge, Auswahl und Stelle mit. Hilfen
; stehen in Window.pbi und Control.pbi.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

CompilerIf Not Defined(ROUNDS, #PB_Constant)
  #ROUNDS = 4
CompilerEndIf
CompilerIf Not Defined(SEED, #PB_Constant)
  #SEED = 20261224
CompilerEndIf

#Row = 28 ; Höhe einer Zeile
#Bar = 14 ; Breite der Leiste
#Enabled = 2 : #Hover = 16 : #Covered = 128 ; aus widget.inc

Global Other, ThreadResult, Wheels, Lines, Dpi = 96, Zoom = 100, *Copy = AllocateMemory(#Wide * #High * 4)

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

Procedure.s BoxOf(handle)
  ProcedureReturn Str(AUI::TestGet(handle, 1)) + "," + Str(AUI::TestGet(handle, 2)) + "," + Str(AUI::TestGet(handle, 3)) + "," + Str(AUI::TestGet(handle, 4))
EndProcedure

; Auswahl und Stelle
Procedure CheckAt(list, value, top, name$)
  CheckText(Str(AUI::ControlGetValue(list)) + " bei " + Str(AUI::TestList(list, 0)), Str(value) + " bei " + Str(top), name$)
EndProcedure

; Alle Einträge hintereinander
Procedure.s All(list)
  Protected i, all$
  For i = 0 To AUI::ListCount(list) - 1 : all$ + AUI::ListGetText(list, i) + "|" : Next
  ProcedureReturn all$
EndProcedure

Procedure Wheel(delta, x, y)
  Protected point.POINT
  point\x = x : point\y = y : ClientToScreen_(window, @point)
  SendMessage_(window, #WM_MOUSEWHEEL, (delta & $FFFF) << 16, (point\x & $FFFF) | (point\y & $FFFF) << 16)
EndProcedure

Procedure Down(key)
  Send(#WM_KEYDOWN, key)
EndProcedure

; Wartet, bis ein Klick kein Doppelklick mehr ist. Die Zeit einer Nachricht zählt ab der zuletzt geholten
Procedure Rest()
  Delay(GetDoubleClickTime_() + 50) : PostMessage_(window, #WM_NULL, 0, 0) : Pump()
EndProcedure

; Tippt einen Text, fresh = eine neue Suche beginnt, weil der Fokus kurz weg war
Procedure Type(text$, fresh = #True)
  Protected i, list = AUI::TestFocus(view)
  If fresh : AUI::ControlFocus(Other) : AUI::ControlFocus(list) : EndIf
  For i = 1 To Len(text$) : Send(#WM_CHAR, Asc(Mid(text$, i, 1))) : Next
EndProcedure

Procedure Callback(hwnd, message, wParam, lParam)
  If message = #WM_MOUSEWHEEL : Wheels + 1 : EndIf
  ProcedureReturn #PB_ProcessPureBasicEvents
EndProcedure

Procedure CheckWheels(count, name$)
  Check(Bool(Wheels = count), name$, ": " + Str(Wheels) + " weitergegeben") : Wheels = 0
EndProcedure

Procedure ForeignThread(list)
  ThreadResult = AUI::ListCreate(view, 0, 0, 10, 10) + AUI::ListAdd(list, "x") + AUI::ListInsert(list, 0, "x") + AUI::ListRemove(list, 0) + AUI::ListClear(list) + AUI::ListCount(list) + AUI::ListSetText(list, 0, "x") + Len(AUI::ListGetText(list, 0))
  If AUI::LastError() <> AUI::#ErrorCode_WrongThread : ThreadResult = -1 : EndIf
EndProcedure

Procedure.i Least(a, b) : If a < b : ProcedureReturn a : EndIf : ProcedureReturn b : EndProcedure
Procedure.i Most(a, b) : If a > b : ProcedureReturn a : EndIf : ProcedureReturn b : EndProcedure

Procedure Scaled(value)
  ProcedureReturn Round(value * Dpi * Zoom / 9600.0 + 0.5, #PB_Round_Down)
EndProcedure

; Bild ohne Zwischenspeicher: nach dem Umstellen der DPI wird jede Zeile neu gesetzt
Procedure.s FreshCompare()
  Protected x, *a.Long, *b.Long
  Shot() : CopyMemory(*Image, *Copy, #Wide * #High * 4) : AUI::TestSetDpi(view, Dpi) : Shot()
  *a = *Copy : *b = *Image
  For x = 0 To #Wide * #High - 1
    If *a\l <> *b\l : ProcedureReturn "Bild bei " + Str(x % #Wide) + "," + Str(x / #Wide) + " veraltet" : EndIf
    *a + 4 : *b + 4
  Next
  ProcedureReturn ""
EndProcedure

Define list, list2, a, b, c, i, j, k, n, x, y, ok, error, before, thread, detail$, notch, box.RECT, area, bar, value, top, page, count, second, start.q, *Before
Lines = 3 : SystemParametersInfo_(#SPI_GETWHEELSCROLLLINES, 0, @Lines, 0)
AUI::Init() : OpenTestWindow(0, #W, #H) : SetWindowCallback(@Callback(), 0)
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view)
AUI::TestSetDpi(view, 96) : Pump()
Ground = AUI::ThemeBackground() : Ground = Red(Ground) << 16 | Green(Ground) << 8 | Blue(Ground)

; --- Einträge ---

list = AUI::ListCreate(view, 50, 40, 200, 100) : Check(list, "ListCreate") : CheckQuad(AUI::ListCount(list), 0, "leer") : CheckQuad(AUI::ControlGetValue(list), -1, "nichts gewählt")
CheckQuad(AUI::ListAdd(list, "Berlin"), 1, "ListAdd") : CheckQuad(AUI::ListAdd(list, "Dortmund"), 2, "ListAdd noch einmal") : CheckQuad(AUI::ListInsert(list, 1, "Celle"), 3, "ListInsert") : CheckQuad(AUI::ListInsert(list, 0, "Aachen"), 4, "ganz vorn")
CheckQuad(AUI::ListInsert(list, 4, "Erfurt"), 5, "ganz hinten") : CheckText(All(list), "Aachen|Berlin|Celle|Dortmund|Erfurt|", "Reihenfolge")
CheckQuad(AUI::ListInsert(list, 6, "x"), 0, "dahinter geht nicht") : CheckError(AUI::#ErrorCode_InvalidIndex, "dahinter") : CheckQuad(AUI::ListInsert(list, -1, "x"), 0, "-1 auch nicht") : CheckError(AUI::#ErrorCode_InvalidIndex, "-1")
CheckText(AUI::ListGetText(list, 5), "", "ListGetText dahinter") : CheckError(AUI::#ErrorCode_InvalidIndex, "ListGetText dahinter") : CheckText(AUI::ListGetText(list, -1), "", "ListGetText -1") : CheckError(AUI::#ErrorCode_InvalidIndex, "ListGetText -1")
CheckQuad(AUI::ListRemove(list, 5), 0, "ListRemove dahinter") : CheckError(AUI::#ErrorCode_InvalidIndex, "ListRemove dahinter") : CheckQuad(AUI::ListSetText(list, 5, "x"), 0, "ListSetText dahinter") : CheckError(AUI::#ErrorCode_InvalidIndex, "ListSetText dahinter")
CheckQuad(AUI::ControlSetValue(list, 2), 1, "ControlSetValue") : CheckText(AUI::ControlGetText(list), "Celle", "ControlGetText liefert die Auswahl")
CheckQuad(AUI::ListSetText(list, 2, "Köln"), 1, "ListSetText") : CheckText(AUI::ControlGetText(list), "Köln", "neuer Text")
AUI::ListInsert(list, 2, "Bonn") : CheckText(AUI::ControlGetText(list), "Köln", "Einfügen davor: die Auswahl bleibt") : AUI::ListInsert(list, 4, "x") : CheckText(AUI::ControlGetText(list), "Köln", "Einfügen danach")
CheckQuad(AUI::ListRemove(list, 4), 1, "ListRemove dahinter") : AUI::ListRemove(list, 0) : CheckText(Str(AUI::ControlGetValue(list)) + AUI::ControlGetText(list), "2Köln", "Entfernen davor")
AUI::ListRemove(list, 2) : CheckQuad(AUI::ControlGetValue(list), -1, "den gewählten entfernt") : CheckText(AUI::ControlGetText(list), "", "dann ist der Text leer") : CheckError(0, "das ist kein Fehler") : CheckText(All(list), "Berlin|Bonn|Dortmund|Erfurt|", "übrig")
AUI::ControlSetValue(list, 99) : CheckQuad(AUI::ControlGetValue(list), 3, "begrenzt") : AUI::ControlSetValue(list, -99) : CheckQuad(AUI::ControlGetValue(list), -1, "auch unten")
AUI::ControlSetValue(list, 1) : CheckQuad(AUI::ListClear(list), 1, "ListClear") : CheckQuad(AUI::ListCount(list), 0, "danach leer") : CheckQuad(AUI::ControlGetValue(list), -1, "und nichts gewählt") : CheckQuad(AUI::ListClear(list), 1, "zweimal")
AUI::ControlSetValue(list, 5) : CheckQuad(AUI::ControlGetValue(list), -1, "in einer leeren Liste ist nichts zu wählen")
AUI::ListAdd(list, "") : CheckQuad(AUI::ListCount(list), 1, "leerer Text") : CheckText(AUI::ListGetText(list, 0), "", "leerer Text") : CheckError(0, "leerer Text")
AUI::ListAdd(list, Space(5000) + "x") : CheckQuad(Len(AUI::ListGetText(list, 1)), 5001, "langer Text") : Shot() : AUI::ListClear(list) : CheckEvents(0, 0, 0, "das Programm löst kein Ereignis aus")
a = AUI::ButtonCreate(view, 300, 10, 100, 30, "A") : Other = a
CheckQuad(AUI::ListAdd(a, "x"), 0, "Button") : CheckError(AUI::#ErrorCode_WrongType, "Button") : CheckQuad(AUI::ListCount(view), 0, "View") : CheckError(AUI::#ErrorCode_WrongType, "View") : CheckQuad(AUI::ListCreate(a, 0, 0, 9, 9), 0, "Button als View") : CheckError(AUI::#ErrorCode_WrongType, "Button als View")
CheckQuad(AUI::ListInsert(4711, 0, "x"), 0, "falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "falsches Handle") : CheckQuad(AUI::ListRemove(4711, 0) + AUI::ListClear(4711) + AUI::ListSetText(4711, 0, "") + Len(AUI::ListGetText(4711, 0)), 0, "auch bei den anderen")
CheckQuad(AUI::ControlSetText(list, "x"), 0, "ControlSetText") : CheckError(AUI::#ErrorCode_WrongType, "ControlSetText") : CheckQuad(AUI::ControlSetRange(list, 0, 1), 0, "ControlSetRange") : CheckError(AUI::#ErrorCode_WrongType, "ControlSetRange") : CheckQuad(AUI::ControlSetPicture(list, 0), 0, "ControlSetPicture")
before = AUI::TestCounter(0) : AUI::ListAdd(list, "A") : i = AUI::TestCounter(0) : thread = CreateThread(@ForeignThread(), list) : WaitThread(thread, 10000) : Check(Bool(ThreadResult = 0 And AUI::TestCounter(0) = i), "fremder Thread wird abgewiesen") : AUI::ListClear(list) : CheckQuad(AUI::TestCounter(0), before, "nichts bleibt übrig")

; --- Lage, Bild und Leiste. Die Liste reicht von 50,40 bis 250,140, zu sehen sind 96 Einheiten ---

For i = 0 To 2 : AUI::ListAdd(list, "Eintrag " + i) : Next : CheckQuad(AUI::TestBar(list), 0, "drei Zeilen passen") : AUI::ListAdd(list, "Eintrag 3") : bar = AUI::TestBar(list) : Check(bar, "vier nicht") : CheckText(BoxOf(bar), "236,40,250,140", "Lage der Leiste")
For i = 4 To 19 : AUI::ListAdd(list, "Eintrag " + i) : Next : CheckAt(list, -1, 0, "20 Einträge")
AUI::ControlSetValue(list, 3) : CheckAt(list, 3, 16, "die Auswahl kommt ins Bild") : AUI::ControlSetValue(list, 2) : CheckAt(list, 2, 16, "schon zu sehen") : AUI::ControlSetValue(list, 0) : CheckAt(list, 0, 0, "wieder hoch") : AUI::ControlSetValue(list, 19) : CheckAt(list, 19, 464, "der letzte")
AUI::ControlSetValue(list, -1) : CheckAt(list, -1, 464, "abwählen scrollt nicht") : AUI::ControlSetValue(list, 1) : CheckAt(list, 1, 28, "oben bündig") : AUI::ControlSetValue(list, 0)
ShotAway() : CheckPixel(200, 45, #FillPressed, "gewählte Zeile") : CheckPixel(200, 75, #White, "andere Zeile") : CheckPixel(53, 56, #Accent, "Strich vor der gewählten") : CheckPixel(53, 43, #FillPressed, "er ist kürzer als die Zeile") : CheckPixel(50, 90, #Mark, "Rahmen")
CheckPixel(243, 60, #Mark, "Schieber") : CheckPixel(238, 130, #White, "daneben Hintergrund") : Ink(57, 72, 235, 96, #White, @box) : Check(Bool(box\left >= 60 And box\left <= 62 And box\right < 130 And box\top > 74 And box\bottom < 95), "Text der zweiten Zeile", Edges(@box))
Mouse(view, #WM_MOUSEMOVE, 100, 80) : UpdateWindow_(window) : Capture(window, #Wide, #High) : CheckPixel(200, 75, #FillHover, "Maus über einer Zeile") : CheckPixel(200, 45, #FillPressed, "die gewählte bleibt") : Mouse(view, #WM_MOUSEMOVE, 100, 105) : UpdateWindow_(window) : Capture(window, #Wide, #High) : CheckPixel(200, 100, #FillHover, "die Maus geht eine Zeile weiter") : CheckPixel(200, 75, #White, "die vorige ist wieder normal") : Mouse(view, #WM_MOUSEMOVE, 100, 80) : CheckQuad(AUI::TestList(list, 1), 1, "Zeile unter der Maus")
AUI::ControlSetValue(list, 5) : CheckAt(list, 5, 72, "gescrollt") : CheckQuad(AUI::TestList(list, 1), 3, "unter der Maus liegt jetzt eine andere") : Send(#WM_MOUSELEAVE, 0, 0) : CheckQuad(AUI::TestList(list, 1), -1, "Maus weg")
AUI::ControlEnable(list, #False) : ShotAway() : CheckPixel(200, 100, #FillDisabled, "gesperrt: Fläche") : Check(Bool(AUI::TestGet(bar, 0) & #Enabled = 0), "die Leiste auch") : Click(100, 60) : Click(243, 130) : Wheel(-120, 100, 60) : CheckAt(list, 5, 72, "gesperrt: keine Eingaben") : CheckEvents(0, 0, 0, "gesperrt")
AUI::ControlEnable(list, #True) : Check(Bool(AUI::TestGet(bar, 0) & #Enabled), "wieder frei") : AUI::ControlShow(list, #False) : Check(Bool(AUI::TestGet(bar, 0) & #Covered), "versteckt: Leiste auch") : ShotAway() : CheckPixel(243, 60, #Ground, "nichts zu sehen") : CheckPixel(100, 60, #Ground, "nichts zu sehen")
AUI::ControlShow(list, #True) : Check(Bool(AUI::TestGet(bar, 0) & #Covered = 0), "wieder da") : AUI::ControlResize(list, 50, 40, 200, 300) : CheckAt(list, 5, 72, "höher") : AUI::ControlSetValue(list, 19) : AUI::ControlResize(list, 50, 40, 200, 564) : CheckAt(list, 19, 0, "alles passt") : CheckQuad(AUI::TestBar(list), 0, "keine Leiste")
AUI::ControlResize(list, 50, 40, 200, 563) : Check(AUI::TestBar(list), "eine Einheit zu wenig") : AUI::ControlResize(list, 50, 40, 9, 3) : Shot() : Click(52, 41) : AUI::ControlResize(list, 50, 40, 0, 0) : Shot() : Down(#VK_NEXT) : AUI::ControlResize(list, 50, 40, 200, 100) : AUI::ControlSetValue(list, 0) : Pump() : Clicks = 0
AUI::ThemeSet(AUI::#Theme_Dark) : ShotAway() : CheckPixel(200, 45, $27506B, "dunkel: gewählt") : CheckPixel(200, 75, $2B2B2B, "dunkel: Hintergrund") : AUI::ThemeSet(AUI::#Theme_Light)

; --- Maus ---

AUI::ControlSetValue(list, 0) : Click(100, 80) : CheckAt(list, 1, 0, "Klick wählt") : CheckEvents(1, AUI::#Event_Change, list, "Klick") : CheckQuad(AUI::TestFocus(view), list, "und nimmt den Fokus") : ShotAway() : CheckPixel(51, 90, #Accent, "Rahmen mit Fokus")
Rest() : Click(100, 80) : CheckEvents(0, 0, 0, "noch einmal auf dieselbe") : Click(100, 80) : CheckEvents(1, AUI::#Event_Click, list, "Doppelklick") : Click(100, 80) : CheckEvents(0, 0, 0, "der dritte beginnt von vorn") : Click(100, 80) : CheckEvents(1, AUI::#Event_Click, list, "vier sind zwei Doppelklicks")
Rest() : Click(100, 60) : Click(100, 80) : CheckEvents(2, AUI::#Event_Change, list, "schnell auf zwei verschiedene") : Rest() : Click(100, 80) : AUI::ListSetText(list, 1, "neu") : Click(100, 80) : CheckEvents(0, 0, 0, "dazwischen geändert: kein Doppelklick") : AUI::ListSetText(list, 1, "Eintrag 1")
Click(100, 135) : CheckAt(list, 3, 16, "Klick auf eine halbe Zeile holt sie ganz ins Bild") : Pump() : Clicks = 0 : AUI::ControlSetValue(list, 0)
Mouse(view, #WM_LBUTTONDOWN, 100, 50) : Mouse(view, #WM_MOUSEMOVE, 100, 100) : CheckAt(list, 2, 0, "ziehen wählt") : CheckEvents(1, AUI::#Event_Change, list, "ziehen") : Mouse(view, #WM_MOUSEMOVE, 100, 100) : CheckEvents(0, 0, 0, "ohne Bewegung nichts")
Mouse(view, #WM_MOUSEMOVE, 100, 200) : CheckAt(list, 5, 72, "unter die Liste gezogen") : Mouse(view, #WM_MOUSEMOVE, 100, 30000) : CheckAt(list, 19, 464, "weit darunter") : Mouse(view, #WM_MOUSEMOVE, 100, -30000) : CheckAt(list, 0, 0, "weit darüber") : Mouse(view, #WM_LBUTTONUP, 100, 50) : Mouse(view, #WM_MOUSEMOVE, 100, 100) : CheckAt(list, 0, 0, "losgelassen") : Pump() : Clicks = 0
AUI::ListClear(list) : Click(100, 60) : Mouse(view, #WM_LBUTTONDOWN, 100, 50) : Mouse(view, #WM_MOUSEMOVE, 100, 100) : Mouse(view, #WM_LBUTTONUP, 100, 100) : CheckEvents(0, 0, 0, "leere Liste") : AUI::ListAdd(list, "Eintrag 0") : AUI::ListAdd(list, "Eintrag 1") : Click(100, 130) : CheckAt(list, -1, 0, "Klick unter die letzte Zeile") : CheckEvents(0, 0, 0, "unter der letzten")
AUI::ControlSetValue(list, 1) : Mouse(view, #WM_LBUTTONDOWN, 100, 80) : AUI::ListClear(list) : Mouse(view, #WM_MOUSEMOVE, 100, 90) : Mouse(view, #WM_LBUTTONUP, 100, 90) : CheckAt(list, -1, 0, "beim Ziehen geleert") : For i = 0 To 19 : AUI::ListAdd(list, "Eintrag " + i) : Next : Pump() : Clicks = 0
Mouse(view, #WM_LBUTTONDOWN, 243, 50) : Mouse(view, #WM_MOUSEMOVE, 243, 9000) : Mouse(view, #WM_LBUTTONUP, 243, 9000) : CheckAt(list, -1, 464, "Leiste gezogen") : Click(243, 45) : CheckAt(list, -1, 368, "Klick auf die Bahn blättert") : CheckEvents(0, 0, 0, "Scrollen ist kein Ereignis")

; --- Mausrad ---

If Lines = -1 : notch = 96 : Else : notch = Lines * #Row : EndIf
AUI::ControlSetValue(list, 0) : Wheels = 0 : Wheel(-120, 100, 60) : CheckAt(list, 0, notch, "eine Raste") : CheckWheels(0, "benutzt") : Wheel(120, 100, 60) : CheckAt(list, 0, 0, "zurück") : Wheel(120, 100, 60) : CheckWheels(1, "am Anfang bekommt es das Fenster") : Wheel(-120, 243, 60) : CheckAt(list, 0, notch, "über der Leiste")
AUI::ControlSetValue(list, 0) : For i = 1 To 120 : Wheel(-1, 100, 60) : Next : CheckAt(list, 0, notch, "Touchpad") : CheckWheels(0, "Touchpad") : AUI::ListClear(list) : AUI::ListAdd(list, "kurz") : Wheel(-1, 100, 60) : Wheel(-120, 100, 60) : CheckWheels(2, "nichts zu scrollen: weitergeben")
Mouse(view, #WM_MOUSEMOVE, 100, 45) : AUI::ListClear(list) : For i = 0 To 19 : AUI::ListAdd(list, "Eintrag " + i) : Next : Mouse(view, #WM_MOUSEMOVE, 100, 46) : Wheel(-120 * 2, 100, 45) : CheckQuad(AUI::TestList(list, 1), (notch * 2 + 4) / #Row, "Zeile unter der Maus nach dem Scrollen") : Send(#WM_MOUSELEAVE, 0, 0)

; --- Tasten und Tippen ---

AUI::ControlFocus(list) : AUI::ControlSetValue(list, -1) : Down(#VK_DOWN) : CheckAt(list, 0, 0, "Pfeil runter beginnt oben") : CheckEvents(1, AUI::#Event_Change, list, "Pfeil runter") : Down(#VK_UP) : CheckAt(list, 0, 0, "oben ist Schluss") : CheckEvents(0, 0, 0, "oben ist Schluss")
Down(#VK_NEXT) : CheckAt(list, 2, 0, "Bild ab: eine Zeile bleibt stehen") : Down(#VK_NEXT) : CheckAt(list, 4, 44, "Bild ab") : Down(#VK_PRIOR) : CheckAt(list, 2, 44, "Bild auf") : Down(#VK_END) : CheckAt(list, 19, 464, "Ende") : Down(#VK_DOWN) : CheckAt(list, 19, 464, "unten ist Schluss") : Down(#VK_HOME) : CheckAt(list, 0, 0, "Pos1") : Pump() : Clicks = 0
Down(#VK_RETURN) : CheckEvents(1, AUI::#Event_Click, list, "Eingabetaste") : Send(#WM_KEYDOWN, #VK_RETURN, 1 << 30) : CheckEvents(0, 0, 0, "gehalten") : AUI::ControlSetValue(list, -1) : Down(#VK_RETURN) : CheckEvents(0, 0, 0, "ohne Auswahl") : Down(#VK_UP) : CheckAt(list, 0, 0, "Pfeil hoch beginnt auch oben") : Pump() : Clicks = 0
AUI::ListClear(list) : Down(#VK_DOWN) : Down(#VK_END) : Type("a", #False) : CheckEvents(0, 0, 0, "Tasten in einer leeren Liste")
For i = 1 To 9 : AUI::ListAdd(list, StringField("Aachen,Bad Tölz,Bad Urach,Berlin,Bremen,ärger,Ärmel,1 Punkt,B", i, ",")) : Next
Type("b") : CheckAt(list, 1, 0, "b") : CheckEvents(1, AUI::#Event_Change, list, "Tippen") : Type("b", #False) : CheckAt(list, 2, 0, "noch einmal b") : Type("bb", #False) : CheckAt(list, 4, 44, "und weiter") : Type("b", #False) : CheckAt(list, 8, 156, "bis zum letzten") : Type("b", #False) : CheckAt(list, 1, 28, "wieder von vorn")
Type("bad u") : CheckAt(list, 2, 28, "mit Leerzeichen") : Type("BE") : CheckAt(list, 3, 28, "Großbuchstaben") : Type("ä") : CheckAt(list, 5, 72, "Umlaut") : Type("ÄRM") : CheckAt(list, 6, 100, "Umlaut groß") : Type("xyz") : CheckAt(list, 6, 100, "nichts passt") : Type("1") : CheckAt(list, 7, 128, "Ziffer") : Type(" ") : CheckAt(list, 7, 128, "Leertaste allein")
Type(LSet("", 50, "q")) : Type("a", #False) : CheckAt(list, 7, 128, "sehr viel getippt") : Delay(1050) : Type("a", #False) : CheckAt(list, 0, 0, "nach einer Pause neu") : Send(#WM_CHAR, 13) : Send(#WM_CHAR, 27) : Send(#WM_CHAR, 9) : CheckAt(list, 0, 0, "Steuerzeichen") : Pump() : Clicks = 0
Type("b") : Type("a", #False) : CheckAt(list, 1, 0, "ba bleibt beim ersten Treffer") : AUI::ControlFocus(a) : Down(#VK_DOWN) : CheckAt(list, 1, 0, "ohne Fokus") : Key(#VK_TAB) : Pump() : Clicks = 0

; --- Im Scrollbereich und im Layout ---

area = AUI::ScrollAreaCreate(view, 300, 60, 200, 150) : list2 = AUI::ListCreate(area, 0, 0, 180, 100) : AUI::LabelCreate(area, 0, 300, 10, 10, "", 0) : For i = 0 To 9 : AUI::ListAdd(list2, "Zeile " + i) : Next
CheckText(BoxOf(AUI::TestBar(list2)), "466,60,480,160", "Leiste im Scrollbereich") : AUI::ControlSetValue(area, 30) : CheckText(BoxOf(AUI::TestBar(list2)), "466,30,480,130", "sie geht mit") : AUI::ControlSetValue(area, 0)
Mouse(view, #WM_LBUTTONDOWN, 473, 70) : Mouse(view, #WM_MOUSEMOVE, 473, 9000) : Mouse(view, #WM_LBUTTONUP, 473, 9000) : CheckQuad(AUI::TestList(list2, 0), 184, "ihr Ende") : Wheel(-120, 350, 80) : CheckQuad(Bool(AUI::ControlGetValue(area) > 0), 1, "das Mausrad geht dann an den Bereich")
AUI::ControlShow(area, #False) : Check(Bool(AUI::TestGet(AUI::TestBar(list2), 0) & #Covered), "Bereich versteckt: Leiste der Liste auch") : AUI::ListClear(list2) : For i = 0 To 9 : AUI::ListAdd(list2, "Zeile " + i) : Next : Check(Bool(AUI::TestGet(AUI::TestBar(list2), 0) & #Covered), "auch wenn sie neu erscheint") : ShotAway() : CheckPixel(473, 70, #Ground, "nichts zu sehen")
AUI::ControlShow(area, #True) : Check(Bool(AUI::TestGet(AUI::TestBar(list2), 0) & #Covered = 0), "alles wieder da") : AUI::ObjectFree(list2) : AUI::ControlSetValue(area, 0)
b = AUI::ColumnCreate(area, 0) : list2 = AUI::ListCreate(area, 0, 0, 0, 0) : AUI::LayoutAdd(b, list2, 100, 1) : AUI::LayoutFill(b, 10) : For i = 0 To 9 : AUI::ListAdd(list2, "Zeile " + i) : Next : AUI::ControlGetValue(area) : k = AUI::TestGet(list2, 3) : CheckQuad(AUI::TestGet(AUI::TestBar(list2), 3), k, "Leiste im Layout") : AUI::ObjectFree(area)
; Lange Texte enden vor der Leiste
AUI::ListClear(list) : For i = 0 To 9 : AUI::ListAdd(list, LSet("", 200, "M")) : Next : ShotAway() : Ink(55, 43, 236, 137, #White, @box) : Check(Bool(box\right <= 228 And box\right > 210), "langer Text ist gekürzt", Edges(@box))
AUI::ListClear(list) : AUI::ListAdd(list, LSet("", 200, "M")) : ShotAway() : Ink(55, 43, 247, 137, #White, @box) : Check(Bool(box\right <= 240 And box\right > 226), "ohne Leiste ist mehr Platz", Edges(@box))

; --- Viele Einträge ---

start = ElapsedMilliseconds() : AUI::ListClear(list) : For i = 0 To 99999 : AUI::ListAdd(list, "Nummer " + i) : Next : start = ElapsedMilliseconds() - start : Check(Bool(start < 4000), "100000 Einträge", ": " + Str(start) + " ms")
AUI::ControlSetValue(list, 99999) : CheckAt(list, 99999, 2800000 - 96, "der letzte von 100000") : Shot() : Check(Bool(AUI::TestList(list, 2) <= 5), "nur sichtbare Zeilen sind gesetzt", ": " + Str(AUI::TestList(list, 2)))
For i = 0 To 9999 Step 101 : AUI::ControlSetValue(list, i) : Shot() : Next : Check(Bool(AUI::TestList(list, 2) <= 64), "höchstens 64 behalten ihr Layout", ": " + Str(AUI::TestList(list, 2)))
AUI::ListRemove(list, 50000) : CheckText(AUI::ListGetText(list, 50000), "Nummer 50001", "Entfernen in der Mitte") : AUI::ControlSetValue(list, 50000) : CheckText(FreshCompare(), "", "Bild danach") : AUI::ListClear(list) : CheckAt(list, -1, 0, "alles entfernt")

; --- Zufällige Änderungen gegen das Modell ---

NewList M.s()
RandomSeed(#SEED) : ok = #True : AUI::ControlFocus(list) : AUI::ControlResize(list, 50, 40, 200, 100)
For j = 1 To #ROUNDS
  AUI::ListClear(list) : ClearList(M()) : value = -1 : top = 0 : page = 96 : AUI::ControlResize(list, 50, 40, 200, page + 4) : Dpi = 96 : AUI::TestSetDpi(view, 96) : Zoom = 100 : AUI::ViewSetZoom(view, 100) : Pump() : Clicks = 0
  For i = 1 To 150
    k = Random(15) : count = ListSize(M()) : If count < 5 : k = 0 : EndIf : n = 0 : c = value
    If count : n = Random(count - 1) : EndIf
    Select k
      Case 0 To 2 ; einfügen
        n = Random(count) : detail$ = Chr(Random('F', 'A')) + Str(Random(999)) : AUI::ListInsert(list, n, detail$)
        If n = count : LastElement(M()) : AddElement(M()) : Else : SelectElement(M(), n) : InsertElement(M()) : EndIf : M() = detail$ : If value >= n : value + 1 : EndIf : c = value
      Case 3, 4 : AUI::ListRemove(list, n) : SelectElement(M(), n) : DeleteElement(M()) : If value = n : value = -1 : ElseIf value > n : value - 1 : EndIf : c = value
      Case 5 : detail$ = "neu" + Str(Random(999)) : AUI::ListSetText(list, n, detail$) : SelectElement(M(), n) : M() = detail$
      Case 6 : n = Random(count + 2) - 1 : AUI::ControlSetValue(list, n) : value = Least(n, count - 1) : c = value : If value >= 0 : top = Least(Most(top, (value + 1) * #Row - page), value * #Row) : EndIf
      Case 7 : page = Random(250, 20) : AUI::ControlResize(list, 50, 40, 200, page + 4)
      Case 8 : If Random(1) : Dpi = 96 + Random(4) * 24 : AUI::TestSetDpi(view, Dpi) : Else : Zoom = Random(150, 60) : AUI::ViewSetZoom(view, Zoom) : EndIf
      Case 9 : n = Random(6) - 3 : Wheel(n * 120, Scaled(60), Scaled(50)) : If Lines = -1 : top - n * page : Else : top - n * notch : EndIf
      Case 10 To 12 ; Klick
        y = Random(Scaled(40 + page + 4) - Scaled(40) - 1) + Scaled(40)
        For n = 0 To count : If Scaled(40) + Scaled((n + 1) * #Row - top + 2) > y : Break : EndIf : Next
        If y < Scaled(40) + Scaled(2 - top) : n = count : EndIf ; auf dem Rand
        Click(Scaled(60), y) : If n < count : value = n : top = Least(Most(top, (value + 1) * #Row - page), value * #Row) : EndIf
      Default ; Tasten
        n = Random(5) : Down(PeekI(?Keys + n * 8)) : x = Most(1, page / #Row - 1)
        Select n : Case 0 : value + 1 : Case 1 : value - 1 : Case 2 : value = Most(value, 0) + x : Case 3 : value - x : Case 4 : value = 0 : Case 5 : value = count - 1 : EndSelect
        value = Most(0, Least(value, count - 1)) : top = Least(Most(top, (value + 1) * #Row - page), value * #Row)
    EndSelect
    count = ListSize(M()) : top = Most(0, Least(top, count * #Row - page)) : detail$ = "" : Pump(1)
    If AUI::ListCount(list) <> count : detail$ = "Anzahl " + Str(AUI::ListCount(list)) : EndIf
    If AUI::ControlGetValue(list) <> value Or AUI::TestList(list, 0) <> top : detail$ = "Auswahl " + Str(AUI::ControlGetValue(list)) + " bei " + Str(AUI::TestList(list, 0)) + " statt " + Str(value) + " bei " + Str(top) : EndIf
    If Bool(AUI::TestBar(list)) <> Bool(count * #Row > page) : detail$ = "Leiste" : EndIf
    ForEach M() : If AUI::ListGetText(list, ListIndex(M())) <> M() : detail$ = "Text " + Str(ListIndex(M())) : Break : EndIf : Next
    x = Bool(c <> value) : If k = 10 Or k = 11 Or k = 12 : If Clicks And ClickType = AUI::#Event_Click : Clicks - 1 : EndIf : EndIf ; zufälliger Doppelklick
    If Clicks <> x And detail$ = "" : detail$ = Str(Clicks) + " Ereignisse statt " + Str(x) : EndIf : Clicks = 0
    Send(#WM_MOUSELEAVE, 0, 0) : If detail$ = "" : If Random(4) = 0 Or k < 6 : detail$ = FreshCompare() : Else : Shot() : EndIf : EndIf
    If detail$ = "" ; Farbe jeder Zeile
      For n = 0 To count - 1
        y = Scaled(40) + Scaled(n * #Row - top + 2) + Scaled(2) : If y < Scaled(40) + Scaled(3) Or y >= Least(#High, Scaled(40 + page) - 1) : Continue : EndIf
        x = #White : If n = value : x = #FillPressed : EndIf
        If Pixel(Scaled(50) + Scaled(130), y) <> x : detail$ = "Farbe der Zeile " + Str(n) + " ist $" + Hex(Pixel(Scaled(50) + Scaled(130), y)) + ", Auswahl " + Str(value) + ", Stelle " + Str(y) + ", oben " + Str(top) + ", Seite " + Str(page) + ", " + Str(Dpi) + " DPI, " + Str(Zoom) + " %" : Break : EndIf
      Next
    EndIf
    If detail$ : detail$ = ": Runde " + Str(j) + ", Schritt " + Str(i) + ", Art " + Str(k) + ", " + detail$ : ok = #False : Break 2 : EndIf
  Next
Next
Check(ok, Str(#ROUNDS * 150) + " zufällige Änderungen gleich Modell", detail$)
Dpi = 96 : AUI::TestSetDpi(view, 96) : Zoom = 100 : AUI::ViewSetZoom(view, 100) : AUI::ListClear(list) : Pump() : Clicks = 0

; Ein neuer Text liegt oft im Speicher des alten. Gezeichnet wird trotzdem der neue
ok = #True
For i = 1 To 30
  AUI::ListClear(list) : AUI::ListAdd(list, "MMMM") : ShotAway() : Ink(60, 45, 200, 65, #White, @box) : n = box\right
  If i & 1 : AUI::ListSetText(list, 0, "NNNN") : AUI::ListSetText(list, 0, "iiii") : Else : AUI::ListRemove(list, 0) : AUI::ListAdd(list, "iiii") : EndIf
  ShotAway() : Ink(60, 45, 200, 65, #White, @box) : If box\right = 0 Or box\right > n - 15 : ok = #False : EndIf
Next
Check(ok, "nach dem Ändern und Entfernen nie der alte Text", Edges(@box)) : AUI::ListClear(list) : Pump() : Clicks = 0

; Kommt die Leiste dazu, brechen lange Texte früher um: wie eine Liste, die es gleich so gab
For j = 0 To 1
  list2 = AUI::ListCreate(view, 300, 40, 200, 100) : For i = 1 To 9 : AUI::ListAdd(list2, LSet("", 60, "W")) : If j = 0 And i = 3 : ShotAway() : EndIf : Next : ShotAway()
  If j : ok = CompareMemory(*Before, *Image, #Wide * #High * 4) : Else : *Before = AllocateMemory(#Wide * #High * 4) : CopyMemory(*Image, *Before, #Wide * #High * 4) : EndIf : AUI::ObjectFree(list2)
Next
Check(ok, "lange Texte, wenn die Leiste dazukommt")
; Mehr Einträge als erlaubt
list2 = AUI::ListCreate(view, 300, 40, 200, 100) : For i = 1 To 4194304 : n = AUI::ListAdd(list2, "") : Next : CheckQuad(n, 4194304, "so viele Einträge wie möglich") : CheckQuad(AUI::ListAdd(list2, "x"), 0, "einer mehr") : CheckError(AUI::#ErrorCode_OutOfMemory, "einer mehr") : CheckQuad(AUI::ListCount(list2), 4194304, "die übrigen bleiben")
AUI::ControlSetValue(list2, 4194303) : CheckQuad(AUI::TestList(list2, 0), 4194304 * #Row - 96, "bis zum letzten gescrollt") : Shot() : AUI::ObjectFree(list2)

; --- Speichermangel und Lebensdauer ---

For j = 0 To 1
  i = 0 : ok = #True : detail$ = ""
  Repeat
    i + 1 : before = AUI::TestCounter(0) : If j : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
    list2 = AUI::ListCreate(view, 0, 0, 100, 100) : error = AUI::LastError() : n = 0 : If list2 And error : ok = #False : detail$ + " halb angelegt " + Str(i) : EndIf
    If list2 : For k = 1 To 20 : If AUI::ListAdd(list2, "x" + k) : n + 1 : Else : error = AUI::LastError() : EndIf : Next : Shot() : EndIf
    AUI::TestFailCom(0) : AUI::TestFailAlloc(0)
    If list2 And AUI::ListCount(list2) <> n Or (n And AUI::ListGetText(list2, n - 1) = "") : ok = #False : detail$ + " Anzahl" : EndIf
    If list2 = 0 And error <> 6 + j : ok = #False : detail$ + " Fehler " + Str(error) : EndIf
    If list2 : b = AUI::ListSetText(list2, 0, "neu") : Shot() : AUI::ObjectFree(list2) : EndIf : If AUI::TestCounter(0) <> before : ok = #False : detail$ + " Zähler " + Str(i) + ":" + Str(AUI::TestCounter(0) - before) : EndIf
  Until (list2 And n = 20 And i > 45) Or i > 90
  Check(Bool(ok And n = 20), StringField("Speichermangel,COM-Fehler", j + 1, ",") + " beim Anlegen, Füllen und Zeichnen", " (" + Str(i) + ")" + detail$)
Next
AUI::ListAdd(list, "alt") : AUI::TestFailAlloc(1) : CheckQuad(AUI::ListSetText(list, 0, "neu"), 0, "ListSetText ohne Speicher") : CheckError(AUI::#ErrorCode_OutOfMemory, "ListSetText ohne Speicher") : CheckText(All(list), "alt|", "der alte Text bleibt")
AUI::TestFailAlloc(0) : Shot() : before = AUI::TestCounter(0) : For i = 1 To 300 : list2 = AUI::ListCreate(view, 0, 0, 100, 100) : For k = 1 To 5 : AUI::ListAdd(list2, "x" + k) : Next : AUI::ControlSetValue(list2, 4) : AUI::ObjectFree(list2) : Next : CheckQuad(AUI::TestCounter(0), before, "300 angelegt und freigegeben")
Mouse(view, #WM_LBUTTONDOWN, 100, 50) : AUI::ObjectFree(list) : Mouse(view, #WM_MOUSEMOVE, 100, 60) : Mouse(view, #WM_LBUTTONUP, 100, 60) : CheckQuad(AUI::ListCount(list), 0, "beim Ziehen freigegeben") : CheckError(AUI::#ErrorCode_InvalidHandle, "beim Ziehen freigegeben")
second = AUI::ViewCreate(WindowID(0), 0, #High, 200, 200) : list = AUI::ListCreate(second, 0, 0, 100, 100) : For i = 0 To 9 : AUI::ListAdd(list, "x" + i) : Next : AUI::ObjectFree(second) : CheckQuad(AUI::ListCount(list), 0, "mit der View freigegeben")
; Shutdown räumt nach Platznummern auf, hier kommt dadurch die Leiste vor ihrer Liste dran
a = AUI::LabelCreate(view, 0, 0, 1, 1, "", 0) : b = AUI::LabelCreate(view, 0, 0, 1, 1, "", 0) : If a & $FFFFF > b & $FFFFF : Swap a, b : EndIf : AUI::ObjectFree(a) : AUI::ObjectFree(b)
list = AUI::ListCreate(view, 0, 0, 100, 100) : For i = 0 To 9 : AUI::ListAdd(list, "x" + i) : Next : Check(Bool(AUI::TestBar(list) & $FFFFF < list & $FFFFF), "Leiste hat den kleineren Platz") : CheckQuad(AUI::Shutdown(), 0, "Shutdown: kein Leck")

CheckAllFunctions("Font,Animation,Drop,Drag,Custom,Paint,Path,ListSetPicture,ListSetMultiSelect,ListSelect,ListIsSelected,ListNextSelected,ListEnableMenu,ListMenuRow,Outline,Tabs,Group,NumberField,Knob,ScrollArea,Option,Board,Image,Picture,ErrorSet,Test,Row,Column,Layout,Version,Event,View,Label,Checkbox,Switch,Slider,Progress,Control,TextField,Theme,Combo,Menu,Table,ListSetData,ListGetData,Editor")
TestEnd()

DataSection
  Keys:
  Data.i #VK_DOWN, #VK_UP, #VK_NEXT, #VK_PRIOR, #VK_HOME, #VK_END
EndDataSection
