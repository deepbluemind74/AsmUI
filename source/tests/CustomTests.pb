; CustomTests.pb - prüft eigene Controls: Zeichnen, Eingaben, Rollen, Freigaben und Dialoge in ihrer Prozedur
;
; Gezeichnet wird möglichst dasselbe wie von einem eingebauten Control daneben, die Bilder müssen dann Pixel für
; Pixel gleich sein. Mit einem Screenreader prüft AccessCustomTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

Enumeration ; was eine Prozedur außer Protokollieren tut
  #Nothing : #FreeSelf : #FreeView : #CloseHost : #FreeAll : #Shut : #Loop : #LoopFree : #Reset : #Create : #Hide : #Focus
EndEnumeration

Structure INFO
  paints.l ; Aufrufe zum Zeichnen
  freed.l
  uses.l   ; Rückgabewert bei Eingaben
  on.l     ; bei welcher Nachricht etwas geschieht
  action.l
  scene.l  ; was zu sehen ist
  color.l
  drawing.l ; 1 = zeichnet gerade
  w.f
  h.f
EndStructure

Global Nested, Endless, Log$, Gone, FreedInfos, Busy, Depth, LoopEvents, Scene, Extra, Picture, Host, Other, ThreadResult, Text$, PaintError
Global NewList Keep.i()

Declare.l Proc(Control.i, *Info.INFO, Event.l, Value.l, X.f, Y.f)

Procedure Near(a.f, b.f, limit.f = 0.01) : ProcedureReturn Bool(Abs(a - b) <= limit) : EndProcedure

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

