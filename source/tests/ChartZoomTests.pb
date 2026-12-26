; ChartZoomTests.pb - prüft gestapelte und waagerechte Balken, Zeitachse und Ausschnitt von Diagrammen
;
; Wie in ChartTests.pb rechnet der Test selbst aus, wo etwas liegen muss, und liest die Fläche aus dem Bild. Ein Ausschnitt
; muss außerdem genauso aussehen wie ein Diagramm, das nur diese Stellen hat.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Chart.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"
XIncludeFile "Chart.pbi"

#Colors$ = "$257DE0,$F47230,$00B894,$F2A600"
#Start = 1798761600 ; 1. Januar 2027

Global Across, Fine = 96 ; Balken liegen waagerecht, DPI

Procedure Tone(index) : ProcedureReturn Val(StringField(#Colors$, index + 1, ",")) : EndProcedure

; Welche Reihe liegt hier? -1 = keine. along = entlang der Stellen, at = entlang der Werte
Procedure Owner(along, at)
  Protected k, x = along, y = at
  If Across : x = at : y = along : EndIf
  For k = 0 To 3 : If Colored(x, y, Tone(k)) : ProcedureReturn k : EndIf : Next
  ProcedureReturn -1
EndProcedure

; Fläche eines Diagramms mit waagerechten Balken, das nur leere Werte hat: ihre Striche stehen senkrecht
Procedure MeasureAcross()
  Protected x, y, full
  Shot() : Grid = 0
  For x = 0 To #Wide - 1 - Round(6.0 * Fine / 96, #PB_Round_Up) ; am Rand steht vielleicht die Anzeige des Ausschnitts
    full = 1 : For y = 120 To 300 : If Pixel(x, y) = Ground : full = 0 : Break : EndIf : Next
    If full : If Grid = 0 : PlotLeft = x : EndIf : Grid + 1 : PlotRight = x : EndIf
  Next
  y = 120 : While y > 0 And Pixel(PlotLeft, y - 1) <> Ground : y - 1 : Wend : PlotTop = y
  y = 300 : While y < #High - 1 And Pixel(PlotLeft, y + 1) <> Ground : y + 1 : Wend : PlotBottom = y + 1
EndProcedure

; Neues Diagramm mit count leeren Stellen, die Fläche ist danach bekannt
Procedure Begin(type, count, from.d, till.d, series = 1, dpi = 96)
  Protected i, k, Dim none.d(count - 1)
  Fine = dpi : Across = Bool(type = AUIChart::#Type_BarHorizontal Or type = AUIChart::#Type_BarHorizontalStacked)
  Fresh(type, from, till, series, dpi)
  For i = 0 To count - 1 : none(i) = NaN() : Next
  For k = 0 To series - 1 : AUIChart::SeriesSetValues(chart, k, none()) : Next
  If Across : MeasureAcross() : EndIf
EndProcedure

Procedure.d Along(share.d) ; 0 = Anfang der Achse der Stellen, 1 = Ende
  If Across : ProcedureReturn PlotTop + share * (PlotBottom - PlotTop) : EndIf
  ProcedureReturn PlotLeft + share * (PlotRight - PlotLeft)
EndProcedure

Procedure.d ValuePlace(value.d)
  If Across : ProcedureReturn PlotLeft + (value - AxisFrom) / (AxisTill - AxisFrom) * (PlotRight - PlotLeft) : EndIf
  ProcedureReturn PlaceY(value)
EndProcedure

; Gestapelt: Auf der Mitte jeder Stelle gehört jedes Pixel der richtigen Reihe. timed: Stellen in ungleichen Abständen,
; zoom: ein zufälliger Ausschnitt
Procedure TestStacks(type, count, series, dpi, timed, zoom, name$)
  Protected i, k, at, best, near, bad$, seen, up.d, down.d, low.d, high.d, value.d, first.d, last.d, start.d, stop.d, gap.d, place.d, share.d, one, two
  Protected Dim value.d(series - 1, count - 1), Dim time.d(count - 1)
  Begin(type, count, -100, 100, series, dpi)
  first = 0 : last = count
  If timed
    gap = 1e99 : place = #Start
    For i = 0 To count - 1 : value = 3600 + Random(7200) : place + value : time(i) = place : If i And value < gap : gap = value : EndIf : Next
    first = time(0) - gap / 2 : last = time(count - 1) + gap / 2
    AUIChart::TimeSetValues(chart, time())
  EndIf
  start = first : stop = last
  If zoom
    start = first + (last - first) * Random(600) / 1000 : stop = start + (last - first) * (100 + Random(300)) / 1000
    AUIChart::ZoomSet(chart, start, stop - Bool(timed = 0))
    Check(Bool(Abs(AUIChart::ZoomFrom(chart) - start) < 1e-3 And Abs(AUIChart::ZoomTill(chart) + Bool(timed = 0) - stop) < 1e-3), name$ + ", Ausschnitt")
  EndIf
  If Across : MeasureAcross() : EndIf ; Zeiten sind breiter als Nummern
  For i = 0 To count - 1 : For k = 0 To series - 1
    value(k, i) = Noise(99.0 / series) : If Random(5) = 0 : value(k, i) = NaN() : EndIf
    AUIChart::ValueSet(chart, k, i, value(k, i))
  Next : Next
  Shot()
  For i = 0 To count - 1
    place = i + 0.5 : If timed : place = time(i) : EndIf
    share = (place - start) / (stop - start) : If share < 0.01 Or share > 0.99 : Continue : EndIf
    seen + 1
    one = Round(ValuePlace(-100), #PB_Round_Nearest) : two = Round(ValuePlace(100), #PB_Round_Nearest) : If one > two : Swap one, two : EndIf
    For at = one To two
      best = -1 : near = 0 : up = 0 : down = 0
      For k = 0 To series - 1
        value = value(k, i) : If IsNAN(value) : Continue : EndIf
        If value > 0 : low = ValuePlace(up) : up + value : high = ValuePlace(up) : Else : low = ValuePlace(down) : down + value : high = ValuePlace(down) : EndIf
        If low > high : Swap low, high : EndIf
        If Abs(at - low) < 2.5 Or Abs(at - high) < 2.5 : near = 1 : EndIf ; Kante und Fuge
        If at > low And at < high : best = k : EndIf
      Next
      If near = 0 And Owner(Along(share), at) <> best : bad$ + " " + Str(i) + "@" + Str(at) + ":" + Str(Owner(Along(share), at)) + "/" + Str(best) : EndIf
    Next
  Next
  Check(Bool(bad$ = "" And seen), name$, ": " + Str(seen) + " Stellen," + Left(bad$, 300))
EndProcedure

; Waagerecht nebeneinander: Reihenfolge, Lage und Länge jedes Balkens
Procedure TestAcross(count, series, dpi, name$)
  Protected i, k, at, along, from, till, first, last, before, bad$, zero, low.d, high.d, Dim value.d(series - 1, count - 1)
  Begin(AUIChart::#Type_BarHorizontal, count, -100, 100, series, dpi) : zero = ValuePlace(0)
  For i = 0 To count - 1 : For k = 0 To series - 1
    value(k, i) = Noise(95) : If Random(6) = 0 : value(k, i) = NaN() : ElseIf Abs(value(k, i)) < 3 : value(k, i) = 9 : EndIf
    AUIChart::ValueSet(chart, k, i, value(k, i))
  Next : Next
  Shot()
  For i = 0 To count - 1
    before = -1
    For k = 0 To series - 1
      from = -1
      For along = Round(Along(i / count), #PB_Round_Nearest) To Round(Along((i + 1) / count), #PB_Round_Nearest) - 1
        If Owner(along, zero - 2) = k Or Owner(along, zero + 2) = k : If from < 0 : from = along : EndIf : till = along : EndIf
      Next
      If IsNAN(value(k, i)) : If from >= 0 : bad$ + " " + Str(i) + "/" + Str(k) + " sollte leer sein" : EndIf : Continue : EndIf
      If from <= before : bad$ + " " + Str(i) + "/" + Str(k) + " fehlt oder steht falsch" : Continue : EndIf
      before = till : first = -1 : along = (from + till) / 2
      For at = PlotLeft To PlotRight : If Owner(along, at) = k : If first < 0 : first = at : EndIf : last = at : EndIf : Next
      low = zero : high = ValuePlace(value(k, i)) : If low > high : Swap low, high : EndIf
      If Abs(first - low) > 2 Or Abs(last - high) > 2 : bad$ + " " + Str(i) + "/" + Str(k) + " von " + Str(first) + " bis " + Str(last) + " statt " + StrD(low, 1) + " bis " + StrD(high, 1) : EndIf
      If series = 1 And Abs((from + till + 1) / 2.0 - Along((i + 0.5) / count)) > 1.5 : bad$ + " " + Str(i) + " nicht mittig" : EndIf
    Next
  Next
  Check(Bool(bad$ = ""), name$, ":" + Left(bad$, 300))
EndProcedure

; Linie: Sie geht durch jeden Wert und gerade dazwischen, auch zu den Nachbarn außerhalb des Ausschnitts
Procedure TestPath(count, timed, zoom, dpi, name$)
  Protected i, part, bad$, seen, x.d, y.d, place.d, before.d, start.d, stop.d, first.d, last.d, Dim value.d(count - 1), Dim time.d(count - 1)
  Begin(AUIChart::#Type_Line, count, 0, 10, 1, dpi)
  For i = 0 To count - 1
    value(i) = 5 + Noise(4.5) : place + 0.001 + Random(1000) * Pow(10, Random(3) - 3) : time(i) = i + 0.5 : If timed : time(i) = #Start + place : EndIf
  Next
  If timed = 2 : Swap time(count / 2), time(count / 2 + 1) : EndIf ; die Zeit springt zurück
  AUIChart::SeriesSetValues(chart, 0, value()) : first = 0 : last = count
  If timed : AUIChart::TimeSetValues(chart, time()) : first = time(0) : last = time(count - 1) : EndIf
  start = first : stop = last
  If zoom
    start = first + (last - first) * Random(700) / 1000 : stop = start + (last - first) / zoom : If stop > last : start - stop + last : stop = last : EndIf
    If timed = 0 And stop - start < 1 : stop = start + 1 : EndIf
    AUIChart::ZoomSet(chart, start, stop - Bool(timed = 0)) : start = AUIChart::ZoomFrom(chart)
  EndIf
  Shot()
  For i = 0 To count - 2 : For part = 0 To 40
    place = time(i) + (time(i + 1) - time(i)) * part / 40.0 : x = Along((place - start) / (stop - start)) : y = PlaceY(value(i) + (value(i + 1) - value(i)) * part / 40.0)
    If x < PlotLeft + 2 Or x > PlotRight - 3 : Continue : EndIf
    seen + 1 : If Amount(x - 2, y - 2, x + 2, y + 2, #First) = 0 : bad$ + " " + Str(i) + "." + Str(part) : EndIf
  Next : Next
  Check(Bool(bad$ = "" And seen > 5), name$, ": " + Str(seen) + " Punkte," + Left(bad$, 300))
EndProcedure

; Ein Ausschnitt sieht in der Fläche genauso aus wie ein Diagramm, das nur diese Stellen hat
Procedure TestSame(type, count, from, till, series, timed, name$)
  Protected i, k, x, y, different, painted, *copy = AllocateMemory(#Wide * #High * 4), Dim value.d(series - 1, count - 1), Dim part.d(till - from), Dim all.d(count - 1), Dim time.d(count - 1), Dim some.d(till - from), place.d, room
  For i = 0 To count - 1
    place + 60 : If i > from And i <= till : place + 60 * Random(3) : EndIf : time(i) = #Start + place
    For k = 0 To series - 1 : value(k, i) = Noise(95.0 / series) : If Random(8) = 0 Or i = from - 1 Or i = till + 1 : value(k, i) = NaN() : EndIf : Next
  Next
  For i = from To till : some(i - from) = time(i) : Next
  For room = 0 To 1
    Begin(type, count * (1 - room) + (till - from + 1) * room, -100, 100, series)
    For k = 0 To series - 1
      For i = 0 To count - 1 : all(i) = value(k, i) : If i >= from And i <= till : part(i - from) = value(k, i) : EndIf : Next
      If room : AUIChart::SeriesSetValues(chart, k, part()) : Else : AUIChart::SeriesSetValues(chart, k, all()) : EndIf
    Next
    ; Sonst wären die Nummern links verschieden breit
    If Across : AUIChart::LabelSet(chart, from * (1 - room), "x") : For i = 0 To till - from : AUIChart::LabelSet(chart, i + from * (1 - room), "x") : Next : EndIf
    If timed : If room : AUIChart::TimeSetValues(chart, some()) : Else : AUIChart::TimeSetValues(chart, time()) : EndIf : EndIf
    If room = 0 : If timed : AUIChart::ZoomSet(chart, time(from) - 30 * Bool(type), time(till) + 30 * Bool(type)) : Else : AUIChart::ZoomSet(chart, from, till) : EndIf : EndIf
    Shot() : If room = 0 : CopyMemory(*Image, *copy, #Wide * #High * 4) : EndIf
  Next
  ; Bei sehr vielen Werten je Einheit gehören die Nachbarn des Ausschnitts zur ersten und letzten Gruppe, das verschiebt die Grenzen
  ; Am Rand darf eine Linie enden, wo sie im Ausschnitt weitergeht
  For y = PlotTop To PlotBottom : For x = PlotLeft + 6 To PlotRight - 6
    If Pixel(x, y) <> PeekL(*copy + (y * #Wide + x) * 4) & $FFFFFF : different + 1 : EndIf : painted + Colored(x, y, #First)
  Next : Next
  Check(Bool(different <= painted / 200 * Bool(type = 0 And count > 60000 And timed = 0) And painted > 100), name$, ": " + Str(different) + " Pixel anders, " + Str(painted) + " gemalt") : FreeMemory(*copy)
EndProcedure

; Schriftzüge in einem Streifen: ihre Mitten in center(). turn: Der Streifen läuft senkrecht. Ausgabe: ihre Zahl
Procedure Writing(from, till, low, high, gap, turn, Array center.d(1))
  Protected a, b, found, count, blank = 1000, first, last
  Dim center(400)
  For a = from To till
    found = 0 : For b = low To high : If turn : found | Bool(Pixel(b, a) <> Ground) : Else : found | Bool(Pixel(a, b) <> Ground) : EndIf : Next
    If found
      If blank >= gap : If count : center(count - 1) = (first + last + 1) / 2.0 : EndIf : count + 1 : first = a : EndIf
      last = a : blank = 0
    Else
      blank + 1
    EndIf
  Next
  If count : center(count - 1) = (first + last + 1) / 2.0 : EndIf
  ProcedureReturn count
EndProcedure

; Beschriftung im Ausschnitt: Bei Nummern steht unter jeder nur ein Vielfaches von every, und zwar in der Mitte ihrer Stelle
Procedure TestNumbers(type, from, till, name$)
  Protected i, count, every, number.d, bad$, low, high, Dim center.d(0), after = Bool(type = AUIChart::#Type_Bar)
  Begin(type, 100, 0, 100) : AUIChart::ZoomSet(chart, from, till) : Shot()
  If after : low = PlotBottom + 8 : high = PlotBottom + 20 : count = Writing(0, #Wide - 1, low, high, 7, #False, center()) : Else : count = Writing(PlotTop, PlotBottom - 1, 8, PlotLeft - 8, 4, #True, center()) : EndIf
  For i = 1 To count - 2 ; am Rand rückt die Schrift ins Bild
    number = from + (center(i) - Along(0)) / (Along(1) - Along(0)) * (till + 1 - from) + 0.5
    If i = 1 : every = Round((center(count - 2) - center(1)) / (Along(1) - Along(0)) * (till + 1 - from) / (count - 3), #PB_Round_Nearest) : EndIf
    If Abs(number - Round(number / every, #PB_Round_Nearest) * every) * (Along(1) - Along(0)) / (till + 1 - from) > 3 : bad$ + " " + StrD(number, 2) : EndIf
  Next
  Check(Bool(count > 4 And (every = 1 Or every = 2 Or every = 5 Or every = 10 Or every = 20) And bad$ = ""), name$, ": " + Str(count) + " Nummern, jede " + Str(every) + "." + bad$)
EndProcedure

; Eigene Texte und Nummern: Der Ausschnitt sieht samt Beschriftung aus wie ein Diagramm nur mit diesen Stellen
Procedure TestLabels(type, own, name$)
  Protected i, n, x, y, different, *copy = AllocateMemory(#Wide * #High * 4)
  For n = 0 To 1
    Begin(type, 100 - 92 * n, 0, 100)
    For i = 0 To 99 - 92 * n
      If own : AUIChart::LabelSet(chart, i, "Ort " + Str(i + 40 * n)) : ElseIf n : AUIChart::LabelSet(chart, i, Str(i + 41)) : EndIf
      AUIChart::ValueSet(chart, 0, i, Mod(i + 40 * n, 100))
    Next
    If n = 0 : AUIChart::ZoomSet(chart, 40, 47) : EndIf
    Shot() : If n = 0 : CopyMemory(*Image, *copy, #Wide * #High * 4) : EndIf
  Next
  For y = 0 To #High - 7 : For x = 0 To #Wide - 7 : different + Bool(Pixel(x, y) <> PeekL(*copy + (y * #Wide + x) * 4) & $FFFFFF) : Next : Next
  CheckQuad(different, 0, name$) : FreeMemory(*copy)
EndProcedure

; Striche der Zeitachse: gleichmäßig bei runden Zeiten und nicht zu dicht
Procedure TestTimes(start.d, span.d, name$, type = 0)
  Protected x, y, count, i, ok, apart.d, best.d, Dim tick(400), time.d, offset.d, unit.d, text$, off.d, words, Dim center.d(0), k
  Begin(type, 2, 0, 10) : AUIChart::TimeSet(chart, 0, start) : AUIChart::TimeSet(chart, 1, start + span) : AUIChart::ZoomSet(chart, start, start + span) : If Across : MeasureAcross() : EndIf
  AUIChart::ValueSet(chart, 0, 0, 5) : AUIChart::ValueSet(chart, 0, 1, 5) : Shot()
  y = PlotBottom + 3 : unit = span / (Along(1) - Along(0)) ; Zeit je Pixel
  For x = Along(0) - 1 To Along(1) + 1
    If Across : If Pixel(PlotLeft - 3, x) = #Ink And Pixel(PlotLeft - 2, x) = #Ink : tick(count) = x : count + 1 : EndIf : Continue : EndIf
    If x < #Wide And Pixel(x, y) = #Ink And Pixel(x, y - 1) = #Ink : tick(count) = x : count + 1 : EndIf
  Next
  text$ = Str(count) + " Striche"
  If count < 2 Or count > 20 : Check(#False, name$, ": " + text$) : ProcedureReturn : EndIf
  apart = (tick(count - 1) - tick(0)) * unit / (count - 1)
  ; Ab einem Monat zählt nur, ob an jedem Strich ein Monat beginnt
  ok = #True
  If apart > 25 * 86400
    For i = 0 To count - 1
      time = start + (tick(i) - Along(0)) * unit : off = time + 15 * 86400
      off = Date(Year(off), Month(off), 1, 0, 0, 0) : If apart > 300 * 86400 : off = Date(Year(time + 182 * 86400), 1, 1, 0, 0, 0) : EndIf
      If Abs(off - time) > unit * 1.6 Or (apart > 80 * 86400 And (Month(off) - 1) % 3) : ok = #False : text$ + " " + StrD((off - time) / unit, 1) : EndIf
    Next
  Else
    best = 1e99
    For i = 1 To 28
      time = ValD(StringField("0.001,0.002,0.005,0.01,0.02,0.05,0.1,0.2,0.5,1,2,5,10,15,30,60,120,300,600,900,1800,3600,7200,10800,21600,43200,86400,172800", i, ","))
      If Abs(time - apart) < Abs(best - apart) : best = time : EndIf
    Next
    If apart > 4 * 86400 : best = 604800 : offset = 345600 : If apart > 10 * 86400 : best = 1209600 : EndIf : EndIf
    If Abs(best - apart) > 2 * unit / (count - 1) + 1e-9 : ok = #False : text$ + ", Abstand " + StrD(apart, 4) : EndIf
    For i = 0 To count - 1
      time = start + (tick(i) - Along(0)) * unit - offset : off = Abs(time - Round(time / best, #PB_Round_Nearest) * best) / unit
      If off > 1.6 : ok = #False : text$ + " " + StrD(off, 1) : EndIf
    Next
  EndIf
  Check(ok, name$, ": " + text$)
  If Across : words = Writing(0, #High - 1, 0, PlotLeft - 6, 4, #True, center()) : Else : words = Writing(0, #Wide - 1, PlotBottom + 8, PlotBottom + 20, 9, #False, center()) : EndIf
  ok = #True : text$ = Str(words) + " Texte"
  For i = 0 To count - 1
    If tick(i) < Along(0) + 40 Or tick(i) > Along(1) - 40 : Continue : EndIf ; dort rückt die Schrift ins Bild
    k = 0 : For x = 0 To words - 1 : If Abs(center(x) - tick(i)) < 3 : k = 1 : EndIf : Next : If k = 0 : ok = #False : text$ + " " + Str(tick(i)) : EndIf
  Next
  Check(ok, name$ + ", an jedem steht seine Zeit", ": " + text$)
EndProcedure

Procedure CheckZoom(from.d, till.d, name$, limit.d = 1e-6)
  Check(Bool(Abs(AUIChart::ZoomFrom(chart) - from) <= limit And Abs(AUIChart::ZoomTill(chart) - till) <= limit), name$, ": " + StrD(AUIChart::ZoomFrom(chart), 4) + " bis " + StrD(AUIChart::ZoomTill(chart), 4) + " statt " + StrD(from, 4) + " bis " + StrD(till, 4))
EndProcedure

Define i, k, n, x, y, ok, type, text$, value.d, from.d, till.d, before.d, handle, other, area, count, Dim values.d(0), Dim times.d(0), first, last, start, *copy
RandomSeed(22)
AUI::Init() : OpenTestWindow(0, #W, #H)
Ground = AUI::ThemeBackground() : Ground = Red(Ground) << 16 | Green(Ground) << 8 | Blue(Ground)

; --- Gestapelt und waagerecht ---

For i = 1 To 4
  TestStacks(AUIChart::#Type_BarStacked, 1 + Random(20), 1 + Random(3), 96, 0, 0, "gestapelt " + Str(i)) : TestStacks(AUIChart::#Type_BarHorizontalStacked, 1 + Random(15), 1 + Random(3), 96, 0, 0, "waagerecht gestapelt " + Str(i))
  TestAcross(1 + Random(9), 1 + Random(2), 96, "waagerecht " + Str(i)) : TestAcross(1 + Random(25), 1, 96, "waagerecht, eine Reihe " + Str(i))
  TestStacks(AUIChart::#Type_BarStacked, 20 + Random(20), 3, 96, 0, 1, "gestapelt mit Zoom " + Str(i)) : TestStacks(AUIChart::#Type_BarHorizontalStacked, 20 + Random(20), 3, 96, 0, 1, "waagerecht gestapelt mit Zoom " + Str(i))
  TestStacks(AUIChart::#Type_BarStacked, 5 + Random(15), 3, 96, 1, 0, "gestapelt auf Zeitachse " + Str(i)) : TestStacks(AUIChart::#Type_BarStacked, 20 + Random(20), 3, 96, 1, 1, "gestapelt auf Zeitachse mit Zoom " + Str(i))
  TestStacks(AUIChart::#Type_BarHorizontalStacked, 5 + Random(10), 3, 96, 1, 0, "waagerecht gestapelt auf Zeitachse " + Str(i)) : TestStacks(AUIChart::#Type_BarHorizontalStacked, 20 + Random(20), 3, 96, 1, 1, "waagerecht gestapelt auf Zeitachse mit Zoom " + Str(i))
Next
TestStacks(AUIChart::#Type_BarStacked, 8, 3, 144, 0, 0, "gestapelt bei 150 %") : TestStacks(AUIChart::#Type_BarHorizontalStacked, 8, 3, 192, 0, 1, "waagerecht gestapelt bei 200 %") : TestAcross(6, 2, 144, "waagerecht bei 150 %") : TestStacks(AUIChart::#Type_Bar, 25, 1, 96, 1, 0, "Balken auf Zeitachse") : TestStacks(AUIChart::#Type_Bar, 40, 1, 144, 1, 1, "Balken auf Zeitachse mit Zoom bei 150 %")
TestStacks(AUIChart::#Type_BarHorizontal, 15, 1, 96, 1, 0, "waagerecht auf Zeitachse") : TestStacks(AUIChart::#Type_BarHorizontal, 40, 1, 144, 1, 1, "waagerecht auf Zeitachse mit Zoom bei 150 %")

; Ohne festen Bereich reicht die Achse bis zur Summe
Begin(AUIChart::#Type_BarStacked, 1, 0, 0, 3) : AUIChart::ValueSet(chart, 0, 0, 30) : AUIChart::ValueSet(chart, 1, 0, 45) : AUIChart::ValueSet(chart, 2, 0, -15) : Shot() : AUIChart::RangeSet(chart, -20, 80)
*copy = AllocateMemory(#Wide * #High * 4) : CopyMemory(*Image, *copy, #Wide * #High * 4) : Shot() : Check(CompareMemory(*Image, *copy, #Wide * #High * 4), "Achse reicht von Summe zu Summe")
; Lauter Nullen sind zu sehen, leer nicht
For type = 3 To 5 Step 2 : Begin(type, 2, 0, 10, 2) : AUIChart::ValueSet(chart, 0, 0, 0) : Shot() : x = 0 : y = 0 : For i = -2 To 2 : x + Bool(Owner(Along(0.25), ValuePlace(0) + i) >= 0) : y + Bool(Owner(Along(0.75), ValuePlace(0) + i) >= 0) : Next : Check(Bool(x > 0 And y = 0), "Null und leer im Stapel, Art " + Str(type)) : Next
; Viel mehr Stellen als Pixel: Der höchste und der tiefste Stapel bleiben, mit ihrer Aufteilung
For type = 3 To 5 Step 2
  Begin(type, 60000, -100, 100, 2) : Dim values(59999) : For i = 0 To 59999 : values(i) = 10 : Next : values(20000) = 40 : values(40000) = -30 : AUIChart::SeriesSetValues(chart, 0, values()) : For i = 0 To 59999 : values(i) = 5 : Next : values(20000) = 40 : values(40000) = -50 : AUIChart::SeriesSetValues(chart, 1, values()) : Shot()
  k = 0 : For i = -1 To 1 : If Owner(Along(1 / 3) + i, ValuePlace(20)) = 0 And Owner(Along(1 / 3) + i, ValuePlace(60)) = 1 And Owner(Along(2 / 3) + i, ValuePlace(-15)) = 0 : k | 1 : EndIf : If Owner(Along(2 / 3) + i, ValuePlace(-60)) = 1 : k | 2 : EndIf : Next : Check(Bool(k & 2 Or k & 1), "Spitzen in 60.000 Stapeln, Art " + Str(type), " " + Str(k))
  ok = #True : For i = 1 To 9 : If i % 3 And (Owner(Along(i / 10), ValuePlace(5)) <> 0 Or Owner(Along(i / 10), ValuePlace(12.5)) <> 1 Or Owner(Along(i / 10), ValuePlace(20)) >= 0) : ok = #False : EndIf : Next : Check(ok, "Aufteilung dazwischen, Art " + Str(type))
Next

; Nummern, Texte und Zahlen an den Achsen
For type = 1 To 4 Step 3
  TestNumbers(type, 0, 99, "Nummern, Art " + Str(type)) : TestNumbers(type, 23, 78, "Nummern im Ausschnitt, Art " + Str(type)) : TestNumbers(type, 31, 52, "Nummern im kleinen Ausschnitt, Art " + Str(type)) : If type = 1 : TestLabels(type, 0, "Nummern gehören zu ihrer Stelle") : EndIf : TestLabels(type, 1, "Texte gehören zu ihrer Stelle, Art " + Str(type))
  ; Balken, die nur halb im Ausschnitt liegen, sind halb zu sehen
  Begin(type, 100, 0, 100) : For i = 0 To 99 : AUIChart::ValueSet(chart, 0, i, 50) : Next : AUIChart::ZoomSet(chart, 40.5, 48.5) : Shot() : Check(Bool(Owner(Along(0) + 5, ValuePlace(20)) = 0 And Owner(Along(0) + 20, ValuePlace(20)) < 0 And Owner(Along(1) - 5, ValuePlace(20)) = 0 And Owner(Along(1) - 20, ValuePlace(20)) < 0), "halbe Balken am Rand, Art " + Str(type)) : CheckQuad(Amount(0, 0, PlotLeft - 1, #High - 1, #First) + Amount(PlotRight + 1, 0, #Wide - 1, #High - 1, #First), 0, "sie bleiben in der Fläche, Art " + Str(type))
Next
Dim places.d(0) : Begin(4, 60, 0, 100) : For i = 0 To 59 : AUIChart::LabelSet(chart, i, "Ort") : Next : Shot() : n = Writing(PlotTop, PlotBottom - 1, 8, 24, 3, #True, places()) : Check(Bool(n >= 12 And n <= 24), "Texte links überdecken sich nicht", " " + Str(n))
For i = 1 To 5 : Begin(4, 3, 0, ValD(StringField("100,7,1000000,0.003,55", i, ","))) : AUIChart::FormatSet(chart, -1, StringField(",Tonnen,Kilometer,kg,€", i, ",")) : MeasureAcross() : n = Writing(0, #Wide - 1, PlotBottom + 6, PlotBottom + 20, 9, #False, places()) : Check(Bool(n >= 3 And n <= Grid And n >= Grid - 1), "Zahlen unter der Fläche " + Str(i), " " + Str(n) + " bei " + Str(Grid) + " Strichen") : Next

; --- Zeitachse und Ausschnitt ---

For i = 1 To 4
  TestPath(5 + Random(10), 1, 0, 96, "Linie auf Zeitachse " + Str(i)) : TestPath(8 + Random(20), 1, 2 + Random(5), 96, "Linie auf Zeitachse mit Zoom " + Str(i)) : TestPath(8 + Random(20), 0, 2 + Random(5), 96, "Linie mit Zoom " + Str(i)) : TestPath(6 + Random(10), 2, 0, 96, "Zeit springt zurück " + Str(i))
  TestSame(AUIChart::#Type_Line, 60, 10, 30 + i, 2, 0, "Ausschnitt gleich, Linien " + Str(i)) : TestSame(AUIChart::#Type_Line, 60, 10, 30 + i, 2, 1, "Ausschnitt gleich, Linien mit Zeit " + Str(i))
Next
TestPath(12, 1, 3, 144, "Linie auf Zeitachse mit Zoom bei 150 %") : TestPath(20, 0, 20, 96, "eine einzige Stelle im Bild")
For type = 1 To 5
  If type = 2 : Continue : EndIf
  TestSame(type, 90, 0, 24, 3, 0, "Ausschnitt gleich am Anfang, Art " + Str(type)) : TestSame(type, 90, 60, 89, 2, 0, "am Ende, Art " + Str(type)) : TestSame(type, 9000, 2000, 6999, 2, 0, "viele Werte, Art " + Str(type))
  TestSame(type, 90, 30, 50, 2, 1, "mit Zeit, Art " + Str(type)) : TestSame(type, 9000, 2000, 6999, 2, 1, "viele Werte mit Zeit, Art " + Str(type))
Next
TestSame(AUIChart::#Type_Line, 100000, 30000, 69999, 1, 0, "viele Werte, Linie") : TestSame(AUIChart::#Type_Line, 100000, 30000, 69999, 1, 1, "viele Werte mit Zeit, Linie")

; Ein leerer Wert gleich nach dem letzten trennt die Linie, auch wenn beide auf dasselbe Pixel fallen. Ohne ihn geht sie durch
For n = 0 To 3
  Begin(AUIChart::#Type_Line, 1, 0, 10) : AUIChart::ValueSet(chart, 0, 0, 5) : AUIChart::ValueAdd(chart, 0, 5) : AUIChart::ValueAdd(chart, 0, 5) : AUIChart::ValueAdd(chart, 0, 5) : AUIChart::ValueAdd(chart, 0, 5)
  For i = 0 To 4 : AUIChart::TimeSet(chart, i, #Start + Val(StringField("0,40000,40001,80000,120000", i + 1, ","))) : Next
  If n = 1 : AUIChart::ValueSet(chart, 0, 2, NaN()) : ElseIf n = 2 : AUIChart::TimeSet(chart, 2, #Start + 79999) : AUIChart::ValueSet(chart, 0, 2, NaN()) : ElseIf n = 3 : AUIChart::TimeSet(chart, 2, NaN()) : AUIChart::ValueSet(chart, 0, 2, NaN()) : EndIf
  Shot() : k = Amount(Along(0.5) - 20, PlaceY(5) - 2, Along(0.5) + 20, PlaceY(5) + 2, #First) : Check(Bool(Bool(k = 0) = Bool(n = 1 Or n = 2)), StringField("Pause ohne Lücke,Lücke nach dem letzten Wert,Lücke vor dem nächsten Wert,ohne Zeit trennt nichts", n + 1, ","), " " + Str(k))
  Check(Bool(Amount(Along(0.17) - 20, PlaceY(5) - 2, Along(0.17) + 20, PlaceY(5) + 2, #First) > 20), "davor ist sie da")
Next
; Spitzen gehen auch auf der Zeitachse nicht verloren
For type = 0 To 1 : Begin(type, 100000, -100, 100) : Dim values(99999) : Dim times(99999) : value = #Start : For i = 0 To 99999 : value + Random(9) + 1 : times(i) = value : values(i) = 10 : Next : values(61234) = 95 : AUIChart::SeriesSetValues(chart, 0, values()) : start = ElapsedMilliseconds() : AUIChart::TimeSetValues(chart, times()) : Shot() : Check(Bool(ElapsedMilliseconds() - start < 1000), "100.000 Zeiten in weniger als einer Sekunde") : x = Along((times(61234) - times(0)) / (times(99999) - times(0))) : Check(Bool(Amount(x - 2, PlaceY(94), x + 2, PlaceY(85), #First) > 3), "eine Spitze in 100.000 Zeiten, Art " + Str(type)) : Next

value = 0.03 : For i = 1 To 38 : TestTimes(#Start + Random(100000000) - Random(1) * 1500000000, value, "Striche für " + StrD(value, 2) + " Sekunden") : value * 2 : Next
TestTimes(-11644473600, 200.0 * 365 * 86400, "ab dem Jahr 1601") : TestTimes(Date(9900, 1, 1, 0, 0, 0), 99.0 * 365 * 86400, "bis zum Jahr 9999")
value = 0.03 : For i = 1 To 38 : TestTimes(#Start + Random(100000000) - Random(1) * 1500000000, value, "links: Striche für " + StrD(value, 2) + " Sekunden", 4) : value * 2 : Next

; Der linke Rand steht beim Verschieben still, und keine Zeit ist abgeschnitten: Ganz links bleibt der Rand frei
value = 50 : For k = 1 To 12 : value * 3.7 : Begin(4, 3, 0, 10) : AUIChart::TimeSet(chart, 0, #Start) : AUIChart::TimeSet(chart, 1, #Start + value) : AUIChart::TimeSet(chart, 2, #Start + 30 * value)
  ok = #True : n = 0 : text$ = "" : For i = 0 To 7 : AUIChart::ZoomSet(chart, #Start + i * 3.9 * value, #Start + (i * 3.9 + 2) * value) : MeasureAcross() : If n = 0 : n = PlotLeft : EndIf : If n <> PlotLeft Or Writing(0, 6, 0, #High - 1, 3, #False, places()) : ok = #False : EndIf : text$ + " " + Str(PlotLeft) : Next : Check(ok, "der Rand steht still " + Str(k), text$)
Next

; Texte nennen die Zeit so genau, wie sie ist
Procedure.s Told(time.d, more.d) ; Text der ersten Stelle, more = Zeit der zweiten
  Begin(AUIChart::#Type_Line, 2, 0, 10) : AUIChart::ValueSet(chart, 0, 0, 7) : AUIChart::TimeSet(chart, 0, time) : AUIChart::TimeSet(chart, 1, more) : ProcedureReturn AUIChart::ValueText(chart, 0)
EndProcedure
Procedure.s Clock(time, flags) ; so schreibt Windows Datum und Uhrzeit
  Protected system.SYSTEMTIME, text$ = Space(80), day$ = Space(80) : system\wYear = Year(time) : system\wMonth = Month(time) : system\wDay = Day(time) : system\wHour = Hour(time) : system\wMinute = Minute(time) : system\wSecond = Second(time)
  GetDateFormat_(#LOCALE_USER_DEFAULT, 0, @system, 0, @day$, 80) : If flags < 0 : ProcedureReturn PeekS(@day$) : EndIf
  GetTimeFormat_(#LOCALE_USER_DEFAULT, flags, @system, 0, @text$, 80) : ProcedureReturn PeekS(@day$) + " " + PeekS(@text$)
EndProcedure
n = Date(2026, 12, 24, 18, 5, 0) : CheckText(Told(Date(2026, 12, 24, 0, 0, 0), Date(2026, 12, 25, 0, 0, 0)), Clock(n, -1) + ": 7", "nur Tage") : CheckText(Told(n, n + 60), Clock(n, #TIME_NOSECONDS) + ": 7", "Minuten") : CheckText(Told(n + 9, n), Clock(n + 9, 0) + ": 7", "Sekunden")
text$ = Told(n + 9.25, n) : CheckText(ReplaceString(text$, Local(",") + "250", ""), Clock(n + 9, 0) + ": 7", "Bruchteile") : Check(Bool(Len(text$) = Len(Clock(n + 9, 0) + ": 7") + 4), "mit drei Stellen", text$)
CheckText(Told(Date(1601, 1, 1, 0, 0, 0), Date(1950, 5, 5, 0, 0, 0)), Clock(Date(1601, 1, 1, 0, 0, 0), -1) + ": 7", "vor 1970") : AUIChart::LabelSet(chart, 0, "Eröffnung") : CheckText(AUIChart::ValueText(chart, 0), "Eröffnung: 7", "eigener Text geht vor") : AUIChart::ValueSet(chart, 0, 1, 8) : AUIChart::TimeSet(chart, 1, NaN()) : CheckText(AUIChart::ValueText(chart, 1), "2: 8", "ohne Zeit gilt die Nummer")

; --- Bedienen ---

; Hundert Stellen, der Benutzer darf zoomen
Procedure Ready(type, count = 100)
  Protected i : Begin(type, count, 0, 100) : For i = 0 To count - 1 : AUIChart::ValueSet(chart, 0, i, Mod(i, 100)) : Next : AUIChart::ZoomEnable(chart, #True) : Shot() : Clicks = 0
EndProcedure
; Was liegt an dieser Stelle des Bilds?
Procedure.d Under(share.d, extra = 1) : ProcedureReturn AUIChart::ZoomFrom(chart) + share * (AUIChart::ZoomTill(chart) + extra - AUIChart::ZoomFrom(chart)) : EndProcedure
Procedure RollAt(share.d, delta, shift = #False) : If Across : Spin(300, Along(share), delta, shift) : Else : Spin(Along(share), 200, delta, shift) : EndIf : EndProcedure
Procedure PressAt(message, share.d) : If Across : Mouse(view, message, 300, Along(share)) : Else : Mouse(view, message, Along(share), 200) : EndIf : EndProcedure

For type = 0 To 4 Step 4
  Ready(type) : CheckZoom(0, 99, "am Anfang ist alles zu sehen") : before = Under(0.3) : RollAt(0.3, 120) : CheckEvents(1, AUI::#Event_Zoom, chart, "eine Raste meldet Zoomen") : Check(Bool(Abs(Under(0.3) - before) < 0.3), "das Mausrad vergrößert an der Maus", " " + StrD(Under(0.3), 3)) : Check(Bool(Abs(AUIChart::ZoomTill(chart) + 1 - AUIChart::ZoomFrom(chart) - 80) < 1e-6), "eine Raste zeigt vier Fünftel")
  For i = 1 To 60 : RollAt(0.3, 120) : Next : Check(Bool(Abs(AUIChart::ZoomTill(chart) - AUIChart::ZoomFrom(chart)) < 1e-9 And Abs(Under(0.3) - before) < 0.4), "bis eine einzige Stelle zu sehen ist") : from = AUIChart::ZoomFrom(chart) : AUIChart::ZoomSet(chart, 30, 30) : Shot() : Check(Bool(Owner(Along(0.5), ValuePlace(10)) = 0 Or type = 0), "und sie ist da") : AUIChart::ZoomSet(chart, from, from)
  For i = 1 To 60 : RollAt(0.6, -120) : Next : CheckZoom(0, 99, "zurück bis alles zu sehen ist", 0) : Pump() : Clicks = 0 : RollAt(0.6, -120) : CheckEvents(0, 0, 0, "weiter zurück geht es nicht, das meldet nichts") : AUIChart::ZoomSet(chart, 40, 59) : AUIChart::ValueSet(chart, 0, 3, 3) : AUI::ControlSetValue(chart, 99) : Shot() : CheckEvents(0, 0, 0, "das Programm selbst auch nicht") : AUI::ControlSetValue(chart, 0) : AUIChart::ZoomSet(chart, 1, 0)
  For i = 1 To 8 : RollAt(0.5, 30) : Next : from = AUIChart::ZoomFrom(chart) : till = AUIChart::ZoomTill(chart) : AUIChart::ZoomSet(chart, 0, 99) : RollAt(0.5, 240) : CheckZoom(from, till, "ein Touchpad mit kleinen Schritten kommt ebenso weit", 0.5)
  AUIChart::ZoomSet(chart, 40, 59) : RollAt(0.5, -120, #True) : CheckZoom(42, 61, "Umschalt und Mausrad verschieben") : RollAt(0.5, 240, #True) : CheckZoom(38, 57, "auch zurück") : For i = 1 To 40 : RollAt(0.5, 120, #True) : Next : CheckZoom(0, 19, "am Anfang ist Schluss", 0) : For i = 1 To 99 : RollAt(0.5, -120, #True) : Next : CheckZoom(80, 99, "am Ende auch") : Pump() : Clicks = 0 : RollAt(0.5, -120, #True) : CheckEvents(0, 0, 0, "dort bewegt sich nichts") : RollAt(0.5, 120, #True) : CheckEvents(1, AUI::#Event_Zoom, chart, "Verschieben meldet Zoomen")

  ; Ziehen: Die Stelle unter der Maus geht mit
  AUIChart::ZoomSet(chart, 40, 59) : Shot() : Clicks = 0 : before = Under(0.52) : PressAt(#WM_LBUTTONDOWN, 0.52) : CheckQuad(AUI::ControlGetValue(chart), 50, "ein Klick wählt die Stelle im Ausschnitt") : PressAt(#WM_MOUSEMOVE, 0.25) : Check(Bool(Abs(Under(0.25) - before) < 0.1), "Ziehen verschiebt den Ausschnitt", " " + StrD(Under(0.25), 3)) : PressAt(#WM_MOUSEMOVE, 0.75) : Check(Bool(Abs(Under(0.75) - before) < 0.1), "auch zurück") : CheckQuad(AUI::ControlGetValue(chart), 50, "gewählt bleibt die angeklickte") : CheckEvents(3, AUI::#Event_Zoom, chart, "gewählt und zweimal verschoben")
  from = AUIChart::ZoomFrom(chart) : RollAt(0.5, 120) : CheckZoom(from, from + 19, "beim Ziehen steht das Mausrad still") : PressAt(#WM_LBUTTONUP, 0.75) : PressAt(#WM_MOUSEMOVE, 0.2) : CheckEvents(0, 0, 0, "Loslassen meldet nichts") : CheckZoom(from, from + 19, "losgelassen bleibt er stehen")
  PressAt(#WM_LBUTTONDOWN, 0.5) : SendMessage_(window, #WM_CAPTURECHANGED, 0, 0) : Pump() : PressAt(#WM_MOUSEMOVE, 0.2) : CheckZoom(from, from + 19, "abgebrochen ebenso") : PressAt(#WM_LBUTTONUP, 0.2)
  AUIChart::ZoomSet(chart, 1, 0) : PressAt(#WM_LBUTTONDOWN, 0.105) : PressAt(#WM_MOUSEMOVE, 0.505) : CheckQuad(AUI::ControlGetValue(chart), 50, "ist alles zu sehen, wählt Ziehen wie bisher") : PressAt(#WM_LBUTTONUP, 0.505)

  ; Tastatur
  SetFocus_(window) : AUI::ControlFocus(chart) : AUI::ControlSetValue(chart, 30) : before = 30.5 : Pump() : Clicks = 0 : Typed("+") : CheckEvents(1, AUI::#Event_Zoom, chart, "Plus meldet Zoomen") : Check(Bool(Abs(Under((before - AUIChart::ZoomFrom(chart)) / (AUIChart::ZoomTill(chart) + 1 - AUIChart::ZoomFrom(chart))) - before) < 1e-6 And Abs(AUIChart::ZoomFrom(chart) - 30.5 / 3) < 1e-6), "Plus vergrößert um die Stelle des Benutzers", StrD(AUIChart::ZoomFrom(chart), 3)) : Typed("=") : Typed("-") : Typed("-") : CheckZoom(0, 99, "Minus verkleinert wieder", 1e-4)
  For i = 1 To 30 : Typed("+") : Next : CheckZoom(30, 30, "Plus bis zu einer Stelle") : Clicks = 0 : Key(#VK_RIGHT) : CheckEvents(2, AUI::#Event_Zoom, chart, "gewählt und nachgerückt") : CheckZoom(31, 31, "ein Pfeil nimmt den Ausschnitt mit") : Typed("0") : CheckEvents(1, AUI::#Event_Zoom, chart, "0 meldet Zoomen") : Typed("0") : Typed("x") : CheckEvents(0, 0, 0, "noch einmal nicht") : Key(#VK_RIGHT) : CheckEvents(1, AUI::#Event_Change, chart, "ein Pfeil ohne Ausschnitt") : CheckZoom(0, 99, "0 zeigt alles", 0) : Typed("x") : CheckZoom(0, 99, "andere Zeichen nicht", 0)
  AUIChart::ZoomSet(chart, 20, 29) : Key(#VK_HOME) : CheckZoom(0, 9, "Pos1") : Key(#VK_END) : CheckZoom(90, 99, "Ende") : Key(#VK_LEFT) : CheckZoom(90, 99, "ist die Stelle zu sehen, bleibt alles stehen") : ok = #True
  For i = 97 To 0 Step -1 : Key(#VK_LEFT) : If AUI::ControlGetValue(chart) <> i Or AUIChart::ZoomFrom(chart) > i + 1e-6 Or AUIChart::ZoomTill(chart) < i - 1e-6 : ok = #False : EndIf : Next : Check(ok, "jede Stelle ist mit Pfeilen zu erreichen und zu sehen") : AUI::ControlSetValue(chart, 77) : Pump() : CheckZoom(68, 77, "auch, wenn das Programm sie setzt")
Next
AUI::ControlSetValue(chart, 5) : Key(#VK_DOWN) : CheckQuad(AUI::ControlGetValue(chart), 6, "waagerecht: Pfeil ab geht nach unten") : Key(#VK_UP) : Key(#VK_UP) : CheckQuad(AUI::ControlGetValue(chart), 4, "Pfeil auf nach oben") : Key(#VK_NEXT) : CheckQuad(AUI::ControlGetValue(chart), 13, "Bild ab nach unten") : Key(#VK_PRIOR) : Key(#VK_RIGHT) : CheckQuad(AUI::ControlGetValue(chart), 5, "Pfeil rechts geht weiter") : Key(#VK_LEFT) : CheckQuad(AUI::ControlGetValue(chart), 4, "Pfeil links zurück")

; Ohne ZoomEnable ändert der Benutzer nichts, das Mausrad gehört dem Bereich darum
Procedure Scrolling(on)
  If view : AUI::ObjectFree(view) : EndIf
  view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96) : SetWindowPos_(window, 0, 0, 0, #Wide, #High, #SWP_NOZORDER | #SWP_NOACTIVATE)
  Protected area = AUI::ScrollAreaCreate(view, 0, 0, #Wide, #High), i : chart = AUIChart::Create(area, 0, 0, 500, 390, "", 0) : AUI::LabelCreate(area, 0, 900, 50, 50, "", 0)
  AUIChart::SeriesAdd(chart, "") : For i = 0 To 99 : AUIChart::ValueAdd(chart, 0, i) : Next : AUIChart::ZoomEnable(chart, on) : Pump() : ProcedureReturn area
EndProcedure
area = Scrolling(#False) : Spin(250, 200, -120) : Check(Bool(AUI::ControlGetValue(area) > 0), "ohne ZoomEnable scrollt der Bereich") : Spin(250, 200, 120) : CheckQuad(AUI::ControlGetValue(area), 0, "auch zurück") : SetFocus_(window) : AUI::ControlFocus(chart) : Typed("+") : CheckZoom(0, 99, "und nichts zoomt", 0)
AUI::ControlSetValue(chart, 50) : Spin(250, 200, -120) : CheckQuad(AUI::ControlGetValue(chart), 50, "auch mit Fokus bleibt die Stelle") : Check(Bool(AUI::ControlGetValue(area) > 0), "und der Bereich scrollt")
area = Scrolling(#True) : Spin(250, 200, 120) : Spin(250, 200, -120) : CheckZoom(0, 99, "hin und zurück", 1e-9) : CheckQuad(AUI::ControlGetValue(area), 0, "dabei scrollt nichts") : Spin(250, 200, -120) : Check(Bool(AUI::ControlGetValue(area) > 0), "ist alles zu sehen, scrollt der Bereich")

; Zeitachse: Maus, Tasten, Stellen ohne Zeit
Begin(AUIChart::#Type_Line, 5, 0, 10) : AUIChart::ZoomEnable(chart, 1) : For i = 0 To 4 : AUIChart::ValueSet(chart, 0, i, i) : AUIChart::TimeSet(chart, i, #Start + Val(StringField("0,100,300,900,1000", i + 1, ","))) : Next : Pump() : ok = #True : text$ = ""
For i = 0 To 99 : value = i * 10 + 5 : n = 0 : For k = 1 To 4 : If Abs(Val(StringField("0,100,300,900,1000", k + 1, ",")) - value) < Abs(Val(StringField("0,100,300,900,1000", n + 1, ",")) - value) : n = k : EndIf : Next : If Abs(value - 50) < 6 Or Abs(value - 200) < 6 Or Abs(value - 600) < 6 Or Abs(value - 950) < 6 : Continue : EndIf : Click(Along(value / 1000), 200) : If AUI::ControlGetValue(chart) <> n : ok = #False : text$ + " " + StrD(value, 0) : EndIf : Next : Check(ok, "ein Klick wählt die nächste Zeit", text$)
AUIChart::ZoomSet(chart, #Start + 350, #Start + 850) : AUI::ControlSetValue(chart, 2) : Pump() : Check(Bool(AUIChart::ZoomFrom(chart) < #Start + 300 And AUIChart::ZoomTill(chart) < #Start + 850), "der Ausschnitt rückt zur Zeit der Stelle") : AUIChart::ZoomSet(chart, #Start + 350, #Start + 850) : Pump() : Clicks = 0 : Click(300, 200) : CheckEvents(0, 0, 0, "ein Klick, wo keine Stelle zu sehen ist")
AUIChart::TimeSet(chart, 3, NaN()) : from = AUIChart::ZoomFrom(chart) : AUI::ControlSetValue(chart, 3) : SetFocus_(window) : AUI::ControlFocus(chart) : Shot() : CheckZoom(from, from + 500, "eine Stelle ohne Zeit verschiebt nichts") : Check(Bool(Amount(PlotLeft, PlotTop, PlotRight, PlotBottom, #White) > 100), "ihr Kasten erscheint trotzdem") : Typed("+") : Check(Bool(AUIChart::ZoomTill(chart) - AUIChart::ZoomFrom(chart) < 400), "Plus geht auch dort")
For i = 1 To 60 : Typed("+") : Next : Check(Bool(Abs(AUIChart::ZoomTill(chart) - AUIChart::ZoomFrom(chart) - 0.01) < 1e-5), "bis zu einer Hundertstelsekunde") : Shot()

; Dasselbe bei waagerechten Balken, dort läuft die Zeit nach unten
Begin(4, 5, 0, 10) : AUIChart::ZoomEnable(chart, 1) : For i = 0 To 4 : AUIChart::ValueSet(chart, 0, i, 5) : AUIChart::TimeSet(chart, i, #Start + Val(StringField("0,100,300,900,1000", i + 1, ","))) : Next : CheckZoom(#Start - 50, #Start + 1050, "links reicht die Achse für halbe Balken") : AUIChart::ZoomSet(chart, #Start, #Start + 1000) : Pump() : ok = #True : text$ = ""
For i = 0 To 99 : value = i * 10 + 5 : n = 0 : For k = 1 To 4 : If Abs(Val(StringField("0,100,300,900,1000", k + 1, ",")) - value) < Abs(Val(StringField("0,100,300,900,1000", n + 1, ",")) - value) : n = k : EndIf : Next : If Abs(value - 50) < 6 Or Abs(value - 200) < 6 Or Abs(value - 600) < 6 Or Abs(value - 950) < 6 : Continue : EndIf : Click(300, Along(value / 1000)) : If AUI::ControlGetValue(chart) <> n : ok = #False : text$ + " " + StrD(value, 0) : EndIf : Next : Check(ok, "ein Klick wählt links die nächste Zeit", text$)
before = Under(0.7, 0) : RollAt(0.7, 360) : Check(Bool(Abs(Under(0.7, 0) - before) < 2), "das Mausrad vergrößert dort, wo die Zeit steht") : before = Under(0.5, 0) : AUIChart::TimeSet(chart, 2, before) : Shot() : PressAt(#WM_LBUTTONDOWN, 0.5) : PressAt(#WM_MOUSEMOVE, 0.3) : Check(Bool(Abs(Under(0.3, 0) - before) < 2), "Ziehen nimmt sie mit") : PressAt(#WM_LBUTTONUP, 0.3)
AUIChart::ZoomSet(chart, #Start, #Start + 400) : AUI::ControlSetValue(chart, 4) : Shot() : CheckZoom(#Start + 620, #Start + 1020, "der Ausschnitt rückt zur gesetzten Stelle", 1e-3) : AUIChart::TimeSet(chart, 3, NaN()) : SetFocus_(window) : AUI::ControlFocus(chart) : AUI::ControlSetValue(chart, 3) : Shot() : Check(Bool(Amount(PlotLeft, PlotTop, PlotRight, PlotBottom, #White) > 100), "eine Stelle ohne Zeit hat auch dort ihren Kasten")

; Neue Werte: Am Ende bleibt der Ausschnitt am Ende, sonst steht er still
Ready(1) : AUIChart::ZoomSet(chart, 90, 99) : AUIChart::ValueAdd(chart, 0, 1) : CheckZoom(91, 100, "am Ende geht er mit") : AUIChart::ZoomSet(chart, 50, 59) : AUIChart::ValueAdd(chart, 0, 1) : CheckZoom(50, 59, "sonst nicht") : Dim values(29) : AUIChart::SeriesSetValues(chart, 0, values()) : CheckZoom(20, 29, "weniger Werte") : Dim values(4) : AUIChart::SeriesSetValues(chart, 0, values()) : CheckZoom(0, 4, "noch weniger zeigen alles")
AUIChart::ValueAdd(chart, 0, 1) : CheckZoom(0, 5, "und dabei bleibt es") : AUIChart::ZoomSet(chart, 1, 2) : AUIChart::TimeSet(chart, 0, #Start) : AUIChart::TimeSet(chart, 5, #Start + 60) : CheckZoom(#Start - 30, #Start + 90, "eine Zeitachse zeigt erst einmal alles") : AUIChart::ZoomSet(chart, #Start, #Start + 60) : AUIChart::TimeSet(chart, 0, NaN()) : AUIChart::TimeSet(chart, 5, Infinity()) : CheckZoom(0, 5, "ohne Zeiten wieder Stellen")

; Ein Schreiber, der alte Werte vorn hinausschiebt: Die Zahl der Stellen bleibt, die Zeiten wandern
Ready(0, 50) : Dim times(49) : For i = 0 To 49 : times(i) = #Start + i : Next : AUIChart::TimeSetValues(chart, times()) : AUIChart::ZoomSet(chart, #Start + 39, #Start + 49) : For i = 0 To 49 : times(i) + 5 : Next : AUIChart::TimeSetValues(chart, times()) : CheckZoom(#Start + 44, #Start + 54, "am Ende der Zeitachse geht er mit") : CheckEvents(0, 0, 0, "neue Zeiten melden nichts") : AUIChart::ZoomSet(chart, #Start + 20, #Start + 30) : For i = 0 To 49 : times(i) + 5 : Next : AUIChart::TimeSetValues(chart, times()) : CheckZoom(#Start + 20, #Start + 30, "in der Mitte nicht")

; Der Kasten bleibt bei waagerechten Balken im Diagramm, die Anzeige des Ausschnitts erscheint nur mit Zoom
Ready(4, 12) : AUI::ControlFocus(chart) : ok = #True : For i = 0 To 11 : AUI::ControlSetValue(chart, i) : Shot() : n = 0 : first = #High : last = 0 : For y = 0 To #High - 1 : For x = 0 To #Wide - 1 : If Pixel(x, y) = #White : n + 1 : If y < first : first = y : EndIf : If y > last : last = y : EndIf : EndIf : Next : Next : y = Along((i + 0.5) / 12) : If n < 200 Or first < 2 Or last > #High - 3 Or (first <= y And last >= y) : ok = #False : EndIf : Next : Check(ok, "der Kasten verdeckt seinen Balken nicht")
For type = 1 To 4 Step 3 : Ready(type) : AUIChart::ZoomSet(chart, 25, 74) : Shot() : k = 0 : For i = 0 To 9 : x = Along(i / 10 + 0.05) : y = #High - 4 : If Across : y = x : x = #Wide - 4 : EndIf : k | Bool(Pixel(x, y) = #Ink) << i : Next : CheckQuad(k, %1111000 | (k & %10000100), "Anzeige des Ausschnitts, Art " + Str(type)) : AUIChart::ZoomSet(chart, 1, 0) : Shot() : x = 0 : For i = 0 To 99 : If Across : x + Bool(Pixel(#Wide - 4, Along(i / 100)) <> Ground) : Else : x + Bool(Pixel(Along(i / 100), #High - 4) <> Ground) : EndIf : Next : CheckQuad(x, 0, "ohne Zoom ist keine da") : Next

; --- Funktionen und Fehler ---

Begin(AUIChart::#Type_Line, 3, 0, 10) : Check(Bool(IsNAN(AUIChart::TimeGet(chart, 0))), "noch keine Zeit") : CheckError(0, "noch keine Zeit") : CheckQuad(AUIChart::TimeSet(chart, 2, #Start + 0.5), 1, "TimeSet") : Check(Bool(AUIChart::TimeGet(chart, 2) = #Start + 0.5 And IsNAN(AUIChart::TimeGet(chart, 1))), "TimeGet")
Dim times(1) : times(0) = 1e300 : times(1) = 5 : CheckQuad(AUIChart::TimeSetValues(chart, times()), 1, "TimeSetValues") : Check(Bool(IsNAN(AUIChart::TimeGet(chart, 0)) And AUIChart::TimeGet(chart, 1) = 5 And IsNAN(AUIChart::TimeGet(chart, 2))), "ersetzt alles, zu große Zeiten gelten nicht") : AUIChart::TimeSet(chart, 1, -11644473601) : Check(Bool(IsNAN(AUIChart::TimeGet(chart, 1))), "auch keine vor 1601")
ok = #True : For i = 1 To 4 : Select i : Case 1 : k = AUIChart::TimeSet(chart, -1, 0) : Case 2 : k = AUIChart::TimeSet(chart, 1 << 22, 0) : Case 3 : k = Bool(IsNAN(AUIChart::TimeGet(chart, 3)) = 0) : Case 4 : k = Bool(IsNAN(AUIChart::TimeGet(chart, -1)) = 0) : EndSelect : If k Or AUI::LastError() <> AUI::#ErrorCode_InvalidIndex : ok = #False : EndIf : Next : Check(ok, "falsche Stelle")
AUIChart::ZoomSet(chart, 1, 1) : CheckZoom(1, 1, "eine Stelle") : AUIChart::ZoomSet(chart, -50, 0.5) : CheckZoom(0, 2, "zu breit zeigt alles", 0) : AUIChart::ZoomSet(chart, 90, 91) : CheckZoom(1, 2, "zu weit rechts") : AUIChart::ZoomSet(chart, NaN(), 2) : CheckZoom(0, 2, "NaN zeigt alles", 0) : AUIChart::ZoomSet(chart, 1, 1) : AUIChart::ZoomSet(chart, 0, Infinity()) : CheckZoom(0, 2, "unendlich auch", 0)
AUIChart::ZoomSet(chart, 1, 1) : AUIChart::TimeSet(chart, 0, 1) : AUIChart::Clear(chart) : CheckQuad(AUIChart::ZoomSet(chart, 0, 1), 0, "ZoomSet ohne Werte") : CheckError(AUI::#ErrorCode_InvalidIndex, "ZoomSet ohne Werte") : AUIChart::SeriesAdd(chart, "") : For i = 0 To 4 : AUIChart::ValueAdd(chart, 0, i) : Next : CheckZoom(0, 4, "Clear zeigt wieder alles", 0) : Check(Bool(IsNAN(AUIChart::TimeGet(chart, 0))), "und vergisst die Zeiten")
For n = 1 To 3
  handle = chart : k = AUI::#ErrorCode_InvalidHandle : If n = 1 : handle = AUIChart::Create(view, 0, 0, 9, 9, "", 0) : AUI::ObjectFree(handle) : ElseIf n = 2 : handle = AUI::LabelCreate(view, 0, 0, 9, 9, "", 0) : k = AUI::#ErrorCode_WrongType : Else : k = AUI::#ErrorCode_WrongType : handle = AUIChart::Create(view, 0, 0, 90, 90, "", 2) : AUIChart::SeriesAdd(handle, "") : AUIChart::ValueAdd(handle, 0, 1) : EndIf
  text$ = StringField("freigegeben,Label,Kreis", n, ",") : i = AUIChart::TimeSet(handle, 0, 0) + AUIChart::TimeSetValues(handle, times()) + Bool(IsNAN(AUIChart::TimeGet(handle, 0)) = 0) : CheckQuad(i, 0, text$ + " ohne Zeit") : CheckError(k, text$ + " ohne Zeit")
  For i = 1 To 4 : Select i : Case 1 : If n = 3 : Continue : EndIf : value = AUIChart::ZoomEnable(handle, 1) : Case 2 : value = AUIChart::ZoomSet(handle, 0, 0) : Case 3 : value = AUIChart::ZoomFrom(handle) : Case 4 : value = AUIChart::ZoomTill(handle) : EndSelect : Check(Bool(value = 0), text$ + " ohne Zoom " + Str(i)) : CheckError(k, text$ + " ohne Zoom " + Str(i)) : Next
Next

; --- Aussehen ---

Structure FiveColors
  color.l[5]
EndStructure
Define contrast.FiveColors : contrast\color[1] = RGB(255, 255, 255) : contrast\color[2] = RGB(0, 255, 255) : contrast\color[4] = RGB(0, 255, 0)
For type = 3 To 5 : Begin(type, 40, 0, 40, 4) : For i = 0 To 39 : For k = 0 To 3 : AUIChart::ValueSet(chart, k, i, 8) : Next : Next : AUIChart::ZoomSet(chart, 5, 9)
  AUI::TestContrast(1, @contrast) : SendMessage_(WindowID(0), #WM_SYSCOLORCHANGE, 0, 0) : SendMessage_(window, #WM_SYSCOLORCHANGE, 0, 0) : Shot() : Check(Bool(Amount(0, 0, #Wide - 1, #High - 1, $00FFFF) > 300 And Amount(0, 0, #Wide - 1, #High - 1, #First) + Amount(0, 0, #Wide - 1, #High - 1, #Second) = 0), "hoher Kontrast, Art " + Str(type)) : AUI::TestContrast(0, 0) : SendMessage_(WindowID(0), #WM_SYSCOLORCHANGE, 0, 0) : SendMessage_(window, #WM_SYSCOLORCHANGE, 0, 0) : Shot()
  Check(Bool(Amount(0, 0, #Wide - 1, #High - 1, #First) > 300), "und zurück") : AUI::ControlEnable(chart, 0) : Shot() : CheckQuad(Amount(0, 0, #Wide - 1, #High - 1, #First), 0, "gesperrt ist es blass")
Next

; --- Zufall: jede Art, jede Größe, jede Eingabe ---

ok = #True
For n = 0 To 5
  Fresh(n, 0, 0, 1 + 2 * Bool(n <> 2)) : AUIChart::ZoomEnable(chart, 1) : SetFocus_(window) : AUI::ControlFocus(chart)
  For i = 1 To 900
    k = Random(2) : If n = 2 : k = 0 : EndIf
    Select Random(13)
      Case 0 To 2 : AUIChart::ValueSet(chart, k, Random(300), Noise(Pow(10, Random(20) - 10)))
      Case 3 : AUI::ControlResize(chart, 0, 0, Random(640) - 40, Random(440) - 40)
      Case 4 : AUIChart::TimeSet(chart, Random(300), Noise(Pow(10, Random(12)))) : If Random(9) = 0 : Dim times(Random(300)) : AUIChart::TimeSetValues(chart, times()) : EndIf
      Case 5 : value = Noise(400) : AUIChart::ZoomSet(chart, value, value + Random(100) - 5) : If Random(1) : AUIChart::ZoomSet(chart, value * 1e6, value * 1e6 + Random(100000)) : EndIf
      Case 6, 7 : Spin(Random(599), Random(399), Random(1200) - 600, Random(1))
      Case 8 : Mouse(view, #WM_LBUTTONDOWN, Random(599), Random(399)) : Mouse(view, #WM_MOUSEMOVE, Random(599), Random(399)) : If Random(3) : Mouse(view, #WM_LBUTTONUP, Random(599), Random(399)) : EndIf
      Case 9 : SendMessage_(window, #WM_CHAR, Asc(StringField("+,-,0,=", Random(3) + 1, ",")), 1)
      Case 10 : SendMessage_(window, #WM_KEYDOWN, #VK_PRIOR + Random(7), 1)
      Case 11 : AUIChart::LabelSet(chart, Random(300), StringField("a,Müller,sehr lange Beschriftung einer einzigen Stelle", Random(2) + 1, ",")) : AUIChart::RangeSet(chart, Noise(100), Noise(100))
      Case 12 : If Random(20) = 0 : AUIChart::Clear(chart) : For x = 0 To 2 * Bool(n <> 2) : AUIChart::SeriesAdd(chart, "") : Next : EndIf
      Case 13 : UpdateWindow_(window)
    EndSelect
    If n <> 2 : from = AUIChart::ZoomFrom(chart) : till = AUIChart::ZoomTill(chart) : If IsNAN(from) Or IsNAN(till) Or from > till + 1e-6 : ok = #False : EndIf : EndIf
  Next
Next : Check(ok, "5.400 zufällige Aufrufe und Eingaben")

For n = 2 To 5
  Ready(n) : If n = 2 : Spin(150, 150, 480) : Mouse(view, #WM_MOUSELEAVE, 0, 0) : Else : AUIChart::ZoomSet(chart, 10, 40) : EndIf : If n >= 3 And n <= 4 : AUIChart::TimeSet(chart, 0, #Start) : AUIChart::TimeSet(chart, 50, #Start + 9000) : EndIf : Shot() : CopyMemory(*Image, *copy, #Wide * #High * 4)
  For i = 1 To 4000 : AUI::TestFailAlloc(i) : AUI::CustomRedraw(chart) : UpdateWindow_(window) : If AUI::TestFailAlloc(0) : Break : EndIf : Next
  AUI::CustomRedraw(chart) : Shot() : Check(Bool(i > 10 And i < 4000 And CompareMemory(*Image, *copy, #Wide * #High * 4)), "Speichermangel an jeder Stelle, danach stimmt das Bild", " " + Str(i))
Next
CheckQuad(AUI::Shutdown(), 0, "keine Lecks") : CheckQuad(AUIChart::ZoomSet(chart, 0, 1), 0, "nach Shutdown") : CheckError(AUI::#ErrorCode_NotInitialized, "nach Shutdown")
TestEnd()
