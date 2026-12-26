; ScrollTests.pb - prüft den Scrollbereich: Lage des Inhalts, Beschneiden, Leiste, Mausrad, Tasten, Fokus
;
; Ein Modell in PureBasic rechnet bei zufälligen Änderungen Lage, Bild, Maus und Mausrad mit. Hilfen
; stehen in Window.pbi und Control.pbi.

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

#Bar = 14 ; Breite der Leiste
#Visible = 1 : #Enabled = 2 : #Hover = 16 : #Pressed = 32 : #Covered = 128 ; aus widget.inc

Global ThreadResult, Wheels, Lines, Foreign

Procedure.s BoxOf(handle)
  ProcedureReturn Str(AUI::TestGet(handle, 1)) + "," + Str(AUI::TestGet(handle, 2)) + "," + Str(AUI::TestGet(handle, 3)) + "," + Str(AUI::TestGet(handle, 4))
EndProcedure

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

Procedure CheckPlace(area, value, handle, expected$, name$)
  CheckText(Str(AUI::ControlGetValue(area)) + ": " + BoxOf(handle), Str(value) + ": " + expected$, name$)
EndProcedure

; Mausrad, delta = 120 je Raste, x und y in Pixeln der View
Procedure Wheel(delta, x, y, keys = 0)
  Protected point.POINT
  point\x = x : point\y = y : ClientToScreen_(window, @point)
  SendMessage_(window, #WM_MOUSEWHEEL, (delta & $FFFF) << 16 | keys, (point\x & $FFFF) | (point\y & $FFFF) << 16)
EndProcedure

Procedure Down(key)
  Send(#WM_KEYDOWN, key)
EndProcedure

; Zählt, was die View an das Fenster weitergibt
Procedure Callback(hwnd, message, wParam, lParam)
  If message = #WM_MOUSEWHEEL : Wheels + 1 : EndIf
  ProcedureReturn #PB_ProcessPureBasicEvents
EndProcedure

Procedure CheckWheels(count, name$)
  Check(Bool(Wheels = count), name$, ": " + Str(Wheels) + " weitergegeben") : Wheels = 0
EndProcedure

Procedure ForeignThread(area)
  ThreadResult = AUI::ScrollAreaCreate(view, 0, 0, 10, 10) + AUI::ScrollAreaSetHorizontal(area, 1) + AUI::ControlSetScrollX(area, 1) + AUI::ControlGetScrollX(area) + AUI::ButtonCreate(area, 0, 0, 10, 10, "") + AUI::ControlReveal(area)
  If AUI::LastError() <> AUI::#ErrorCode_WrongThread : ThreadResult = -1 : EndIf
EndProcedure

; Höhe des Textcursors im Fenster
Procedure CaretY()
  Protected point.POINT
  GetCaretPos_(@point) : ProcedureReturn point\y
EndProcedure

; --- Modell: Knoten in der Reihenfolge des Anlegens, 0 ist die View ---

Structure NODE
  handle.i
  up.i   ; Bereich, in dem er liegt
  area.i ; 1 = Scrollbereich
  x.i : y.i : w.i : h.i
  shown.i
  focus.i
  color.i
  value.i : most.i
  wide.i : sx.i : sxmost.i ; 1 = scrollt auch waagerecht, Stelle, größte Stelle
  covered.i
  left.i : top.i : right.i : bottom.i ; Pixel
  cl.i : ct.i : cr.i : cb.i           ; davon zu sehen
EndStructure

Global Dim N.NODE(4000), Count, Dpi, Zoom = 100, *Model = AllocateMemory(#Wide * #High * 4)

Procedure Scaled(value)
  ProcedureReturn Round(value * Dpi * Zoom / 9600.0 + 0.5, #PB_Round_Down)
EndProcedure

Procedure.i Least(a, b) : If a < b : ProcedureReturn a : EndIf : ProcedureReturn b : EndProcedure
Procedure.i Most(a, b) : If a > b : ProcedureReturn a : EndIf : ProcedureReturn b : EndProcedure

; Linke Kante der einen und obere der anderen Leiste in Pixeln
Procedure BarLeft(i)
  ProcedureReturn N(N(i)\up)\left - Scaled(N(N(i)\up)\sx) + Scaled(N(i)\x + N(i)\w - #Bar)
EndProcedure

Procedure BarTop(i)
  ProcedureReturn N(N(i)\up)\top - Scaled(N(N(i)\up)\value) + Scaled(N(i)\y + N(i)\h - #Bar)
EndProcedure

; Rechnet Stellen, Lagen und sichtbare Teile neu
Procedure Model()
  Protected i, k, high, wide, bars, last
  For i = 1 To Count
    If N(i)\area
      high = 0 : wide = 0 : bars = 0 : last = -1
      For k = i + 1 To Count : If N(k)\up = i And N(k)\handle And N(k)\shown : high = Most(high, N(k)\y + N(k)\h) : wide = Most(wide, N(k)\x + N(k)\w) : EndIf : Next
      While bars <> last ; jede Leiste kann die andere nötig machen
        last = bars
        If high > N(i)\h - Bool(bars & 2) * #Bar : bars | 1 : EndIf
        If N(i)\wide And wide > N(i)\w - Bool(bars & 1) * #Bar : bars | 2 : EndIf
      Wend
      N(i)\most = Most(0, high - N(i)\h + Bool(bars & 2) * #Bar) : N(i)\value = Least(N(i)\value, N(i)\most)
      N(i)\sxmost = Bool(N(i)\wide) * Most(0, wide - N(i)\w + Bool(bars & 1) * #Bar) : N(i)\sx = Least(N(i)\sx, N(i)\sxmost)
    EndIf
  Next
  N(0)\cr = #Wide : N(0)\cb = #High : N(0)\shown = 1
  For i = 1 To Count
    If N(i)\handle = 0 : Continue : EndIf
    k = N(i)\up
    N(i)\covered = Bool(N(k)\covered Or N(k)\shown = 0)
    N(i)\left = N(k)\left - Scaled(N(k)\sx) + Scaled(N(i)\x) : N(i)\right = N(k)\left - Scaled(N(k)\sx) + Scaled(N(i)\x + N(i)\w)
    N(i)\top = N(k)\top - Scaled(N(k)\value) + Scaled(N(i)\y) : N(i)\bottom = N(k)\top - Scaled(N(k)\value) + Scaled(N(i)\y + N(i)\h)
    wide = N(k)\cr : If k And N(k)\most : wide = Least(wide, BarLeft(k)) : EndIf
    high = N(k)\cb : If k And N(k)\sxmost : high = Least(high, BarTop(k)) : EndIf
    N(i)\cl = Most(N(i)\left, N(k)\cl) : N(i)\cr = Least(N(i)\right, wide)
    N(i)\ct = Most(N(i)\top, N(k)\ct) : N(i)\cb = Least(N(i)\bottom, high)
  Next
EndProcedure

Procedure FillModel(left, top, right, bottom, color)
  Protected y
  left = Most(left, 0) : top = Most(top, 0) : right = Least(right, #Wide) : bottom = Least(bottom, #High)
  If left < right : For y = top To bottom - 1 : FillMemory(*Model + (y * #Wide + left) * 4, (right - left) * 4, color, #PB_Long) : Next : EndIf
EndProcedure

; Zeichnet das Modell und vergleicht. -1 = Leiste, wird hier nicht verglichen
Procedure.s ModelCompare()
  Protected i, k, x, *a.Long, *b.Long, is$, expected$
  Model()
  FillModel(0, 0, #Wide, #High, Ground)
  For i = 1 To Count
    If N(i)\handle = 0 : Continue : EndIf
    If N(i)\area And AUI::ControlGetValue(N(i)\handle) <> N(i)\value : ProcedureReturn "Stelle von " + Str(i) + " ist " + Str(AUI::ControlGetValue(N(i)\handle)) + " statt " + Str(N(i)\value) : EndIf
    If N(i)\area And AUI::ControlGetScrollX(N(i)\handle) <> N(i)\sx : ProcedureReturn "waagerechte Stelle von " + Str(i) + " ist " + Str(AUI::ControlGetScrollX(N(i)\handle)) + " statt " + Str(N(i)\sx) : EndIf
    If N(i)\area And Bool(AUI::TestBar(N(i)\handle)) <> Bool(N(i)\most) : ProcedureReturn "Leiste von " + Str(i) : EndIf
    If N(i)\area And Bool(AUI::TestAcross(N(i)\handle)) <> Bool(N(i)\sxmost) : ProcedureReturn "waagerechte Leiste von " + Str(i) : EndIf
    k = 0 : If N(i)\area : k = AUI::TestBar(N(i)\handle) : EndIf
    If k And Bool(AUI::TestGet(k, 0) & #Covered) <> Bool(N(i)\covered Or N(i)\shown = 0) : ProcedureReturn "Leiste verdeckt " + Str(i) : EndIf
    k = 0 : If N(i)\area : k = AUI::TestAcross(N(i)\handle) : EndIf
    If k And Bool(AUI::TestGet(k, 0) & #Covered) <> Bool(N(i)\covered Or N(i)\shown = 0) : ProcedureReturn "waagerechte Leiste verdeckt " + Str(i) : EndIf
    is$ = BoxOf(N(i)\handle) : expected$ = Str(N(i)\left) + "," + Str(N(i)\top) + "," + Str(N(i)\right) + "," + Str(N(i)\bottom)
    If is$ <> expected$ : ProcedureReturn "Lage von " + Str(i) + " ist " + is$ + " statt " + expected$ : EndIf
    If Bool(AUI::TestGet(N(i)\handle, 0) & #Covered) <> N(i)\covered : ProcedureReturn "verdeckt " + Str(i) : EndIf
    If N(i)\covered Or N(i)\shown = 0 : Continue : EndIf
    If N(i)\area = 0 : FillModel(N(i)\cl, N(i)\ct, N(i)\cr, N(i)\cb, N(i)\color) : EndIf
    x = N(i)\cb : If N(i)\sxmost : x = Least(x, BarTop(i)) : EndIf
    If N(i)\area And N(i)\most : FillModel(Most(BarLeft(i), N(i)\cl), N(i)\ct, N(i)\cr, x, -1) : EndIf
    x = N(i)\cr : If N(i)\most : x = Least(x, BarLeft(i)) : EndIf
    If N(i)\area And N(i)\sxmost : FillModel(N(i)\cl, Most(BarTop(i), N(i)\ct), x, N(i)\cb, -1) : EndIf ; die Ecke dazwischen bleibt frei
  Next
  Shot()
  *a = *Model : *b = *Image
  For x = 0 To #Wide * #High - 1
    If *a\l <> -1 And (*a\l ! *b\l) & $FFFFFF : ProcedureReturn "Pixel " + Str(x % #Wide) + "," + Str(x / #Wide) + " ist $" + Hex(*b\l & $FFFFFF) + " statt $" + Hex(*a\l & $FFFFFF) : EndIf
    *a + 4 : *b + 4
  Next
  ProcedureReturn ""
EndProcedure

; Oberster Knoten an einer Stelle, -1 = eine Leiste
Procedure ModelHit(x, y, wheel)
  Protected i
  For i = Count To 1 Step -1
    If N(i)\handle = 0 Or N(i)\covered Or N(i)\shown = 0 Or x < N(i)\cl Or x >= N(i)\cr Or y < N(i)\ct Or y >= N(i)\cb : Continue : EndIf
    If N(i)\area = 0 Or wheel : ProcedureReturn i : EndIf
    If N(i)\most And x >= BarLeft(i) And (N(i)\sxmost = 0 Or y < BarTop(i)) : ProcedureReturn -1 : EndIf
    If N(i)\sxmost And y >= BarTop(i) And (N(i)\most = 0 Or x < BarLeft(i)) : ProcedureReturn -1 : EndIf
  Next
EndProcedure

Procedure ModelDelete(i)
  Protected k
  N(i)\handle = 0
  For k = i + 1 To Count : If N(k)\up = i And N(k)\handle : ModelDelete(k) : EndIf : Next
EndProcedure

; Ein Knoten, den es noch gibt, 0 = keiner. area = 1: nur Bereiche
Procedure Pick(area = 0)
  Protected i, turn
  If Count = 0 : ProcedureReturn 0 : EndIf
  For turn = 1 To 200
    i = Random(Count, 1)
    If N(i)\handle And (area = 0 Or N(i)\area) : ProcedureReturn i : EndIf
  Next
EndProcedure

Procedure ModelReveal(i)
  Protected top = N(i)\y, bottom = N(i)\y + N(i)\h, left = N(i)\x, right = N(i)\x + N(i)\w, k = N(i)\up
  While k
    N(k)\value = Least(Most(N(k)\value, bottom - N(k)\h + Bool(N(k)\sxmost) * #Bar), top)
    N(k)\value = Most(0, Least(N(k)\value, N(k)\most))
    top + N(k)\y - N(k)\value : bottom + N(k)\y - N(k)\value
    N(k)\sx = Least(Most(N(k)\sx, right - N(k)\w + Bool(N(k)\most) * #Bar), left) : N(k)\sx = Most(0, Least(N(k)\sx, N(k)\sxmost))
    left + N(k)\x - N(k)\sx : right + N(k)\x - N(k)\sx : k = N(k)\up
  Wend
EndProcedure

Define i, j, k, a, b, c, d, e, f, g, n, x, y, ok, before, error, detail$, thread, second, value, area, inner, column, row, notch, steps, keys, turned
Define box.RECT, Dim H(99)

; --- Fehler ---

OpenTestWindow(0, #W, #H) : SetWindowCallback(@Callback(), 0)
CheckQuad(AUI::ScrollAreaCreate(1, 0, 0, 10, 10), 0, "Anlegen ohne Init") : CheckError(AUI::#ErrorCode_NotInitialized, "Anlegen ohne Init")
AUI::Init() : Lines = 3 : SystemParametersInfo_(#SPI_GETWHEELSCROLLLINES, 0, @Lines, 0)
view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
value = GetSysColor_(#COLOR_BTNFACE) : Ground = RGB(Blue(value), Green(value), Red(value))
CheckQuad(AUI::ScrollAreaCreate(4711, 0, 0, 10, 10), 0, "View, die es nicht gibt") : CheckError(AUI::#ErrorCode_InvalidHandle, "View, die es nicht gibt")
a = AUI::ButtonCreate(view, 0, 0, 10, 10, "")
CheckQuad(AUI::ScrollAreaCreate(a, 0, 0, 10, 10), 0, "Button statt View") : CheckError(AUI::#ErrorCode_WrongType, "Button statt View")
CheckQuad(AUI::LabelCreate(a, 0, 0, 10, 10, "", 0), 0, "Control in einem Button") : CheckError(AUI::#ErrorCode_WrongType, "Control in einem Button")
CheckQuad(AUI::OptionCreate(a, 0, 0, 10, 10, "", 0), 0, "Optionsfeld in einem Button") : CheckError(AUI::#ErrorCode_WrongType, "Optionsfeld in einem Button")
CheckQuad(AUI::ControlReveal(a), 1, "ControlReveal ohne Scrollbereich geht auch") : AUI::ObjectFree(a)
CheckQuad(AUI::ControlReveal(4711), 0, "ControlReveal, falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "ControlReveal, falsches Handle")
CheckQuad(AUI::ControlReveal(view), 0, "ControlReveal, View") : CheckError(AUI::#ErrorCode_WrongType, "ControlReveal, View")
area = AUI::ScrollAreaCreate(view, 50, 40, 200, 100) : Check(area, "ScrollAreaCreate")
CheckQuad(AUI::ControlEnable(area, 0), 0, "ControlEnable") : CheckError(AUI::#ErrorCode_WrongType, "ControlEnable")
CheckQuad(AUI::ControlSetText(area, ""), 0, "ControlSetText") : CheckError(AUI::#ErrorCode_WrongType, "ControlSetText")
CheckQuad(AUI::ControlSetRange(area, 0, 1), 0, "ControlSetRange") : CheckError(AUI::#ErrorCode_WrongType, "ControlSetRange")
CheckQuad(AUI::ViewWindow(area), window, "ViewWindow geht auch mit einem Bereich")
CheckQuad(AUI::ViewResize(area, 0, 0, 1, 1), 0, "ViewResize") : CheckError(AUI::#ErrorCode_WrongType, "ViewResize")
CheckQuad(AUI::ControlFocus(area), 0, "ControlFocus, leer") : CheckError(AUI::#ErrorCode_NotFocusable, "ControlFocus, leer")
before = AUI::TestCounter(0) : thread = CreateThread(@ForeignThread(), area) : WaitThread(thread, 10000)
Check(Bool(ThreadResult = 0 And AUI::TestCounter(0) = before), "fremder Thread wird abgewiesen")
H(0) = area : For i = 1 To 32 : H(i) = AUI::ScrollAreaCreate(H(i - 1), 0, 0, 100, 100) : Next
error = AUI::LastError() : Check(Bool(H(31) And H(32) = 0 And error = AUI::#ErrorCode_LayoutConflict), "höchstens 32 ineinander", ": " + Str(error))
AUI::ObjectFree(H(1)) : CheckQuad(AUI::ControlGetValue(H(31)), 0, "innere sind mit weg") : CheckError(AUI::#ErrorCode_InvalidHandle, "innere sind mit weg")
CheckQuad(AUI::TestCounter(0), before, "nichts bleibt übrig")

; --- Lage, Stelle und Leiste. Der Bereich reicht von 50,40 bis 250,140 ---

a = AUI::ButtonCreate(area, 10, 5, 100, 30, "A") : CheckPlace(area, 0, a, "60,45,160,75", "Lage ab dem Bereich")
CheckQuad(AUI::TestBar(area), 0, "keine Leiste") : AUI::ControlSetValue(area, 50) : CheckQuad(AUI::ControlGetValue(area), 0, "nichts zu scrollen")
AUI::ControlResize(a, 10, 70, 100, 30) : CheckQuad(AUI::TestBar(area), 0, "passt genau")
AUI::ControlResize(a, 10, 71, 100, 30) : b = AUI::TestBar(area) : Check(b, "eine Einheit zu viel") : CheckText(BoxOf(b), "236,40,250,140", "Lage der Leiste")
AUI::ControlResize(a, 10, 270, 100, 30) : AUI::ControlSetValue(area, 50) : CheckPlace(area, 50, a, "60,260,160,290", "ControlSetValue")
AUI::ControlSetValue(area, 9999) : CheckPlace(area, 200, a, "60,110,160,140", "begrenzt") : AUI::ControlSetValue(area, -5) : CheckPlace(area, 0, a, "60,310,160,340", "auch oben")
AUI::ControlSetValue(area, $7FFFFFFF) : CheckQuad(AUI::ControlGetValue(area), 200, "größter Wert") : AUI::ControlSetValue(area, $80000000) : CheckQuad(AUI::ControlGetValue(area), 0, "kleinster Wert")
CheckEvents(0, 0, 0, "das Programm löst kein Ereignis aus")
AUI::ControlSetValue(area, 200) : AUI::ControlResize(area, 50, 40, 200, 150) : CheckPlace(area, 150, a, "60,160,160,190", "größerer Bereich begrenzt die Stelle")
AUI::ControlResize(area, 60, 50, 200, 100) : CheckPlace(area, 150, a, "70,170,170,200", "der Inhalt geht mit") : CheckText(BoxOf(AUI::TestBar(area)), "246,50,260,150", "die Leiste auch")
AUI::ControlResize(area, 50, 40, 200, 100) : AUI::ControlSetValue(area, 200)
AUI::ControlShow(a, #False) : CheckQuad(AUI::ControlGetValue(area), 0, "verstecktes zählt nicht") : CheckQuad(AUI::TestBar(area), 0, "Leiste verschwindet") : AUI::ControlShow(a, #True) : Check(AUI::TestBar(area), "und kommt wieder")
b = AUI::LabelCreate(area, 0, 380, 10, 20, "", 0) : AUI::ControlSetValue(area, 300) : CheckQuad(AUI::ControlGetValue(area), 300, "neues Control") : AUI::ObjectFree(b) : CheckQuad(AUI::ControlGetValue(area), 200, "freigegebenes Control")
AUI::ControlResize(a, 10, -20, 100, 30) : CheckPlace(area, 0, a, "60,20,160,50", "oberhalb ist nichts zu erreichen")
AUI::ControlResize(a, 0, $7FFFFFFF, 100, $7FFFFFFF) : AUI::ControlSetValue(area, $7FFFFFFF) : CheckQuad(AUI::ControlGetValue(area), 1 << 27 - 100, "riesige Maße")
AUI::ControlReveal(a) : CheckQuad(AUI::ControlGetValue(area), 1 << 27 - 100, "ControlReveal dabei") : Shot() : AUI::ControlResize(a, 10, 270, 100, 30) : AUI::ControlSetValue(area, 0)

; --- Mausrad ---

If Lines = -1 : notch = 84 : Else : notch = Lines * 16 : EndIf ; 84 = Seite
CheckWheels(0, "noch nichts")
Wheel(-120, 100, 60) : CheckQuad(AUI::ControlGetValue(area), notch, "eine Raste nach unten") : CheckEvents(1, AUI::#Event_Change, area, "eine Raste") : CheckWheels(0, "benutzt")
Wheel(120, 100, 60) : CheckQuad(AUI::ControlGetValue(area), 0, "nach oben") : CheckEvents(1, AUI::#Event_Change, area, "nach oben")
Wheel(120, 100, 60) : CheckEvents(0, 0, 0, "schon oben") : CheckWheels(1, "das Fenster bekommt es")
Wheel(-120, 300, 60) : CheckQuad(AUI::ControlGetValue(area), 0, "daneben") : CheckWheels(1, "daneben")
Wheel(-120, 100, 60, #MK_CONTROL) : CheckQuad(AUI::ControlGetValue(area), 0, "mit Strg") : CheckWheels(1, "mit Strg")
For i = 1 To 120 : Wheel(-1, 100, 60) : Next : CheckQuad(AUI::ControlGetValue(area), notch, "Touchpad: 120 kleine Schritte") : CheckWheels(0, "auch Bruchteile sind benutzt") : Pump() : Clicks = 0
AUI::ControlSetValue(area, 0) : If Lines = 3 : AUI::ControlSetValue(area, 100) : Wheel(-2, 100, 60) : Wheel(3, 100, 60) : CheckQuad(AUI::ControlGetValue(area), 99, "der Rest verfällt beim Umkehren") : AUI::ControlSetValue(area, 0) : EndIf ; 0,8 und 1,2 Einheiten
b = AUI::LabelCreate(view, 60, 40, 100, 100, "", 0) : Wheel(-120, 100, 60) : CheckQuad(AUI::ControlGetValue(area), notch, "durch ein Label der View hindurch") : AUI::ObjectFree(b) : AUI::ControlSetValue(area, 0)
Wheel(-32640, 100, 60) : CheckQuad(AUI::ControlGetValue(area), 200, "viele Rasten auf einmal") : AUI::ControlSetValue(area, 0) : Pump() : Clicks = 0
Wheel(-120, 240, 60) : CheckQuad(AUI::ControlGetValue(area), notch, "auch über der Leiste") : AUI::ControlSetValue(area, 0)
AUI::ControlEnable(a, #False) : AUI::ControlSetValue(area, 200) : Wheel(120, 100, 120) : CheckQuad(AUI::ControlGetValue(area), 200 - notch, "über einem gesperrten Control") : AUI::ControlEnable(a, #True) : Pump() : Clicks = 0
Mouse(view, #WM_LBUTTONDOWN, 245, 45) : n = AUI::ControlGetValue(area) : Wheel(-120, 100, 60) : CheckQuad(AUI::ControlGetValue(area), n, "während die Maus zieht, ruht das Rad") : Mouse(view, #WM_LBUTTONUP, 245, 45) : CheckWheels(0, "und niemand sonst bekommt es")
AUI::ControlSetValue(area, 0) : Pump() : Clicks = 0
; Innerer Bereich von 60,60 bis 160,110
inner = AUI::ScrollAreaCreate(area, 10, 20, 100, 50) : b = AUI::LabelCreate(inner, 0, 0, 80, 60, "", 0)
Wheel(-120, 100, 80) : CheckQuad(AUI::ControlGetValue(inner), 10, "innen zuerst") : CheckQuad(AUI::ControlGetValue(area), 0, "außen bleibt") : CheckEvents(1, AUI::#Event_Change, inner, "nur der innere meldet sich")
Wheel(-120, 100, 80) : CheckQuad(AUI::ControlGetValue(area), notch, "dann außen") : CheckEvents(1, AUI::#Event_Change, area, "dann außen")
AUI::ControlSetValue(area, 0) : AUI::ControlResize(b, 0, 0, 80, 30) : Wheel(-120, 100, 80) : CheckQuad(AUI::ControlGetValue(area), notch, "ein Bereich, in dem alles passt, lässt das Rad durch") : Pump() : Clicks = 0 : Wheel(-1, 100, 80) : CheckWheels(0, "auch Bruchteile") : AUI::ObjectFree(inner)
AUI::ControlSetValue(area, 0) : Pump() : Clicks = 0

; --- Leiste: Bahn 42 bis 138 (96 lang), Schieber 96 * 100 / 300 = 32 ---

Mouse(view, #WM_LBUTTONDOWN, 243, 120) : CheckQuad(AUI::ControlGetValue(area), 100, "Klick unter dem Schieber blättert") : CheckEvents(1, AUI::#Event_Change, area, "blättern") : Mouse(view, #WM_MOUSEMOVE, 243, 60) : Mouse(view, #WM_LBUTTONUP, 243, 60) : CheckQuad(AUI::ControlGetValue(area), 100, "danach zieht nichts")
Click(243, 45) : CheckQuad(AUI::ControlGetValue(area), 0, "darüber zurück") : Click(243, 42) : CheckQuad(AUI::ControlGetValue(area), 0, "Klick auf den Schieber bewegt nichts") : Pump() : Clicks = 0
Mouse(view, #WM_LBUTTONDOWN, 243, 50) : Mouse(view, #WM_MOUSEMOVE, 243, 50) : CheckEvents(0, 0, 0, "gedrückt ohne Bewegung")
Mouse(view, #WM_MOUSEMOVE, 243, 82) : CheckQuad(AUI::ControlGetValue(area), 100, "halbe Bahn") : CheckEvents(1, AUI::#Event_Change, area, "ziehen")
Mouse(view, #WM_MOUSEMOVE, 500, 114) : CheckQuad(AUI::ControlGetValue(area), 200, "bis zum Ende, auch neben der Leiste") : Mouse(view, #WM_MOUSEMOVE, 243, 9000) : CheckQuad(AUI::ControlGetValue(area), 200, "weit darunter")
Mouse(view, #WM_MOUSEMOVE, 243, -9000) : CheckQuad(AUI::ControlGetValue(area), 0, "weit darüber") : Mouse(view, #WM_MOUSEMOVE, 243, 83) : Mouse(view, #WM_LBUTTONUP, 243, 83) : CheckQuad(AUI::ControlGetValue(area), 103, "gerundet")
AUI::ControlSetValue(area, 101) : Mouse(view, #WM_LBUTTONDOWN, 243, 80) : Mouse(view, #WM_MOUSEMOVE, 243, 80) : CheckQuad(AUI::ControlGetValue(area), 101, "gedrückt ohne Bewegung rundet nicht") : Mouse(view, #WM_LBUTTONUP, 243, 80)
CheckQuad(AUI::ControlFocus(a), 1, "Fokus") : AUI::ControlSetValue(area, 0) : Click(243, 120) : CheckQuad(AUI::TestFocus(view), a, "die Leiste nimmt den Fokus nicht") : Pump() : Clicks = 0
AUI::ControlSetValue(area, 0) : ShotAway() : Ink(237, 40, 250, 140, Ground, @box) : CheckText(Edges(@box), ": 240,42,246,74", "Schieber oben")
AUI::ControlSetValue(area, 200) : ShotAway() : Ink(237, 40, 250, 140, Ground, @box) : CheckText(Edges(@box), ": 240,106,246,138", "Schieber unten")
CheckPixel(243, 120, #Mark, "Farbe") : Mouse(view, #WM_MOUSEMOVE, 243, 120) : UpdateWindow_(window) : Capture(window, #Wide, #High) : CheckPixel(243, 120, #Accent, "mit Maus")
AUI::ControlResize(a, 10, 100000, 100, 30) : AUI::ControlSetValue(area, 0) : ShotAway() : Ink(237, 40, 250, 140, Ground, @box) : CheckText(Edges(@box), ": 240,42,246,66", "kürzester Schieber")
AUI::ControlResize(area, 50, 40, 200, 10) : Shot() : AUI::ControlResize(area, 50, 40, 5, 0) : Shot() : Click(52, 40) : AUI::ControlResize(area, 50, 40, 200, 10) : AUI::ControlSetValue(area, 50) : AUI::ControlFocus(a) : AUI::ControlSetValue(area, 50) : Down(#VK_NEXT) : CheckQuad(AUI::ControlGetValue(area), 51, "winziger Bereich blättert auch") : AUI::ControlResize(area, 50, 40, 200, 100) : AUI::ControlResize(a, 10, 270, 100, 30)
Mouse(view, #WM_LBUTTONDOWN, 243, 50) : AUI::ControlShow(area, #False) : Mouse(view, #WM_MOUSEMOVE, 243, 82) : Mouse(view, #WM_LBUTTONUP, 243, 82) : CheckQuad(AUI::ControlGetValue(area), 0, "beim Ziehen versteckt") : AUI::ControlShow(area, #True) : Pump() : Clicks = 0
Mouse(view, #WM_LBUTTONDOWN, 243, 50) : AUI::ControlShow(a, #False) : Mouse(view, #WM_MOUSEMOVE, 243, 82) : CheckQuad(AUI::ControlGetValue(area), 0, "beim Ziehen verschwindet der Inhalt") : Mouse(view, #WM_LBUTTONUP, 243, 82) : AUI::ControlShow(a, #True) : Pump() : Clicks = 0

; --- Tasten und Fokus ---

AUI::ControlSetValue(area, 0) : f = AUI::ButtonCreate(view, 400, 10, 100, 30, "F") : AUI::ControlFocus(f) : Key(#VK_TAB, #True) : CheckQuad(AUI::TestFocus(view), a, "Tab in den Bereich") : CheckQuad(AUI::ControlGetValue(area), 200, "Tab scrollt mit") : CheckEvents(0, 0, 0, "das meldet nichts")
Down(#VK_UP) : CheckQuad(AUI::ControlGetValue(area), 152, "Pfeil hoch") : CheckEvents(1, AUI::#Event_Change, area, "Pfeil hoch") : Down(#VK_DOWN) : CheckQuad(AUI::ControlGetValue(area), 200, "Pfeil runter")
Down(#VK_PRIOR) : CheckQuad(AUI::ControlGetValue(area), 116, "Bild auf") : Down(#VK_HOME) : CheckQuad(AUI::ControlGetValue(area), 0, "Pos1") : Down(#VK_NEXT) : CheckQuad(AUI::ControlGetValue(area), 84, "Bild ab") : Down(#VK_END) : CheckQuad(AUI::ControlGetValue(area), 200, "Ende")
Down(#VK_LEFT) : CheckQuad(AUI::ControlGetValue(area), 200, "Pfeil links nicht") : AUI::ControlSetValue(area, 0) : Send(#WM_KEYDOWN, #VK_SPACE) : CheckQuad(AUI::ControlGetValue(area), 200, "eine benutzte Taste holt das Control zurück") : Send(#WM_KEYUP, #VK_SPACE) : Pump() : Clicks = 0
AUI::ControlSetValue(area, 0) : AUI::ControlFocus(f) : Down(#VK_DOWN) : CheckQuad(AUI::ControlGetValue(area), 0, "Fokus außerhalb: Tasten scrollen nicht")
AUI::ControlFocus(a) : CheckQuad(AUI::ControlGetValue(area), 200, "ControlFocus scrollt mit") : AUI::ControlSetValue(area, 0) : AUI::ControlReveal(a) : CheckQuad(AUI::ControlGetValue(area), 200, "ControlReveal")
AUI::ControlSetValue(area, 190) : Click(100, 130) : CheckQuad(AUI::ControlGetValue(area), 190, "ein Mausklick scrollt nicht") : CheckEvents(1, AUI::#Event_Click, a, "Klick auf ein teilweise sichtbares Control")
Click(100, 145) : CheckEvents(0, 0, 0, "Klick auf den abgeschnittenen Teil") : AUI::ControlFocus(a)
b = AUI::ButtonCreate(area, 10, 0, 100, 150, "B") : AUI::ControlReveal(b) : CheckQuad(AUI::ControlGetValue(area), 0, "höher als der Bereich: oben geht vor") : AUI::ObjectFree(b)
AUI::ControlSetValue(area, 0) : AUI::ControlFocus(a) : AUI::ControlSetValue(area, 0) : Send(#WM_CHAR, '(') : CheckQuad(AUI::ControlGetValue(area), 0, "ein Zeichen ist keine Taste") ; '(' = #VK_DOWN
b = AUI::TestCreate(area, 7, 0, 0, 10, 10, $FF123456, 1) : AUI::TestSet(b, 5, 1) : AUI::TestLogCount(1) : Down(#VK_LEFT) : CheckQuad(AUI::TestLogCount(1), 1, "das Control bekommt die Taste nur einmal") : AUI::ObjectFree(b)
; Tab geht vorwärts am Bereich vorbei zum Inhalt
b = AUI::ViewCreate(WindowID(0), 0, #High, 300, 200) : c = AUI::ButtonCreate(b, 0, 0, 50, 20, "") : d = AUI::ScrollAreaCreate(b, 0, 30, 100, 100) : e = AUI::ScrollAreaCreate(d, 0, 0, 50, 200) : g = AUI::ButtonCreate(d, 0, 200, 50, 50, "")
AUI::ControlFocus(c) : Key(#VK_TAB) : CheckQuad(AUI::TestFocus(b), g, "Tab hält nicht am Bereich, sondern darin") : AUI::ObjectFree(g) : AUI::ControlFocus(c) : Key(#VK_TAB) : CheckQuad(AUI::TestFocus(b), d, "ein leerer Bereich darin zählt nicht")
AUI::ObjectFree(c) : Pump() : Check(Bool(GetWindowLongPtr_(AUI::ViewWindow(b), #GWL_STYLE) & #WS_TABSTOP), "Bereich allein: Tab führt in die View") : AUI::ControlShow(e, #False) : Pump() : Check(Bool(GetWindowLongPtr_(AUI::ViewWindow(b), #GWL_STYLE) & #WS_TABSTOP = 0), "nichts zu scrollen: Tab geht vorbei")
AUI::ControlShow(e, #True) : Pump() : Check(Bool(GetWindowLongPtr_(AUI::ViewWindow(b), #GWL_STYLE) & #WS_TABSTOP), "und wieder hinein") : AUI::ObjectFree(b) : Pump() : Clicks = 0
; Ohne bedienbares Control nimmt der Bereich selbst den Fokus an
AUI::ControlEnable(a, #False) : AUI::ControlFocus(f) : Key(#VK_TAB, #True) : CheckQuad(AUI::TestFocus(view), area, "Tab hält auf dem Bereich") : AUI::ControlSetValue(area, 0) : Down(#VK_END) : CheckQuad(AUI::ControlGetValue(area), 200, "und Tasten scrollen ihn")
ShotAway() : CheckPixel(150, 41, #Ink, "Fokusrahmen") : AUI::ControlFocus(f) : AUI::ControlFocus(area) : CheckQuad(AUI::TestFocus(view), area, "ControlFocus")
AUI::ControlShow(a, #False) : AUI::ControlFocus(f) : Key(#VK_TAB, #True) : CheckQuad(AUI::TestFocus(view), f, "nichts zu scrollen: Tab geht vorbei") : AUI::ControlShow(a, #True) : AUI::ControlEnable(a, #True)
; Verstecken nimmt den Fokus mit
AUI::ControlFocus(a) : AUI::ControlShow(area, #False) : CheckQuad(AUI::TestFocus(view), f, "versteckter Bereich gibt den Fokus ab") : CheckQuad(AUI::ControlFocus(a), 0, "Fokus darin geht nicht") : CheckError(AUI::#ErrorCode_NotFocusable, "Fokus darin geht nicht")
b = AUI::ButtonCreate(area, 0, 0, 100, 30, "B") : Check(Bool(AUI::TestGet(b, 0) & #Covered), "neu im versteckten Bereich") : AUI::ControlSetValue(area, 0) : Shot() : Clicks = 0 : CheckPixel(100, 60, #Ground, "nicht zu sehen") : Click(60, 50) : CheckEvents(0, 0, 0, "nicht anzuklicken")
AUI::ControlShow(area, #True) : Click(60, 50) : CheckEvents(1, AUI::#Event_Click, b, "wieder da") : AUI::ControlFocus(b) : AUI::ObjectFree(area) : CheckQuad(AUI::TestFocus(view), f, "freigegebener Bereich gibt den Fokus ab")
CheckQuad(AUI::TestGet(a, 0), 0, "der Inhalt ist frei")
Pump() : Clicks = 0
; Optionsfelder: Pfeile scrollen mit
area = AUI::ScrollAreaCreate(view, 50, 40, 200, 100) : a = AUI::OptionCreate(area, 0, 0, 100, 30, "A", 0) : b = AUI::OptionCreate(area, 0, 300, 100, 30, "B", a)
AUI::ControlFocus(a) : Down(#VK_DOWN) : Check(Bool(AUI::TestFocus(view) = b And AUI::ControlGetValue(area) = 230), "Pfeil im Optionsfeld scrollt mit") : AUI::ObjectFree(area) : Pump() : Clicks = 0
; Textfeld: Cursor geht mit und verschwindet mit
area = AUI::ScrollAreaCreate(view, 50, 40, 200, 100) : a = AUI::TextFieldCreate(area, 0, 50, 100, 30, "abc") : b = AUI::LabelCreate(area, 0, 300, 10, 100, "", 0) : AUI::ControlFocus(a) : Shot() : y = CaretY()
Check(Bool(y > 90 And y < 110), "Cursor im Feld", ": " + Str(y)) : AUI::ControlSetValue(area, 30) : CheckQuad(CaretY(), y - 30, "Cursor geht mit") : AUI::ControlSetValue(area, 60) : Check(Bool(CaretY() < -1000), "abgeschnitten: kein Cursor")
AUI::ControlSetValue(area, 40) : CheckQuad(CaretY(), y - 40, "Cursor ist wieder da") : AUI::ControlSetValue(area, 300) : Send(#WM_CHAR, 'x') : CheckQuad(AUI::ControlGetValue(area), 50, "Tippen holt das Feld zurück") : CheckQuad(CaretY(), y - 50, "mit Cursor") : AUI::ObjectFree(area) : AUI::ObjectFree(f) : Pump() : Clicks = 0

; --- Maus steht still, der Inhalt bewegt sich ---

area = AUI::ScrollAreaCreate(view, 50, 40, 200, 100) : a = AUI::ButtonCreate(area, 0, 0, 100, 50, "A") : b = AUI::ButtonCreate(area, 0, 50, 100, 200, "B")
Mouse(view, #WM_MOUSEMOVE, 60, 80) : Check(Bool(AUI::TestGet(a, 0) & #Hover), "Maus über A") : AUI::ControlSetValue(area, 50) : Check(Bool(AUI::TestGet(a, 0) & #Hover = 0 And AUI::TestGet(b, 0) & #Hover), "danach über B")
Send(#WM_MOUSELEAVE, 0, 0) : AUI::ControlSetValue(area, 0) : Check(Bool((AUI::TestGet(a, 0) | AUI::TestGet(b, 0)) & #Hover = 0), "Maus nicht im Fenster") : AUI::ObjectFree(area)

area = AUI::ScrollAreaCreate(view, 50, 40, 200, 100) : a = AUI::ButtonCreate(area, 0, 0, 100, 50, "A") : b = AUI::ButtonCreate(area, 0, 50, 100, 50, "B") : c = AUI::LabelCreate(area, 0, 100, 10, 50, "", 0) : AUI::ControlSetValue(area, 50)
Mouse(view, #WM_MOUSEMOVE, 60, 50) : Check(Bool(AUI::TestGet(b, 0) & #Hover), "Maus über B") : AUI::ControlShow(c, #False) : AUI::ControlGetValue(area) : Check(Bool(AUI::TestGet(a, 0) & #Hover And AUI::TestGet(b, 0) & #Hover = 0), "der Inhalt wird kürzer: danach über A")
AUI::ControlShow(area, #False) : Check(Bool(AUI::TestGet(a, 0) & #Hover = 0), "Bereich versteckt: Maus über nichts") : AUI::ControlShow(area, #True)
Mouse(view, #WM_LBUTTONDOWN, 60, 50) : Check(Bool(AUI::TestGet(a, 0) & #Pressed), "gedrückt") : AUI::ControlShow(area, #False) : Check(Bool(AUI::TestGet(a, 0) & #Pressed = 0 And GetCapture_() = 0), "versteckt: nicht mehr gedrückt") : Mouse(view, #WM_LBUTTONUP, 60, 50) : AUI::ControlShow(area, #True) : CheckEvents(0, 0, 0, "und kein Klick")
; Eingaben und Zeichnen gleich nach einer Änderung, ohne dass jemand vorher die Stelle abfragt
AUI::ControlShow(c, #True) : AUI::ControlSetValue(area, 50) : AUI::ControlShow(c, #False) : Click(60, 50) : CheckEvents(1, AUI::#Event_Click, a, "Klick gleich nach der Änderung") : ShotAway() : CheckPixel(243, 50, #Ground, "keine Leiste")
c = AUI::LabelCreate(area, 0, 900, 10, 100, "", 0) : ShotAway() : CheckPixel(243, 50, #Mark, "ein Control weiter unten bringt die Leiste") : AUI::ObjectFree(area)

; --- Layouts im Scrollbereich ---

area = AUI::ScrollAreaCreate(view, 50, 40, 200, 100) : column = AUI::ColumnCreate(area, 10) : a = AUI::ButtonCreate(area, 0, 0, 0, 0, "A") : b = AUI::ButtonCreate(area, 0, 0, 0, 0, "B")
c = AUI::ButtonCreate(view, 0, 0, 0, 0, "C") : CheckQuad(AUI::LayoutAdd(column, c, 10, 0), 0, "Control außerhalb") : CheckError(AUI::#ErrorCode_LayoutConflict, "Control außerhalb")
d = AUI::RowCreate(view, 0) : CheckQuad(AUI::LayoutAdd(d, a, 10, 0), 0, "Control innerhalb") : CheckError(AUI::#ErrorCode_LayoutConflict, "Control innerhalb") : AUI::ObjectFree(c)
AUI::LayoutAdd(column, a, 30, 0) : AUI::LayoutAdd(column, b, 20, 1) : CheckQuad(AUI::LayoutFill(column, 5), 1, "LayoutFill")
CheckPlace(area, 0, a, "55,45,245,75", "füllt die Breite") : CheckText(BoxOf(b), "55,85,245,135", "Rest der Höhe") : CheckQuad(AUI::TestBar(area), 0, "alles passt")
AUI::ControlResize(area, 50, 40, 200, 69) : CheckPlace(area, 0, b, "55,85,231,105", "zu niedrig: Mindestgröße, Platz für die Leiste") : Check(AUI::TestBar(area), "Leiste") : AUI::ControlSetValue(area, 99) : CheckPlace(area, 1, a, "55,44,231,74", "scrollt")
AUI::ControlResize(area, 50, 40, 200, 70) : CheckPlace(area, 0, b, "55,85,245,105", "passt genau")
c = AUI::ButtonCreate(area, 0, 0, 0, 0, "C") : AUI::LayoutAdd(column, c, 200, 0) : CheckPlace(area, 0, c, "55,115,231,315", "neuer Eintrag macht ihn höher") : AUI::ControlSetValue(area, 999) : CheckQuad(AUI::ControlGetValue(area), 210, "bis zum unteren Rand")
AUI::ControlShow(c, #False) : CheckPlace(area, 0, a, "55,45,245,75", "versteckter Eintrag") : AUI::ControlShow(c, #True)
row = AUI::RowCreate(area, 0) : e = AUI::ColumnCreate(area, 5) : AUI::LayoutAdd(row, e, 50, 1) : AUI::LayoutSpace(e, 40, 0) : g = AUI::LabelCreate(area, 0, 0, 0, 0, "", 0) : AUI::LayoutAdd(e, g, 40, 0) : f = AUI::ColumnCreate(area, 0) : AUI::LayoutAdd(row, f, 0, 0) : AUI::LayoutSpace(f, 20, 0) : H(0) = AUI::LabelCreate(area, 0, 0, 0, 0, "", 0) : AUI::LayoutAdd(row, H(0), 10, 0) : AUI::LayoutFill(row, 0) : AUI::ObjectFree(column) : AUI::ObjectFree(a) : AUI::ObjectFree(b) : AUI::ObjectFree(c)
CheckPlace(area, 0, g, "50,85,226,125", "Zeile mit zwei Spalten") : CheckText(BoxOf(H(0)), "226,40,236,125", "sie ist so hoch wie die höchste") : AUI::ControlSetValue(area, 99) : CheckQuad(AUI::ControlGetValue(area), 15, "Höhe der Spalte")
AUI::ViewResize(view, 0, 0, #Wide, #High) : AUI::ControlResize(row, 0, 0, 100, 30) : CheckText(BoxOf(row), "50," + Str(40 - AUI::ControlGetValue(area)) + ",150," + Str(70 - AUI::ControlGetValue(area)), "ControlResize beendet das Füllen")
AUI::LayoutFill(row, 9) : AUI::ControlGetValue(area) : AUI::ControlResize(row, 0, 0, 100, 200) : AUI::ControlSetValue(area, 999) : CheckQuad(AUI::ControlGetValue(area), 130, "danach zählt der Rand nicht mehr")
AUI::ObjectFree(area) : AUI::ObjectFree(d)
; Der Bereich selbst in einem Layout, wie im echten Programm
column = AUI::ColumnCreate(view, 10) : area = AUI::ScrollAreaCreate(view, 0, 0, 0, 0) : AUI::LayoutAdd(column, area, 50, 1) : a = AUI::ColumnCreate(area, 0) : For i = 0 To 19 : H(i) = AUI::ButtonCreate(area, 0, 0, 0, 0, Str(i)) : AUI::LayoutAdd(a, H(i), 30, 0) : Next : AUI::LayoutFill(a, 0) : AUI::LayoutFill(column, 20)
CheckPlace(area, 0, H(19), "20,590,566,620", "Bereich im Layout") : AUI::LayoutSpace(a, 50, 0) : H(20) = AUI::ButtonCreate(area, 0, 0, 0, 0, "") : AUI::LayoutAdd(a, H(20), 30, 0) : AUI::ControlReveal(H(20)) : CheckQuad(AUI::ControlGetValue(area), 320, "ControlReveal gleich nach dem Anlegen") : AUI::ObjectFree(a) : AUI::ObjectFree(H(20)) : a = AUI::ColumnCreate(area, 0) : For i = 0 To 19 : AUI::LayoutAdd(a, H(i), 30, 0) : Next : AUI::LayoutFill(a, 0) : AUI::ControlSetValue(area, 0) : AUI::ViewResize(view, 0, 0, 500, 300) : CheckPlace(area, 0, H(19), "20,590,466,620", "ViewResize") : AUI::ViewResize(view, 0, 0, #Wide, #High)
AUI::ControlFocus(H(19)) : CheckQuad(AUI::ControlGetValue(area), 240, "Fokus auf das letzte")
For i = 120 To 240 Step 24
  Dpi = i : AUI::TestSetDpi(view, i) : Shot() : CheckQuad(AUI::ControlGetValue(area), 240, Str(i) + " DPI: die Stelle bleibt")
  CheckText(BoxOf(H(19)), Str(Scaled(20)) + "," + Str(Scaled(20) - Scaled(240) + Scaled(570)) + "," + Str(Scaled(20) + Scaled(546)) + "," + Str(Scaled(20) - Scaled(240) + Scaled(600)), Str(i) + " DPI: Lage")
Next
AUI::TestSetDpi(view, 96) : AUI::ObjectFree(area) : AUI::ObjectFree(column) : Pump() : Clicks = 0
; Nur der sichtbare Teil wird gezeichnet
area = AUI::ScrollAreaCreate(view, 50, 40, 200, 100) : For i = 0 To 50 : H(i) = AUI::TestCreate(area, i, 0, i * 20, 100, 20, $FF000000 | i, 0) : Next : Shot() : For i = 0 To 50 : AUI::TestGet(H(i), 5) : Next
AUI::TestSet(H(20), 0, $FF123456) : Shot() : CheckQuad(AUI::TestGet(H(20), 5), 0, "was nicht zu sehen ist, wird nicht gezeichnet") : AUI::TestSet(H(1), 0, $FF123456) : Shot() : CheckQuad(AUI::TestGet(H(1), 5) * 100 + AUI::TestGet(H(2), 5), 100, "nur das geänderte")
AUI::ObjectFree(area)

; --- Waagerecht. Der Bereich reicht von 50,40 bis 250,140 ---

area = AUI::ScrollAreaCreate(view, 50, 40, 200, 100) : a = AUI::ButtonCreate(area, 10, 5, 400, 30, "A") : CheckQuad(AUI::TestAcross(area), 0, "ohne Erlaubnis keine Leiste") : CheckQuad(AUI::ControlSetScrollX(area, 50), 1, "ControlSetScrollX") : CheckQuad(AUI::ControlGetScrollX(area), 0, "und nichts zu scrollen") : Down(#VK_RIGHT)
CheckQuad(AUI::ScrollAreaSetHorizontal(area, 5), 1, "ScrollAreaSetHorizontal") : CheckQuad(AUI::ScrollAreaSetHorizontal(area, #True), 1, "zweimal") : b = AUI::TestAcross(area) : Check(b, "jetzt gibt es eine") : CheckText(BoxOf(b), "50,126,250,140", "ihre Lage") : AUI::ControlSetScrollX(area, 50) : CheckText(BoxOf(a), "10,45,410,75", "der Inhalt rückt") : AUI::ControlSetScrollX(area, 999) : CheckQuad(AUI::ControlGetScrollX(area), 210, "begrenzt") : AUI::ControlSetScrollX(area, -9) : CheckQuad(AUI::ControlGetScrollX(area), 0, "auch links")
AUI::ControlResize(a, 10, 5, 190, 81) : CheckQuad(AUI::TestAcross(area), 0, "passt genau") : AUI::ControlResize(a, 10, 20, 190, 81) : CheckText(BoxOf(AUI::TestBar(area)) + " " + BoxOf(AUI::TestAcross(area)), "236,40,250,126 50,126,236,140", "die senkrechte macht auch die waagerechte nötig") : AUI::ControlResize(a, 10, 5, 186, 81) : CheckText(Str(AUI::TestBar(area)) + Str(AUI::TestAcross(area)), "00", "danach wieder keine")
AUI::ControlResize(a, 10, 200, 400, 30) : AUI::ControlReveal(a) : CheckText(Str(AUI::ControlGetScrollX(area)) + "," + Str(AUI::ControlGetValue(area)), "10,144", "ControlReveal in beide Richtungen, links geht vor") : Pump() : Clicks = 0
AUI::ControlFocus(a) : AUI::ControlSetScrollX(area, 0) : Down(#VK_RIGHT) : CheckQuad(AUI::ControlGetScrollX(area), 48, "Pfeil rechts") : CheckEvents(1, AUI::#Event_Change, area, "Pfeil rechts") : Down(#VK_LEFT) : Down(#VK_LEFT) : CheckQuad(AUI::ControlGetScrollX(area), 0, "Pfeil links") : CheckEvents(1, AUI::#Event_Change, area, "ganz links ist Schluss")
AUI::ControlSetValue(area, 0) : Mouse(view, #WM_LBUTTONDOWN, 60, 133) : Mouse(view, #WM_MOUSEMOVE, 9000, 133) : Mouse(view, #WM_LBUTTONUP, 9000, 133) : CheckQuad(AUI::ControlGetScrollX(area), 224, "Leiste gezogen") : CheckQuad(AUI::ControlGetValue(area), 0, "senkrecht bleibt") : Click(55, 133) : CheckQuad(AUI::ControlGetScrollX(area), 38, "Klick auf die Bahn") : Pump() : Clicks = 0
b = AUI::ScrollAreaCreate(view, 300, 40, 50, 50) : AUI::ControlShow(area, #False) : AUI::ScrollAreaSetHorizontal(area, #False) : CheckQuad(AUI::ControlGetScrollX(area), 0, "abgeschaltet: wieder ganz links") : CheckQuad(AUI::TestAcross(area), 0, "ohne Leiste") : AUI::ScrollAreaSetHorizontal(area, #True) : AUI::ControlGetScrollX(area) : Check(Bool(AUI::TestGet(AUI::TestAcross(area), 0) & #Covered), "versteckt eingeschaltet") : ShotAway() : CheckPixel(100, 133, #Ground, "nichts zu sehen") : AUI::ControlShow(area, #True) : Check(Bool(AUI::TestGet(AUI::TestAcross(area), 0) & #Covered = 0), "danach zu sehen")
CheckQuad(AUI::ScrollAreaSetHorizontal(a, 1), 0, "Button") : CheckError(AUI::#ErrorCode_WrongType, "Button") : CheckQuad(AUI::ScrollAreaSetHorizontal(4711, 1), 0, "falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "falsches Handle") : CheckQuad(AUI::ControlSetScrollX(a, 1) + AUI::ControlGetScrollX(a), 0, "Button scrollt nicht") : CheckError(AUI::#ErrorCode_WrongType, "Button scrollt nicht") : CheckQuad(AUI::ControlSetScrollX(4711, 1) + AUI::ControlGetScrollX(4711), 0, "falsches Handle") : CheckError(AUI::#ErrorCode_InvalidHandle, "ControlGetScrollX")
a = AUI::GroupCreate(view, 300, 100, 50, 50, "G") : CheckQuad(AUI::ScrollAreaSetHorizontal(a, 1), 0, "ein Rahmen scrollt nicht") : CheckError(AUI::#ErrorCode_WrongType, "ein Rahmen scrollt nicht") : AUI::ObjectFree(a) : AUI::ObjectFree(b) : AUI::ObjectFree(area)
; Layouts werden nie schmaler als ihre Einträge
area = AUI::ScrollAreaCreate(view, 50, 40, 200, 100) : AUI::ScrollAreaSetHorizontal(area, #True) : row = AUI::RowCreate(area, 10) : a = AUI::ButtonCreate(area, 0, 0, 0, 0, "A") : b = AUI::ButtonCreate(area, 0, 0, 0, 0, "B") : AUI::LayoutAdd(row, a, 80, 0) : AUI::LayoutAdd(row, b, 90, 1) : AUI::LayoutFill(row, 5) : AUI::ControlGetValue(area) : CheckText(BoxOf(a) + " " + BoxOf(b), "55,45,135,135 145,45,245,135", "breit genug: füllt aus") : CheckQuad(AUI::TestAcross(area), 0, "ohne Leiste")
AUI::ControlResize(area, 50, 40, 150, 100) : AUI::ControlGetValue(area) : CheckText(BoxOf(a) + " " + BoxOf(b), "55,45,135,121 145,45,235,121", "zu schmal: Mindestbreite") : AUI::ControlSetScrollX(area, 999) : CheckQuad(AUI::ControlGetScrollX(area), 40, "bis zum rechten Rand") : AUI::ScrollAreaSetHorizontal(area, #False) : AUI::ControlGetValue(area) : CheckText(BoxOf(a), "55,45,135,135", "abgeschaltet wie bisher") : AUI::ObjectFree(area) : AUI::ObjectFree(row)
; Die Seite eines Reiters und das Ende der Leiste während des Ziehens
a = AUI::TabsCreate(view, 50, 40, 200, 150) : area = AUI::TabsAdd(a, "Eins") : AUI::LabelCreate(area, 0, 0, 500, 10, "", 0) : CheckQuad(AUI::ScrollAreaSetHorizontal(area, #True), 1, "Seite eines Reiters") : Check(AUI::TestAcross(area), "sie bekommt eine Leiste") : Shot() : Mouse(view, #WM_LBUTTONDOWN, 60, 183) : Mouse(view, #WM_MOUSEMOVE, 80, 183) : Check(AUI::ControlGetScrollX(area), "gezogen") : AUI::ScrollAreaSetHorizontal(area, #False) : Mouse(view, #WM_MOUSEMOVE, 90, 183) : Mouse(view, #WM_LBUTTONUP, 90, 183) : CheckQuad(AUI::ControlGetScrollX(area), 0, "beim Ziehen abgeschaltet") : AUI::ObjectFree(a) : Pump() : Clicks = 0

; --- Zufällige Änderungen gegen das Modell ---

RandomSeed(#SEED) : ok = #True : steps = 0
For j = 1 To #ROUNDS
  Dpi = 96 : AUI::TestSetDpi(view, 96) : Zoom = 100 : AUI::ViewSetZoom(view, 100) : Count = 0
  For i = 1 To 90
    steps + 1 : k = Random(14) : If Count < 10 : k = 0 : EndIf : detail$ = "" : n = 0
    Select k
      Case 0 To 2
        Count + 1 : N(Count)\up = 0 : If Random(5) : N(Count)\up = Pick(1) : If N(Count)\up = Count : N(Count)\up = 0 : EndIf : EndIf
        n = Count : a = N(N(n)\up)\handle : If N(n)\up = 0 : a = view : EndIf
        N(n)\area = Bool(Random(2) = 0) : N(n)\x = Random(150) - 20 : N(n)\y = Random(300) - 20 : N(n)\w = Random(300) : N(n)\h = Random(200) : N(n)\shown = 1 : N(n)\value = 0 : N(n)\most = 0 : N(n)\wide = 0 : N(n)\sx = 0 : N(n)\sxmost = 0
        If N(n)\area : N(n)\w + 100 : N(n)\h + 60 : N(n)\handle = AUI::ScrollAreaCreate(a, N(n)\x, N(n)\y, N(n)\w, N(n)\h) : N(n)\wide = Random(1) : AUI::ScrollAreaSetHorizontal(N(n)\handle, N(n)\wide) : Else : N(n)\color = Random($FFFFFF) : N(n)\handle = AUI::TestCreate(a, n, N(n)\x, N(n)\y, N(n)\w, N(n)\h, $FF000000 | N(n)\color, Random(1)) : EndIf
      Case 3 : If Random(2) = 0 : n = Pick() : AUI::ObjectFree(N(n)\handle) : ModelDelete(n) : EndIf
      Case 4, 5 : n = Pick() : N(n)\x = Random(150) - 20 : N(n)\y = Random(500) - 20 : N(n)\w = Random(300) + 14 : N(n)\h = Random(200) + 14 : AUI::TestResize(N(n)\handle, N(n)\x, N(n)\y, N(n)\w, N(n)\h)
      Case 6 : n = Pick() : N(n)\shown = 1 - N(n)\shown : AUI::TestSet(N(n)\handle, 3, N(n)\shown)
      Case 7, 8 : n = Pick(1) : If n : Model() : N(n)\value = Random(N(n)\most) : AUI::ControlSetValue(N(n)\handle, N(n)\value) : N(n)\sx = Random(N(n)\sxmost) : AUI::ControlSetScrollX(N(n)\handle, N(n)\sx) : EndIf
      Case 9 : n = Pick(1) : If n : Model() : ModelReveal(n) : AUI::ControlReveal(N(n)\handle) : EndIf
      Case 10
        If Random(1) : Dpi = 96 + Random(4) * 24 : AUI::TestSetDpi(view, Dpi) : Else : Zoom = Random(400, 25) : AUI::ViewSetZoom(view, Zoom) : EndIf
      Case 11 : n = Pick(1) : If n : N(n)\wide = 1 - N(n)\wide : If N(n)\wide = 0 : N(n)\sx = 0 : EndIf : AUI::ScrollAreaSetHorizontal(N(n)\handle, N(n)\wide) : EndIf
      Default ; Mausrad, manchmal mit Umschalt: Geht es dann nirgends zur Seite, scrollt es wie ohne
        Model() : x = Random(#Wide - 1) : y = Random(#High - 1) : a = Random(6) - 3 : n = ModelHit(x, y, 1) : c = n : keys = Bool(Random(2) = 0) * #MK_SHIFT : turned = 0
        While keys And c And a And turned = 0
          b = Most(0, Least(N(c)\sxmost, N(c)\sx - a * notch)) : If b <> N(c)\sx : N(c)\sx = b : turned = 1 : EndIf
          c = N(c)\up
        Wend
        While n And a And turned = 0
          If N(n)\area
            b = Most(0, Least(N(n)\most, N(n)\value - a * notch))
            If b <> N(n)\value : N(n)\value = b : Break : EndIf
          EndIf
          n = N(n)\up
        Wend
        Wheel(a * 120, x, y, keys)
    EndSelect
    detail$ = ModelCompare()
    If detail$ = ""
      For c = 1 To 5
        x = Random(#Wide - 1) : y = Random(#High - 1) : n = ModelHit(x, y, 0) : Mouse(view, #WM_MOUSEMOVE, x, y) : b = 0
        For a = 1 To Count : If N(a)\handle And AUI::TestGet(N(a)\handle, 0) & #Hover : b = a : EndIf : Next
        If b <> Most(n, 0) : detail$ = "Maus bei " + Str(x) + "," + Str(y) + " über " + Str(b) + " statt " + Str(n) : EndIf
      Next
    EndIf
    a = AUI::TestFocus(view) : If a And (AUI::TestGet(a, 0) & (#Covered | #Visible | #Enabled)) <> #Visible | #Enabled : detail$ + ", Fokus auf etwas Unsichtbarem" : EndIf
    If detail$ : detail$ = ": Runde " + Str(j) + ", Schritt " + Str(i) + ", Art " + Str(k) + ", " + detail$ : ok = #False : Break 2 : EndIf
  Next
  For i = 1 To Count : If N(i)\handle And N(i)\up = 0 : AUI::ObjectFree(N(i)\handle) : ModelDelete(i) : EndIf : Next
Next
Check(ok, Str(#ROUNDS * 90) + " zufällige Änderungen gleich Modell", detail$)
If ok = #False : For i = 1 To Count : If N(i)\handle And N(i)\up = 0 : AUI::ObjectFree(N(i)\handle) : EndIf : Next : EndIf
AUI::TestSetDpi(view, 96) : Zoom = 100 : AUI::ViewSetZoom(view, 100) : Pump() : Clicks = 0

; --- Speichermangel und Lebensdauer ---

AUI::ObjectFree(AUI::ButtonCreate(view, 0, 0, 50, 50, "x")) ; die Schrift entsteht beim ersten Text und bleibt
For d = 0 To 1
  i = 0 : ok = #True : detail$ = ""
  Repeat
    i + 1 : before = AUI::TestCounter(0) : If d : AUI::TestFailCom(i) : Else : AUI::TestFailAlloc(i) : EndIf
    area = AUI::ScrollAreaCreate(view, 0, 0, 100, 100) : error = AUI::LastError() : If area : If AUI::ScrollAreaSetHorizontal(area, #True) = 0 And AUI::LastError() <> 6 + d : ok = #False : EndIf : b = AUI::ButtonCreate(area, 0, 200, 50, 50, "x") : EndIf : AUI::TestFailCom(0) : AUI::TestFailAlloc(0) : If area And b And AUI::TestBar(area) = 0 : ok = #False : EndIf
    If area And b = 0 : AUI::ObjectFree(AUI::ButtonCreate(area, 0, 200, 50, 50, "x")) : c = AUI::LabelCreate(area, 0, 200, 9, 9, "", 0) : If AUI::TestBar(area) = 0 : ok = #False : detail$ + " ohne Leiste" : EndIf : EndIf
    If area = 0 And (error <> 6 + d Or AUI::TestCounter(0) <> before) : ok = #False : detail$ + " Fehler " + Str(error) : EndIf
    If area : AUI::ObjectFree(area) : EndIf : If AUI::TestCounter(0) <> before : ok = #False : detail$ + " Zähler " + Str(i) + ":" + Str(AUI::TestCounter(0) - before) : EndIf
  Until (area And b) Or i > 30
  Check(Bool(ok And area And b And i > 1), StringField("Speichermangel,COM-Fehler", d + 1, ",") + " beim Anlegen", " (" + Str(i) + ")" + detail$)
Next
Shot() : before = AUI::TestCounter(0)
For i = 1 To 300 : area = AUI::ScrollAreaCreate(view, 0, 0, 100, 100) : inner = AUI::ScrollAreaCreate(area, 0, 0, 100, 200) : AUI::ButtonCreate(inner, 0, 300, 50, 50, "x") : AUI::ControlSetValue(area, 50) : AUI::ObjectFree(area) : Next
CheckQuad(AUI::TestCounter(0), before, "300 angelegt und freigegeben")
; View und Shutdown räumen in jeder Reihenfolge auf
For j = 0 To 1
  second = AUI::ViewCreate(WindowID(0), 0, #High, 200, 200) : area = AUI::ScrollAreaCreate(second, 0, 0, 100, 100) : inner = AUI::ScrollAreaCreate(area, 0, 50, 100, 80) : a = AUI::ButtonCreate(inner, 0, 300, 50, 50, "x") : column = AUI::ColumnCreate(area, 5) : AUI::LayoutFill(column, 5) : AUI::ControlFocus(a) : Pump()
  If j = 0 : before = AUI::TestCounter(0) : AUI::ObjectFree(second) : CheckQuad(AUI::ControlGetValue(area), 0, "View mit Scrollbereich freigegeben") : EndIf
Next
CheckQuad(AUI::Shutdown(), 0, "Shutdown: kein Leck")
; Shutdown räumt nach Platznummern auf, hier kommt dadurch die Leiste vor ihrem Bereich dran
AUI::Init() : view = AUI::ViewCreate(WindowID(0), 0, 0, 100, 100) : a = AUI::LabelCreate(view, 0, 0, 1, 1, "", 0) : b = AUI::LabelCreate(view, 0, 0, 1, 1, "", 0) : second = AUI::ViewCreate(WindowID(0), 0, 100, 100, 100)
AUI::ObjectFree(a) : AUI::ObjectFree(b) : area = AUI::ScrollAreaCreate(second, 0, 0, 50, 50) : AUI::LabelCreate(area, 0, 100, 10, 10, "", 0) : Check(Bool((AUI::TestBar(area) & $FFFFF) < area & $FFFFF And area & $FFFFF < second & $FFFFF), "Leiste auf dem kleineren Platz")
CheckQuad(AUI::Shutdown(), 0, "Shutdown: Leiste zuerst")

CheckAllFunctions("Font,Animation,Drop,Drag,Custom,Paint,Path,Outline,Tabs,Group,NumberField,Knob,List,Table,Combo,Menu,Board,Image,Picture,ErrorSet,Test,Layout,Version,Event,View,Checkbox,Switch,Slider,Progress,Control,TextField,Theme,Editor")
TestEnd()
