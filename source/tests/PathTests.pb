; PathTests.pb - vergleicht Flächen, Konturen, Verläufe und Bilder mit einfachen Referenzen
;
; Flächen: Die Referenz schneidet jede Unterzeile mit jeder Strecke und rechnet mit Brüchen statt
; mit einer mitlaufenden Steigung. Konturen: Sie fragt für Stichproben, ob der Punkt zu einem Teil
; der Linie gehört, rechnet also ganz ohne Kanten.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/path1/PathFixture.pbi"

#W = 64 : #H = 48          ; Bild
#Pad = 6                   ; Schutzpixel darum
#Stride = #W + 2 * #Pad
#PadColor = $5A5A5A5A

Structure Vec
  x.d
  y.d
EndStructure

Global Dim Commands.a(20000), Dim Points.f(80000), CommandCount, PointCount
Global Dim Poly.Vec(20000), Dim PolyStart(20000), PolyCount ; Punkte der Referenz in Pixeln
Global Dim Reference(#W * #H), *Target = AllocateMemory(#Stride * (#H + 2 * #Pad) * 4)
Global Dim Identity.f(5), Worst, Sum.q, Different, canvas.Path::Canvas, paint.Path::Paint
Identity(0) = 1 : Identity(3) = 1
RandomSeed(20261224)

Procedure PathReset()
  CommandCount = 0 : PointCount = 0 : PolyCount = 0
EndProcedure

Procedure AddPoint(x.d, y.d)
  Points(PointCount * 2) = x : Points(PointCount * 2 + 1) = y : PointCount + 1
EndProcedure

Procedure AddCommand(command)
  Commands(CommandCount) = command : CommandCount + 1
EndProcedure

Procedure AddPoly(x.d, y.d, start)
  Poly(PolyCount)\x = x : Poly(PolyCount)\y = y : PolyStart(PolyCount) = start : PolyCount + 1
EndProcedure

Procedure MoveTo(x.d, y.d)
  AddCommand(Path::#Move) : AddPoint(x, y) : AddPoly(x, y, #True)
EndProcedure

Procedure LineTo(x.d, y.d)
  AddCommand(Path::#Line) : AddPoint(x, y) : AddPoly(x, y, #False)
EndProcedure

Procedure CurveTo(x1.d, y1.d, x2.d, y2.d, x3.d, y3.d)
  Protected i, t.d, u.d, x0.d = Poly(PolyCount - 1)\x, y0.d = Poly(PolyCount - 1)\y
  AddCommand(Path::#Cubic) : AddPoint(x1, y1) : AddPoint(x2, y2) : AddPoint(x3, y3)
  For i = 1 To 300
    t = i / 300 : u = 1 - t
    AddPoly(u*u*u*x0 + 3*u*u*t*x1 + 3*u*t*t*x2 + t*t*t*x3, u*u*u*y0 + 3*u*u*t*y1 + 3*u*t*t*y2 + t*t*t*y3, #False)
  Next
EndProcedure

Procedure Clear()
  FillMemory(*Target, MemorySize(*Target), $5A)
  Protected y
  For y = 0 To #H - 1 : FillMemory(*Target + ((y + #Pad) * #Stride + #Pad) * 4, #W * 4, 0) : Next
  Path::CanvasInit(@canvas, *Target + (#Pad * #Stride + #Pad) * 4, #Stride * 4, #W, #H)
EndProcedure

Procedure Pixel(x, y)
  ProcedureReturn PeekL(*Target + ((y + #Pad) * #Stride + x + #Pad) * 4) & $FFFFFFFF
EndProcedure

; Vergleicht das Alpha jedes Pixels mit Reference() innerhalb des Clips. Daneben darf nichts stehen
Procedure Compare()
  Protected x, y, delta, value
  Worst = 0 : Sum = 0 : Different = 0
  For y = -#Pad To #H + #Pad - 1
    For x = -#Pad To #W + #Pad - 1
      value = Pixel(x, y)
      If x < 0 Or y < 0 Or x >= #W Or y >= #H
        If value <> #PadColor : Worst = 999 : EndIf
      ElseIf x < canvas\left Or y < canvas\top Or x >= canvas\right Or y >= canvas\bottom
        If value : Worst = 999 : EndIf
      Else
        delta = (value >> 24 & 255) - Reference(y * #W + x) : If delta < 0 : delta = -delta : EndIf
        Sum + delta : If delta > 8 : Different + 1 : EndIf
        If delta > Worst : Worst = delta : EndIf
      EndIf
    Next
  Next
EndProcedure

; Deckung aus den Strecken in Poly(), auf 1/256 Pixel gerundet
Procedure ReferenceFill(rule)
  Structure Crossing
    x.l
    winding.l
  EndStructure
  Protected NewList cross.Crossing(), y, s, i, first, x0.q, y0.q, x1.q, y1.q, sy.q, winding, was, now, from, x, left, right, side
  Protected Dim total(#W)
  For y = 0 To #H - 1
    Dim total(#W)
    For s = 0 To 15
      sy = y * 256 + s * 16 + 8 : ClearList(cross())
      For i = 0 To PolyCount - 1
        If PolyStart(i) : first = i : EndIf
        x0 = Round(Poly(i)\x * 256, #PB_Round_Nearest) : y0 = Round(Poly(i)\y * 256, #PB_Round_Nearest)
        If i + 1 < PolyCount And PolyStart(i + 1) = 0
          x1 = Round(Poly(i + 1)\x * 256, #PB_Round_Nearest) : y1 = Round(Poly(i + 1)\y * 256, #PB_Round_Nearest)
        Else
          x1 = Round(Poly(first)\x * 256, #PB_Round_Nearest) : y1 = Round(Poly(first)\y * 256, #PB_Round_Nearest)
        EndIf
        side = 1 : If y0 > y1 : Swap x0, x1 : Swap y0, y1 : side = -1 : EndIf
        If y0 <= sy And sy < y1
          AddElement(cross())
          cross()\x = Round(x0 + (x1 - x0) * (sy - y0) / (y1 - y0 + 0.0), #PB_Round_Down) : cross()\winding = side
        EndIf
      Next
      SortStructuredList(cross(), #PB_Sort_Ascending, OffsetOf(Crossing\x), #PB_Long)
      winding = 0
      ForEach cross()
        was = Bool(winding And (rule = Path::#NonZero Or winding & 1))
        winding + cross()\winding
        now = Bool(winding And (rule = Path::#NonZero Or winding & 1))
        If now And Not was : from = cross()\x : EndIf
        If was And Not now
          For x = 0 To #W - 1
            left = from : If left < x * 256 : left = x * 256 : EndIf
            right = cross()\x : If right > x * 256 + 256 : right = x * 256 + 256 : EndIf
            If right > left : total(x) + right - left : EndIf
          Next
        EndIf
      Next
    Next
    For x = 0 To #W - 1 : Reference(y * #W + x) = (total(x) * 255 + 2048) / 4096 : Next
  Next
EndProcedure

Procedure Draw(rule, *stroke = 0, *dash = 0)
  paint\type = Path::#Solid : paint\color = $FFFFFFFF
  ProcedureReturn Path::PathDraw(@canvas, @Commands(), CommandCount, @Points(), @Identity(), *stroke, rule, @paint, *dash)
EndProcedure

Procedure RandomClip()
  If Random(2) = 0
    canvas\left = Random(30) : canvas\top = Random(20) : canvas\right = canvas\left + Random(#W - canvas\left) : canvas\bottom = canvas\top + Random(#H - canvas\top)
  EndIf
EndProcedure

Procedure.d Coordinate(limit) ; Vielfache von 1/256, oft ganze Pixel, auch außerhalb
  If Random(3) = 0 : ProcedureReturn Random(limit + 40) - 20 : EndIf
  ProcedureReturn (Random((limit + 40) * 256) - 20 * 256) / 256
EndProcedure

Define i, j, k, n, ok, rule, detail$, most, x, y, average.d

; --- Flächen ---

CheckQuad(Path::Init(), 1, "Init")
most = 0
For n = 1 To 1500
  PathReset() : Clear() : RandomClip()
  rule = Path::#NonZero : If Random(1) : rule = Path::#EvenOdd : EndIf
  For i = 0 To Random(2)
    MoveTo(Coordinate(#W), Coordinate(#H))
    For j = 0 To Random(7) : LineTo(Coordinate(#W), Coordinate(#H)) : Next
    If Random(1) : AddCommand(Path::#Close) : EndIf
  Next
  ReferenceFill(rule) : Draw(rule) : Compare()
  If Worst > most : most = Worst : detail$ = ", größte Abweichung " + Str(Worst) + " bei Nummer " + Str(n) : EndIf
Next
Check(Bool(most <= 1), "1500 zufällige Vielecke gleich Referenz", detail$)

most = 0 : average = 0
For n = 1 To 200
  PathReset() : Clear() : RandomClip()
  MoveTo(Coordinate(#W), Coordinate(#H))
  For j = 0 To Random(2) : CurveTo(Coordinate(#W), Coordinate(#H), Coordinate(#W), Coordinate(#H), Coordinate(#W), Coordinate(#H)) : Next
  ReferenceFill(Path::#NonZero) : Draw(Path::#NonZero) : Compare()
  average + Sum / (#W * #H)
  If Worst > most : most = Worst : EndIf
Next
PrintN("      Kurven: größte Abweichung " + Str(most) + ", im Mittel " + StrD(average / 200, 3))
Check(Bool(most <= 20 And average / 200 < 0.2), "200 Kurven weichen höchstens 1/16 Pixel ab", ": " + Str(most))

; --- Konturen ---

Procedure.d Cross(*a.Vec, *b.Vec, x.d, y.d)
  ProcedureReturn (*b\x - *a\x) * (y - *a\y) - (*b\y - *a\y) * (x - *a\x)
EndProcedure

; Liegt (x, y) in einem konvexen Vieleck?
Procedure Within(Array p.Vec(1), count, x.d, y.d)
  Protected i, plus, minus, side.d
  For i = 0 To count - 1
    side = Cross(@p(i), @p((i + 1) % count), x, y)
    If side > 0 : plus = #True : ElseIf side < 0 : minus = #True : EndIf
  Next
  ProcedureReturn Bool(Not (plus And minus))
EndProcedure

Structure Segment ; vorbereitet, damit die Stichproben schnell gehen
  a.Vec
  b.Vec
  dx.d
  dy.d
  length.d
EndStructure

Global Dim Corner.Vec(4)
Procedure InStroke(Array s.Segment(1), count, closed, *stroke.Path::Stroke, x.d, y.d)
  Protected i, j, t.d, side.d, h.d = *stroke\half, cosine.d, ox.d, oy.d, dx.d, dy.d, sign.d
  For i = 0 To count - 1
    With s(i)
      dx = x - \a\x : dy = y - \a\y
      t = dx * \dx + dy * \dy : side = Abs(dx * \dy - dy * \dx)
      If side <= h
        If t >= 0 And t <= \length : ProcedureReturn #True : EndIf
        If closed = 0 And *stroke\cap = Path::#Square
          If i = 0 And t >= -h And t < 0 : ProcedureReturn #True : EndIf
          If i = count - 1 And t > \length And t <= \length + h : ProcedureReturn #True : EndIf
        EndIf
      EndIf
      If closed = 0 And *stroke\cap = Path::#Round
        If i = 0 And dx * dx + dy * dy <= h * h : ProcedureReturn #True : EndIf
        If i = count - 1 And Pow(x - \b\x, 2) + Pow(y - \b\y, 2) <= h * h : ProcedureReturn #True : EndIf
      EndIf
      If i + 1 < count Or closed ; Ecke am Ende
        j = (i + 1) % count : ox = \b\x : oy = \b\y
        If Pow(x - ox, 2) + Pow(y - oy, 2) > h * h * 50 : Continue : EndIf
        If *stroke\join = Path::#Round ; nur der Ausschnitt zwischen den Enden der beiden Strecken
          If Pow(x - ox, 2) + Pow(y - oy, 2) <= h * h And (x - ox) * \dx + (y - oy) * \dy >= 0 And (x - ox) * s(j)\dx + (y - oy) * s(j)\dy <= 0 : ProcedureReturn #True : EndIf
        Else
          sign = 1 : If \dx * s(j)\dy - \dy * s(j)\dx > 0 : sign = -1 : EndIf
          cosine = \dx * s(j)\dx + \dy * s(j)\dy
          Corner(0)\x = ox : Corner(0)\y = oy
          Corner(1)\x = ox - \dy * h * sign : Corner(1)\y = oy + \dx * h * sign
          Corner(2)\x = ox - s(j)\dy * h * sign : Corner(2)\y = oy + s(j)\dx * h * sign
          If *stroke\join = Path::#Miter And cosine > -0.99999 And 2 / (1 + cosine) <= *stroke\miter * *stroke\miter
            Corner(3) = Corner(2)
            Corner(2)\x = ox - (\dy + s(j)\dy) * h * sign / (1 + cosine) : Corner(2)\y = oy + (\dx + s(j)\dx) * h * sign / (1 + cosine)
            If Within(Corner(), 4, x, y) : ProcedureReturn #True : EndIf
          Else
            If Within(Corner(), 3, x, y) : ProcedureReturn #True : EndIf
          EndIf
        EndIf
      EndIf
    EndWith
  Next
EndProcedure

Global stroke.Path::Stroke
Define closed, count, length.d, sx, sy, total, Dim s.Segment(300), Dim p.Vec(300), px.d, py.d
Dim kinds$(2) : kinds$(0) = "spitze Ecken" : kinds$(1) = "runde Ecken" : kinds$(2) = "gebrochene Ecken"
For k = 0 To 2
  most = 0 : average = 0 : ok = 0
  For n = 1 To 16
    PathReset() : Clear()
    count = 1 + Random(4) : closed = Bool(Random(2) = 0 And count > 1)
    stroke\half = (Random(200) + 8) / 32 : stroke\miter = 1 + Random(6) : stroke\cap = Random(2) : stroke\join = k
    For i = 0 To count
      Repeat
        p(i)\x = Random(#W * 4) / 4 : p(i)\y = Random(#H * 4) / 4
      Until i = 0 Or Pow(p(i)\x - p(i - 1)\x, 2) + Pow(p(i)\y - p(i - 1)\y, 2) > 9
      If i = 0 : MoveTo(p(i)\x, p(i)\y) : Else : LineTo(p(i)\x, p(i)\y) : EndIf
    Next
    If closed : AddCommand(Path::#Close) : count + 1 : p(count) = p(0) : EndIf
    For i = 0 To count - 1
      s(i)\a = p(i) : s(i)\b = p(i + 1)
      s(i)\length = Sqr(Pow(p(i + 1)\x - p(i)\x, 2) + Pow(p(i + 1)\y - p(i)\y, 2))
      s(i)\dx = (p(i + 1)\x - p(i)\x) / s(i)\length : s(i)\dy = (p(i + 1)\y - p(i)\y) / s(i)\length
    Next
    For y = 0 To #H - 1 ; 8 x 8 Stichproben je Pixel
      For x = 0 To #W - 1
        total = 0
        For sy = 0 To 7 : For sx = 0 To 7
          total + InStroke(s(), count, closed, @stroke, x + (sx + 0.5) / 8, y + (sy + 0.5) / 8)
        Next : Next
        Reference(y * #W + x) = total * 255 / 64
      Next
    Next
    Draw(Path::#NonZero, @stroke) : Compare()
    average + Sum / (#W * #H)
    If Worst > most : most = Worst : detail$ = ": " + Str(Worst) + " bei Nummer " + Str(n) : EndIf
  Next
  PrintN("      " + kinds$(k) + ": größte Abweichung " + Str(most) + ", im Mittel " + StrD(average / 16, 3))
  Check(Bool(most <= 40 And average / 16 < 1), "Konturen, " + kinds$(k) + ", gleich Referenz", detail$)
Next

; Enge Kehre in einer Kurve: Sie bleibt rund, auch wenn Ecken spitz sein sollen
PathReset() : Clear() : count = 100
MoveTo(12, 44) : AddCommand(Path::#Cubic) : AddPoint(51, 2) : AddPoint(13, 2) : AddPoint(52, 44)
For i = 0 To count
  px = i / count : py = 1 - px
  p(i)\x = py*py*py*12 + 3*py*py*px*51 + 3*py*px*px*13 + px*px*px*52 : p(i)\y = py*py*py*44 + 3*py*py*px*2 + 3*py*px*px*2 + px*px*px*44
Next
For i = 0 To count - 1
  s(i)\a = p(i) : s(i)\b = p(i + 1) : s(i)\length = Sqr(Pow(p(i + 1)\x - p(i)\x, 2) + Pow(p(i + 1)\y - p(i)\y, 2))
  s(i)\dx = (p(i + 1)\x - p(i)\x) / s(i)\length : s(i)\dy = (p(i + 1)\y - p(i)\y) / s(i)\length
Next
stroke\half = 6 : stroke\miter = 20 : stroke\cap = Path::#Butt : stroke\join = Path::#Round
For y = 0 To #H - 1
  For x = 0 To #W - 1
    total = 0
    For sy = 0 To 3 : For sx = 0 To 3
      total + InStroke(s(), count, #False, @stroke, x + (sx + 0.5) / 4, y + (sy + 0.5) / 4)
    Next : Next
    Reference(y * #W + x) = total * 255 / 16
  Next
Next
canvas\bottom = 34 ; an den offenen Enden darunter ragen die Kreise der Referenz über
stroke\join = Path::#Miter : Draw(Path::#NonZero, @stroke) : Compare()
Check(Bool(Worst <= 48 And Sum / (#W * #H) < 2), "enge Kehre einer Kurve ist rund", ": " + Str(Worst) + ", Summe " + Str(Sum))

; Ein zweites Z fügt nichts hinzu, sonst säße auf der spitzen Ecke noch ein rundes Ende
Global *once = AllocateMemory(MemorySize(*Target))
stroke\half = 4 : stroke\miter = 1 : stroke\cap = Path::#Round : stroke\join = Path::#Bevel
For i = 1 To 2
  PathReset() : Clear() : MoveTo(12, 40) : LineTo(32, 8) : LineTo(52, 40)
  For j = 1 To i : AddCommand(Path::#Close) : Next
  Draw(Path::#NonZero, @stroke) : If i = 1 : CopyMemory(*Target, *once, MemorySize(*Target)) : EndIf
Next
Check(CompareMemory(*Target, *once, MemorySize(*Target)), "zweimal geschlossen gleich einmal")

; Kreuzen sich sehr viele Kanten, sortiert pth_Render anders, das Bild ist dasselbe
Define crowded
most = 0
For n = 0 To 1
  PathReset() : Clear() : MoveTo(Coordinate(#W), Coordinate(#H)) : rule = Path::#NonZero : If n & 1 : rule = Path::#EvenOdd : EndIf
  For j = 1 To 800 : LineTo(Coordinate(#W), Coordinate(#H)) : Next
  ReferenceFill(rule) : Draw(rule) : Compare() : crowded + Different : If Worst > most : most = Worst : EndIf
Next
Check(Bool(most <= 8), "Vielecke mit 800 Ecken gleich Referenz", ": größte Abweichung " + Str(most) + ", über 8 bei " + Str(crowded) + " Pixeln")

; Ohne Speicher fehlt die Form ganz, halbe Formen gibt es nicht
Define missing
PathReset() : MoveTo(2, 2) : For i = 1 To 300 : LineTo(Random(#W * 8) / 8, Random(#H * 8) / 8) : Next
Clear() : Draw(Path::#NonZero) : CopyMemory(*Target, *once, MemorySize(*Target)) : ok = #True
For n = 1 To 20
  Clear() : Path::FailAt(n) : i = Draw(Path::#NonZero) : Path::FailAt(0)
  If i = 0 : missing + 1 : Dim Reference(#W * #H) : Compare() : If Worst : ok = #False : EndIf
  ElseIf CompareMemory(*Target, *once, MemorySize(*Target)) = 0 : ok = #False : EndIf
Next
Check(Bool(ok And missing > 5), "Speichermangel: ganze Form oder keine", ", ohne Form " + Str(missing))

; --- Gestrichelte Konturen ---

; Die Referenz schneidet nach Weglängen: Erst stehen alle Abschnitte "von, bis" fest, dann sucht sie die Punkte dazu.
; Liegt ein Ende genau auf einer Ecke, gehört diese nicht zum Strich. Nur ein Punkt ohne Länge zählt auch dort, er hat
; ja eine Richtung
Structure Dashed
  count.l
  left.d
  top.d
  right.d
  bottom.d
  s.Segment[1300]
EndStructure
Global Dim Dashes.Dashed(400), DashCount, Dim Lengths.f(15), dash.Path::Dash

; Punkt und Richtung beim Weg w, Ergebnis: Nummer der Strecke. An einer Ecke gilt die nächste
Procedure DashPlace(Array way.d(1), count, w.d, *point.Vec, *direction.Vec)
  Protected i, t.d
  While i < count - 1 And way(i + 1) <= w + 1e-6 : i + 1 : Wend
  t = (w - way(i)) / (way(i + 1) - way(i))
  *point\x = Poly(i)\x + (Poly(i + 1)\x - Poly(i)\x) * t : *point\y = Poly(i)\y + (Poly(i + 1)\y - Poly(i)\y) * t
  t = way(i + 1) - way(i) : *direction\x = (Poly(i + 1)\x - Poly(i)\x) / t : *direction\y = (Poly(i + 1)\y - Poly(i)\y) / t
  ProcedureReturn i
EndProcedure

Procedure DashSegment(*d.Dashed, *a.Vec, *b.Vec, *direction.Vec, always)
  Protected length.d = Sqr(Pow(*b\x - *a\x, 2) + Pow(*b\y - *a\y, 2)), reach.d = stroke\half * 1.5 + 1
  If length < 1e-7 And *d\count And always = 0 : ProcedureReturn : EndIf
  If stroke\join = Path::#Miter : reach = stroke\half * 8 + 1 : EndIf
  With *d\s[*d\count]
    CopyStructure(*a, @\a, Vec) : CopyStructure(*b, @\b, Vec) : \length = length : \dx = *direction\x : \dy = *direction\y
    If length > 1e-7 : \dx = (*b\x - *a\x) / length : \dy = (*b\y - *a\y) / length : EndIf
    If *d\count = 0 : *d\left = 1e9 : *d\top = 1e9 : *d\right = -1e9 : *d\bottom = -1e9 : EndIf
    If \a\x - reach < *d\left : *d\left = \a\x - reach : EndIf : If \b\x - reach < *d\left : *d\left = \b\x - reach : EndIf
    If \a\y - reach < *d\top : *d\top = \a\y - reach : EndIf : If \b\y - reach < *d\top : *d\top = \b\y - reach : EndIf
    If \a\x + reach > *d\right : *d\right = \a\x + reach : EndIf : If \b\x + reach > *d\right : *d\right = \b\x + reach : EndIf
    If \a\y + reach > *d\bottom : *d\bottom = \a\y + reach : EndIf : If \b\y + reach > *d\bottom : *d\bottom = \b\y + reach : EndIf
  EndWith
  *d\count + 1
EndProcedure

Procedure DashPart(*d.Dashed, Array way.d(1), count, from.d, till.d) ; hängt den Weg von from bis till an
  Protected a.Vec, b.Vec, e.Vec, f.Vec, i, last
  i = DashPlace(way(), count, from, @a, @e)
  Repeat
    If way(i + 1) >= till - 1e-6 : last = #True : EndIf
    b\x = Poly(i + 1)\x : b\y = Poly(i + 1)\y
    If last
      f\x = (till - way(i)) / (way(i + 1) - way(i)) : b\x = Poly(i)\x + (Poly(i + 1)\x - Poly(i)\x) * f\x : b\y = Poly(i)\y + (Poly(i + 1)\y - Poly(i)\y) * f\x
    EndIf
    DashSegment(*d, @a, @b, @e, Bool(from = till)) : CopyStructure(@b, @a, Vec) : i + 1
  Until last Or i >= count
EndProcedure

; Baut Dashes() aus Poly(), das ein Teilpfad mit count Strecken ist
Procedure DashReference(count, closed)
  Protected i, on = #True, place, w.d, rest.d, total.d, scale.d = 1, n, k, joined
  Protected Dim way.d(count), Dim from.d(400), Dim till.d(400)
  For i = 1 To count : way(i) = way(i - 1) + Sqr(Pow(Poly(i)\x - Poly(i - 1)\x, 2) + Pow(Poly(i)\y - Poly(i - 1)\y, 2)) : Next
  total = way(count) : If dash\path > 0 : scale = total / dash\path : EndIf
  w = -dash\offset * scale
  Repeat
    rest = Lengths(place % dash\count) * scale
    ; bei w = 0 zählt ein Punkt, ein Strich aber nur, wenn etwas von ihm übrig ist
    If place & 1 = 0 And w < total - 1e-4 And (w + rest > 1e-6 Or (w >= -1e-6 And rest = 0))
      from(n) = w : till(n) = w + rest : If from(n) < 0 : from(n) = 0 : EndIf : If till(n) > total : till(n) = total : EndIf
      n + 1
    EndIf
    w + rest : place + 1
  Until w >= total - 1e-4 Or n > 398
  joined = Bool(closed And n And from(0) < 1e-6 And w > total + 1e-4 And place & 1 And till(n - 1) > total - 1e-6)
  DashCount = 0
  If n = 1 And joined And till(0) > total - 1e-6 ; reicht ganz herum
    ClearStructure(@Dashes(0), Dashed) : DashPart(@Dashes(0), way(), count, 0, total) : DashCount = 1 : ProcedureReturn #True
  EndIf
  For i = Bool(joined) To n - 1
    k = DashCount : ClearStructure(@Dashes(k), Dashed) : DashPart(@Dashes(k), way(), count, from(i), till(i))
    If joined And i = n - 1 : DashPart(@Dashes(k), way(), count, from(0), till(0)) : EndIf
    DashCount + 1
  Next
  ProcedureReturn #False
EndProcedure

Procedure DashSamples(around, samples) ; around = die Kontur ist geschlossen und ganz da
  Protected x, y, sx, sy, i, k, total, px.d, py.d
  Protected Dim s.Segment(1300), Dim hits.b(#W * #H * samples * samples)
  For k = 0 To DashCount - 1
    With Dashes(k)
      CopyMemory(@\s[0], @s(0), \count * SizeOf(Segment))
      For y = 0 To #H * samples - 1
        py = (y + 0.5) / samples : If py < \top Or py > \bottom : Continue : EndIf
        For x = 0 To #W * samples - 1
          px = (x + 0.5) / samples : If px < \left Or px > \right : Continue : EndIf
          i = y * #W * samples + x
          If hits(i) = 0 : hits(i) = InStroke(s(), \count, around, @stroke, px, py) : EndIf
        Next
      Next
    EndWith
  Next
  For y = 0 To #H - 1 : For x = 0 To #W - 1
    total = 0
    For sy = 0 To samples - 1 : For sx = 0 To samples - 1 : total + hits((y * samples + sy) * #W * samples + x * samples + sx) : Next : Next
    Reference(y * #W + x) = total * 255 / (samples * samples)
  Next : Next
EndProcedure

Procedure DashSet(text$, offset.d = 0, path.d = 0)
  Protected i
  dash\count = CountString(text$, " ") + 1 : dash\lengths = @Lengths() : dash\offset = offset : dash\path = path
  For i = 1 To dash\count : Lengths(i - 1) = ValF(StringField(text$, i, " ")) : Next
EndProcedure

Procedure DashCheck(closed, samples = 8)
  Protected count = PolyCount - 1, around
  If closed : Poly(PolyCount) = Poly(0) : count + 1 : EndIf
  around = DashReference(count, closed) : DashSamples(around, samples)
  Draw(Path::#NonZero, @stroke, @dash) : Compare()
EndProcedure

Define period.d, dotted, jump, limit, name$
For k = 0 To 3
  most = 0 : average = 0 : dotted = 0
  limit = 32 - 16 * Bool(k = 3) ; Kurven rechnen am längsten
  For n = 1 To limit
    PathReset() : Clear() : stroke\half = (Random(80) + 8) / 32 : stroke\miter = 1 + Random(6) : stroke\cap = Random(2) : stroke\join = k % 3
    dash\count = 2 + 2 * Random(2) : dash\lengths = @Lengths() : period = 0
    For i = 0 To dash\count - 1 : Lengths(i) = Random(60) / 4 : If Random(4) = 0 : Lengths(i) = 0 : EndIf : period + Lengths(i) : Next
    If period < 6 : Lengths(1) + 8 : period + 8 : EndIf
    dash\offset = 0 : If Random(1) : dash\offset = Random(period * 4 - 1) / 4 : EndIf
    closed = Bool(Random(1)) : dash\path = 0
    If k = 3 ; Kurven
      closed = 0 : stroke\join = Path::#Round : stroke\half = (Random(40) + 8) / 32
      MoveTo(Random(#W), Random(#H))
      For j = 0 To Random(1) : CurveTo(Random(#W), Random(#H), Random(#W), Random(#H), Random(#W), Random(#H)) : Next
    Else
      count = 2 + Random(3)
      For i = 0 To count
        Repeat
          p(i)\x = Random(#W * 4) / 4 : p(i)\y = Random(#H * 4) / 4
        Until i = 0 Or Pow(p(i)\x - p(i - 1)\x, 2) + Pow(p(i)\y - p(i - 1)\y, 2) > 9
        If i = 0 : MoveTo(p(i)\x, p(i)\y) : Else : LineTo(p(i)\x, p(i)\y) : EndIf
      Next
      If closed And Pow(p(0)\x - p(count)\x, 2) + Pow(p(0)\y - p(count)\y, 2) < 9 : closed = 0 : EndIf
      If closed : AddCommand(Path::#Close) : EndIf
    EndIf
    If Random(3) = 0 : dash\path = period * (1 + Random(12)) / 2 : EndIf
    DashCheck(closed) : dotted + DashCount
    average + Sum / (#W * #H)
    If Worst > most : most = Worst : detail$ = ": " + Str(Worst) + " bei Nummer " + Str(n) : EndIf
  Next
  detail$ = detail$ + ", " + Str(dotted) + " Striche"
  PrintN("      gestrichelt " + Str(k) + ": größte Abweichung " + Str(most) + ", im Mittel " + StrD(average / limit, 3) + ", " + Str(dotted) + " Striche")
  If k < 3 : name$ = kinds$(k) : Else : name$ = "Kurven" : EndIf
  Check(Bool(most <= 40 And average / limit < 0.5), "gestrichelte Konturen, " + name$ + ", gleich Referenz", detail$)
Next

; Rechteck, dessen Seiten genau in das Muster passen: An den Ecken entscheidet sonst die Rundung
Procedure DashRect(x.d, y.d, w.d, h.d)
  PathReset() : Clear() : MoveTo(x, y) : LineTo(x + w, y) : LineTo(x + w, y + h) : LineTo(x, y + h) : AddCommand(Path::#Close)
EndProcedure
Procedure DashFits(text$, offset.d, path.d, name$)
  DashRect(8, 8, 40, 30) : DashSet(text$, offset, path) : DashCheck(#True, 4 + 4 * Bool(path > 0))
  Check(Bool(Worst <= 40 And Sum / (#W * #H) < 0.5), "Rechteck, " + name$, ": " + Str(Worst) + ", " + Str(DashCount) + " Striche")
EndProcedure
stroke\half = 3 : stroke\miter = 4 : stroke\join = Path::#Miter
For k = 0 To 2
  stroke\cap = k
  DashFits("10 10", 0, 0, "Strich beginnt an der Ecke, Enden " + Str(k)) : DashFits("10 10", 10, 0, "Strich endet an der Ecke, Enden " + Str(k))
  DashFits("10 10", 5, 0, "Strich über die Ecke, Enden " + Str(k)) : DashFits("0 10", 0, 0, "Punkte, Enden " + Str(k)) : DashFits("10 0", 0, 0, "ohne Lücke, Enden " + Str(k))
  DashFits("200 10", 0, 0, "ein Strich ganz herum, Enden " + Str(k)) : DashFits("140 10", 0, 0, "ein Strich genau so lang, Enden " + Str(k)) : DashFits("30 200", 20, 0, "nur am Anfang, Enden " + Str(k))
  DashFits("10 0 0 14", 10, 0, "Punkt am Anfang nach einer Lücke ohne Länge, Enden " + Str(k)) : DashFits("0 14 10 14", 0, 0, "Punkt am Anfang, Strich bis dorthin, Enden " + Str(k))
  DashFits("1 1", 0, 14, "mit Länge des Pfads, Enden " + Str(k)) : DashFits("0.1 0.2", 0.05, 4.2, "Zehntel mit Länge des Pfads, Enden " + Str(k)) : DashFits("200 10", 205, 0, "Lücke ganz herum, Enden " + Str(k))
Next

; Hört die Linie kurz nach einer runden Ecke auf, bleibt ihr Ende gerade
stroke\half = 10 : stroke\cap = Path::#Butt : stroke\join = Path::#Round
PathReset() : Clear() : MoveTo(2, 20) : LineTo(40, 20) : LineTo(40, 47) : DashSet("40 500") : DashCheck(#False)
Check(Bool(Worst <= 40 And Pixel(46, 25) = 0 And Pixel(36, 28)), "Strich endet kurz nach einer runden Ecke", ": " + Str(Worst))
PathReset() : Clear() : MoveTo(2, 20) : LineTo(40, 20) : LineTo(40, 22) : Draw(Path::#NonZero, @stroke)
Check(Bool(Pixel(46, 25) = 0 And Pixel(36, 28) And Pixel(46, 17)), "auch die durchgezogene Linie") : stroke\join = Path::#Miter : stroke\half = 3

; Skala eines Drehreglers: Schmale Striche einer breiten Linie zeigen am besten, ob die Richtung stimmt
stroke\half = 8 : stroke\cap = Path::#Butt : PathReset() : Clear() : MoveTo(20, 24) : CurveTo(20, 17.3726, 25.3726, 12, 32, 12) : CurveTo(38.6274, 12, 44, 17.3726, 44, 24)
DashSet("1.5 3.3") : DashCheck(#False) : Check(Bool(Worst <= 40 And Sum / (#W * #H) < 1), "Skala auf einem kleinen Kreis", ": " + Str(Worst) + ", im Mittel " + StrD(Sum / (#W * #H), 3)) : stroke\half = 3

; Dreht oder verschiebt sich die Rundung, ändert sich das Bild nicht sprunghaft
ok = #True : stroke\cap = Path::#Butt
For n = 1 To 300
  DashRect(8.1, 8.3, 39.6, 29.7) : DashSet("9.9 9.9", 0) : Draw(Path::#NonZero, @stroke, @dash)
  If n = 1 : CopyMemory(*Target, *once, MemorySize(*Target)) : EndIf
  For i = 0 To PointCount * 2 - 1 : Points(i) + (Random(2) - 1) * 0.000002 : Next
  Clear() : Draw(Path::#NonZero, @stroke, @dash) : jump = 0
  For i = 0 To MemorySize(*Target) - 1 : j = PeekA(*Target + i) - PeekA(*once + i) : If Abs(j) > jump : jump = Abs(j) : EndIf : Next
  If jump > 4 : ok = #False : EndIf
Next
Check(ok, "Rundung an den Ecken fällt nicht auf")

; Zwei Teilpfade: Das Muster beginnt jedes Mal von vorn
stroke\half = 2
PathReset() : Clear() : MoveTo(4, 10) : LineTo(60, 10) : MoveTo(4, 30) : LineTo(60, 30) : DashSet("7 6", 3) : Draw(Path::#NonZero, @stroke, @dash) : ok = #True
For x = 0 To #W - 1 : If Pixel(x, 10) <> Pixel(x, 30) : ok = #False : EndIf : Next
Check(Bool(ok And Pixel(6, 10) And Pixel(10, 10) = 0 And Pixel(15, 10)), "Muster beginnt in jedem Teilpfad von vorn")

; Was nicht zu stricheln ist, bleibt durchgezogen
Procedure DashSolid(name$)
  Clear() : Draw(Path::#NonZero, @stroke) : CopyMemory(*Target, *once, MemorySize(*Target)) : Clear() : Draw(Path::#NonZero, @stroke, @dash)
  Check(CompareMemory(*Target, *once, MemorySize(*Target)), name$)
EndProcedure
PathReset() : MoveTo(4, 10) : LineTo(60, 10) : LineTo(30, 40)
DashSet("0 0") : DashSolid("Muster ohne Länge") : DashSet("0.0001 0.0001") : DashSolid("zu viele Striche") : dash\count = 0 : DashSolid("kein Muster")
PathReset() : MoveTo(20, 20) : LineTo(20, 20) : stroke\cap = Path::#Round : DashSet("5 5") : DashSolid("Pfad ohne Länge")
PathReset() : MoveTo(8, 8) : LineTo(40, 8) : LineTo(40, 30) : AddCommand(Path::#Close) : stroke\cap = Path::#Square : DashSet("500 5") : DashSolid("Strich länger als der geschlossene Pfad")

; Speichermangel: alle Striche oder keiner
PathReset() : MoveTo(2, 2) : For i = 1 To 40 : LineTo(Random(#W * 8) / 8, Random(#H * 8) / 8) : Next : AddCommand(Path::#Close)
DashSet("3 2") : Clear() : Draw(Path::#NonZero, @stroke, @dash) : CopyMemory(*Target, *once, MemorySize(*Target)) : ok = #True : missing = 0
For n = 1 To 40
  Clear() : Path::FailAt(n) : i = Draw(Path::#NonZero, @stroke, @dash) : Path::FailAt(0)
  If i = 0 : missing + 1 : Dim Reference(#W * #H) : Compare() : If Worst : ok = #False : EndIf
  ElseIf CompareMemory(*Target, *once, MemorySize(*Target)) = 0 : ok = #False : EndIf
Next
Check(Bool(ok And missing > 8), "Speichermangel beim Stricheln", ", ohne Form " + Str(missing))

; --- Verläufe ---

Define *row = AllocateMemory(4096), t.d, Dim colors.l(255), angle.d, a.d, b.d, e.d, f.d, u.d, v.d
For i = 0 To 255 : colors(i) = $FF000000 | i * $010101 : Next
paint\colors = @colors() : ok = #True
For n = 1 To 3000
  paint\type = 1 + Random(1) : count = 1 + Random(60) : x = Random(400) - 200 : y = Random(400) - 200
  For i = 0 To 5 : paint\matrix[i] = (Random(2000) - 1000) / 100000 : Next : paint\matrix[4] * 60 : paint\matrix[5] * 60
  Path::GradientRow(*row, @paint, x, y, count)
  For i = 0 To count - 1
    u = paint\matrix[0] * (x + i + 0.5) + paint\matrix[2] * (y + 0.5) + paint\matrix[4]
    v = paint\matrix[1] * (x + i + 0.5) + paint\matrix[3] * (y + 0.5) + paint\matrix[5]
    If paint\type = Path::#Radial : u = Sqr(u * u + v * v) : EndIf
    If u < 0 : u = 0 : ElseIf u > 1 : u = 1 : EndIf
    j = PeekL(*row + i * 4) & 255
    If Abs(u * 255 - j) > 0.51 : ok = #False : EndIf
  Next
Next
Check(ok, "Verläufe gleich Referenz")

; --- Zahlen, mit denen niemand rechnet ---

Procedure.f Weird()
  Protected bits.l
  Select Random(9)
    Case 0 : bits = $7F800000 ; unendlich
    Case 1 : bits = $FF800000
    Case 2 : bits = $7FC00000 ; NaN
    Case 3 : bits = $7F7FFFFF ; größte Zahl
    Case 4 : bits = $FF7FFFFF
    Case 5 : bits = 1         ; kleinste Zahl
    Case 6 : bits = Random($7FFFFFFF) ! (Random(1) << 31)
    Default : ProcedureReturn Random(80) - 10
  EndSelect
  ProcedureReturn PeekF(@bits)
EndProcedure

Define Dim matrix.f(5)
ok = #True
For n = 1 To 6000
  PathReset() : Clear() : RandomClip()
  For i = 0 To Random(4)
    AddCommand(Path::#Move) : AddPoint(0, 0)
    For j = 0 To Random(4)
      k = 1 + Random(2) : AddCommand(k)
      If k = Path::#Line : AddPoint(0, 0) : ElseIf k = Path::#Cubic : AddPoint(0, 0) : AddPoint(0, 0) : AddPoint(0, 0) : EndIf
    Next
  Next
  For i = 0 To PointCount * 2 - 1 : Points(i) = Weird() : Next
  CopyArray(Identity(), matrix()) : If Random(1) : matrix(Random(5)) = Weird() : EndIf
  paint\type = Random(2) : For i = 0 To 5 : paint\matrix[i] = Weird() : Next
  stroke\half = Abs(Weird()) : stroke\miter = Weird() : stroke\cap = Random(2) : stroke\join = Random(2)
  Path::PathDraw(@canvas, @Commands(), CommandCount, @Points(), @matrix(), 0, Path::#EvenOdd, @paint, 0)
  Path::PathDraw(@canvas, @Commands(), CommandCount, @Points(), @matrix(), @stroke, Path::#NonZero, @paint, 0)
  dash\count = 2 + 2 * Random(3) : dash\offset = Random(50) : dash\path = Random(1) * Random(100) : For i = 0 To dash\count - 1 : Lengths(i) = Abs(Weird()) : If Not Lengths(i) <= 1e30 : Lengths(i) = 1e30 : EndIf : Next
  Path::PathDraw(@canvas, @Commands(), CommandCount, @Points(), @matrix(), @stroke, Path::#NonZero, @paint, @dash)
  Dim Reference(#W * #H) : Compare() : If Worst = 999 : ok = #False : EndIf
Next
Check(ok, "6000 Pfade mit unendlichen, winzigen und ungültigen Zahlen bleiben im Clip")

PathReset() : Clear() : MoveTo(-1e12, -1e12) : LineTo(1e12, -1e12) : LineTo(1e12, 1e12) : LineTo(-1e12, 1e12) : Draw(Path::#NonZero)
For i = 0 To #W * #H - 1 : Reference(i) = 255 : Next : Compare()
CheckQuad(Worst, 0, "riesiges Rechteck deckt alles")

; --- Fester Wert: halb gedeckte Pixel ---

PathReset() : Clear() : MoveTo(10.5, 10) : LineTo(20, 10) : LineTo(20, 20.5) : LineTo(10.5, 20.5)
Draw(Path::#NonZero)
Check(Bool(Pixel(10, 15) >> 24 = 128 And Pixel(15, 20) >> 24 = 128 And Pixel(10, 20) >> 24 = 64 And Pixel(15, 15) >> 24 = 255 And Pixel(20, 15) = 0 And Pixel(9, 15) = 0), "Rechteck auf halben Pixeln")
; Punkte ohne Länge: nur mit runden oder eckigen Enden zu sehen
For k = 0 To 2
  PathReset() : Clear() : MoveTo(20, 20) : LineTo(20, 20)
  stroke\half = 4 : stroke\miter = 4 : stroke\cap = k : stroke\join = 0
  Draw(Path::#NonZero, @stroke)
  Check(Bool(Bool(Pixel(20, 20)) = Bool(k > 0) And Bool(Pixel(16, 16)) = Bool(k = 2)), "Linie ohne Länge, Enden " + Str(k))
Next

; --- Bilder: Prüfung der Eingabe, Ebenen, Wiederverwendung ---

Define shape.Path::Shape, layer.Path::Shape, picture, other, slot, before, Dim tints.l(255)
Procedure ShapeInit(*shape.Path::Shape, color)
  ClearStructure(*shape, Path::Shape)
  *shape\matrix[0] = 1 : *shape\matrix[3] = 1 : *shape\clip[0] = -1e30 : *shape\clip[1] = -1e30 : *shape\clip[2] = 1e30 : *shape\clip[3] = 1e30
  *shape\fill\type = 1 : *shape\fill\color = color : *shape\line\half = 1 : *shape\line\miter = 4
  *shape\commands = @Commands() : *shape\points = @Points() : *shape\commandCount = CommandCount : *shape\pointCount = PointCount
EndProcedure
Procedure CheckAdd(picture, *shape, error, name$)
  Protected result = Path::PictureAdd(picture, *shape)
  Check(Bool(result = Bool(error = 0) And Path::LastError() = error), name$, ": " + Str(Path::LastError()))
EndProcedure
before = Path::Count()
picture = Path::PictureCreate(32, 24)
Check(Bool(Path::PictureWidth(picture) = 32 And Path::PictureHeight(picture) = 24), "Größe des Bildes")
Check(Bool(Path::PictureWidth(4711) = 0 And Path::LastError() = Path::#ErrorCode_InvalidHandle), "Breite ohne Bild")
Check(Bool(Path::PictureHeight(4711) = 0 And Path::LastError() = Path::#ErrorCode_InvalidHandle), "Höhe ohne Bild")
PathReset() : MoveTo(4, 4) : LineTo(20, 4) : LineTo(20, 20) : LineTo(4, 20) : AddCommand(Path::#Close)
ShapeInit(@shape, $FFFF0000)
CheckAdd(4711, @shape, Path::#ErrorCode_InvalidHandle, "Form ohne Bild")
CheckAdd(picture, @shape, 0, "Form anhängen")
shape\pointCount - 1 : CheckAdd(picture, @shape, Path::#ErrorCode_InvalidSvg, "zu wenige Punkte") : shape\pointCount + 1
shape\commandCount = 0 : CheckAdd(picture, @shape, Path::#ErrorCode_InvalidSvg, "keine Kommandos") : shape\commandCount = CommandCount
Commands(0) = Path::#Line : CheckAdd(picture, @shape, Path::#ErrorCode_InvalidSvg, "erstes Kommando ist kein Move")
Commands(0) = Path::#Move : Commands(2) = 4 : CheckAdd(picture, @shape, Path::#ErrorCode_InvalidSvg, "unbekanntes Kommando") : Commands(2) = 1
Commands(2) = 4 : ok = #True ; egal, wie viele Punkte dabei stehen
For i = 0 To 300 : shape\pointCount = i : If Path::PictureAdd(picture, @shape) : ok = #False : EndIf : Next
Check(ok, "unbekanntes Kommando mit jeder Zahl von Punkten") : Commands(2) = 1 : shape\pointCount = PointCount
shape\commandCount = 1000001 : CheckAdd(picture, @shape, Path::#ErrorCode_PictureTooBig, "zu viele Kommandos") : shape\commandCount = CommandCount
Define infinite.d = 1e300, Dim many.f(257) : infinite * infinite
Procedure CheckDash(picture, *shape.Path::Shape, count, value.f, place, error, name$)
  Protected Dim part.f(257), i
  For i = 0 To 257 : part(i) = 2 : Next
  If place >= 0 : part(place) = value : EndIf
  *shape\stroke\type = 1 : *shape\stroke\color = $FF00FF00 : *shape\dash\lengths = @part() : *shape\dash\count = count
  If place = -1 : *shape\dash\offset = value : EndIf : If place = -2 : *shape\dash\path = value : EndIf
  CheckAdd(picture, *shape, error, "Muster: " + name$)
  *shape\dash\offset = 0 : *shape\dash\path = 0 : *shape\dash\count = 0
EndProcedure
other = Path::PictureCreate(10, 10)
CheckDash(other, @shape, 1, 2, 0, Path::#ErrorCode_InvalidSvg, "ungerade Zahl") : CheckDash(other, @shape, -2, 2, 0, Path::#ErrorCode_InvalidSvg, "negative Zahl")
CheckDash(other, @shape, 258, 2, 0, Path::#ErrorCode_InvalidSvg, "258 Längen") : CheckDash(other, @shape, 256, 2, 0, 0, "256 Längen")
For i = -2 To 1
  CheckDash(other, @shape, 2, -1, i, Path::#ErrorCode_InvalidSvg, "negativ " + Str(i)) : CheckDash(other, @shape, 2, infinite, i, Path::#ErrorCode_InvalidSvg, "unendlich " + Str(i))
  CheckDash(other, @shape, 2, infinite - infinite, i, Path::#ErrorCode_InvalidSvg, "ungültig " + Str(i)) : CheckDash(other, @shape, 2, 1e30, i, 0, "sehr groß " + Str(i)) : CheckDash(other, @shape, 2, 0, i, 0, "null " + Str(i))
Next
Path::ObjectFree(other)
; Auch Längen zählen zur Größe eines Bildes, sonst belegte eine kleine Datei beliebig viel Speicher
other = Path::PictureCreate(10, 10) : shape\stroke\type = 1 : shape\dash\lengths = @many() : shape\dash\count = 256
For i = 1 To 4000 : If Path::PictureAdd(other, @shape) = 0 : Break : EndIf : Next
Check(Bool(i > 3000 And i < 4000 And Path::LastError() = Path::#ErrorCode_PictureTooBig), "zu viele Längen", ": " + Str(i)) : Path::ObjectFree(other)
ShapeInit(@shape, $FFFF0000)
; Ein Bild behält das Muster, auch wenn die Zahlen danach andere sind, und strichelt nur die Kontur
For k = 0 To 1
  other = Path::PictureCreate(#W, #H) : shape\stroke\type = 1 : shape\stroke\color = $FF00FF00 : shape\line\half = 1 : shape\behind = k
  DashSet("4 4") : CopyStructure(@dash, @shape\dash, Path::Dash) : Path::PictureAdd(other, @shape) : Lengths(0) = 99 : ClearStructure(@shape\dash, Path::Dash)
  Clear() : Path::PictureDraw(@slot, other, @canvas, 0, 0, #W, #H, 0, 255) : Path::ObjectFree(other) : Path::SlotFree(@slot)
  Check(Bool(Pixel(6, 3) = $FF00FF00 And Pixel(10, 3) = 0 And Pixel(14, 3) = $FF00FF00 And Pixel(10, 4) = $FFFF0000 And Pixel(14, 4) = $FF00FF00 - k * $FF00FF00 + k * $FFFF0000), "Bild mit gestrichelter Kontur" + Str(k), ": " + Hex(Pixel(6, 3)) + " " + Hex(Pixel(10, 3)) + " " + Hex(Pixel(14, 3)) + " " + Hex(Pixel(10, 4)) + " " + Hex(Pixel(14, 4)))
Next
ShapeInit(@shape, $FFFF0000)
layer\type = 2 : CheckAdd(picture, @layer, Path::#ErrorCode_InvalidSvg, "Ende ohne Ebene")
layer\type = 1 : layer\opacity = 0.5
other = Path::PictureCreate(10, 10)
For i = 1 To 16 : Path::PictureAdd(other, @layer) : Next
CheckAdd(other, @layer, Path::#ErrorCode_PictureTooBig, "17 Ebenen")
Path::ObjectFree(other)
Define *many = AllocateMemory(400000), *places = AllocateMemory(400000 * 8)
FillMemory(*many, 400000, Path::#Line) : PokeA(*many, Path::#Move)
shape\commands = *many : shape\points = *places : shape\commandCount = 400000 : shape\pointCount = 400000
other = Path::PictureCreate(10, 10)
CheckAdd(other, @shape, 0, "Form mit 400.000 Punkten") : CheckAdd(other, @shape, Path::#ErrorCode_PictureTooBig, "zwei davon sind zu viel")
Path::ObjectFree(other)

; Zwei überlappende Flächen mit gemeinsamer Deckkraft: Überlappung nicht dunkler
layer\type = 1 : CheckAdd(picture, @layer, 0, "Ebene beginnen")
For i = 0 To PointCount - 1 : Points(i * 2) + 8 : Next
ShapeInit(@shape, $FF00FF00) : Path::PictureAdd(picture, @shape)
ShapeInit(@shape, $FF0000FF) : shape\fill\type = 2 : shape\matrix[4] = 2 : Path::PictureAdd(picture, @shape)
layer\type = 2 : CheckAdd(picture, @layer, 0, "Ebene beenden")
Clear() : Path::PictureDraw(@slot, picture, @canvas, 0, 0, 32, 24, $FF102030, 255)
CheckQuad(Pixel(6, 10), $FFFF0000, "Form unter der Ebene")
CheckQuad(Pixel(12, 10), $FF7F8000, "Ebene mit halber Deckkraft über Rot")
CheckQuad(Pixel(16, 10), $FF871018, "Farbe des Controls in der Ebene")
CheckQuad(Pixel(24, 10), $80081018, "Ebene auf leerem Grund")
CheckQuad(Pixel(2, 10), 0, "neben den Formen")
Define kept = slot
Clear() : Path::PictureDraw(@slot, picture, @canvas, 0, 0, 32, 24, $FF102030, 128)
Check(Bool(slot = kept And Pixel(6, 10) = $80800000), "gleiche Größe und Farbe: Pixel wiederverwendet, mit Deckkraft")
Path::PictureDraw(@slot, picture, @canvas, 0, 0, 32, 24, $FF102031, 255)
Clear() : Path::PictureDraw(@slot, picture, @canvas, 0, 0, 64, 48, $FF102031, 255)
Check(Bool(Pixel(12, 20) = $FFFF0000 And Pixel(5, 20) = 0), "doppelte Größe")
Clear() : Path::PictureDraw(@slot, picture, @canvas, 0, 0, 64, 24, $FF102031, 255)
Check(Bool(Pixel(22, 10) = $FFFF0000 And Pixel(18, 10) = 0), "breiter als das Bild: mittig")
; Ränder zählen nur auf einem Brett, in einem Control bleibt die Form, wo sie ist
Define anchored.Path::Shape, anchoredSlot
ShapeInit(@anchored, $FF00FF00) : anchored\edges = 2 | 8 : other = Path::PictureCreate(32, 24) : CheckAdd(other, @anchored, 0, "Form mit Rändern")
Clear() : Path::PictureDraw(@anchoredSlot, other, @canvas, 0, 0, 32, 24, 0, 255) : Path::SlotFree(@anchoredSlot) : Path::ObjectFree(other)
Check(Bool(Pixel(12, 4) = $FF00FF00 And Pixel(27, 19) = $FF00FF00 And Pixel(11, 4) = 0 And Pixel(28, 19) = 0 And Pixel(27, 20) = 0), "Form mit Rändern im Control unverändert")
Clear() : Path::PictureDraw(@slot, picture, @canvas, 0, 0, 16, 24, $FF102031, 255)
Check(Bool(Pixel(3, 11) = $FFFF0000 And Pixel(22, 10) = 0), "nur die Breite ist anders")
Define *slim = AllocateMemory(32 * 24 * 4)
other = Path::PictureCreate(32, 24) : PathReset() : MoveTo(-90, -90) : LineTo(90, -90) : LineTo(90, 90) : LineTo(-90, 90)
ShapeInit(@shape, 0) : For i = 0 To 255 : tints(i) = $FF000000 | i * $010101 : Next
shape\fill\type = 4 : shape\fill\colors = @tints() : shape\fill\matrix[0] = 0.02 : shape\fill\matrix[2] = 0.01
Path::PictureAdd(other, @shape)
Clear() : Path::PictureDraw(@slot, other, @canvas, 0, 0, 32, 24, 0, 255)
For y = 0 To 23 : For x = 0 To 31 : PokeL(*slim + (y * 32 + x) * 4, Pixel(x, y)) : Next : Next
Clear() : Path::PictureDraw(@slot, other, @canvas, 0, 0, 64, 24, 0, 255) : ok = #True
For y = 0 To 23
  For x = 0 To 63
    If x < 16 Or x > 47 : i = 0 : Else : i = PeekL(*slim + (y * 32 + x - 16) * 4) & $FFFFFFFF : EndIf
    If Pixel(x, y) <> i : ok = #False : EndIf
  Next
Next
Check(Bool(ok And PeekL(*slim) <> PeekL(*slim + 124)), "Verlauf wandert mit dem Bild, daneben bleibt es leer")
Path::ObjectFree(other)
Path::ObjectFree(picture)
CheckQuad(Path::Count(), before + 2, "Bild freigegeben, übrig sind die Pixel und die Tabelle")
Path::SlotFree(@slot)

; --- Farben des Designs: stehen erst beim Zeichnen fest ---

Structure Stop ; PICSTOP
  offset.f
  type.l
  color.l
  reserved.l
EndStructure
Define Dim roles.l(7), Dim stops.Stop(65), kind, first, lastColor, expected, t.d, shift, c1, c2, worst2
For i = 0 To 7 : roles(i) = $FF000000 | ((i + 1) * $1F1A0B) : Next : Path::SetColors(@roles())
PathReset() : MoveTo(0, 0) : LineTo(32, 0) : LineTo(32, 24) : LineTo(0, 24) : AddCommand(Path::#Close)
For i = 0 To 7
  other = Path::PictureCreate(32, 24) : ShapeInit(@shape, $FF000000 | i) : shape\fill\type = 3 : CheckAdd(other, @shape, 0, "Farbe " + Str(i) + " des Designs")
  Clear() : Path::PictureDraw(@slot, other, @canvas, 0, 0, 32, 24, 0, 255) : CheckQuad(Pixel(5, 5), roles(i) & $FFFFFFFF, "gezeichnet") : Path::SlotFree(@slot) : Path::ObjectFree(other)
Next
other = Path::PictureCreate(32, 24) : ShapeInit(@shape, $80000003) : shape\fill\type = 3
CheckAdd(other, @shape, 0, "halb durchsichtig") : Clear() : Path::PictureDraw(@slot, other, @canvas, 0, 0, 32, 24, 0, 255) : kept = slot
CheckQuad(Pixel(5, 5) >> 24, $80, "halbe Deckkraft") : Clear() : Path::PictureDraw(@slot, other, @canvas, 0, 0, 32, 24, 0, 255) : CheckQuad(slot, kept, "gleiche Farben: Pixel wiederverwendet")
PokeL(slot + 16, $FFABCDEF) : Clear() : Path::PictureDraw(@slot, other, @canvas, 0, 0, 32, 24, 0, 255) : CheckQuad(Pixel(0, 0), $FFABCDEF, "und nicht neu gerechnet")
roles(3) = $FFFFFFFF : Path::SetColors(@roles()) : Clear() : Path::PictureDraw(@slot, other, @canvas, 0, 0, 32, 24, 0, 255) : CheckQuad(Pixel(5, 5), $80808080, "andere Farben: neu gerechnet") : Path::SlotFree(@slot) : Path::ObjectFree(other)
other = Path::PictureCreate(32, 24) : ShapeInit(@shape, 2) : shape\fill\type = 6 : shape\fill\colors = @stops()
For i = 0 To 1 : stops(i)\offset = i : stops(i)\type = 3 : stops(i)\color = $FF000003 : Next : CheckAdd(other, @shape, 0, "Verlauf mit Farben des Designs")
Clear() : Path::PictureDraw(@slot, other, @canvas, 0, 0, 32, 24, 0, 255) : CheckQuad(Pixel(5, 5), $FFFFFFFF, "gezeichnet")
roles(3) = $FF102030 : Path::SetColors(@roles()) : Clear() : Path::PictureDraw(@slot, other, @canvas, 0, 0, 32, 24, 0, 255) : CheckQuad(Pixel(5, 5), $FF102030, "auch er wird neu gerechnet") : Path::SlotFree(@slot) : Path::ObjectFree(other)
; Ein Bild ohne solche Farben behält seine Pixel, erkennbar an einem absichtlich verfälschten
other = Path::PictureCreate(32, 24) : ShapeInit(@shape, $FF123456) : Path::PictureAdd(other, @shape) : Clear() : Path::PictureDraw(@slot, other, @canvas, 0, 0, 32, 24, 0, 255)
PokeL(slot + 16, $FFABCDEF) : Path::SetColors(@roles()) : Clear() : Path::PictureDraw(@slot, other, @canvas, 0, 0, 32, 24, 0, 255) : CheckQuad(Pixel(0, 0), $FFABCDEF, "ohne Farben des Designs bleiben die Pixel") : Path::SlotFree(@slot)
; Ungültiges käme beim Zeichnen aus einer Tabelle, die es nicht gibt
ShapeInit(@shape, $FF000008) : shape\fill\type = 3 : CheckAdd(other, @shape, Path::#ErrorCode_InvalidSvg, "unbekannte Farbe") : shape\fill\type = 8 : CheckAdd(other, @shape, Path::#ErrorCode_InvalidSvg, "unbekannte Art")
ShapeInit(@shape, 0) : shape\stroke\type = 3 : shape\stroke\color = 9 : CheckAdd(other, @shape, Path::#ErrorCode_InvalidSvg, "unbekannte Farbe der Kontur")
For i = 0 To 65 : stops(i)\offset = i / 63 : stops(i)\type = 1 : Next
ShapeInit(@shape, 0) : shape\fill\type = 6 : shape\fill\colors = @stops() : CheckAdd(other, @shape, Path::#ErrorCode_InvalidSvg, "Verlauf ohne Stellen")
shape\fill\color = 65 : CheckAdd(other, @shape, Path::#ErrorCode_InvalidSvg, "65 Stellen") : shape\fill\color = -1 : CheckAdd(other, @shape, Path::#ErrorCode_InvalidSvg, "negative Zahl von Stellen") : shape\fill\color = 64 : CheckAdd(other, @shape, 0, "64 Stellen")
stops(63)\type = 0 : CheckAdd(other, @shape, Path::#ErrorCode_InvalidSvg, "Stelle ohne Farbe") : stops(63)\type = 4 : CheckAdd(other, @shape, Path::#ErrorCode_InvalidSvg, "Verlauf im Verlauf")
stops(63)\type = 3 : stops(63)\color = $FF000008 : CheckAdd(other, @shape, Path::#ErrorCode_InvalidSvg, "Stelle mit unbekannter Farbe") : Path::ObjectFree(other)

; Verläufe aus Stellen gegen dieselbe Rechnung in PureBasic, 256 Pixel breit, je Pixel eine Farbe
RandomSeed(181) : ok = #True : PathReset() : MoveTo(0, 0) : LineTo(256, 0) : LineTo(256, 2) : LineTo(0, 2) : AddCommand(Path::#Close)
For n = 1 To 200
  count = 1 + Random(5) : If n % 20 = 0 : count = 64 : EndIf : t = Random(300) / 1000 : If n % 3 = 0 : t = 0 : EndIf
  For i = 0 To count - 1
    stops(i)\offset = t : If Random(3) : t + Random(1000) / 1000 / count : EndIf : If t > 1 Or n % 7 = 0 And i = count - 2 : t = 1 : EndIf
    stops(i)\type = 1 + Random(2) : stops(i)\color = Random($FFFFFF) | Random(255) << 24 : If stops(i)\type = 3 : stops(i)\color = stops(i)\color & $FF000000 | Random(7) : EndIf
  Next
  For i = 0 To 7 : roles(i) = $FF000000 | Random($FFFFFF) : Next : Path::SetColors(@roles())
  ShapeInit(@shape, count) : shape\fill\type = 6 : shape\fill\colors = @stops() : shape\fill\matrix[0] = 1 / 255 : shape\fill\matrix[4] = -0.5 / 255
  other = Path::PictureCreate(256, 2) : If Path::PictureAdd(other, @shape) = 0 : ok = #False : EndIf
  Path::PictureDraw(@slot, other, @canvas, 0, 0, 256, 2, $FF405060, 255)
  For x = 0 To 255
    t = x / 255 : k = 0 : While k < count : If stops(k)\offset > t : Break : EndIf : k + 1 : Wend
    first = k - 1 : lastColor = k : If k = 0 : first = 0 : ElseIf k = count : lastColor = k - 1 : EndIf
    For i = 0 To 1
      j = first : If i : j = lastColor : EndIf
      Select stops(j)\type
        Case 1 : c1 = stops(j)\color
        Case 2 : c1 = stops(j)\color & $FF000000 | $405060
        Case 3 : c1 = (stops(j)\color & $FF000000) | (roles(stops(j)\color & $FFFFFF) & $FFFFFF)
      EndSelect
      If i = 0 : c2 = c1 : EndIf
    Next ; c2 = links, c1 = rechts
    If first <> lastColor : t = (t - stops(first)\offset) / (stops(lastColor)\offset - stops(first)\offset) : Else : t = 0 : EndIf
    expected = (c2 >> 24 & 255) + ((c1 >> 24 & 255) - (c2 >> 24 & 255)) * t
    For shift = 0 To 24 Step 8 ; die fertigen Pixel sind vormultipliziert
      i = (PeekL(slot + 16 + x * 4) >> shift & 255) : k = c2 >> shift & 255
      If shift < 24 : j = (k + ((c1 >> shift & 255) - k) * t) * expected / 255 : Else : j = expected : EndIf
      If Abs(i - j) > worst2 : worst2 = Abs(i - j) : EndIf
    Next
  Next
  Path::SlotFree(@slot) : Path::ObjectFree(other)
Next
Check(Bool(ok And worst2 <= 2), "200 Verläufe aus Stellen wie in der Referenz", ": Abweichung " + Str(worst2))

; Clip in Bildeinheiten, Streifen gleich dem Ganzen
Define *whole = AllocateMemory(MemorySize(*Target)), big
picture = Path::PictureCreate(64, 48)
For n = 1 To 12
  PathReset() : MoveTo(Random(64), Random(48)) : For i = 0 To 4 : CurveTo(Random(64), Random(48), Random(64), Random(48), Random(64), Random(48)) : Next
  ShapeInit(@shape, Random($FFFFFF) | (128 + Random(127)) << 24) : shape\stroke\type = 1 : shape\stroke\color = $FF204060 : shape\behind = n & 1
  shape\fill\type = 1 + n % 4 : If shape\fill\type > 2 : shape\fill\type + 1 : EndIf ; ohne die Farbe des Designs
  shape\fill\colors = @colors() : shape\fill\matrix[0] = 0.015 : shape\fill\matrix[3] = 0.02
  If n % 3 = 0 : shape\clip[0] = 10 : shape\clip[1] = 8 : shape\clip[2] = 40 : shape\clip[3] = 30 : EndIf
  If n = 5 : layer\type = 1 : Path::PictureAdd(picture, @layer) : EndIf
  Path::PictureAdd(picture, @shape)
  If n = 9 : layer\type = 2 : Path::PictureAdd(picture, @layer) : EndIf
Next
Clear() : Path::PictureDraw(@slot, picture, @canvas, 0, 0, 64, 48, -1, 255) : CopyMemory(*Target, *whole, MemorySize(*Target))
Path::SlotFree(@slot)
; Größer als PIC_RASTER_MAX geht es ohne eigene Pixel direkt auf die Fläche, auch in Streifen
big = 5000 : ok = #True
Clear() : Path::PictureDraw(@slot, picture, @canvas, -2000, -1500, big, big * 3 / 4, -1, 255) : CopyMemory(*Target, *whole, MemorySize(*Target))
CheckQuad(slot, 0, "sehr große Bilder belegen keinen Speicher")
Clear()
For y = 0 To #H - 1 Step 7
  canvas\top = y : canvas\bottom = y + 7 : If canvas\bottom > #H : canvas\bottom = #H : EndIf
  Path::PictureDraw(@slot, picture, @canvas, -2000, -1500, big, big * 3 / 4, -1, 255)
Next
Check(CompareMemory(*Target, *whole, MemorySize(*Target)), "in Streifen gezeichnet gleich dem Ganzen")

; Speichermangel an jeder Stelle: kein Absturz, kein Leck
before = Path::Count() : ok = #True
For n = 1 To 400
  Clear() : Path::FailAt(n) : Path::PictureDraw(@slot, picture, @canvas, 0, 0, 64, 48, -1, 255) : Path::FailAt(0)
  Path::SlotFree(@slot)
  If Path::Count() <> before : ok = #False : EndIf
Next
For n = 1 To 5
  Path::FailAt(n) : other = Path::PictureCreate(5, 5) : If other : Path::PictureAdd(other, @shape) : EndIf : Path::FailAt(0)
  If other : Path::ObjectFree(other) : EndIf
  If Path::Count() <> before : ok = #False : EndIf
Next
Check(ok, "Speichermangel an jeder Stelle ohne Leck")
CheckQuad(Path::Shutdown(), 0, "Shutdown gibt vergessene Bilder frei, kein Leck")

CheckAllFunctions("Animation,Drop,Drag,ErrorSet,ObjectFree,LastError,Table,ListSetData,ListGetData,ScrollAreaSetHorizontal,ControlSetScrollX,ControlGetScrollX,Editor,TextFieldReplace")
TestEnd()
