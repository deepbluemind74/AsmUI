; PopupTests.pb - prüft ComboBox, Menü und Tooltip und das Aufklappfenster darunter
;
; Tasten und Klicks neben das Aufklappfenster gehen durch die Warteschlange, nur so laufen sie durch
; dessen Hook. Ein Modell in PureBasic rechnet bei zufälligen Eingaben mit.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

CompilerIf Not Defined(ROUNDS, #PB_Constant)
  #ROUNDS = 20
CompilerEndIf
CompilerIf Not Defined(SEED, #PB_Constant)
  #SEED = 20261224
CompilerEndIf

#Row = 28
#Hover = 16 : #Focused = 64 ; aus widget.inc

Global menu, combo, ThreadResult, Wheels, Menus, Dpi = 96

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

Procedure Popup()
  ProcedureReturn AUI::TestPopup(0, 0)
EndProcedure

Procedure Inner()
  ProcedureReturn AUI::TestPopup(0, 2)
EndProcedure

; Zustand der ComboBox: Auswahl, aufgeklappt mit Markierung oder zu
Procedure.s State()
  If Popup() : ProcedureReturn Str(AUI::ControlGetValue(combo)) + " auf " + Str(AUI::ControlGetValue(Inner())) : EndIf
  ProcedureReturn Str(AUI::ControlGetValue(combo)) + " zu"
EndProcedure

Procedure CheckState(expected$, name$)
  CheckText(State(), expected$, name$)
EndProcedure

; Wie Key(), aber ohne Wartezeit für die Zufallsläufe
Procedure Press(key)
  PostMessage_(GetFocus_(), #WM_KEYDOWN, key, 1) : Pump(1)
EndProcedure

; Maus im Aufklappfenster
Procedure PopupMouse(message, x, y, keys = 0)
  SendMessage_(Popup(), message, keys, (x & $FFFF) | (y & $FFFF) << 16)
EndProcedure

Procedure PopupClick(x, y)
  Protected popup = Popup()
  SendMessage_(popup, #WM_LBUTTONDOWN, 0, x | y << 16) : SendMessage_(popup, #WM_LBUTTONUP, 0, x | y << 16)
EndProcedure

; Klick durch die Warteschlange, wie ein echter
Procedure Tap(hwnd, x, y, down = #WM_LBUTTONDOWN, up = #WM_LBUTTONUP)
  PostMessage_(hwnd, down, 0, (x & $FFFF) | (y & $FFFF) << 16) : If up : PostMessage_(hwnd, up, 0, (x & $FFFF) | (y & $FFFF) << 16) : EndIf
  Pump(1)
EndProcedure

Procedure Char(text$)
  Protected i
  For i = 1 To Len(text$) : PostMessage_(GetFocus_(), #WM_CHAR, Asc(Mid(text$, i, 1)), 1) : Next : Pump()
EndProcedure

; Lässt die Menütaste los. Bei einer echten schickt Windows selbst die zweite Nachricht
Procedure MenuKey()
  PostMessage_(GetFocus_(), #WM_KEYUP, #VK_APPS, 1 | 3 << 30) : PostMessage_(GetFocus_(), #WM_CONTEXTMENU, GetFocus_(), -1) : Pump()
EndProcedure

Procedure ShiftF10()
  Protected Dim keys.a(255), Dim old.a(255)
  GetKeyboardState_(@old(0)) : CopyArray(old(), keys()) : keys(#VK_SHIFT) = $80 : SetKeyboardState_(@keys(0))
  PostMessage_(GetFocus_(), #WM_SYSKEYDOWN, #VK_F10, 1) : Pump() : SetKeyboardState_(@old(0))
EndProcedure

Procedure SysKey(key)
  PostMessage_(GetFocus_(), #WM_SYSKEYDOWN, key, 1 | 1 << 29) : Pump()
EndProcedure

Procedure Wheel(hwnd, delta, x, y)
  Protected point.POINT
  point\x = x : point\y = y : ClientToScreen_(hwnd, @point)
  PostMessage_(hwnd, #WM_MOUSEWHEEL, (delta & $FFFF) << 16, (point\x & $FFFF) | (point\y & $FFFF) << 16) : Pump()
EndProcedure

; Aufklappfenster ab der View: links, oben, Breite, Höhe
Procedure.s PlaceOf(hwnd)
  Protected box.RECT, point.POINT
  If hwnd = 0 Or IsWindowVisible_(hwnd) = 0 : ProcedureReturn "nicht zu sehen" : EndIf
  GetWindowRect_(hwnd, @box) : ClientToScreen_(window, @point)
  ProcedureReturn Str(box\left - point\x) + "," + Str(box\top - point\y) + "," + Str(box\right - box\left) + "," + Str(box\bottom - box\top)
EndProcedure

Procedure Callback(hwnd, message, wParam, lParam)
  If message = #WM_MOUSEWHEEL Or message = #WM_MOUSEHWHEEL : Wheels + 1 : EndIf
  If message = #WM_CONTEXTMENU : Menus + 1 : EndIf
  ProcedureReturn #PB_ProcessPureBasicEvents
EndProcedure

; Die echte Maus ist nie im Fenster, Windows meldet deshalb nach jeder Bewegung ihr Verlassen. Das zählt
; hier nur, wenn es der Test selbst schickt.
Procedure NoLeave(code, removed, *message.MSG)
  If code = 0 And *message\message = #WM_MOUSELEAVE : *message\message = #WM_NULL : EndIf
  ProcedureReturn CallNextHookEx_(0, code, removed, *message)
EndProcedure

Procedure ForeignThread(menu)
  ThreadResult = AUI::ComboCreate(view, 0, 0, 10, 10) + AUI::MenuCreate(view) + AUI::MenuAdd(menu, "x") + AUI::MenuShow(menu, 0) + AUI::ControlSetTooltip(combo, "x")
  If AUI::LastError() <> AUI::#ErrorCode_WrongThread : ThreadResult = -1 : EndIf
EndProcedure

Procedure.i Least(a, b) : If a < b : ProcedureReturn a : EndIf : ProcedureReturn b : EndProcedure
Procedure.i Most(a, b) : If a > b : ProcedureReturn a : EndIf : ProcedureReturn b : EndProcedure

; Lässt die Maus auf einer Stelle ruhen, ohne zu warten
Procedure Rest(x, y)
  Mouse(view, #WM_MOUSEMOVE, x, y) : If AUI::TestPopup(view, 5) : Send(#WM_TIMER, 1, 0) : EndIf
EndProcedure

Procedure Send2(hwnd, message, wParam)
  SendMessage_(hwnd, message, wParam, 0)
EndProcedure

; Prüfsumme des Bilds
Procedure Sum(w, h)
  Protected i, sum = 17
  For i = 0 To w * h - 1 : sum = (sum * 31 + PeekL(*Image + i * 4) & $FFFFFF) & $FFFFFFFFFFFF : Next : ProcedureReturn sum
EndProcedure

; Öffnet das Menü an der Maus. Auf dem eigenen Desktop der Tests gibt es keine, dann ist es ein Fehler
Procedure AtMouse()
  Protected point.POINT, box.RECT, work.RECT
  SystemParametersInfo_(#SPI_GETWORKAREA, 0, @work, 0)
  If GetCursorPos_(@point)
    CheckQuad(AUI::MenuShow(menu, 0), 1, "MenuShow an der Maus") : GetWindowRect_(Popup(), @box)
    Check(Bool(box\left = Least(point\x, work\right - box\right + box\left) And (box\top = point\y Or box\bottom = point\y)), "Lage an der Maus", Edges(@box))
  Else
    CheckQuad(AUI::MenuShow(menu, 0), 0, "MenuShow ohne Maus") : CheckError(AUI::#ErrorCode_System, "MenuShow ohne Maus")
  EndIf
EndProcedure

; Umriss von allem in einem Teil des offenen Menüs: links, oben, rechts, unten
Procedure.s MenuInk(top, bottom, left, right)
  Protected box.RECT, x, y, w, l = 9999, t = 9999, r = -1, b
  UpdateWindow_(Popup()) : GetClientRect_(Popup(), @box) : w = box\right : Capture(Popup(), w, box\bottom)
  For y = top To bottom - 1 : For x = left To right - 1
    If PeekL(*Image + (y * w + x) * 4) & $FFFFFF <> #White : If x < l : l = x : EndIf : If x >= r : r = x + 1 : EndIf : If y < t : t = y : EndIf : b = y + 1 : EndIf
  Next : Next
  If r < 0 : ProcedureReturn "leer" : EndIf : ProcedureReturn Str(l) + "," + Str(t) + "," + Str(r) + "," + Str(b)
EndProcedure

; Zahl der Punkte in der vollen Textfarbe
Procedure MenuInks(top, bottom, left, right)
  Protected box.RECT, x, y, n
  UpdateWindow_(Popup()) : GetClientRect_(Popup(), @box) : Capture(Popup(), box\right, box\bottom)
  For y = top To bottom - 1 : For x = left To right - 1 : n + Bool(PeekL(*Image + (y * box\right + x) * 4) & $FFFFFF = #Ink) : Next : Next : ProcedureReturn n
EndProcedure

Procedure Tip()
  ProcedureReturn AUI::TestPopup(view, 3)
EndProcedure

; Bild des Tooltips als Prüfsumme, 0 = keiner zu sehen
Procedure TipSum()
  Protected box.RECT
  If Tip() = 0 : ProcedureReturn 0 : EndIf
  GetClientRect_(Tip(), @box) : UpdateWindow_(Tip()) : Capture(Tip(), box\right, box\bottom)
  ProcedureReturn Sum(box\right, box\bottom)
EndProcedure

; Eigenes Control mit einem Tooltip je Stelle: unter 40 "links", ab 60 "rechts daneben", dazwischen keiner.
; Den Text setzt es nur, wenn die Maus die Stelle wechselt
Global Part, PartSets
Procedure.l Parts(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Protected now
  If Event = AUI::#Custom_MouseMove
    If X < 40 : now = 1 : ElseIf X >= 60 : now = 2 : EndIf
    If now <> Part
      Part = now : PartSets + 1
      Select now
        Case 0 : AUI::ControlSetTooltip(Control, "")
        Case 1 : AUI::ControlSetTooltip(Control, "links")
        Case 2 : AUI::ControlSetTooltip(Control, "rechts daneben")
      EndSelect
    EndIf
  EndIf
EndProcedure

Define a, b, c, f, i, j, k, n, x, y, ok, error, before, thread, detail$, text$, menu2, second, area, value, mark, count, open, box.RECT, work.RECT, point.POINT, Dim H(20), Dim S(20), popup, style, start.q, events, instance
AUI::Init() : OpenTestWindow(0, #W, #H) : SetWindowCallback(@Callback(), 0) : SetWindowsHookEx_(#WH_GETMESSAGE, @NoLeave(), 0, GetCurrentThreadId_())
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view)
AUI::TestSetDpi(view, 96) : Pump()
Ground = AUI::ThemeBackground() : Ground = Red(Ground) << 16 | Green(Ground) << 8 | Blue(Ground)

; --- ComboBox: Einträge und Fehler ---

combo = AUI::ComboCreate(view, 50, 40, 200, 30) : Check(combo, "ComboCreate") : CheckState("-1 zu", "nichts gewählt") : b = AUI::ButtonCreate(view, 50, 200, 100, 30, "B")
Tap(window, 100, 50) : CheckState("-1 zu", "ohne Einträge klappt nichts auf") : For i = 0 To 19 : AUI::ListAdd(combo, "Eintrag " + i) : Next : CheckQuad(AUI::ListCount(combo), 20, "ListAdd") : AUI::ControlSetValue(combo, 3) : CheckText(AUI::ControlGetText(combo), "Eintrag 3", "ControlGetText")
AUI::ListInsert(combo, 0, "neu") : CheckQuad(AUI::ControlGetValue(combo), 4, "Einfügen davor") : AUI::ListRemove(combo, 0) : AUI::ListSetText(combo, 3, "x") : CheckText(AUI::ControlGetText(combo), "x", "ListSetText") : AUI::ListSetText(combo, 3, "Eintrag 3") : CheckText(AUI::ListGetText(combo, 19), "Eintrag 19", "ListGetText")
CheckQuad(AUI::ListAdd(b, "x"), 0, "Button") : CheckError(AUI::#ErrorCode_WrongType, "Button") : CheckQuad(AUI::ComboCreate(4711, 0, 0, 9, 9), 0, "falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "falsches Handle") : CheckQuad(AUI::ControlSetText(combo, "x"), 0, "ControlSetText") : CheckError(AUI::#ErrorCode_WrongType, "ControlSetText")
CheckEvents(0, 0, 0, "das Programm löst kein Ereignis aus") : CheckQuad(AUI::TestPopup(view, 4), 0, "das Fenster entsteht erst beim Aufklappen")

; --- Aufklappen, Lage und Bild ---

Tap(window, 100, 50) : CheckState("3 auf 3", "Klick klappt auf") : popup = Popup() : CheckText(PlaceOf(popup), "50,70,200,228", "acht Zeilen direkt darunter") : CheckEvents(0, 0, 0, "Aufklappen ist kein Ereignis")
CheckQuad(GetWindow_(popup, #GW_OWNER), WindowID(0), "es gehört dem Fenster") : Check(Bool(GetFocus_() = window And AUI::TestGet(combo, 0) & #Focused), "der Fokus bleibt in der View") : CheckQuad(SendMessage_(popup, #WM_MOUSEACTIVATE, 0, 0), #MA_NOACTIVATE, "ein Klick aktiviert es nicht")
UpdateWindow_(popup) : Capture(popup, 200, 228) : CheckQuad(PeekL(*Image + (90 * 200 + 150) * 4) & $FFFFFF, #FillPressed, "die Auswahl ist markiert") : CheckQuad(PeekL(*Image + (60 * 200 + 150) * 4) & $FFFFFF, #White, "andere nicht") : CheckQuad(PeekL(*Image + 150 * 4) & $FFFFFF, #Line, "Rahmen") : CheckQuad(PeekL(*Image + (10 * 200 + 193) * 4) & $FFFFFF, #Mark, "Leiste")
CheckQuad(Bool(GetClassLongPtr_(popup, #GCL_STYLE) & $20000), 1, "mit Schatten") : Key(#VK_ESCAPE) : CheckState("3 zu", "Escape") : CheckText(PlaceOf(popup), "nicht zu sehen", "das Fenster ist versteckt")
ShotAway() : Ink(60, 45, 200, 65, #Fill, @box) : Check(Bool(box\left >= 60 And box\right > 100 And box\right < 130), "Text im zugeklappten Zustand", Edges(@box)) : Ink(215, 45, 245, 65, #Fill, @box) : Check(Bool(box\left >= 224 And box\right <= 240 And box\bottom - box\top >= 4 And box\bottom - box\top <= 8), "Pfeil", Edges(@box))
AUI::ControlSetValue(combo, -1) : ShotAway() : Ink(60, 45, 200, 65, #Fill, @box) : CheckQuad(box\right, 0, "ohne Auswahl leer") : AUI::ControlSetValue(combo, 3)
AUI::ControlEnable(combo, #False) : ShotAway() : CheckPixel(200, 50, #FillDisabled, "gesperrt") : Tap(window, 100, 50) : CheckState("3 zu", "gesperrt klappt nichts auf") : AUI::ControlEnable(combo, #True) : AUI::ControlFocus(combo)
; Am unteren Rand geht es nach oben auf, am rechten bleibt es auf dem Bildschirm
SystemParametersInfo_(#SPI_GETWORKAREA, 0, @work, 0) : ResizeWindow(0, 40, work\bottom - 100, #PB_Ignore, #PB_Ignore) : Pump() : Tap(window, 100, 50) : CheckText(PlaceOf(Popup()), "50,-188,200,228", "am unteren Rand darüber") : Key(#VK_ESCAPE)
ResizeWindow(0, work\right - 150, 40, #PB_Ignore, #PB_Ignore) : Pump() : Tap(window, 100, 50) : GetWindowRect_(Popup(), @box) : CheckQuad(box\right, work\right, "am rechten Rand verschoben") : Key(#VK_ESCAPE)
ResizeWindow(0, work\left - 100, 40, #PB_Ignore, #PB_Ignore) : Pump() : Tap(window, 120, 50) : GetWindowRect_(Popup(), @box) : CheckQuad(box\left, work\left, "am linken auch") : Key(#VK_ESCAPE) : ResizeWindow(0, 40, 40, #PB_Ignore, #PB_Ignore) : Pump()

; --- Tasten ---

Key(#VK_F4) : CheckState("3 auf 3", "F4 klappt auf") : Key(#VK_DOWN) : CheckState("3 auf 4", "Pfeil bewegt nur die Markierung") : CheckEvents(0, 0, 0, "noch kein Ereignis") : Key(#VK_RETURN) : CheckState("4 zu", "Eingabetaste übernimmt") : CheckEvents(1, AUI::#Event_Change, combo, "Eingabetaste")
Key(#VK_SPACE) : CheckState("4 auf 4", "Leertaste klappt auf") : Key(#VK_END) : CheckState("4 auf 19", "Ende") : CheckQuad(AUI::TestList(Inner(), 0), 20 * #Row - 224, "es scrollt mit") : Key(#VK_ESCAPE) : CheckState("4 zu", "Escape verwirft") : CheckEvents(0, 0, 0, "Escape")
Key(#VK_F4) : Key(#VK_HOME) : Key(#VK_NEXT) : CheckState("4 auf 7", "Bild ab") : Key(#VK_PRIOR) : CheckState("4 auf 0", "Bild auf") : Key(#VK_UP) : CheckState("4 auf 0", "oben ist Schluss") : Key(#VK_F4) : CheckState("0 zu", "F4 übernimmt auch") : CheckEvents(1, AUI::#Event_Change, combo, "F4")
Key(#VK_F4) : Key(#VK_RETURN) : CheckState("0 zu", "unverändert übernommen") : CheckEvents(0, 0, 0, "unverändert: kein Ereignis") : Key(#VK_F4) : Key(#VK_LEFT) : Key('5') : CheckState("0 auf 0", "andere Tasten tun nichts") : Key(#VK_ESCAPE)
SysKey(#VK_DOWN) : CheckState("0 auf 0", "Alt+Pfeil klappt auf") : Key(#VK_DOWN) : SysKey(#VK_UP) : CheckState("1 zu", "Alt+Pfeil klappt zu und übernimmt") : CheckEvents(1, AUI::#Event_Change, combo, "Alt+Pfeil")
Key(#VK_F4) : SysKey(#VK_MENU) : CheckState("1 auf 1", "Alt allein bleibt ohne Wirkung") : SysKey('X') : CheckState("1 zu", "Alt+X schließt")
Key(#VK_DOWN) : CheckState("2 zu", "zugeklappt wählt der Pfeil sofort") : CheckEvents(1, AUI::#Event_Change, combo, "zugeklappt") : Key(#VK_END) : CheckState("19 zu", "Ende") : Key(#VK_PRIOR) : CheckState("12 zu", "Bild auf geht sieben weiter") : Key(#VK_HOME) : CheckState("0 zu", "Pos1") : Pump() : Clicks = 0
Key(#VK_F4) : Key(#VK_DOWN) : Key(#VK_TAB) : CheckState("1 zu", "Tab übernimmt") : CheckQuad(AUI::TestFocus(view), b, "und geht weiter") : CheckEvents(1, AUI::#Event_Change, combo, "Tab") : AUI::ControlFocus(combo)
PostMessage_(window, #WM_KEYDOWN, #VK_F4, 1 << 30) : PostMessage_(window, #WM_KEYDOWN, #VK_SPACE, 1 << 30) : Pump() : CheckState("1 zu", "gehaltene Taste klappt nicht auf") : Key(#VK_RETURN) : CheckState("1 zu", "Eingabetaste klappt nicht auf") : CheckEvents(0, 0, 0, "und meldet nichts")
AUI::ListInsert(combo, 0, "Bad Aibling") : AUI::ListInsert(combo, 1, "Bad Tölz") : AUI::ListInsert(combo, 2, "Aachen") : AUI::ControlSetValue(combo, 2)
Char("b") : CheckState("0 zu", "Tippen wählt") : CheckEvents(1, AUI::#Event_Change, combo, "Tippen") : Char("ad") : Key(#VK_SPACE) : CheckState("0 zu", "mitten im Tippen klappt die Leertaste nicht auf") : Char("t") : CheckState("1 zu", "Tippen mit Leerzeichen") : Pump() : Clicks = 0
Key(#VK_F4) : Char("a") : CheckState("1 auf 2", "Tippen im aufgeklappten Zustand") : Key('B') : CheckState("1 auf 2", "zu 'ab' passt nichts") : Key(#VK_ESCAPE) : Key(#VK_F4) : Key('A') : CheckState("1 auf 2", "eine echte Buchstabentaste") : Key(#VK_ESCAPE) : For i = 1 To 3 : AUI::ListRemove(combo, 0) : Next : CheckEvents(0, 0, 0, "ohne Ereignis") : AUI::ControlSetValue(combo, 1)

; --- Maus ---

Tap(window, 100, 50) : PopupClick(100, 50) : CheckState("1 zu", "Klick auf die gewählte") : CheckEvents(0, 0, 0, "kein Ereignis") : Tap(window, 100, 50) : PopupClick(100, 2 + 5 * #Row + 5) : CheckState("5 zu", "Klick auf eine andere") : CheckEvents(1, AUI::#Event_Change, combo, "Klick auf eine andere")
Tap(window, 100, 50) : Tap(window, 100, 50) : CheckState("5 zu", "Klick auf die ComboBox klappt wieder zu") : Tap(window, 100, 50) : CheckState("5 auf 5", "und auf") : Tap(window, 500, 300) : CheckState("5 zu", "Klick daneben") : CheckEvents(0, 0, 0, "Klick daneben")
Tap(window, 100, 50) : Tap(window, 60, 210) : CheckState("5 zu", "Klick auf einen Button") : CheckEvents(1, AUI::#Event_Click, b, "der Klick zählt") : AUI::ControlFocus(combo)
Tap(window, 100, 50) : Tap(WindowID(0), 900, 600) : CheckState("5 zu", "Klick ins Fenster") : Tap(window, 100, 50) : Tap(WindowID(0), 0, 0, #WM_NCLBUTTONDOWN, 0) : CheckState("5 zu", "Klick auf den Fensterrahmen") : Tap(window, 100, 50) : Tap(window, 100, 50, #WM_RBUTTONDOWN, #WM_RBUTTONUP) : CheckState("5 zu", "rechte Maustaste") : AUI::ControlFocus(combo)
Tap(window, 100, 50) : PopupMouse(#WM_MOUSEMOVE, 100, 10) : CheckState("5 auf 0", "die Maus markiert") : Key(#VK_DOWN) : CheckState("5 auf 1", "danach die Tastatur") : PopupMouse(#WM_MOUSEMOVE, 100, 10) : CheckState("5 auf 1", "eine Maus, die still steht, markiert nicht") : PopupMouse(#WM_MOUSEMOVE, 101, 10) : CheckState("5 auf 0", "erst wenn sie sich bewegt")
Key(#VK_END) : CheckState("5 auf 19", "Scrollen mit der Tastatur unter der Maus") : PopupMouse(#WM_MOUSEMOVE, 101, 10) : CheckState("5 auf 19", "Scrollen bewegt die Maus nicht") : Key(#VK_ESCAPE)
Tap(window, 100, 50) : PopupMouse(#WM_LBUTTONDOWN, 100, 10) : PopupMouse(#WM_MOUSEMOVE, 100, 100) : CheckState("5 auf 3", "gedrückt ziehen") : PopupMouse(#WM_LBUTTONUP, 100, 500) : CheckState("5 auf 3", "außerhalb losgelassen: bleibt offen") : PopupMouse(#WM_LBUTTONDOWN, 193, 150) : PopupMouse(#WM_LBUTTONUP, 193, 150) : CheckState("5 auf 3", "Klick auf die Leiste blättert") : Check(Bool(AUI::TestList(Inner(), 0) > 0), "Leiste") : Key(#VK_ESCAPE)
Tap(window, 100, 50) : Wheels = 0 : Wheel(Popup(), -120, 100, 100) : Check(Bool(AUI::TestList(Inner(), 0) > 0), "Mausrad scrollt") : Wheel(Popup(), 120 * 99, 100, 100) : Wheel(Popup(), 120, 100, 100) : CheckQuad(AUI::TestList(Inner(), 0), 0, "zurück") : Wheel(window, -120, 500, 300) : CheckState("5 auf 5", "daneben bleibt es offen") : CheckQuad(Wheels, 0, "und nichts darunter bewegt sich") : i = AUI::TestList(Inner(), 0) : PostMessage_(window, #WM_MOUSEHWHEEL, 120 << 16, 0) : Pump() : CheckState("5 auf 5", "auch waagerecht") : CheckQuad(Wheels, 0, "auch waagerecht bekommt es niemand") : CheckQuad(AUI::TestList(Inner(), 0), i, "die Liste steht")
Menus = 0 : SendMessage_(Popup(), #WM_CONTEXTMENU, Popup(), 0) : CheckQuad(Menus, 0, "Rechtsklick darin geht niemanden etwas an") : Menus = 0 : Key(#VK_ESCAPE)
; Zugeklappt und mit Fokus wählt das Mausrad, ohne Fokus bekommt es das Fenster
Wheel(window, -120, 100, 50) : CheckState("6 zu", "Mausrad über der zugeklappten wählt den nächsten") : CheckEvents(1, AUI::#Event_Change, combo, "Mausrad über der zugeklappten") : CheckQuad(Wheels, 0, "das Fenster bekommt es nicht") : Wheel(window, 60, 100, 50) : CheckState("6 zu", "eine halbe Raste") : Wheel(window, 60, 100, 50) : CheckState("5 zu", "noch eine")
Wheel(window, 120 * 30, 100, 50) : CheckState("0 zu", "bis zum ersten") : Pump() : Clicks = 0 : Wheel(window, 120, 100, 50) : CheckState("0 zu", "weiter geht es nicht") : CheckEvents(0, 0, 0, "am ersten") : Wheel(window, -120 * 100, 100, 50) : CheckState("19 zu", "bis zum letzten") : AUI::ControlSetValue(combo, -1) : Wheel(window, -120, 100, 50) : CheckState("0 zu", "ohne Auswahl der erste") : AUI::ControlSetValue(combo, 5)
Wheels = 0 : AUI::ControlFocus(b) : Wheel(window, -120, 100, 50) : CheckState("5 zu", "ohne Fokus ändert das Mausrad nichts") : CheckQuad(Wheels, 1, "das Fenster bekommt es") : AUI::ControlFocus(combo) : Pump() : Clicks = 0

; --- Was sie sonst schließt ---

Key(#VK_F4) : AUI::ControlSetValue(combo, 7) : CheckState("7 zu", "ControlSetValue") : Key(#VK_F4) : AUI::ListAdd(combo, "neu") : CheckState("7 zu", "ListAdd") : Key(#VK_F4) : AUI::ListRemove(combo, 20) : CheckState("7 zu", "ListRemove") : Key(#VK_F4) : AUI::ControlFocus(b) : CheckState("7 zu", "Fokus geht weg") : AUI::ControlFocus(combo)
Key(#VK_F4) : AUI::ControlShow(combo, #False) : CheckState("7 zu", "versteckt") : AUI::ControlShow(combo, #True) : AUI::ControlFocus(combo) : Key(#VK_F4) : AUI::ControlEnable(combo, #False) : CheckState("7 zu", "gesperrt") : AUI::ControlEnable(combo, #True) : AUI::ControlFocus(combo)
Key(#VK_F4) : AUI::ControlResize(combo, 50, 40, 220, 30) : CheckState("7 zu", "verschoben") : Key(#VK_F4) : CheckText(PlaceOf(Popup()), "50,70,220,228", "danach so breit wie sie") : AUI::ViewResize(view, 0, 0, #Wide, #High) : CheckState("7 zu", "ViewResize") : AUI::ControlResize(combo, 50, 40, 200, 30)
instance = OpenLibrary(#PB_Any, "user32.dll") : Key(#VK_F4) : CallFunction(instance, "NotifyWinEvent", 3, window, 0, 0) : Pump() : CheckState("7 auf 7", "die View selbst kommt nach vorn") : CallFunction(instance, "NotifyWinEvent", 3, WindowID(0), 0, 0) : Pump() : CheckState("7 zu", "ein anderes Fenster kommt nach vorn")
Key(#VK_F4) : StringGadget(1, 10, #High + 10, 100, 20, "") : SetActiveGadget(1) : Pump() : CheckState("7 zu", "Fokus in einem Gadget") : FreeGadget(1) : AUI::ControlFocus(combo)
AUI::ThemeSet(AUI::#Theme_Dark) : Key(#VK_F4) : UpdateWindow_(Popup()) : Capture(Popup(), 200, 228) : CheckQuad(PeekL(*Image + (10 * 200 + 150) * 4) & $FFFFFF, $2B2B2B, "dunkles Design") : AUI::ThemeSet(AUI::#Theme_Light) : UpdateWindow_(Popup()) : Capture(Popup(), 200, 228) : CheckQuad(PeekL(*Image + (10 * 200 + 150) * 4) & $FFFFFF, #White, "umgeschaltet, solange es offen ist") : Key(#VK_ESCAPE)
AUI::ListClear(combo) : For i = 0 To 2 : AUI::ListAdd(combo, "Kurz " + i) : Next : Key(#VK_F4) : CheckText(PlaceOf(Popup()), "50,70,200,88", "drei Zeilen") : CheckState("-1 auf -1", "ohne Auswahl") : Key(#VK_RETURN) : CheckState("-1 zu", "nichts zu übernehmen") : Key(#VK_F4) : Key(#VK_DOWN) : Key(#VK_RETURN) : CheckState("0 zu", "der erste") : AUI::ControlSetValue(combo, -1) : Key(#VK_F4) : Key(#VK_NEXT) : CheckState("-1 auf 2", "Bild ab ohne Auswahl") : Key(#VK_ESCAPE) : Pump() : Clicks = 0
For i = 120 To 240 Step 40
  AUI::TestSetDpi(view, i) : Key(#VK_F4) : Dpi = i : CheckText(PlaceOf(Popup()), Str(Round(50 * i / 96.0 + 0.5, 0)) + "," + Str(Round(70 * i / 96.0 + 0.5, 0)) + "," + Str(Round(200 * i / 96.0 + 0.5, 0)) + "," + Str(Round(88 * i / 96.0 + 0.5, 0)), Str(i) + " DPI")
  PopupClick(60, Round((2 + 2 * #Row + 10) * i / 96.0, 0)) : CheckState("2 zu", Str(i) + " DPI: Klick") : AUI::ControlSetValue(combo, 0) : Key(#VK_F4) : AUI::TestSetDpi(view, i + 8) : CheckState("0 zu", Str(i) + " DPI: der Wechsel schließt")
Next
AUI::TestSetDpi(view, 96) : Pump() : Clicks = 0
; Im Scrollbereich
area = AUI::ScrollAreaCreate(view, 300, 40, 200, 100) : a = combo : combo = AUI::ComboCreate(area, 0, 50, 150, 30) : AUI::LabelCreate(area, 0, 300, 10, 10, "", 0) : AUI::ListAdd(combo, "A") : AUI::ListAdd(combo, "B") : AUI::ControlSetValue(area, 20) : Tap(window, 320, 80) : CheckText(PlaceOf(Popup()), "300,100,150,60", "im Scrollbereich")
AUI::ControlSetValue(area, 40) : CheckState("-1 zu", "Scrollen schließt") : AUI::ControlFocus(combo) : Key(#VK_F4) : AUI::ControlShow(area, #False) : CheckQuad(Popup(), 0, "mit dem Bereich versteckt") : AUI::ObjectFree(area) : combo = a : AUI::ControlFocus(combo)
; Zwei Views, je eine ComboBox
second = AUI::ViewCreate(WindowID(0), 0, #High, 300, 200) : c = AUI::ComboCreate(second, 0, 0, 100, 30) : AUI::ListAdd(c, "x") : Key(#VK_F4) : Tap(AUI::ViewWindow(second), 20, 10) : Check(Bool(Popup() And AUI::ListCount(c) = 1 And AUI::ControlGetValue(Inner()) = -1), "Klick auf eine zweite: nur eine ist offen")
Key(#VK_ESCAPE) : AUI::ControlFocus(c) : Key(#VK_F4) : AUI::ObjectFree(second) : CheckQuad(Popup(), 0, "mit der View verschwunden") : AUI::ControlFocus(combo)
Key(#VK_F4) : n = Inner() : popup = Popup() : AUI::ObjectFree(combo) : Check(Bool(Popup() = 0 And IsWindow_(popup) = 0), "aufgeklappt freigegeben") : CheckQuad(AUI::TestGet(n, 0), 0, "die Liste darin auch") : CheckQuad(AUI::TestPopup(view, 4), 0, "nichts bleibt übrig")

; --- ComboBox gegen das Modell ---

RandomSeed(#SEED) : ok = #True : combo = AUI::ComboCreate(view, 50, 40, 200, 30) : AUI::ControlFocus(combo)
For j = 1 To #ROUNDS
  AUI::ListClear(combo) : count = Random(20, 1) : For i = 1 To count : AUI::ListAdd(combo, "E" + i) : Next : value = -1 : open = 0 : mark = -1 : Pump() : Clicks = 0
  For i = 1 To 40
    k = Random(13) : a = value : n = 1 : detail$ = "" : If Random(1) : k = Random(5) : EndIf : c = mark : If open = 0 : c = value : EndIf
    Select k
      Case 0 : Press(#VK_DOWN) : c = Least(c + 1, count - 1)
      Case 1 : Press(#VK_UP) : c = Most(c - 1, 0)
      Case 2 : Press(#VK_NEXT) : c = Least(Most(c, 0) + 7, count - 1)
      Case 3 : Press(#VK_PRIOR) : c = Most(c - 7, 0)
      Case 4 : Press(#VK_END) : c = count - 1
      Case 5 : Press(#VK_F4) : If open = 0 : open = 1 : mark = value : Else : open = 0 : If mark >= 0 : value = mark : EndIf : EndIf : n = 0
      Case 6 : Press(#VK_RETURN) : If open : open = 0 : If mark >= 0 : value = mark : EndIf : EndIf : n = 0
      Case 7 : Press(#VK_ESCAPE) : open = 0 : n = 0
      Case 8, 9 : n = 0
        If open : c = AUI::TestList(Inner(), 0) : x = Least(count, 8) * #Row : y = Random(x - 1) : PopupClick(100, y + 2) : value = (c + y) / #Row : open = 0 : Else : Tap(window, 100, 50) : open = 1 : mark = value : EndIf
      Case 10 : Tap(window, 400, 300) : open = 0 : n = 0
      Case 11 : c = Random(count) - 1 : AUI::ControlSetValue(combo, c) : value = c : a = c : open = 0 : n = 0
      Case 12 : AUI::ListAdd(combo, "neu") : count + 1 : open = 0 : n = 0
      Case 13 : n = 0 : If open : c = AUI::TestList(Inner(), 0) : y = Random(Least(count, 8) * #Row - 1) : PopupMouse(#WM_MOUSEMOVE, 50 + i, y + 2) : mark = (c + y) / #Row : EndIf
    EndSelect
    If n : If open : mark = c : Else : value = c : EndIf : EndIf
    Pump(1) : text$ = Str(value) + " zu" : If open : text$ = Str(value) + " auf " + Str(mark) : EndIf
    If State() <> text$ : detail$ = State() + " statt " + text$ : EndIf
    If Clicks <> Bool(value <> a) Or (Clicks And (ClickHandle <> combo Or ClickType <> AUI::#Event_Change)) : detail$ + ", " + Str(Clicks) + " Ereignisse" : EndIf : Clicks = 0
    If open : c = AUI::TestList(Inner(), 0) : If k <> 13 And mark >= 0 And (mark * #Row < c Or (mark + 1) * #Row > c + 224) : detail$ + ", Markierung nicht zu sehen" : EndIf : EndIf
    If detail$ : detail$ = ": Runde " + Str(j) + ", Schritt " + Str(i) + ", Art " + Str(k) + ", " + detail$ : ok = #False : Break 2 : EndIf
  Next
Next
Check(ok, Str(#ROUNDS * 40) + " zufällige Eingaben gleich Modell", detail$) : Pump() : Clicks = 0

; --- Menü: Aufbau und Fehler ---

menu = AUI::MenuCreate(view) : Check(menu, "MenuCreate") : CheckQuad(AUI::MenuCreate(b), 0, "Button statt View") : CheckError(AUI::#ErrorCode_WrongType, "Button statt View") : CheckQuad(AUI::MenuCreate(menu), 0, "Menü statt View") : CheckError(AUI::#ErrorCode_WrongType, "Menü statt View")
CheckQuad(AUI::MenuAdd(view, "x"), 0, "MenuAdd an eine View") : CheckError(AUI::#ErrorCode_WrongType, "MenuAdd an eine View") : CheckQuad(AUI::MenuAdd(b, "x"), 0, "MenuAdd an einen Button") : CheckError(AUI::#ErrorCode_WrongType, "MenuAdd an einen Button") : CheckQuad(AUI::MenuShow(4711, 0), 0, "MenuShow, falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "MenuShow, falsches Handle")
CheckQuad(AUI::ViewWindow(menu), 0, "ViewWindow mit einem Menü") : CheckError(AUI::#ErrorCode_WrongType, "ViewWindow mit einem Menü") : CheckQuad(AUI::ViewResize(menu, 0, 0, 9, 9), 0, "ViewResize mit einem Menü") : CheckError(AUI::#ErrorCode_WrongType, "ViewResize mit einem Menü") : CheckQuad(AUI::ButtonCreate(menu, 0, 0, 9, 9, ""), 0, "Button in einem Menü") : CheckError(AUI::#ErrorCode_WrongType, "Button in einem Menü")
CheckQuad(AUI::MenuShow(menu, b), 1, "leeres Menü") : CheckQuad(Popup(), 0, "erscheint nicht") : H(4) = AUI::MenuAdd(menu, "") : AUI::MenuShow(menu, b) : CheckQuad(Popup(), 0, "nur eine Trennlinie auch nicht") : AUI::ObjectFree(H(4))
H(1) = AUI::MenuAdd(menu, "Öffnen" + Chr(9) + "Strg+O") : H(2) = AUI::MenuAdd(menu, "Speichern") : H(3) = AUI::MenuAdd(menu, "") : H(4) = AUI::MenuAdd(menu, "Drucken") : H(5) = AUI::MenuAdd(menu, "Beenden") : Check(Bool(H(1) And H(2) And H(3) And H(4) And H(5)), "MenuAdd")
CheckQuad(AUI::MenuShow(menu, H(1)), 0, "an einem Menüeintrag") : CheckError(AUI::#ErrorCode_WrongType, "an einem Menüeintrag") : CheckQuad(AUI::MenuShow(menu, 4711), 0, "an einem falschen Control") : CheckError(AUI::#ErrorCode_InvalidHandle, "an einem falschen Control")
CheckText(AUI::ControlGetText(H(1)), "Öffnen" + Chr(9) + "Strg+O", "ControlGetText") : CheckQuad(AUI::ControlSetText(H(3), "x"), 0, "eine Trennlinie hat keinen Text") : CheckError(AUI::#ErrorCode_WrongType, "eine Trennlinie hat keinen Text") : CheckQuad(AUI::ControlFocus(H(1)), 0, "ControlFocus") : CheckError(AUI::#ErrorCode_NotFocusable, "ControlFocus") : CheckQuad(AUI::ControlSetTooltip(H(3), "x"), 0, "eine Trennlinie nimmt keinen Tooltip") : CheckError(AUI::#ErrorCode_WrongType, "eine Trennlinie nimmt keinen Tooltip")
before = AUI::TestCounter(0) : thread = CreateThread(@ForeignThread(), menu) : WaitThread(thread, 10000) : Check(Bool(ThreadResult = 0 And AUI::TestCounter(0) = before), "fremder Thread wird abgewiesen") : Pump() : Clicks = 0

; --- Menü: Bedienung ---

AUI::ControlFocus(b) : CheckQuad(AUI::MenuShow(menu, b), 1, "MenuShow") : text$ = PlaceOf(Popup()) : Check(Bool(StringField(text$, 1, ",") = "50" And StringField(text$, 2, ",") = "230" And StringField(text$, 4, ",") = Str(8 + 4 * #Row + 9)), "unter dem Button", ": " + text$) : CheckQuad(AUI::TestPopup(0, 1), 0, "nichts ist markiert")
Key(#VK_DOWN) : CheckQuad(AUI::TestPopup(0, 1), H(1), "Pfeil runter") : Key(#VK_UP) : CheckQuad(AUI::TestPopup(0, 1), H(5), "von oben nach unten") : Key(#VK_UP) : Key(#VK_UP) : CheckQuad(AUI::TestPopup(0, 1), H(2), "über die Trennlinie") : Key(#VK_END) : CheckQuad(AUI::TestPopup(0, 1), H(5), "Ende") : Key(#VK_HOME) : CheckQuad(AUI::TestPopup(0, 1), H(1), "Pos1")
Key(#VK_TAB) : Key(#VK_LEFT) : CheckQuad(AUI::TestPopup(0, 1), H(1), "andere Tasten tun nichts") : CheckQuad(AUI::TestFocus(view), b, "der Fokus bleibt") : Key(#VK_RETURN) : CheckQuad(Popup(), 0, "Eingabetaste schließt") : CheckEvents(1, AUI::#Event_Click, H(1), "Eingabetaste wählt")
AUI::MenuShow(menu, b) : Key(#VK_RETURN) : Check(Popup(), "ohne Markierung tut die Eingabetaste nichts") : Key(#VK_UP) : Key(#VK_SPACE) : CheckQuad(Popup(), 0, "Leertaste") : CheckEvents(1, AUI::#Event_Click, H(5), "Leertaste") : AUI::MenuShow(menu, b) : Menus = 0 : MenuKey() : Check(Popup(), "Menütaste vorher gedrückt: bleibt offen") : Key(#VK_APPS) : Check(Popup(), "Menütaste gedrückt") : MenuKey() : CheckQuad(Popup(), 0, "Menütaste schließt beim Loslassen") : CheckQuad(Menus, 0, "und öffnet kein Kontextmenü") : CheckEvents(0, 0, 0, "Menütaste")
AUI::MenuShow(menu, b) : Key('D') : CheckQuad(Popup(), 0, "nur einer beginnt so") : CheckEvents(1, AUI::#Event_Click, H(4), "der Anfangsbuchstabe wählt ihn") : AUI::MenuShow(menu, b) : Key(#VK_END) : Char("x") : CheckQuad(AUI::TestPopup(0, 1), H(5), "keiner beginnt so") : Char("ö") : CheckEvents(1, AUI::#Event_Click, H(1), "Umlaut") : AUI::MenuShow(menu, b) : AUI::ControlSetText(H(5), "drehen") : Char("D") : Char("D") : CheckQuad(AUI::TestPopup(0, 1), H(5), "zweimal derselbe") : Char("d") : CheckQuad(AUI::TestPopup(0, 1), H(4), "von vorn") : AUI::ControlSetText(H(5), "Beenden")
PopupMouse(#WM_MOUSEMOVE, 60, 4 + #Row + 5) : CheckQuad(AUI::TestPopup(0, 1), H(2), "Maus") : Key(#VK_DOWN) : PopupMouse(#WM_MOUSEMOVE, 60, 4 + #Row + 5) : CheckQuad(AUI::TestPopup(0, 1), H(4), "sie steht still") : PopupMouse(#WM_MOUSEMOVE, 60, 4 + 2 * #Row + 4) : CheckQuad(AUI::TestPopup(0, 1), 0, "auf der Trennlinie") : PopupClick(60, 4 + 2 * #Row + 4) : Check(Popup(), "ein Klick darauf schließt nicht")
PopupMouse(#WM_LBUTTONDOWN, 60, 10) : PopupMouse(#WM_MOUSEMOVE, 60, 50) : PopupMouse(#WM_LBUTTONUP, 60, 50) : CheckQuad(Popup(), 0, "auf einem anderen losgelassen") : CheckEvents(1, AUI::#Event_Click, H(2), "auf einem anderen losgelassen") : AUI::MenuShow(menu, b) : PopupClick(60, 50) : CheckQuad(Popup(), 0, "Klick wählt") : CheckEvents(1, AUI::#Event_Click, H(2), "Klick wählt")
AUI::ControlEnable(H(2), #False) : AUI::ControlShow(H(4), #False) : AUI::MenuShow(menu, b) : CheckText(StringField(PlaceOf(Popup()), 4, ","), Str(8 + 3 * #Row + 9), "ein versteckter braucht keinen Platz") : Key(#VK_DOWN) : Key(#VK_DOWN) : CheckQuad(AUI::TestPopup(0, 1), H(5), "gesperrte und versteckte überspringen") : PopupClick(60, 50) : Check(Popup(), "Klick auf einen gesperrten") : CheckEvents(0, 0, 0, "Klick auf einen gesperrten")
AUI::ControlEnable(H(1), #False) : AUI::ControlEnable(H(5), #False) : CheckQuad(AUI::TestPopup(0, 1), 0, "gesperrt, solange er markiert ist") : Key(#VK_DOWN) : Key(#VK_END) : CheckQuad(AUI::TestPopup(0, 1), 0, "alle gesperrt") : Char("ö") : Key(#VK_ESCAPE) : CheckQuad(Popup(), 0, "Escape") : For i = 1 To 5 : AUI::ControlShow(H(i), #True) : If i <> 3 : AUI::ControlEnable(H(i), #True) : EndIf : Next
; Klicks daneben
AUI::MenuShow(menu, b) : Tap(window, 60, 210) : CheckQuad(Popup(), 0, "Klick auf den Button schließt") : CheckEvents(0, 0, 0, "und löst ihn nicht aus") : AtMouse()
Tap(window, 60, 210) : CheckQuad(Popup(), 0, "Klick auf den Button schließt auch dann") : CheckEvents(1, AUI::#Event_Click, b, "und löst ihn hier aus") : AUI::MenuShow(menu, b) : Menus = 0 : ShiftF10() : CheckQuad(Popup(), 0, "Umschalt+F10 schließt") : CheckQuad(Menus, 0, "und öffnet kein Kontextmenü") : ShiftF10() : CheckQuad(Menus, 1, "sonst schon") : AUI::MenuShow(menu, b) : SysKey(#VK_DOWN) : CheckQuad(Popup(), 0, "Alt+Pfeil schließt") : Pump() : Clicks = 0 : Send(#WM_CANCELMODE, 0, 0)
; Häkchen und Bild
CheckQuad(AUI::ControlSetValue(H(1), 1), 1, "Häkchen") : AUI::MenuShow(menu, b) : popup = Popup() : UpdateWindow_(popup) : GetClientRect_(popup, @box) : n = box\right : Capture(popup, n, 100) : c = 0 : For y = 6 To 28 : For x = 6 To 34 : c + Bool(PeekL(*Image + (y * n + x) * 4) & $FFFFFF <> #White) : Next : Next : Check(Bool(c > 10), "Häkchen ist zu sehen", ": " + Str(c)) : c = 0 : For y = 34 To 56 : For x = 6 To 34 : c + Bool(PeekL(*Image + (y * n + x) * 4) & $FFFFFF <> #White) : Next : Next : CheckQuad(c, 0, "beim nächsten nicht")
Key(#VK_HOME) : Key(#VK_RETURN) : CheckQuad(AUI::ControlGetValue(H(1)), 1, "Wählen ändert es nicht") : Pump() : Clicks = 0 : AUI::ControlSetValue(H(1), 0)
; Größe: Text, Kürzel, Grenzen
AUI::MenuShow(menu, b) : x = Val(StringField(PlaceOf(Popup()), 3, ",")) : AUI::ControlSetText(H(1), "Öffnen") : AUI::MenuShow(menu, b) : y = Val(StringField(PlaceOf(Popup()), 3, ",")) : Check(Bool(x > y And y >= 128), "Tastenkürzel braucht Platz", ": " + Str(x) + " und " + Str(y)) : AUI::ControlSetText(H(2), LSet("", 300, "M")) : AUI::MenuShow(menu, b) : CheckText(StringField(PlaceOf(Popup()), 3, ","), "608", "breitestes Menü") : UpdateWindow_(Popup())
AUI::ControlSetText(H(1), Chr(9)) : AUI::ControlSetText(H(2), Chr(9) + "nur Kürzel") : AUI::MenuShow(menu, b) : UpdateWindow_(Popup()) : CheckText(AUI::ControlGetText(H(2)), Chr(9) + "nur Kürzel", "nur ein Kürzel") : Key(#VK_ESCAPE) : AUI::ControlSetText(H(1), "Öffnen") : AUI::ControlSetText(H(2), "Speichern")
; Eingriffe des Programms
AUI::MenuShow(menu, b) : Key(#VK_DOWN) : AUI::ObjectFree(H(1)) : CheckQuad(AUI::TestPopup(0, 1), 0, "markierter Eintrag freigegeben") : Key(#VK_DOWN) : CheckQuad(AUI::TestPopup(0, 1), H(2), "es geht weiter") : H(1) = AUI::MenuAdd(menu, "spät") : Key(#VK_UP) : UpdateWindow_(Popup()) : AUI::MenuShow(menu, b) : Check(Popup(), "noch einmal geöffnet") : AUI::ControlShow(b, #False) : CheckQuad(Popup(), 0, "sein Button verschwindet") : AUI::ControlShow(b, #True)
AUI::MenuShow(menu, b) : AUI::TestSetDpi(view, 192) : CheckQuad(Popup(), 0, "DPI-Wechsel") : AUI::MenuShow(menu, b) : CheckText(StringField(PlaceOf(Popup()), 4, ","), Str(2 * (8 + 4 * #Row + 9)), "192 DPI") : AUI::TestSetDpi(view, 96) : AUI::MenuShow(menu, b) : CheckText(StringField(PlaceOf(Popup()), 4, ","), Str(8 + 4 * #Row + 9), "wieder 96 DPI")
AUI::ControlFocus(combo) : Tap(window, 100, 50) : Check(Bool(Inner() And AUI::ListCount(combo)), "Klick auf eine ComboBox daneben") : CheckText(StringField(PlaceOf(Popup()), 1, ","), "50", "sie klappt auf") : AUI::MenuShow(menu, b) : CheckState(Str(AUI::ControlGetValue(combo)) + " auf 0", "ein Menü schließt sie") : Key(#VK_ESCAPE) : CheckQuad(Popup(), 0, "danach ist alles zu") : Pump() : Clicks = 0
menu2 = AUI::MenuCreate(view) : AUI::MenuAdd(menu2, "x") : AUI::MenuShow(menu2, b) : AUI::MenuShow(menu, b) : Key(#VK_HOME) : CheckQuad(AUI::TestPopup(0, 1), H(2), "ein zweites Menü ersetzt das erste") : AUI::ObjectFree(menu) : Check(Bool(Popup() = 0 And AUI::ControlGetText(H(2)) = ""), "offenes Menü freigegeben") : CheckQuad(AUI::MenuShow(menu, b), 0, "danach ungültig") : CheckError(AUI::#ErrorCode_InvalidHandle, "danach ungültig") : AUI::ObjectFree(menu2)

; --- Menü gegen das Modell: Pfeile über gesperrte, versteckte und Trennlinien ---

ok = #True
For j = 1 To #ROUNDS
  menu = AUI::MenuCreate(view) : count = Random(12, 1) : n = 0
  For i = 1 To count
    S(i) = Random(4) : If S(i) = 0 : H(i) = AUI::MenuAdd(menu, "") : Else : H(i) = AUI::MenuAdd(menu, "Eintrag " + i) : EndIf
    If S(i) = 1 : AUI::ControlEnable(H(i), 0) : ElseIf S(i) = 2 : AUI::ControlShow(H(i), 0) : EndIf : If S(i) > 2 : n + 1 : EndIf
  Next
  AUI::MenuShow(menu, b) : mark = 0 : open = 0 : For i = 1 To count : If S(i) = 1 Or S(i) > 2 : open = 1 : EndIf : Next
  If Bool(Popup()) <> open : ok = #False : detail$ = ": sichtbar" : EndIf
  If open
    For i = 1 To 12
      k = Random(3) : Press(PeekI(?Keys + k * 8))
      If n
        If k = 2 : mark = 0 : ElseIf k = 3 : mark = count + 1 : EndIf
        If k = 1 And mark = 0 : mark = count + 1 : EndIf
        Repeat : If k = 0 Or k = 2 : mark + 1 : Else : mark - 1 : EndIf : If mark > count : mark = 1 : ElseIf mark < 1 : mark = count : EndIf : Until S(mark) > 2
        If AUI::TestPopup(0, 1) <> H(mark) : ok = #False : detail$ = ": Runde " + Str(j) + ", Schritt " + Str(i) : EndIf
      ElseIf AUI::TestPopup(0, 1) : ok = #False : detail$ = ": nichts zu wählen" : EndIf
    Next
    If n : Press(#VK_RETURN) : If Clicks <> 1 Or ClickHandle <> H(mark) : ok = #False : detail$ = ": Ereignis in Runde " + Str(j) : EndIf : Clicks = 0 : EndIf
  EndIf
  AUI::ObjectFree(menu) : If ok = #False : Break : EndIf
Next
Check(ok, "zufällige Menüs gleich Modell", detail$) : Pump() : Clicks = 0

; --- Tooltip ---

a = AUI::ButtonCreate(view, 300, 100, 100, 30, "A") : c = AUI::LabelCreate(view, 300, 140, 100, 30, "Label", 0) : before = AUI::TestCounter(0)
CheckQuad(AUI::ControlSetTooltip(a, "Hinweis"), 1, "ControlSetTooltip") : CheckQuad(AUI::ControlSetTooltip(4711, "x"), 0, "falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "falsches Handle") : CheckQuad(AUI::ControlSetTooltip(view, "x"), 0, "View") : CheckError(AUI::#ErrorCode_WrongType, "View")
AUI::ControlSetTooltip(a, "") : CheckQuad(AUI::TestCounter(0), before, "leerer Text entfernt ihn") : Rest(310, 110) : CheckQuad(Tip(), 0, "kein Tooltip") : AUI::ControlSetTooltip(a, "Hinweis") : Send(#WM_MOUSELEAVE, 0, 0)
Mouse(view, #WM_MOUSEMOVE, 310, 110) : CheckQuad(AUI::TestPopup(view, 5), 1, "die Maus muss erst ruhen") : CheckQuad(Tip(), 0, "noch nicht zu sehen") : start = ElapsedMilliseconds() : While Tip() = 0 And ElapsedMilliseconds() - start < 5000 : Pump(1) : Delay(5) : Wend : start = ElapsedMilliseconds() - start : Check(Bool(Tip() And start >= GetDoubleClickTime_() - 30 And start < GetDoubleClickTime_() + 300), "er kommt von selbst", ": " + Str(start) + " ms")
text$ = PlaceOf(Tip()) : Check(Bool(StringField(text$, 1, ",") = "310" And StringField(text$, 2, ",") = "130" And Val(StringField(text$, 3, ",")) > 40 And Val(StringField(text$, 3, ",")) < 90 And Val(StringField(text$, 4, ",")) >= 24 And Val(StringField(text$, 4, ",")) <= 30), "Lage und Größe", ": " + text$)
UpdateWindow_(Tip()) : x = Val(StringField(text$, 3, ",")) : Capture(Tip(), x, 20) : n = 0 : For i = 0 To x * 20 - 1 : n + Bool(PeekL(*Image + i * 4) & $FF < $60) : Next : Check(Bool(n > 20), "Text im Tooltip", ": " + Str(n)) : CheckQuad(PeekL(*Image + 10 * 4) & $FFFFFF, #Line, "Rahmen") : CheckQuad(SendMessage_(Tip(), #WM_NCHITTEST, 0, 0), #HTTRANSPARENT, "die Maus geht hindurch") : CheckQuad(Popup(), 0, "er zählt nicht als aufgeklappt")
Mouse(view, #WM_MOUSEMOVE, 320, 112) : Check(Tip(), "er bleibt, solange die Maus auf dem Control ist") : CheckText(PlaceOf(Tip()), text$, "an seiner Stelle") : Mouse(view, #WM_MOUSEMOVE, 310, 150) : CheckQuad(Tip(), 0, "auf dem nächsten ist er weg") : CheckQuad(AUI::TestPopup(view, 5), 0, "dort wartet nichts")
Rest(310, 110) : Check(Tip(), "wieder da") : Send(#WM_MOUSELEAVE, 0, 0) : CheckQuad(Tip(), 0, "Maus verlässt die View") : Rest(310, 110) : Click(310, 110) : CheckQuad(Tip(), 0, "Klick") : CheckEvents(1, AUI::#Event_Click, a, "Klick") : Rest(312, 110) : CheckQuad(Tip(), 0, "bis die Maus das Control verlässt") : Rest(310, 80) : Rest(310, 110) : Check(Tip(), "danach wieder")
Send(#WM_KEYDOWN, #VK_LEFT) : CheckQuad(Tip(), 0, "Taste") : Rest(310, 80) : Rest(310, 110) : SendMessage_(window, #WM_MOUSEWHEEL, 0, 0) : CheckQuad(Tip(), 0, "Mausrad") : Rest(310, 80) : Rest(310, 110) : Tap(window, 100, 50) : CheckQuad(Tip(), 0, "Aufklappen") : Rest(310, 80) : Rest(310, 110) : CheckQuad(Tip(), 0, "solange etwas aufgeklappt ist, kommt keiner") : Key(#VK_ESCAPE)
Mouse(view, #WM_MOUSEMOVE, 310, 80) : Mouse(view, #WM_MOUSEMOVE, 310, 110) : Mouse(view, #WM_LBUTTONDOWN, 310, 110) : Mouse(view, #WM_LBUTTONUP, 310, 110) : Send(#WM_TIMER, 1, 0) : CheckQuad(Tip(), 0, "ein Klick während des Wartens") : Pump() : Clicks = 0
AUI::ControlEnable(a, #False) : Rest(310, 80) : Rest(310, 110) : Check(Tip(), "gesperrtes Control") : AUI::ControlEnable(a, #True) : AUI::ControlSetTooltip(c, "am Label") : Rest(310, 150) : Check(Tip(), "Label mit Tooltip") : AUI::ControlSetTooltip(c, "") : CheckQuad(Tip(), 0, "entfernt, solange er zu sehen ist") : AUI::ControlResize(c, 300, 100, 100, 30) : Rest(310, 80) : Rest(310, 110) : Check(Tip(), "durch ein Label hindurch") : AUI::ControlResize(c, 300, 140, 100, 30)
AUI::ControlSetTooltip(a, "Dieser Hinweis ist so lang, dass er nicht in eine Zeile passt und deshalb umbrechen muss, sogar zweimal.") : CheckQuad(Tip(), 0, "neuer Text schließt den alten") : Rest(310, 80) : Rest(310, 110) : text$ = PlaceOf(Tip()) : Check(Bool(Val(StringField(text$, 3, ",")) > 250 And Val(StringField(text$, 3, ",")) <= 340 And Val(StringField(text$, 4, ",")) >= 40), "langer Text bricht um", ": " + text$)
AUI::ControlSetTooltip(a, "eins" + Chr(10) + "zwei" + Chr(10) + "drei") : Rest(310, 80) : Rest(310, 110) : text$ = PlaceOf(Tip()) : Check(Bool(Val(StringField(text$, 3, ",")) < 90 And Val(StringField(text$, 4, ",")) >= 50), "drei Zeilen", ": " + text$)
AUI::ControlShow(a, #False) : CheckQuad(Tip(), 0, "Control versteckt") : AUI::ControlShow(a, #True) : Rest(310, 80) : Rest(310, 110) : AUI::ControlResize(a, 300, 300, 100, 30) : Mouse(view, #WM_MOUSEMOVE, 310, 111) : CheckQuad(Tip(), 0, "Control verschoben") : AUI::ControlResize(a, 300, 100, 100, 30)
ResizeWindow(0, 40, work\bottom - 120, #PB_Ignore, #PB_Ignore) : Pump() : Rest(310, 80) : Rest(310, 115) : text$ = PlaceOf(Tip()) : Check(Bool(Val(StringField(text$, 2, ",")) + Val(StringField(text$, 4, ",")) = 111), "am unteren Rand darüber", ": " + text$) : ResizeWindow(0, 40, 40, #PB_Ignore, #PB_Ignore) : Pump()
AUI::TestSetDpi(view, 192) : CheckQuad(Tip(), 0, "DPI-Wechsel schließt") : Rest(620, 160) : Rest(620, 220) : text$ = PlaceOf(Tip()) : Check(Bool(StringField(text$, 2, ",") = "260" And Val(StringField(text$, 4, ",")) >= 100), "192 DPI", ": " + text$) : AUI::TestSetDpi(view, 96)
Rest(310, 80) : Rest(310, 110) : AUI::ObjectFree(a) : CheckQuad(Tip(), 0, "Control freigegeben") : Pump()
area = AUI::ScrollAreaCreate(view, 300, 100, 200, 100) : a = AUI::ButtonCreate(area, 0, 0, 100, 30, "A") : AUI::ControlSetTooltip(a, "x") : AUI::LabelCreate(area, 0, 300, 10, 10, "", 0) : AUI::ControlSetTooltip(area, "x") : CheckError(AUI::#ErrorCode_WrongType, "Scrollbereich") : Rest(310, 110) : Check(Tip(), "im Scrollbereich") : AUI::ControlSetValue(area, 50) : CheckQuad(Tip(), 0, "weggescrollt")
AUI::ControlSetValue(area, 0) : Rest(310, 80) : Rest(310, 110) : Check(Tip(), "wieder da") : AUI::ControlShow(area, #False) : CheckQuad(Tip(), 0, "mit dem Bereich versteckt") : AUI::ControlShow(area, #True) : Rest(493, 110) : CheckQuad(Tip(), 0, "über der Leiste") : AUI::ObjectFree(area) : AUI::ObjectFree(c)
a = AUI::ListCreate(view, 300, 100, 100, 100) : AUI::ControlSetTooltip(a, "Liste") : AUI::ControlSetTooltip(combo, "Combo") : Rest(310, 110) : Check(Tip(), "an einer Liste") : Rest(100, 50) : Check(Tip(), "und an einer ComboBox") : AUI::ObjectFree(a) : AUI::ControlSetTooltip(combo, "")

; Das Fenster selbst, der Timer, zwei Nachbarn
a = AUI::ButtonCreate(view, 300, 100, 100, 30, "A") : c = AUI::ButtonCreate(view, 400, 100, 100, 30, "C") : AUI::ControlSetTooltip(a, "am A") : AUI::ControlSetTooltip(c, "am C") : Mouse(view, #WM_MOUSEMOVE, 310, 110) : Mouse(view, #WM_MOUSEMOVE, 310, 90) : CheckQuad(KillTimer_(window, 1), 0, "kein Timer, wenn die Maus geht")
Rest(310, 110) : popup = Tip() : CheckQuad(KillTimer_(window, 1), 0, "kein Timer, solange er zu sehen ist") : Mouse(view, #WM_MOUSEMOVE, 311, 110) : CheckQuad(KillTimer_(window, 1), 0, "auch nicht nach einer Bewegung") : AUI::ControlSetTooltip(c, "anders") : Check(Bool(Tip() = popup And IsWindowVisible_(popup)), "ein anderer Text stört ihn nicht")
Mouse(view, #WM_MOUSEMOVE, 410, 110) : CheckQuad(IsWindowVisible_(popup), 0, "beim Nachbarn verschwindet das Fenster") : CheckQuad(AUI::TestPopup(view, 5), 1, "dort beginnt das Warten neu") : Send(#WM_TIMER, 1, 0) : CheckQuad(Tip(), popup, "dasselbe Fenster zeigt den nächsten") : Send(#WM_KEYDOWN, #VK_LEFT) : CheckQuad(IsWindowVisible_(popup), 0, "Taste versteckt das Fenster") : CheckQuad(AUI::TestPopup(view, 5), 0, "danach kommt keiner")
Rest(310, 110) : GetClientRect_(Tip(), @box) : UpdateWindow_(Tip()) : Capture(Tip(), box\right, box\bottom) : n = 0 : For y = 1 To box\bottom - 2 : For x = 1 To box\right - 2 : If PeekL(*Image + (y * box\right + x) * 4) & $FF < $80 : If n = 0 : k = y : EndIf : n = y : EndIf : Next : Next : Check(Bool(k >= 7 And box\bottom - n >= 6 And Abs(k - (box\bottom - 1 - n)) <= 5), "Text in der Mitte der Höhe", ": " + Str(k) + " bis " + Str(n) + " von " + Str(box\bottom)) : AUI::ObjectFree(a) : AUI::ObjectFree(c) : Pump() : Clicks = 0

; Ein eigenes Control mit einem Tooltip je Stelle, gesetzt in #Custom_MouseMove. Die Bilder zum Vergleich kommen von einem Button
before = AUI::TestCounter(0) : c = AUI::ButtonCreate(view, 300, 100, 100, 30, "") : AUI::ControlSetTooltip(c, "links") : Rest(310, 80) : Rest(310, 110) : S(1) = TipSum() : AUI::ControlSetTooltip(c, "rechts daneben") : Rest(310, 80) : Rest(310, 110) : S(2) = TipSum() : AUI::ObjectFree(c) : Check(Bool(S(1) And S(2) And S(1) <> S(2)), "je Stelle: Bilder zum Vergleich")
For i = AUI::#Role_General To AUI::#Role_List
  text$ = "je Stelle, Rolle " + Str(i) + ": " : Rest(310, 80) : Part = 0 : PartSets = 0 : a = AUI::CustomCreate(view, 300, 100, 100, 30, "Stellen", i, @Parts(), 0)
  If i = AUI::#Role_Progress Or i = AUI::#Role_Image Or i = AUI::#Role_Text ; nur Anzeige, die Maus geht hindurch
    Rest(310, 110) : Rest(370, 110) : CheckQuad(PartSets, 0, text$ + "keine Maus") : CheckQuad(Tip(), 0, text$ + "kein Tooltip") : AUI::ObjectFree(a) : Continue
  EndIf
  Mouse(view, #WM_MOUSEMOVE, 310, 110) : CheckQuad(Tip(), 0, text$ + "erst ruht die Maus") : CheckQuad(AUI::TestPopup(view, 5), 1, text$ + "die erste Bewegung startet das Warten") : Send(#WM_TIMER, 1, 0) : CheckQuad(TipSum(), S(1), text$ + "linker Text")
  detail$ = PlaceOf(Tip()) : Mouse(view, #WM_MOUSEMOVE, 330, 112) : CheckText(PlaceOf(Tip()), detail$, text$ + "bleibt in derselben Stelle") : CheckQuad(PartSets, 1, text$ + "nur einmal gesetzt")
  Mouse(view, #WM_MOUSEMOVE, 370, 110) : CheckQuad(Tip(), 0, text$ + "der Wechsel schließt den alten sofort") : CheckQuad(AUI::TestPopup(view, 5), 1, text$ + "dieselbe Bewegung startet das Warten neu") : Send(#WM_TIMER, 1, 0) : CheckQuad(TipSum(), S(2), text$ + "rechter Text") : CheckText(StringField(PlaceOf(Tip()), 1, ","), "370", text$ + "an der neuen Stelle")
  Mouse(view, #WM_MOUSEMOVE, 350, 110) : CheckQuad(Tip(), 0, text$ + "dazwischen keiner") : CheckQuad(AUI::TestPopup(view, 5), 0, text$ + "dort wartet nichts") : Rest(320, 110) : CheckQuad(TipSum(), S(1), text$ + "zurück")
  Click(320, 110) : CheckQuad(Tip(), 0, text$ + "Klick schließt") : Rest(322, 110) : CheckQuad(Tip(), 0, text$ + "in dieser Stelle bleibt er weg") : Rest(370, 110) : CheckQuad(TipSum(), S(2), text$ + "die nächste zeigt ihren")
  Rest(370, 80) : CheckQuad(Tip(), 0, text$ + "Maus verlässt das Control") : Rest(370, 110) : CheckQuad(TipSum(), S(2), text$ + "und kommt an dieselbe Stelle zurück") : AUI::ObjectFree(a) : CheckQuad(Tip(), 0, text$ + "freigegeben") : Pump() : Clicks = 0
Next
; Einmal mit dem echten Timer, und wer den Text bei jeder Bewegung setzt, schließt ihn jedes Mal
Rest(310, 80) : Part = 0 : a = AUI::CustomCreate(view, 300, 100, 100, 30, "Stellen", AUI::#Role_General, @Parts(), 0) : Rest(310, 110) : Mouse(view, #WM_MOUSEMOVE, 370, 110) : start = ElapsedMilliseconds() : While Tip() = 0 And ElapsedMilliseconds() - start < 5000 : Pump(1) : Delay(5) : Wend : start = ElapsedMilliseconds() - start
Check(Bool(start >= GetDoubleClickTime_() - 30 And start < GetDoubleClickTime_() + 300), "je Stelle: er kommt von selbst", ": " + Str(start) + " ms") : CheckQuad(TipSum(), S(2), "je Stelle: von selbst der richtige") : AUI::ControlSetTooltip(a, "rechts daneben") : CheckQuad(Tip(), 0, "je Stelle: auch derselbe Text schließt")
; Nur in #Custom_MouseMove beginnt das Warten sofort. Sonst käme nach einem Klick, der den Text ändert, gleich wieder einer
CheckQuad(AUI::TestPopup(view, 5), 0, "je Stelle: außerhalb der Prozedur wartet er auf die nächste Bewegung") : Rest(371, 110) : CheckQuad(TipSum(), S(2), "je Stelle: danach kommt er")
AUI::ObjectFree(a) : Pump() : Clicks = 0 : CheckQuad(AUI::TestCounter(0), before, "je Stelle: kein Speicher bleibt übrig")

; --- Was sich nicht stören darf ---

a = AUI::ButtonCreate(view, 150, 200, 100, 30, "rechts") : c = AUI::ButtonCreate(view, 0, 200, 50, 30, "links") : second = AUI::ViewCreate(WindowID(0), 0, #High, 300, 300) : f = AUI::ButtonCreate(second, 0, 0, 300, 300, "f")
menu = AUI::MenuCreate(view) : H(1) = AUI::MenuAdd(menu, "Öffnen") : H(2) = AUI::MenuAdd(menu, "Speichern") : menu2 = AUI::MenuCreate(view) : AUI::MenuAdd(menu2, "x")
AUI::MenuShow(menu, b) : Tap(window, 151, 210) : CheckEvents(1, AUI::#Event_Click, a, "Klick rechts neben den Button") : AUI::MenuShow(menu, b) : Tap(window, 49, 210) : CheckEvents(1, AUI::#Event_Click, c, "Klick links daneben") : AUI::MenuShow(menu, b) : Tap(AUI::ViewWindow(second), 60, 210) : CheckEvents(1, AUI::#Event_Click, f, "dieselbe Stelle in einer anderen View")
AUI::MenuShow(menu, b) : Menus = 0 : Tap(window, 60, 210, #WM_RBUTTONDOWN, #WM_RBUTTONUP) : CheckQuad(Popup(), 0, "Rechtsklick auf den Button") : CheckQuad(Menus, 1, "das Programm bekommt ihn") : AUI::MenuShow(menu, b) : Tap(Popup(), 60, 50) : CheckEvents(1, AUI::#Event_Click, H(2), "Klick durch die Warteschlange")
AUI::MenuShow(menu, b) : popup = Popup() : AUI::ObjectFree(menu2) : AUI::ViewResize(second, 0, #High, 310, 300) : AUI::ControlSetValue(combo, 0) : AUI::ListAdd(combo, "y") : CheckQuad(Popup(), popup, "Änderungen an anderem schließen ein Menü nicht") : PopupMouse(#WM_LBUTTONDOWN, 60, 50) : CheckQuad(GetCapture_(), 0, "ein Menü bindet die gedrückte Maus nicht") : Key(#VK_ESCAPE) : CheckQuad(GetCapture_(), 0, "Escape, während die Maustaste gedrückt ist") : PopupMouse(#WM_LBUTTONUP, 60, 50) : CheckEvents(0, 0, 0, "danach kein Ereignis")
AUI::ObjectFree(second) : second = AUI::TextFieldCreate(view, 300, 200, 100, 30, "") : AUI::ControlFocus(second) : AUI::MenuShow(menu, b) : Key(#VK_DOWN) : Key(#VK_SPACE) : CheckEvents(1, AUI::#Event_Click, H(1), "Leertaste mit Fokus im Textfeld") : AUI::MenuShow(menu, b) : Key('S') : Key(#VK_RETURN) : CheckEvents(1, AUI::#Event_Click, H(2), "Buchstabe mit Fokus im Textfeld") : CheckText(AUI::ControlGetText(second), "", "ins Textfeld kommt davon nichts") : AUI::ObjectFree(second)
AUI::ControlShow(H(1), #False) : AUI::ControlShow(H(2), #False) : AUI::MenuShow(menu, b) : CheckQuad(Popup(), 0, "alle Einträge versteckt") : AUI::ControlShow(H(1), #True) : AUI::ControlShow(H(2), #True) : AUI::MenuShow(menu, b) : CheckText(StringField(PlaceOf(Popup()), 3, ","), "128", "schmalstes Menü")
AUI::ControlSetText(H(2), "Speichern unter anderem Namen" + Chr(9) + "Strg+Umschalt+S") : AUI::MenuShow(menu, b) : x = Val(StringField(PlaceOf(Popup()), 3, ",")) : Check(Bool(x > 270 And x < 420), "Breite mit Kürzel", ": " + Str(x)) : AUI::TestSetDpi(view, 192) : AUI::MenuShow(menu, b) : y = Val(StringField(PlaceOf(Popup()), 3, ",")) : Check(Bool(Abs(y - 2 * x) <= 8), "bei 192 DPI doppelt so breit", ": " + Str(y)) : AUI::TestSetDpi(view, 96)
AUI::ControlSetTooltip(b, "x") : Rest(60, 210) : Check(Tip(), "Tooltip am Button") : AUI::MenuShow(menu, b) : CheckQuad(Tip(), 0, "MenuShow nimmt den Tooltip weg") : Key(#VK_ESCAPE) : Send(#WM_MOUSELEAVE, 0, 0) : AUI::ControlSetTooltip(b, "")
For i = 1 To 80 : AUI::MenuAdd(menu, "Eintrag " + i) : Next : AUI::MenuShow(menu, b) : GetWindowRect_(Popup(), @box) : CheckQuad(box\top, work\top, "höher als der Bildschirm: beginnt oben")
AUI::ObjectFree(menu)
; Bild eines Menüs: Rahmen, Markierung, Trennlinie. Nach Änderungen und Skalierung sieht es aus wie neu angelegt
menu = AUI::MenuCreate(view) : H(1) = AUI::MenuAdd(menu, "alt" + Chr(9) + "Strg+Umschalt+A") : AUI::MenuAdd(menu, "") : AUI::MenuAdd(menu, "zwei") : AUI::MenuShow(menu, b) : Key(#VK_DOWN) : UpdateWindow_(Popup()) : AUI::ControlSetText(H(1), "neu" + Chr(9) + "F2") : For i = 0 To 1
  For k = 0 To 1 : If i : AUI::ObjectFree(menu) : menu = AUI::MenuCreate(view) : AUI::MenuAdd(menu, "neu" + Chr(9) + "F2") : AUI::MenuAdd(menu, "") : AUI::MenuAdd(menu, "zwei") : EndIf
    AUI::TestSetDpi(view, 96 + 48 * k) : AUI::MenuShow(menu, b) : Key(#VK_DOWN) : UpdateWindow_(Popup()) : GetWindowRect_(Popup(), @box) : x = box\right - box\left : Capture(Popup(), x, box\bottom - box\top) : S(2 * i + k) = Sum(x, box\bottom - box\top)
    If i + k = 0 : CheckQuad(PeekL(*Image + (45 * x + 60) * 4) & $FFFFFF, #White, "Hintergrund") : CheckQuad(PeekL(*Image + 60 * 4) & $FFFFFF, #Line, "Rahmen des Menüs") : CheckQuad(PeekL(*Image + (8 * x + 100) * 4) & $FFFFFF, #FillHover, "Markierung") : CheckQuad(PeekL(*Image + (4 * x + 4) * 4) & $FFFFFF, #White, "runde Ecke") : n = 0 : For y = 32 To 40 : n + Bool(PeekL(*Image + (y * x + 60) * 4) & $FFFFFF = #Line) * y : Next : CheckQuad(n, 36, "Trennlinie") : EndIf
  Next
Next
CheckQuad(S(2), S(0), "geändertes Menü wie neu") : CheckQuad(S(3), S(1), "auch bei 144 DPI") : AUI::TestSetDpi(view, 96)
; Wo Symbol, Text und Kürzel eines Eintrags liegen
H(1) = AUI::MenuAdd(menu, "iiii" + Chr(9) + "F2") : AUI::ControlSetPicture(H(1), AUISvg::Parse("<svg viewBox='0 0 24 24'><rect width='24' height='24' fill='#FF0000'/></svg>")) : H(2) = AUI::MenuAdd(menu, "iiii") : AUI::ControlSetValue(H(2), 1) : AUI::MenuShow(menu, b) : CheckText(MenuInk(69, 97, 4, 36), "14,75,30,91", "Bild links in der Mitte")
CheckText(MenuInk(97, 125, 4, 36), "17,106,27,117", "Häkchen in der Mitte") : text$ = MenuInk(69, 97, 38, 80) : Check(Bool(Val(StringField(text$, 1, ",")) <= 43 And Val(StringField(text$, 3, ",")) < 64 And Val(StringField(text$, 2, ",")) > 74 And Val(StringField(text$, 4, ",")) < 92), "Text links", ": " + text$)
text$ = MenuInk(69, 97, 80, 126) : Check(Bool(Val(StringField(text$, 1, ",")) > 95 And Val(StringField(text$, 3, ",")) >= 107 And Val(StringField(text$, 3, ",")) <= 111 And Val(StringField(text$, 2, ",")) > 74 And Val(StringField(text$, 4, ",")) < 92), "Kürzel rechts", ": " + text$) : CheckText(MenuInk(97, 125, 80, 126), "leer", "ohne Kürzel nichts") : n = MenuInks(69, 97, 38, 126) : AUI::ControlEnable(H(1), #False) : AUI::MenuShow(menu, b) : k = MenuInks(69, 97, 38, 126) : Check(Bool(n > 10 And k = 0), "gesperrt sind Text und Kürzel blasser", ": " + Str(n) + " und " + Str(k))
; Schließt es bei gedrückter Maustaste, ist der Eintrag danach nicht mehr gedrückt
AUI::MenuShow(menu, b) : PopupMouse(#WM_LBUTTONDOWN, 60, 15) : Key(#VK_ESCAPE) : AUI::MenuShow(menu, b) : PopupMouse(#WM_LBUTTONUP, 60, 15) : Check(Popup(), "Loslassen, wo die Maus schon stand, wählt nichts") : CheckEvents(0, 0, 0, "Loslassen, wo die Maus schon stand")
; Direkt nach dem Scrollen, bevor neu gerechnet ist, und an der Maus
area = AUI::ScrollAreaCreate(view, 300, 200, 200, 100) : a = AUI::ButtonCreate(area, 0, 60, 100, 30, "A") : c = AUI::LabelCreate(area, 0, 300, 10, 10, "", 0) : AUI::ControlSetValue(area, 40) : AUI::ObjectFree(c) : AUI::MenuShow(menu, a) : text$ = PlaceOf(Popup()) : Pump() : AUI::MenuShow(menu, a) : CheckText(text$, PlaceOf(Popup()), "Lage im Scrollbereich sofort richtig") : AUI::ObjectFree(area)
AUI::MenuShow(menu, b) : AtMouse() : If GetCursorPos_(@point) : PopupMouse(#WM_MOUSEMOVE, 61, 15) : AUI::MenuShow(menu, b) : CheckQuad(AUI::TestPopup(0, 6), PeekQ(@point), "die Maus zählt erst ab ihrer jetzigen Stelle") : EndIf : AUI::ObjectFree(menu) : Pump() : Clicks = 0
; Erscheint etwas unter der stehenden Maus, markiert sie nichts
AUI::ControlFocus(combo) : AUI::ControlSetValue(combo, 3) : Key(#VK_F4) : GetCursorPos_(@point) : GetWindowRect_(Popup(), @box) : Key(#VK_ESCAPE) : ResizeWindow(0, WindowX(0) + point\x - box\left - 100, WindowY(0) + point\y - box\top - 50, #PB_Ignore, #PB_Ignore) : Pump() : Key(#VK_F4) : GetWindowRect_(Popup(), @box) : a = AUI::ControlGetValue(Inner())
PopupMouse(#WM_MOUSEMOVE, point\x - box\left, point\y - box\top) : CheckQuad(AUI::ControlGetValue(Inner()), a, "unter der stehenden Maus aufgeklappt") : PopupMouse(#WM_MOUSEMOVE, 50, 10) : CheckQuad(AUI::ControlGetValue(Inner()), AUI::TestList(Inner(), 0) / #Row, "erst eine Bewegung markiert") : Key(#VK_ESCAPE) : ResizeWindow(0, 40, 40, #PB_Ignore, #PB_Ignore) : Pump() : Clicks = 0
; ComboBox: Alt+Pfeil beim ersten Mal, Alt+Pfeil runter im offenen Zustand, Tippen und Maus
AUI::ObjectFree(combo) : combo = AUI::ComboCreate(view, 50, 40, 200, 30) : AUI::ListAdd(combo, "Bad Aibling") : AUI::ListAdd(combo, "Aachen") : AUI::ListAdd(combo, "Bad Tölz") : AUI::ControlFocus(combo) : SysKey(#VK_DOWN) : CheckState("-1 auf -1", "Alt+Pfeil bei einer neuen") : Key(#VK_DOWN) : SysKey(#VK_DOWN) : CheckState("0 zu", "Alt+Pfeil runter übernimmt auch") : AUI::ControlSetValue(combo, 1)
Char("b") : Mouse(view, #WM_MOUSEMOVE, 100, 50) : Mouse(view, #WM_MOUSEMOVE, 100, 100) : Char("ad t") : CheckState("2 zu", "die Maus stört das Tippen nicht") : AUI::ControlFocus(b) : AUI::ControlFocus(combo) : Key(#VK_SPACE) : CheckState("2 auf 2", "nach einem Fokuswechsel klappt die Leertaste sofort auf") : Key(#VK_ESCAPE)
; ListSetText am gewählten Eintrag ist sofort zu sehen
Shot() : Capture(window, 300, 100) : n = Sum(300, 100) : AUI::ListSetText(combo, 2, "anders") : Shot() : Capture(window, 300, 100) : Check(Bool(Sum(300, 100) <> n), "ListSetText zeichnet neu") : AUI::ListSetText(combo, 2, "Bad Tölz") : Shot() : Capture(window, 300, 100) : CheckQuad(Sum(300, 100), n, "und zurück")
; ComboBox: Bild mit Fokus, langem Text und nach einem Wechsel der Skalierung
Pump() : Capture(window, 300, 100) : n = Sum(300, 100) : AUI::ControlFocus(b) : Pump() : Capture(window, 300, 100) : Check(Bool(Sum(300, 100) <> n), "Fokus ist zu sehen") : AUI::ListSetText(combo, 2, LSet("", 100, "M")) : ShotAway() : Ink(219, 45, 224, 65, #Fill, @box) : CheckQuad(box\right, 0, "langer Text lässt dem Pfeil Platz") : AUI::ListSetText(combo, 2, "Bad Tölz")
ShotAway() : n = 0 : For y = 45 To 64 : For x = 60 To 130 : n + Bool(PeekL(*Image + (y * #Wide + x) * 4) & $FFFFFF = #Ink) : Next : Next : Check(Bool(n > 10), "Text in seiner Farbe", ": " + Str(n)) : AUI::TestSetDpi(view, 192) : Shot() : Capture(window, 520, 150) : n = Sum(520, 150) : AUI::ObjectFree(combo) : combo = AUI::ComboCreate(view, 50, 40, 200, 30) : AUI::ListAdd(combo, "Bad Tölz") : AUI::ControlSetValue(combo, 0) : Shot() : Capture(window, 520, 150) : CheckQuad(Sum(520, 150), n, "bei anderer Skalierung wie neu angelegt") : AUI::TestSetDpi(view, 96)

; --- Speichermangel und Lebensdauer ---

AUI::ObjectFree(combo) : Shot() : Pump() : Clicks = 0
ok = #True : second = AUI::ViewCreate(WindowID(0), 0, #High, 300, 200)
For i = 1 To 20
  n = AUI::TestPopup(second, 4) : AUI::TestFailAlloc(i) : menu = AUI::MenuCreate(second) : error = AUI::TestFailAlloc(0) : If Bool(menu) <> Bool(error) Or AUI::TestPopup(second, 4) <> n + Bool(menu) : ok = #False : EndIf
  combo = AUI::ComboCreate(second, 0, 0, 100, 30) : For k = 1 To 9 : AUI::ListAdd(combo, "x" + k) : Next : AUI::ControlFocus(combo) : n = AUI::TestPopup(second, 4) : AUI::TestFailAlloc(i) : Send2(AUI::ViewWindow(second), #WM_KEYDOWN, #VK_F4) : AUI::TestFailAlloc(0) : If AUI::TestPopup(second, 4) <> n + Bool(Popup()) : ok = #False : EndIf
  If Popup() = 0 : Send2(AUI::ViewWindow(second), #WM_KEYDOWN, #VK_F4) : EndIf : If AUI::TestBar(Inner()) = 0 : ok = #False : EndIf : AUI::ObjectFree(combo)
Next
Check(ok, "nach einem Fehler bleibt nichts Halbes") : AUI::ObjectFree(second)
For k = 0 To 2
  For j = 0 To 1
    i = -1 : ok = #True : detail$ = "" : n = 0 ; das erste Mal ohne Fehler
    Repeat
      i + 1 : before = AUI::TestCounter(0) : combo = 0 : menu = 0 : a = 0 : second = AUI::ViewCreate(WindowID(0), 0, #High, 300, 200) : If second = 0 : Continue : EndIf
      a = AUI::ButtonCreate(second, 0, 50, 100, 30, "x") : If j : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
      Select k
        Case 0 : combo = AUI::ComboCreate(second, 0, 0, 100, 30) : If combo : For c = 1 To 3 : AUI::ListAdd(combo, "x" + c) : Next : AUI::ControlSetValue(combo, 0) : AUI::ControlFocus(combo) : Key(#VK_F4) : EndIf : x = Popup()
        Case 1 : menu = AUI::MenuCreate(second) : If menu : c = AUI::MenuAdd(menu, "a" + Chr(9) + "b") : y = AUI::MenuAdd(menu, "") : AUI::ControlSetValue(c, 1) : AUI::MenuShow(menu, a) : EndIf : x = Popup()
        Case 2 : c = AUI::ControlSetTooltip(a, "x") : SendMessage_(AUI::ViewWindow(second), #WM_MOUSEMOVE, 0, 10 | 60 << 16) : SendMessage_(AUI::ViewWindow(second), #WM_TIMER, 1, 0) : x = AUI::TestPopup(second, 3)
      EndSelect
      If x : UpdateWindow_(x) : n + 1 : EndIf : error = AUI::TestFailCom(0) + AUI::TestFailAlloc(0) ; bleibt etwas übrig, ist jede Stelle geprüft
      If k = 0 And combo : Key(#VK_ESCAPE) : Key(#VK_F4) : If Popup() = 0 And AUI::ListCount(combo) : ok = #False : detail$ + " danach geht es nicht " + Str(i) : EndIf : EndIf ; ist der Speicher wieder da, geht alles
      If k = 1 And menu : AUI::MenuAdd(menu, "c") : AUI::MenuShow(menu, a) : If Popup() = 0 : ok = #False : detail$ + " danach geht es nicht " + Str(i) : EndIf : EndIf
      Pump() : AUI::ObjectFree(second) : If i And AUI::TestCounter(0) <> before : ok = #False : detail$ + " Zähler " + Str(i) + ":" + Str(AUI::TestCounter(0) - before) : EndIf
    Until (i > 0 And error) Or i > 200 Or detail$
    Check(Bool(ok And n And i > 2 And i <= 200), StringField("Speichermangel,COM-Fehler", j + 1, ",") + StringField(" bei der ComboBox, beim Menü, beim Tooltip", k + 1, ","), " (" + Str(i) + ")" + detail$)
  Next
Next
AUI::ControlFocus(b) : Pump() : Clicks = 0 : before = AUI::TestCounter(0)
For i = 1 To 50
  combo = AUI::ComboCreate(view, 50, 40, 200, 30) : AUI::ListAdd(combo, "A") : AUI::ControlFocus(combo) : AUI::ControlSetTooltip(combo, "x") : Send(#WM_KEYDOWN, #VK_F4) : menu = AUI::MenuCreate(view) : AUI::MenuAdd(menu, "x") : AUI::MenuShow(menu, combo)
  If i & 1 : AUI::ObjectFree(combo) : AUI::ObjectFree(menu) : Else : AUI::ObjectFree(menu) : AUI::ObjectFree(combo) : EndIf
Next
CheckQuad(AUI::TestCounter(0), before, "50 angelegt, geöffnet und freigegeben")
; Shutdown, während etwas offen ist, und mit dem Fenster zusammen
combo = AUI::ComboCreate(view, 50, 40, 200, 30) : AUI::ListAdd(combo, "A") : AUI::ControlFocus(combo) : Key(#VK_F4) : CheckQuad(AUI::Shutdown(), 0, "Shutdown bei aufgeklappter ComboBox")
AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, 200, 200) : menu = AUI::MenuCreate(view) : AUI::MenuAdd(menu, "x") : b = AUI::ButtonCreate(view, 0, 0, 50, 50, "b") : AUI::ControlSetTooltip(b, "x") : AUI::MenuShow(menu, b) : CheckQuad(AUI::Shutdown(), 0, "Shutdown bei offenem Menü")
AUI::Init() : before = AUI::TestCounter(0) : OpenTestWindow(1, 300, 300) : view = AUI::ViewCreate(WindowID(1), 0, 0, 200, 200) : window = AUI::ViewWindow(view) : n = AUI::TestCounter(0) - 3 : combo = AUI::ComboCreate(view, 0, 0, 100, 30) : AUI::ListAdd(combo, "A") : AUI::ControlFocus(combo) : Send(#WM_KEYDOWN, #VK_F4) : popup = Popup() : menu = AUI::MenuCreate(view) : AUI::MenuAdd(menu, "x") : Rest(10, 10)
CloseWindow(1) : Pump() : Check(Bool(Popup() = 0 And IsWindow_(popup) = 0 And AUI::ListCount(combo) = 0 And AUI::MenuShow(menu, 0) = 0), "mit dem Fenster verschwunden") : CheckQuad(AUI::Shutdown(), 0, "danach kein Leck")

CheckAllFunctions("ControlGetX,ControlGetY,ControlGetWidth,ControlGetHeight,ControlGetVisible,ViewEnableZoom,Font,ViewSetZoom,ViewGetZoom,ViewGetFocus,Animation,Drop,Drag,ViewSetAccessKeys,ControlSetAccessible,Custom,Paint,Path,ListSetPicture,ListSetMultiSelect,MenuAddSub,MenuBar,ListSelect,ListIsSelected,ListNextSelected,ListEnableMenu,ListMenuRow,Outline,Tabs,Group,NumberField,Knob,ListTextPointer,ScrollArea,Option,Board,Image,Picture,ErrorSet,Test,Row,Column,Layout,Version,Event,ViewResize,Label,Checkbox,Switch,Slider,Progress,Control,TextField,Theme,Table,ListSetData,ListGetData,Editor")
TestEnd()

DataSection
  Keys:
  Data.i #VK_DOWN, #VK_UP, #VK_HOME, #VK_END
EndDataSection