; Ein eigenes Control mit eigenen Daten
Procedure Make(parent, x, y, w, h, role = AUI::#Role_General, scene = 0, text$ = "")
  Protected *info.INFO = AllocateStructure(INFO)
  *info\scene = scene : *info\color = RGB(200, 30, 30)
  ProcedureReturn AUI::CustomCreate(parent, x, y, w, h, text$, role, @Proc(), *info)
EndProcedure

Declare SetInfo(control, scene, uses = 0, on = 0, action = 0)
Procedure Act(Control, action)
  Protected i, message.MSG, *own.INFO
  Select action
    Case #FreeSelf : AUI::ObjectFree(Control)
    Case #FreeView : AUI::ObjectFree(view)
    Case #CloseHost : DestroyWindow_(Host)
    Case #FreeAll : AUI::ObjectFree(Other) : AUI::ObjectFree(Control) : AUI::ObjectFree(view) : DestroyWindow_(Host)
    Case #Shut : If AUI::Shutdown() = -1 And AUI::LastError() = AUI::#ErrorCode_Busy : Busy + 1 : EndIf
    Case #Loop, #LoopFree ; wie ein Dialog: bearbeitet darin Nachrichten
      If Depth < 3
        Depth + 1 : AUI::CustomRedraw(Other) : *own = AUI::CustomInfo(Control) : If *own And *own\paints < 4 : AUI::ControlSetText(Control, "neu") : EndIf
        If action = #LoopFree : AUI::ObjectFree(Control) : EndIf
        For i = 1 To 20 : If PeekMessage_(@message, 0, 0, 0, #PM_REMOVE) : LoopEvents + 1 : TranslateMessage_(@message) : DispatchMessage_(@message) : EndIf : Next
        Depth - 1
      EndIf
    Case #Reset : AUI::CustomRedraw(Control) : AUI::CustomRedraw(Other)
    Case #Create : Extra + 1 : AddElement(Keep()) : Keep() = Make(view, Extra % 500, 300, 20, 20) : If Endless And Extra < 300 : SetInfo(Keep(), 1, 0, AUI::#Custom_Paint, #Create) : EndIf
    Case #Hide : AUI::ControlShow(Control, 0)
    Case #Focus : AUI::ControlFocus(Other)
  EndSelect
EndProcedure

Procedure Draw(Control, *Info.INFO, w.f, h.f)
  Protected i, width.f
  Select *Info\scene
    Case 1 : AUI::PaintBox(0, 0, w, h, *Info\color, 0, 0)
    Case 2 : AUI::PaintBox(0, 0, w / 2, h, *Info\color, 0, 0) : AUI::PaintBox(w / 2, 0, w - w / 2, h, *Info\color, 0, 0)
    Case 3 : AUI::PaintText(0, 0, w, h, Text$, AUI::ThemeGetColor(AUI::#Palette_Text), AUI::#Text_Center, 0)
    Case 4 : AUI::PaintPicture(0, 0, w, h, Picture, AUI::ThemeGetColor(AUI::#Palette_Text), 255)
    Case 5 : AUI::PaintFocus()
    Case 6 : AUI::PaintBox(0, 0, w, h, *Info\color, 4, 0) : AUI::PaintBox(0, 0, w, h, RGB(0, 0, 0), 4, 1)
    Case 7 : AUI::PaintCircle(w / 2, h / 2, h / 2, *Info\color, 0)
    Case 8 : AUI::PathArc(w / 2, h / 2, h / 2, 30, 360) : AUI::PathClose() : AUI::PathFill(*Info\color)
    Case 9 : AUI::PaintCircle(w / 2, h / 2, h / 2, *Info\color, 3)
    Case 10 : AUI::PaintLine(0, 10, w, 10, *Info\color, 1) : AUI::PaintLine(20, 0, 20, h, *Info\color, 2)
    Case 11 ; Zeichnen über den Rand hinaus und Clip
      AUI::PaintBox(-50, -50, w + 100, h + 100, *Info\color, 0, 0)
      AUI::PaintClip(10, 10, 20, 10) : AUI::PaintBox(0, 0, w, h, RGB(0, 0, 255), 0, 0)
      AUI::PaintClip(40, 0, 10, 10) : AUI::PaintBox(0, 0, w, h, RGB(0, 255, 0), 0, 0)
      AUI::PaintClip(5, 5, -3, 10) : AUI::PaintBox(0, 0, w, h, RGB(0, 0, 0), 0, 0)
      AUI::PaintClip(0, 0, w, h) : AUI::PaintBox(w - 5, h - 5, 5, 5, RGB(255, 255, 0), 0, 0)
    Case 12 ; Text genau so breit wie gemessen
      width = AUI::PaintTextWidth(Text$, *Info\uses & AUI::#Text_Bold, *Info\on)
      AUI::PaintText(0, 0, width, h, Text$, 0, *Info\uses, *Info\on)
    Case 13 : AUI::PaintText(0, 0, w, h, Text$, 0, *Info\uses, *Info\on)
    Case 14 ; Viertel oben rechts, daneben ein Dreieck und eine Kurve
      AUI::PathMove(20, 20) : AUI::PathArc(20, 20, 20, 0, 90) : AUI::PathClose() : AUI::PathFill(*Info\color)
      AUI::PathLine(50, 0) : AUI::PathLine(70, 0) : AUI::PathLine(50, 20) : AUI::PathFill(*Info\color)
      AUI::PathMove(80, 40) : AUI::PathCurve(80, 0, 120, 0, 120, 40) : AUI::PathStroke(*Info\color, 4)
    Case 15 : AUI::PaintBox(0, 0, w, h, RGBA(255, 0, 0, 128), 0, 0)
    Case 16 : AUI::PaintLine(5, 5, 35, 25, *Info\color, 4)
    Case 17 : For i = 0 To 99 : AUI::PathLine(i * w / 99, h / 2 + Sin(i / 5) * h / 3) : Next : AUI::PathStroke(*Info\color, 2)
    Case 18 : AUI::PaintBox(0, 0, w, h, *Info\color, 0, 5) : AUI::PaintText(4, 0, w, h, Text$, 0, 0, 20) : AUI::PaintPicture(0, 0, 20, 20, Picture, 0, 200) : AUI::PaintCircle(20, 20, 9, 0, 0) : AUI::PaintText(4, 0, w, h, Text$, 0, AUI::#Text_Bold, 0) : AUI::PaintLine(1, 1, 9, 5, 0, 1)
      PaintError = AUI::LastError()
  EndSelect
EndProcedure

Procedure.l Proc(Control.i, *Info.INFO, Event.l, Value.l, X.f, Y.f)
  Protected result, before = Gone
  If Event = AUI::#Custom_Free
    Gone + 1 : FreedInfos + 1
    If *Info\action And *Info\on = Event : Act(Control, *Info\action) : EndIf
    FreeStructure(*Info)
    ProcedureReturn 0
  EndIf
  *Info\w = X : *Info\h = Y : result = *Info\uses
  If Event = AUI::#Custom_RightDown And *Info\on = AUI::#Custom_RightUp : result = 1 : EndIf ; sonst folgt es nicht
  If Event = AUI::#Custom_Paint
    *Info\paints + 1 : If *Info\drawing : Nested + 1 : EndIf : *Info\drawing = 1 : Draw(Control, *Info, X, Y)
  Else
    Log$ + Str(Event) + ":" + Str(Value)
    If Event <= AUI::#Custom_MouseWheel And Event <> AUI::#Custom_MouseCancel : Log$ + "@" + StrF(X, 1) + "," + StrF(Y, 1) : EndIf
    Log$ + " "
  EndIf
  If *Info\action And *Info\on = Event : Act(Control, *Info\action) : EndIf
  If Event = AUI::#Custom_Paint And Gone = before : *Info\drawing = 0 : EndIf ; sonst ist *Info vielleicht weg
  ProcedureReturn result
EndProcedure

Procedure.s TakeLog()
  Protected result$ = Trim(Log$) : Log$ = "" : ProcedureReturn result$
EndProcedure

; Aufrufe zum Zeichnen seit dem letzten Mal
Procedure Paints(control)
  Protected *info.INFO = AUI::CustomInfo(control), count
  Pump() : If *info : count = *info\paints : *info\paints = 0 : EndIf
  ProcedureReturn count
EndProcedure

Procedure SetInfo(control, scene, uses = 0, on = 0, action = 0)
  Protected *info.INFO = AUI::CustomInfo(control)
  *info\scene = scene : *info\uses = uses : *info\on = on : *info\action = action : AUI::CustomRedraw(control)
EndProcedure

; Vergleicht zwei gleich große Ausschnitte des letzten Bilds. Ausgabe: Pixel, die abweichen, mit most > 0 nur im
; Blau und um mehr als das
Procedure Differ(x1, y1, x2, y2, w, h, most = 0)
  Protected x, y, one, two, count
  For y = 0 To h - 1 : For x = 0 To w - 1
    one = Pixel(x1 + x, y1 + y) : two = Pixel(x2 + x, y2 + y)
    If one <> two : one = one & $FF - two & $FF : count + Bool(most = 0 Or one > most Or one < -most) : EndIf
  Next : Next
  ProcedureReturn count
EndProcedure

; Pixel, die nicht aussehen wie der Hintergrund
Procedure Count(x1, y1, w, h, color = -1)
  Protected x, y, count
  For y = y1 To y1 + h - 1 : For x = x1 To x1 + w - 1
    If color = -1 : count + Bool(Pixel(x, y) <> Ground) : Else : count + Bool(Pixel(x, y) = color) : EndIf
  Next : Next
  ProcedureReturn count
EndProcedure

; Gedeckte Fläche in Pixeln, gemessen am Blau: Hintergrund -> 0
Procedure.d Area(x1, y1, w, h, color)
  Protected x, y, blue, sum, from = Ground & $FF, target = color & $FF
  For y = y1 To y1 + h - 1 : For x = x1 To x1 + w - 1 : blue = Pixel(x, y) & $FF : sum + blue - from : Next : Next
  ProcedureReturn 1.0 * sum / (target - from)
EndProcedure

Procedure Fresh(dpi = 96)
  If view : AUI::ObjectFree(view) : EndIf
  view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, dpi)
  SetWindowPos_(window, 0, 0, 0, #Wide, #High, #SWP_NOZORDER | #SWP_NOACTIVATE)
  Pump() : Clicks = 0 : Log$ = ""
EndProcedure

Procedure ForeignThread(unused)
  ThreadResult = AUI::CustomCreate(view, 0, 0, 9, 9, "", 0, @Proc(), 0) + AUI::CustomRedraw(Other) + AUI::PaintBox(0, 0, 9, 9, 0, 0, 0)
EndProcedure

Procedure Wheel(x, y, delta)
  Protected point.POINT : point\x = x : point\y = y : ClientToScreen_(window, @point)
  ProcedureReturn SendMessage_(window, #WM_MOUSEWHEEL, (delta & $FFFF) << 16, (point\x & $FFFF) | (point\y & $FFFF) << 16)
EndProcedure

Define a, b, c, d, i, k, n, x, y, w, h, dpi, ok, left, top, right, bottom, area, layout, before, role, event, action, *info.INFO, box.RECT, name$, variable

; --- Ohne Init und falsche Angaben ---

CheckQuad(AUI::CustomCreate(0, 0, 0, 9, 9, "", 0, @Proc(), 0), 0, "CustomCreate ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "CustomCreate ohne Init")
CheckQuad(AUI::PaintBox(0, 0, 9, 9, 0, 0, 0), 0, "PaintBox ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "PaintBox ohne Init")
AUI::Init() : OpenTestWindow(0, #W, #H) : Fresh() : Shot() : Ground = Pixel(300, 300)
CheckQuad(AUI::CustomCreate(view, 0, 0, 9, 9, "", 0, 0, 0), 0, "Prozedur 0") : CheckError(AUI::#ErrorCode_InvalidCallback, "Prozedur 0")
CheckQuad(AUI::CustomCreate(view, 0, 0, 9, 9, "", 0, @variable, 0), 0, "Variable statt Prozedur") : CheckError(AUI::#ErrorCode_InvalidCallback, "Variable statt Prozedur")
CheckQuad(AUI::CustomCreate(view, 0, 0, 9, 9, "", 0, -1, 0), 0, "Prozedur -1") : CheckError(AUI::#ErrorCode_InvalidCallback, "Prozedur -1")
CheckQuad(AUI::CustomCreate(12345, 0, 0, 9, 9, "", 0, @Proc(), 0), 0, "falsche View") : CheckError(AUI::#ErrorCode_InvalidHandle, "falsche View")
b = AUI::ButtonCreate(view, 0, 0, 50, 20, "b")
CheckQuad(AUI::CustomCreate(b, 0, 0, 9, 9, "", 0, @Proc(), 0), 0, "Button statt View") : CheckError(AUI::#ErrorCode_WrongType, "Button statt View")
For i = 0 To 1
  k = b : n = AUI::#ErrorCode_WrongType : name$ = " eines Buttons" : If i : k = 777 : n = AUI::#ErrorCode_InvalidHandle : name$ = " ohne Handle" : EndIf
  CheckQuad(AUI::CustomInfo(k), 0, "CustomInfo" + name$) : CheckError(n, "CustomInfo" + name$)
  CheckQuad(AUI::CustomRedraw(k), 0, "CustomRedraw" + name$) : CheckError(n, "CustomRedraw" + name$)
  CheckQuad(AUI::CustomState(k), 0, "CustomState" + name$) : CheckError(n, "CustomState" + name$)
  CheckQuad(AUI::CustomWidth(k), 0, "CustomWidth" + name$) : CheckError(n, "CustomWidth" + name$)
  CheckQuad(AUI::CustomHeight(k), 0, "CustomHeight" + name$) : CheckError(n, "CustomHeight" + name$)
  CheckQuad(AUI::CustomClick(k), 0, "CustomClick" + name$) : CheckError(n, "CustomClick" + name$)
  CheckQuad(AUI::CustomChange(k, 1), 0, "CustomChange" + name$) : CheckError(n, "CustomChange" + name$)
Next
CheckQuad(Gone, 0, "gescheitert heißt: kein #Custom_Free")
Procedure CheckOutside(result, name$) : CheckQuad(result, 0, name$ + " außerhalb") : CheckError(AUI::#ErrorCode_NotPainting, name$ + " außerhalb") : EndProcedure
CheckOutside(AUI::PaintBox(0, 0, 9, 9, 0, 0, 0), "PaintBox") : CheckOutside(AUI::PaintCircle(0, 0, 9, 0, 0), "PaintCircle") : CheckOutside(AUI::PaintLine(0, 0, 9, 9, 0, 1), "PaintLine")
CheckOutside(AUI::PaintText(0, 0, 9, 9, "x", 0, 0, 0), "PaintText") : CheckOutside(AUI::PaintTextWidth("x", 0, 0), "PaintTextWidth") : CheckOutside(AUI::PaintPicture(0, 0, 9, 9, 0, 0, 0), "PaintPicture")
CheckOutside(AUI::PaintFocus(), "PaintFocus") : CheckOutside(AUI::PaintClip(0, 0, 9, 9), "PaintClip") : CheckOutside(AUI::PathMove(0, 0), "PathMove") : CheckOutside(AUI::PathLine(0, 0), "PathLine")
CheckOutside(AUI::PathCurve(0, 0, 1, 1, 2, 2), "PathCurve") : CheckOutside(AUI::PathArc(0, 0, 1, 1, 2), "PathArc") : CheckOutside(AUI::PathClose(), "PathClose") : CheckOutside(AUI::PathFill(0), "PathFill") : CheckOutside(AUI::PathStroke(0, 1), "PathStroke") : CheckOutside(AUI::PathGradient(0, 0, 1, 1, 0), "PathGradient") : CheckOutside(AUI::PathGradientRadial(0, 0, 1, 0), "PathGradientRadial") : CheckOutside(AUI::PathGradientColor(0, 0), "PathGradientColor") : CheckOutside(AUI::PathDash(1, 1, 0), "PathDash")
Other = Make(view, 100, 100, 20, 20)
WaitThread(CreateThread(@ForeignThread(), 0)) : CheckQuad(ThreadResult, 0, "aus einem fremden Thread")

; --- Lage und Größe bei jeder Skalierung ---

ok = #True
For dpi = 96 To 240 Step 8
  Fresh(dpi)
  For i = 0 To 11
    x = 3 + i * 19 : y = 5 + i * 7 : a = Make(view, x, y, 13 + i % 3, 5, 0, 1)
  Next
  a = Make(view, 7, 121, 25, 11, 0, 2) : *info = AUI::CustomInfo(a) : *info\color = RGBA(200, 30, 30, 128)
  Shot()
  For i = 1 To 5 : k = AUI::TestGet(a, i) : If i = 1 : left = k : ElseIf i = 2 : top = k : ElseIf i = 3 : right = k : ElseIf i = 4 : bottom = k : EndIf : Next
  For y = top - 1 To bottom : For x = left - 1 To right
    If x < left Or x >= right Or y < top Or y >= bottom : k = Ground : Else : k = Pixel(left, top) : If k = Ground : ok = #False : EndIf : EndIf
    If Pixel(x, y) <> k : ok = #False : EndIf
  Next : Next
Next
Check(ok, "zwei Hälften nebeneinander füllen das Control genau, ohne Lücke und ohne Überlappung")
ok = #True
For dpi = 96 To 192 Step 6
  Fresh(dpi)
  For i = 0 To 7
    x = 3 + i * 37 : y = 5 + i * 13 : w = 21 + i : h = 9 + i : a = Make(view, x, y, w, h, 0, 1) : Shot()
    left = AUI::TestGet(a, 1) : top = AUI::TestGet(a, 2) : right = AUI::TestGet(a, 3) : bottom = AUI::TestGet(a, 4)
    If right <= #Wide And bottom <= #High
      If Count(left, top, right - left, bottom - top, $C81E1E) <> (right - left) * (bottom - top) Or Count(left - 1, top - 1, right - left + 2, bottom - top + 2) <> (right - left) * (bottom - top) : ok = #False : EndIf
    EndIf
    AUI::ObjectFree(a)
  Next
Next
Check(ok, "ein Rechteck in der Größe des Controls füllt es bei jeder Skalierung genau")

; --- Gleich wie eingebaut: Text, Bild, Fokus ---

Picture = AUISvg::Parse("<svg width='20' height='20'><path d='M2 2h16v9l-8 7-8-7z' fill='currentColor'/><circle cx='10' cy='8' r='3' fill='red'/></svg>")
For dpi = 96 To 192 Step 24
  Fresh(dpi) : name$ = " bei " + Str(dpi) + " DPI" : k = MulDiv_(1, dpi, 96) : Text$ = "Ägypten y"
  AUI::LabelCreate(view, 8, 8, 120, 24, Text$, AUI::#Label_Center) : AUI::ImageCreate(view, 8, 40, 32, 24, Picture)
  Make(view, 136, 8, 120, 24, 0, 3) : Make(view, 136, 40, 32, 24, 0, 4) : Shot()
  x = MulDiv_(8, dpi, 96) : y = MulDiv_(136, dpi, 96)
  CheckQuad(Differ(x, x, y, x, MulDiv_(120, dpi, 96), MulDiv_(24, dpi, 96)), 0, "Text wie ein Label" + name$)
  CheckQuad(Differ(x, MulDiv_(40, dpi, 96), y, MulDiv_(40, dpi, 96), MulDiv_(32, dpi, 96), MulDiv_(24, dpi, 96)), 0, "Bild wie ein ImageCreate" + name$)
  Check(Bool(Count(y, x, MulDiv_(120, dpi, 96), MulDiv_(24, dpi, 96)) > 50 And Count(y, MulDiv_(40, dpi, 96), MulDiv_(32, dpi, 96), MulDiv_(24, dpi, 96)) > 50), "beides ist zu sehen" + name$)
Next
Fresh() : a = Make(view, 8, 8, 80, 24, 0, 5) : b = AUI::CheckboxCreate(view, 8, 40, 80, 24, "") : c = AUI::LabelCreate(view, 8, 80, 80, 24, "", 0)
AUI::ControlFocus(a) : Shot() : CheckQuad(Count(8, 8, 80, 24), 0, "ohne Tastatur kein Fokusrahmen")
Key(#VK_TAB) : ShotAway() : k = Count(60, 40, 28, 24) : Dim save.l(80 * 24) : For y = 0 To 23 : For x = 0 To 79 : save(y * 80 + x) = Pixel(8 + x, 40 + y) : Next : Next
Key(#VK_TAB, #True) : ShotAway() : n = 0 : For y = 0 To 23 : For x = 30 To 79 : n + Bool(save(y * 80 + x) <> Pixel(8 + x, 8 + y)) : Next : Next
Check(Bool(k > 50 And n = 0), "derselbe Fokusrahmen wie bei der Checkbox", ": " + Str(k) + " " + Str(n))

; --- Formen ---

Fresh() : a = Make(view, 10, 10, 60, 60, 0, 7) : b = Make(view, 100, 10, 60, 60, 0, 8) : c = Make(view, 200, 10, 60, 60, 0, 9) : Shot()
Check(Bool(Abs(Area(0, 0, 90, 90, $C81E1E) - #PI * 900) < 10), "Fläche des Kreises", ": " + StrD(Area(0, 0, 90, 90, $C81E1E)))
Check(Bool(Differ(10, 10, 100, 10, 60, 60, 12) = 0 And Abs(Area(95, 0, 80, 90, $C81E1E) - #PI * 900) < 10), "ein ganzer Bogen ist derselbe Kreis", ": " + Str(Differ(10, 10, 100, 10, 60, 60)))
Check(Bool(Abs(Area(190, 0, 90, 90, $C81E1E) - #PI * (900 - 27 * 27)) < 6), "Ring nach innen", ": " + StrD(Area(190, 0, 90, 90, $C81E1E))) : CheckPixel(230, 40, #Ground, "Ring, die Mitte bleibt frei")
Ink(0, 0, 90, 90, Ground, @box) : Check(Bool(box\left = 10 And box\top = 10 And box\right = 70 And box\bottom = 70), "Kreis berührt den Rand", Edges(@box))
Fresh() : a = Make(view, 10, 10, 60, 40, 0, 10) : Shot()
CheckQuad(Count(0, 0, 90, 90, $C81E1E), 60 + 2 * 40 - 2, "waagerechte und senkrechte Linie sind scharf") : CheckPixel(10, 20, $C81E1E, "waagerecht in Zeile 10") : CheckPixel(29, 12, $C81E1E, "senkrecht, zwei Pixel um 20") : CheckPixel(30, 12, $C81E1E, "senkrecht, zwei Pixel um 20") : CheckPixel(31, 12, #Ground, "senkrecht, daneben nichts")
SetInfo(a, 16) : Shot() : Check(Bool(Abs(Area(0, 0, 90, 90, $C81E1E) - 4 * Sqr(30 * 30 + 20 * 20)) < 3), "schräge Linie, Länge mal Dicke", ": " + StrD(Area(0, 0, 90, 90, $C81E1E)))
SetInfo(a, 11) : Shot() : CheckPixel(9, 9, #Ground, "über den Rand hinaus") : CheckPixel(10, 10, $C81E1E, "über den Rand hinaus") : CheckQuad(Count(0, 0, 90, 90, $0000FF), 200, "Clip") : CheckQuad(Count(0, 0, 90, 90, $00FF00), 100, "der nächste ersetzt ihn") : CheckQuad(Count(0, 0, 90, 90, 0), 0, "leerer Clip") : CheckQuad(Count(0, 0, 90, 90, $FFFF00), 25, "wieder alles") : CheckPixel(20, 20, $0000FF, "Clip, linke obere Ecke")
CheckQuad(Count(0, 0, 90, 90), 60 * 40, "nichts außerhalb des Controls")
AUI::ControlResize(a, 10, 10, 140, 60) : SetInfo(a, 14) : Shot()
Check(Bool(Abs(Area(0, 0, 55, 60, $C81E1E) - #PI * 100) < 4), "Viertel", ": " + StrD(Area(0, 0, 55, 60, $C81E1E))) : CheckPixel(36, 24, $C81E1E, "Viertel oben rechts") : CheckPixel(24, 24, #Ground, "links davon nichts") : Check(Bool(Abs(Area(58, 0, 25, 60, $C81E1E) - 200) < 4), "Dreieck, PathLine beginnt einen neuen Pfad", ": " + StrD(Area(58, 0, 25, 60, $C81E1E)))
CheckPixel(110, 20, $C81E1E, "Kurve, der höchste Punkt") : CheckPixel(110, 40, #Ground, "Kurve, darunter nichts") : CheckPixel(90, 48, $C81E1E, "Kurve, Anfang") : CheckPixel(130, 48, $C81E1E, "Kurve, Ende")
SetInfo(a, 15) : Shot() : k = Pixel(20, 20) & $FF - (Ground & $FF) / 2 : n = Pixel(20, 20) >> 16 - ((Ground >> 16) + 255) / 2 : Check(Bool(Abs(k) < 3 And Abs(n) < 3), "halb durchsichtig", ": $" + Hex(Pixel(20, 20)))
SetInfo(a, 6) : Shot() : CheckPixel(10, 40, 0, "Rahmen") : CheckPixel(11, 40, $C81E1E, "Fläche") : Check(Bool(Pixel(10, 10) = Ground And Pixel(12, 12) <> Ground), "runde Ecke")

; --- Text messen, Größe, Ausrichtung ---

ok = #True : Text$ = "Wärmepumpe 23 °C"
For dpi = 96 To 192 Step 16
  Fresh(dpi)
  For i = 0 To 5
    a = Make(view, 3 + i, 10, 290, 40) : k = 0 : If i & 1 : k = AUI::#Text_Bold : EndIf
    b = Make(view, 3 + i, 60, 290, 40) : n = Val(StringField("0,12,9,20,13,8", i + 1, ","))
    SetInfo(a, 12, k, n) : SetInfo(b, 13, k, n) : Shot() : x = MulDiv_(3 + i, dpi, 96)
    Ink(x, MulDiv_(10, dpi, 96), 590, MulDiv_(50, dpi, 96), Ground, @box) : left = box\left : right = box\right : Ink(x, MulDiv_(60, dpi, 96), 590, MulDiv_(100, dpi, 96), Ground, @box)
    If left <> box\left Or right <> box\right Or right - left < 60 : ok = #False : EndIf
    AUI::ObjectFree(a) : AUI::ObjectFree(b)
  Next
Next
Check(ok, "ein Kasten so breit wie PaintTextWidth kürzt nie")
Fresh() : Text$ = "Hg" : a = Make(view, 100, 100, 200, 100)
Macro TextBox(flags, size) : SetInfo(a, 13, flags, size) : Shot() : Ink(90, 90, 310, 210, Ground, @box) : EndMacro
TextBox(0, 0) : left = box\left : h = box\bottom - box\top : k = Count(100, 100, 200, 100) : Check(Bool(box\left < 104 And Abs(box\top + box\bottom - 300) < 8), "links, senkrecht mittig", Edges(@box))
TextBox(AUI::#Text_Right | AUI::#Text_Top, 0) : Check(Bool(box\right > 296 And box\top < 108), "rechts oben", Edges(@box))
TextBox(AUI::#Text_Center | AUI::#Text_Bottom, 0) : Check(Bool(Abs(box\left + box\right - 400) < 4 And box\bottom > 192), "zentriert unten", Edges(@box))
TextBox(3, 0) : Check(Bool(box\left = left), "rechts und zentriert zugleich zählt wie links", Edges(@box))
TextBox(0, 24) : Check(Bool(Abs((box\bottom - box\top) - 2 * h) <= 2), "doppelte Größe", Edges(@box))
TextBox(AUI::#Text_Bold, 0) : Check(Bool(Area(90, 90, 220, 120, 0) > 1.2 * k * 0.4 And Count(100, 100, 200, 100) > k), "fett")
Text$ = "eins zwei drei vier fünf sechs sieben acht neun zehn elf zwölf" : TextBox(AUI::#Text_Wrap | AUI::#Text_Top, 0) : Check(Bool(box\bottom - box\top > 20), "mehrzeilig", Edges(@box))
TextBox(0, 0) : Check(Bool(box\bottom - box\top < 16 And box\right <= 300 And box\right > 280), "zu lang, einzeilig gekürzt", Edges(@box))

; --- Wann gezeichnet wird ---

Procedure CheckPaints(control, count, name$) : CheckQuad(Paints(control), count, name$) : EndProcedure
Fresh() : a = Make(view, 10, 10, 60, 40, AUI::#Role_Slider, 1, "Name") : AUI::ControlSetRange(a, 0, 10) : CheckPaints(a, 1, "nach dem Anlegen einmal")
InvalidateRect_(window, 0, 0) : CheckPaints(a, 0, "aufgedeckt: gar nicht") : Capture(window, #Wide, #High, #True) : CheckPaints(a, 0, "WM_PRINTCLIENT: gar nicht")
For i = 1 To 5 : AUI::CustomRedraw(a) : Next : CheckPaints(a, 1, "fünfmal CustomRedraw: einmal") : AUI::CustomRedraw(a) : Capture(window, #Wide, #High, #True) : CheckPaints(a, 1, "WM_PRINTCLIENT zeichnet, was noch fehlt")
Mouse(view, #WM_MOUSEMOVE, 20, 20) : AUI::CustomState(a) : Send(#WM_MOUSELEAVE, 0, 0) : Paints(a) : AUI::ControlSetValue(a, 5) : CheckPaints(a, 1, "neuer Wert") : AUI::ControlSetValue(a, 5) : CheckPaints(a, 0, "gleicher Wert")
AUI::ControlSetText(a, "Neu") : CheckPaints(a, 1, "neuer Text") : Check(Bool(AUI::ControlGetText(a) = "Neu"), "neuer Text") : AUI::ControlEnable(a, 0) : CheckPaints(a, 1, "gesperrt") : AUI::ControlEnable(a, 1) : CheckPaints(a, 1, "entsperrt")
AUI::ControlShow(a, 0) : CheckPaints(a, 0, "versteckt") : AUI::CustomRedraw(a) : AUI::ControlSetValue(a, 6) : CheckPaints(a, 0, "versteckt geändert") : AUI::ControlShow(a, 1) : CheckPaints(a, 1, "wieder da")
AUI::ThemeSet(AUI::#Theme_Dark) : CheckPaints(a, 1, "dunkel") : AUI::ThemeSet(AUI::#Theme_Light) : CheckPaints(a, 1, "hell") : AUI::ThemeSetColor(AUI::#Theme_Light, AUI::#Palette_Accent, RGB(1, 2, 3)) : CheckPaints(a, 1, "andere Akzentfarbe") : AUI::ThemeSetColor(AUI::#Theme_Light, AUI::#Palette_Accent, AUI::#Palette_Default) : CheckPaints(a, 1, "wieder die übliche")
Dim colors.l(4) : colors(0) = 0 : colors(1) = $FFFFFF : colors(2) = $FFFF00 : colors(3) = 0 : colors(4) = $00FF00
AUI::TestContrast(#MB_OK + 1, @colors()) : InvalidateRect_(window, 0, 0) : CheckPaints(a, 1, "hoher Kontrast") : AUI::TestContrast(0, 0) : InvalidateRect_(window, 0, 0) : Paints(a)
AUI::TestSetDpi(view, 144) : CheckPaints(a, 1, "andere Skalierung") : AUI::TestSetDpi(view, 96) : CheckPaints(a, 1, "zurück") : AUI::ControlResize(a, 20, 20, 60, 40) : CheckPaints(a, 1, "verschoben")
AUI::ControlResize(a, 20, 20, 61, 42) : *info = AUI::CustomInfo(a) : CheckPaints(a, 1, "andere Größe") : Check(Bool(*info\w = 61 And *info\h = 42 And AUI::CustomWidth(a) = 61 And AUI::CustomHeight(a) = 42), "Breite und Höhe") : AUI::ControlResize(a, 20, 20, -5, 42) : CheckQuad(AUI::CustomWidth(a), 0, "negative Breite") : CheckPaints(a, 0, "ohne Fläche")
AUI::ControlResize(a, 20, 20, 60, 40) : SetInfo(a, 1, 0, AUI::#Custom_Paint, #Reset) : CheckPaints(a, 1, "CustomRedraw beim Zeichnen bleibt ohne Wirkung") : SetInfo(a, 1) : Paints(a)

; Im Scrollbereich: Scrollen zeichnet nur, was neu hereinkommt
Fresh() : area = AUI::ScrollAreaCreate(view, 10, 10, 200, 100) : a = Make(area, 10, 10, 60, 30, 0, 1) : b = Make(area, 10, 300, 60, 30, 0, 1) : AUI::LabelCreate(area, 0, 500, 10, 10, "", 0)
CheckPaints(a, 1, "im Bereich zu sehen") : CheckPaints(b, 0, "weiter unten noch nicht") : AUI::ControlSetValue(area, 20) : CheckPaints(a, 0, "gescrollt") : Shot() : CheckPixel(25, 12, $C81E1E, "der untere Teil") : CheckPixel(25, 5, #Ground, "oben abgeschnitten") : CheckQuad(Count(0, 0, 300, 120, $C81E1E), 60 * 20, "abgeschnitten")
AUI::ControlSetValue(area, 270) : CheckPaints(b, 1, "erst jetzt zu sehen") : AUI::ControlReveal(a) : CheckPaints(a, 0, "a war schon gezeichnet") : AUI::ControlShow(area, 0) : AUI::CustomRedraw(a) : CheckPaints(a, 0, "Bereich versteckt") : AUI::ControlShow(area, 1) : CheckPaints(a, 1, "Bereich wieder da")
Check(Bool(Wheel(30, 30, -120) = 0 And AUI::ControlGetValue(area) > 0), "Mausrad scrollt über einem eigenen Control") : Log$ = "" : AUI::ControlSetValue(area, 0) : SetInfo(a, 1, 1) : Mouse(view, #WM_MOUSEMOVE, 30, 30) : TakeLog() : Wheel(30, 30, 240) : CheckText(TakeLog(), "6:240@10.0,10.0", "Mausrad") : CheckQuad(AUI::ControlGetValue(area), 0, "1 heißt: der Bereich scrollt nicht")

; Mehrere Streifen: Eine große Fläche malt AsmUI in Teilen, die Prozedur merkt davon nichts
Fresh() : SetWindowPos_(window, 0, 0, 0, #W, #H, #SWP_NOZORDER | #SWP_NOACTIVATE) : a = Make(view, 0, 0, #W, #H, 0, 7) : CheckPaints(a, 1, "großes Control, einmal")
Capture(window, #W, #H) : ok = #True : For y = 0 To #H / 2 - 1 : If PeekL(*Image + (y * #W + 550) * 4) <> PeekL(*Image + ((#H - 1 - y) * #W + 550) * 4) Or PeekL(*Image + (y * #W + 420) * 4) & $FFFFFF <> PeekL(*Image + ((#H - 1 - y) * #W + 420) * 4) & $FFFFFF : ok = #False : EndIf : Next : Check(ok, "über alle Streifen spiegelgleich")

; Zeilen und Spalten bestimmen die Größe
Fresh() : layout = AUI::RowCreate(view, 10) : a = Make(view, 0, 0, 0, 0, 0, 1) : b = Make(view, 0, 0, 0, 0, 0, 1) : AUI::LayoutAdd(layout, a, 50, 0) : AUI::LayoutAdd(layout, b, 50, 1) : AUI::ControlResize(layout, 0, 0, 300, 40) : Paints(a)
*info = AUI::CustomInfo(b) : Check(Bool(AUI::CustomWidth(b) = 240 And *info\w = 240 And *info\h = 40), "Layout", ": " + Str(AUI::CustomWidth(b)))

; --- Maus und Tastatur ---

Fresh() : a = Make(view, 10, 10, 60, 40) : SetInfo(a, 1, 1) : b = AUI::ButtonCreate(view, 200, 10, 60, 40, "b") : Pump() : Log$ = ""
Mouse(view, #WM_MOUSEMOVE, 15, 17) : CheckText(TakeLog(), "3:0@5.0,7.0", "Bewegung") : CheckQuad(AUI::CustomState(a), AUI::#State_Hover, "Maus darüber") : Mouse(view, #WM_MOUSEMOVE, 15, 17) : CheckText(TakeLog(), "", "dieselbe Stelle noch einmal")
Mouse(view, #WM_MOUSEMOVE, 16, 17) : CheckText(TakeLog(), "3:0@6.0,7.0", "nur waagerecht") : Mouse(view, #WM_MOUSEMOVE, 16, 18) : CheckText(TakeLog(), "3:0@6.0,8.0", "nur senkrecht")
Mouse(view, #WM_LBUTTONDOWN, 15, 17) : CheckText(TakeLog(), "2:1@5.0,7.0", "gedrückt") : CheckQuad(AUI::CustomState(a), AUI::#State_Hover | AUI::#State_Pressed | AUI::#State_Focused, "Zustand gedrückt")
Mouse(view, #WM_MOUSEMOVE, 5, 100) : CheckText(TakeLog(), "3:1@-5.0,90.0", "hinausgezogen") : CheckQuad(AUI::CustomState(a), AUI::#State_Focused, "Zustand außerhalb") : Mouse(view, #WM_LBUTTONUP, 5, 100) : CheckText(TakeLog(), "4:0@-5.0,90.0", "außerhalb losgelassen")
Mouse(view, #WM_LBUTTONDOWN, 20, 20) : Mouse(view, #WM_LBUTTONUP, 21, 22) : CheckText(TakeLog(), "2:1@10.0,10.0 4:1@11.0,12.0", "Klick") : Mouse(view, #WM_MOUSEMOVE, 210, 20) : CheckText(TakeLog(), "", "über einem anderen Control") : CheckEvents(0, 0, 0, "#Role_General meldet nichts von selbst")
Mouse(view, #WM_LBUTTONDOWN, 20, 20) : TakeLog() : ReleaseCapture_() : Pump() : CheckText(TakeLog(), "5:0", "Abbruch") : Mouse(view, #WM_LBUTTONDOWN, 20, 20) : TakeLog() : AUI::ControlEnable(a, 0) : CheckText(TakeLog(), "", "Abbruch kommt nicht mitten in ControlEnable") : Pump() : CheckText(TakeLog(), "5:0", "sondern gleich danach") : CheckQuad(AUI::CustomState(a), AUI::#State_Disabled, "gesperrt")
Click(20, 20) : Wheel(20, 20, 120) : CheckText(TakeLog(), "", "gesperrt kommt nichts an") : AUI::ControlEnable(a, 1) : Mouse(view, #WM_LBUTTONDOWN, 20, 20) : TakeLog() : AUI::ObjectFree(a) : Pump() : CheckText(TakeLog(), "", "Freigabe mitten im Ziehen")
Fresh(144) : a = Make(view, 10, 10, 60, 40) : SetInfo(a, 1, 1) : Pump() : Mouse(view, #WM_LBUTTONDOWN, 30, 45) : CheckText(TakeLog(), "2:1@10.0,20.0", "150 %: logische Einheiten") : Mouse(view, #WM_LBUTTONUP, 104, 74) : CheckText(TakeLog(), "4:1@59.3,39.3", "150 %, rechts unten") : Mouse(view, #WM_LBUTTONDOWN, 105, 74) : Mouse(view, #WM_LBUTTONUP, 105, 74) : CheckText(TakeLog(), "", "150 %, daneben")
Fresh() : a = Make(view, 10, 10, 60, 40) : b = Make(view, 80, 10, 60, 40) : c = AUI::ButtonCreate(view, 200, 10, 60, 40, "b") : Pump() : AUI::ControlFocus(a) : CheckQuad(AUI::CustomState(a), AUI::#State_Focused, "ControlFocus")
Send(#WM_KEYDOWN, #VK_LEFT) : Send(#WM_KEYUP, #VK_LEFT) : Send(#WM_CHAR, 'ä') : CheckText(TakeLog(), "7:37 8:37 9:228", "Tasten") : Key(#VK_TAB) : CheckQuad(AUI::TestFocus(view), b, "Tab") : Key(#VK_TAB) : CheckQuad(AUI::TestFocus(view), c, "Tab") : CheckText(TakeLog(), "", "Tab gehört nicht dem Control")

Fresh() : a = Make(view, 10, 10, 60, 40) : b = Make(view, 80, 10, 60, 40, AUI::#Role_Slider) : AUI::ControlSetValue(b, 50) : AUI::ControlFocus(a) : Send(#WM_KEYDOWN, #VK_RIGHT) : Send(#WM_KEYDOWN, #VK_SPACE) : Click(20, 20) : CheckEvents(0, 0, 0, "#Role_General macht aus Tasten und Maus nichts")
AUI::ControlFocus(b) : Send(#WM_CHAR, #VK_RIGHT) : Send(#WM_KEYUP, #VK_RIGHT) : Click(80 + #VK_RIGHT, 20) : CheckQuad(AUI::ControlGetValue(b), 50, "ein getipptes Zeichen ist keine Pfeiltaste")

; --- Rollen ---

Fresh() : a = Make(view, 10, 10, 60, 40, AUI::#Role_Button) : AUI::ControlFocus(a) : Click(20, 20) : CheckEvents(1, AUI::#Event_Click, a, "Button, Klick") : Mouse(view, #WM_LBUTTONDOWN, 20, 20) : Mouse(view, #WM_LBUTTONUP, 200, 20) : CheckEvents(0, 0, 0, "Button, außerhalb losgelassen")
Send(#WM_KEYDOWN, #VK_RETURN) : CheckEvents(1, AUI::#Event_Click, a, "Button, Eingabetaste") : Send(#WM_KEYDOWN, #VK_SPACE) : CheckQuad(AUI::CustomState(a) & AUI::#State_Pressed, AUI::#State_Pressed, "Leertaste ist unten") : CheckEvents(0, 0, 0, "Leertaste ist unten") : Send(#WM_KEYUP, #VK_SPACE) : CheckEvents(1, AUI::#Event_Click, a, "Button, Leertaste")
SetInfo(a, 0, 1) : Click(20, 20) : Send(#WM_KEYDOWN, #VK_RETURN) : CheckEvents(0, 0, 0, "1 heißt: die Rolle tut nichts mehr") : AUI::CustomClick(a) : CheckEvents(1, AUI::#Event_Click, a, "CustomClick") : CheckQuad(AUI::ControlSetValue(a, 1), 0, "Button hat keinen Wert") : CheckError(AUI::#ErrorCode_WrongType, "Button hat keinen Wert") : CheckQuad(AUI::CustomChange(a, 1), 0, "CustomChange beim Button") : CheckError(AUI::#ErrorCode_WrongType, "CustomChange beim Button")
a = Make(view, 100, 10, 60, 40, AUI::#Role_Switch) : Click(120, 20) : CheckEvents(1, AUI::#Event_Change, a, "Schalter, Klick") : CheckQuad(AUI::ControlGetValue(a), 1, "Schalter an") : Send(#WM_KEYDOWN, #VK_SPACE) : Send(#WM_KEYUP, #VK_SPACE) : CheckEvents(1, AUI::#Event_Change, a, "Schalter, Leertaste") : CheckQuad(AUI::ControlGetValue(a), 0, "Schalter aus")
AUI::CustomClick(a) : CheckEvents(1, AUI::#Event_Change, a, "CustomClick wechselt") : AUI::CustomChange(a, 1) : CheckEvents(0, 0, 0, "schon an") : AUI::CustomChange(a, -7) : CheckEvents(1, AUI::#Event_Change, a, "CustomChange") : AUI::ControlSetValue(a, 9) : CheckEvents(0, 0, 0, "ControlSetValue meldet nichts") : CheckQuad(AUI::ControlGetValue(a), 1, "begrenzt")
a = Make(view, 200, 10, 60, 40, AUI::#Role_Slider) : AUI::ControlSetValue(a, 500) : CheckQuad(AUI::ControlGetValue(a), 100, "Slider anfangs bis 100") : AUI::ControlSetValue(a, 0) : CheckQuad(AUI::ControlSetRange(a, -50, 50), 1, "Bereich") : AUI::ControlFocus(a) : Clicks = 0 : Send(#WM_KEYDOWN, #VK_RIGHT) : CheckEvents(1, AUI::#Event_Change, a, "Slider, Pfeil") : Send(#WM_KEYDOWN, #VK_PRIOR) : CheckQuad(AUI::ControlGetValue(a), 11, "Slider, Bild auf") : Send(#WM_KEYDOWN, #VK_END) : CheckQuad(AUI::ControlGetValue(a), 50, "Slider, Ende") : Click(210, 20) : CheckQuad(AUI::ControlGetValue(a), 50, "die Maus wertet nur die Prozedur aus") : Pump() : Clicks = 0
AUI::ControlSetValue(a, 0) : Wheel(210, 20, 120) : CheckQuad(AUI::ControlGetValue(a), 2, "Slider, Mausrad") : CheckEvents(1, AUI::#Event_Change, a, "Slider, Mausrad") : SetInfo(a, 0, 1) : Wheel(210, 20, 120) : CheckQuad(AUI::ControlGetValue(a), 2, "1 heißt: die Rolle benutzt das Mausrad nicht") : SetInfo(a, 0, 0) : b = Make(view, 300, 60, 60, 40) : AUI::ControlFocus(b) : Wheel(210, 20, 120) : CheckQuad(AUI::ControlGetValue(a), 2, "Slider, Mausrad ohne Fokus") : AUI::ObjectFree(b) : AUI::ControlFocus(a) : AUI::ControlSetValue(a, 50) : Pump() : Clicks = 0
AUI::CustomChange(a, 1000) : CheckEvents(0, 0, 0, "schon am Rand") : AUI::CustomChange(a, 3) : CheckEvents(1, AUI::#Event_Change, a, "Slider, CustomChange") : AUI::CustomClick(a) : CheckEvents(1, AUI::#Event_Click, a, "Slider, CustomClick") : CheckQuad(AUI::ControlGetValue(a), 3, "CustomClick ändert ihn nicht")
Log$ = "" : a = Make(view, 300, 10, 60, 40, AUI::#Role_Progress) : b = Make(view, 400, 10, 60, 40, AUI::#Role_Image) : c = Make(view, 500, 10, 60, 40, 99) : Click(310, 20) : Click(410, 20) : CheckText(TakeLog(), "", "Fortschritt und Bild bekommen keine Maus") : Click(510, 20) : CheckText(TakeLog(), "2:1@10.0,10.0 4:1@10.0,10.0", "unbekannte Rolle zählt wie #Role_General")
CheckQuad(AUI::ControlFocus(a), 0, "Fortschritt ohne Fokus") : CheckError(AUI::#ErrorCode_NotFocusable, "Fortschritt ohne Fokus") : CheckQuad(AUI::ControlFocus(b), 0, "Bild ohne Fokus") : CheckQuad(AUI::ControlSetValue(a, 1), 1, "Fortschritt") : CheckQuad(AUI::ControlSetPicture(b, 0), 0, "ControlSetPicture geht nicht") : CheckError(AUI::#ErrorCode_WrongType, "ControlSetPicture geht nicht") : CheckQuad(AUI::ControlSetTooltip(b, "Hinweis"), 1, "Tooltip")
CheckQuad(AUI::RowCreate(a, 0), 0, "ein eigenes Control enthält keine anderen") : CheckError(AUI::#ErrorCode_WrongType, "ein eigenes Control enthält keine anderen")

; --- Freigaben und Dialoge in jeder Nachricht ---

Procedure Trigger(event)
  Select event
    Case AUI::#Custom_Paint : Pump(1)
    Case AUI::#Custom_MouseDown : Mouse(view, #WM_LBUTTONDOWN, 20, 20)
    Case AUI::#Custom_MouseMove : Mouse(view, #WM_MOUSEMOVE, 25, 25)
    Case AUI::#Custom_MouseUp : Mouse(view, #WM_LBUTTONDOWN, 20, 20) : Mouse(view, #WM_LBUTTONUP, 20, 20)
    Case AUI::#Custom_MouseCancel : Mouse(view, #WM_LBUTTONDOWN, 20, 20) : ReleaseCapture_() : Pump(1)
    Case AUI::#Custom_MouseWheel : Wheel(20, 20, -120)
    Case AUI::#Custom_KeyDown : Send(#WM_KEYDOWN, #VK_LEFT)
    Case AUI::#Custom_KeyUp : Send(#WM_KEYUP, #VK_LEFT)
    Case AUI::#Custom_Char : Send(#WM_CHAR, 'x')
    Case AUI::#Custom_RightDown : Mouse(view, #WM_RBUTTONDOWN, 20, 20)
    Case AUI::#Custom_RightUp : Mouse(view, #WM_RBUTTONDOWN, 20, 20) : Mouse(view, #WM_RBUTTONUP, 20, 20)
    Case AUI::#Custom_Menu : Send(#WM_CONTEXTMENU, window, -1)
  EndSelect
EndProcedure

AUI::ObjectFree(view) : ok = #True
For role = AUI::#Role_General To AUI::#Role_Slider
  For event = AUI::#Custom_Paint To AUI::#Custom_Menu
    For action = #FreeSelf To #Focus
      For i = 0 To 1
        view = 0 : Gone = 0 : Busy = 0 : ClearList(Keep()) : Host = CreateWindowEx_(0, "STATIC", "", #WS_CHILD | #WS_VISIBLE, 0, 0, #Wide, #High, WindowID(0), 0, 0, 0)
        view = AUI::ViewCreate(Host, 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96) : SetWindowPos_(window, 0, 0, 0, #Wide, #High, #SWP_NOZORDER | #SWP_NOACTIVATE)
        area = view : If i : area = AUI::ScrollAreaCreate(view, 0, 0, 300, 200) : AUI::LabelCreate(area, 0, 900, 10, 10, "", 0) : EndIf
        a = Make(area, 10, 10, 60, 40, role, 1) : Other = Make(area, 100, 10, 60, 40, 0, 1) : n = 2 : Pump(1) : AUI::ControlFocus(a) : Pump(1)
        before = AUI::CustomInfo(a) : SetInfo(a, 1, i, event, action) : *info = before
        If event = AUI::#Custom_Free : AUI::ObjectFree(a) : Else : Trigger(event) : EndIf
        Pump(1) : AUI::LastError()
        If action = #Shut And Busy < 1 : ok = #False : PrintN("Shutdown " + Str(role) + " " + Str(event)) : EndIf
        If action = #FreeSelf Or action = #FreeAll Or action = #LoopFree : If AUI::CustomInfo(a) : ok = #False : PrintN("nicht frei " + Str(role) + " " + Str(event) + " " + Str(action)) : EndIf : EndIf
        n + ListSize(Keep()) : DestroyWindow_(Host) : Pump(1) : AUI::ObjectFree(view)
        If Gone <> n : ok = #False : PrintN("#Custom_Free " + Str(Gone) + " statt " + Str(n) + ": " + Str(role) + " " + Str(event) + " " + Str(action)) : EndIf
        view = 0
      Next
    Next
  Next
Next
Check(ok, "Freigabe, Fenster schließen, Shutdown und Dialog in jeder Nachricht")
Check(Bool(LoopEvents > 0), "Nachrichten in der Prozedur bearbeitet") : CheckQuad(Nested, 0, "kein Control zeichnet, während es schon zeichnet")

; Immer neue Controls beim Zeichnen: Das Programm bleibt bedienbar
ClearList(Keep()) : Gone = 0 : Fresh() : a = Make(view, 10, 10, 60, 40, 0, 1) : Other = a : SetInfo(a, 1, 0, AUI::#Custom_Paint, #Create) : Pump() : k = ListSize(Keep()) : CheckQuad(k, 1, "ein neues Control beim Zeichnen") : CheckPaints(Keep(), 1, "das neue zeichnet auch") : SetInfo(a, 1) : Pump()

Fresh() : Extra = 0 : Endless = 1 : a = Make(view, 10, 10, 60, 40, 0, 1) : SetInfo(a, 1, 0, AUI::#Custom_Paint, #Create) : UpdateWindow_(window) : k = Extra : Endless = 0 : Check(Bool(k > 0 And k < 5), "jedes neue legt wieder eines an: trotzdem kommt ein Ende", ": " + Str(k))
For action = #FreeSelf To #FreeAll ; dasselbe beim Zeichnen in einen fremden Gerätekontext
  Fresh() : Host = 0 : Gone = 0 : a = Make(view, 10, 10, 60, 40, 0, 1) : Other = Make(view, 100, 10, 60, 40, 0, 1) : SetInfo(a, 1, 0, AUI::#Custom_Paint, action) : Capture(window, #Wide, #High, #True) : If action = #FreeSelf Or action = #FreeAll Or action = #FreeView : CheckQuad(AUI::CustomInfo(a), 0, "WM_PRINTCLIENT, Freigabe") : EndIf
Next
Fresh() : a = Make(view, 10, 10, 60, 40, 0, 1) : Pump()

; Zwei Controls, die sich gegenseitig neu zeichnen lassen, blockieren nichts
Other = Make(view, 100, 10, 60, 40, 0, 1) : b = Other : SetInfo(a, 1, 0, AUI::#Custom_Paint, #Reset) : Pump(1) : *info = AUI::CustomInfo(b) : k = *info\paints : Check(Bool(k >= 1 And k < 5), "das andere Control zeichnet auch noch einmal", ": " + Str(k)) : SetInfo(a, 1) : Pump()

; #Custom_Free kommt genau einmal, auch bei Shutdown und sehr vielen
Gone = 0 : Fresh() : Gone = 0 : For i = 1 To 5000 : Make(view, 0, 0, 10, 10) : Next : AUI::ObjectFree(view) : view = 0 : CheckQuad(Gone, 5000, "5000 auf einmal") 
Fresh() : Gone = 0 : For i = 1 To 50 : a = Make(view, 0, 0, 10, 10) : Next : SetInfo(a, 0, 0, AUI::#Custom_Free, #Create) : CheckQuad(AUI::Shutdown(), 0, "Shutdown, keine Lecks") : CheckQuad(Gone, 50, "Shutdown gibt alle frei") : view = 0
AUI::Init() : AUI::ThemeSet(AUI::#Theme_Light)

; Der Fehlercode des Programms bleibt, wie er war
Fresh() : a = Make(view, 10, 10, 60, 40, 0, 1) : SetInfo(a, 1, 0, AUI::#Custom_Free, #Shut) : AUI::ObjectFree(a) : CheckError(0, "LastError nach ObjectFree") : AUI::ObjectFree(123) : a = Make(view, 10, 10, 60, 40, 0, 1) : AUI::ObjectFree(123) : Pump() : CheckError(AUI::#ErrorCode_InvalidHandle, "LastError nach dem Zeichnen")

; --- Speichermangel ---

Picture = AUISvg::Parse("<svg width='20' height='20'><path d='M2 2h16v9l-8 7-8-7z' fill='red'/></svg>") : Fresh() : a = Make(view, 10, 10, 60, 40, 0, 18) : Shot() : Dim save.l(60 * 40) : For y = 0 To 39 : For x = 0 To 59 : save(y * 60 + x) = Pixel(10 + x, 10 + y) : Next : Next
ok = #True : before = AUI::TestCounter(0) : k = 0
Repeat
  k + 1 : AUI::CustomRedraw(a) : AUI::TestFailAlloc(k) : UpdateWindow_(window) : n = AUI::TestFailAlloc(0)
  If n = 0 And PaintError And PaintError <> AUI::#ErrorCode_OutOfMemory : ok = #False : PrintN("Fehler " + Str(PaintError) + " bei " + Str(k)) : EndIf
  InvalidateRect_(window, 0, 0) : Shot() ; ab hier reicht er wieder, und alles ist da
  For y = 0 To 39 : For x = 0 To 59 : If save(y * 60 + x) <> Pixel(10 + x, 10 + y) And ok : ok = #False : PrintN("Bild anders bei " + Str(k)) : EndIf : Next : Next
Until n Or k > 500
Check(Bool(ok And k > 15 And k < 500), "Zeichnen ohne Speicher: beim nächsten Mal ist alles da", ": " + Str(k)) : CheckQuad(AUI::TestCounter(0), before, "kein Leck beim Zeichnen")
before = AUI::TestCounter(0) : k = 0 : Gone = 0 : ok = #True
Repeat
  k + 1 : *info = AllocateStructure(INFO) : AUI::TestFailAlloc(k) : b = AUI::CustomCreate(view, 100, 10, 20, 20, "Text", 1, @Proc(), *info) : n = AUI::TestFailAlloc(0)
  If b = 0 : FreeStructure(*info) : EndIf : If b = 0 And AUI::LastError() <> AUI::#ErrorCode_OutOfMemory : ok = #False : EndIf
Until n Or k > 100
Check(Bool(ok And Gone = 0 And k > 3), "Anlegen ohne Speicher", ": " + Str(k)) : *info = 0 : AUI::ObjectFree(view) : view = 0

; --- Jede Funktion für sich, ohne Speicher, ohne COM und mit Zahlen, die keine sind ---

Global ProbeKind, ProbeNumber, ProbeStep, ProbeFill, ProbeResult, ProbeError, ProbeDone, ProbeAfter, ProbeMode, Width1.f, Width2.f, Width3.f, Width4.f
Procedure ProbeCall(number)
  Protected width.f
  Select number
    Case 0 : ProcedureReturn AUI::PaintBox(0, 0, 9, 9, 0, 2, 1)
    Case 1 : ProcedureReturn AUI::PaintCircle(9, 9, 9, 0, 2)
    Case 2 : ProcedureReturn AUI::PaintLine(0, 0, 9, 5, 0, 1)
    Case 3 : ProcedureReturn AUI::PaintLine(0, 5, 9, 5, 0, 1)
    Case 4 : ProcedureReturn AUI::PaintText(0, 0, 50, 20, "Text", 0, 0, 0)
    Case 5 : ProcedureReturn AUI::PaintText(0, 0, 50, 20, "Text", 0, 0, 20)
    Case 6 : width = AUI::PaintTextWidth("Text", 0, 20) : ProcedureReturn Bool(width > 0)
    Case 7 : ProcedureReturn AUI::PaintPicture(0, 0, 9, 9, Picture, 0, 255)
    Case 8 : ProcedureReturn AUI::PaintClip(0, 0, 9, 9)
    Case 9 : ProcedureReturn AUI::PathMove(1, 1)
    Case 10 : ProcedureReturn AUI::PathLine(1, 1)
    Case 11 : ProcedureReturn AUI::PathCurve(1, 1, 2, 5, 9, 9)
    Case 12 : ProcedureReturn AUI::PathArc(9, 9, 5, 10, 300)
    Case 13 : ProcedureReturn AUI::PathClose()
    Case 14 : ProcedureReturn AUI::PathFill(0)
    Case 15 : ProcedureReturn AUI::PathStroke(0, 1)
    Case 16 : ProcedureReturn AUI::PaintFocus()
    Case 17 : ProcedureReturn AUI::PathGradient(0, 0, 9, 9, 0)
    Case 18 : ProcedureReturn AUI::PathGradientRadial(0, 0, 9, 0)
    Case 19 : ProcedureReturn AUI::PathGradientColor(0.5, 0)
    Case 20 : ProcedureReturn AUI::PathDash(5, 5, 0)
  EndSelect
EndProcedure
Procedure.l Probe(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Protected i, px, py, bad.f = NaN()
  If Event <> AUI::#Custom_Paint : ProcedureReturn 0 : EndIf
  Select ProbeKind
    Case 0
      For i = 1 To ProbeFill : px = i % 50 : py = i % 7 : AUI::PathLine(px, py) : Next
      If ProbeMode : AUI::TestFailCom(ProbeStep) : Else : AUI::TestFailAlloc(ProbeStep) : EndIf
      ProbeResult = ProbeCall(ProbeNumber) : ProbeError = AUI::LastError()
      If ProbeMode : ProbeDone = AUI::TestFailCom(0) : Else : ProbeDone = AUI::TestFailAlloc(0) : EndIf
      ProbeAfter = AUI::PathMove(5, 5) + AUI::PathLine(9, 9) + AUI::PathStroke(0, 1) + AUI::PaintBox(0, 0, 9, 9, 0, 0, 0)
    Case 1 ; nichts davon ist zu sehen, und nichts davon ist ein Fehler
      ProbeResult = AUI::PaintLine(bad, 0, 50, 30, 0, 4) + AUI::PaintLine(0, 0, 50, bad, 0, 4) + AUI::PaintLine(0, bad, 50, 30, 0, 4) + AUI::PaintLine(0, 0, bad, 30, 0, 4) + AUI::PaintLine(0, 0, 50, 30, 0, 0) + AUI::PaintLine(0, 0, 50, 30, 0, -1) + AUI::PaintLine(0, 0, 50, 30, 0, bad) + AUI::PaintLine(20, 20, 20, 20, 0, 4)
      ProbeResult + AUI::PaintCircle(20, 20, 0, 0, 0) + AUI::PaintCircle(20, 20, -5, 0, 0) + AUI::PaintCircle(20, 20, bad, 0, 0) + AUI::PathClose() + AUI::PathStroke(0, 5) + AUI::PathLine(0, 0) + AUI::PathLine(50, 30) + AUI::PathStroke(0, 0) + AUI::PathLine(0, 0) + AUI::PathLine(50, 30) + AUI::PathStroke(0, -1) + AUI::PathLine(0, 0) + AUI::PathLine(50, 30) + AUI::PathStroke(0, bad)
    Case 2 ; ein Rechteck aus 5600 Punkten
      For i = 0 To 1399 : AUI::PathLine(i * 50 / 1400, 0) : Next : For i = 0 To 1399 : AUI::PathLine(50, i * 30 / 1400) : Next
      For i = 0 To 1399 : AUI::PathLine(50 - i * 50 / 1400, 30) : Next : For i = 0 To 1399 : AUI::PathLine(0, 30 - i * 30 / 1400) : Next
      ProbeResult = AUI::PathFill(RGB(200, 30, 30))
    Case 3 ; die Schrift wechselt bei jeder Größe und bei fett
      Width1 = AUI::PaintTextWidth("Breite des Texts", 0, 20) : Width2 = AUI::PaintTextWidth("Breite des Texts", 0, 40) : Width3 = AUI::PaintTextWidth("Breite des Texts", AUI::#Text_Bold, 40) : Width4 = AUI::PaintTextWidth("Breite des Texts", 0, 40)
    Case 4 : AUI::PaintCircle(20, 20, 10, RGB(200, 30, 30), 10) : AUI::PaintCircle(50, 20, 10, RGB(200, 30, 30), 500)
    Case 6 : AUI::PaintLine(20, 0, 20, 40, RGB(200, 30, 30), 1) : AUI::PaintLine(30, 7, 60, 7, RGB(200, 30, 30), 1)
    Case 7 : AUI::PathClose() : AUI::PathLine(10, 10) : AUI::PathLine(30, 10) : AUI::PathLine(30, 30) : AUI::PathLine(10, 30) : AUI::PathFill(RGB(200, 30, 30))
    Case 5 : AUI::PaintBox(0, 0, 9, 9, 0, 0, 0) : AUI::ObjectFree(Control) : ProbeResult = AUI::PaintBox(0, 0, 9, 9, 0, 0, 0) + AUI::PathFill(0) + AUI::PaintFocus() : ProbeError = AUI::LastError()
  EndSelect
EndProcedure
Fresh() : b = AUI::ButtonCreate(view, 200, 100, 60, 40, "") : a = AUI::CustomCreate(view, 10, 10, 60, 40, "", 0, @Probe(), 0) : AUI::ControlFocus(b) : Key(#VK_TAB) : Pump() : CheckQuad(AUI::TestFocus(view), a, "Fokus mit der Tastatur") : ProbeKind = 9 : before = AUI::TestCounter(0) : ok = #True : n = 0 : ProbeKind = 0
For ProbeMode = 0 To 1 : For ProbeNumber = 0 To 20 : For i = 1 To 8
  ProbeFill = Val(StringField("0,61,62,63,64,509,510,511", i, ",")) : If ProbeNumber < 9 And i > 1 : Break : EndIf
  ProbeStep = 0
  Repeat
    ProbeStep + 1 : AUI::CustomRedraw(a) : UpdateWindow_(window) : n + Bool(ProbeResult = 0)
    If ProbeResult = 0 And ProbeError <> 6 + ProbeMode Or (ProbeResult And ProbeError) Or ProbeAfter <> 4 : ok = #False : PrintN("  Funktion " + Str(ProbeNumber) + " Stelle " + Str(ProbeStep) + " Punkte " + Str(ProbeFill) + ": " + Str(ProbeResult) + " " + Str(ProbeError) + " " + Str(ProbeAfter)) : EndIf
  Until ProbeDone Or ProbeStep > 30
  If ProbeDone = 0 : ok = #False : EndIf
Next : Next : Next
Check(Bool(ok And n > 30), "jede Funktion ohne Speicher und ohne COM: Fehlercode, danach geht es weiter", ": " + Str(n))
AUI::ObjectFree(b) : ProbeKind = 6 : AUI::CustomRedraw(a) : Shot() : CheckQuad(Count(0, 0, 100, 100, $C81E1E), 40 + 30, "ein Pixel breite Linien sind scharf") : CheckQuad(Count(0, 0, 100, 100), 40 + 30, "ein Pixel breite Linien, sonst nichts")
ProbeKind = 7 : AUI::CustomRedraw(a) : Shot() : CheckQuad(Count(0, 0, 100, 100, $C81E1E), 400, "PathClose ganz am Anfang schadet nicht")
ProbeKind = 1 : AUI::CustomRedraw(a) : Shot() : CheckQuad(ProbeResult, 22, "nichts zu zeichnen ist kein Fehler") : CheckQuad(Count(0, 0, 100, 100), 0, "nichts zu sehen")
ProbeKind = 2 : AUI::CustomRedraw(a) : Shot() : CheckQuad(Count(0, 0, 100, 100, $C81E1E), 50 * 30, "Pfad mit 5600 Punkten") : CheckQuad(Count(0, 0, 100, 100), 50 * 30, "Pfad mit 5600 Punkten, sonst nichts")
ProbeKind = 3 : AUI::CustomRedraw(a) : Pump() : Check(Bool(Near(Width2 / Width1, 2, 0.05) And Width3 > Width2 * 1.02 And Near(Width4, Width2)), "Schriftgröße und fett wechseln", ": " + StrF(Width1) + " " + StrF(Width2) + " " + StrF(Width3) + " " + StrF(Width4))
ProbeKind = 4 : AUI::CustomRedraw(a) : Shot() : Check(Bool(Differ(20, 20, 50, 20, 20, 20) = 0 And Pixel(30, 30) = $C81E1E And Pixel(60, 30) = $C81E1E), "Rahmen dicker als der Radius füllt den Kreis")
ProbeKind = 5 : AUI::CustomRedraw(a) : Pump() : CheckQuad(ProbeResult, 0, "nach der eigenen Freigabe") : CheckQuad(ProbeError, AUI::#ErrorCode_NotPainting, "nach der eigenen Freigabe, Fehlercode") : CheckQuad(AUI::CustomInfo(a), 0, "freigegeben") : ProbeKind = 9

; --- Zufall: jede Zahl, auch unendlich und keine ---

Global Dim Odd.f(15) : Odd(0) = 0 : Odd(1) = 1 : Odd(2) = -1 : Odd(3) = 0.5 : Odd(4) = 20 : Odd(5) = 33.3 : Odd(6) = 1e9 : Odd(7) = -1e9 : Odd(8) = 1e30 : Odd(9) = Infinity() : Odd(10) = -Infinity() : Odd(11) = NaN() : Odd(12) = 90 : Odd(13) = 359.9 : Odd(14) = 1e-20 : Odd(15) = 7
Global Failed
Macro Any : Odd(Random(15)) : EndMacro
Procedure.l Wild(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Protected i, result
  If Event <> AUI::#Custom_Paint : ProcedureReturn 0 : EndIf
  For i = 1 To 25
    result = 1
    Select Random(13)
      Case 0 : result = AUI::PaintBox(Any, Any, Any, Any, Random($7FFFFFFF), Any, Any)
      Case 1 : result = AUI::PaintCircle(Any, Any, Any, Random($7FFFFFFF), Any)
      Case 2 : result = AUI::PaintLine(Any, Any, Any, Any, Random($7FFFFFFF), Any)
      Case 3 : result = AUI::PaintText(Any, Any, Any, Any, "Zufall", 0, Random(63), Any) : If AUI::LastError() = AUI::#ErrorCode_System : result = 1 : EndIf
      Case 4 : AUI::PaintTextWidth("Zufall", Random(63), Any)
      Case 5 : AUI::PaintPicture(Random(50), Random(50), Random(50), Random(50), Picture, 0, Random(400) - 50)
      Case 6 : result = AUI::PaintClip(Any, Any, Any, Any)
      Case 7 : result = AUI::PathMove(Any, Any)
      Case 8 : result = AUI::PathLine(Any, Any)
      Case 9 : result = AUI::PathCurve(Any, Any, Any, Any, Any, Any)
      Case 10 : result = AUI::PathArc(Any, Any, Any, Any, Any)
      Case 11 : result = AUI::PathClose()
      Case 12 : result = AUI::PathFill(Random($7FFFFFFF))
      Case 13 : result = AUI::PathStroke(Random($7FFFFFFF), Any)
    EndSelect
    If result = 0 : Failed + 1 : EndIf
  Next
EndProcedure
RandomSeed(17) : Fresh() : a = AUI::CustomCreate(view, 10, 10, 60, 40, "", 0, @Wild(), 0) : ok = #True
For i = 1 To 400 : AUI::CustomRedraw(a) : UpdateWindow_(window) : Next : Shot() : If Count(0, 0, 200, 200) > 60 * 40 : ok = #False : EndIf
Check(Bool(ok And Failed = 0), "10.000 zufällige Aufrufe", ": " + Str(Failed)) : *info = 0

AUI::ObjectFree(Picture) : CheckQuad(AUI::Shutdown(), 0, "keine Lecks")
TestEnd()
