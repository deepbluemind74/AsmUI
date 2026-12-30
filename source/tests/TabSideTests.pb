; TabSideTests.pb - prüft Reiter links: TabsSetVertical, Anordnung, Zeichnen, Tasten, Ziehen und Umstellen mitten darin
;
; Ein Modell in PureBasic rechnet bei zufälligen Eingaben mit, wo jeder Reiter und die Seite liegen. Reiter oben prüfen
; TabTests.pb, TabMoveTests.pb und TabMenuTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

Global tabs, ThreadResult, Moves, Changes, Others, MovedPage
Global Dim p(9)

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

; Lage eines Reiters (what = 0), seines Kreuzes (1) oder der Seite selbst (2)
Procedure Where(page, what, *box.RECT)
  If what = 2 : ProcedureReturn AUI::TestBox(page, *box) : EndIf
  ProcedureReturn AUI::TestBox(AUI::TestTab(page, what), *box)
EndProcedure
Procedure.s Place(page, what = 0)
  Protected box.RECT : Where(page, what, @box) : ProcedureReturn Str(box\left) + "," + Str(box\top) + "," + Str(box\right) + "," + Str(box\bottom)
EndProcedure
Procedure MiddleX(page, what = 0)
  Protected box.RECT : Where(page, what, @box) : ProcedureReturn (box\left + box\right) / 2
EndProcedure
Procedure MiddleY(page, what = 0)
  Protected box.RECT : Where(page, what, @box) : ProcedureReturn (box\top + box\bottom) / 2
EndProcedure
Procedure Wide(page)
  Protected box.RECT : Where(page, 0, @box) : ProcedureReturn box\right - box\left
EndProcedure

; Anfangsbuchstaben von oben nach unten, die sichtbare Seite groß
Procedure.s Order()
  Protected i, text$, one$
  For i = 0 To AUI::TabsCount(tabs) - 1
    one$ = Left(AUI::ControlGetText(AUI::TabsGetPage(tabs, i)), 1)
    If i = AUI::ControlGetValue(tabs) : text$ + UCase(one$) : Else : text$ + LCase(one$) : EndIf
  Next
  ProcedureReturn text$
EndProcedure

