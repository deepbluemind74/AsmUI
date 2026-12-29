; MenuTests.pb - prüft Untermenüs und Menüleiste
;
; Tasten und Klicks gehen durch die Warteschlange, nur so laufen sie durch die Hooks. Das Modell für die
; Zufallsläufe stammt aus Versuchen mit den Menüs von Windows. Einfache Menüs prüft PopupTests.pb, Hilfen
; stehen in Window.pbi und Control.pbi.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

CompilerIf Not Defined(ROUNDS, #PB_Constant)
  #ROUNDS = 12
CompilerEndIf
CompilerIf Not Defined(SEED, #PB_Constant)
  #SEED = 20261224
CompilerEndIf

#Row = 28
#Max = 80                                        ; Einträge im Modell
#Root = 0                                        ; Modell: ihr Elternteil ist die Leiste

Structure Node : handle.i : parent.l : line.l : sub.l : enabled.l : visible.l : text$ : EndStructure

Global bar, Keys, Contexts, ThreadResult, Chosen, Mark, Depth, Count, Popups
Global Dim N.Node(#Max), Dim Open(40), Dim Hover(40)

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

Procedure Level() : ProcedureReturn AUI::TestMenu(0, 0) : EndProcedure
Procedure Pane(level) : ProcedureReturn AUI::TestMenu(3, level) : EndProcedure

; Beschriftung ohne & und Kürzel
Procedure.s Plain(handle)
  If handle = 0 : ProcedureReturn "-" : EndIf : ProcedureReturn ReplaceString(StringField(AUI::ControlGetText(handle), 1, Chr(9)), "&", "")
EndProcedure

; "Datei | Export:PNG" heißt: in der Leiste ist Datei markiert, im Menü Export der Eintrag PNG
Procedure.s State()
  Protected i, all$ = Plain(AUI::TestMenu(5, 0))
  For i = 1 To Level() : all$ + " | " : If AUI::ControlGetText(AUI::TestMenu(1, i)) : all$ + Plain(AUI::TestMenu(1, i)) : EndIf : all$ + ":" + Plain(AUI::TestMenu(2, i)) : Next
  ProcedureReturn all$
EndProcedure

Procedure CheckState(expected$, name$)
  CheckText(State(), expected$, name$)
EndProcedure

Procedure Post(message, key, flags = 1)
  PostMessage_(GetFocus_(), message, key, flags) : Pump(1)
EndProcedure

Procedure Press(key) : Post(#WM_KEYDOWN, key) : EndProcedure

; Hält Alt für die folgenden Nachrichten
Procedure Hold(menuDown, shiftDown = 0, controlDown = 0)
  Protected Dim board.a(255)
  board(#VK_MENU) = menuDown * $80 : board(#VK_SHIFT) = shiftDown * $80 : board(#VK_CONTROL) = controlDown * $80 : SetKeyboardState_(@board(0))
EndProcedure

Procedure AltDown(repeated = 0) : Hold(1) : Post(#WM_SYSKEYDOWN, #VK_MENU, 1 | 1 << 29 | repeated << 30) : EndProcedure
Procedure AltUp(message = #WM_SYSKEYUP) : Hold(0) : Post(message, #VK_MENU, 1 | 3 << 30) : EndProcedure
Procedure Alt() : AltDown() : AltUp() : EndProcedure
Procedure AltKey(key) : AltDown() : Post(#WM_SYSKEYDOWN, key, 1 | 1 << 29) : AltUp(#WM_KEYUP) : EndProcedure
Procedure F10() : Post(#WM_SYSKEYDOWN, #VK_F10) : Post(#WM_SYSKEYUP, #VK_F10, 1 | 3 << 30) : EndProcedure
Procedure Char(text$) : Post(#WM_CHAR, Asc(text$)) : EndProcedure

; Klick durch die Warteschlange
Procedure Tap(hwnd, x, y, message = #WM_LBUTTONDOWN)
  PostMessage_(hwnd, message, 0, (x & $FFFF) | (y & $FFFF) << 16) : If message = #WM_LBUTTONDOWN : PostMessage_(hwnd, #WM_LBUTTONUP, 0, (x & $FFFF) | (y & $FFFF) << 16) : EndIf : Pump(1)
EndProcedure

; Mitte eines Eintrags in seinem Fenster
Procedure MidX(handle) : ProcedureReturn (AUI::TestGet(handle, 1) + AUI::TestGet(handle, 3)) / 2 : EndProcedure
Procedure MidY(handle) : ProcedureReturn (AUI::TestGet(handle, 2) + AUI::TestGet(handle, 4)) / 2 : EndProcedure

; Bewegt die Maus auf einen Eintrag, bei jedem Mal an eine etwas andere Stelle
Procedure MoveTo(hwnd, handle, message = #WM_MOUSEMOVE)
  Static turn : turn ! 1 : If hwnd <> window : SendMessage_(window, #WM_MOUSELEAVE, 0, 0) : EndIf : SendMessage_(hwnd, message, 0, (MidX(handle) + turn) | MidY(handle) << 16)
EndProcedure

; Die Maus bleibt lange genug stehen
Procedure Wait(level)
  If AUI::TestMenu(4, level) : SendMessage_(Pane(level), #WM_TIMER, 3, 0) : EndIf
EndProcedure

; Lage eines Menüs ab der View: links, oben
Procedure.s PlaceOf(hwnd)
  Protected box.RECT, point.POINT
  If hwnd = 0 Or IsWindowVisible_(hwnd) = 0 : ProcedureReturn "nicht zu sehen" : EndIf
  GetWindowRect_(hwnd, @box) : ClientToScreen_(window, @point) : ProcedureReturn Str(box\left - point\x) + "," + Str(box\top - point\y)
EndProcedure

; Zeile des Menübilds, in der eine Farbe zusammenhängend von links nach rechts steht: "x,y,Länge" oder leer
Procedure.s Stroke(hwnd, top, bottom, left, right)
  Protected box.RECT, x, y, n, best, all$, color
  UpdateWindow_(hwnd) : GetClientRect_(hwnd, @box) : Capture(hwnd, box\right, box\bottom)
  For y = top To bottom - 1 : n = 0 : For x = left To right
    color = 0 : If x < right : color = PeekL(*Image + (y * box\right + x) * 4) & $FFFFFF : EndIf
    If color = #Ink : n + 1 : Else : If n > 4 And n > best : best = n : all$ = Str(x - n) + "," + Str(y) + "," + Str(n) : EndIf : n = 0 : EndIf
  Next : Next : ProcedureReturn all$
EndProcedure

Procedure Callback(hwnd, message, wParam, lParam)
  If message = #WM_CONTEXTMENU : Contexts + 1 : EndIf
  If message = #WM_SYSKEYDOWN Or message = #WM_SYSKEYUP Or message = #WM_SYSCHAR : Keys + 1 : EndIf
  ProcedureReturn #PB_ProcessPureBasicEvents
EndProcedure

; Die echte Maus ist nie im Fenster, siehe PopupTests.pb. Der Timer der Menüs soll nur im Test ablaufen.
Procedure NoLeave(code, removed, *message.MSG)
  If code = 0 And (*message\message = #WM_MOUSELEAVE Or (*message\message = #WM_TIMER And *message\wParam = 3)) : *message\message = #WM_NULL : EndIf
  ProcedureReturn CallNextHookEx_(0, code, removed, *message)
EndProcedure

Procedure ForeignThread(menu)
  ThreadResult = AUI::MenuBarCreate(view, 0, 0, 10, 10) + AUI::MenuAddSub(menu, "x")
  If AUI::LastError() <> AUI::#ErrorCode_WrongThread : ThreadResult = -1 : EndIf
EndProcedure

; --- Modell ---

Procedure Usable(i) : ProcedureReturn Bool(N(i)\visible And N(i)\enabled And N(i)\line = 0) : EndProcedure

Procedure NextOf(parent, from, backwards = 0)
  Protected i, k = from, delta = 1 : If backwards : delta = -1 : If k = 0 : k = Count + 1 : EndIf : EndIf
  For i = 0 To Count : k + delta : If k > Count : k = 1 : ElseIf k < 1 : k = Count : EndIf : If N(k)\parent = parent And Usable(k) : ProcedureReturn k : EndIf : Next
EndProcedure

Procedure HasItems(parent)
  Protected i : For i = 1 To Count : If N(i)\parent = parent And N(i)\visible And N(i)\line = 0 : ProcedureReturn 1 : EndIf : Next
EndProcedure

Procedure OpenBar(head, key)
  Mark = head : Depth = 0 : If HasItems(head) : Depth = 1 : Open(1) = head : Hover(1) = 0 : If key : Hover(1) = NextOf(head, 0) : EndIf : ElseIf key = 0 : Mark = 0 : EndIf
EndProcedure

Procedure OpenSub(level, item, key)
  If level < Depth And Open(level + 1) = item : ProcedureReturn : EndIf
  Depth = level : Hover(level) = item : If HasItems(item) : Depth + 1 : Open(Depth) = item : Hover(Depth) = 0 : If key : Hover(Depth) = NextOf(item, 0) : EndIf : EndIf
EndProcedure

Procedure Choose(item)
  If N(item)\sub : OpenSub(Depth, item, 1) : Else : Chosen = item : Depth = 0 : Mark = 0 : EndIf
EndProcedure

Procedure StepBar(backwards)
  Protected i = NextOf(#Root, Mark, backwards) : If Mark = 0 Or i = Mark Or i = 0 : ProcedureReturn : EndIf
  If Depth : OpenBar(i, 1) : Else : Mark = i : EndIf
EndProcedure

; Unterstrichenes Zeichen oder, ohne eines, minus Anfangsbuchstabe
Procedure Letter(i)
  Protected p = FindString(N(i)\text$, "&") : If p : ProcedureReturn Asc(LCase(Mid(N(i)\text$, p + 1, 1))) : EndIf : ProcedureReturn -Asc(LCase(N(i)\text$))
EndProcedure

; Zählt, was zu einem Buchstaben passt, und liefert den ersten nach from
Procedure Match(parent, from, char, *hits.Integer)
  Protected pass, i, k, first
  For pass = 1 To -1 Step -2
    *hits\i = 0 : first = 0 : k = from
    For i = 1 To Count : k + 1 : If k > Count : k = 1 : EndIf : If N(k)\parent = parent And Usable(k) And Letter(k) = char * pass : *hits\i + 1 : If first = 0 : first = k : EndIf : EndIf : Next
    If first : ProcedureReturn first : EndIf
  Next
EndProcedure

Procedure ModelChar(char)
  Protected hits, i
  If Depth : i = Match(Open(Depth), Hover(Depth), char, @hits) : If hits = 1 : Choose(i) : ElseIf hits : Hover(Depth) = i : EndIf
  ElseIf Mark : i = Match(#Root, 0, char, @hits) : If i : OpenBar(i, 1) : EndIf : EndIf
EndProcedure

Procedure ModelKey(key)
  Protected h : If Depth : h = Hover(Depth) : EndIf
  If Depth = 0 And Mark = 0 : ProcedureReturn : EndIf
  Select key
    Case #VK_ESCAPE : If Depth : Depth - 1 : Else : Mark = 0 : EndIf
    Case #VK_TAB : If Depth = 0 : Mark = 0 : EndIf
    Case #VK_RIGHT : If h And N(h)\sub : Choose(h) : Else : StepBar(0) : EndIf
    Case #VK_LEFT : If Depth > 1 : Depth - 1 : Else : StepBar(1) : EndIf
    Case #VK_DOWN : If Depth : Hover(Depth) = NextOf(Open(Depth), h) : Else : OpenBar(Mark, 1) : EndIf
    Case #VK_UP : If Depth : Hover(Depth) = NextOf(Open(Depth), h, 1) : Else : OpenBar(Mark, 1) : EndIf
    Case #VK_HOME : If Depth : Hover(Depth) = NextOf(Open(Depth), 0) : EndIf
    Case #VK_END : If Depth : Hover(Depth) = NextOf(Open(Depth), 0, 1) : EndIf
    Case #VK_RETURN, #VK_SPACE : If h : Choose(h) : ElseIf Depth = 0 : OpenBar(Mark, 1) : EndIf
  EndSelect
EndProcedure

Procedure.s Expected()
  Protected i, all$ = "-" : If Mark : all$ = Plain(N(Mark)\handle) : EndIf
  For i = 1 To Depth : all$ + " | " + Plain(N(Open(i))\handle) + ":" : If Hover(i) : all$ + Plain(N(Hover(i))\handle) : Else : all$ + "-" : EndIf : Next
  ProcedureReturn all$
EndProcedure

; Ein Eintrag im Modell und im Menü
Procedure AddNode(parent, kind)
  Protected handle = bar, text$ : If parent : handle = N(parent)\handle : EndIf
  Count + 1 : text$ = Chr('a' + Random(5)) + Str(Count) : If Random(1) : text$ = "&" + text$ : ElseIf Random(3) = 0 : text$ = "x&" + text$ : EndIf
  N(Count)\parent = parent : N(Count)\line = Bool(kind = 0) : N(Count)\sub = Bool(kind = 2) : N(Count)\enabled = 1 : N(Count)\visible = 1 : N(Count)\text$ = text$
  Select kind : Case 0 : N(Count)\handle = AUI::MenuAdd(handle, "") : Case 1 : N(Count)\handle = AUI::MenuAdd(handle, text$ + Chr(9) + "F" + Str(Count)) : Case 2 : N(Count)\handle = AUI::MenuAddSub(handle, text$) : EndSelect
EndProcedure

Define a, b, c, d, i, j, k, l, m, x, y, w, ok, error, before, thread, detail$, before$, text$, datei, bearbeiten, hilfe, neu, export, png, pdf, ende, mehr, menu, second, gadget, hook, popup, instance, box.RECT, box2.RECT, work.RECT, red
Define Dim T(40), message.MSG
AUI::Init() : OpenTestWindow(0, #W, #H) : SetWindowCallback(@Callback()) : hook = SetWindowsHookEx_(#WH_GETMESSAGE, @NoLeave(), 0, GetCurrentThreadId_())
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96) : Pump()
Ground = AUI::ThemeBackground() : Ground = Red(Ground) << 16 | Green(Ground) << 8 | Blue(Ground)
c = AUI::TextFieldCreate(view, 50, 250, 100, 30, "") : AUI::ControlFocus(c) : PostMessage_(window, #WM_CONTEXTMENU, window, -1) : Pump() : CheckQuad(Level(), 1, "Kontextmenü des Textfelds") : Press(#VK_ESCAPE) : Popups = AUI::TestPopup(view, 4) : CheckQuad(AUI::TestMenu(7, 0), 0, "ohne Leiste kein Hook")

; --- Aufbau und Fehler ---

bar = AUI::MenuBarCreate(view, 0, 0, #Wide, 32) : Check(bar, "MenuBarCreate") : CheckQuad(AUI::TestMenu(7, 0), 1, "ein Hook")
b = AUI::ButtonCreate(view, 50, 200, 100, 30, "B") : AUI::ControlFocus(b)
datei = AUI::MenuAddSub(bar, "&Datei") : bearbeiten = AUI::MenuAddSub(bar, "&Bearbeiten") : hilfe = AUI::MenuAddSub(bar, "Hilfe") : Check(Bool(datei And bearbeiten And hilfe), "Menüs der Leiste")
neu = AUI::MenuAdd(datei, "&Neu" + Chr(9) + "Strg+N") : export = AUI::MenuAddSub(datei, "&Exportieren") : AUI::MenuAdd(datei, "") : ende = AUI::MenuAdd(datei, "Ende") : png = AUI::MenuAdd(export, "&PNG") : pdf = AUI::MenuAdd(export, "P&DF") : mehr = AUI::MenuAddSub(export, "Mehr") : AUI::MenuAdd(mehr, "x") : AUI::MenuAdd(bearbeiten, "Kopieren") : Check(Bool(neu And export And ende And png And pdf And mehr), "Einträge")
CheckQuad(AUI::MenuBarCreate(4711, 0, 0, 9, 9), 0, "MenuBarCreate, falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "MenuBarCreate, falsches Handle") : CheckQuad(AUI::MenuBarCreate(b, 0, 0, 9, 9), 0, "MenuBarCreate, Button") : CheckError(AUI::#ErrorCode_WrongType, "MenuBarCreate, Button") : CheckQuad(AUI::MenuBarCreate(datei, 0, 0, 9, 9), 0, "MenuBarCreate, Menü") : CheckError(AUI::#ErrorCode_WrongType, "MenuBarCreate, Menü")
CheckQuad(AUI::MenuAddSub(4711, "x"), 0, "MenuAddSub, falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "MenuAddSub, falsches Handle") : CheckQuad(AUI::MenuAddSub(b, "x"), 0, "MenuAddSub, Button") : CheckError(AUI::#ErrorCode_WrongType, "MenuAddSub, Button") : CheckQuad(AUI::MenuAddSub(neu, "x"), 0, "MenuAddSub, Eintrag") : CheckError(AUI::#ErrorCode_WrongType, "MenuAddSub, Eintrag") : CheckQuad(AUI::MenuAddSub(view, "x"), 0, "MenuAddSub, View") : CheckError(AUI::#ErrorCode_WrongType, "MenuAddSub, View")
CheckQuad(AUI::MenuAdd(bar, "x"), 0, "MenuAdd an die Leiste") : CheckError(AUI::#ErrorCode_WrongType, "MenuAdd an die Leiste") : CheckQuad(AUI::MenuAdd(neu, "x"), 0, "MenuAdd an einen Eintrag") : CheckError(AUI::#ErrorCode_WrongType, "MenuAdd an einen Eintrag") : CheckQuad(AUI::MenuShow(datei, b), 0, "MenuShow, Menü der Leiste") : CheckError(AUI::#ErrorCode_WrongType, "MenuShow, Menü der Leiste") : CheckQuad(AUI::MenuShow(bar, b), 0, "MenuShow, Leiste") : CheckError(AUI::#ErrorCode_WrongType, "MenuShow, Leiste")
CheckQuad(AUI::ButtonCreate(bar, 0, 0, 9, 9, "x"), 0, "Button in der Leiste") : CheckError(AUI::#ErrorCode_WrongType, "Button in der Leiste") : CheckQuad(AUI::ControlFocus(bar), 0, "ControlFocus, Leiste") : CheckError(AUI::#ErrorCode_NotFocusable, "ControlFocus, Leiste") : CheckQuad(AUI::ControlFocus(datei), 0, "ControlFocus, Menü") : CheckError(AUI::#ErrorCode_NotFocusable, "ControlFocus, Menü")
CheckText(AUI::ControlGetText(datei), "&Datei", "ControlGetText mit &") : a = AUI::MenuAddSub(datei, "") : Check(a, "MenuAddSub ohne Text") : AUI::ObjectFree(a) : thread = CreateThread(@ForeignThread(), datei) : WaitThread(thread, 10000) : CheckQuad(ThreadResult, 0, "fremder Thread wird abgewiesen")
CheckQuad(AUI::RowCreate(bar, 0), 0, "Zeile in der Leiste") : CheckEvents(0, 0, 0, "Aufbau")

; --- Lage und Bild ---

Shot() : CheckText(Str(AUI::TestGet(datei, 1)) + "," + Str(AUI::TestGet(datei, 2)) + "," + Str(AUI::TestGet(datei, 4)), "0,0,32", "der erste links oben") : CheckQuad(AUI::TestGet(bearbeiten, 1), AUI::TestGet(datei, 3), "der zweite schließt an") : Check(Bool(AUI::TestGet(hilfe, 3) > 130 And AUI::TestGet(hilfe, 3) < 260), "so breit wie ihr Text", ": " + Str(AUI::TestGet(hilfe, 3)))
Ink(0, 0, #Wide, 32, Ground, @box) : Check(Bool(Abs(box\left - 10) <= 2 And box\top > 6 And box\bottom < 27), "Text mit Abstand", Edges(@box)) : CheckText(Stroke(window, 20, 32, 0, 60), "", "kein Unterstrich")
w = AUI::TestGet(hilfe, 3) : AUI::ControlResize(bar, 0, 0, 100, 40) : Shot() : CheckQuad(AUI::TestGet(hilfe, 3), 100, "zu schmal: alle teilen sich den Platz") : Check(Bool(Abs(AUI::TestGet(datei, 3) - 100 * (AUI::TestGet(datei, 3) - 0) / 100) <= 1 And AUI::TestGet(datei, 3) < AUI::TestGet(bearbeiten, 3) - AUI::TestGet(datei, 3)), "im selben Verhältnis") : CheckQuad(AUI::TestGet(datei, 4), 40, "so hoch wie die Leiste") : AUI::ControlResize(bar, 0, 0, #Wide, 32) : Shot() : CheckQuad(AUI::TestGet(hilfe, 3), w, "wieder breit")
x = AUI::TestGet(hilfe, 1) : AUI::ControlSetText(datei, "&Datei und mehr") : Shot() : Check(Bool(AUI::TestGet(hilfe, 1) > x + 30), "ein längerer Text schiebt die anderen weiter") : AUI::ControlShow(bearbeiten, #False) : Shot() : CheckQuad(AUI::TestGet(hilfe, 1), AUI::TestGet(datei, 3), "ein verstecktes Menü braucht keinen Platz") : AUI::ControlShow(bearbeiten, #True) : AUI::ControlSetText(datei, "&Datei") : Shot() : CheckQuad(AUI::TestGet(hilfe, 1), x, "alles wie zuvor")
MoveTo(window, bearbeiten) : Shot() : CheckPixel(AUI::TestGet(bearbeiten, 1) + 4, 16, #FillHover, "unter der Maus") : CheckPixel(3, 16, #Ground, "die anderen nicht") : CheckState("-", "die Maus allein öffnet nichts") : AUI::ControlEnable(bearbeiten, #False) : ShotAway() : CheckQuad(AUI::TestGet(bearbeiten, 0) & 16, 0, "gesperrt nicht hervorgehoben") : k = 0 : For y = 0 To 31 : For x = AUI::TestGet(bearbeiten, 1) To AUI::TestGet(bearbeiten, 3) - 1 : k + Bool(Pixel(x, y) = #Ink) : Next : Next : CheckQuad(k, 0, "gesperrt blasser") : AUI::ControlEnable(bearbeiten, #True)
AUI::TestSetDpi(view, 192) : Shot() : Check(Bool(Abs(AUI::TestGet(hilfe, 3) - 2 * w) <= 6 And AUI::TestGet(datei, 4) = 64), "192 DPI", ": " + Str(AUI::TestGet(hilfe, 3))) : AUI::TestSetDpi(view, 96) : Shot() : CheckQuad(AUI::TestGet(hilfe, 3), w, "wieder 96 DPI")

; --- Alt und F10 ---

AltDown() : CheckState("-", "Alt gedrückt") : AltDown(1) : AltUp() : CheckState("Datei", "Alt losgelassen") : CheckQuad(AUI::TestMenu(6, 0), 1, "Unterstriche") : text$ = Stroke(window, 20, 32, 0, 60) : Check(Bool(Val(StringField(text$, 3, ",")) >= 6 And Val(StringField(text$, 1, ",")) >= 9 And Val(StringField(text$, 1, ",")) <= 12), "das D ist unterstrichen", ": " + text$) : CheckText(Stroke(window, 20, 32, AUI::TestGet(hilfe, 1), AUI::TestGet(hilfe, 3)), "", "ohne & kein Unterstrich") : Shot() : CheckPixel(3, 16, #FillPressed, "markiert") : CheckQuad(AUI::TestMenu(7, 0), 5, "Hook und Meldung")
Press(#VK_RIGHT) : CheckState("Bearbeiten", "Pfeil rechts") : Press(#VK_RIGHT) : Press(#VK_RIGHT) : CheckState("Datei", "am Ende von vorn") : Press(#VK_LEFT) : CheckState("Hilfe", "Pfeil links") : Press(#VK_RETURN) : CheckState("Hilfe", "leeres Menü bleibt zu") : Press('X') : Press(#VK_F5) : CheckState("Hilfe", "andere Tasten") : Press(#VK_ESCAPE) : CheckState("-", "Escape verlässt sie") : CheckQuad(AUI::TestMenu(7, 0) + AUI::TestMenu(6, 0), 1, "danach keine Meldung und kein Unterstrich") : CheckText(Stroke(window, 20, 32, 0, 60), "", "er ist auch nicht mehr zu sehen")
Alt() : Press(#VK_LEFT) : Alt() : CheckState("-", "Alt noch einmal") : F10() : CheckState("Datei", "F10") : F10() : CheckState("-", "F10 noch einmal") : AltDown() : AltUp(#WM_KEYUP) : CheckState("Datei", "auch mit WM_KEYUP") : Press(#VK_TAB) : CheckState("-", "Tab verlässt sie") : CheckQuad(AUI::TestFocus(view), b, "und wechselt den Fokus nicht")
CheckQuad(Keys, 0, "Windows bekommt davon nichts zu sehen") : AltDown() : Post(#WM_SYSKEYDOWN, #VK_F4 + 1, 1 | 1 << 29) : AltUp() : CheckState("-", "Alt+F5 geht nicht in die Leiste") : AltDown() : Tap(window, 60, 260) : AltUp() : CheckState("-", "Alt mit einem Klick auch nicht") : CheckQuad(AUI::TestMenu(7, 0), 1, "keine Meldung bleibt") : Hold(0, 1) : F10() : CheckState("- | :-", "Umschalt+F10 öffnet das Kontextmenü des Felds") : Hold(0) : Press(#VK_ESCAPE) : Hold(0, 0, 1) : F10() : CheckState("-", "Strg+F10") : Hold(0) : Post(#WM_SYSKEYDOWN, #VK_F10, 1 | 1 << 29) : Post(#WM_SYSKEYUP, #VK_F10, 1 | 3 << 30) : CheckState("-", "Alt+F10")
AUI::ControlFocus(b) : Alt() : Tap(window, 60, 260) : CheckState("-", "ein Klick verlässt sie") : CheckQuad(AUI::TestFocus(view), c, "und gilt") : Alt() : Press('X') : Char("y") : Press(#VK_ESCAPE) : CheckText(AUI::ControlGetText(c), "", "ins Textfeld kommt davon nichts") : Pump() : Clicks = 0
instance = OpenLibrary(#PB_Any, "user32.dll") : Alt() : CallFunction(instance, "NotifyWinEvent", 3, window, 0, 0) : Pump() : CheckState("Datei", "die View selbst kommt nach vorn") : CallFunction(instance, "NotifyWinEvent", 3, WindowID(0), 0, 0) : Pump() : CheckState("-", "ein anderes Fenster kommt nach vorn") : AltDown() : CallFunction(instance, "NotifyWinEvent", 3, WindowID(0), 0, 0) : Pump() : AltUp() : CheckState("-", "Alt+Tab") : CheckQuad(AUI::TestMenu(7, 0), 1, "alles abbestellt")

; --- Alt+Buchstabe ---

AltKey('D') : CheckState("Datei | Datei:Neu", "Alt+D") : CheckText(PlaceOf(Pane(1)), "0,32", "darunter") : CheckQuad(AUI::TestMenu(7, 0), 7, "alle Hooks") : text$ = Stroke(Pane(1), 4, 4 + #Row, 36, 90) : Check(Bool(Val(StringField(text$, 1, ",")) <= 43 And Val(StringField(text$, 3, ",")) >= 7), "das N ist unterstrichen", ": " + text$) : Press(#VK_ESCAPE) : CheckState("Datei", "Escape geht zurück in die Leiste") : Press(#VK_ESCAPE) : CheckState("-", "und dann hinaus")
AltKey('H') : CheckState("Hilfe", "ohne & gilt der Anfang, das Menü ist leer") : Press('B') : CheckState("Bearbeiten | Bearbeiten:Kopieren", "in der Leiste genügt der Buchstabe") : AltDown() : CheckState("-", "Alt schließt alles") : AltUp() : CheckState("-", "und öffnet es nicht wieder")
AltDown() : Post(#WM_SYSKEYDOWN, 'D', 1 | 1 << 29) : Post(#WM_SYSKEYDOWN, 'D', 1 | 5 << 29) : CheckState("Datei | Datei:Neu", "gehalten") : Post(#WM_SYSKEYDOWN, 'E', 1 | 1 << 29) : CheckState("Datei | Datei:Exportieren | Exportieren:PNG", "Alt weiter gehalten, dann E") : Post(#WM_SYSKEYDOWN, 'P', 1 | 1 << 29) : AltUp(#WM_KEYUP) : CheckState("-", "und P") : CheckEvents(1, AUI::#Event_Click, png, "wählt")
Keys = 0 : SetFocus_(WindowID(0)) : AltKey('Q') : CheckState("-", "Alt+Q gibt es nicht") : Check(Keys, "Windows bekommt es") : AUI::ControlEnable(datei, #False) : AltKey('D') : CheckState("-", "gesperrt") : Alt() : CheckState("Bearbeiten", "Alt überspringt gesperrte") : Press(#VK_LEFT) : CheckState("Hilfe", "Pfeile auch") : Alt() : AUI::ControlEnable(datei, #True)
AltKey('B') : CheckState("Bearbeiten | Bearbeiten:Kopieren", "Fokus im Fenster von PureBasic") : Press(#VK_RETURN) : CheckState("-", "gewählt") : Pump() : Clicks = 0 : StringGadget(1, 10, #High + 10, 100, 20, "") : SetActiveGadget(1) : AltKey('D') : CheckState("Datei | Datei:Neu", "Fokus in einem Gadget") : Press('N') : CheckEvents(1, AUI::#Event_Click, neu, "der Buchstabe wählt") : CheckText(GetGadgetText(1), "", "das Gadget bekommt ihn nicht") : FreeGadget(1) : AUI::ControlFocus(b)
; Welche Leiste gemeint ist
second = AUI::MenuBarCreate(view, 0, 60, 200, 30) : a = AUI::MenuAddSub(second, "&Datei") : AUI::MenuAdd(a, "zweite") : d = AUI::MenuAddSub(second, "&Xtra") : AUI::MenuAdd(d, "extra") : AltKey('D') : CheckState("Datei | Datei:Neu", "bei zweien gilt die ältere") : Press(#VK_ESCAPE) : Alt() : AltKey('X') : CheckState("Xtra | Xtra:extra", "die andere ist auch erreichbar") : Alt() : AUI::ControlShow(bar, #False) : AltKey('D') : CheckState("Datei | Datei:zweite", "eine versteckte zählt nicht") : Alt() : AUI::ControlShow(bar, #True) : AUI::ObjectFree(second)
OpenTestWindow(1, 300, 200) : SetFocus_(WindowID(1)) : Alt() : CheckState("-", "in einem anderen Fenster gilt sie nicht") : AltKey('D') : CheckState("-", "Alt+D dort auch nicht") : m = AUI::ViewCreate(WindowID(1), 0, 0, 200, 100) : second = AUI::MenuBarCreate(m, 0, 0, 200, 30) : a = AUI::MenuAddSub(second, "&Datei") : AUI::MenuAdd(a, "anderes Fenster") : AltKey('D') : CheckState("Datei | Datei:anderes Fenster", "es hat eine eigene") : AUI::ObjectFree(m) : CheckState("-", "mit der View freigegeben") : CheckQuad(AUI::TestMenu(7, 0), 1, "der Hook bleibt für die erste") : CloseWindow(1) : AUI::ControlFocus(b) : ShowWindow_(window, #SW_HIDE) : SetFocus_(WindowID(0)) : Alt() : CheckState("-", "die View ist versteckt") : ShowWindow_(window, #SW_SHOWNA) : AUI::ControlFocus(b)

; --- Tasten in Menüs ---

AltKey('D') : Press(#VK_DOWN) : CheckState("Datei | Datei:Exportieren", "Pfeil runter") : Press(#VK_RIGHT) : CheckState("Datei | Datei:Exportieren | Exportieren:PNG", "Pfeil rechts öffnet") : Press(#VK_LEFT) : CheckState("Datei | Datei:Exportieren", "Pfeil links schließt") : Press(#VK_RETURN) : Press(#VK_END) : Press(#VK_RETURN) : CheckState("Datei | Datei:Exportieren | Exportieren:Mehr | Mehr:x", "drei Ebenen mit der Eingabetaste") : Press(#VK_ESCAPE) : CheckState("Datei | Datei:Exportieren | Exportieren:Mehr", "Escape schließt nur eine")
Press(#VK_UP) : Press(#VK_RIGHT) : CheckState("Bearbeiten | Bearbeiten:Kopieren", "Pfeil rechts ohne Untermenü geht zum nächsten Menü") : Press(#VK_LEFT) : CheckState("Datei | Datei:Neu", "Pfeil links zurück") : Press(#VK_LEFT) : CheckState("Hilfe", "zu einem leeren") : Press(#VK_LEFT) : CheckState("Bearbeiten", "dann nur in der Leiste") : Press(#VK_DOWN) : CheckState("Bearbeiten | Bearbeiten:Kopieren", "Pfeil runter öffnet") : Press(#VK_SPACE) : CheckState("-", "Leertaste") : Pump() : Clicks = 0
AltKey('D') : Char("p") : CheckState("Datei | Datei:Neu", "gibt es hier nicht") : Char("E") : CheckState("Datei | Datei:Exportieren | Exportieren:PNG", "ein Untermenü geht auf") : Char("m") : CheckState("Datei | Datei:Exportieren | Exportieren:Mehr | Mehr:x", "ohne & der Anfangsbuchstabe") : Press(#VK_ESCAPE) : Char("d") : CheckEvents(1, AUI::#Event_Click, pdf, "unterstrichen mitten im Wort") : CheckState("-", "alles zu")
AUI::ControlSetText(ende, "R && D") : AUI::ControlSetText(neu, "A & B&1") : AltKey('D') : UpdateWindow_(Pane(1)) : Char("1") : CheckEvents(1, AUI::#Event_Click, neu, "Ziffer, das einzelne & zählt nicht") : AltKey('D') : Char("r") : CheckEvents(1, AUI::#Event_Click, ende, "&& ist kein Buchstabe") : AUI::ControlSetText(ende, "E&xit") : AUI::ControlSetText(neu, "&Neu" + Chr(9) + "Strg+N")

Alt() : Press(#VK_UP) : CheckState("Datei | Datei:Neu", "Pfeil hoch öffnet") : Alt() : Alt() : Press(#VK_RETURN) : CheckState("Datei | Datei:Neu", "Eingabetaste öffnet") : Alt() : Alt() : Press(#VK_SPACE) : CheckState("Datei | Datei:Neu", "Leertaste öffnet") : Alt() : Char("d") : CheckState("-", "ein Buchstabe ohne Alt")
Alt() : AltDown() : AltDown(1) : AltUp() : CheckState("-", "Alt gehalten verlässt sie nur") : AltDown() : AUI::ControlShow(bar, #False) : AltUp(#WM_KEYUP) : CheckState("-", "die Leiste verschwindet, bevor Alt losgelassen ist") : SetFocus_(WindowID(0)) : Keys = 0 : AltDown() : CheckQuad(Keys, 1, "ohne sichtbare Leiste bekommt Windows Alt") : AltUp(#WM_KEYUP) : AUI::ControlShow(bar, #True) : SetFocus_(WindowID(0)) : Keys = 0 : AltDown() : AltDown(1) : AltUp() : CheckQuad(Keys, 0, "sonst nichts davon") : CheckState("Datei", "der Fokus steht im Fenster selbst")
PostMessage_(GetFocus_(), #WM_KEYDOWN, #VK_RIGHT, 1) : PeekMessage_(@message, 0, #WM_KEYDOWN, #WM_KEYDOWN, #PM_NOREMOVE) : CheckState("Datei", "nur angesehen gilt eine Taste noch nicht") : Pump(1) : CheckState("Bearbeiten", "danach genau einmal") : Alt() : AUI::ControlFocus(b)

; --- Maus ---

AUI::ControlFocus(b) : Tap(window, MidX(datei), 16) : CheckState("Datei | Datei:-", "Klick in die Leiste") : CheckQuad(AUI::TestMenu(6, 0), 0, "ohne Unterstriche") : CheckText(Stroke(Pane(1), 4, 4 + #Row, 36, 45), "", "ohne Unterstriche") : Tap(window, MidX(datei), 16) : CheckState("-", "noch ein Klick schließt") : CheckEvents(0, 0, 0, "Klicks in die Leiste") : CheckQuad(AUI::TestFocus(view), b, "der Fokus bleibt")
Tap(window, MidX(datei), 16) : MoveTo(window, bearbeiten) : CheckState("Bearbeiten | Bearbeiten:-", "die Maus wechselt das Menü") : MoveTo(window, hilfe) : CheckState("-", "auf ein leeres") : Tap(window, MidX(datei), 16) : Tap(window, MidX(bearbeiten), 16) : CheckState("Bearbeiten | Bearbeiten:-", "Klick auf den Nachbarn") : Tap(window, 60, 210) : CheckState("-", "Klick daneben") : CheckEvents(1, AUI::#Event_Click, b, "er gilt")
Alt() : MoveTo(window, hilfe) : CheckState("Hilfe", "in der Leiste nimmt die Maus die Markierung mit") : Alt() : AltKey('D') : SendMessage_(window, #WM_MOUSEMOVE, 0, MidX(bearbeiten) | 16 << 16) : CheckState("Bearbeiten | Bearbeiten:-", "nach der Tastatur") : Press(#VK_LEFT) : If GetCursorPos_(@message) = 0 : SendMessage_(window, #WM_MOUSEMOVE, 0, MidX(bearbeiten) | 16 << 16) : CheckState("Datei | Datei:Neu", "steht die Maus still, zählt sie nicht") : EndIf : Alt() ; auf dem normalen Desktop steht die echte Maus woanders
Tap(window, MidX(datei), 16) : MoveTo(Pane(1), export) : CheckState("Datei | Datei:Exportieren", "die Maus öffnet ein Untermenü nicht sofort") : CheckQuad(AUI::TestMenu(4, 1), 1, "sie wartet") : Wait(1) : CheckState("Datei | Datei:Exportieren | Exportieren:-", "nach der Wartezeit") : CheckQuad(AUI::TestMenu(4, 1), 0, "danach nicht mehr") : MoveTo(Pane(1), neu) : CheckState("Datei | Datei:Neu | Exportieren:-", "ein anderer: noch offen") : MoveTo(Pane(2), png) : CheckState("Datei | Datei:Exportieren | Exportieren:PNG", "schräg hinüber: der Weg stimmt wieder") : CheckQuad(AUI::TestMenu(4, 1), 0, "nichts wartet mehr")
MoveTo(Pane(1), neu) : Wait(1) : CheckState("Datei | Datei:Neu", "bleibt sie dort, schließt es sich") : MoveTo(Pane(1), export) : Press(#VK_UP) : CheckQuad(AUI::TestMenu(4, 1), 0, "eine Taste beendet das Warten") : SendMessage_(Pane(1), #WM_TIMER, 3, 0) : CheckState("Datei | Datei:Neu", "ein später Timer tut nichts") : MoveTo(Pane(1), export) : SendMessage_(Pane(1), #WM_MOUSELEAVE, 0, 0) : CheckState("Datei | Datei:-", "Maus hinaus") : CheckQuad(AUI::TestMenu(4, 1), 0, "auch dann wartet nichts")
MoveTo(Pane(1), export) : Wait(1) : SendMessage_(Pane(1), #WM_MOUSELEAVE, 0, 0) : CheckState("Datei | Datei:Exportieren | Exportieren:-", "der Eintrag eines offenen Untermenüs bleibt markiert") : MoveTo(Pane(2), mehr) : Wait(2) : Tap(Pane(3), 60, 15) : CheckState("-", "Klick in der dritten Ebene") : Pump() : Check(Bool(Clicks = 1), "ein Ereignis") : Clicks = 0
Tap(window, MidX(datei), 16) : MoveTo(Pane(1), export) : SendMessage_(Pane(1), #WM_LBUTTONDOWN, 0, MidX(export) | MidY(export) << 16) : CheckState("Datei | Datei:Exportieren | Exportieren:-", "schon das Drücken öffnet") : SendMessage_(Pane(1), #WM_LBUTTONUP, 0, MidX(export) | MidY(export) << 16) : Tap(window, 60, 260) : CheckState("-", "daneben") : Pump() : Clicks = 0
Tap(window, MidX(datei), 16) : Tap(Pane(1), MidX(export), MidY(export)) : CheckState("Datei | Datei:Exportieren | Exportieren:-", "ein Klick öffnet sofort") : Tap(Pane(1), MidX(export), MidY(export)) : CheckState("Datei | Datei:Exportieren | Exportieren:-", "ein zweiter schließt es nicht") : Tap(Pane(1), 60, 4 + 2 * #Row + 4) : CheckState("Datei | Datei:- | Exportieren:-", "auf der Trennlinie") : Tap(Pane(1), MidX(ende), MidY(ende)) : CheckState("-", "Klick im unteren Menü") : CheckEvents(1, AUI::#Event_Click, ende, "Klick im unteren Menü")
i = AUI::MenuBarCreate(view, 0, 400, 200, 30) : j = AUI::MenuAddSub(i, "Zweite") : AUI::MenuAdd(j, "y") : Shot() : Tap(window, MidX(datei), 16) : MoveTo(Pane(1), export) : Wait(1) : MoveTo(window, datei) : MoveTo(window, datei) : CheckQuad(Level(), 2, "die Maus auf demselben Menü der Leiste öffnet es nicht neu") : MoveTo(window, j) : CheckState("Datei | Datei:Exportieren | Exportieren:-", "eine andere Leiste übernimmt nicht") : Alt() : AUI::ObjectFree(i) : Pump() : Clicks = 0
; Drücken, ziehen, loslassen
SendMessage_(window, #WM_LBUTTONDOWN, 0, MidX(datei) | 16 << 16) : CheckState("Datei | Datei:-", "schon beim Drücken") : CheckQuad(GetCapture_(), 0, "die Maus bleibt frei") : SendMessage_(window, #WM_LBUTTONUP, 0, MidX(datei) | 16 << 16) : CheckState("Datei | Datei:-", "loslassen lässt es offen") : MoveTo(Pane(1), export) : Wait(1) : MoveTo(Pane(2), pdf) : SendMessage_(Pane(2), #WM_LBUTTONUP, 0, MidX(pdf) | MidY(pdf) << 16) : CheckEvents(1, AUI::#Event_Click, pdf, "gezogen und losgelassen")
SetDoubleClickTime_(500) : Tap(window, MidX(datei), 16) : Tap(window, MidX(datei), 16, #WM_RBUTTONDOWN) : CheckState("-", "rechte Taste schließt") : AUI::ControlEnable(png, #False) : AltKey('D') : Press('E') : CheckState("Datei | Datei:Exportieren | Exportieren:PDF", "der erste, der zu wählen ist") : MoveTo(Pane(2), png) : Tap(Pane(2), MidX(png), MidY(png)) : CheckState("Datei | Datei:Exportieren | Exportieren:-", "Klick auf einen gesperrten") : Alt() : AUI::ControlEnable(png, #True) : Pump() : Clicks = 0

m = AUI::MenuAdd(bearbeiten, "q&r&s") : AltKey('B') : Press('Q') : Press('S') : CheckState("Bearbeiten | Bearbeiten:Kopieren", "der Anfangsbuchstabe gilt nur ohne &, ein zweites & zählt nicht") : Press('R') : CheckEvents(1, AUI::#Event_Click, m, "der erste Buchstabe hinter &") : AUI::ObjectFree(m)

AltKey('D') : Hold(1) : Post(#WM_SYSKEYDOWN, 'N', 1 | 1 << 29 | 1 << 30) : CheckState("Datei | Datei:Neu", "ein gehaltener Buchstabe wählt nichts") : CheckEvents(0, 0, 0, "ein gehaltener Buchstabe") : Post(#WM_SYSKEYDOWN, 'N', 1 | 1 << 29) : Hold(0) : CheckEvents(1, AUI::#Event_Click, neu, "Alt+N im offenen Menü") : AltKey('D') : Hold(1) : Post(#WM_SYSKEYDOWN, #VK_F5, 1 | 1 << 29) : Hold(0) : CheckState("-", "Alt+F5 schließt")

; --- Lage der Untermenüs, Pfeil ---

AltKey('D') : Press('E') : GetWindowRect_(Pane(1), @box) : GetWindowRect_(Pane(2), @box2) : CheckQuad(box2\left, box\left + AUI::TestGet(export, 3), "rechts neben dem Eintrag") : CheckQuad(box2\top, box\top + #Row, "der erste Eintrag auf gleicher Höhe") : w = box\right - box\left : SendMessage_(Pane(1), #WM_MOUSELEAVE, 0, 0)
UpdateWindow_(Pane(1)) : Capture(Pane(1), w, box\bottom - box\top) : k = 0 : For y = 4 + #Row + 1 To 4 + 2 * #Row - 2 : For x = w - 24 To w - 8 : k + Bool(PeekL(*Image + (y * w + x) * 4) & $FF < $B0) : Next : Next : Check(Bool(k > 3), "ein Pfeil", ": " + Str(k)) : k = 0 : For y = 2 * #Row + 14 To 3 * #Row + 8 : For x = w - 24 To w - 8 : k + Bool(PeekL(*Image + (y * w + x) * 4) & $FF < $80) : Next : Next : CheckQuad(k, 0, "ohne Untermenü keiner") : Alt()
SystemParametersInfo_(#SPI_GETWORKAREA, 0, @work, 0) : GetWindowRect_(WindowID(0), @box) : SetWindowPos_(WindowID(0), 0, work\right - 250, work\bottom - 60, 0, 0, #SWP_NOSIZE | #SWP_NOACTIVATE | #SWP_NOZORDER) : AltKey('D') : Press('E') : GetWindowRect_(Pane(1), @box) : GetWindowRect_(Pane(2), @box2) : CheckQuad(box2\right, box\left + AUI::TestGet(export, 1), "am rechten Rand links daneben") : Check(Bool(box2\bottom <= work\bottom And box\bottom <= work\bottom), "unten nicht über den Rand", Edges(@box2)) : Alt() : SetWindowPos_(WindowID(0), 0, 40, 40, 0, 0, #SWP_NOSIZE | #SWP_NOACTIVATE | #SWP_NOZORDER)
AUI::TestSetDpi(view, 144) : AltKey('D') : Press('E') : GetWindowRect_(Pane(1), @box) : GetWindowRect_(Pane(2), @box2) : CheckQuad(box2\top, box\top + #Row * 3 / 2, "144 DPI") : CheckQuad(box2\bottom - box2\top, (8 + 3 * #Row) * 3 / 2, "auch das Untermenü ist größer") : AUI::TestSetDpi(view, 96) : CheckState("-", "der DPI-Wechsel schließt alles")

; --- Eingriffe des Programms ---

SendMessage_(window, #WM_MOUSELEAVE, 0, 0) : AltKey('D') : AUI::ControlSetText(bearbeiten, "&Bearbeiten") : AUI::ControlSetText(hilfe, "Hilfe!") : Pump() : CheckState("Datei | Datei:Neu", "ein anderes Menü der Leiste ändert sich") : AUI::ControlShow(hilfe, #False) : AUI::ControlShow(hilfe, #True) : CheckState("Datei | Datei:Neu", "wird versteckt und gezeigt") : AltKey('B') : AltKey('B') : AUI::ControlSetText(datei, "&Datei!") : Shot() : CheckState("-", "verschoben: das Menü säße an der alten Stelle") : AUI::ControlSetText(datei, "&Datei")
AltKey('D') : Press('E') : AUI::MenuAdd(export, "später") : AUI::ControlSetText(png, "&Bild") : AUI::ControlSetText(datei, "&Datei") : CheckState("Datei | Datei:Exportieren | Exportieren:Bild", "Texte ändern lässt es offen") : AUI::ControlEnable(export, #False) : CheckState("Datei | Datei:-", "gesperrt: sein Untermenü schließt sich") : AUI::ControlEnable(export, #True) : Press('E') : AUI::ObjectFree(export) : CheckState("Datei | Datei:-", "freigegeben") : CheckText(AUI::ControlGetText(png), "", "mit allem darin") : CheckQuad(AUI::MenuAdd(export, "x"), 0, "das Handle ist ungültig") : CheckError(AUI::#ErrorCode_InvalidHandle, "das Handle ist ungültig")
AUI::ControlShow(datei, #False) : CheckState("-", "versteckt") : AUI::ControlShow(datei, #True) : AltKey('D') : AUI::ControlEnable(datei, #False) : CheckState("-", "gesperrt") : AUI::ControlEnable(datei, #True) : AltKey('D') : AUI::ObjectFree(datei) : CheckState("-", "Menü freigegeben") : Shot() : CheckQuad(AUI::TestGet(bearbeiten, 1), 0, "das nächste rückt nach") : Alt() : AUI::ControlShow(bar, #False) : CheckState("-", "Leiste versteckt") : AUI::ControlShow(bar, #True) : Alt() : CheckState("Bearbeiten", "wieder da") : Alt() : CheckQuad(AUI::ControlEnable(bar, #False), 0, "eine Leiste lässt sich nicht sperren, nur ihre Menüs") : CheckError(AUI::#ErrorCode_WrongType, "Leiste sperren")
AltKey('B') : AUI::ObjectFree(bar) : CheckState("-", "offen freigegeben") : CheckQuad(AUI::TestMenu(7, 0), 0, "kein Hook bleibt") : Alt() : AltKey('B') : CheckState("-", "danach tut Alt nichts mehr") : CheckQuad(AUI::TestPopup(view, 4), Popups, "kein Fenster bleibt") : Pump() : Clicks = 0
; Kontextmenü mit Untermenü, dazu eine Leiste
menu = AUI::MenuCreate(view) : a = AUI::MenuAddSub(menu, "&Unter") : m = AUI::MenuAdd(a, "&Eins") : AUI::MenuAdd(menu, "&Zwei") : AUI::MenuShow(menu, b) : Press(#VK_LEFT) : Press(#VK_DOWN) : CheckState("- | :Unter", "Kontextmenü") : Press(#VK_RIGHT) : Press(#VK_RIGHT) : CheckState("- | :Unter | Unter:Eins", "Pfeil rechts am Ende") : Press(#VK_LEFT) : Press(#VK_LEFT) : CheckState("- | :Unter", "Pfeil links am Anfang")
bar = AUI::MenuBarCreate(view, 0, 0, #Wide, 32) : datei = AUI::MenuAddSub(bar, "&Datei") : AUI::MenuAdd(datei, "x") : Press(#VK_LEFT) : Press(#VK_ESCAPE) : CheckState("-", "ohne Verbindung zur Leiste") : AUI::MenuShow(menu, b) : MoveTo(window, datei) : CheckState("- | :-", "die Maus wechselt nicht dorthin") : AltDown() : AltUp() : CheckState("-", "Alt schließt nur") : Alt() : AUI::MenuShow(menu, b) : CheckState("- | :-", "MenuShow verlässt die Leiste") : Press(#VK_ESCAPE) : AUI::ObjectFree(menu) : CheckText(AUI::ControlGetText(m), "", "Untermenü mit freigegeben")
; In einem Scrollbereich und auf einer Seite
second = AUI::ScrollAreaCreate(view, 200, 100, 200, 100) : i = AUI::MenuBarCreate(second, 0, 50, 180, 30) : a = AUI::MenuAddSub(i, "&Unten") : AUI::MenuAdd(a, "y") : AUI::LabelCreate(second, 0, 300, 10, 10, "", 0) : AltKey('U') : CheckText(PlaceOf(Pane(1)), "200,180", "im Scrollbereich") : AUI::ControlSetValue(second, 40) : CheckState("-", "Scrollen schließt") : AltKey('U') : CheckText(PlaceOf(Pane(1)), "200,140", "gescrollt") : AUI::ObjectFree(second) : CheckState("-", "mit dem Bereich freigegeben")
second = AUI::TabsCreate(view, 200, 100, 200, 200) : a = AUI::TabsAdd(second, "A") : d = AUI::TabsAdd(second, "B") : i = AUI::MenuBarCreate(d, 0, 0, 180, 30) : j = AUI::MenuAddSub(i, "&Seite") : AUI::MenuAdd(j, "y") : AltKey('S') : CheckState("-", "auf der verborgenen Seite") : AUI::ControlSetValue(second, 1) : AltKey('S') : CheckState("Seite | Seite:y", "auf der sichtbaren") : AUI::ControlSetValue(second, 0) : CheckState("-", "die Seite wechselt") : AUI::ObjectFree(second)
; Tiefe
T(0) = AUI::MenuCreate(view) : For i = 1 To 31 : T(i) = AUI::MenuAddSub(T(i - 1), "e" + Str(i)) : Next : Check(T(31), "32 Menüs ineinander") : CheckQuad(AUI::MenuAddSub(T(31), "zu tief"), 0, "eines mehr") : CheckError(AUI::#ErrorCode_LayoutConflict, "eines mehr") : AUI::MenuAdd(T(31), "unten") : AUI::MenuShow(T(0), b) : Press(#VK_DOWN) : For i = 1 To 31 : Press(#VK_RIGHT) : Next : CheckQuad(Level(), 32, "alle offen") : Press(#VK_RETURN) : CheckQuad(Level(), 0, "gewählt") : AUI::MenuShow(T(0), b) : Press(#VK_DOWN) : For i = 1 To 31 : Press(#VK_RIGHT) : Next : AUI::ObjectFree(T(0)) : CheckQuad(Level(), 0, "offen freigegeben") : Pump() : Clicks = 0
; Bild und Häkchen vor einem Untermenü, dunkel
red = AUISvg::Parse("<svg width='16' height='16'><rect width='16' height='16' fill='#f00'/></svg>") : a = AUI::MenuAddSub(datei, "Bild") : AUI::MenuAdd(a, "z") : AUI::ControlSetPicture(a, red) : AltKey('D') : UpdateWindow_(Pane(1)) : GetClientRect_(Pane(1), @box) : Capture(Pane(1), box\right, box\bottom) : k = 0 : For i = 0 To box\right * box\bottom - 1 : k + Bool(PeekL(*Image + i * 4) & $FFFFFF = $FF0000) : Next : CheckQuad(k, 256, "Bild vor einem Untermenü") : Alt() : AUI::ThemeSet(AUI::#Theme_Dark) : Alt() : text$ = "" : UpdateWindow_(window) : Capture(window, #Wide, #High) : CheckPixel(3, 16, $27506B, "dunkles Design") : Alt() : AUI::ThemeSet(AUI::#Theme_Light) : AUI::ObjectFree(bar) : Pump() : Clicks = 0

; --- Zufällige Eingaben gegen das Modell ---

RandomSeed(#SEED) : ok = #True
For j = 1 To #ROUNDS
  bar = AUI::MenuBarCreate(view, 0, 0, #Wide, 32) : Count = 0 : Mark = 0 : Depth = 0 : detail$ = ""
  For i = 1 To Random(5, 1) : AddNode(#Root, 2) : Next : c = Count : For i = 1 To 45 : k = Random(Count, 1) : If N(k)\sub : l = 0 : m = k : While m : m = N(m)\parent : l + 1 : Wend : If l < 5 : AddNode(k, Random(Random(2, 1))) : EndIf : EndIf : Next
  For i = 1 To Count : If N(i)\line = 0 : If Random(6) = 0 : N(i)\enabled = 0 : AUI::ControlEnable(N(i)\handle, 0) : ElseIf Random(8) = 0 : N(i)\visible = 0 : AUI::ControlShow(N(i)\handle, 0) : EndIf : EndIf : Next
  Pump() : Clicks = 0
  For i = 1 To 260
    before$ = Expected() : Chosen = 0 : k = Random(19) : l = 0 : m = 0
    If Mark = 0 And Depth = 0 And k > 3 : k = Random(3) : EndIf
    Select k
      Case 0 : Alt() : If Depth Or Mark : Depth = 0 : Mark = 0 : Else : Mark = NextOf(#Root, 0) : EndIf
      Case 1 : m = 'a' + Random(6) : AltKey(m - 32) : Depth = 0 : Mark = 0 : l = Match(#Root, 0, m, @x) : If l : OpenBar(l, 1) : EndIf
      Case 2, 3 : l = Random(c, 1) ; Klick in die Leiste
        If N(l)\visible : Tap(window, MidX(N(l)\handle), 16) : If Depth And l = Mark : Depth = 0 : Mark = 0 : Else : Depth = 0 : Mark = 0 : If Usable(l) : OpenBar(l, 0) : EndIf : EndIf : EndIf
      Case 4 : l = Random(c, 1) : If N(l)\visible : MoveTo(window, N(l)\handle) : If Mark And l <> Mark And Usable(l) : If Depth : OpenBar(l, 0) : Else : Mark = l : EndIf : EndIf : EndIf
      Case 5 To 8 ; Maus auf einen Eintrag, manchmal bleibt sie, manchmal klickt sie
        If Depth
          l = Random(Depth, 1) : m = Random(Count, 1) : For x = 1 To Count : m + 1 : If m > Count : m = 1 : EndIf : If N(m)\parent = Open(l) And N(m)\visible : Break : EndIf : Next
          MoveTo(Pane(l), N(m)\handle) : For x = 1 To l - 1 : Hover(x) = Open(x + 1) : Next : Hover(l) = 0 : If Usable(m) : Hover(l) = m : EndIf
          If k = 6 : Wait(l) : If Depth > l And Open(l + 1) <> Hover(l) : Depth = l : EndIf : If Depth = l And Hover(l) And N(Hover(l))\sub : OpenSub(l, m, 0) : EndIf
          ElseIf k > 6 : Tap(Pane(l), MidX(N(m)\handle), MidY(N(m)\handle)) : If Usable(m) : If N(m)\sub : OpenSub(l, m, 0) : Else : Choose(m) : EndIf : EndIf : EndIf
          If Depth And Random(2) = 0 : x = Random(Depth, 1) : SendMessage_(Pane(x), #WM_MOUSELEAVE, 0, 0) : Hover(x) = 0 : If x < Depth : Hover(x) = Open(x + 1) : EndIf : EndIf
        EndIf
      Case 9 : m = 'a' + Random(6) : Char(Chr(m)) : ModelChar(m)
      Default : m = PeekI(?Keys + Random(9) * 8) : Press(m) : ModelKey(m)
    EndSelect
    Pump(1) : detail$ = "" : If State() <> Expected() : detail$ = State() + " statt " + Expected() : EndIf
    If Clicks <> Bool(Chosen) Or (Chosen And ClickHandle <> N(Chosen)\handle) : detail$ + ", " + Str(Clicks) + " Ereignisse von " + Plain(ClickHandle) : EndIf : Clicks = 0
    x = 1 + 6 * Bool(Depth) : If Mark And Depth = 0 : x = 5 : EndIf : If AUI::TestMenu(7, 0) <> x : detail$ + ", Hooks " + Str(AUI::TestMenu(7, 0)) : EndIf
    If AUI::TestPopup(view, 5) Or GetCapture_() : detail$ + ", Tooltip oder Maus gebunden" : EndIf : For x = 1 To Depth : If IsWindowVisible_(Pane(x)) = 0 : detail$ + ", Ebene " + Str(x) + " ist nicht zu sehen" : EndIf : If Random(9) = 0 : UpdateWindow_(Pane(x)) : EndIf : Next
    If detail$ : detail$ = ": Runde " + Str(j) + ", Schritt " + Str(i) + ", Art " + Str(k) + ", " + Str(l) + ", " + Str(m) + ", vorher " + before$ + ": " + detail$ : ok = #False : Break 2 : EndIf
  Next
  AUI::ObjectFree(bar) : CheckQuad(AUI::TestPopup(view, 4) - Popups + Level() + AUI::TestMenu(7, 0), 0, "Runde " + Str(j) + " freigegeben")
Next
Check(ok, Str(#ROUNDS * 260) + " zufällige Eingaben gleich Modell", detail$) : If ok = 0 : AUI::ObjectFree(bar) : EndIf : Pump() : Clicks = 0

; --- Speichermangel, Lecks ---

ok = #True
For i = 1 To 60
  bar = AUI::MenuBarCreate(view, 0, 0, #Wide, 32) : datei = AUI::MenuAddSub(bar, "&Datei") : export = AUI::MenuAddSub(datei, "&Unter") : AUI::MenuAdd(export, "&x") : l = AUI::TestCounter(0) : AUI::TestFailAlloc(i) : a = AUI::MenuAddSub(datei, "&neu") : AUI::TestFailAlloc(0)
  If a = 0 : If AUI::TestCounter(0) <> l : ok = #False : EndIf : If AUI::LastError() <> AUI::#ErrorCode_OutOfMemory : ok = #False : EndIf : EndIf
  AUI::TestFailAlloc(i) : m = AUI::MenuBarCreate(view, 0, 100, 50, 20) : AltKey('D') : Press('U') : UpdateWindow_(window) : For k = 1 To Level() : UpdateWindow_(Pane(k)) : Next : Press(#VK_RETURN) : AUI::TestFailAlloc(0) : If AUI::TestCounter(0) < l : ok = #False : EndIf
  If m : AUI::ObjectFree(m) : EndIf : Alt() : AUI::ObjectFree(bar)
Next : Check(ok, "Speichermangel an 60 Stellen") : Pump() : Clicks = 0
bar = AUI::MenuBarCreate(view, 0, 0, #Wide, 32) : datei = AUI::MenuAddSub(bar, "&Datei") : AUI::MenuAdd(datei, "&x") : Shot() : AltKey('D') : CheckState("Datei | Datei:x", "danach geht alles") : Alt()
For i = 1 To 60 : a = AUI::MenuAddSub(datei, "&Unter") : AUI::MenuAdd(a, "&y" + Chr(9) + "F2") : AltKey('D') : Press('U') : For k = 1 To Level() : UpdateWindow_(Pane(k)) : Next : AUI::ObjectFree(a) : Alt() : If i = 1 : l = AUI::TestCounter(0) : EndIf : Next : CheckQuad(AUI::TestCounter(0), l, "60 Untermenüs angelegt, gezeichnet und freigegeben") : UnhookWindowsHookEx_(hook)
AltKey('D') : AUI::ObjectFree(view) : CheckQuad(Level() + AUI::TestMenu(7, 0), 0, "mit der View ist alles weg") : AUI::ObjectFree(red) : CheckQuad(AUI::Shutdown(), 0, "Shutdown: kein Leck")

CheckAllFunctions("Font,Animation,Drop,Drag,TabsCount,TabsGet,TabsMove,TabsSet,TabsEnable,Custom,Paint,Path,Outline,Group,NumberField,Knob,Option,Board,Image,Picture,ErrorSet,Test,Column,Layout,Version,Event,View,Label,Checkbox,Switch,Slider,Progress,Control,TextField,Theme,Combo,List,TabsCount,Table,ScrollAreaSetHorizontal,Editor")
TestEnd()

DataSection
  Keys:
  Data.i #VK_DOWN, #VK_DOWN, #VK_UP, #VK_HOME, #VK_END, #VK_RIGHT, #VK_RIGHT, #VK_LEFT, #VK_RETURN, #VK_ESCAPE
EndDataSection
