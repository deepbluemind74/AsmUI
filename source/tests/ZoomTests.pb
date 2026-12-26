; ZoomTests.pb - prüft ViewSetZoom: gleiche Bilder wie bei echter Skalierung, Lage der View, Layout, Eingaben, Aufklappfenster
;
; 150 % bei 96 DPI müssen Pixel für Pixel so aussehen wie 100 % bei 144 DPI, das ist der wichtigste Vergleich. Zufällige Zooms
; rechnen die Modelle in ScrollTests.pb, ListTests.pb, TableTests.pb und LayoutTests.pb mit.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Chart.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

#Shots = 40
#WM_DPICHANGED_AFTERPARENT = $2E3

Global ThreadResult, Picture, Turn, Inside, PaintW.f, PaintH.f, MouseX.f, MouseY.f, Dim Kept(#Shots), Dim Wide(#Shots), Dim High(#Shots), Kept, Dim C(20), Menu

Procedure ForeignThread(handle)
  ThreadResult = AUI::ViewSetZoom(handle, 150) + AUI::ViewGetZoom(handle)
  If AUI::LastError() <> AUI::#ErrorCode_WrongThread : ThreadResult = -1 : EndIf
EndProcedure

Procedure.l Draw(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Select Event
    Case AUI::#Custom_Paint
      PaintW = X : PaintH = Y
      AUI::PaintBox(0, 0, X, Y, $C07040, 6, 1) : AUI::PaintCircle(30, 25, 14.5, $3643F4, 2) : AUI::PaintLine(5, 47, X - 5, 47, $50AF4C, 1) : AUI::PathMove(60, 10) : AUI::PathCurve(80, 60, 90, -10, 120, 40) : AUI::PathStroke($F39621, 3)
      AUI::PaintText(60, 5, 70, 40, "Eigener Text, lang", 0, AUI::#Text_Wrap | AUI::#Text_Bold, 11) : AUI::PaintLine(5, 52, 5 + AUI::PaintTextWidth("messen", 0, 0), 52, 0, 1) : AUI::PaintPicture(5, 5, 14, 14, Picture, $0000FF, 200)
      If Inside : AUI::ViewSetZoom(view, Inside) : Inside = 0 : AUI::PaintBox(0, 0, 10, 10, 0, 0, 0) : AUI::PaintText(0, 0, 50, 20, "danach", 0, 0, 0) : EndIf
    Case AUI::#Custom_MouseMove : MouseX = X : MouseY = Y
  EndSelect
EndProcedure

; Hebt das Bild eines Fensters auf
Procedure Keep(window, name$)
  Protected box.RECT, w, h
  GetClientRect_(window, @box) : w = box\right : h = box\bottom : If w * h > #W * #H : h = #W * #H / w : EndIf
  If w = 0 Or h = 0 : Check(0, "Fenster fehlt: " + name$) : w = 1 : h = 1 : Else : Capture(window, w, h, #True) : EndIf
  If Kept(Kept) : FreeMemory(Kept(Kept)) : EndIf
  Wide(Kept) = w : High(Kept) = h : Kept(Kept) = AllocateMemory(w * h * 4) : CopyMemory(*Image, Kept(Kept), w * h * 4) : Kept + 1
EndProcedure

; Dasselbe noch einmal: Größe und jedes Pixel müssen gleich sein
Procedure Same(window, name$)
  Protected box.RECT, x, *a.Long, *b.Long
  GetClientRect_(window, @box)
  If box\right <> Wide(Kept) Or box\bottom < High(Kept) : Check(0, name$, ": " + Str(box\right) + "x" + Str(box\bottom) + " statt " + Str(Wide(Kept)) + "x" + Str(High(Kept))) : Kept + 1 : ProcedureReturn : EndIf
  Capture(window, Wide(Kept), High(Kept), #True) : *a = *Image : *b = Kept(Kept)
  For x = 0 To Wide(Kept) * High(Kept) - 1
    If (*a\l ! *b\l) & $FFFFFF : Break : EndIf : *a + 4 : *b + 4
  Next
  Check(Bool(x = Wide(Kept) * High(Kept)), name$, ": Pixel " + Str(x % Wide(Kept)) + "," + Str(x / Wide(Kept)) + " von " + Str(Wide(Kept)) + "x" + Str(High(Kept))) : Kept + 1
EndProcedure

Procedure Take(window, name$)
  If Turn : Same(window, name$) : Else : Keep(window, name$) : EndIf
EndProcedure

; Geht alle Zustände durch. scale = Pixel je Einheit
Procedure Walk(scale.f, name$)
  Protected i, point.POINT
  Kept = 0 : Pump() : Take(window, name$)
  Mouse(view, #WM_MOUSEMOVE, 20 * scale, 20 * scale) : Pump() : Take(window, name$ + ", Maus über dem Button") : Mouse(view, #WM_MOUSELEAVE, 0, 0)
  AUI::ControlFocus(C(1)) : AUI::TextFieldSelect(C(1), 2, 7) : Pump() : Take(window, name$ + ", Auswahl im Textfeld") : GetCaretPos_(@point)
  If Turn : CheckQuad(point\x << 32 | point\y, Kept(#Shots), name$ + ", Lage des Textcursors") : Else : Kept(#Shots) = point\x << 32 | point\y : EndIf
  AUI::ControlFocus(C(2)) : AUI::TextFieldSelect(C(2), 60, 90) : Pump() : Take(window, name$ + ", Auswahl im Editor")
  AUI::ControlFocus(C(3)) : Key(#VK_F4) : Take(AUI::TestPopup(0, 0), name$ + ", Klappliste") : Key(#VK_DOWN) : Take(AUI::TestPopup(0, 0), name$ + ", Klappliste, nächster Eintrag") : Key(#VK_ESCAPE)
  AUI::MenuShow(Menu, C(0)) : Key(#VK_DOWN) : Take(AUI::TestMenu(3, 1), name$ + ", Menü") : Key(#VK_DOWN) : Key(#VK_RIGHT) : Pump() : Take(AUI::TestMenu(3, 2), name$ + ", Untermenü") : Key(#VK_ESCAPE) : Key(#VK_ESCAPE)
  Mouse(view, #WM_MOUSEMOVE, 20 * scale, 20 * scale) : Send(#WM_TIMER, 1, 0) : Take(AUI::TestPopup(view, 3), name$ + ", Tooltip") : Mouse(view, #WM_MOUSELEAVE, 0, 0)
  AUI::ControlSetValue(C(4), 9) : AUI::ControlSetScrollX(C(5), 33) : AUI::ControlSetValue(C(5), 41) : Pump() : Take(window, name$ + ", gescrollt") : AUI::ControlSetValue(C(4), 0) : AUI::ControlSetScrollX(C(5), 0) : AUI::ControlSetValue(C(5), 0)
  AUI::ControlFocus(C(0)) : Pump() : Clicks = 0
EndProcedure

Procedure GetBox(*box.RECT)
  GetWindowRect_(window, *box) : MapWindowPoints_(0, WindowID(0), *box, 2)
EndProcedure

Procedure CheckBox(x, y, w, h, name$)
  Protected box.RECT
  GetBox(@box) : Check(Bool(box\left = x And box\top = y And box\right = x + w And box\bottom = y + h), name$, Edges(@box))
EndProcedure

Procedure.s BoxOf(handle)
  ProcedureReturn Str(AUI::TestGet(handle, 1)) + "," + Str(AUI::TestGet(handle, 2)) + "," + Str(AUI::TestGet(handle, 3)) + "," + Str(AUI::TestGet(handle, 4))
EndProcedure

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

Define i, k, a, b, sub, page, chart, thread, text$, row, box.RECT, before.POINT, after.POINT, size.POINT

OpenTestWindow(0, #W, #H)
CheckQuad(AUI::ViewSetZoom(1, 100), 0, "ViewSetZoom ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ViewSetZoom ohne Init")
CheckQuad(AUI::ViewGetZoom(1), 0, "ViewGetZoom ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "ViewGetZoom ohne Init")
AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
Picture = AUISvg::Parse("<svg viewBox='0 0 24 24'><path d='M4 6h16M4 12h10M4 18h13' fill='none' stroke='currentColor' stroke-width='2'/><circle cx='19' cy='12' r='3' fill='#e33'/></svg>")

; --- Fehler und Grenzen ---

CheckQuad(AUI::ViewGetZoom(view), 100, "am Anfang 100 %") : a = AUI::ButtonCreate(view, 10, 10, 50, 30, "")
CheckQuad(AUI::ViewSetZoom(4711, 100), 0, "ViewSetZoom, falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "ViewSetZoom, falsches Handle")
CheckQuad(AUI::ViewGetZoom(4711), 0, "ViewGetZoom, falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "ViewGetZoom, falsches Handle")
CheckQuad(AUI::ViewSetZoom(a, 100), 0, "ViewSetZoom, Button") : CheckError(AUI::#ErrorCode_WrongType, "ViewSetZoom, Button")
CheckQuad(AUI::ViewGetZoom(a), 0, "ViewGetZoom, Button") : CheckError(AUI::#ErrorCode_WrongType, "ViewGetZoom, Button")
thread = CreateThread(@ForeignThread(), view) : WaitThread(thread) : CheckQuad(ThreadResult, 0, "fremder Thread")
For i = 0 To 7
  k = PeekL(?Limits + i * 8) : CheckQuad(AUI::ViewSetZoom(view, k), 1, Str(k) + " %") : CheckQuad(AUI::ViewGetZoom(view), PeekL(?Limits + i * 8 + 4), Str(k) + " %, begrenzt")
Next
AUI::ViewSetZoom(view, 100) : CheckText(BoxOf(a), "10,10,60,40", "zurück auf 100 %") : AUI::ObjectFree(a)

; --- Die View selbst bleibt, wo und wie groß sie ist ---

AUI::ViewResize(view, 11, 13, 300, 200) : AUI::ViewSetZoom(view, 250) : CheckBox(11, 13, 300, 200, "Lage bei 250 %") : AUI::ViewResize(view, 20, 30, 301, 201) : CheckBox(20, 30, 301, 201, "ViewResize bei 250 %")
AUI::TestSetDpi(view, 144) : CheckQuad(AUI::ViewGetZoom(view), 250, "der Zoom bleibt bei anderer DPI") : CheckBox(30, 45, 452, 302, "Lage bei 144 DPI und 250 %")
a = AUI::ButtonCreate(view, 10, 10, 50, 30, "") : CheckText(BoxOf(a), "38,38,225,150", "144 DPI und 250 %")
If GetDpiForWindow(window) = 96 ; so meldet Windows einen anderen Bildschirm
  Send(#WM_DPICHANGED_AFTERPARENT, 0, 0) : CheckText(BoxOf(a), "25,25,150,100", "Meldung von Windows: der Zoom bleibt") : CheckQuad(AUI::ViewGetZoom(view), 250, "auch ViewGetZoom") : CheckBox(20, 30, 301, 201, "Lage nach der Meldung")
Else
  PrintN("NOT TESTED  Meldung von Windows, der Bildschirm hat keine 96 DPI")
EndIf
AUI::TestSetDpi(view, 96) : AUI::ObjectFree(a)

; --- LayoutFill füllt das, was von der View zu sehen ist ---

AUI::ViewSetZoom(view, 100) : AUI::ViewResize(view, 0, 0, 400, 300) : row = AUI::RowCreate(view, 10) : a = AUI::ButtonCreate(view, 0, 0, 0, 0, "") : b = AUI::ButtonCreate(view, 0, 0, 0, 0, "") : AUI::LayoutAdd(row, a, 50, 0) : AUI::LayoutAdd(row, b, 10, 1) : AUI::LayoutFill(row, 10)
CheckText(BoxOf(a) + " " + BoxOf(b), "10,10,60,290 70,10,390,290", "Zeile bei 100 %")
AUI::ViewSetZoom(view, 200) : CheckText(BoxOf(a) + " " + BoxOf(b), "20,20,120,280 140,20,380,280", "Zeile bei 200 %")
AUI::ViewSetZoom(view, 50) : CheckText(BoxOf(a) + " " + BoxOf(b), "5,5,30,295 35,5,395,295", "Zeile bei 50 %")
AUI::ViewResize(view, 0, 0, 200, 100) : CheckText(BoxOf(b), "35,5,195,95", "neue Größe bei 50 %") : AUI::ControlShow(a, 0) : AUI::LayoutFill(row, 3)
For i = 25 To 400 Step 7 : AUI::ViewSetZoom(view, i) : k = AUI::TestGet(b, 3) : If k > 200 : Break : EndIf : Next : Check(Bool(i > 400), "nirgends über den Rand hinaus", ": " + Str(k) + " bei " + Str(i) + " %")
AUI::ViewResize(view, 0, 0, 2147483647, 100) : AUI::ViewSetZoom(view, 25) : AUI::ViewSetZoom(view, 400) : CheckQuad(AUI::LastError(), 0, "riesige View") : AUI::ObjectFree(row) : AUI::ObjectFree(a) : AUI::ObjectFree(b)

; --- Pixelgleich mit echter Skalierung ---

AUI::ViewSetZoom(view, 100) : AUI::ViewResize(view, 0, 0, 600, 480)
C(0) = AUI::ButtonCreate(view, 8, 8, 110, 30, "Button") : AUI::ControlSetPicture(C(0), Picture) : AUI::ControlSetTooltip(C(0), "Ein Hinweis, der so lang ist, dass er nicht in eine einzige Zeile passt und deshalb umbricht.")
AUI::LabelCreate(view, 126, 8, 90, 34, "Label mit Umbruch und …", AUI::#Label_Wrap) : AUI::ControlSetValue(AUI::CheckboxCreate(view, 8, 44, 100, 24, "Checkbox"), 1) : AUI::ControlSetValue(AUI::SwitchCreate(view, 110, 44, 100, 24, "Schalter"), 1) : AUI::ControlSetValue(AUI::OptionCreate(view, 8, 70, 100, 24, "Option", 0), 1)
C(1) = AUI::TextFieldCreate(view, 220, 8, 120, 30, "Textfeld") : a = AUI::NumberFieldCreate(view, 220, 44, 90, 30, 0, 99) : AUI::ControlSetValue(a, 42) : AUI::ControlSetValue(AUI::SliderCreate(view, 110, 72, 100, 22, 0, 100), 37) : AUI::ControlSetValue(AUI::ProgressCreate(view, 220, 82, 120, 8, 0, 100), 63) : AUI::ControlSetValue(AUI::KnobCreate(view, 350, 8, 50, 50, 0, 100), 71)
For i = 1 To 9 : text$ + "Absatz " + Str(i) + " mit Text für einen Umbruch." + #LF$ : Next : C(2) = AUI::EditorCreate(view, 8, 100, 150, 90, text$)
C(3) = AUI::ComboCreate(view, 165, 100, 110, 28) : C(4) = AUI::ListCreate(view, 165, 132, 110, 60) : For i = 0 To 12 : AUI::ListAdd(C(3), "Auswahl " + Str(i)) : AUI::ListAdd(C(4), "Eintrag " + Str(i)) : Next : AUI::ListSetPicture(C(4), 1, Picture) : AUI::ControlSetValue(C(3), 1)
a = AUI::TableCreate(view, 282, 100, 118, 92) : AUI::TableAddColumn(a, "Name", 70, 0) : AUI::TableAddColumn(a, "Zahl", 60, AUI::#Column_Right | AUI::#Column_Number) : For i = 0 To 5 : AUI::ListAdd(a, "Zeile " + Str(i) + #LF$ + Str(i * 7)) : Next : AUI::TableSort(a, 0, 1)
C(5) = AUI::ScrollAreaCreate(view, 8, 196, 120, 90) : AUI::ScrollAreaSetHorizontal(C(5), 1) : For i = 0 To 5 : AUI::CheckboxCreate(C(5), i * 9, i * 27, 120, 24, "Zeile " + Str(i)) : Next
a = AUI::TabsCreate(view, 134, 196, 130, 60) : page = AUI::TabsAdd(a, "Eins") : AUI::TabsAdd(a, "Zwei") : AUI::LabelCreate(page, 5, 3, 90, 20, "Seite", 0) : AUI::GroupCreate(view, 134, 262, 130, 30, "Gruppe")
C(6) = AUI::CustomCreate(view, 270, 196, 130, 56, "eigenes", AUI::#Role_General, @Draw(), 0) : chart = AUIChart::Create(view, 405, 8, 190, 180, "Diagramm", AUIChart::#Type_Bar) : a = AUIChart::SeriesAdd(chart, "Nord") - 1 : AUIChart::ValueAdd(chart, a, 12.5) : AUIChart::ValueAdd(chart, a, 7)
AUI::ImageCreate(view, 270, 256, 40, 36, Picture)
Menu = AUI::MenuCreate(view) : AUI::ControlSetPicture(AUI::MenuAdd(Menu, "Erster" + #TAB$ + "Strg+E"), Picture) : sub = AUI::MenuAddSub(Menu, "Mehr") : AUI::MenuAdd(sub, "Unterpunkt") : AUI::MenuAdd(sub, "") : AUI::MenuAdd(sub, "Noch einer")
AUI::ControlFocus(C(0)) : Walk(1, "vorher") ; ab jetzt beginnt jeder Durchgang mit demselben Fokus
For i = 0 To 7 ; erst die echte Skalierung, dann der Zoom. Die View ist beide Male gleich viele Pixel groß
  a = PeekL(?Pairs + i * 8) : b = PeekL(?Pairs + i * 8 + 4) : k = a * b / 100 : text$ = Str(a) + " DPI mit " + Str(b) + " % wie " + Str(k) + " DPI"
  size\x = 600 * 96 : size\y = 480 * 96
  Turn = 0 : AUI::ViewSetZoom(view, 100) : AUI::TestSetDpi(view, k) : AUI::ViewResize(view, 0, 0, size\x / k, size\y / k) : Walk(k / 96, text$)
  Turn = 1 : AUI::TestSetDpi(view, a) : AUI::ViewSetZoom(view, b) : AUI::ViewResize(view, 0, 0, size\x / a, size\y / a) : Walk(k / 96, text$)
  Check(Bool(Abs(PaintW - 130) < 0.01 And Abs(PaintH - 56) < 0.01), text$ + ", Größe im eigenen Control", ": " + StrF(PaintW) + "x" + StrF(PaintH))
  Mouse(view, #WM_MOUSEMOVE, Round((270 + 40) * k / 96, #PB_Round_Nearest), Round((196 + 20) * k / 96, #PB_Round_Nearest)) : Check(Bool(Abs(MouseX - 40) <= 192 / k And Abs(MouseY - 20) <= 192 / k), text$ + ", Maus im eigenen Control", ": " + StrF(MouseX) + "," + StrF(MouseY)) : Mouse(view, #WM_MOUSELEAVE, 0, 0)
Next

; --- Was der Benutzer gerade tut, bleibt ---

AUI::TestSetDpi(view, 96) : AUI::ViewSetZoom(view, 100) : AUI::ViewResize(view, 0, 0, 600, 480) : AUI::ControlSetValue(C(4), 9) : AUI::ControlSetValue(C(5), 40) : AUI::ControlFocus(C(1)) : AUI::TextFieldSelect(C(1), 2, 5) : Pump() : k = AUI::TestList(C(4), 0) : GetCaretPos_(@before) : Clicks = 0
AUI::ViewSetZoom(view, 200) : Pump() : GetCaretPos_(@after)
CheckQuad(AUI::TestFocus(view), C(1), "der Fokus bleibt") : CheckText(Str(AUI::TextFieldSelectionStart(C(1))) + "," + Str(AUI::TextFieldSelectionLength(C(1))), "2,5", "die Auswahl bleibt") : CheckQuad(AUI::TestList(C(4), 0), k, "die Liste bleibt, wo sie war") : CheckQuad(AUI::ControlGetValue(C(5)), 40, "der Scrollbereich auch")
Check(Bool(Abs(after\x - 2 * before\x) <= 2 And Abs(after\y - 2 * before\y) <= 2), "der Textcursor geht mit", ": " + Str(before\x) + "," + Str(before\y) + " und " + Str(after\x) + "," + Str(after\y)) : CheckEvents(0, 0, 0, "kein Ereignis")
Mouse(view, #WM_MOUSEMOVE, 100, 40) : Check(Bool(AUI::TestGet(C(0), 0) & 16), "die Maus über dem Button bei 200 %") : AUI::ViewSetZoom(view, 25) : Check(Bool(AUI::TestGet(C(0), 0) & 16 = 0), "bei 25 % liegt er nicht mehr darunter") : Mouse(view, #WM_MOUSELEAVE, 0, 0)
Click(15, 5) : CheckEvents(1, AUI::#Event_Click, C(0), "Klick bei 25 %") : AUI::ViewSetZoom(view, 400) : Click(400, 100) : CheckEvents(1, AUI::#Event_Click, C(0), "Klick bei 400 %")
AUI::ViewSetZoom(view, 100) : AUI::ControlFocus(C(3)) : Key(#VK_F4) : Check(AUI::TestPopup(0, 0), "Klappliste offen") : AUI::ViewSetZoom(view, 150) : Pump() : CheckQuad(AUI::TestPopup(0, 0), 0, "ein neuer Zoom schließt sie, wie eine andere Skalierung") : AUI::MenuShow(Menu, C(0)) : AUI::ViewSetZoom(view, 125) : Pump() : CheckQuad(AUI::TestMenu(0, 0), 0, "auch ein Menü") : Clicks = 0

; Aus der Zeichenprozedur heraus: Der Aufruf gilt, und das Bild stimmt danach
Turn = 0 : Kept = 0 : AUI::ViewSetZoom(view, 175) : Pump() : Keep(window, "175 %") : AUI::ViewSetZoom(view, 100) : Pump() : Inside = 175 : AUI::CustomRedraw(C(6)) : Pump() : Kept = 0 : CheckQuad(AUI::ViewGetZoom(view), 175, "ViewSetZoom beim Zeichnen") : Same(window, "ViewSetZoom beim Zeichnen, danach stimmt das Bild")

; --- Unter 50 % bleibt jede dünne Linie zu sehen ---

AUI::ObjectFree(view) : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view) : a = AUI::TextFieldCreate(view, 40, 40, 400, 120, "") : AUI::ViewSetZoom(view, 25) : Shot()
i = GetSysColor_(#COLOR_BTNFACE) : Ground = RGB(Blue(i), Green(i), Red(i))
CheckPixel(60, 10, #Mark, "Rahmen oben bei 25 %") : CheckPixel(10, 25, #Mark, "Rahmen links bei 25 %") : CheckPixel(60, 20, #White, "Fläche bei 25 %") : CheckPixel(9, 25, #Ground, "daneben nichts") : AUI::ObjectFree(a)

; --- Sehr langer Text: Die Breite in Einheiten rechnet mit 64 Bit ---

Menu = AUI::MenuCreate(view) : AUI::MenuAdd(Menu, Space(1) + ReplaceString(Space(40000), " ", "W")) : a = AUI::ButtonCreate(view, 0, 0, 40, 20, "") : AUI::ViewSetZoom(view, 100) : AUI::MenuShow(Menu, a) : GetClientRect_(AUI::TestMenu(3, 1), @box) : k = box\right : Key(#VK_ESCAPE)
Check(Bool(k > 300), "Menü mit sehr langem Text", ": " + Str(k)) : AUI::ViewSetZoom(view, 200) : AUI::MenuShow(Menu, a) : GetClientRect_(AUI::TestMenu(3, 1), @box) : Key(#VK_ESCAPE) : Check(Bool(box\right = 2 * k Or box\right = GetSystemMetrics_(#SM_CXSCREEN)), "bei 200 % doppelt so breit", ": " + Str(box\right) + " statt " + Str(2 * k))

; --- Zwei Views, jede mit eigenem Zoom, und das Ende ---

b = AUI::ViewCreate(WindowID(0), 0, 420, 200, 100) : CheckQuad(AUI::ViewGetZoom(b), 100, "eine neue View beginnt bei 100 %") : AUI::ViewSetZoom(b, 300) : CheckQuad(AUI::ViewGetZoom(view), 200, "jede View hat ihren eigenen")
CheckMask("ViewSetZoom", 0, "ViewSetZoom hält die ABI ein") : CheckMask("ViewGetZoom", 0, "ViewGetZoom hält die ABI ein")
AUI::ObjectFree(Picture) : CheckQuad(AUI::Shutdown(), 0, "Shutdown, keine Lecks")
TestEnd()

DataSection
  Limits: : Data.l 25, 25, 24, 25, 0, 25, -5, 25, 400, 400, 401, 400, 2147483647, 400, 137, 137
  Pairs:  : Data.l 96, 150, 96, 200, 192, 50, 96, 125, 144, 200, 96, 50, 120, 80, 192, 150 ; DPI, Prozent
EndDataSection
