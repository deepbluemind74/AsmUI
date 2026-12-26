; Chart.pbi - gemeinsame Hilfen der Tests für Diagramme: Lage der Fläche aus dem Bild, Farben, Texte
;
; Vorher Test.pbi, das Modul AUIChart, Window.pbi und Control.pbi einbinden.

#First = $257DE0 : #Second = $F47230 ; die ersten beiden Farben im hellen Design

Global PlotLeft.d, PlotRight.d, PlotTop.d, PlotBottom.d, Grid, AxisFrom.d, AxisTill.d, chart

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

; Erwarteter Text: Punkt und Komma stehen für die Trennzeichen von Windows, | für ein geschütztes Leerzeichen
Procedure.s Local(text$)
  Protected point$ = Space(8), group$ = Space(8)
  GetLocaleInfo_(#LOCALE_USER_DEFAULT, #LOCALE_SDECIMAL, @point$, 8) : GetLocaleInfo_(#LOCALE_USER_DEFAULT, #LOCALE_STHOUSAND, @group$, 8)
  point$ = PeekS(@point$) : group$ = PeekS(@group$) : text$ = ReplaceString(ReplaceString(text$, ",", Chr(1)), ".", group$)
  ProcedureReturn ReplaceString(ReplaceString(text$, Chr(1), point$), "|", Chr(160))
EndProcedure

Procedure Colored(x, y, color)
  If x < 0 Or y < 0 Or x >= #Wide Or y >= #High : ProcedureReturn #False : EndIf
  ProcedureReturn Bool(Pixel(x, y) = color)
EndProcedure

; Erste und letzte Zeile einer Farbe in einer Spalte der Fläche. Ausgabe: Zahl der Pixel
Procedure Column(x, color, *first.Integer, *last.Integer)
  Protected y, count
  *first\i = -1 : *last\i = -1
  For y = PlotTop - 3 To PlotBottom + 3
    If Colored(x, y, color) : count + 1 : If *first\i < 0 : *first\i = y : EndIf : *last\i = y : EndIf
  Next
  ProcedureReturn count
EndProcedure

; Zahl der Pixel einer Farbe in einem Rechteck
Procedure Amount(left, top, right, bottom, color)
  Protected x, y, count
  For y = top To bottom : For x = left To right : count + Colored(x, y, color) : Next : Next
  ProcedureReturn count
EndProcedure

; Liest die Fläche aus dem Bild eines Diagramms ohne Werte, das allein in der View liegt
Procedure Measure()
  Protected x, y, right = 0
  Shot() : Grid = 0
  ; Rechts endet der Strich, der am weitesten reicht
  For y = 0 To #High - 1
    For x = #Wide - 1 To #Wide / 2 Step -1
      If Pixel(x, y) <> Ground : If x + 1 > right : right = x + 1 : EndIf : Break : EndIf
    Next
  Next
  For y = 0 To #High - 1
    If Pixel(right - 3, y) <> Ground
      If Grid = 0 : PlotTop = y : EndIf
      Grid + 1 : PlotBottom = y
    EndIf
  Next
  x = right - 3 : While x > 0 And Pixel(x - 1, PlotTop) <> Ground : x - 1 : Wend
  PlotLeft = x : PlotRight = right
EndProcedure

Procedure Fresh(type, from.d, till.d, series = 1, dpi = 96)
  Protected i
  If view : AUI::ObjectFree(view) : EndIf
  view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, dpi)
  SetWindowPos_(window, 0, 0, 0, #Wide, #High, #SWP_NOZORDER | #SWP_NOACTIVATE)
  chart = AUIChart::Create(view, 0, 0, #Wide * 96 / dpi, #High * 96 / dpi, "", type)
  For i = 1 To series : AUIChart::SeriesAdd(chart, "R" + Str(i)) : Next
  AUIChart::RangeSet(chart, from, till) : AxisFrom = from : AxisTill = till
  Send(#WM_MOUSELEAVE, 0, 0) : Measure() : Clicks = 0
EndProcedure

; Soll: Stelle eines Werts und Mitte einer Stelle
Procedure.d PlaceY(value.d) : ProcedureReturn PlotBottom - (value - AxisFrom) / (AxisTill - AxisFrom) * (PlotBottom - PlotTop) : EndProcedure
Procedure.d PlaceX(index, count) : ProcedureReturn PlotLeft + (index + 0.5) * (PlotRight - PlotLeft) / count : EndProcedure

; Mausrad über dem Diagramm. delta wie von Windows. Umschalt gilt über den Tastaturzustand
Procedure Spin(x, y, delta, shift = #False)
  Protected point.POINT, Dim state.a(255), flags
  If GetCapture_() <> window : Mouse(view, #WM_MOUSEMOVE, x, y) : EndIf ; dort steht die Maus, sagt Windows vorher
  point\x = x : point\y = y : ClientToScreen_(window, @point)
  If shift : GetKeyboardState_(@state(0)) : state(#VK_SHIFT) = $80 : SetKeyboardState_(@state(0)) : flags = #MK_SHIFT : EndIf
  SendMessage_(window, #WM_MOUSEWHEEL, (delta & $FFFF) << 16 | flags, (point\x & $FFFF) | (point\y & $FFFF) << 16)
  If shift : state(#VK_SHIFT) = 0 : SetKeyboardState_(@state(0)) : EndIf
EndProcedure

Procedure Typed(char$) : SendMessage_(window, #WM_CHAR, Asc(char$), 1) : Pump() : EndProcedure

Procedure.d Noise(limit.d) : ProcedureReturn (Random(2000000) - 1000000) / 1000000 * limit : EndProcedure
