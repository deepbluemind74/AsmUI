; ControlTests.pb - prüft Label, Button, Checkbox, Schalter, Slider und Fortschrittsbalken
;
; Hilfen stehen in Window.pbi und Control.pbi. Die View wird auf 96 DPI gestellt, ein Pixel
; ist dann eine logische Einheit.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

Global ThreadResult

Procedure CheckValue(handle, expected, name$)
  Protected value = AUI::ControlGetValue(handle)
  Check(Bool(value = expected And AUI::LastError() = 0), name$, ": " + Str(value) + " statt " + Str(expected))
EndProcedure

Procedure Create(kind, x, y, w, h, text$ = "Übernehmen")
  Select kind
    Case 0 : ProcedureReturn AUI::LabelCreate(view, x, y, w, h, text$, 0)
    Case 1 : ProcedureReturn AUI::ButtonCreate(view, x, y, w, h, text$)
    Case 2 : ProcedureReturn AUI::CheckboxCreate(view, x, y, w, h, text$)
    Case 3 : ProcedureReturn AUI::SwitchCreate(view, x, y, w, h, text$)
    Case 4 : ProcedureReturn AUI::SliderCreate(view, x, y, w, h, 0, 100)
    Case 5 : ProcedureReturn AUI::ProgressCreate(view, x, y, w, h, 0, 100)
  EndSelect
EndProcedure

