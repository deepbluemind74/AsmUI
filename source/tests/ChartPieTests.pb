; ChartPieTests.pb - prüft den vergrößerten Kreis: Mausrad, Ziehen, Tasten, Ereignisse und Fehler
;
; Der Test rechnet selbst mit, wo der Kreis liegen muss: Was unter der Maus liegt, bleibt dort, und der Kreis bedeckt immer
; mindestens sein ursprüngliches Feld. Danach vergleicht er jedes Pixel und jeden Klick mit dem Stück, das dort hingehört.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Chart.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "Chart.pbi"

Global CenterX.d, CenterY.d, Radius.d, Scale.d, ShiftX.d, ShiftY.d, Edge, Slices, Blur.d, Dim Sum.d(1000), *Before = AllocateMemory(#Wide * #High * 4)

Procedure Shade(index) : ProcedureReturn (((index * 37) % 200) + 20) << 16 | (255 - index * 3) << 8 | ((index * 11) % 256) : EndProcedure

; Kreis ohne Titel aus count Stücken, jedes mit eigener Farbe. Lage und Größe misst der Test am Bild
Procedure Begin(count, wide = #Wide, dpi = 96)
  Protected i, x, y, left = #Wide, right, top = #High, bottom, color, total.d, value.d, legend.d, across, down, Dim value.d(count - 1)
  across = wide * 96 / dpi : down = #High * 96 / dpi : If view : AUI::ObjectFree(view) : EndIf
  view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, dpi) : SetWindowPos_(window, 0, 0, 0, #Wide, #High, #SWP_NOZORDER | #SWP_NOACTIVATE)
  chart = AUIChart::Create(view, 0, 0, wide * 96 / dpi, #High * 96 / dpi, "", AUIChart::#Type_Pie) : AUIChart::SeriesAdd(chart, "") : Slices = count : Scale = 1 : ShiftX = 0 : ShiftY = 0
  For i = 0 To count - 1 : value(i) = 5 + Random(20) : total + value(i) : AUIChart::ValueAdd(chart, 0, value(i)) : color = Shade(i) : AUIChart::SeriesSetColor(chart, i, RGB(color >> 16, color >> 8 & 255, color & 255)) : Next
  Sum(0) = 0 : For i = 0 To count - 1 : Sum(i + 1) = Sum(i) + value(i) / total : Next
  Send(#WM_MOUSELEAVE, 0, 0) : Shot() : CopyMemory(*Image, *Before, #Wide * #High * 4)
  Edge = wide : Blur = 2 + dpi / 96.0
  If wide = #Wide ; daneben steht die Legende
    legend = across - down + 24 - 32 : If legend < across * 0.45 : legend = across * 0.45 : EndIf : If legend > 220 : legend = 220 : EndIf
    Edge = (across - legend - 12) * dpi / 96
  EndIf
  For y = 0 To #High - 1 : For x = 0 To Edge - 1
    If Pixel(x, y) <> Ground : If x < left : left = x : EndIf : If x > right : right = x : EndIf : If y < top : top = y : EndIf : If y > bottom : bottom = y : EndIf : EndIf
  Next : Next
  ; Fünfzigfach vergrößert wäre ein halbes Pixel Messfehler zu viel, deshalb gilt die gerechnete Lage. Sie muss zum Bild passen
  CenterX = (across - legend) / 2 : CenterY = down / 2 + 4 : Radius = CenterX - 8 : If Radius > down / 2 - 12 : Radius = down / 2 - 12 : EndIf
  CenterX * dpi / 96 : CenterY * dpi / 96 : Radius = (Radius - 4) * dpi / 96
  Check(Bool(Abs((left + right + 1) / 2.0 - CenterX) < 1 And Abs((top + bottom + 1) / 2.0 - CenterY) < 1 And Abs((right - left + bottom - top + 2) / 4.0 - Radius) < 1.7), "Lage des Kreises", ": " + Str(left) + " bis " + Str(right) + ", " + Str(top) + " bis " + Str(bottom) + ", gerechnet " + StrD(CenterX, 1) + ", " + StrD(CenterY, 1) + ", " + StrD(Radius, 1))
  AUIChart::ZoomEnable(chart, #True) : Clicks = 0
EndProcedure

Procedure Limit()
  If Scale > 50 : Scale = 50 : ElseIf Scale < 1 : Scale = 1 : EndIf
  If ShiftX > Scale - 1 : ShiftX = Scale - 1 : ElseIf ShiftX < 1 - Scale : ShiftX = 1 - Scale : EndIf
  If ShiftY > Scale - 1 : ShiftY = Scale - 1 : ElseIf ShiftY < 1 - Scale : ShiftY = 1 - Scale : EndIf
EndProcedure

; Mausrad im Modell und im Diagramm
Procedure Notch(x, y, delta)
  Protected factor.d = Pow(1.25, delta / 120.0), px.d = (x - CenterX) / Radius, py.d = (y - CenterY) / Radius
  If Scale * factor > 50 : factor = 50 / Scale : ElseIf Scale * factor < 1 : factor = 1 / Scale : EndIf
  Scale * factor : ShiftX = px - (px - ShiftX) * factor : ShiftY = py - (py - ShiftY) * factor : Limit() : Spin(x, y, delta)
EndProcedure

; Welches Stück gehört hierhin? -1 = keins, -2 = zu nah an einer Grenze
Procedure Expected(x.d, y.d, near.d)
  Protected angle.d, far.d, i, apart.d
  x + 0.5 - CenterX - ShiftX * Radius : y + 0.5 - CenterY - ShiftY * Radius : far = Sqr(x * x + y * y)
  If Abs(far - Radius * Scale) < near : ProcedureReturn -2 : EndIf
  If far > Radius * Scale : ProcedureReturn -1 : EndIf
  angle = ATan2(-y, x) / (2 * #PI) : If angle < 0 : angle + 1 : EndIf
  For i = 0 To Slices
    apart = Abs(angle - Sum(i)) : If apart > 0.5 : apart = 1 - apart : EndIf
    If apart < 0.25 : apart = Sin(apart * 2 * #PI) * far : Else : apart = far : EndIf
    If apart < near : ProcedureReturn -2 : EndIf
  Next
  For i = 0 To Slices - 1 : If angle < Sum(i + 1) : ProcedureReturn i : EndIf : Next
  ProcedureReturn Slices - 1
EndProcedure

; Stimmt das ganze Feld? Der kleine Kreis unten links und der Fokusrahmen zählen nicht mit
Procedure CheckField(name$, near.d = 0)
  Protected x, y, i, bad, seen, text$
  Send(#WM_MOUSELEAVE, 0, 0) : SetFocus_(WindowID(0)) : Shot() : near + Blur
  For y = 5 To #High - 6 Step 2 : For x = 5 To Edge - 6 Step 2
    If x < 15 + 45 * (Blur - 2) And y > #High - 15 - 45 * (Blur - 2) : Continue : EndIf
    i = Expected(x, y, near) : If i = -2 : Continue : EndIf
    seen + 1
    If (i = -1 And Pixel(x, y) <> Ground) Or (i >= 0 And Pixel(x, y) <> Shade(i)) : bad + 1 : If bad < 4 : text$ + " " + Str(x) + "," + Str(y) + ":" + Hex(Pixel(x, y)) + "/" + Str(i) : EndIf : EndIf
  Next : Next
  Check(Bool(bad = 0 And seen > 5000), name$, ": " + Str(bad) + " von " + Str(seen) + " falsch" + text$)
EndProcedure

; Gleich wie am Anfang ab dieser Spalte?
Procedure Same(from)
  Protected x, y
  For y = 0 To #High - 1 : For x = from To #Wide - 1 : If Pixel(x, y) <> PeekL(*Before + (y * #Wide + x) * 4) & $FFFFFF : ProcedureReturn #False : EndIf : Next : Next
  ProcedureReturn #True
EndProcedure

Define i, k, n, x, y, ok, text$, wide, dpi, value.d, other, area, seen, last
RandomSeed(23)
AUI::Init() : OpenTestWindow(0, #W, #H)
Ground = AUI::ThemeBackground() : Ground = Red(Ground) << 16 | Green(Ground) << 8 | Blue(Ground)

; --- Mausrad ---

For n = 0 To 5
  wide = Val(StringField("600,600,400,250,600,240", n + 1, ",")) : dpi = Val(StringField("96,96,96,96,144,120", n + 1, ",")) : If n = 2 : wide = 600 : EndIf
  Begin(5 + n * 3, wide, dpi) : text$ = ", Lauf " + Str(n) : CheckField("der ganze Kreis" + text$) : ok = #True
  For i = 1 To 5
    Pump() : Clicks = 0 : Notch(Random(Edge - 10, 10), Random(#High - 10, 10), Random(5, 1) * 120) : CheckEvents(1, AUI::#Event_Zoom, chart, "Mausrad meldet Zoomen" + text$) : CheckField("vergrößert, Schritt " + Str(i) + text$)
    If wide = #Wide And Same(Edge) = #False : ok = #False : EndIf
    Notch(Random(Edge - 10, 10), Random(#High - 10, 10), -Random(3, 1) * 120)
  Next
  CheckField("wieder etwas kleiner" + text$) : Check(ok, "die Legende bleibt unberührt" + text$)
  Notch(200, 200, 30) : Notch(200, 200, 45) : CheckField("kleine Schritte eines Touchpads" + text$)
  Notch(100, 100, 120 * 30) : Check(Bool(Scale = 50), "höchstens fünfzigfach" + text$) : CheckField("so groß es geht" + text$, 1) : Pump() : Clicks = 0 : Spin(100, 100, 120) : CheckEvents(0, 0, 0, "mehr geht nicht und meldet nichts" + text$)
  For i = 1 To 20 : Notch(Random(Edge - 10, 10), 200, -120) : Next : CheckField("auf dem Rückweg" + text$) : Spin(200, 200, -120 * 40) : Send(#WM_MOUSELEAVE, 0, 0) : Shot() : Check(Same(0), "am Ende ist er genau wie am Anfang" + text$) : Clicks = 0 : Spin(200, 200, -120) : CheckEvents(0, 0, 0, "kleiner als ganz geht nicht" + text$)
Next

; --- Klicken und Ziehen ---

Begin(9) : Notch(260, 120, 600) : ok = #True : seen = 0 : text$ = ""
For i = 1 To 300 : x = Random(Edge + 20) : y = Random(#High - 1) : k = Expected(x, y, 1) : If k = -2 Or (x >= Edge - 2 And x < Edge + 2) : Continue : EndIf
  AUI::ControlSetValue(chart, 8) : If k = 8 : AUI::ControlSetValue(chart, 0) : EndIf : last = AUI::ControlGetValue(chart) : If k < 0 Or x >= Edge : k = last : Else : seen + 1 : EndIf
  Click(x, y) : If AUI::ControlGetValue(chart) <> k : ok = #False : text$ + " " + Str(x) + "," + Str(y) : EndIf : Next : Check(Bool(ok And seen > 150), "ein Klick trifft das Stück, das dort zu sehen ist", ": " + Str(seen) + text$)
CheckField("Klicken verschiebt nichts") : Clicks = 0
Mouse(view, #WM_LBUTTONDOWN, 150, 150) : k = AUI::ControlGetValue(chart) : CheckQuad(k, Expected(150, 150, 0), "angefasst") : Pump() : Clicks = 0
For i = 1 To 6 : x = 150 + Random(120) - 60 : y = 150 + Random(120) - 60 : Mouse(view, #WM_MOUSEMOVE, x, y) : Next : ShiftX + (x - 150) / Radius : ShiftY + (y - 150) / Radius : Limit() : CheckEvents(6, AUI::#Event_Zoom, chart, "Ziehen meldet Zoomen") : CheckQuad(AUI::ControlGetValue(chart), k, "gewählt bleibt das angefasste") : Spin(x, y, 120) : CheckEvents(0, 0, 0, "das Mausrad steht dabei still") : Mouse(view, #WM_LBUTTONUP, x, y) : Mouse(view, #WM_MOUSEMOVE, 20, 20) : CheckEvents(0, 0, 0, "losgelassen bleibt er stehen") : CheckField("der Kreis ging mit")
Mouse(view, #WM_LBUTTONDOWN, 180, 180) : For i = 1 To 2 : Mouse(view, #WM_MOUSEMOVE, 9000, -9000) : Next : ShiftX + 999 : ShiftY - 999 : Limit() : Mouse(view, #WM_LBUTTONUP, 180, 180) : CheckField("weiter als bis zum Rand geht es nicht") : Pump() : Clicks = 0
Spin(200, 200, -120, #True) : ShiftX - 0.2 : Limit() : CheckField("Umschalt und Mausrad verschieben zur Seite") : CheckEvents(1, AUI::#Event_Zoom, chart, "auch das meldet Zoomen") : Mouse(view, #WM_LBUTTONDOWN, 180, 180) : SendMessage_(window, #WM_CAPTURECHANGED, 0, 0) : Pump() : Mouse(view, #WM_MOUSEMOVE, 20, 20) : CheckField("abgebrochen bleibt er stehen")
Spin(200, 200, -120 * 40) : Scale = 1 : ShiftX = 0 : ShiftY = 0 : Pump() : Clicks = 0 : Spin(200, 200, 120, #True) : CheckEvents(0, 0, 0, "ganz zu sehen lässt er sich nicht verschieben") : Mouse(view, #WM_LBUTTONDOWN, 150, 150) : Mouse(view, #WM_MOUSEMOVE, 250, 250) : CheckQuad(AUI::ControlGetValue(chart), Expected(250, 250, 0), "Ziehen wählt dann wie bisher") : Mouse(view, #WM_LBUTTONUP, 250, 250) : CheckField("und verschiebt nichts")

; --- Tasten: Jedes Stück kommt ins Bild ---

For n = 0 To 2
  Begin(Val(StringField("60,7,1", n + 1, ","))) : SetFocus_(window) : AUI::ControlFocus(chart) : Key(#VK_HOME) : Shot() : CopyMemory(*Image, *Before, #Wide * #High * 4) : AUI::ControlSetValue(chart, 0) : Pump() : Clicks = 0 : Typed("+") : CheckEvents(1, AUI::#Event_Zoom, chart, "Plus meldet Zoomen") : For i = 1 To 20 : Typed("=") : Next : Pump() : Clicks = 0 : Typed("+") : CheckEvents(0, 0, 0, "am Ende nicht mehr") : ok = #True : text$ = ""
  For k = 0 To 1 : For i = 1 - k To Slices - 1
    If k : Key(#VK_LEFT) : last = Slices - 2 - i : If last < 0 : last = 0 : EndIf : Else : Key(#VK_RIGHT) : last = i : EndIf
    If i % 5 And i < Slices - 1 : Continue : EndIf
    Shot() : seen = 0 : other = 0 : For y = 4 To #High - 5 : For x = 4 To Edge - 5 : seen + Bool(Pixel(x, y) = Shade(last)) : Next : Next : other = 0 : For x = 0 To #Wide * #High - 1 : other + Bool(PeekL(*Image + x * 4) & $FFFFFF = #White) : Next
    If AUI::ControlGetValue(chart) <> last Or seen < 1000 Or other < 300 : ok = #False : text$ + " " + Str(last) + ":" + Str(seen) + "/" + Str(other) : EndIf
  Next : Next : Check(ok, "mit Tasten kommt jedes Stück samt Kasten ins Bild, von " + Str(Slices), text$)
  If n < 2 : Typed("-") : Typed("-") : Pump() : Clicks = 0 : Key(#VK_END) : CheckEvents(2, AUI::#Event_Zoom, chart, "gewählt und nachgerückt") : Key(#VK_LEFT) : Key(#VK_RIGHT) : Pump() : EndIf
  AUI::ControlSetValue(chart, 0) : Clicks = 0 : Typed("0") : CheckEvents(1, AUI::#Event_Zoom, chart, "0 meldet Zoomen") : Shot() : Check(Same(0), "0 zeigt wieder den ganzen") : Typed("0") : Typed("-") : Typed("x") : CheckEvents(0, 0, 0, "danach ändert sich nichts mehr")
Next
; Setzt das Programm oder ein Screenreader die Stelle, kommt sie ebenso ins Bild
Begin(40) : SetFocus_(window) : AUI::ControlFocus(chart) : Notch(190, 40, 960) : Pump() : Clicks = 0 : ok = #True : For i = 0 To 39 Step 3 : AUI::ControlSetValue(chart, i) : Shot() : seen = 0 : For y = 4 To #High - 5 : For x = 4 To Edge - 5 : seen + Bool(Pixel(x, y) = Shade(i)) : Next : Next : If seen < 1000 : ok = #False : EndIf : Next : Check(ok, "eine gesetzte Stelle kommt ins Bild") : CheckEvents(0, 0, 0, "das meldet nichts")

; Wo der Kreis nach einer Taste genau liegt: Der Punkt auf 85 % des Radius mitten im Stück bleibt stehen, höchstens rückt er bis 0,8 heran
Procedure.d Middle(index, across, out.d)
  Protected angle.d = (Sum(index) + Sum(index + 1)) * #PI
  If across : ProcedureReturn Sin(angle) * out : EndIf : ProcedureReturn -Cos(angle) * out
EndProcedure
Procedure Follow(index)
  Protected x.d = Middle(index, 1, 0.85) * Scale + ShiftX, y.d = Middle(index, 0, 0.85) * Scale + ShiftY
  If Scale = 1 : ProcedureReturn : EndIf
  If x > 0.8 : ShiftX - x + 0.8 : ElseIf x < -0.8 : ShiftX - x - 0.8 : EndIf
  If y > 0.8 : ShiftY - y + 0.8 : ElseIf y < -0.8 : ShiftY - y - 0.8 : EndIf
  Limit()
EndProcedure
Procedure Press(char$, index)
  Protected factor.d = 1.5, x.d, y.d : If char$ = "-" : factor = 1 / 1.5 : EndIf : If Scale * factor > 50 : factor = 50 / Scale : ElseIf Scale * factor < 1 : factor = 1 / Scale : EndIf
  x = Middle(index, 1, 0.85) * Scale + ShiftX : y = Middle(index, 0, 0.85) * Scale + ShiftY
  Scale * factor : ShiftX = x - (x - ShiftX) * factor : ShiftY = y - (y - ShiftY) * factor : Limit() : Follow(index) : SetFocus_(window) : AUI::ControlFocus(chart) : Typed(char$)
EndProcedure
; Weißer Kasten im Bild
Procedure WhiteBox(*box.RECT)
  Protected x, y, n : SetRect_(*box, #Wide, #High, -1, -1)
  For y = 0 To #High - 1 : n = 0 : For x = 0 To #Wide - 1 : If Pixel(x, y) = #White : n + 1 : If n > 20 : If y < *box\top : *box\top = y : EndIf : *box\bottom = y : EndIf : If n > 20 And x > *box\right : *box\right = x : EndIf : EndIf : Next : Next
  If *box\right >= 0 : For x = #Wide - 1 To 0 Step -1 : For y = *box\top + 5 To *box\bottom - 5 : If Pixel(x, y) = #White : *box\left = x : EndIf : Next : Next : EndIf
EndProcedure
Define box.RECT, px.d, py.d, hits, exact
For n = 0 To 2
  Begin(Val(StringField("7,25,3", n + 1, ","))) : ok = #True : text$ = "" : k = Random(Slices - 1) : AUI::ControlSetValue(chart, k) : Press("+", k) : CheckField("Plus vergrößert um das gewählte Stück " + Str(n)) : hits = 0 : exact = 0
  For i = 1 To 5 + 5 * n : Press("+", k) : Next : CheckField("weiter vergrößert " + Str(n), 1) : Press("-", k) : CheckField("Minus geht denselben Weg zurück " + Str(n), 1)
  For i = 1 To 30
    SetFocus_(window) : AUI::ControlFocus(chart) : k = AUI::ControlGetValue(chart)
    If Random(1) And k < Slices - 1 : Key(#VK_RIGHT) : k + 1 : ElseIf k > 0 : Key(#VK_LEFT) : k - 1 : Else : Continue : EndIf
    Follow(k) : Send(#WM_MOUSELEAVE, 0, 0) : Shot() : WhiteBox(@box)
    ; Der Kasten beginnt zehn Einheiten neben seinem Punkt, und der liegt im gewählten Stück, wenn möglich auf 70 % der Mittellinie
    If box\right < 0 : ok = #False : text$ + " " + Str(i) + " ohne Kasten" : Continue : EndIf
    If box\left > 5 And box\right < #Wide - 6 And box\top > 4 And box\bottom < #High - 6
      hits + 1 : y = box\top - 1
      If Expected(box\left - 11, y, 0) <> k And Expected(box\right + 11, y, 0) <> k : ok = #False : text$ + " " + Str(i) + " zeigt woandershin" : EndIf
      px = CenterX + (ShiftX + Middle(k, 1, 0.7) * Scale) * Radius : py = CenterY + (ShiftY + Middle(k, 0, 0.7) * Scale) * Radius
      If px > 6 And px < Edge - 6 And py > 6 And py < #High - 6 : exact + 1 : If Abs(py - y) > 2.5 Or (Abs(box\left - 11 - px) > 2.5 And Abs(box\right + 11 - px) > 2.5) : ok = #False : text$ + " " + Str(i) + " neben der Mitte" : EndIf : EndIf
    EndIf
    ; Beide Kanten des Stücks sind dunkel, soweit der Kasten sie frei lässt
    If i % 5 = 0 And k < Slices - 1 : For x = 0 To 1 : seen = 0 : last = 0 : For y = 1 To 60
      px = CenterX + (ShiftX + Sin(Sum(k + x) * 2 * #PI) * Scale * y / 60) * Radius : py = CenterY + (ShiftY - Cos(Sum(k + x) * 2 * #PI) * Scale * y / 60) * Radius
      If px < 8 Or px > Edge - 8 Or py < 8 Or py > #High - 8 Or (px < 60 And py > #High - 60) Or (px > box\left - 5 And px < box\right + 5 And py > box\top - 5 And py < box\bottom + 5) : Continue : EndIf
      last + 1 : If Pixel(px, py) = #Ink Or Pixel(px - 1, py) = #Ink Or Pixel(px, py - 1) = #Ink Or Pixel(px + 1, py) = #Ink Or Pixel(px, py + 1) = #Ink : seen + 1 : EndIf
    Next : If seen < last * 0.7 : ok = #False : text$ + " " + Str(i) + " Umriss " + Str(seen) + "/" + Str(last) : EndIf : Next : EndIf
    If i % 6 = 0 : CheckField("nachgerückt " + Str(n) + "." + Str(i), 1) : EndIf
  Next
  Check(Bool(ok And hits > 5), "Kasten und Umriss gehören zum gewählten Stück " + Str(n), ": " + Str(hits) + " Kästen, davon " + Str(exact) + " auf der Mitte" + text$) : CheckField("der Kreis liegt nach allen Tasten, wo er soll " + Str(n), 1)
Next

; Unter der Maus zeigt der Kasten immer auf ihr Stück, auch wenn dessen Mittellinie nicht zu sehen ist
ok = #True : text$ = "" : hits = 0 : seen = 0
For i = 1 To 90
  If i % 15 = 1 : Begin(3) : Notch(Random(Edge - 10, 10), Random(#High - 10, 10), 120 * Random(18, 6)) : EndIf
  x = Random(Edge - 12, 12) : y = Random(#High - 12, 12) : k = Expected(x, y, 1) : If k < 0 : Continue : EndIf
  Send(#WM_MOUSELEAVE, 0, 0) : Mouse(view, #WM_MOUSEMOVE, x, y) : UpdateWindow_(window) : Capture(window, #Wide, #High) : WhiteBox(@box) : seen + 1
  If box\right < 0 : ok = #False : text$ + " " + Str(x) + "," + Str(y) + " ohne Kasten" : Continue : EndIf
  If box\left > 5 And box\right < #Wide - 6 And box\top > 4 And box\bottom < #High - 6
    hits + 1 : n = Expected(box\left - 11, box\top - 1, 0) : last = Expected(box\right + 11, box\top - 1, 0) : If n <> k And last <> k : ok = #False : text$ + " " + Str(x) + "," + Str(y) + " zeigt auf " + Str(n) + "/" + Str(last) + " statt " + Str(k) : EndIf
  EndIf
Next : Check(Bool(ok And hits > 20), "Kasten unter der Maus", ": " + Str(hits) + " von " + Str(seen) + text$)

; --- Der kleine Kreis zeigt, was zu sehen ist ---

For n = 0 To 5
  Begin(4, Val(StringField("600,250,600,600,250,600", n + 1, ","))) : If n : Notch(Random(Edge - 10, 10), Random(#High - 10, 10), 120 * (2 * n + 1)) : Notch(Random(Edge - 10, 10), Random(#High - 10, 10), 120 * n) : Else : Notch(190, 204, 360) : EndIf
  Send(#WM_MOUSELEAVE, 0, 0) : SetFocus_(WindowID(0)) : Shot() : SetRect_(@box, 999, 999, -1, -1) : For y = #High - 38 To #High - 6 : For x = 6 To 38 : If Pixel(x, y) = #Ink : If x < box\left : box\left = x : EndIf : If x > box\right : box\right = x : EndIf : If y < box\top : box\top = y : EndIf : If y > box\bottom : box\bottom = y : EndIf : EndIf : Next : Next
  ; Soll: die Ränder des Felds, gemessen in Radien des vergrößerten Kreises, höchstens der ganze Kreis, mindestens drei Pixel
  Define low.d, high.d, a.d, b.d, c.d, d.d : low = -(CenterX / Radius + ShiftX) / Scale : high = ((Edge - CenterX) / Radius - ShiftX) / Scale : If low < -1 : low = -1 : EndIf : If high > 1 : high = 1 : EndIf : a = 22 + low * 14 : b = 22 + high * 14 : If b - a < 3 : a = (a + b) / 2 - 1.5 : b = a + 3 : EndIf
  low = -(CenterY / Radius + ShiftY) / Scale : high = ((#High - CenterY) / Radius - ShiftY) / Scale : If low < -1 : low = -1 : EndIf : If high > 1 : high = 1 : EndIf : c = #High - 22 + low * 14 : d = #High - 22 + high * 14 : If d - c < 3 : c = (c + d) / 2 - 1.5 : d = c + 3 : EndIf
  Check(Bool(Abs(box\left - a) <= 1.1 And Abs(box\right + 1 - b) <= 1.1 And Abs(box\top - c) <= 1.1 And Abs(box\bottom + 1 - d) <= 1.1), "der kleine Kreis zeigt den Ausschnitt " + Str(n), ": " + Str(box\left) + " " + Str(box\right + 1) + " " + Str(box\top) + " " + Str(box\bottom + 1) + " statt " + StrD(a, 1) + " " + StrD(b, 1) + " " + StrD(c, 1) + " " + StrD(d, 1))
Next

; --- Neue Werte, Ausschalten, Fehler ---

Begin(5) : Notch(120, 120, 600) : Shot() : Pump() : Clicks = 0 : For i = 0 To 4 : AUIChart::ValueSet(chart, 0, i, i + 1) : Next : Sum(1) = 1 / 15 : Sum(2) = 3 / 15 : Sum(3) = 6 / 15 : Sum(4) = 10 / 15 : CheckField("neue Werte lassen ihn vergrößert") : CheckEvents(0, 0, 0, "und melden nichts")
CheckQuad(AUIChart::ZoomSet(chart, 0, 1), 0, "ZoomSet") : CheckError(AUI::#ErrorCode_WrongType, "ZoomSet") : Check(Bool(AUIChart::ZoomFrom(chart) = 0), "ZoomFrom") : CheckError(AUI::#ErrorCode_WrongType, "ZoomFrom") : Check(Bool(AUIChart::ZoomTill(chart) = 0), "ZoomTill") : CheckError(AUI::#ErrorCode_WrongType, "ZoomTill") : CheckField("dabei bleibt er, wie er ist")
CheckQuad(AUIChart::ZoomEnable(chart, #True), 1, "noch einmal einschalten") : CheckField("ändert nichts") : CheckQuad(AUIChart::ZoomEnable(chart, #False), 1, "ausschalten") : CheckError(0, "ausschalten") : Scale = 1 : ShiftX = 0 : ShiftY = 0 : CheckField("zeigt wieder alles") : Spin(200, 200, 120) : SetFocus_(window) : AUI::ControlFocus(chart) : Typed("+") : CheckField("ausgeschaltet ändert der Benutzer nichts") : CheckEvents(0, 0, 0, "ausschalten meldet nichts")
AUIChart::ZoomEnable(chart, #True) : Spin(100, 100, 600) : Shot() : AUIChart::Clear(chart) : Pump() : Clicks = 0 : Typed("+") : Spin(200, 200, 120) : Shot() : CheckEvents(0, 0, 0, "ohne Werte gibt es nichts zu vergrößern") : AUIChart::SeriesAdd(chart, "") : For i = 0 To 4 : AUIChart::ValueAdd(chart, 0, i + 1) : k = Shade(i) : AUIChart::SeriesSetColor(chart, i, RGB(k >> 16, k >> 8 & 255, k & 255)) : Next : CheckField("Clear zeigt wieder alles")
For i = 0 To 4 : AUIChart::ValueSet(chart, 0, i, -1) : Next : Shot() : Typed("+") : Spin(200, 200, 120) : Shot() : CheckEvents(0, 0, 0, "auch nicht, wenn kein Wert ein Stück hat")

; Ganz zu sehen gehört das Mausrad rückwärts dem Bereich darum
AUI::ObjectFree(view) : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96) : SetWindowPos_(window, 0, 0, 0, #Wide, #High, #SWP_NOZORDER | #SWP_NOACTIVATE) : area = AUI::ScrollAreaCreate(view, 0, 0, #Wide, #High) : chart = AUIChart::Create(area, 0, 0, 500, 390, "", 2) : AUI::LabelCreate(area, 0, 900, 50, 50, "", 0) : AUIChart::SeriesAdd(chart, "") : For i = 1 To 5 : AUIChart::ValueAdd(chart, 0, i) : Next : AUIChart::ZoomEnable(chart, 1) : Shot()
Spin(150, 200, 120) : Spin(150, 200, -120) : CheckQuad(AUI::ControlGetValue(area), 0, "hin und zurück scrollt nichts") : Spin(150, 200, -120) : Check(Bool(AUI::ControlGetValue(area) > 0), "danach scrollt der Bereich")

; --- Hoher Kontrast und Zufall ---

Structure FiveColors
  color.l[5]
EndStructure
Define contrast.FiveColors : contrast\color[1] = RGB(255, 255, 255) : contrast\color[2] = RGB(0, 255, 255) : contrast\color[4] = RGB(0, 255, 0)
Begin(6) : Spin(150, 150, 600) : AUI::TestContrast(1, @contrast) : SendMessage_(WindowID(0), #WM_SYSCOLORCHANGE, 0, 0) : SendMessage_(window, #WM_SYSCOLORCHANGE, 0, 0) : Shot() : ok = #True : For k = 0 To #Wide * #High - 1 : i = PeekL(*Image + k * 4) & $FFFFFF : If i = Shade(0) Or i = Shade(3) : ok = #False : EndIf : Next : Check(ok, "hoher Kontrast: nur Farben von Windows") : AUI::TestContrast(0, 0) : SendMessage_(WindowID(0), #WM_SYSCOLORCHANGE, 0, 0) : SendMessage_(window, #WM_SYSCOLORCHANGE, 0, 0)

Begin(3) : SetFocus_(window) : AUI::ControlFocus(chart)
For i = 1 To 1500
  Select Random(8)
    Case 0 : AUIChart::ValueSet(chart, 0, Random(80), Noise(Pow(10, Random(20) - 10)))
    Case 1 : AUI::ControlResize(chart, 0, 0, Random(640) - 40, Random(440) - 40)
    Case 2, 3 : Spin(Random(599), Random(399), Random(1200) - 500, Bool(Random(4) = 0))
    Case 4 : Mouse(view, #WM_LBUTTONDOWN, Random(599), Random(399)) : Mouse(view, #WM_MOUSEMOVE, Random(599), Random(399)) : If Random(3) : Mouse(view, #WM_LBUTTONUP, Random(599), Random(399)) : EndIf
    Case 5 : SendMessage_(window, #WM_CHAR, Asc(StringField("+,-,0,=", Random(3) + 1, ",")), 1)
    Case 6 : SendMessage_(window, #WM_KEYDOWN, #VK_PRIOR + Random(7), 1)
    Case 7 : If Random(30) = 0 : AUIChart::Clear(chart) : AUIChart::SeriesAdd(chart, "") : ElseIf Random(9) = 0 : AUIChart::ZoomEnable(chart, Random(3)) : EndIf
    Case 8 : UpdateWindow_(window)
  EndSelect
Next : Check(#True, "1.500 zufällige Aufrufe und Eingaben")
CheckQuad(AUI::Shutdown(), 0, "keine Lecks")
TestEnd()
