; MenuTipTests.pb - prüft Tooltips an den Einträgen von Menüs und Menüleisten
;
; Tasten und Klicks gehen durch die Warteschlange, nur so laufen sie durch den Hook. Tooltips an allem anderen
; prüft PopupTests.pb, dass Hilfsmittel den Text bekommen, AccessTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

CompilerIf Not Defined(ROUNDS, #PB_Constant)
  #ROUNDS = 12
CompilerEndIf
CompilerIf Not Defined(SEED, #PB_Constant)
  #SEED = 20261228
CompilerEndIf

Global KeepTimer

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

Procedure Level() : ProcedureReturn AUI::TestMenu(0, 0) : EndProcedure
Procedure Pane(level = 1) : ProcedureReturn AUI::TestMenu(3, level) : EndProcedure
Procedure Marked(level = 1) : ProcedureReturn AUI::TestMenu(2, level) : EndProcedure
Procedure Tip(level = 1) : ProcedureReturn AUI::TestMenu(12, level) : EndProcedure
Procedure Waits(level = 1) : ProcedureReturn AUI::TestMenu(13, level) : EndProcedure
Procedure MidY(handle) : ProcedureReturn (AUI::TestGet(handle, 2) + AUI::TestGet(handle, 4)) / 2 : EndProcedure

Procedure Press(key) : PostMessage_(GetFocus_(), #WM_KEYDOWN, key, 1) : Pump(1) : EndProcedure

Procedure Tap(hwnd, x, y, message = #WM_LBUTTONDOWN)
  PostMessage_(hwnd, message, 0, (x & $FFFF) | (y & $FFFF) << 16) : If message = #WM_LBUTTONDOWN : PostMessage_(hwnd, #WM_LBUTTONUP, 0, (x & $FFFF) | (y & $FFFF) << 16) : EndIf : Pump(1)
EndProcedure

; Bewegt die Maus im Menü, bei jedem Mal an eine etwas andere Stelle. Beim Wechsel in ein anderes verlässt sie das vorige
Procedure Move(y, level = 1)
  Static turn, last : turn ! 1 : If last And last <> Pane(level) And IsWindow_(last) : SendMessage_(last, #WM_MOUSELEAVE, 0, 0) : EndIf : last = Pane(level)
  SendMessage_(last, #WM_MOUSEMOVE, 0, (50 + turn) | (y & $FFFF) << 16)
EndProcedure

; Ein Timer läuft ab: 1 = Tooltip, 3 = Untermenü, 4 = Scrollen
Procedure Tick(timer, level = 1) : SendMessage_(Pane(level), #WM_TIMER, timer, 0) : EndProcedure

Procedure RestOn(handle, level = 1) : Move(MidY(handle), level) : Tick(1, level) : EndProcedure

; Aufklappfenster ab einem anderen Fenster: links, oben
Procedure.s PlaceOf(hwnd, base)
  Protected box.RECT, point.POINT : If hwnd = 0 Or IsWindowVisible_(hwnd) = 0 : ProcedureReturn "nicht zu sehen" : EndIf
  GetWindowRect_(hwnd, @box) : ClientToScreen_(base, @point) : ProcedureReturn Str(box\left - point\x) + "," + Str(box\top - point\y)
EndProcedure

; Bild eines Tooltips als Prüfsumme mit seiner Größe, leer = keiner zu sehen
Procedure.s Picture(hwnd)
  Protected box.RECT, i, sum.q : If hwnd = 0 Or IsWindowVisible_(hwnd) = 0 : ProcedureReturn "" : EndIf
  UpdateWindow_(hwnd) : GetClientRect_(hwnd, @box) : Capture(hwnd, box\right, box\bottom)
  For i = 0 To box\right * box\bottom - 1 : sum = (sum * 31 + PeekL(*Image + i * 4) & $FFFFFF) & $FFFFFFFFFFFF : Next : ProcedureReturn Str(box\right) + "x" + Str(box\bottom) + ":" + Str(sum)
EndProcedure

; Liegt ein Fenster vor einem anderen?
Procedure InFront(hwnd, other)
  While hwnd : hwnd = GetWindow_(hwnd, #GW_HWNDNEXT) : If hwnd = other : ProcedureReturn #True : EndIf : Wend : ProcedureReturn #False
EndProcedure

Procedure Wheel(hwnd, delta, x, y)
  Protected point.POINT : point\x = x : point\y = y : ClientToScreen_(hwnd, @point)
  PostMessage_(hwnd, #WM_MOUSEWHEEL, (delta & $FFFF) << 16, (point\x & $FFFF) | (point\y & $FFFF) << 16) : Pump(1)
EndProcedure

; Die echte Maus ist nie im Fenster, siehe PopupTests.pb. Timer laufen nur ab, wenn der Test es will
Procedure NoLeave(code, removed, *message.MSG)
  If code = 0 And (*message\message = #WM_MOUSELEAVE Or (*message\message = #WM_TIMER And KeepTimer = 0)) : *message\message = #WM_NULL : EndIf
  ProcedureReturn CallNextHookEx_(0, code, removed, *message)
EndProcedure

Define a, b, c, i, j, k, l, n, x, y, ok, detail$, text$, menu, sub, open, line, more, off, plain, inner, inner2, bar, file, edit, new, before, start, tip, pane, error, second, hook, shown, scale, box.RECT
Define Dim H(200), Dim Look.s(1)
AUI::Init() : OpenTestWindow(0, #W, #H) : hook = SetWindowsHookEx_(#WH_GETMESSAGE, @NoLeave(), 0, GetCurrentThreadId_())
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96) : Pump()
b = AUI::ButtonCreate(view, 50, 50, 100, 30, "B") : AUI::ControlFocus(b)
menu = AUI::MenuCreate(view) : open = AUI::MenuAdd(menu, "Öffnen" + Chr(9) + "Strg+O") : line = AUI::MenuAdd(menu, "") : more = AUI::MenuAddSub(menu, "Mehr") : off = AUI::MenuAdd(menu, "Gesperrt") : plain = AUI::MenuAdd(menu, "Ohne") : AUI::ControlEnable(off, #False)
inner = AUI::MenuAdd(more, "innen") : inner2 = AUI::MenuAdd(more, "innen ohne")

; --- Wer einen nimmt ---

before = AUI::TestCounter(0) : CheckQuad(AUI::ControlSetTooltip(open, "Öffnet eine Datei"), 1, "Eintrag") : CheckQuad(AUI::ControlSetTooltip(open, ""), 1, "leerer Text") : CheckQuad(AUI::TestCounter(0), before, "leerer Text entfernt ihn")
CheckQuad(AUI::ControlSetTooltip(more, "Weitere Befehle"), 1, "Eintrag mit Untermenü") : CheckQuad(AUI::ControlSetTooltip(off, "Geht gerade nicht"), 1, "gesperrter Eintrag") : CheckQuad(AUI::ControlSetTooltip(inner, "Tief innen"), 1, "Eintrag im Untermenü")
CheckQuad(AUI::ControlSetTooltip(line, "x"), 0, "Trennlinie") : CheckError(AUI::#ErrorCode_WrongType, "Trennlinie") : CheckQuad(AUI::ControlSetTooltip(menu, "x"), 0, "Menü") : CheckError(AUI::#ErrorCode_WrongType, "Menü")
new = AUI::MenuAdd(menu, "fort") : AUI::ControlSetTooltip(new, "x") : AUI::ObjectFree(new) : CheckQuad(AUI::ControlSetTooltip(new, "x"), 0, "freigegeben") : CheckError(AUI::#ErrorCode_InvalidHandle, "freigegeben")
AUI::ControlSetTooltip(open, "Öffnet eine Datei")

; --- Aussehen und Lage: wie an einem Button ---

AUI::ControlSetTooltip(b, "Öffnet eine Datei")
For i = 0 To 1
  scale = 1 + i : AUI::TestSetDpi(view, 96 * scale) : Mouse(view, #WM_MOUSEMOVE, 60 * scale, 60 * scale) : Send(#WM_TIMER, 1, 0) : Look(i) = Picture(AUI::TestPopup(view, 3)) : Send(#WM_MOUSELEAVE, 0, 0) : Check(Len(Look(i)), "Tooltip am Button zum Vergleich")
  AUI::MenuShow(menu, b) : RestOn(open) : text$ = " bei " + Str(96 * scale) + " DPI" : CheckText(Picture(Tip()), Look(i), "Bild" + text$) : Move(MidY(open) + 1) : tip = Tip() : CheckText(StringField(PlaceOf(tip, Pane()), 2, ","), Str(MidY(open) + 20 * scale), "unter der Maus" + text$) : Press(#VK_ESCAPE)
Next
AUI::TestSetDpi(view, 96) : AUI::ControlSetTooltip(b, "")

; --- Kommen und Gehen ---

AUI::MenuShow(menu, b) : pane = Pane() : Move(MidY(open)) : CheckQuad(Tip(), 0, "die Maus muss erst ruhen") : CheckQuad(Waits(), 1, "die Bewegung startet das Warten") : Tick(1) : tip = Tip() : Check(Bool(tip And IsWindowVisible_(tip)), "zu sehen") : Check(InFront(tip, pane), "er liegt vor dem Menü")
CheckQuad(Level(), 1, "er zählt nicht als aufgeklappt") : CheckQuad(Marked(), open, "der Eintrag bleibt markiert") : CheckQuad(GetFocus_(), window, "der Fokus bleibt") : CheckQuad(SendMessage_(tip, #WM_NCHITTEST, 0, 0), #HTTRANSPARENT, "die Maus geht hindurch") : CheckQuad(KillTimer_(pane, 1), 0, "kein Timer, solange er zu sehen ist")
Move(MidY(open) + 3) : CheckQuad(Tip(), tip, "bleibt bei einer Bewegung im Eintrag") : Move(MidY(line)) : CheckQuad(Tip(), 0, "auf der Trennlinie keiner") : CheckQuad(IsWindowVisible_(tip), 0, "das Fenster ist versteckt") : CheckQuad(Waits(), 0, "dort wartet nichts") : RestOn(plain) : CheckQuad(Tip(), 0, "Eintrag ohne")
RestOn(off) : CheckQuad(Tip(), tip, "gesperrter Eintrag, dasselbe Fenster") : Check(Bool(Picture(tip) <> Look(0)), "mit seinem Text") : Move(MidY(open)) : CheckQuad(Tip(), 0, "beim Nachbarn verschwindet er") : CheckQuad(Waits(), 1, "und beginnt neu") : SendMessage_(pane, #WM_MOUSELEAVE, 0, 0) : CheckQuad(Waits(), 0, "Maus hinaus: nichts wartet") : CheckQuad(KillTimer_(pane, 1), 0, "Maus hinaus: kein Timer")
RestOn(open) : Check(Tip(), "wieder da") : SendMessage_(pane, #WM_MOUSELEAVE, 0, 0) : CheckQuad(Tip(), 0, "Maus hinaus")
; Tasten
RestOn(open) : Press(#VK_DOWN) : CheckQuad(Tip(), 0, "Pfeiltaste nimmt ihn weg") : CheckQuad(Marked(), more, "und markiert weiter") : RestOn(open) : CheckQuad(Tip(), 0, "im selben Eintrag bleibt er weg") : RestOn(plain) : RestOn(open) : Check(Tip(), "nach dem Verlassen kommt er wieder")
Press(#VK_SHIFT) : CheckQuad(Tip(), 0, "jede Taste") : RestOn(plain) : Move(MidY(open)) : Press(#VK_SHIFT) : CheckQuad(Waits(), 0, "eine Taste beendet auch das Warten") : CheckQuad(KillTimer_(pane, 1), 0, "ohne Timer")
RestOn(plain) : RestOn(open) : PostMessage_(GetFocus_(), #WM_SYSKEYDOWN, 'Q', 1 | 1 << 29) : Pump(1) : CheckQuad(Tip(), 0, "auch Alt mit einem Buchstaben, den kein Eintrag hat") : CheckQuad(Level(), 1, "das Menü bleibt dabei offen")
; Mausklicks
RestOn(plain) : RestOn(open) : Tap(pane, 50, MidY(open), #WM_RBUTTONDOWN) : CheckQuad(Tip(), 0, "Rechtsklick nimmt ihn weg") : CheckQuad(Level(), 1, "das Menü bleibt offen") : RestOn(plain) : RestOn(open) : tip = Tip() : Tap(pane, 50, MidY(open)) : CheckEvents(1, AUI::#Event_Click, open, "Klick wählt") : CheckQuad(IsWindowVisible_(tip), 0, "mit dem Menü verschwunden")
AUI::MenuShow(menu, b) : RestOn(off) : Tap(Pane(), 50, MidY(off)) : CheckQuad(Tip(), 0, "Klick auf einen gesperrten") : CheckQuad(Level(), 1, "schließt nichts") : CheckEvents(0, 0, 0, "wählt nichts")
; Was das Menü schließt, nimmt ihn mit
For i = 1 To 5
  text$ = StringField("Escape,Klick daneben,Alt,MenuShow eines anderen,ViewResize und Zoom", i, ",") : AUI::MenuShow(menu, b) : RestOn(plain) : RestOn(open) : tip = Tip() : pane = Pane() : second = 0 : Check(tip, text$ + ": zu sehen")
  Select i
    Case 1 : Press(#VK_ESCAPE)
    Case 2 : Tap(window, 400, 300)
    Case 3 : PostMessage_(GetFocus_(), #WM_SYSKEYDOWN, #VK_MENU, 1 | 1 << 29) : Pump(1)
    Case 4 : second = AUI::MenuCreate(view) : AUI::MenuAdd(second, "x") : AUI::MenuShow(second, b)
    Case 5 : AUI::ViewSetZoom(view, 150) : AUI::ViewSetZoom(view, 100)
  EndSelect
  CheckQuad(Level(), Bool(i = 4), text$ + ": geschlossen") : CheckQuad(IsWindowVisible_(tip), 0, text$ + ": kein Tooltip") : AUI::MenuShow(menu, b) : Move(MidY(open)) : Press(#VK_ESCAPE) : CheckQuad(KillTimer_(pane, 1), 0, text$ + ": kein Timer") : CheckQuad(Tip() + AUI::TestPopup(view, 3), 0, text$ + ": nichts übrig") : If second : AUI::ObjectFree(second) : EndIf
Next
Pump() : Clicks = 0
; Darunter wartet nichts, solange ein Menü offen ist
AUI::ControlSetTooltip(b, "am Button") : AUI::MenuShow(menu, b) : Mouse(view, #WM_MOUSEMOVE, 60, 60) : CheckQuad(AUI::TestPopup(view, 5), 0, "der Button darunter bekommt keinen") : RestOn(open) : Check(Tip(), "das Menü schon") : Press(#VK_ESCAPE) : Send(#WM_MOUSELEAVE, 0, 0) : AUI::ControlSetTooltip(b, "")
; Von selbst
KeepTimer = 1 : AUI::MenuShow(menu, b) : Move(MidY(open)) : start = ElapsedMilliseconds() : While Tip() = 0 And ElapsedMilliseconds() - start < 5000 : Pump(1) : Delay(5) : Wend : start = ElapsedMilliseconds() - start : Check(Bool(start >= GetDoubleClickTime_() - 30 And start < GetDoubleClickTime_() + 300), "er kommt von selbst", ": " + Str(start) + " ms") : Press(#VK_ESCAPE) : KeepTimer = 0

; --- Untermenüs ---

AUI::MenuShow(menu, b) : RestOn(more) : tip = Tip() : Check(tip, "Eintrag mit Untermenü") : Tick(3) : CheckQuad(Level(), 2, "das Untermenü geht auf") : CheckQuad(IsWindowVisible_(tip), 0, "und nimmt den Tooltip weg") : RestOn(more) : CheckQuad(Tip() + Waits(), 0, "solange es offen ist, kommt keiner")
RestOn(inner, 2) : Check(Tip(2), "Eintrag im Untermenü") : CheckQuad(Tip(1), 0, "nur dort") : Check(InFront(Tip(2), Pane(2)), "vor dem Untermenü") : CheckQuad(Marked(1), more, "der Eintrag darunter bleibt markiert") : tip = Tip(2) : Press(#VK_LEFT) : CheckQuad(Level(), 1, "Pfeil links schließt es") : CheckQuad(IsWindowVisible_(tip), 0, "mit dem Tooltip")
RestOn(plain) : RestOn(more) : Tick(3) : Move(MidY(inner2), 2) : RestOn(open) : Check(Tip(1), "bei offenem Untermenü an einem anderen Eintrag") : tip = Tip(1) : Tick(3) : CheckQuad(Level(), 1, "das Untermenü geht zu") : Check(Bool(Tip(1) = tip And IsWindowVisible_(tip)), "der Tooltip bleibt")
RestOn(plain) : Move(MidY(more)) : Tick(3) : CheckQuad(Waits(1), 0, "ist das Untermenü schneller, wartet nichts mehr") : CheckQuad(KillTimer_(Pane(1), 1), 0, "auch kein Timer") : RestOn(inner, 2) : tip = Tip(2) : Tap(Pane(2), 50, MidY(inner)) : CheckEvents(1, AUI::#Event_Click, inner, "Klick im Untermenü") : CheckQuad(IsWindowVisible_(tip) + Level(), 0, "alles zu")
AUI::MenuShow(menu, b) : RestOn(more) : Tap(Pane(), 50, MidY(more)) : CheckQuad(Level(), 2, "Klick öffnet es") : CheckQuad(Tip(1), 0, "ohne Tooltip") : RestOn(inner, 2) : tip = Tip(2) : Check(tip, "innen") : Press(#VK_ESCAPE) : CheckQuad(IsWindowVisible_(tip), 0, "Escape eine Ebene zurück") : Press(#VK_ESCAPE)
AUI::ControlEnable(more, #False) : AUI::MenuShow(menu, b) : RestOn(more) : Check(Tip(), "gesperrt mit Untermenü") : Press(#VK_ESCAPE) : AUI::ControlEnable(more, #True)

; --- Änderungen, während er zu sehen ist ---

For i = 1 To 7
  text$ = StringField("neuer Text,leerer Text,versteckt,gesperrt,Eintrag frei,Menü frei,Untermenü frei", i, ",") : a = AUI::MenuCreate(view) : new = AUI::MenuAdd(a, "neu") : AUI::MenuAdd(a, "x") : c = AUI::MenuAddSub(a, "unter") : k = AUI::MenuAdd(c, "tief") : l = 1 : If i = 7 : new = k : l = 2 : EndIf
  AUI::ControlSetTooltip(new, "Hinweis") : AUI::MenuShow(a, b) : If i = 7 : Move(MidY(c)) : Tick(3) : EndIf : RestOn(new, l) : tip = Tip(l) : Check(tip, text$ + ": zu sehen")
  Select i
    Case 1 : AUI::ControlSetTooltip(new, "anders")
    Case 2 : AUI::ControlSetTooltip(new, "")
    Case 3 : AUI::ControlShow(new, #False)
    Case 4 : AUI::ControlEnable(new, #False)
    Case 5 : AUI::ObjectFree(new)
    Case 6 : AUI::ObjectFree(a)
    Case 7 : AUI::ObjectFree(c)
  EndSelect
  CheckQuad(IsWindowVisible_(tip), 0, text$ + ": fort") : If i < 3 : RestOn(new) : CheckQuad(Bool(Tip()), Bool(i = 1), text$ + ": nach der nächsten Bewegung") : EndIf : If i <> 6 : UpdateWindow_(Pane()) : AUI::ObjectFree(a) : EndIf : CheckQuad(Level(), 0, text$ + ": zu")
Next
Pump() : Clicks = 0

; --- Menü, das scrollt ---

a = AUI::MenuCreate(view) : For i = 1 To 120 : H(i) = AUI::MenuAdd(a, "E" + i) : If i % 5 : AUI::ControlSetTooltip(H(i), "Nr. " + i) : EndIf : Next
AUI::MenuShow(a, b) : RestOn(H(3)) : Check(Tip(), "im Menü mit Pfeilen") : y = MidY(H(3)) : Wheel(Pane(), -120, 50, y) : CheckQuad(Tip(), 0, "das Mausrad nimmt ihn weg") : x = AUI::TestMenu(9, 0) : Check(x, "gescrollt") : i = 0 : For k = 1 To 120 : If AUI::TestGet(H(k), 2) <= y And AUI::TestGet(H(k), 4) > y : i = k : EndIf : Next : CheckQuad(Marked(), H(i), "markiert ist der jetzt darunter") : CheckQuad(Waits(), Bool(i % 5), "und er wartet, wenn er einen hat") : Tick(1) : CheckQuad(Bool(Tip()), Bool(i % 5), "Tooltip des jetzt darunter")
RestOn(H(i + 1 + Bool(i % 5 = 4))) : tip = Tip() : Check(tip, "weiter unten") : GetClientRect_(Pane(), @box) : Move(box\bottom - 5) : CheckQuad(Tip() + Waits(), 0, "auf dem Pfeil keiner") : Tick(4) : Check(Bool(AUI::TestMenu(9, 0) > x), "er scrollt") : Move(200) : i = 0 : For k = 1 To 120 : If AUI::TestGet(H(k), 2) <= 200 And AUI::TestGet(H(k), 4) > 200 : i = k : EndIf : Next : If i % 5 = 0 : i + 1 : EndIf
RestOn(H(i)) : Check(Tip(), "danach wieder") : Press(#VK_END) : CheckQuad(Tip(), 0, "Ende scrollt ihn fort") : Wheel(Pane(), 0, 50, 200) : Press(#VK_ESCAPE) : AUI::ObjectFree(a)
; Das Mausrad über einem Menü, in dem die Maus noch keine Bewegung gemeldet hat: Niemand würde merken, dass sie geht
a = AUI::MenuCreate(view) : For i = 1 To 120 : AUI::ControlSetTooltip(AUI::MenuAdd(a, "E" + i), "x") : Next : AUI::MenuShow(a, b) : Wheel(Pane(), -120, 50, 200) : CheckQuad(Waits(), 0, "Mausrad ohne Bewegung") : RestOn(Marked()) : Check(Tip(), "mit Bewegung") : AUI::ObjectFree(a) : CheckQuad(Level(), 0, "freigegeben")

; --- Menüleiste ---

bar = AUI::MenuBarCreate(view, 0, 0, #Wide, 32) : file = AUI::MenuAddSub(bar, "&Datei") : edit = AUI::MenuAddSub(bar, "&Bearbeiten") : k = AUI::MenuAdd(file, "Neu") : AUI::MenuAdd(edit, "x") : Shot()
CheckQuad(AUI::ControlSetTooltip(bar, "x"), 0, "die Leiste selbst") : CheckError(AUI::#ErrorCode_WrongType, "die Leiste selbst") : CheckQuad(AUI::ControlSetTooltip(file, "Alles mit Dateien"), 1, "Eintrag der Leiste") : AUI::ControlSetTooltip(k, "Legt eine an")
x = (AUI::TestGet(file, 1) + AUI::TestGet(file, 3)) / 2 : y = MidY(file) : Mouse(view, #WM_MOUSEMOVE, x, y) : CheckQuad(AUI::TestPopup(view, 5), 1, "Leiste: die Maus muss ruhen") : Send(#WM_TIMER, 1, 0) : tip = AUI::TestPopup(view, 3) : Check(tip, "Leiste: zu sehen") : Tap(window, x, y) : CheckQuad(Level(), 1, "Klick öffnet das Menü") : CheckQuad(IsWindowVisible_(tip), 0, "Leiste: der Tooltip ist fort")
Mouse(view, #WM_MOUSEMOVE, x + 1, y) : CheckQuad(AUI::TestPopup(view, 5), 0, "Leiste: bei offenem Menü keiner") : RestOn(k) : tip = Tip() : Check(tip, "Eintrag im Menü der Leiste") : Press(#VK_RIGHT) : CheckQuad(IsWindowVisible_(tip), 0, "das nächste Menü nimmt ihn mit") : CheckQuad(Level(), 1, "das nächste ist offen") : Press(#VK_ESCAPE) : Press(#VK_ESCAPE)
Send(#WM_MOUSELEAVE, 0, 0) : Mouse(view, #WM_MOUSEMOVE, x, y) : Send(#WM_TIMER, 1, 0) : tip = AUI::TestPopup(view, 3) : Check(tip, "Leiste: danach wieder") : PostMessage_(GetFocus_(), #WM_SYSKEYDOWN, #VK_F10, 1) : PostMessage_(GetFocus_(), #WM_SYSKEYUP, #VK_F10, 1 | 3 << 30) : Pump(1) : CheckQuad(IsWindowVisible_(tip), 0, "F10 nimmt ihn weg") : Press(#VK_ESCAPE) : AUI::ObjectFree(bar) : Pump() : Clicks = 0

; --- Zufall: höchstens einer ist zu sehen, und nur am Eintrag unter der Maus ---

RandomSeed(#SEED) : ok = #True : detail$ = ""
For j = 1 To #ROUNDS
  a = AUI::MenuCreate(view) : n = 0
  For i = 1 To 30 : l = a : If i > 20 : l = H(20) : EndIf : If i = 20 : H(i) = AUI::MenuAddSub(a, "E20") : ElseIf Random(7) = 0 : H(i) = AUI::MenuAdd(l, "") : Else : H(i) = AUI::MenuAdd(l, "E" + i) : EndIf : If Random(1) : AUI::ControlSetTooltip(H(i), "T" + i) : EndIf : Next
  For i = 1 To 150
    If Level() = 0 : AUI::MenuShow(a, b) : EndIf : l = 1 + Random(Level() - 1) : k = Random(11)
    Select k
      Case 0 To 5 : GetClientRect_(Pane(l), @box) : Move(Random(box\bottom - 1), l) : If k > 1 : Tick(1, l) : EndIf : If k = 5 : Tick(3, l) : EndIf
      Case 6 : If Level() = 1 : Move(MidY(H(20))) : EndIf : If AUI::TestMenu(4, 1) : Tick(3) : EndIf
      Case 7 : Press(Val(StringField("40,38,37,39,27", 1 + Random(4), ",")))
      Case 8 : c = 1 + Random(29) : If c <> 20 : AUI::ControlSetTooltip(H(c), StringField(",neu", 1 + Random(1), ",")) : EndIf
      Case 9 : c = 1 + Random(29) : If c <> 20 : AUI::ControlEnable(H(c), Random(1)) : EndIf
      Case 10 : Wheel(Pane(l), 120 - 240 * Random(1), 50, 60)
      Case 11 : SendMessage_(Pane(l), #WM_MOUSELEAVE, 0, 0)
    EndSelect
    shown = 0 : For c = 1 To Level() : tip = Tip(c) : If tip : shown + 1 : n + 1 : If IsWindowVisible_(tip) = 0 Or InFront(tip, Pane(c)) = 0 : detail$ = "nicht davor" : EndIf : EndIf : If tip And Waits(c) : detail$ = "zu sehen und wartet" : EndIf : If Waits(c) = 0 And KillTimer_(Pane(c), 1) : detail$ = "Timer ohne Warten" : EndIf : Next
    If shown > 1 : detail$ = Str(shown) + " gleichzeitig" : EndIf : If AUI::TestPopup(view, 3) : detail$ = "einer der View" : EndIf
    If detail$ : detail$ = ": Runde " + Str(j) + ", Schritt " + Str(i) + ", Art " + Str(k) + ": " + detail$ : ok = #False : Break 2 : EndIf
  Next
  AUI::ObjectFree(a) : Pump() : Clicks = 0 : If n = 0 : ok = #False : detail$ = ": Runde " + Str(j) + " ohne Tooltip" : Break : EndIf
Next
Check(ok, Str(#ROUNDS * 150) + " zufällige Eingaben", detail$)

; --- Speichermangel, Lecks, Ende ---

Pump() : before = AUI::TestCounter(0)
For j = 0 To 1
  i = -1 : ok = #True : detail$ = "" : n = 0 ; das erste Mal ohne Fehler
  Repeat
    i + 1 : a = AUI::MenuCreate(view) : new = AUI::MenuAdd(a, "neu") : AUI::MenuShow(a, b) : If j : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
    c = AUI::ControlSetTooltip(new, "Hinweis") : RestOn(new) : If Tip() : UpdateWindow_(Tip()) : n + 1 : EndIf : error = AUI::TestFailCom(0) + AUI::TestFailAlloc(0)
    If Level() <> 1 : ok = #False : detail$ + " zu " + Str(i) : EndIf : AUI::ControlSetTooltip(new, "Hinweis") : Press(#VK_SHIFT) : RestOn(new) : SendMessage_(Pane(), #WM_MOUSELEAVE, 0, 0) : RestOn(new) : If Tip() = 0 : ok = #False : detail$ + " danach geht es nicht " + Str(i) : EndIf
    AUI::ObjectFree(a) : Pump(1) : If i And AUI::TestCounter(0) <> before : ok = #False : detail$ + " Zähler " + Str(i) + ":" + Str(AUI::TestCounter(0) - before) : EndIf : If i = 0 : before = AUI::TestCounter(0) : EndIf
  Until (i > 0 And error) Or i > 200 Or detail$
  Check(Bool(ok And n And i > 1 And i <= 200), StringField("Speichermangel,COM-Fehler", j + 1, ","), " (" + Str(i) + ")" + detail$)
Next
AUI::MenuShow(menu, b) : RestOn(open) : Check(Tip(), "vor Shutdown zu sehen") : CheckQuad(AUI::Shutdown(), 0, "Shutdown mit Tooltip im Menü: kein Leck")
AUI::Init() : OpenTestWindow(1, 300, 300) : view = AUI::ViewCreate(WindowID(1), 0, 0, 200, 200) : window = AUI::ViewWindow(view) : b = AUI::ButtonCreate(view, 0, 0, 50, 50, "b") : AUI::ControlFocus(b) : menu = AUI::MenuCreate(view) : more = AUI::MenuAddSub(menu, "x") : inner = AUI::MenuAdd(more, "y") : AUI::ControlSetTooltip(inner, "z") : AUI::MenuShow(menu, b) : Move(MidY(more)) : Tick(3) : RestOn(inner, 2) : tip = Tip(2) : Check(tip, "vor dem Schließen des Fensters zu sehen")
CloseWindow(1) : Pump() : CheckQuad(Level() + IsWindow_(tip), 0, "mit dem Fenster verschwunden") : CheckQuad(AUI::Shutdown(), 0, "danach kein Leck") : UnhookWindowsHookEx_(hook)
TestEnd()