Procedure Wheel(x, y, delta, keys = 0)
  Protected point.POINT : point\x = x : point\y = y : ClientToScreen_(window, @point)
  ProcedureReturn SendMessage_(window, #WM_MOUSEWHEEL, (delta & $FFFF) << 16 | keys, (point\x & $FFFF) | (point\y & $FFFF) << 16)
EndProcedure

Procedure ForeignThread(handle)
  ThreadResult = AUI::ControlSetValue(handle, 1) + AUI::ButtonCreate(view, 0, 0, 1, 1, "")
EndProcedure

Define i, k, n, x, a, b, c, d, ok, before, error, value.q, lower.q, upper.q, room, detail$, thread, foreign
Define box.RECT, other.RECT, *copy = AllocateMemory(#Wide * #High * 4)

; --- Fehler ---

OpenTestWindow(0, #W, #H)
ok = #True
For k = 0 To 5 : If Create(k, 0, 0, 1, 1) Or AUI::LastError() <> AUI::#ErrorCode_NotInitialized : ok = #False : EndIf : Next
Check(ok, "Anlegen ohne Init")
AUI::Init()
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
value = GetSysColor_(#COLOR_BTNFACE) : Ground = RGB(Blue(value), Green(value), Red(value))
b = view : view = 4711 : ok = #True
For k = 0 To 5 : If Create(k, 0, 0, 1, 1) Or AUI::LastError() <> AUI::#ErrorCode_InvalidHandle : ok = #False : EndIf : Next
Check(ok, "Anlegen in einer View, die es nicht gibt")
view = b : b = AUI::ButtonCreate(view, 0, 0, 10, 10, "") : a = view : view = b : ok = #True
For k = 0 To 5 : If Create(k, 0, 0, 1, 1) Or AUI::LastError() <> AUI::#ErrorCode_WrongType : ok = #False : EndIf : Next
view = a
Check(ok, "Anlegen in einem Control statt einer View")
AUI::ObjectFree(b)

; Jede Eigenschaft bei jedem Control: genau die passenden sind erlaubt
foreign = AUI::TestCreate(view, 1, 0, 0, 1, 1, 0, #True)
For k = 0 To 7
  Select k
    Case 6 : a = foreign : b = 0
    Case 7 : a = view : b = 0
    Default : a = Create(k, 0, 0, 10, 10) : b = Val(StringField("1,1,3,3,6,6", k + 1, ",")) ; CTLCLASS.caps
  EndSelect
  Check(a, "Control " + Str(k) + " anlegen")
  ok = #True
  For i = 0 To 7
    Select i
      Case 0 : n = AUI::ControlSetText(a, "x")
      Case 1 : n = AUI::ControlSetValue(a, 1)
      Case 2 : AUI::ControlGetValue(a) : n = Bool(AUI::LastError() = 0)
      Case 3 : n = AUI::ControlSetRange(a, 0, 5)
      Case 4 : n = AUI::ControlResize(a, 0, 0, 5, 5)
      Case 5 : n = AUI::ControlShow(a, 0)
      Case 6 : n = AUI::ControlEnable(a, 0)
      Case 7 : n = AUI::ControlFocus(a)
    EndSelect
    error = AUI::LastError()
    c = Bool(i >= 4 Or (i = 0 And b & 1) Or ((i = 1 Or i = 2) And b & 2) Or (i = 3 And b & 4)) ; erlaubt?
    If k >= 6 : c = #False : EndIf
    If i = 7 And k < 6
      If n Or error <> AUI::#ErrorCode_NotFocusable : ok = #False : EndIf ; versteckt und gesperrt
    ElseIf n <> c Or (c = 0 And error <> AUI::#ErrorCode_WrongType) Or (c And error)
      ok = #False : detail$ = ": Funktion " + Str(i) + " liefert " + Str(n) + ", Fehlercode " + Str(error)
    EndIf
  Next
  Check(ok, "Control " + Str(k) + ": nur passende Eigenschaften", detail$)
  If k < 6 : AUI::ObjectFree(a) : EndIf
Next
AUI::ObjectFree(foreign)
ok = #True ; a = Handle der View ist gültig, a - 1 nicht
For i = 0 To 7
  Select i
    Case 0 : n = AUI::ControlSetText(4711, "x")
    Case 1 : n = AUI::ControlSetValue(4711, 1)
    Case 2 : n = AUI::ControlGetValue(4711)
    Case 3 : n = AUI::ControlSetRange(4711, 0, 5)
    Case 4 : n = AUI::ControlResize(4711, 0, 0, 5, 5)
    Case 5 : n = AUI::ControlShow(4711, 0)
    Case 6 : n = AUI::ControlEnable(4711, 0)
    Case 7 : n = AUI::ControlFocus(4711)
  EndSelect
  If n Or AUI::LastError() <> AUI::#ErrorCode_InvalidHandle : ok = #False : EndIf
Next
Check(ok, "falsches Handle in jeder Funktion")
a = AUI::SliderCreate(view, 0, 0, 10, 10, 0, 9)
thread = CreateThread(@ForeignThread(), a) : WaitThread(thread, 10000)
Check(Bool(ThreadResult = 0 And AUI::ControlGetValue(a) = 0), "fremder Thread wird abgewiesen")
AUI::ObjectFree(a)

; --- Label ---

a = AUI::LabelCreate(view, 20, 20, 200, 30, "Übernehmen", AUI::#Label_Left)
b = AUI::LabelCreate(view, 20, 60, 200, 30, "Übernehmen", AUI::#Label_Right)
c = AUI::LabelCreate(view, 20, 100, 200, 30, "Übernehmen", AUI::#Label_Center)
Shot() : CopyMemory(*Image, *copy, #Wide * #High * 4)
Ink(0, 0, #Wide, 60, Ground, @box) : n = box\right - box\left
Check(Bool(box\left >= 19 And box\left <= 23 And n > 50 And n < 80), "Label links", Edges(@box))
Check(Bool(Abs(box\top + box\bottom - 70) <= 6 And box\bottom - box\top > 7), "Label senkrecht mittig", Edges(@box))
Ink(0, 60, #Wide, 100, Ground, @other)
Check(Bool(other\right >= 217 And other\right <= 221 And Abs(other\right - other\left - n) <= 1), "Label rechts", Edges(@other))
Ink(0, 100, #Wide, 140, Ground, @other)
Check(Bool(Abs(other\left + other\right - 240) <= 3), "Label mittig", Edges(@other))
AUI::ControlSetText(a, "Ein ziemlich langer Text, der niemals in zweihundert Pixel passt")
Shot() : Ink(0, 0, #Wide, 60, Ground, @box)
Check(Bool(box\right <= 220 And box\right > 190), "zu langer Text wird gekürzt", Edges(@box))
AUI::ControlSetText(a, "") : Shot() : Ink(0, 0, #Wide, 60, Ground, @box)
CheckQuad(box\right, 0, "leerer Text zeichnet nichts")
AUI::ControlSetText(a, "Übernehmen") : Shot()
Check(CompareMemory(*Image, *copy, #Wide * #High * 4), "alter Text ergibt wieder dasselbe Bild")
AUI::ControlEnable(a, #False) : Shot() : Ink(20, 20, 220, 50, Ground, @box) : ok = #True
For i = box\left To box\right - 1
  For k = box\top To box\bottom - 1 : If Red(Pixel(i, k)) < $A0 : ok = #False : EndIf : Next
Next
Check(Bool(ok And box\right), "gesperrtes Label ist grau")
AUI::ObjectFree(a)
a = AUI::LabelCreate(view, 20, 10, 100, 48, "eins zwei drei vier fünf sechs sieben", AUI::#Label_Wrap)
Shot() : Ink(0, 0, #Wide, 60, Ground, @box)
Check(Bool(box\top < 18 And box\bottom - box\top > 20 And box\right <= 120), "Label mit Umbruch", Edges(@box))
AUI::ObjectFree(a) : a = AUI::LabelCreate(view, 20, 10, 100, 48, "eins", AUI::#Label_Wrap | 4)
Shot() : Ink(0, 0, #Wide, 60, Ground, @box) : Check(Bool(box\bottom And box\bottom < 28), "Label: unbekannte Flags zählen nicht", Edges(@box))
AUI::ObjectFree(a) : AUI::ObjectFree(b) : AUI::ObjectFree(c)

; --- Button ---

a = AUI::ButtonCreate(view, 100, 100, 150, 36, "Übernehmen")
Shot()
CheckPixel(110, 105, #Fill, "Button: Fläche") : CheckPixel(175, 100, #Line, "Button: Rahmen")
CheckPixel(100, 100, #Ground, "Button: runde Ecke") : CheckPixel(99, 118, #Ground, "Button: links daneben")
Ink(110, 104, 240, 132, #Fill, @box)
Check(Bool(Abs(box\left + box\right - 350) <= 3 And Abs(box\top + box\bottom - 236) <= 6), "Button: Text mittig", Edges(@box))
Mouse(view, #WM_MOUSEMOVE, 120, 110) : UpdateWindow_(window) : Capture(window, #Wide, #High)
CheckPixel(110, 105, #FillHover, "Button: Maus darüber")
Mouse(view, #WM_LBUTTONDOWN, 120, 110) : UpdateWindow_(window) : Capture(window, #Wide, #High)
CheckPixel(110, 105, #FillPressed, "Button: gedrückt")
Mouse(view, #WM_MOUSEMOVE, 20, 20) : UpdateWindow_(window) : Capture(window, #Wide, #High)
CheckPixel(110, 105, #FillHover, "Button: gedrückt hinausgezogen")
Mouse(view, #WM_LBUTTONUP, 20, 20) : CheckEvents(0, 0, 0, "Button: außerhalb losgelassen")
Click(120, 110) : CheckEvents(1, AUI::#Event_Click, a, "Button: Klick")
ShotAway() : CheckPixel(101, 118, #Fill, "Button: nach einem Mausklick kein Fokusrahmen")
Send(#WM_KEYDOWN, #VK_SHIFT) : Shot() : CheckPixel(101, 118, #Ink, "Button: nach einer Taste schon")
Send(#WM_KEYDOWN, #VK_SPACE) : UpdateWindow_(window) : Capture(window, #Wide, #High)
CheckPixel(110, 105, #FillPressed, "Button: Leertaste gedrückt") : CheckEvents(0, 0, 0, "Button: Leertaste noch unten")
Send(#WM_KEYDOWN, #VK_SPACE, 1 << 30) : Send(#WM_KEYUP, #VK_SPACE) : CheckEvents(1, AUI::#Event_Click, a, "Button: Leertaste")
ShotAway() : CheckPixel(110, 105, #Fill, "Button: Leertaste losgelassen")
Send(#WM_KEYUP, #VK_SPACE) : CheckEvents(0, 0, 0, "Button: Loslassen ohne Drücken")
Send(#WM_KEYDOWN, #VK_SPACE, 1 << 30) : Send(#WM_KEYUP, #VK_SPACE) : CheckEvents(0, 0, 0, "Button: Leertaste war schon vorher unten")
Send(#WM_KEYDOWN, #VK_RETURN) : Send(#WM_KEYDOWN, #VK_RETURN, 1 << 30) : CheckEvents(1, AUI::#Event_Click, a, "Button: Eingabetaste, Wiederholung zählt nicht")
Send(#WM_KEYDOWN, #VK_SPACE) : SetFocus_(WindowID(0)) : SetFocus_(window) : Send(#WM_KEYUP, #VK_SPACE)
CheckEvents(0, 0, 0, "Button: Fokus verloren, während die Leertaste unten war")
Send(#WM_KEYDOWN, #VK_A) : CheckEvents(0, 0, 0, "Button: andere Taste")
b = AUI::LabelCreate(view, 100, 100, 150, 36, "", 0)
Click(120, 110) : CheckEvents(1, AUI::#Event_Click, a, "Maus geht durch ein Label hindurch") : AUI::ObjectFree(b)
b = AUI::ProgressCreate(view, 100, 100, 150, 36, 0, 1)
Click(120, 110) : CheckEvents(1, AUI::#Event_Click, a, "und durch einen Fortschrittsbalken") : AUI::ObjectFree(b)
AUI::ControlEnable(a, #False) : Shot()
CheckPixel(110, 105, #FillDisabled, "Button: gesperrt") : Click(120, 110) : CheckEvents(0, 0, 0, "Button: gesperrt, kein Klick")
CheckQuad(AUI::ControlFocus(a), 0, "Button: gesperrt, kein Fokus") : CheckError(AUI::#ErrorCode_NotFocusable, "Button: gesperrt")
AUI::ControlEnable(a, #True) : AUI::ControlShow(a, #False) : Shot()
Ink(0, 0, #Wide, #High, Ground, @box) : CheckQuad(box\right, 0, "ControlShow versteckt")
AUI::ControlShow(a, #True) : CheckQuad(AUI::ControlFocus(a), 1, "ControlFocus")
Check(Bool(AUI::TestFocus(view) = a And GetFocus_() = window), "ControlFocus holt den Tastaturfokus")
AUI::ControlResize(a, 300, 200, 80, 30) : Shot() : Ink(0, 0, #Wide, #High, Ground, @box)
Check(Bool(Edges(@box) = ": 300,200,380,230"), "ControlResize", Edges(@box))
Ink(306, 204, 374, 226, #Fill, @box) : Check(Bool(Abs(box\left + box\right - 680) <= 3), "ControlResize setzt den Text neu", Edges(@box))
AUI::ObjectFree(a)

; Fokusrahmen mit Tab: innerhalb der View und von einem Gadget aus
StringGadget(1, 10, #High + 10, 100, 20, "")
a = AUI::ButtonCreate(view, 100, 100, 150, 36, "a") : b = AUI::ButtonCreate(view, 100, 200, 150, 36, "b")
Click(120, 110) : Key(#VK_TAB) : ShotAway() : CheckPixel(101, 218, #Ink, "Tab in der View zeigt den Fokus") : CheckPixel(101, 118, #Fill, "nur einmal")
Click(120, 110) : SetFocus_(GadgetID(1)) : SetFocus_(window) : ShotAway() : CheckPixel(101, 118, #Fill, "Fokus kommt ohne Tab zurück: kein Rahmen")
SetFocus_(GadgetID(1)) : Key(#VK_TAB, #True) : ShotAway() : CheckPixel(101, 218, #Ink, "Umschalt+Tab in die View zeigt den Fokus")
AUI::ObjectFree(a) : AUI::ObjectFree(b) : FreeGadget(1) : Pump() : Clicks = 0

; --- Checkbox und Schalter ---

For k = 2 To 3
  detail$ = StringField("Checkbox,Schalter", k - 1, ",") + ": "
  a = Create(k, 100, 100, 200, 30) : x = 100 + 4 + 9 + (k - 2) * 11 : AUI::ControlFocus(a)
  Send(#WM_KEYUP, #VK_SHIFT) : Mouse(view, #WM_LBUTTONDOWN, 5, 5) : Shot() ; ohne Fokusrahmen
  CheckValue(a, 0, detail$ + "beginnt aus") : CheckPixel(x, 115 - (k - 2) * 6, #Fill, detail$ + "leer")
  CheckPixel(x, 106 - (k - 2), #Mark, detail$ + "Rahmen")
  Ink(100, 100, 300, 130, Ground, @box) : i = 100 + 4 + 18 + (k - 2) * 22
  Check(Bool(box\left = 104 And Abs(box\top + box\bottom - 230) <= 1), detail$ + "Lage", Edges(@box))
  Ink(i, 100, 300, 130, Ground, @box) : Check(Bool(box\left >= i + 7 And box\left <= i + 11), detail$ + "Text rechts daneben", Edges(@box))
  Click(250, 115) : CheckEvents(1, AUI::#Event_Change, a, detail$ + "Klick auf den Text") : CheckValue(a, 1, detail$ + "ist an")
  ShotAway() : CheckPixel(106 + (k - 2) * 8, 115 - (k - 2) * 6, #Accent, detail$ + "farbig")
  Ink(106 + (k - 2) * 8, 107, 120, 122, #Accent, @box)
  If k = 2 : Check(Bool(box\right - box\left > 6 And Abs(box\left + box\right - 226) <= 3 And Abs(box\top + box\bottom - 230) <= 3), detail$ + "Haken mittig", Edges(@box)) : EndIf
  If k = 3 : CheckPixel(134, 115, #White, detail$ + "Knopf rechts") : CheckPixel(114, 115, #Accent, detail$ + "nicht mehr links") : EndIf
  AUI::ControlEnable(a, #False) : Shot() : CheckPixel(106 + (k - 2) * 8, 115 - (k - 2) * 6, #AccentDisabled, detail$ + "gesperrt")
  Click(250, 115) : CheckEvents(0, 0, 0, detail$ + "gesperrt, kein Ereignis") : CheckValue(a, 1, detail$ + "gesperrt, Wert bleibt")
  AUI::ControlEnable(a, #True) : AUI::ControlFocus(a)
  Send(#WM_KEYDOWN, #VK_SPACE) : Send(#WM_KEYUP, #VK_SPACE) : CheckEvents(1, AUI::#Event_Change, a, detail$ + "Leertaste") : CheckValue(a, 0, detail$ + "wieder aus")
  Send(#WM_KEYDOWN, #VK_RETURN) : CheckEvents(0, 0, 0, detail$ + "Eingabetaste gehört dem Programm")
  CheckQuad(AUI::ControlSetValue(a, 5), 1, detail$ + "ControlSetValue") : CheckValue(a, 1, detail$ + "begrenzt auf 1")
  AUI::ControlSetValue(a, -5) : CheckValue(a, 0, detail$ + "begrenzt auf 0") : CheckEvents(0, 0, 0, detail$ + "ControlSetValue meldet nichts")
  AUI::ObjectFree(a)
Next

; --- Slider ---

a = AUI::SliderCreate(view, 100, 100, 230, 28, 0, 100) : room = 230 - 20
AUI::ControlFocus(a) : Mouse(view, #WM_LBUTTONDOWN, 5, 5) : Shot()
CheckValue(a, 0, "Slider beginnt beim kleinsten Wert") : CheckPixel(110, 114, #Accent, "Slider: Kern") : CheckPixel(103, 114, #White, "Slider: Knopf")
CheckPixel(200, 114, #Rail, "Slider: Schiene") : CheckPixel(200, 111, #Ground, "Slider: über der Schiene")
AUI::ControlSetValue(a, 50) : Shot() : CheckPixel(150, 114, #Accent, "Slider: links vom Knopf farbig") : CheckPixel(270, 114, #Rail, "Slider: rechts nicht")
Ink(100, 100, 330, 110, Ground, @box) : Check(Bool(Abs(box\left + box\right - 430) <= 1), "Slider: Knopf in der Mitte", Edges(@box))
Mouse(view, #WM_LBUTTONDOWN, 208, 114) : Mouse(view, #WM_MOUSEMOVE, 208, 114) : Mouse(view, #WM_LBUTTONUP, 208, 114)
CheckEvents(0, 0, 0, "Slider: Klick auf den Knopf ändert nichts")
Mouse(view, #WM_LBUTTONDOWN, 208, 114) : Mouse(view, #WM_MOUSEMOVE, 229, 114) : CheckValue(a, 60, "Slider: Knopf folgt der Maus ohne Sprung")
Mouse(view, #WM_MOUSEMOVE, 2000, 300) : CheckValue(a, 100, "Slider: rechts hinausgezogen")
Mouse(view, #WM_MOUSEMOVE, -500, 114) : CheckValue(a, 0, "Slider: links hinausgezogen")
Mouse(view, #WM_LBUTTONUP, -500, 114) : CheckEvents(3, AUI::#Event_Change, a, "Slider: jede Änderung ein Ereignis")
Mouse(view, #WM_MOUSEMOVE, 200, 114) : CheckValue(a, 0, "Slider: nach dem Loslassen nichts mehr")
AUI::ControlSetRange(a, 0, 1000) : AUI::ControlSetValue(a, 1) ; kleiner als ein Pixel
Mouse(view, #WM_LBUTTONDOWN, 110, 114) : Mouse(view, #WM_MOUSEMOVE, 110, 114) : Mouse(view, #WM_LBUTTONUP, 110, 114)
CheckValue(a, 1, "Slider: Anfassen ändert auch bei großem Bereich nichts")
AUI::ControlSetValue(a, 100) : Shot() : CheckPixel(200, 114, #Rail, "Slider: Bereich 1000") : AUI::ControlSetRange(a, 0, 100) : ShotAway() : CheckPixel(200, 114, #Accent, "Slider: neuer Bereich wird gezeichnet")
ok = #True
For i = 1 To 3000
  Select i % 3
    Case 0 : lower = Random(200) - 100 : upper = lower + Random(1000)
    Case 1 : lower = -2147483648 + Random(1000) : upper = 2147483647 - Random(1000)
    Case 2 : lower = Random(2147483647) - 1073741824 : upper = lower + Random(1073741823)
  EndSelect
  AUI::ControlSetRange(a, lower, upper) : AUI::ControlSetValue(a, lower) : x = Random(240) + 95
  If x >= 100 And x < 330 And (x >= 120 Or i % 2)
    AUI::ControlSetValue(a, upper) : If x < 310 : Click(x, 114) : Else : x = 0 : EndIf
  Else
    x = 0
  EndIf
  If x
    n = x - 110 : If n < 0 : n = 0 : ElseIf n > room : n = room : EndIf
    value = lower + IntQ(Round((n * (upper - lower) * 2 + room) / (2 * room), #PB_Round_Down))
    If upper = lower : value = lower : EndIf
    If AUI::ControlGetValue(a) <> value : ok = #False : detail$ = ": " + Str(AUI::ControlGetValue(a)) + " statt " + Str(value) + " bei " + Str(x) + ", " + Str(lower) + " bis " + Str(upper) : EndIf
  EndIf
Next
Check(ok, "Slider: 3000 Klicks gleich Referenz", detail$) : Pump() : Clicks = 0
AUI::ControlSetRange(a, -20, 230) : AUI::ControlSetValue(a, 0)
Send(#WM_KEYDOWN, #VK_RIGHT) : Send(#WM_KEYDOWN, #VK_UP) : CheckValue(a, 2, "Slider: Pfeil rechts und hoch")
Send(#WM_KEYDOWN, #VK_LEFT) : Send(#WM_KEYDOWN, #VK_DOWN) : Send(#WM_KEYDOWN, #VK_LEFT) : CheckValue(a, -1, "Slider: Pfeil links und runter")
Send(#WM_KEYDOWN, #VK_PRIOR) : CheckValue(a, 24, "Slider: Bild auf") : Send(#WM_KEYDOWN, #VK_NEXT) : Send(#WM_KEYDOWN, #VK_NEXT) : CheckValue(a, -20, "Slider: Bild ab, begrenzt")
CheckEvents(8, AUI::#Event_Change, a, "Slider: Tasten melden Änderungen")
Send(#WM_KEYDOWN, #VK_HOME) : Send(#WM_KEYDOWN, #VK_LEFT) : CheckEvents(0, 0, 0, "Slider: am Anfang ändert sich nichts")
Send(#WM_KEYDOWN, #VK_END) : CheckValue(a, 230, "Slider: Ende") : Send(#WM_KEYDOWN, #VK_HOME) : CheckValue(a, -20, "Slider: Pos1")
Pump() : Clicks = 0
AUI::ControlSetRange(a, -2147483648, 2147483647) : AUI::ControlSetValue(a, 2147483647) : Send(#WM_KEYDOWN, #VK_RIGHT) : CheckValue(a, 2147483647, "Slider: größter Wert läuft nicht über")
AUI::ControlSetValue(a, -2147483648) : Send(#WM_KEYDOWN, #VK_NEXT) : CheckValue(a, -2147483648, "Slider: kleinster Wert läuft nicht über")
AUI::ControlSetRange(a, 0, 3) : AUI::ControlSetValue(a, 1) : Send(#WM_KEYDOWN, #VK_PRIOR) : CheckValue(a, 2, "Slider: Bild auf bei kleinem Bereich um 1")
AUI::ControlSetRange(a, 10, 5) : CheckValue(a, 10, "Slider: umgekehrter Bereich ist leer") : Click(200, 114) : CheckValue(a, 10, "Slider: leerer Bereich, Klick") : ShotAway()
CheckPixel(110, 114, #Accent, "Slider: leerer Bereich, Knopf links")
; Mausrad: nur mit Fokus und nur über dem Slider, je Raste ein Fünfzigstel des Bereichs
Pump() : Clicks = 0 : AUI::ControlSetRange(a, 0, 100) : AUI::ControlSetValue(a, 50) : AUI::ControlFocus(a)
Wheel(200, 114, 120) : CheckValue(a, 52, "Slider: Mausrad hoch") : CheckEvents(1, AUI::#Event_Change, a, "Slider: Mausrad meldet die Änderung")
Wheel(200, 114, -240) : CheckValue(a, 48, "Slider: zwei Rasten runter") : Wheel(200, 114, 120, #MK_SHIFT) : CheckValue(a, 50, "Slider: Mausrad mit Umschalt") : Wheel(200, 114, 120, #MK_CONTROL) : CheckValue(a, 50, "Slider: mit Strg gehört es dem Programm")
Wheel(200, 114, 30) : CheckValue(a, 50, "Slider: Bruchteil einer Raste") : Wheel(200, 114, 30) : CheckValue(a, 51, "Slider: Bruchteile zählen zusammen") : Wheel(400, 300, 120) : CheckValue(a, 51, "Slider: Mausrad daneben")
AUI::ControlSetValue(a, 99) : Pump() : Clicks = 0 : Wheel(200, 114, 120) : CheckValue(a, 100, "Slider: Mausrad bis zum Ende") : Wheel(200, 114, 120) : CheckValue(a, 100, "Slider: Mausrad am Ende") : CheckEvents(1, AUI::#Event_Change, a, "Slider: am Ende meldet es nichts mehr")
AUI::ControlSetRange(a, 0, 10) : AUI::ControlSetValue(a, 5) : Wheel(200, 114, -120) : CheckValue(a, 4, "Slider: Mausrad bei kleinem Bereich um 1") : Mouse(view, #WM_LBUTTONDOWN, 200, 114) : n = AUI::ControlGetValue(a) : Wheel(200, 114, 120) : CheckValue(a, n, "Slider: beim Ziehen steht das Mausrad still") : Mouse(view, #WM_LBUTTONUP, 200, 114)
AUI::ControlSetRange(a, -2147483648, 2147483647) : AUI::ControlSetValue(a, 0) : Wheel(200, 114, 120 * 200) : CheckValue(a, 2147483647, "Slider: 200 Rasten im größten Bereich") : Wheel(200, 114, -120 * 200) : CheckValue(a, -2147483648, "Slider: und zurück")
AUI::ControlSetRange(a, 5, 5) : Wheel(200, 114, 120) : CheckValue(a, 5, "Slider: Mausrad im leeren Bereich") : AUI::ControlSetRange(a, 0, 100) : AUI::ControlSetValue(a, 50)
AUI::ControlEnable(a, 0) : Wheel(200, 114, 120) : CheckValue(a, 50, "Slider: gesperrt") : AUI::ControlEnable(a, 1) : b = AUI::ButtonCreate(view, 10, 10, 50, 20, "") : AUI::ControlFocus(b) : Wheel(200, 114, 120) : CheckValue(a, 50, "Slider: Mausrad ohne Fokus")
Click(208, 114) : n = AUI::ControlGetValue(a) : Wheel(208, 114, 120) : CheckValue(a, n + 2, "Slider: nach einem Klick darauf") : AUI::ControlFocus(b) : AUI::ObjectFree(b) : AUI::ControlFocus(a) : Pump() : Clicks = 0
b = AUI::ScrollAreaCreate(view, 350, 100, 200, 100) : c = AUI::SliderCreate(b, 0, 0, 150, 28, 0, 100) : AUI::LabelCreate(b, 0, 900, 50, 50, "", 0) : Shot()
Wheel(400, 110, -120) : Check(Bool(AUI::ControlGetValue(b) > 0), "Slider: ohne Fokus scrollt der Bereich") : CheckValue(c, 0, "Slider: und sein Wert bleibt") : AUI::ControlSetValue(b, 0) : AUI::ControlFocus(c) : Wheel(400, 110, 120) : CheckValue(c, 2, "Slider: mit Fokus im Bereich") : Wheel(400, 110, -240) : CheckValue(c, 0, "Slider: am Anfang") : CheckValue(b, 0, "Slider: dann scrollt der Bereich nicht")
AUI::ObjectFree(b) : AUI::ControlFocus(a) : AUI::ControlSetValue(a, 10) : Pump() : Clicks = 0
AUI::ControlSetRange(a, 0, 100) : AUI::ControlResize(a, 100, 100, 12, 6) : Click(105, 103) : CheckValue(a, 10, "Slider: schmaler als der Knopf") : ShotAway() : CheckPixel(103, 103, #White, "Slider: Knopf bleibt links") : Clicks = 0
AUI::ObjectFree(a)

; --- Fortschrittsbalken ---

a = AUI::ProgressCreate(view, 100, 100, 200, 10, -50, 150)
CheckValue(a, -50, "Fortschritt beginnt beim kleinsten Wert") : ok = #True
For i = -50 To 140 Step 7 ; ganz rechts ist die Form rund
  AUI::ControlSetValue(a, i) : Shot()
  n = 0 : For x = 100 To 299 : If Pixel(x, 105) = #Accent : n = x - 99 : EndIf : Next
  If n <> i + 50 : ok = #False : detail$ = ": " + Str(n) + " Pixel bei " + Str(i) : EndIf
Next
Check(ok, "Fortschritt: ein Pixel je Schritt", detail$)
CheckPixel(295, 105, #Rail, "Fortschritt: Rest grau") : CheckPixel(100, 100, #Ground, "Fortschritt: runde Ecke") : CheckPixel(200, 100, #Accent, "Fortschritt: volle Höhe")
AUI::ControlSetRange(a, 0, 3) : AUI::ControlSetValue(a, 1) : Shot() : CheckPixel(166, 105, #Accent, "Fortschritt: gerundet") : CheckPixel(167, 105, #Rail, "Fortschritt: nicht mehr") : AUI::ControlSetRange(a, -50, 150)
AUI::ControlSetValue(a, 999) : CheckValue(a, 150, "Fortschritt: begrenzt") : AUI::ControlSetRange(a, 0, 100) : CheckValue(a, 100, "Fortschritt: neuer Bereich begrenzt den Wert")
CheckQuad(AUI::ControlFocus(a), 0, "Fortschritt nimmt keinen Fokus an") : CheckError(AUI::#ErrorCode_NotFocusable, "Fortschritt")
CheckEvents(0, 0, 0, "Fortschritt meldet nichts") : AUI::ObjectFree(a)

; --- Skalierung ---

a = AUI::CheckboxCreate(view, 20, 20, 200, 30, "Übernehmen") : b = AUI::ButtonCreate(view, 20, 60, 200, 30, "Übernehmen") : AUI::ControlSetValue(a, 1)
Shot() : Ink(43, 20, 220, 50, Ground, @box) : AUI::TestSetDpi(view, 192) : Shot() : Ink(86, 40, 440, 100, Ground, @other)
n = (other\right - other\left) * 100 / (box\right - box\left) : i = (other\bottom - other\top) * 100 / (box\bottom - box\top)
Check(Bool(n > 185 And n < 215 And i > 175 And i < 225), "192 DPI: Text doppelt so groß", ": " + Str(n) + " % breit, " + Str(i) + " % hoch")
CheckPixel(50, 70, #Accent, "192 DPI: Box") : CheckPixel(46, 70, #Ground, "192 DPI: links davon") : CheckPixel(300, 121, #Line, "192 DPI: Rahmen zwei Pixel breit")
Ink(52, 58, 80, 82, #Accent, @box) : Check(Bool(box\right - box\left > 14 And Abs(box\left + box\right - 132) <= 5), "192 DPI: Haken", Edges(@box))
AUI::TestSetDpi(view, 96) : AUI::ObjectFree(a) : AUI::ObjectFree(b)

; --- Lebensdauer ---

For k = 0 To 5 : AUI::ObjectFree(Create(k, 0, 0, 100, 30)) : Next : Pump()
before = AUI::TestCounter(0) : ok = #True
For i = 1 To 3000
  a = Create(i % 6, 10, 10, 100, 30)
  If i % 6 < 4 : AUI::ControlSetText(a, "Text " + Str(i)) : AUI::ControlResize(a, 10, 10, 90, 30) : EndIf
  If i % 10 = 0 : UpdateWindow_(window) : EndIf
  If AUI::ObjectFree(a) = 0 : ok = #False : EndIf
Next
Check(ok, "3000 Controls angelegt und freigegeben") : CheckQuad(AUI::TestCounter(0), before, "Zähler unverändert")

; Speichermangel und COM-Fehler an jeder Stelle. Die neue View hat noch keine Schrift.
For d = 0 To 1
  detail$ = "" : ok = #True : n = 0
  For k = 0 To 5
    i = 0
    Repeat
      i + 1 : c = view : view = AUI::ViewCreate(WindowID(0), 0, 0, 100, 100) : before = AUI::TestCounter(0)
      If d : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
      a = Create(k, 0, 0, 100, 30) : error = AUI::LastError()
      AUI::TestFailCom(0) : AUI::TestFailAlloc(0)
      If a = 0
        n + 1 : If error <> 6 + d : ok = #False : detail$ = ": Fehlercode " + Str(error) : EndIf ; OutOfMemory, System
        If AUI::TestCounter(0) > before + 3 : ok = #False : detail$ = ": Reste" : EndIf ; die Schrift darf bleiben
      EndIf
      AUI::ObjectFree(view) : view = c
    Until a Or i > 50
    If i > 50 : ok = #False : detail$ = ": Control " + Str(k) + " entsteht nie" : EndIf
  Next
  Check(Bool(ok And n > 5), StringField("Speichermangel,COM-Fehler", d + 1, ",") + " beim Anlegen", detail$ + " (" + Str(n) + " Stellen)")
Next
a = AUI::ButtonCreate(view, 50, 50, 200, 40, "Übernehmen") : Shot() : CopyMemory(*Image, *copy, #Wide * #High * 4)
before = AUI::TestCounter(0) : ok = #True : i = 0
Repeat
  i + 1 : AUI::TestFailAlloc(i) : n = AUI::ControlSetText(a, "Neu") : error = AUI::LastError() : AUI::TestFailAlloc(0)
  If n = 0
    InvalidateRect_(window, 0, 0) : Shot()
    If error <> AUI::#ErrorCode_OutOfMemory Or AUI::TestCounter(0) <> before Or CompareMemory(*Image, *copy, #Wide * #High * 4) = 0 : ok = #False : EndIf
  EndIf
Until n Or i > 20
Check(Bool(ok And i = 3), "ControlSetText: bei Speichermangel bleibt der alte Text", " (" + Str(i) + ")")
Shot() : CheckQuad(CompareMemory(*Image, *copy, #Wide * #High * 4), 0, "danach klappt es")
AUI::TestFailAlloc(0) : AUI::ControlResize(a, 50, 50, 201, 40) : AUI::TestFailAlloc(1) : AUI::LastError() : UpdateWindow_(window) : AUI::TestFailAlloc(0)
InvalidateRect_(window, 0, 0) : Shot() : Ink(60, 54, 240, 86, #Fill, @box) : Check(box\right, "Speichermangel beim Zeichnen: der Text kommt beim nächsten Mal")
CheckQuad(AUI::ControlSetText(a, Space(100000) + "x"), 1, "sehr langer Text") : Shot()
AUI::ObjectFree(a)
For k = 0 To 5 : AUI::ControlFocus(Create(k, 10, 10 + k * 40, 200, 30)) : Next : Shot()
CheckQuad(AUI::Shutdown(), 0, "Shutdown mit allen Controls: kein Leck")

CheckAllFunctions("ControlGetX,ControlGetY,ControlGetWidth,ControlGetHeight,ControlGetVisible,ViewEnableZoom,Font,ControlSetFont,ViewSetZoom,ViewGetZoom,ViewGetFocus,Animation,Drop,Drag,ViewSetAccessKeys,ControlSetAccessible,Custom,Paint,Path,Outline,Tabs,Group,NumberField,Knob,ControlSetAccessible,List,Combo,Menu,ControlSetTooltip,ControlReveal,ScrollArea,Option,Board,Image,Picture,ControlSetPicture,ErrorSet,Test,Row,Column,Layout,Theme,TextField,Version,Event,ViewResize,ControlTextPointer,Table,ControlSetScrollX,ControlGetScrollX,Editor") ; FieldTests.pb, SvgTests.pb
TestEnd()