Procedure Gather()
  Protected event, idle, message.MSG
  While idle < 3
    event = WindowEvent()
    If event = AUI::#Event
      Select EventType()
        Case AUI::#Event_Move : Moves + 1 : MovedPage = EventData()
        Case AUI::#Event_Change : Changes + 1
        Default : Others + 1
      EndSelect
    EndIf
    If event Or PeekMessage_(@message, 0, 0, 0, #PM_NOREMOVE) : idle = 0 : Else : idle + 1 : EndIf
  Wend
EndProcedure

; So oft wurde seit dem letzten Mal gewählt und verschoben
Procedure CheckAsked(changed, moved, page, name$)
  Gather()
  Check(Bool(Changes = changed And Moves = moved And Others = 0 And (moved = 0 Or MovedPage = page)), name$, ": " + Str(Changes) + "-mal gewählt, " + Str(Moves) + "-mal verschoben, " + Str(Others) + " andere")
  Changes = 0 : Moves = 0 : Others = 0
EndProcedure

Procedure Press(key, shift = #False, control = #False)
  Protected Dim state.a(255), Dim old.a(255)
  GetKeyboardState_(@old(0)) : CopyArray(old(), state()) : state(#VK_SHIFT) = shift * $80 : state(#VK_CONTROL) = control * $80 : state(key) = $80
  SetKeyboardState_(@state(0)) : PostMessage_(GetFocus_(), #WM_KEYDOWN, key, 1) : Gather() : SetKeyboardState_(@old(0))
EndProcedure

; Die echte Maus steht woanders, Windows meldete das sonst nach jeder Bewegung
Procedure NoLeave(code, wparam, *message.MSG)
  If code >= 0 And *message\message = #WM_MOUSELEAVE : *message\message = #WM_NULL : EndIf
  ProcedureReturn CallNextHookEx_(0, code, wparam, *message)
EndProcedure

Procedure ForeignThread(unused)
  ThreadResult = AUI::TabsSetVertical(tabs, 1)
EndProcedure

; Vier Seiten a, b, c und d, je mit einem Button; b ist am breitesten
Procedure Four(parent, vertical = #True)
  Protected i
  tabs = AUI::TabsCreate(parent, 100, 50, 400, 300) : AUI::TabsSetVertical(tabs, vertical)
  For i = 0 To 3
    p(i) = AUI::TabsAdd(tabs, StringField("alpha,beta mit mehr Text,c,delta", i + 1, ",")) : AUI::ButtonCreate(p(i), 10, 10, 80, 30, Str(i))
  Next
  AUI::ControlSetValue(tabs, 0) : Gather() : Changes = 0 : Moves = 0 : Others = 0
EndProcedure

; Stimmen Streifen und Seite, alles in Pixeln? strip = Breite des Streifens in Einheiten, DPI ist 96 und Zoom 100
Procedure.s Wrong(x, y, w, h, strip)
  Protected i, n = AUI::TabsCount(tabs), top, bottom, is$, wants$, page
  For i = 0 To n - 1
    page = AUI::TabsGetPage(tabs, i)
    If n * 36 <= h : bottom = (i + 1) * 36 : Else : bottom = (i + 1) * h / n : EndIf
    is$ = Place(page) : wants$ = Str(x) + "," + Str(y + top) + "," + Str(x + strip) + "," + Str(y + bottom) : top = bottom
    If is$ <> wants$ : ProcedureReturn "Reiter " + Str(i) + " " + is$ + " statt " + wants$ : EndIf
    is$ = Place(page, 2) : wants$ = Str(x + strip) + "," + Str(y) + "," + Str(x + w) + "," + Str(y + h)
    If is$ <> wants$ : ProcedureReturn "Seite " + Str(i) + " " + is$ + " statt " + wants$ : EndIf
  Next
EndProcedure

Define i, j, k, n, x, y, w, h, ok, detail$, thread, button, before, strip, wide1, area, gui, field, menu, first$, image, on, popup, box.RECT, head.RECT, point.POINT
Define ctrl = #True, shift = #True

; --- Fehler ---

OpenTestWindow(0, #W, #H) : SetWindowsHookEx_(#WH_GETMESSAGE, @NoLeave(), 0, GetCurrentThreadId_())
CheckQuad(AUI::TabsSetVertical(0, 1), 0, "ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ohne Init")
AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
ShotAway() : Ground = Pixel(5, 5) : button = AUI::ButtonCreate(view, 5, 365, 80, 30, "daneben") : Four(view, #False)
CheckQuad(AUI::TabsSetVertical(4711, 1), 0, "kein Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "kein Handle")
CheckQuad(AUI::TabsSetVertical(button, 1), 0, "ein Button") : CheckError(AUI::#ErrorCode_WrongType, "ein Button")
CheckQuad(AUI::TabsSetVertical(p(0), 1), 0, "eine Seite") : CheckError(AUI::#ErrorCode_WrongType, "eine Seite")
CheckQuad(AUI::TabsSetVertical(view, 1), 0, "eine View") : CheckError(AUI::#ErrorCode_WrongType, "eine View")
i = AUI::TabsCreate(view, 0, 0, 10, 10) : AUI::ObjectFree(i) : CheckQuad(AUI::TabsSetVertical(i, 1), 0, "freigegeben") : CheckError(AUI::#ErrorCode_InvalidHandle, "freigegeben")
thread = CreateThread(@ForeignThread(), 0) : WaitThread(thread) : CheckQuad(ThreadResult, 0, "nicht aus einem anderen Thread")

; --- Umstellen und zurück ---

wide1 = Wide(p(1)) : first$ = Place(p(0)) + " " + Place(p(1)) + " " + Place(p(3)) + " " + Place(p(0), 2) : ShotAway()
image = AllocateMemory(#Wide * #High * 4) : CopyMemory(*Image, image, #Wide * #High * 4)
AUI::ControlSetValue(tabs, 2) : AUI::ControlFocus(tabs) : Gather() : Changes = 0
CheckQuad(AUI::TabsSetVertical(tabs, 7), 1, "nach links") : CheckText(Wrong(100, 50, 400, 300, wide1), "", "alle so breit wie der breiteste, 36 hoch, die Seite daneben")
CheckQuad(AUI::ControlGetValue(tabs), 2, "die sichtbare bleibt") : CheckQuad(AUI::TestFocus(view), AUI::TestTab(p(2), 0), "der Fokus auch") : CheckAsked(0, 0, 0, "und es kommt kein Ereignis") : CheckQuad(AUI::TabsSetVertical(tabs, 1), 1, "noch einmal")
AUI::ControlSetValue(tabs, 0) : AUI::ControlFocus(button) : AUI::TabsSetVertical(tabs, 0) : CheckText(Place(p(0)) + " " + Place(p(1)) + " " + Place(p(3)) + " " + Place(p(0), 2), first$, "wieder oben") : AUI::ObjectFree(tabs) : Four(view, #False)
AUI::ControlFocus(tabs) : AUI::ControlFocus(button) : AUI::TabsSetVertical(tabs, 1) : ShotAway() : AUI::TabsSetVertical(tabs, 0) : ShotAway() : For y = 0 To 355 : If CompareMemory(*Image + y * #Wide * 4, image + y * #Wide * 4, #Wide * 4) = 0 : Break : EndIf : Next : CheckQuad(y, 356, "bis auf das Pixel wie vorher") : AUI::ObjectFree(tabs)

; --- Anordnen ---

Four(view) : CheckText(Wrong(100, 50, 400, 300, wide1), "", "vor dem ersten TabsAdd umgestellt")
AUI::ControlSetText(p(2), "ein noch viel längerer Text als der") : strip = Wide(p(2)) : Check(Bool(strip > wide1 And strip <= 200), "ein längerer Text macht alle breiter", " " + Str(strip)) : CheckText(Wrong(100, 50, 400, 300, strip), "", "auch die Seite rückt")
AUI::ControlResize(tabs, 100, 50, 200, 300) : CheckText(Wrong(100, 50, 200, 300, 100), "", "höchstens die halbe Breite") : AUI::ControlSetText(p(2), "c") : AUI::ControlResize(tabs, 100, 50, 400, 300) : CheckText(Wrong(100, 50, 400, 300, wide1), "", "und zurück")
AUI::ControlResize(tabs, 100, 50, 400, 101) : CheckText(Wrong(100, 50, 400, 101, wide1), "", "zu niedrig: alle flacher") : AUI::ControlResize(tabs, 100, 50, 0, 0) : CheckText(Wrong(100, 50, 0, 0, 0), "", "ohne Fläche") : ShotAway() : AUI::ControlResize(tabs, 100, 50, 400, 300)
AUI::TabsSetClosable(tabs, 1) : CheckText(Wrong(100, 50, 400, 300, wide1 + 14), "", "mit Kreuz breiter") : ok = #True
For i = 0 To 3 : detail$ = Str(100 + wide1 + 14 - 25) + "," + Str(50 + i * 36 + 9) + "," + Str(100 + wide1 + 14 - 7) + "," + Str(50 + i * 36 + 27) : If Place(p(i), 1) <> detail$ : ok = #False : EndIf : Next : Check(ok, "Kreuze am rechten Rand, senkrecht mittig", " " + Place(p(3), 1) + " statt " + detail$)
AUI::ControlResize(tabs, 100, 50, 400, 68) : Where(p(1), 1, @box) : CheckQuad(box\right - box\left, 0, "zu flach für das Kreuz") : AUI::ControlResize(tabs, 100, 50, 400, 72) : Where(p(1), 1, @box) : CheckQuad(box\right - box\left, 18, "gerade hoch genug") : AUI::ControlResize(tabs, 100, 50, 400, 300) : AUI::TabsSetClosable(tabs, 0)
AUI::ObjectFree(p(1)) : i = Wide(p(3)) : Check(Bool(i < wide1), "ohne den breitesten schmaler") : CheckText(Wrong(100, 50, 400, 300, i), "", "nach dem Freigeben") : p(1) = AUI::TabsAdd(tabs, "beta mit mehr Text") : AUI::TabsMove(p(1), 1) : CheckText(Wrong(100, 50, 400, 300, wide1), "", "wieder dabei") : CheckText(Order(), "Abcd", "in der alten Reihenfolge")
i = AUI::TabsCreate(view, 0, 0, 90, 40) : AUI::TabsSetVertical(i, 1) : ShotAway() : Ink(0, 0, 90, 40, Ground, @box) : CheckQuad(box\right, 0, "ohne Seiten ist nichts zu sehen") : AUI::ObjectFree(i)
field = AUI::ColumnCreate(p(0), 0) : i = AUI::ButtonCreate(p(0), 0, 0, 0, 0, "x") : AUI::LayoutAdd(field, i, 20, 1) : AUI::LayoutFill(field, 0) : AUI::TestBox(i, @box) : CheckText(Edges(@box), ": " + Str(100 + wide1) + ",50,500,350", "ein Layout füllt die Seite") : AUI::TabsSetVertical(tabs, 0) : AUI::TestBox(i, @box) : CheckText(Edges(@box), ": 100,86,500,350", "und folgt beim Umstellen") : AUI::ObjectFree(tabs)

; --- Zeichnen ---

Four(view) : AUI::ControlFocus(button) : ShotAway() : x = 100 + wide1
CheckPixel(x - 1, 340, #Line, "die Linie rechts vom Streifen, bis unten") : CheckPixel(x - 2, 340, #Ground, "einen Pixel dünn") : CheckPixel(x, 340, #Ground, "daneben die Seite") : CheckPixel(x - 1, 50 + 36 + 18, #Line, "auch neben einem anderen Reiter") : CheckPixel(450, 85, #Ground, "oben ist keine mehr")
For i = 1 To 3 : CheckPixel(x - i, 50 + 18, #Accent, "der Strich des gewählten, " + Str(i)) : Next : CheckPixel(x - 4, 50 + 18, #Ground, "drei Pixel breit") : CheckPixel(x - 2, 50 + 3, #Ground, "er lässt oben Platz") : CheckPixel(x - 2, 50 + 33, #Ground, "und unten")
Ink(100, 50, x - 4, 86, Ground, @box) : Ink(100, 50 + 72, x - 4, 50 + 108, Ground, @head) : Check(Bool(box\left >= 107 And box\left <= 110 And Abs(box\left - head\left) <= 1), "der Text beginnt links, bei jedem an derselben Stelle", Edges(@box) + Edges(@head))
Mouse(view, #WM_MOUSEMOVE, 110, 50 + 54) : Shot() : CheckPixel(x - 8, 50 + 40, #FillHover, "Maus auf dem zweiten") : CheckPixel(x - 8, 50 + 40 + 36, #Ground, "nur dort") : CheckPixel(x - 1, 50 + 54, #Line, "die Linie bleibt frei") : ShotAway() : CheckPixel(x - 8, 50 + 40, #Ground, "und wieder weg")
AUI::ControlResize(tabs, 100, 50, 400, 40) : ShotAway() : n = 0 : For y = 50 To 59 : n + Bool(Pixel(x - 2, y) = #Accent) : Next : CheckQuad(n, 6, "auch ein flacher Reiter zeigt seinen Strich")
ok = #True : detail$ = ""
For i = 96 To 192 Step 12
  For j = 0 To 4
    AUI::TestSetDpi(view, i) : AUI::ViewSetZoom(view, Val(StringField("25,60,85,100,130", j + 1, ","))) : AUI::ControlResize(tabs, 3, 3, 250, 160) : ShotAway() : Where(p(0), 0, @head) : Where(p(0), 2, @box)
    y = (head\top + head\bottom) / 2 : n = box\bottom - 2 : If n > #High - 1 : n = #High - 1 : EndIf
    If head\right <> box\left Or head\right >= #Wide Or Pixel(head\right - 1, y) <> #Accent Or Pixel(head\right - 1, n) <> #Line Or Pixel(head\right, n) <> Ground
      ok = #False : detail$ + " " + Str(i) + "/" + Str(AUI::ViewGetZoom(view))
    EndIf
  Next
Next : Check(ok, "Strich und Linie an derselben Kante, 96 bis 192 DPI, Zoom 25 bis 130 %", detail$)
AUI::TestSetDpi(view, 96) : AUI::ViewSetZoom(view, 100) : AUI::ObjectFree(tabs)

; Bei einer einzigen Seite bleibt der Reiter gleich groß, sein Text rückt trotzdem
tabs = AUI::TabsCreate(view, 100, 50, 400, 300) : AUI::TabsAdd(tabs, "allein") : ShotAway() : Ink(100, 50, 140, 80, Ground, @head) : AUI::TabsSetVertical(tabs, 1) : ShotAway() : Ink(100, 50, 140, 80, Ground, @box) : CheckQuad(head\left - box\left, 7, "eine einzige Seite: der Text rückt nach links") : AUI::ObjectFree(tabs)

; --- Maus und Tasten ---

Four(view) : Click(110, 50 + 36 * 2 + 5) : CheckText(Order(), "abCd", "Klick auf den dritten") : CheckAsked(1, 0, 0, "Klick") : Click(110, 50 + 36 * 4 + 5) : CheckAsked(0, 0, 0, "unter den Reitern ist nichts") : AUI::ControlFocus(tabs)
Press(#VK_DOWN) : CheckText(Order(), "abcD", "ab") : Press(#VK_DOWN) : CheckText(Order(), "Abcd", "hinter dem letzten wieder oben") : Press(#VK_UP) : CheckText(Order(), "abcD", "auf") : Press(#VK_HOME) : CheckText(Order(), "Abcd", "Pos1") : Press(#VK_END) : CheckText(Order(), "abcD", "Ende") : CheckAsked(5, 0, 0, "jede Taste einmal")
Press(#VK_LEFT) : Press(#VK_RIGHT) : CheckText(Order(), "abcD", "links und rechts wählen nichts") : CheckAsked(0, 0, 0, "links und rechts") : Press(#VK_TAB, 0, ctrl) : CheckText(Order(), "Abcd", "Strg+Tab") : AUI::ControlEnable(p(1), 0) : Press(#VK_DOWN) : CheckText(Order(), "abCd", "ein gesperrter wird übersprungen") : AUI::ControlEnable(p(1), 1)
AUI::TabsSetVertical(tabs, 0) : Press(#VK_DOWN) : CheckText(Order(), "abCd", "oben wählt ab nichts") : Press(#VK_RIGHT) : CheckText(Order(), "abcD", "aber rechts") : AUI::ObjectFree(tabs)
; Die Pfeile, die der Reiter nicht braucht, bewegen den Bereich darum herum
area = AUI::ScrollAreaCreate(view, 0, 0, 300, 200) : AUI::ScrollAreaSetHorizontal(area, 1) : Four(area) : AUI::ControlFocus(tabs) : AUI::ControlSetScrollX(area, 0) : Press(#VK_RIGHT) : Check(Bool(AUI::ControlGetScrollX(area) > 0), "rechts scrollt den Bereich darum herum") : CheckText(Order(), "Abcd", "und wählt nichts") : AUI::ObjectFree(area)

; --- Verschieben ---

Four(view) : AUI::ControlFocus(tabs) : Press(#VK_DOWN, shift, ctrl) : CheckText(Order(), "aBcd", "ohne Erlaubnis wählt die Taste nur") : AUI::ControlSetValue(tabs, 0) : AUI::TabsSetMovable(tabs, 1) : AUI::ControlFocus(tabs) : Gather() : Changes = 0
Press(#VK_DOWN, shift, ctrl) : CheckText(Order(), "bAcd", "Strg+Umschalt+ab") : CheckAsked(0, 1, p(0), "Strg+Umschalt+ab") : Press(#VK_UP, shift, ctrl) : CheckText(Order(), "Abcd", "auf") : CheckAsked(0, 1, p(0), "auf") : Press(#VK_UP, shift, ctrl) : CheckAsked(0, 0, 0, "am Rand ist Schluss") : Press(#VK_RIGHT, shift, ctrl) : CheckText(Order(), "Abcd", "rechts verschiebt nicht")
Mouse(view, #WM_LBUTTONDOWN, 110, 60) : Mouse(view, #WM_MOUSEMOVE, 400, 60 + GetSystemMetrics_(69) - 1) : CheckText(Order(), "Abcd", "zur Seite ist kein Ziehen") : Mouse(view, #WM_MOUSEMOVE, 110, 50 + 36 + 17) : CheckText(Order(), "Abcd", "vor der Mitte des nächsten") : Mouse(view, #WM_MOUSEMOVE, 110, 50 + 36 + 19) : CheckText(Order(), "bAcd", "ab seiner Mitte")
Send(#WM_KEYDOWN, #VK_ESCAPE) : Mouse(view, #WM_LBUTTONUP, 110, 60) : Mouse(view, #WM_LBUTTONDOWN, 108, 60) : Mouse(view, #WM_MOUSEMOVE, 108, 108) : CheckText(Order(), "bAcd", "es zählt, wie weit die Maus nach unten ging") : Gather() : Changes = 0 : Moves = 0
Mouse(view, #WM_MOUSEMOVE, -300, 2000) : CheckText(Order(), "bcdA", "weit hinaus: ans Ende") : Mouse(view, #WM_MOUSEMOVE, 110, -2000) : CheckText(Order(), "Abcd", "und zurück über alle") : Mouse(view, #WM_MOUSEMOVE, 110, 50 + 72 + 19) : Mouse(view, #WM_LBUTTONUP, 110, 50 + 72 + 19) : CheckText(Order(), "bcAd", "losgelassen") : CheckAsked(0, 1, p(0), "losgelassen")
Mouse(view, #WM_LBUTTONDOWN, 110, 130) : Mouse(view, #WM_MOUSEMOVE, 110, 2000) : CheckText(Order(), "bcdA", "gezogen") : Send(#WM_KEYDOWN, #VK_ESCAPE) : CheckText(Order(), "bcAd", "Escape setzt ihn zurück") : Mouse(view, #WM_LBUTTONUP, 110, 2000) : CheckAsked(0, 0, 0, "Escape")
; Umstellen, während der Benutzer zieht oder erst drückt
Mouse(view, #WM_LBUTTONDOWN, 110, 130) : Mouse(view, #WM_MOUSEMOVE, 110, 2000) : AUI::TabsSetVertical(tabs, 0) : Mouse(view, #WM_MOUSEMOVE, -2000, 2000) : CheckText(Order(), "Abcd", "beim Ziehen umgestellt: jetzt zählt x") : Mouse(view, #WM_LBUTTONUP, -2000, 60) : CheckAsked(0, 1, p(0), "beim Ziehen umgestellt")
Mouse(view, #WM_LBUTTONDOWN, 110, 60) : AUI::TabsSetVertical(tabs, 1) : Mouse(view, #WM_MOUSEMOVE, 2000, 2000) : CheckText(Order(), "Abcd", "gedrückt und umgestellt: kein Ziehen") : Mouse(view, #WM_LBUTTONUP, 110, 60) : CheckAsked(0, 0, 0, "gedrückt und umgestellt")
Mouse(view, #WM_LBUTTONDOWN, 110, 60) : Mouse(view, #WM_MOUSEMOVE, 110, 2000) : AUI::ObjectFree(tabs) : Mouse(view, #WM_MOUSEMOVE, 0, 0) : Mouse(view, #WM_LBUTTONUP, 0, 0) : CheckAsked(0, 0, 0, "beim Ziehen freigegeben")

; --- Kontextmenü: klappt unter dem Reiter auf ---

Four(view) : menu = AUI::MenuCreate(view) : AUI::MenuAdd(menu, "x") : AUI::MenuShow(menu, p(1)) : popup = AUI::TestMenu(3, 1) : GetWindowRect_(popup, @box) : Where(p(1), 0, @head) : ClientToScreen_(window, @point) : OffsetRect_(@head, point\x, point\y)
Check(Bool(popup And box\left = head\left And (box\top = head\bottom Or box\bottom = head\top)), "Menü am Reiter", Edges(@box) + Edges(@head)) : PostMessage_(GetFocus_(), #WM_KEYDOWN, #VK_ESCAPE, 1) : Gather() : AUI::ObjectFree(menu) : AUI::ObjectFree(tabs)

; --- In einer Oberfläche aus SVG: Was an einem Rand haftet, folgt der neuen Seite ---

gui = AUISvg::GuiParse(view, "<svg viewBox='0 0 400 300'><g id='tabs-t-lrtb'><rect width='400' height='300'/><g id='page-a'><rect id='button-l' x='10' y='46' width='50' height='30'/><rect id='button-w-lr' x='10' y='100' width='380' height='30'/><rect id='button-r-rb' x='340' y='260' width='50' height='30'/></g></g></svg>")
Check(gui, "Oberfläche mit Reitern") : AUI::ControlResize(gui, 0, 0, 400, 300) : tabs = AUISvg::GuiControl(gui, "tabs-t") : k = AUISvg::GuiControl(gui, "page-a") : AUI::TabsSetVertical(tabs, 1) : Where(k, 2, @box) : strip = box\left : CheckText(Wrong(0, 0, 400, 300, strip), "", "die Seite daneben")
AUI::TestBox(AUISvg::GuiControl(gui, "button-w"), @box) : CheckText(Edges(@box), ": " + Str(strip + 10) + ",64," + Str(strip + 390) + ",94", "nicht schmaler als im Entwurf") : AUI::ControlResize(gui, 0, 0, 400 + strip, 300)
AUI::TestBox(AUISvg::GuiControl(gui, "button-l"), @box) : CheckText(Edges(@box), ": " + Str(strip + 10) + ",10," + Str(strip + 60) + ",40", "links oben") : AUI::TestBox(AUISvg::GuiControl(gui, "button-w"), @box) : CheckText(Edges(@box), ": " + Str(strip + 10) + ",64," + Str(strip + 390) + ",94", "so breit wie die Seite") : AUI::TestBox(AUISvg::GuiControl(gui, "button-r"), @box) : CheckText(Edges(@box), ": " + Str(strip + 340) + ",260," + Str(strip + 390) + ",290", "rechts unten") : AUI::ObjectFree(gui)

; --- Zufall gegen ein Modell ---

RandomSeed(2912) : ok = #True : detail$ = "" : tabs = AUI::TabsCreate(view, 100, 50, 400, 300) : AUI::TabsSetMovable(tabs, 1) : w = 400 : h = 300 : on = 0
For i = 1 To 1500
  n = AUI::TabsCount(tabs) : If n : k = AUI::TabsGetPage(tabs, Random(n - 1)) : EndIf
  Select Random(8)
    Case 0 : on = Random(1) : AUI::TabsSetVertical(tabs, on)
    Case 1 : If n < 12 : AUI::TabsAdd(tabs, Left("abcdefghijklmnopqrstuvwxyz", 1 + Random(25))) : EndIf
    Case 2 : If n > 1 : AUI::ObjectFree(k) : EndIf
    Case 3 : w = Random(450) : h = Random(340) : AUI::ControlResize(tabs, 100, 50, w, h)
    Case 4 : If n : AUI::ControlSetText(k, Left("mmmmmmmmmmmmmmmmmmmm", 1 + Random(19))) : EndIf
    Case 5 : If n : AUI::TabsMove(k, Random(n)) : EndIf
    Case 6 : If n : x = MiddleX(k) : y = MiddleY(k) : Mouse(view, #WM_LBUTTONDOWN, x, y) : Mouse(view, #WM_MOUSEMOVE, Random(600), Random(400)) : If Random(1) : AUI::TabsSetVertical(tabs, 1 - on) : on = 1 - on : EndIf : Mouse(view, #WM_LBUTTONUP, Random(600), Random(400)) : EndIf
    Case 7 : If Random(9) = 0 : Shot() : EndIf
    Case 8 : If n : AUI::TabsSetClosable(k, Random(1)) : EndIf
  EndSelect
  n = AUI::TabsCount(tabs)
  If n And on ; die Breite sagt der breiteste, wenn er oben genug Platz hat
    strip = 0 : AUI::TabsSetVertical(tabs, 0) : AUI::ControlResize(tabs, 100, 50, 30000, h)
    For j = 0 To n - 1 : k = Wide(AUI::TabsGetPage(tabs, j)) : If k > strip : strip = k : EndIf : Next
    AUI::ControlResize(tabs, 100, 50, w, h) : AUI::TabsSetVertical(tabs, 1) : If strip > w / 2 : strip = w / 2 : EndIf
    detail$ = Wrong(100, 50, w, h, strip) : If detail$ : ok = #False : detail$ = ": Schritt " + Str(i) + ", " + detail$ : Break : EndIf
  EndIf
Next : Check(ok, "1500 zufällige Schritte gleich Modell", detail$) : AUI::ObjectFree(tabs) : Gather()

; --- Freigeben ---

For j = 1 To 3 ; beim ersten Mal entstehen noch Schriften und Zeichenflächen, die bleiben
  If j = 2 : before = AUI::TestCounter(0) : EndIf
  Four(view) : For i = 1 To 50 : AUI::TabsSetVertical(tabs, i & 1) : If i % 10 = 0 : Shot() : EndIf : Next : AUI::ObjectFree(tabs) : Shot()
Next : CheckQuad(AUI::TestCounter(0), before, "oft umgestellt: kein Leck")
FreeMemory(image) : CheckQuad(AUI::Shutdown(), 0, "Shutdown ohne Leck")
CheckMask("TabsSetVertical", 0, "TabsSetVertical hält die ABI ein")
TestEnd()
