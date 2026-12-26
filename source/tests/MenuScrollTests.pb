; MenuScrollTests.pb - prüft Menüs, die höher sind als der Bildschirm
;
; Tasten und Mausrad gehen durch die Warteschlange, nur so laufen sie durch den Hook. Ein Modell in PureBasic
; rechnet bei zufälligen Eingaben Markierung und Stelle mit. Alles andere an Menüs prüfen PopupTests.pb und
; MenuTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

CompilerIf Not Defined(ROUNDS, #PB_Constant)
  #ROUNDS = 12
CompilerEndIf
CompilerIf Not Defined(SEED, #PB_Constant)
  #SEED = 20261224
CompilerEndIf

#Row = 28 : #LineHigh = 9 : #Frame = 4 : #Band = 20

Global menu, Work.RECT, High, KeepTimer ; High = Höhe der Arbeitsfläche

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

Procedure Level() : ProcedureReturn AUI::TestMenu(0, 0) : EndProcedure
Procedure Pane(level = 1) : ProcedureReturn AUI::TestMenu(3, level) : EndProcedure
Procedure Marked(level = 1) : ProcedureReturn AUI::TestMenu(2, level) : EndProcedure
Procedure Strip() : ProcedureReturn AUI::TestMenu(8, 0) : EndProcedure
Procedure RollTo() : ProcedureReturn AUI::TestMenu(9, 0) : EndProcedure
Procedure RollEnd() : ProcedureReturn AUI::TestMenu(10, 0) : EndProcedure
Procedure Rolling() : ProcedureReturn AUI::TestMenu(11, 0) : EndProcedure
Procedure.s Name(handle) : If handle = 0 : ProcedureReturn "-" : EndIf : ProcedureReturn AUI::ControlGetText(handle) : EndProcedure

Procedure Press(key) : PostMessage_(GetFocus_(), #WM_KEYDOWN, key, 1) : Pump(1) : EndProcedure
Procedure Char(text$) : PostMessage_(GetFocus_(), #WM_CHAR, Asc(text$), 1) : Pump(1) : EndProcedure
Procedure MidY(handle) : ProcedureReturn (AUI::TestGet(handle, 2) + AUI::TestGet(handle, 4)) / 2 : EndProcedure

; Bewegt die Maus im Menü, bei jedem Mal an eine etwas andere Stelle
Procedure Move(y, level = 1)
  Static turn : turn ! 1 : SendMessage_(Pane(level), #WM_MOUSEMOVE, 0, (50 + turn) | (y & $FFFF) << 16)
EndProcedure

Procedure Tap(y, level = 1)
  Protected hwnd = Pane(level) : PostMessage_(hwnd, #WM_LBUTTONDOWN, 0, 50 | (y & $FFFF) << 16) : PostMessage_(hwnd, #WM_LBUTTONUP, 0, 50 | (y & $FFFF) << 16) : Pump(1)
EndProcedure

Procedure Tick(level = 1) : SendMessage_(Pane(level), #WM_TIMER, 4, 0) : EndProcedure

Procedure Wheel(hwnd, delta, x, y, keys = 0)
  Protected point.POINT : point\x = x : point\y = y : ClientToScreen_(hwnd, @point)
  PostMessage_(hwnd, #WM_MOUSEWHEEL, (delta & $FFFF) << 16 | keys, (point\x & $FFFF) | (point\y & $FFFF) << 16) : Pump(1)
EndProcedure

; Ist ein Eintrag ganz zwischen den Pfeilen zu sehen?
Procedure InView(handle, level = 1)
  Protected box.RECT, s = Strip() : GetClientRect_(Pane(level), @box)
  ProcedureReturn Bool(AUI::TestGet(handle, 2) >= s And AUI::TestGet(handle, 4) <= box\bottom - s)
EndProcedure

; Dunkelster Punkt in einem Teil des Menüs
Procedure Darkest(hwnd, top, bottom)
  Protected box.RECT, x, y, result = 255 : UpdateWindow_(hwnd) : GetClientRect_(hwnd, @box) : If box\bottom > #H : box\bottom = #H : EndIf : If bottom > box\bottom : bottom = box\bottom : EndIf
  Capture(hwnd, box\right, box\bottom) : For y = top To bottom - 1 : For x = 2 To box\right - 3 : If PeekL(*Image + (y * box\right + x) * 4) & $FF < result : result = PeekL(*Image + (y * box\right + x) * 4) & $FF : EndIf : Next : Next : ProcedureReturn result
EndProcedure

; Wie Darkest(), aber für den unteren Rand: Das Bild reicht nicht so weit
Procedure DarkestBelow(hwnd, count)
  Protected box.RECT, x, y, c, result = 255, dc : UpdateWindow_(hwnd) : GetClientRect_(hwnd, @box) : dc = GetDC_(hwnd)
  For y = box\bottom - count To box\bottom - 3 : For x = box\right / 2 - 12 To box\right / 2 + 12 : c = Red(GetPixel_(dc, x, y)) : If c < result : result = c : EndIf : Next : Next : ReleaseDC_(hwnd, dc) : ProcedureReturn result
EndProcedure

; Die echte Maus ist nie im Fenster, siehe PopupTests.pb. Der Timer läuft nur, wenn der Test es will
Procedure NoLeave(code, removed, *message.MSG)
  If code = 0 And (*message\message = #WM_MOUSELEAVE Or (*message\message = #WM_TIMER And *message\wParam = 4 And KeepTimer = 0)) : *message\message = #WM_NULL : EndIf
  ProcedureReturn CallNextHookEx_(0, code, removed, *message)
EndProcedure

Define a, b, c, i, j, k, m, n, r, x, y, ok, detail$, text$, count, mark, visible, last, sub, longsub, bar, head, before, start, box.RECT, box2.RECT, hook, delta, moved
Define Dim H(400), Dim Kind(400), Dim Top(400)
AUI::Init() : OpenTestWindow(0, #W, #H) : hook = SetWindowsHookEx_(#WH_GETMESSAGE, @NoLeave(), 0, GetCurrentThreadId_())
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96) : Pump()
SystemParametersInfo_(#SPI_GETWORKAREA, 0, @Work, 0) : High = Work\bottom - Work\top
b = AUI::ButtonCreate(view, 50, 50, 100, 30, "B") : AUI::ControlFocus(b)

; --- Ab wann es scrollt ---

n = (High - 2 * #Frame) / #Row : menu = AUI::MenuCreate(view) : For i = 1 To n : H(i) = AUI::MenuAdd(menu, "E" + i) : Next
AUI::MenuShow(menu, b) : GetWindowRect_(Pane(), @box) : CheckQuad(box\bottom - box\top, 2 * #Frame + n * #Row, "passt gerade noch: volle Höhe") : CheckQuad(Strip(), 0, "keine Pfeile") : CheckQuad(AUI::TestGet(H(1), 2), #Frame, "der erste ganz oben") : Move(6) : CheckText(Name(Marked()), "E1", "Maus ganz oben") : Wheel(Pane(), -120, 50, 100) : CheckQuad(AUI::TestGet(H(1), 2), #Frame, "das Mausrad bewegt nichts") : Press(#VK_ESCAPE)
H(n + 1) = AUI::MenuAdd(menu, "E" + Str(n + 1)) : AUI::MenuShow(menu, b) : GetWindowRect_(Pane(), @box) : Check(Bool(box\top = Work\top And box\bottom = Work\bottom), "einer mehr: so hoch wie der Bildschirm", Edges(@box)) : CheckQuad(Strip(), #Band, "mit Pfeilen") : CheckQuad(RollEnd(), (n + 1) * #Row - High + 2 * #Band, "so weit geht es") : CheckQuad(AUI::TestGet(H(1), 2), #Band, "der erste unter dem Pfeil") : Press(#VK_ESCAPE) : CheckQuad(Level(), 0, "Escape schließt")
AUI::ControlShow(H(3), #False) : AUI::MenuShow(menu, b) : CheckQuad(Strip(), 0, "ein versteckter zählt nicht mit") : Press(#VK_ESCAPE) : AUI::ControlShow(H(3), #True) : AUI::ObjectFree(menu) : CheckEvents(0, 0, 0, "kein Ereignis")

; --- Tastatur: jeder Eintrag ---

count = 120 : menu = AUI::MenuCreate(view)
For i = 1 To count : If i % 17 = 0 : H(i) = AUI::MenuAdd(menu, "") : Kind(i) = 1 : Else : H(i) = AUI::MenuAdd(menu, "E" + i) : Kind(i) = 0 : EndIf : Next
AUI::MenuShow(menu, b) : x = Darkest(Pane(), 2, #Band) : Check(Bool(x > $A8 And x < $E0), "oben: gesperrter Pfeil", ": " + Hex(x)) : Check(Bool(DarkestBelow(Pane(), #Band) < $90), "unten: schwarzer Pfeil", ": " + Hex(DarkestBelow(Pane(), #Band)))
ok = #True : detail$ = "" : For i = 1 To count : If Kind(i) = 0 : Press(#VK_DOWN) : If Marked() <> H(i) Or InView(H(i)) = 0 : ok = #False : detail$ + " " + Str(i) : EndIf : EndIf : Next : Check(ok, "Pfeil runter: jeder Eintrag kommt ins Bild", detail$) : CheckQuad(RollTo(), RollEnd(), "am letzten ist Schluss") : Check(Bool(Darkest(Pane(), 2, #Band) < $90), "oben: jetzt schwarz") : x = DarkestBelow(Pane(), #Band) : Check(Bool(x > $A8 And x < $E0), "unten: jetzt gesperrt", ": " + Hex(x))
Press(#VK_DOWN) : CheckText(Name(Marked()) + " " + Str(RollTo()), "E1 0", "danach von vorn") : ok = #True : detail$ = "" : For i = count To 1 Step -1 : If Kind(i) = 0 : Press(#VK_UP) : If Marked() <> H(i) Or InView(H(i)) = 0 : ok = #False : detail$ + " " + Str(i) : EndIf : EndIf : Next : Check(ok, "Pfeil hoch: auch", detail$) : CheckQuad(RollTo(), 0, "wieder oben")
Press(#VK_END) : CheckText(Name(Marked()), "E" + count, "Ende") : CheckQuad(RollTo(), RollEnd(), "Ende") : Press(#VK_HOME) : CheckText(Name(Marked()) + " " + Str(RollTo()), "E1 0", "Pos1") : Press(#VK_UP) : CheckQuad(Marked(), H(count), "Pfeil hoch vom ersten") : Press(#VK_RETURN) : CheckEvents(1, AUI::#Event_Click, H(count), "die Eingabetaste wählt") : CheckQuad(Level(), 0, "und schließt")
AUI::MenuShow(menu, b) : CheckQuad(RollTo(), 0, "neu geöffnet beginnt es oben") : AUI::ControlSetText(H(90), "Z&x") : AUI::ControlSetText(H(100), "Y&x") : Char("x") : Check(Bool(Marked() = H(90) And InView(H(90))), "ein Buchstabe holt den Eintrag ins Bild") : Char("x") : Check(Bool(Marked() = H(100) And InView(H(100))), "und den nächsten") : AUI::ControlSetText(H(100), "E100") : Char("x") : CheckEvents(1, AUI::#Event_Click, H(90), "der einzige wählt") : AUI::ControlSetText(H(90), "E90")

; --- Maus: Pfeile ---

AUI::MenuShow(menu, b) : GetClientRect_(Pane(), @box) : y = box\bottom - 5 : Move(5) : CheckQuad(Marked(), 0, "auf dem oberen Pfeil ist nichts markiert") : CheckQuad(Rolling(), 0, "oben geht es nicht weiter") : Move(y) : CheckQuad(Marked(), 0, "auf dem unteren auch nicht") : CheckQuad(Rolling(), 1, "er scrollt") : CheckQuad(RollTo(), 0, "aber nicht sofort") : Tick() : CheckQuad(RollTo(), #Row, "eine Zeile") : Tick() : CheckQuad(RollTo(), 2 * #Row, "noch eine")
Tap(y) : CheckQuad(Level(), 1, "ein Klick auf den Pfeil schließt nichts") : CheckEvents(0, 0, 0, "und wählt nichts") : CheckQuad(Rolling(), 1, "es geht weiter") : Move(200) : CheckQuad(Rolling(), 0, "von ihm herunter ist Schluss") : Check(Marked(), "dort ist wieder etwas markiert") : r = RollTo() : Tick() : CheckQuad(RollTo(), r, "ein später Timer tut nichts")
Move(5) : CheckQuad(Rolling(), 1, "jetzt geht es auch nach oben") : Tick() : CheckQuad(RollTo(), r - #Row, "eine Zeile hinauf") : SendMessage_(Pane(), #WM_MOUSELEAVE, 0, 0) : CheckQuad(Rolling(), 0, "Maus hinaus") : Move(5) : Press(#VK_DOWN) : CheckQuad(Rolling(), 0, "eine Taste beendet es") : Move(5) : For i = 1 To 5 : Tick() : Next : CheckQuad(RollTo(), 0, "oben angekommen") : CheckQuad(Rolling(), 0, "da hört es auf")
Move(y) : i = 0 : While Rolling() And i < 1000 : Tick() : i + 1 : Wend : CheckQuad(RollTo(), RollEnd(), "unten angekommen") : CheckQuad(Marked(), 0, "nichts markiert") : Move(5) : CheckQuad(Rolling(), 1, "wieder hinauf") : x = Pane() : Press(#VK_ESCAPE) : CheckQuad(KillTimer_(x, 4), 0, "geschlossen läuft kein Timer mehr")
; Jeder Eintrag lässt sich mit der Maus wählen
ok = #True : detail$ = "" : For i = 1 To count : If Kind(i) = 0
  AUI::MenuShow(menu, b) : Move(y) : While InView(H(i)) = 0 And Rolling() : Tick() : Wend : Move(MidY(H(i))) : If Marked() <> H(i) : ok = #False : detail$ + " " + Str(i) : EndIf : Tap(MidY(H(i))) : If Clicks <> 1 Or ClickHandle <> H(i) Or Level() : ok = #False : detail$ + " " + Str(i) + "!" : EndIf : Clicks = 0 : EndIf : Next : Check(ok, "die Maus erreicht jeden Eintrag", detail$)
; Wer teilweise unter einem Pfeil liegt, ist nur daneben zu treffen
AUI::MenuShow(menu, b) : Move(y) : Tick() : Wheel(Pane(), 0, 50, 100) : Move(#Band + 1) : CheckQuad(Marked(), H(2), "der zweite steht unter dem Pfeil") : Press(#VK_END) : Press(#VK_UP) : k = 0 : For i = 1 To count : If AUI::TestGet(H(i), 2) < #Band And AUI::TestGet(H(i), 4) > #Band And Kind(i) = 0 : k = i : EndIf : Next
If k : Move(#Band - 1) : CheckQuad(Marked(), 0, "auf dem Pfeil") : Move(#Band) : CheckQuad(Marked(), H(k), "direkt daneben") : UpdateWindow_(Pane()) : EndIf : Press(#VK_ESCAPE)
; Von selbst, mit dem echten Timer
KeepTimer = 1 : AUI::MenuShow(menu, b) : Move(y) : start = ElapsedMilliseconds() : Repeat : Pump(1) : Delay(5) : Until RollTo() >= 4 * #Row Or ElapsedMilliseconds() - start > 3000 : Check(Bool(RollTo() >= 4 * #Row), "der Timer scrollt von selbst") : Move(200) : r = RollTo() : start = ElapsedMilliseconds() : Repeat : Pump(1) : Delay(5) : Until ElapsedMilliseconds() - start > 200 : CheckQuad(RollTo(), r, "und hört auf") : Move(y) : Press(#VK_ESCAPE) : KeepTimer = 0 : CheckQuad(Level(), 0, "beim Scrollen geschlossen") : Pump()

; --- Mausrad ---

SystemParametersInfo_(#SPI_GETWHEELSCROLLLINES, 0, @k, 0) : AUI::MenuShow(menu, b) : Move(200) : n = Marked() : Wheel(Pane(), -120, 50, 200) : If k > 0 : CheckQuad(RollTo(), k * #Row, "eine Raste") : EndIf : Check(Bool(Marked() <> n), "unter der Maus liegt ein anderer") : i = Marked() : Check(Bool(i = 0 Or (AUI::TestGet(i, 2) <= 200 And AUI::TestGet(i, 4) > 200)), "und der ist markiert")
Wheel(Pane(), 120 * 200, 50, 200) : CheckQuad(RollTo(), 0, "ganz nach oben") : Wheel(Pane(), -120 * 200, 50, 200) : CheckQuad(RollTo(), RollEnd(), "ganz nach unten") : r = RollTo() : Wheel(Pane(), 120, 50, 200, #MK_CONTROL) : CheckQuad(RollTo(), r, "mit Strg nicht") : Wheel(window, 120, 500, 300) : CheckQuad(Level(), 1, "daneben bleibt es offen") : Press(#VK_ESCAPE)
AUI::MenuShow(menu, b) : Wheel(Pane(), -60, 50, 200) : Wheel(Pane(), -60, 50, 200) : If k > 0 : CheckQuad(RollTo(), k * #Row, "zwei halbe Rasten") : EndIf : SendMessage_(Pane(), #WM_MOUSEHWHEEL, 120 << 16, 50 | 200 << 16) : If k > 0 : CheckQuad(RollTo(), k * #Row, "waagerecht nicht") : EndIf : Press(#VK_ESCAPE)

; --- Untermenüs ---

sub = AUI::MenuAddSub(menu, "Unter") : For i = 1 To 3 : AUI::MenuAdd(sub, "u" + i) : Next : longsub = AUI::MenuAddSub(menu, "Lang") : For i = 1 To 70 : a = AUI::MenuAdd(longsub, "l" + i) : Next
AUI::MenuShow(menu, b) : Press(#VK_END) : Press(#VK_UP) : Press(#VK_RIGHT) : CheckQuad(Level(), 2, "Untermenü ganz unten") : CheckQuad(Strip(), 0, "es selbst ist kurz") : GetWindowRect_(Pane(1), @box) : GetWindowRect_(Pane(2), @box2) : Check(Bool(box2\left = box\left + AUI::TestGet(sub, 3) And box2\bottom <= Work\bottom And box2\bottom > Work\bottom - 5 * #Row), "neben seinem Eintrag", Edges(@box2))
Wheel(Pane(1), 120, 50, 200) : CheckQuad(Level(), 1, "Mausrad über dem Menü darunter: es schließt sich") : Check(Bool(RollTo() < RollEnd()), "und das Menü scrollt") : Press(#VK_END) : Press(#VK_RIGHT) : CheckQuad(Level(), 2, "langes Untermenü") : CheckQuad(Strip(), #Band, "es scrollt auch") : GetWindowRect_(Pane(2), @box2) : Check(Bool(box2\top = Work\top And box2\bottom = Work\bottom), "so hoch wie der Bildschirm", Edges(@box2)) : Press(#VK_END) : CheckQuad(Marked(2), a, "sein letzter") : Check(InView(a, 2), "ist zu sehen") : Press(#VK_LEFT) : Check(Bool(Level() = 1 And Marked() = longsub And InView(longsub)), "zurück steht das erste noch dort")
Move(MidY(longsub)) : Tap(MidY(longsub)) : CheckQuad(Level(), 2, "mit der Maus geöffnet") : CheckQuad(RollTo(), 0, "es beginnt oben") : GetClientRect_(Pane(1), @box) : Move(5, 1) : Check(Bool(Level() = 2), "die Maus auf dem Pfeil des ersten") : Tick(1) : CheckQuad(Level(), 1, "Scrollen schließt das Untermenü") : Press(#VK_ESCAPE)
AUI::MenuShow(menu, b) : Move(y) : Tick() : AUI::ObjectFree(longsub) : AUI::ObjectFree(sub) : AUI::ControlEnable(H(60), #False) : CheckQuad(Level(), 1, "Eingriffe lassen es offen") : AUI::ControlEnable(H(60), #True) : AUI::ObjectFree(H(count)) : Press(#VK_END) : CheckQuad(Marked(), H(count - 1 - Kind(count - 1)), "der letzte freigegeben") : UpdateWindow_(Pane()) : Move(5) : AUI::ObjectFree(menu) : CheckQuad(Level(), 0, "beim Scrollen freigegeben") : Pump() : Clicks = 0
; Menüleiste
bar = AUI::MenuBarCreate(view, 0, 100, 300, 30) : head = AUI::MenuAddSub(bar, "&Lang") : For i = 1 To 90 : a = AUI::MenuAdd(head, "&" + Chr('a' + i % 26) + i) : Next : Shot() : PostMessage_(window, #WM_LBUTTONDOWN, 0, 15 | 115 << 16) : PostMessage_(window, #WM_LBUTTONUP, 0, 15 | 115 << 16) : Pump(1) : CheckQuad(Level(), 1, "aus der Leiste") : CheckQuad(Strip(), #Band, "aus der Leiste") : Press(#VK_END) : Press(#VK_RETURN) : CheckEvents(1, AUI::#Event_Click, a, "aus der Leiste") : AUI::ObjectFree(bar)

; --- Andere Skalierungen ---

For j = 120 To 240 Step 24
  AUI::TestSetDpi(view, j) : menu = AUI::MenuCreate(view) : For i = 1 To 80 : H(i) = AUI::MenuAdd(menu, "E" + i) : Next : AUI::MenuShow(menu, b) : GetWindowRect_(Pane(), @box) : ok = Bool(box\bottom - box\top = High And Strip() = MulDiv_(#Band, j, 96) And AUI::TestGet(H(1), 2) = Strip()) : UpdateWindow_(Pane())
  For i = 1 To 80 : Press(#VK_DOWN) : If Marked() <> H(i) Or InView(H(i)) = 0 : ok = #False : EndIf : Next : If AUI::TestGet(H(80), 4) <> High - Strip() : ok = #False : EndIf : Check(ok, Str(j) + " DPI") : AUI::ObjectFree(menu)
Next : AUI::TestSetDpi(view, 96) : Pump()

; --- Zufällige Eingaben gegen das Modell ---

; Eine Zeile, die an dieser Stelle liegt und zu wählen ist, sonst 0
Procedure ItemAt(Array Top(1), Array Kind(1), count, roll, y)
  Protected i : If y < #Band Or y >= High - #Band : ProcedureReturn 0 : EndIf
  For i = 1 To count : If y - #Band + roll >= Top(i) And y - #Band + roll < Top(i + 1) : ProcedureReturn i * Bool(Kind(i) = 0) : EndIf : Next
EndProcedure

RandomSeed(#SEED) : ok = #True : detail$ = "" : SystemParametersInfo_(#SPI_GETWHEELSCROLLLINES, 0, @k, 0) : delta = k * #Row : If k < 0 Or k > 1000 : delta = High - 2 * #Band : EndIf
For j = 1 To #ROUNDS
  menu = AUI::MenuCreate(view) : count = 60 + Random(120) : Top(1) = 0
  For i = 1 To count : Kind(i) = 0 : x = Random(9) : If x = 0 : Kind(i) = 1 : H(i) = AUI::MenuAdd(menu, "") : Else : H(i) = AUI::MenuAdd(menu, "E" + i) : EndIf : Top(i + 1) = Top(i) + #Row : If Kind(i) : Top(i + 1) = Top(i) + #LineHigh : ElseIf x = 1 : Kind(i) = 2 : AUI::ControlEnable(H(i), 0) : EndIf : Next
  last = Top(count + 1) - High + 2 * #Band : If last <= 2 * #Band - 2 * #Frame : AUI::ObjectFree(menu) : Continue : EndIf
  AUI::MenuShow(menu, b) : mark = 0 : r = 0 : moved = 0
  For i = 1 To 200
    x = Random(9)
    Select x
      Case 0 To 4
        a = mark : n = 0 : c = Val(StringField("40,38,36,35,40", x + 1, ",")) : Press(c) : If c = 36 : a = 0 : c = 40 : ElseIf c = 35 : a = 0 : c = 38 : EndIf : If a = 0 And c = 38 : a = count + 1 : EndIf
        Repeat : If c = 40 : a + 1 : Else : a - 1 : EndIf : If a > count : a = 1 : ElseIf a < 1 : a = count : EndIf : Until Kind(a) = 0
        mark = a : moved = 0 : If Top(a) < r : r = Top(a) : ElseIf Top(a + 1) > r + High - 2 * #Band : r = Top(a + 1) - High + 2 * #Band : EndIf
      Case 5, 6 : y = Random(High - 1) : Move(y) : mark = ItemAt(Top(), Kind(), count, r, y) : moved = Bool(y < #Band) - Bool(y >= High - #Band)
      Case 7 : For n = 1 To Random(6) : Tick() : If moved = 1 : r - #Row : ElseIf moved = -1 : r + #Row : EndIf : If r < 0 : r = 0 : ElseIf r > last : r = last : EndIf : Next
      Case 8, 9 : y = Random(High - 1) : n = Random(6) - 3 : a = r : Wheel(Pane(), n * 120, 50, y) : r - n * delta : If r < 0 : r = 0 : ElseIf r > last : r = last : EndIf : If a <> r : mark = ItemAt(Top(), Kind(), count, r, y) : moved = Bool(y < #Band) - Bool(y >= High - #Band) : EndIf
    EndSelect
    If Random(5) = 0 : UpdateWindow_(Pane()) : EndIf
    a = 0 : If mark : a = H(mark) : EndIf : If Level() <> 1 Or RollTo() <> r Or Marked() <> a Or Rolling() <> Bool((moved = 1 And r > 0) Or (moved = -1 And r < last))
      ok = #False : detail$ = ": Runde " + Str(j) + ", Schritt " + Str(i) + ", Art " + Str(x) + ": " + Str(RollTo()) + " " + Name(Marked()) + " " + Str(Rolling()) + " statt " + Str(r) + " " + Name(a) + " " + Str(moved) + ", Ende " + Str(last) : Break 2 : EndIf
  Next
  AUI::ObjectFree(menu)
Next
Check(ok, Str(#ROUNDS * 200) + " zufällige Eingaben gleich Modell", detail$) : Pump() : Clicks = 0

; --- Speichermangel, Lecks ---

menu = AUI::MenuCreate(view) : For i = 1 To 70 : a = AUI::MenuAdd(menu, "E" + i) : Next : AUI::MenuShow(menu, b) : UpdateWindow_(Pane()) : Press(#VK_ESCAPE)
For i = 1 To 40 : AUI::TestSetDpi(view, 96 + 24 * (i & 1)) : AUI::TestFailAlloc(i) : AUI::MenuShow(menu, b) : If Level() : UpdateWindow_(Pane()) : Press(#VK_END) : UpdateWindow_(Pane()) : EndIf : AUI::TestFailAlloc(0) : If Level() : Press(#VK_ESCAPE) : EndIf : Next : AUI::TestSetDpi(view, 96) : AUI::MenuShow(menu, b) : Press(#VK_END) : CheckQuad(Marked(), a, "nach Speichermangel geht alles")
Move(5) : CheckQuad(AUI::Shutdown(), 0, "Shutdown beim Scrollen: kein Leck") : UnhookWindowsHookEx_(hook)
TestEnd()
