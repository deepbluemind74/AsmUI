; ChartTests.pb - prüft Diagramme: Lage der Werte im Bild, Achsen, Texte, Maus, Tastatur, Fehler und Freigaben
;
; Wo ein Wert liegen muss, rechnet der Test selbst aus: Ein leeres Diagramm mit festem Bereich zeigt nur die waagerechten
; Striche. Die oberste und die unterste davon sind die Grenzen des Bereichs, ihre Enden die der Fläche, so wie ein Mensch
; das Bild lesen würde. Mit einem Screenreader prüft AccessChartTests.pb.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Chart.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "Chart.pbi"

Structure FiveColors
  color.l[5] ; wie von RGB()
EndStructure

Global ThreadResult, Contrast.FiveColors

; Balken: jede Reihe in jeder Stelle an ihrem Platz, so hoch wie ihr Wert
Procedure TestBars(count, series, dpi, name$)
  Protected i, k, x, first, last, zero, bad$, Dim value.d(series - 1, count - 1), slot.d, from.d, till.d, color, seen, left, right, before, top.d, bottom.d
  Fresh(AUIChart::#Type_Bar, -100, 100, series, dpi) : zero = PlaceY(0)
  For k = 0 To series - 1 : For i = 0 To count - 1
    value(k, i) = Noise(100) : If Random(6) = 0 : value(k, i) = NaN() : EndIf
    AUIChart::ValueAdd(chart, k, value(k, i))
  Next : Next
  Shot() : slot = (PlotRight - PlotLeft) / count
  For i = 0 To count - 1
    before = -1 : from = PlotLeft + i * slot : till = from + slot
    For k = 0 To series - 1
      color = Val(StringField("$257DE0,$F47230,$00B894", k + 1, ",")) : seen = 0 : left = -1
      For x = Round(from, #PB_Round_Nearest) To Round(till, #PB_Round_Nearest) - 1
        If Colored(x, zero - 1, color) Or Colored(x, zero + 1, color) Or Colored(x, zero, color) : If left < 0 : left = x : EndIf : right = x : EndIf
      Next
      If IsNAN(value(k, i))
        If left >= 0 : bad$ + " " + Str(i) + "/" + Str(k) + " sollte leer sein" : EndIf
        Continue
      EndIf
      If left < 0 : If Abs(PlaceY(value(k, i)) - zero) > 2.5 : bad$ + " " + Str(i) + "/" + Str(k) + " fehlt" : EndIf : Continue : EndIf
      Column((left + right) / 2, color, @first, @last)
      top = PlaceY(value(k, i)) : bottom = zero : If top > bottom : Swap top, bottom : EndIf
      If Abs(first - top) > 2 Or Abs(last - bottom) > 2 : bad$ + " " + Str(i) + "/" + Str(k) + " von " + Str(first) + " bis " + Str(last) + " statt " + StrD(top, 1) + " bis " + StrD(bottom, 1) : EndIf
      If left <= before : bad$ + " " + Str(i) + "/" + Str(k) + " steht falsch" : EndIf
      before = right
      ; Die Gruppe steht mittig: gleicher Abstand von der Mitte für die erste und die letzte
      If series = 1 And Abs((left + right + 1) / 2.0 - (from + till) / 2) > 1.5 : bad$ + " " + Str(i) + " nicht mittig" : EndIf
    Next
  Next
  Check(Bool(bad$ = ""), name$, ":" + Left(bad$, 400))
EndProcedure

; Linie: jeder zweite Wert ist leer, also steht jeder andere allein als Punkt da
Procedure TestDots(count, dpi, name$)
  Protected i, x, first, last, bad$, Dim value.d(count - 1)
  Fresh(AUIChart::#Type_Line, -100, 100, 1, dpi)
  For i = 0 To count - 1 : value(i) = Noise(95) : If i & 1 : value(i) = NaN() : EndIf : Next
  AUIChart::SeriesSetValues(chart, 0, value()) : Shot()
  For i = 0 To count - 1
    x = PlaceX(i, count)
    If Column(x, #First, @first, @last) = 0
      If i & 1 = 0 : bad$ + " " + Str(i) + " fehlt" : EndIf
    ElseIf i & 1
      bad$ + " " + Str(i) + " sollte leer sein"
    ElseIf Abs((first + last) / 2.0 - PlaceY(value(i))) > 1.5
      bad$ + " " + Str(i) + ": " + StrD((first + last) / 2.0, 1) + " statt " + StrD(PlaceY(value(i)), 1)
    EndIf
  Next
  Check(Bool(bad$ = ""), name$, ":" + Left(bad$, 400))
EndProcedure

; Linie ohne Lücken: geht durch jeden Wert und gerade dazwischen
Procedure TestLine(count, name$)
  Protected i, part, bad$, x.d, y.d, Dim value.d(count - 1)
  Fresh(AUIChart::#Type_Line, 0, 10)
  For i = 0 To count - 1 : value(i) = 5 + Noise(4.5) : Next
  AUIChart::SeriesSetValues(chart, 0, value()) : Shot()
  For i = 0 To count - 2 : For part = 0 To 3
    x = PlaceX(i, count) + part / 4.0 * (PlotRight - PlotLeft) / count : y = PlaceY(value(i) + (value(i + 1) - value(i)) * part / 4.0)
    If Amount(x - 2, y - 2, x + 2, y + 2, #First) = 0 : bad$ + " " + Str(i) + "." + Str(part) : EndIf
  Next : Next
  Check(Bool(bad$ = ""), name$, ":" + Left(bad$, 400))
EndProcedure

; Sehr viele Werte: In jeder Spalte des Bilds stimmt der Umriss mit den Werten überein, die dort liegen
Procedure TestDense(type, count, name$)
  Protected i, x, first, last, bad$, value.d, wide, spike = count * 2 / 3, Dim value.d(count - 1), k
  Fresh(type, -100, 100) : wide = PlotRight - PlotLeft
  Protected Dim low.d(wide), Dim high.d(wide), l.d, h.d, el.d, eh.d
  For x = 0 To wide : low(x) = 1e9 : high(x) = -1e9 : Next
  For i = 0 To count - 1
    value + Noise(2000.0 / count) - value * 0.0001 : If value > 90 : value = 90 : ElseIf value < -90 : value = -90 : EndIf
    value(i) = value : If i = spike : value(i) = 99 : EndIf
    x = i * wide / count : If value(i) < low(x) : low(x) = value(i) : EndIf : If value(i) > high(x) : high(x) = value(i) : EndIf
  Next
  Protected start = ElapsedMilliseconds()
  AUIChart::SeriesSetValues(chart, 0, value()) : Shot()
  Check(Bool(ElapsedMilliseconds() - start < 2000), name$ + " in weniger als zwei Sekunden")
  For x = 2 To wide - 3
    If Column(PlotLeft + x, #First, @first, @last) = 0 And type = AUIChart::#Type_Line : Continue : EndIf ; steile Linien sind nur geglättet
    ; Ob ein Wert am Rand der Spalte noch dazugehört, ist Rundung: Es zählt der engste und der weiteste Umriss
    h = 1e9 : eh = -1e9 : l = -1e9 : el = 1e9
    For k = x - 1 To x + 1
      If high(k) < h : h = high(k) : EndIf : If high(k) > eh : eh = high(k) : EndIf
      If low(k) > l : l = low(k) : EndIf : If low(k) < el : el = low(k) : EndIf
    Next
    If type = AUIChart::#Type_Bar
      If h < 0 : h = 0 : EndIf : If eh < 0 : eh = 0 : EndIf : If l > 0 : l = 0 : EndIf : If el > 0 : el = 0 : EndIf
      If first < 0 : first = PlaceY(0) : last = first : EndIf
    EndIf
    h = PlaceY(h) + 3 : eh = PlaceY(eh) - 3 : l = PlaceY(l) - 3 : el = PlaceY(el) + 3
    If first < eh Or first > h Or last > el Or last < l
      bad$ + " " + Str(x) + ": " + Str(first) + "-" + Str(last) + " statt " + StrD(eh, 1) + "-" + StrD(el, 1)
    EndIf
  Next
  Check(Bool(bad$ = ""), name$ + ", Umriss", ":" + Left(bad$, 400))
  Check(Bool(Amount(PlaceX(spike, count) - 2, PlaceY(99), PlaceX(spike, count) + 2, PlaceY(94), #First) > 0), name$ + ", eine einzelne Spitze bleibt")
EndProcedure

; Kreis: an jedem Grad die Farbe des Stücks, das dort liegen muss
Procedure TestPie(values$, name$)
  Protected i, count = CountString(values$, ",") + 1, sum.d, degree, x, y, r.d, cx.d, cy.d, box.RECT, bad$, at.d, near, slice, value$, part.d, Dim value.d(count - 1)
  Fresh(AUIChart::#Type_Pie, 0, 0) : AUI::ControlResize(chart, 0, 0, 270, 270) ; ohne Legende
  For i = 0 To count - 1
    value$ = StringField(values$, i + 1, ",") : If value$ : value(i) = ValD(value$) : Else : value(i) = NaN() : EndIf
    AUIChart::ValueAdd(chart, 0, value(i)) : If IsNAN(value(i)) = 0 And value(i) > 0 : sum + value(i) : Else : value(i) = 0 : EndIf
  Next
  Shot() : Ink(0, 0, #Wide, #High, Ground, @box) : cx = (box\left + box\right) / 2.0 : cy = (box\top + box\bottom) / 2.0 : r = (box\right - box\left) * 0.4
  For degree = 0 To 359
    at = 0 : near = 0 : slice = -1
    For i = 0 To count - 1
      part = value(i) / sum * 360 : If part = 0 : Continue : EndIf
      If part < 359 And (Abs(degree - at) < 2 Or Abs(degree - at - part) < 2) : near = 1 : EndIf
      If slice < 0 And degree < at + part : slice = i : EndIf
      at + part
    Next
    If near : Continue : EndIf
    x = cx + Sin(Radian(degree)) * r : y = cy - Cos(Radian(degree)) * r
    If Pixel(x, y) <> Val(StringField("$257DE0,$F47230,$00B894,$F2A600,$EE7FAC,$008A17,$6A4CE2,$EC4647", slice + 1, ",")) : bad$ + " " + Str(degree) : EndIf
  Next
  Check(Bool(bad$ = "" And r > 90), name$, ":" + Left(bad$, 300))
EndProcedure

; Dieselben Werte mit Bereich von selbst und mit dem erwarteten: Beide Bilder müssen gleich sein
Procedure TestAxis(type, values$, from.d, till.d)
  Protected i, *copy = AllocateMemory(#Wide * #High * 4)
  Fresh(type, 0, 0)
  For i = 1 To CountString(values$, ",") + 1 : AUIChart::ValueAdd(chart, 0, ValD(StringField(values$, i, ","))) : Next
  Shot() : CopyMemory(*Image, *copy, #Wide * #High * 4) : AUIChart::RangeSet(chart, from, till) : Shot()
  Check(CompareMemory(*copy, *Image, #Wide * #High * 4), "Achse für " + values$ + " von " + StrD(from, 3) + " bis " + StrD(till, 3))
  FreeMemory(*copy)
EndProcedure

Procedure.l Foreign(Control.i, *Info, Event.l, Value.l, X.f, Y.f) : EndProcedure

Procedure ForeignThread(unused)
  ThreadResult = AUIChart::Create(view, 0, 0, 9, 9, "", 0) + AUIChart::ValueAdd(chart, 0, 1) + AUIChart::Clear(chart)
EndProcedure

Define i, k, n, ok, handle, other, text$, x, y, first, last, value.d, count, Dim values.d(2), Dim model.d(2, 99), Dim length(2), start
RandomSeed(18)
AUI::Init() : OpenTestWindow(0, #W, #H)
Ground = AUI::ThemeBackground() : Ground = Red(Ground) << 16 | Green(Ground) << 8 | Blue(Ground)

; --- Lage der Werte ---

Fresh(AUIChart::#Type_Line, 0, 100) : Check(Bool(Grid >= 5 And PlotBottom - PlotTop > 300 And PlotRight - PlotLeft > 500), "die Fläche füllt das Diagramm", " " + Str(Grid) + " Striche")
For i = 1 To 6 : TestBars(1 + Random(28), 1, 96, "Balken, eine Reihe " + Str(i)) : TestBars(1 + Random(12), 1 + Random(2), 96, "Balken, mehrere Reihen " + Str(i)) : Next
TestBars(8, 2, 144, "Balken bei 150 %") : TestBars(8, 3, 192, "Balken bei 200 %") : TestBars(150, 1, 96, "schmale Balken")
TestDots(9, 96, "Punkte") : TestDots(1, 96, "ein einziger Wert") : TestDots(100, 96, "kleine Punkte") : TestDots(9, 144, "Punkte bei 150 %") : TestDots(9, 192, "Punkte bei 200 %")
TestLine(2, "Linie aus zwei Werten") : TestLine(20, "Linie") : TestLine(120, "Linie ohne Punkte")
TestDense(AUIChart::#Type_Line, 100000, "Linie mit 100.000 Werten") : TestDense(AUIChart::#Type_Bar, 100000, "Balken mit 100.000 Werten") : TestDense(AUIChart::#Type_Line, 1000000, "Linie mit 1.000.000 Werten")
TestPie("40,30,20,10", "Kreis") : TestPie("5,,-7,0,10,1", "Kreis mit leeren und negativen Werten") : TestPie(",3", "Kreis aus einem Stück") : TestPie("1e299,2e299,1e299", "Kreis mit riesigen Werten") : TestPie("1,1,1,1,1,1,1,1", "Kreis aus acht Stücken")

; Werte außerhalb des Bereichs verlassen die Fläche nicht
Fresh(AUIChart::#Type_Bar, 0, 100) : AUIChart::ValueAdd(chart, 0, 1e200) : AUIChart::ValueAdd(chart, 0, -500) : Shot()
Column(PlaceX(0, 2), #First, @first, @last) : Check(Bool(Abs(first - PlotTop) <= 1 And Abs(last - PlotBottom) <= 2), "zu großer Balken endet am Rand", " " + Str(first) + " " + Str(last)) : Check(Bool(Column(PlaceX(1, 2), #First, @first, @last) <= 2), "zu kleiner Balken")
Fresh(AUIChart::#Type_Line, 0, 100) : AUIChart::ValueAdd(chart, 0, 50) : AUIChart::ValueAdd(chart, 0, 1e5) : Shot() : CheckQuad(Amount(0, 0, #Wide, PlotTop - 5, #First), 0, "Linie bleibt in der Fläche") : Check(Bool(Amount(PlotLeft, PlotTop, PlotRight, PlotBottom, #First) > 20), "und ist bis zum Rand da")
; Null ist zu sehen, leer nicht
Fresh(AUIChart::#Type_Bar, 0, 10) : AUIChart::ValueAdd(chart, 0, 0) : AUIChart::ValueAdd(chart, 0, NaN()) : Shot() : Check(Bool(Column(PlaceX(0, 2), #First, @first, @last) > 0 And Column(PlaceX(1, 2), #First, @first, @last) = 0), "Null und leer sehen verschieden aus")

; Einzelne Spitzen nach oben und unten, egal wo sie zwischen den anderen Werten liegen
Dim spikes.d(99999)
For n = 0 To 1
  Fresh(n, -100, 100) : For i = 0 To 99999 : k = i & 1 : spikes(i) = 10 - 20 * k : Next : For i = 0 To 19 : k = i & 1 : spikes(2500 + i * 5000 + i * 37) = 95 - 190 * k : Next
  AUIChart::SeriesSetValues(chart, 0, spikes()) : Shot() : ok = #True : text$ = ""
  For i = 0 To 19 : x = PlaceX(2500 + i * 5000 + i * 37, 100000) : k = i & 1 : y = PlaceY(88 - 176 * k) : If Amount(x - 2, y, x + 2, y, #First) = 0 : ok = #False : text$ + " " + Str(i) : EndIf : Next : Check(ok, "zwanzig Spitzen in 100.000 Werten, Art " + Str(n), text$)
Next
; Die erste Reihe wird kürzer als die zweite: Von ihren alten Werten ist nichts mehr zu sehen
For n = 0 To 3
  k = 8 : If n > 1 : k = 8000 : EndIf : Fresh(n & 1, -100, 100, 2) : Dim long.d(k - 1) : For i = 0 To k - 1 : long(i) = 60 : Next : AUIChart::SeriesSetValues(chart, 0, long()) : For i = 0 To k - 1 : long(i) = -60 : Next : AUIChart::SeriesSetValues(chart, 1, long())
  Dim short.d(k / 4 - 1) : For i = 0 To k / 4 - 1 : short(i) = 60 : Next : AUIChart::SeriesSetValues(chart, 0, short()) : Shot()
  x = PlotLeft + (PlotRight - PlotLeft) * 0.3 : Check(Bool(Amount(PlotLeft, PlotTop, x, PlotBottom, #First) > 50 And Amount(x, PlotTop, PlotRight, PlotBottom, #First) = 0), "kürzere Reihe, " + Str(k) + " Stellen, Art " + Str(n & 1))
Next
; Bereich ohne Null: Balken stehen auf dem Rand der Fläche. Breiter als 24 werden sie nie
Fresh(AUIChart::#Type_Bar, 100, 200) : AUIChart::ValueAdd(chart, 0, 150) : Shot() : Column(PlaceX(0, 1), #First, @first, @last) : Check(Bool(Abs(first - PlaceY(150)) <= 1 And Abs(last - PlotBottom) <= 1), "Bereich ohne Null") : CheckQuad(Amount(0, PlaceY(120), #Wide - 1, PlaceY(120), #First), 24, "Breite eines Balkens")

; --- Achse von selbst ---

TestAxis(AUIChart::#Type_Line, "3,18", 0, 20) : TestAxis(AUIChart::#Type_Line, "-18,-3", -20, 0) : TestAxis(AUIChart::#Type_Line, "102,118", 102, 118) : TestAxis(AUIChart::#Type_Bar, "104,118", 0, 120)
TestAxis(AUIChart::#Type_Bar, "-104,-60", -120, 0) : TestAxis(AUIChart::#Type_Line, "-0.5,0.7", -0.6, 0.8) : TestAxis(AUIChart::#Type_Line, "7,7", 0, 7) : TestAxis(AUIChart::#Type_Line, "0,0", 0, 1)
ok = #True : text$ = ""
For i = 1 To 14
  Fresh(i & 1, 0, 0) : AUIChart::ValueAdd(chart, 0, ValD(StringField("1e300,-1e300,1e-300,5,1e17,-1e-9,12345678", i / 2 + 1, ","))) : AUIChart::ValueAdd(chart, 0, ValD(StringField("-1e300,-1e299,2e-300,5.0000000000001,1e17,1e-9,12345679", i / 2 + 1, ","))) : Shot()
  count = 0 : For y = 0 To #High - 1 : If Pixel(#Wide - 11, y) <> Ground And Pixel(#Wide - 11, y - Bool(y > 0)) = Ground : count + 1 : EndIf : Next
  If count < 2 Or count > 30 : ok = #False : text$ + " " + Str(i) + ":" + Str(count) : EndIf
Next : Check(ok, "Achse bei extremen Werten", text$)

; --- Texte ---

Fresh(AUIChart::#Type_Bar, 0, 0) : AUIChart::LabelSet(chart, 0, "Januar") : AUIChart::ValueAdd(chart, 0, 12.5)
CheckText(AUIChart::ValueText(chart, 0), Local("Januar: 12,5"), "eine Reihe") : AUIChart::ValueAdd(chart, 0, -3) : CheckText(AUIChart::ValueText(chart, 1), "2: -3", "ohne Beschriftung gilt die Nummer")
AUIChart::SeriesAdd(chart, "Süd") : CheckText(AUIChart::ValueText(chart, 0), Local("Januar: R1 12,5; Süd leer"), "mehrere Reihen, eine leer") : AUIChart::FormatSet(chart, 2, "kg") : CheckText(AUIChart::ValueText(chart, 1), Local("2: R1 -3,00|kg; Süd leer"), "Stellen und Einheit") : AUIChart::FormatSet(chart, -1, "")
Fresh(AUIChart::#Type_Line, 0, 0) : AUIChart::ValueAdd(chart, 0, 0)
For i = 1 To 14
  AUIChart::ValueSet(chart, 0, 0, ValD(StringField("0,-0.0,1234,12345.678,-1234567.8,0.1,0.30000000000000004,0.000001,0.0000001,1e15,-2.5e299,1e-300,99999.99,999999999", i, ",")))
  CheckText(AUIChart::ValueText(chart, 0), "1: " + Local(StringField("0;0;1234;12.345,7;-1.234.568;0,1;0,3;0,000001;1E-7;1E15;-2,5E299;1E-300;100.000;999.999.999", i, ";")), "Zahl " + StringField("0,-0.0,1234,12345.678,-1234567.8,0.1,0.30000000000000004,0.000001,0.0000001,1e15,-2.5e299,1e-300,99999.99,999999999", i, ","))
Next
AUIChart::FormatSet(chart, 1, "") : AUIChart::ValueSet(chart, 0, 0, -0.04) : CheckText(AUIChart::ValueText(chart, 0), Local("1: 0,0"), "gerundet auf 0 ohne Vorzeichen")
Fresh(AUIChart::#Type_Pie, 0, 0) : AUIChart::ValueAdd(chart, 0, 1) : AUIChart::ValueAdd(chart, 0, 2) : AUIChart::ValueAdd(chart, 0, -4) : AUIChart::ValueAdd(chart, 0, 5000)
CheckText(AUIChart::ValueText(chart, 0) + "/" + AUIChart::ValueText(chart, 2) + "/" + AUIChart::ValueText(chart, 3), Local("1: 1 (< 0,1|%)/3: -4/4: 5000 (99,9|%)"), "Kreis nennt Anteile") : AUIChart::ValueSet(chart, 0, 3, NaN()) : CheckText(AUIChart::ValueText(chart, 0), Local("1: 1 (33,3|%)"), "Anteil nach einer Änderung")

; --- Maus und Tastatur ---

Fresh(AUIChart::#Type_Line, 0, 100, 2) : For i = 0 To 49 : AUIChart::ValueAdd(chart, 0, i * 2) : AUIChart::ValueAdd(chart, 1, 50) : Next : Pump()
ok = #True : text$ = "" : Clicks = 0
For i = 0 To 49 Step 7 : Click(PlaceX(i, 50), 200) : Pump() : If AUI::ControlGetValue(chart) <> i Or Clicks <> Bool(i > 0) : ok = #False : text$ + " " + Str(i) + ":" + Str(AUI::ControlGetValue(chart)) : EndIf : Clicks = 0 : Next : Check(ok, "ein Klick wählt die Stelle", text$)
For k = 0 To 7 : x = PlotLeft + k * (PlotRight - PlotLeft) / 8 + 1 : Click(x, 200) : i = Round((x - PlotLeft) * 50 / (PlotRight - PlotLeft), #PB_Round_Down) : If AUI::ControlGetValue(chart) <> i : ok = #False : EndIf : Next : Check(ok, "auch neben der Mitte") : Pump() : Clicks = 0
AUI::ControlSetValue(chart, 0) : CheckEvents(0, 0, 0, "ControlSetValue meldet nichts") : AUI::ControlFocus(chart)
Key(#VK_RIGHT) : CheckQuad(AUI::ControlGetValue(chart), 1, "Pfeil rechts") : CheckEvents(1, AUI::#Event_Change, chart, "Pfeil rechts")
Key(#VK_END) : CheckQuad(AUI::ControlGetValue(chart), 49, "Ende") : Key(#VK_RIGHT) : CheckQuad(AUI::ControlGetValue(chart), 49, "am Ende ist Schluss") : Key(#VK_PRIOR) : Key(#VK_LEFT) : Check(Bool(AUI::ControlGetValue(chart) <> 49), "zurück") : Key(#VK_HOME) : CheckQuad(AUI::ControlGetValue(chart), 0, "Pos1") : Pump() : Clicks = 0
; Der Kasten: Ohne Fokus und Maus ist er nicht da, mit beidem zeigt er die Stelle der Maus, nach einer Taste die der Tastatur
; mouse = 1: Nachrichten bleiben liegen, sonst meldet Windows, dass die echte Maus woanders ist
Procedure Marked(mouse = #False) ; Mitte des senkrechten Strichs in der Fläche oder -1
  Protected x, y = PlotBottom - 4
  If mouse : UpdateWindow_(window) : Capture(window, #Wide, #High) : Else : Shot() : EndIf
  For x = PlotLeft + 1 To PlotRight - 2 : If Pixel(x, y) = #Ink And Pixel(x, y - 8) = #Ink : ProcedureReturn x : EndIf : Next
  ProcedureReturn -1
EndProcedure
AUI::ControlSetValue(chart, 30) : Send(#WM_MOUSELEAVE, 0, 0) : x = Marked() : Check(Bool(Abs(x - PlaceX(30, 50)) <= 1), "der Fokus zeigt die Stelle", " " + Str(x)) : Mouse(view, #WM_MOUSEMOVE, PlaceX(40, 50), 100) : Check(Bool(Abs(Marked(1) - PlaceX(40, 50)) <= 1), "die Maus geht vor") : CheckQuad(AUI::ControlGetValue(chart), 30, "ändert aber nichts")
Mouse(view, #WM_MOUSEMOVE, PlaceX(45, 50), 100) : Send(#WM_KEYDOWN, #VK_LEFT) : Check(Bool(Abs(Marked(1) - PlaceX(29, 50)) <= 1), "nach einer Taste gilt wieder der Fokus") : Mouse(view, #WM_MOUSEMOVE, 1, 1) : Check(Bool(Abs(Marked(1) - PlaceX(29, 50)) <= 1), "neben der Fläche ebenso")
SetFocus_(WindowID(0)) : Send(#WM_MOUSELEAVE, 0, 0) : CheckQuad(Marked(), -1, "ohne Fokus ist nichts markiert") : AUI::ControlEnable(chart, 0) : Clicks = 0 : Click(PlaceX(3, 50), 200) : CheckEvents(0, 0, 0, "gesperrt") : Shot() : CheckQuad(Amount(0, 0, #Wide - 1, #High - 1, #First), 0, "gesperrt ist es blass") : AUI::ControlEnable(chart, 1)
; Kreis: Die Stelle unter der Maus stimmt an jedem Winkel
Fresh(AUIChart::#Type_Pie, 0, 0) : AUI::ControlResize(chart, 0, 0, 270, 270) : For i = 1 To 4 : AUIChart::ValueAdd(chart, 0, i) : Next : AUIChart::ValueSet(chart, 0, 1, -1) : Pump()
ok = #True : text$ = "" : For i = 1 To 359 Step 4 : value = i / 360.0 * 8 : n = 0 : If value > 1 : n = 2 : EndIf : If value > 4 : n = 3 : EndIf : Click(135 + Sin(Radian(i)) * 100, 135 - Cos(Radian(i)) * 100) : If AUI::ControlGetValue(chart) <> n : ok = #False : text$ + " " + Str(i) : EndIf : Next : Check(ok, "Klick auf ein Stück", text$)

; --- Kasten, Legende und Beschriftung ---

; Umriss des Kastens (er ist als Einziges weiß), ohne seinen Rand
Procedure Readout(*box.RECT)
  Protected x, y : Shot()
  *box\left = #Wide : *box\top = #High : *box\right = 0 : *box\bottom = 0
  For y = 0 To #High - 1 : For x = 0 To #Wide - 1
    If Pixel(x, y) = #White
      If x < *box\left : *box\left = x : EndIf : If x >= *box\right : *box\right = x + 1 : EndIf
      If y < *box\top : *box\top = y : EndIf : If y >= *box\bottom : *box\bottom = y + 1 : EndIf
    EndIf
  Next : Next
EndProcedure

; Zahl der Schriftzüge nebeneinander, dazwischen ist mindestens so viel Platz wie gap
Procedure Words(top, bottom, left = 0, right = #Wide, gap = 5)
  Protected x, y, blank = 1000, count, found
  For x = left To right - 1
    found = 0 : For y = top To bottom : If Pixel(x, y) <> Ground : found = 1 : Break : EndIf : Next
    If found : If blank >= gap : count + 1 : EndIf : blank = 0 : Else : blank + 1 : EndIf
  Next
  ProcedureReturn count
EndProcedure

Define box.RECT, wide1, below
Procedure Shown(count, series, w, h, label$, name$) ; Diagramm mit Fokus, Werte 0 bis count - 1
  Protected i, k
  Fresh(AUIChart::#Type_Line, 0, 0, 0) : AUI::ControlResize(chart, 0, 0, w, h)
  For k = 1 To series : AUIChart::SeriesAdd(chart, name$ + Str(k)) : For i = 0 To count - 1 : AUIChart::ValueAdd(chart, k - 1, i * k) : Next : Next
  For i = 0 To count - 1 : If label$ : AUIChart::LabelSet(chart, i, label$ + Str(i)) : EndIf : Next : SetFocus_(window) : AUI::ControlFocus(chart)
EndProcedure
Procedure CheckBox(w, h, rows, name$) ; an jeder Stelle ganz im Diagramm und so hoch wie seine Zeilen
  Protected box.RECT, i, ok = #True, text$
  For i = 0 To AUIChart::ValueCount(chart) - 1
    AUI::ControlSetValue(chart, i) : Readout(@box)
    If box\left < 2 Or box\top < 2 Or box\right > w - 2 Or box\bottom > h - 2 Or Abs(box\bottom - box\top - rows * 18 - 6) > 1 Or box\right - box\left < 20 : ok = #False : text$ + Edges(@box) : EndIf
  Next
  Check(ok, name$, text$)
EndProcedure
Shown(7, 1, 600, 400, "", "") : CheckBox(600, 400, 2, "Kasten für eine Reihe") : Readout(@box) : wide1 = box\right - box\left : AUIChart::FormatSet(chart, 3, "Kilometer") : Readout(@box) : Check(Bool(box\right - box\left > wide1 + 40), "breiter für einen längeren Wert")
AUIChart::FormatSet(chart, -1, "") : AUIChart::LabelSet(chart, 6, "eine lange Beschriftung") : Readout(@box) : Check(Bool(box\right - box\left > wide1 + 60), "breiter für eine längere Beschriftung")
Shown(7, 3, 600, 400, "", "") : CheckBox(600, 400, 4, "Kasten für drei Reihen") : Readout(@box) : Check(Bool(Amount(box\left, box\top, box\right, box\bottom, #First) > 5 And Amount(box\left, box\top, box\right, box\bottom, #Second) > 5), "mit den Farben der Reihen")
Shown(5, 12, 600, 400, "Stelle ", "Reihe mit einem ziemlich langen Namen, der nirgends ganz hineinpasst ") : CheckBox(600, 400, 9, "Kasten für zwölf Reihen zeigt acht") : Readout(@box) : Check(Bool(box\right - box\left < 400), "und wird nicht breiter als nötig")
Shown(5, 2, 130, 200, "Stelle ", "Reihe mit einem ziemlich langen Namen ") : CheckBox(130, 200, 3, "Kasten in einem schmalen Diagramm") : Shown(5, 4, 400, 100, "", "") : CheckBox(400, 100, 4, "Kasten in einem niedrigen Diagramm") : Shown(5, 1, 400, 28, "", "") : Readout(@box) : CheckQuad(box\right, 0, "zu niedrig für einen Kasten")
Fresh(AUIChart::#Type_Pie, 0, 0) : AUI::ControlResize(chart, 0, 0, 270, 270) : For i = 1 To 5 : AUIChart::ValueAdd(chart, 0, i) : Next : AUI::ControlFocus(chart) : CheckBox(270, 270, 2, "Kasten im Kreis")

Shown(12, 1, 600, 400, "M", "") : AUI::ControlSetText(chart, "Titel") : SetFocus_(WindowID(0)) : Shot() : below = 400 - 8 - 18 + 6 : CheckQuad(Words(below, 396), 12, "alle Beschriftungen, wenn sie passen") : Check(Bool(Words(10, 26) = 1), "Titel")
Shown(50, 1, 600, 400, "Stelle ", "") : SetFocus_(WindowID(0)) : Shot() : n = Words(below, 396) : Check(Bool(n >= 7 And n <= 13), "sonst nur so viele, wie nebeneinander passen", " " + Str(n))
AUIChart::LabelSet(chart, 0, "eine sehr, sehr lange Beschriftung, die niemals in das Diagramm hineinpassen kann, auch nicht in ein großes") : Shot() : n = Words(below, 396) : Check(Bool(n >= 3 And n <= 5), "eine lange nimmt den anderen nicht alles", " " + Str(n))
Shown(100, 1, 600, 400, "", "") : SetFocus_(WindowID(0)) : Shot() : CheckQuad(Words(below, 396), 10, "Nummern 10, 20, 30 bis 100") : Shown(1, 1, 60, 200, "sehr lange Beschriftung", "") : SetFocus_(WindowID(0)) : Shot() : CheckQuad(Amount(60, 0, #Wide - 1, #High - 1, Ground), (#Wide - 60) * #High, "nichts ragt hinaus")

Fresh(AUIChart::#Type_Line, -100, 100) : x = PlotLeft : ok = #True : For y = PlotTop To PlotBottom : If Pixel(PlotRight - 3, y) <> Ground : If Words(y - 5, y + 5, 0, x - 3, 12) <> 1 : ok = #False : EndIf : EndIf : Next : Check(ok, "an jedem Strich steht eine Zahl") : CheckPixel(PlotRight - 5, PlaceY(0), #Ink, "die Nulllinie ist kräftiger") : Check(Bool(Pixel(PlotRight - 5, PlaceY(100)) <> #Ink), "als die anderen")
AUIChart::FormatSet(chart, -1, "Tonnen") : Measure() : Check(Bool(PlotLeft > x + 30), "die Einheit steht an der Achse") : AUI::ControlResize(chart, 0, 0, 100, 400) : Shot() : Check(Bool(Words(PlotTop, PlotTop, 0, 100, 3) = 1 And Pixel(12, PlotTop) <> Ground), "ist es zu schmal, fallen die Zahlen weg")
Fresh(AUIChart::#Type_Bar, 0, 10, 2) : y = PlotTop : Check(Bool(Amount(0, 0, 200, PlotTop - 6, #First) > 30 And Amount(0, 0, 200, PlotTop - 6, #Second) > 30), "Legende") : Fresh(AUIChart::#Type_Bar, 0, 10, 60) : below = PlotTop : Check(Bool(below > y + 10 And below < y + 25), "höchstens zwei Zeilen Legende") : Fresh(AUIChart::#Type_Bar, 0, 10, 90) : CheckQuad(PlotTop, below, "auch bei 90 Reihen")
AUI::ControlResize(chart, 0, 0, 600, 130) : Shot() : CheckQuad(Amount(0, 0, #Wide - 1, 60, #First), 0, "niedrig ohne Legende")

; Balken sind nur am Ende mit dem Wert gerundet
Fresh(AUIChart::#Type_Bar, -10, 10) : AUIChart::ValueAdd(chart, 0, 8) : AUIChart::ValueAdd(chart, 0, -8) : Shot()
For i = 0 To 1 : x = PlaceX(i, 2) : While Colored(x - 1, PlaceY(4 - i * 8), #First) : x - 1 : Wend : Column(PlaceX(i, 2), #First, @first, @last) : If i : Swap first, last : EndIf : Check(Bool(Colored(x, first, #First) = 0 And Colored(x, last - 1 + 2 * i, #First)), "Ecken von Balken " + Str(i)) : Next

; Kreis: eigene Farben, das neunte Stück neben dem ersten, viele winzige, Legende
Fresh(AUIChart::#Type_Pie, 0, 0) : AUI::ControlResize(chart, 0, 0, 270, 270) : For i = 1 To 9 : AUIChart::ValueAdd(chart, 0, 1) : Next : Shot() : CheckPixel(135 - Sin(Radian(20)) * 90, 135 - Cos(Radian(20)) * 90, $F2A600, "das neunte Stück unterscheidet sich vom ersten")
AUIChart::SeriesSetColor(chart, 0, RGBA(9, 8, 7, 100)) : Shot() : CheckPixel(135 + Sin(Radian(20)) * 90, 135 - Cos(Radian(20)) * 90, $090807, "eigene Farbe eines Stücks") : AUIChart::SeriesSetColor(chart, 300, 1) : CheckQuad(AUI::LastError(), 0, "auch weit hinten")
Dim many.d(4999) : For i = 0 To 4999 : many(i) = 1 : Next : AUIChart::SeriesSetValues(chart, 0, many()) : Shot() : n = 0 : For i = 0 To 359 : n + Bool(Pixel(135 + Sin(Radian(i)) * 90, 135 - Cos(Radian(i)) * 90) = Ground) : Next : CheckQuad(n, 0, "5.000 winzige Stücke ohne Lücken")
AUI::ControlSetValue(chart, 7) : Pump() : Clicks = 0 : Click(3, 3) : CheckEvents(0, 0, 0, "neben dem Kreis") : Fresh(AUIChart::#Type_Pie, 0, 0) : AUI::ControlResize(chart, 0, 0, 500, 200) : AUIChart::ValueAdd(chart, 0, 3) : AUIChart::ValueAdd(chart, 0, 1) : Shot() : Check(Bool(Amount(270, 0, 310, 199, #First) > 60 And Amount(270, 0, 310, 199, #Second) > 60), "Legende neben dem Kreis") : For i = 1 To 30 : AUIChart::ValueAdd(chart, 0, 1) : Next : Shot() : CheckQuad(Amount(270, 0, #Wide - 1, 8, Ground) + Amount(270, 192, #Wide - 1, 199, Ground), (#Wide - 270) * 17, "sie bleibt im Diagramm")

; Sonderfälle der Eingabe
Fresh(AUIChart::#Type_Line, 0, 0) : Clicks = 0 : Click(300, 200) : CheckEvents(0, 0, 0, "Klick ohne Werte") : AUI::ControlFocus(chart) : Key(#VK_RIGHT) : CheckEvents(0, 0, 0, "Taste ohne Werte") : For i = 1 To 5 : AUIChart::ValueAdd(chart, 0, i) : Next : AUI::ControlSetValue(chart, 2) : Pump()
Click(2, 200) : Click(500, 1) : Click(500, 398) : Click(#Wide - 2, 200) : CheckEvents(0, 0, 0, "Klick neben die Fläche") : Key(#VK_PRIOR) : CheckQuad(AUI::ControlGetValue(chart), 3, "Bild auf geht mindestens eins weiter") : AUIChart::FormatSet(chart, 99, "") : CheckText(AUIChart::ValueText(chart, 0), Local("1: 1,000000000000"), "höchstens zwölf Stellen")
other = AUIChart::Create(view, 0, 0, 9, 9, "", 99) : Check(Bool(AUIChart::SeriesAdd(other, "") = 1 And AUIChart::SeriesAdd(other, "") = 2), "unbekannte Art zählt wie Linie") : AUI::ObjectFree(other) : Pump() : Clicks = 0

; --- Aussehen ---

Fresh(AUIChart::#Type_Bar, 0, 10) : AUIChart::ValueAdd(chart, 0, 5) : AUIChart::SeriesSetColor(chart, 0, RGB(1, 2, 3)) : Shot() : CheckPixel(PlaceX(0, 1), PlaceY(3), $010203, "eigene Farbe") : AUIChart::SeriesSetColor(chart, 0, AUIChart::#Color_Auto) : Shot() : CheckPixel(PlaceX(0, 1), PlaceY(3), #First, "wieder die von AsmUI")
AUI::ThemeSet(AUI::#Theme_Dark) : Shot() : CheckPixel(PlaceX(0, 1), PlaceY(3), $338CED, "im dunklen Design") : AUI::ThemeSet(AUI::#Theme_Light)
Contrast\color[0] = 0 : Contrast\color[1] = RGB(255, 255, 255) : Contrast\color[2] = RGB(0, 255, 255) : Contrast\color[3] = 0 : Contrast\color[4] = RGB(0, 255, 0)
AUIChart::SeriesAdd(chart, "zwei") : AUIChart::ValueAdd(chart, 1, 5) : AUI::TestContrast(1, @Contrast) : SendMessage_(WindowID(0), #WM_SYSCOLORCHANGE, 0, 0) : SendMessage_(window, #WM_SYSCOLORCHANGE, 0, 0) : Pump() : Shot()
Check(AUI::ThemeHighContrast(), "hoher Kontrast ist an") : Check(Bool(Amount(0, 0, #Wide - 1, #High - 1, $00FFFF) > 500 And Amount(0, 0, #Wide - 1, #High - 1, $FFFFFF) > 500), "bei hohem Kontrast die Farben von Windows") : CheckQuad(Amount(0, 0, #Wide - 1, #High - 1, #First) + Amount(0, 0, #Wide - 1, #High - 1, #Second), 0, "und keine anderen") : AUI::ControlEnable(chart, 0) : Shot() : CheckQuad(Amount(0, 0, #Wide - 1, #High - 1, $00FFFF), 0, "gesperrt auch dort zu erkennen")
AUI::TestContrast(0, 0) : SendMessage_(WindowID(0), #WM_SYSCOLORCHANGE, 0, 0) : SendMessage_(window, #WM_SYSCOLORCHANGE, 0, 0) : Pump()

; --- Funktionen und Fehler ---

Fresh(AUIChart::#Type_Line, 0, 0, 0) : CheckQuad(AUIChart::ValueCount(chart), 0, "neu ist es leer") : CheckQuad(AUIChart::ValueAdd(chart, 0, 1), 0, "ohne Reihe") : CheckError(AUI::#ErrorCode_InvalidIndex, "ohne Reihe")
CheckQuad(AUIChart::SeriesAdd(chart, "a"), 1, "SeriesAdd") : CheckQuad(AUIChart::SeriesAdd(chart, ""), 2, "SeriesAdd, zweite") : CheckText(Str(AUIChart::ValueAdd(chart, 1, 5)) + Str(AUIChart::ValueAdd(chart, 1, Infinity())) + Str(AUIChart::ValueAdd(chart, 1, 2e300)), "123", "ValueAdd") : Check(Bool(IsNAN(AUIChart::ValueGet(chart, 1, 1)) And IsNAN(AUIChart::ValueGet(chart, 1, 2)) And IsNAN(AUIChart::ValueGet(chart, 0, 0))), "unendlich, zu groß und zu kurz sind leer") : CheckError(0, "das ist kein Fehler")
CheckQuad(AUIChart::ValueSet(chart, 0, 9, 7), 1, "ValueSet hinter dem Ende") : Check(Bool(AUIChart::ValueCount(chart) = 10 And AUIChart::ValueGet(chart, 0, 9) = 7 And IsNAN(AUIChart::ValueGet(chart, 0, 8))), "dazwischen ist leer") : CheckText(AUIChart::ValueText(chart, 0), "1: a leer; Reihe 2 5", "Reihe ohne Namen")
values(0) = 3 : values(1) = Infinity() : values(2) = 4 : CheckQuad(AUIChart::SeriesSetValues(chart, 0, values()), 1, "SeriesSetValues") : Check(Bool(AUIChart::ValueCount(chart) = 3 And AUIChart::ValueGet(chart, 0, 2) = 4 And IsNAN(AUIChart::ValueGet(chart, 0, 1))), "ersetzt alles")
AUI::ControlSetValue(chart, 2) : CheckQuad(AUIChart::Clear(chart), 1, "Clear") : Check(Bool(AUIChart::ValueCount(chart) = 0 And AUI::ControlGetValue(chart) = 0), "Clear entfernt alles") : AUIChart::SeriesAdd(chart, "") : AUIChart::ValueAdd(chart, 0, 1) : CheckText(AUIChart::ValueText(chart, 0), "1: 1", "auch die Beschriftung")
ok = #True
For i = 1 To 9
  Select i
    Case 1 : k = AUIChart::ValueSet(chart, 0, -1, 1) : Case 2 : k = AUIChart::ValueSet(chart, 0, 1 << 22, 1) : Case 3 : k = AUIChart::ValueSet(chart, 1, 0, 1) : Case 4 : k = AUIChart::ValueAdd(chart, -1, 1) : Case 5 : k = AUIChart::LabelSet(chart, -1, "") : Case 6 : k = Bool(AUIChart::ValueText(chart, 1) <> "")
    Case 7 : k = AUIChart::SeriesSetColor(chart, 1, 0) : Case 8 : k = AUIChart::SeriesSetValues(chart, 1, values()) : Case 9 : k = Bool(IsNAN(AUIChart::ValueGet(chart, 0, 1)) = 0)
  EndSelect
  If k Or AUI::LastError() <> AUI::#ErrorCode_InvalidIndex : ok = #False : EndIf
Next : Check(ok, "falsche Reihe und falsche Stelle")
other = AUIChart::Create(view, 0, 0, 9, 9, "", AUIChart::#Type_Pie) : AUIChart::SeriesAdd(other, "") : CheckQuad(AUIChart::SeriesAdd(other, ""), 0, "zweite Reihe im Kreis") : CheckError(AUI::#ErrorCode_WrongType, "zweite Reihe im Kreis") : CheckQuad(AUIChart::SeriesSetColor(other, 5, 255), 1, "Farbe eines Stücks") : CheckQuad(AUIChart::SeriesSetColor(other, -1, 255), 0, "Stück -1") : AUI::ObjectFree(other)
For n = 1 To 4
  Select n : Case 1 : handle = other : k = AUI::#ErrorCode_InvalidHandle : Case 2 : handle = AUI::CustomCreate(view, 0, 0, 9, 9, "", 0, @Foreign(), 4711) : k = AUI::#ErrorCode_WrongType : Case 3 : handle = AUI::CustomCreate(view, 0, 0, 9, 9, "", 0, @Foreign(), 0) : Case 4 : handle = AUI::LabelCreate(view, 0, 0, 9, 9, "", 0) : EndSelect
  text$ = StringField("freigegeben,fremdes Control,fremdes Control ohne Info,Label", n, ",")
  i = AUIChart::SeriesAdd(handle, "") + AUIChart::SeriesSetValues(handle, 0, values()) + AUIChart::SeriesSetColor(handle, 0, 0) + AUIChart::ValueAdd(handle, 0, 0) + AUIChart::ValueSet(handle, 0, 0, 0) + AUIChart::ValueCount(handle) + AUIChart::LabelSet(handle, 0, "") + AUIChart::RangeSet(handle, 0, 1) + AUIChart::FormatSet(handle, 0, "") + AUIChart::Clear(handle) + Len(AUIChart::ValueText(handle, 0)) + Bool(IsNAN(AUIChart::ValueGet(handle, 0, 0)) = 0)
  CheckQuad(i, 0, text$) : CheckError(k, text$)
Next
CheckQuad(AUIChart::Create(4711, 0, 0, 9, 9, "", 0), 0, "Create ohne View") : CheckError(AUI::#ErrorCode_InvalidHandle, "Create ohne View")
WaitThread(CreateThread(@ForeignThread(), 0)) : CheckQuad(ThreadResult, 0, "anderer Thread")

; --- Zufall: Das Modell merkt sich die Werte, gezeichnet wird in jeder Größe ---

ok = #True
For n = 0 To 2
  Fresh(n, 0, 0, 1 + 2 * Bool(n < 2)) : Dim length(2)
  For i = 1 To 1500
    k = Random(2) : If n = 2 : k = 0 : EndIf
    Select Random(9)
      Case 0 To 3 : value = Noise(Pow(10, Random(20) - 10)) : If length(k) < 100 : AUIChart::ValueAdd(chart, k, value) : model(k, length(k)) = value : length(k) + 1 : EndIf
      Case 4 : x = Random(99) : AUIChart::ValueSet(chart, k, x, -5) : For y = length(k) To x : model(k, y) = NaN() : Next : model(k, x) = -5 : If x >= length(k) : length(k) = x + 1 : EndIf
      Case 5 : AUI::ControlResize(chart, 0, 0, Random(600) - 50, Random(400) - 50)
      Case 6 : AUIChart::RangeSet(chart, Noise(100), Noise(100)) : AUIChart::FormatSet(chart, Random(20) - 3, StringField(",%,Stück", Random(2) + 1, ","))
      Case 7 : AUIChart::LabelSet(chart, Random(99), Space(Random(3)) + StringField("a,Müller,sehr lange Beschriftung einer einzigen Stelle", Random(2) + 1, ",")) : AUI::ControlSetText(chart, StringField(",Titel", Random(1) + 1, ","))
      Case 8 : Mouse(view, #WM_MOUSEMOVE, Random(599), Random(399)) : AUI::ControlSetValue(chart, Random(99))
      Case 9 : UpdateWindow_(window)
    EndSelect
  Next
  For k = 0 To 2 * Bool(n < 2) : For x = 0 To length(k) - 1 : value = AUIChart::ValueGet(chart, k, x) : If IsNAN(value) <> IsNAN(model(k, x)) Or (IsNAN(value) = 0 And value <> model(k, x)) : ok = #False : EndIf : Next : Next
Next : Check(ok, "4.500 zufällige Aufrufe, alle Werte stimmen")

; --- Speichermangel und Freigabe ---

For n = 0 To 2
  Fresh(n, 0, 0) : AUI::ControlSetText(chart, "Titel") : For i = 1 To 5 : AUIChart::ValueAdd(chart, 0, i) : Next : Shot() : k = 0 : For i = 0 To #Wide * #High - 1 : k = (k * 31 + PeekL(*Image + i * 4) & $FFFFFF) & $FFFFFFFF : Next
  For i = 1 To 400 : AUI::TestFailAlloc(i) : AUI::CustomRedraw(chart) : UpdateWindow_(window) : If AUI::TestFailAlloc(0) : Break : EndIf : Next
  AUI::CustomRedraw(chart) : Shot() : y = 0 : For x = 0 To #Wide * #High - 1 : y = (y * 31 + PeekL(*Image + x * 4) & $FFFFFF) & $FFFFFFFF : Next : Check(Bool(i > 10 And i < 400 And y = k), "Speichermangel an jeder Stelle, danach stimmt das Bild", " " + Str(i))
Next
For i = 1 To 1000 : other = AUIChart::Create(view, 0, 0, 50, 50, "x", i % 3) : AUIChart::SeriesAdd(other, "") : AUIChart::ValueAdd(other, 0, i) : AUI::ObjectFree(other) : Next : CheckQuad(AUIChart::ValueCount(other), 0, "1.000-mal anlegen und freigeben")
AUIChart::Create(view, 0, 0, 50, 50, "bleibt", 0) : CheckQuad(AUI::Shutdown(), 0, "keine Lecks") : CheckQuad(AUIChart::ValueCount(chart), 0, "nach Shutdown") : CheckError(AUI::#ErrorCode_NotInitialized, "nach Shutdown")
TestEnd()
