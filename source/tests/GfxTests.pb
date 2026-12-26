; GfxTests.pb - vergleicht den Rasterizer Pixel für Pixel mit einer einfachen Referenz
;
; Die Referenz rechnet absichtlich anders: Division statt Schieben, ganzzahlige Wurzel statt
; sqrtsd, jeder Pixel einzeln statt in Läufen.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/gfx1/GfxFixture.pbi"

#Pad = 8               ; Schutzpixel um jedes Ziel
#PadColor = $5A5A5A5A
#Shapes = 6000
#WideShapes = 600

Global imageW = 61, imageH = 47 ; Bild für die Formen

; --- Referenz ---

Procedure RefDiv255(value)
  ProcedureReturn (2 * value + 255) / 510
EndProcedure

Procedure RefBlend(target, color, coverage)
  Protected a = RefDiv255((color >> 24 & 255) * coverage), shift, s, result
  color | $FF000000
  For shift = 0 To 24 Step 8
    result | RefDiv255((color >> shift & 255) * a + (target >> shift & 255) * (255 - a)) << shift
  Next
  ProcedureReturn result
EndProcedure

Procedure RefGradient(color1, color2, length, index)
  Protected shift, c, stepping, result
  For shift = 0 To 24 Step 8
    c = color1 >> shift & 255
    stepping = ((color2 >> shift & 255) - c) * 65536 / length
    result | ((c * 65536 + 32768 + stepping >> 1 + index * stepping) >> 16) << shift
  Next
  ProcedureReturn result
EndProcedure

Procedure RefRoot(value.q) ; größte Zahl, deren Quadrat nicht größer ist
  Protected bit.q = 1 << 24, root.q
  While bit
    If (root + bit) * (root + bit) <= value : root + bit : EndIf
    bit >> 1
  Wend
  ProcedureReturn root
EndProcedure

; Deckung von Pixel (x, y) in einem Rechteck mit runden Ecken, auch außerhalb erlaubt
Procedure RefCoverage(x, y, w, h, r)
  Protected s, sum, inset, dy
  If x < 0 Or y < 0 Or x >= w Or y >= h : ProcedureReturn 0 : EndIf
  If x > w - 1 - x : x = w - 1 - x : EndIf
  If y > h - 1 - y : y = h - 1 - y : EndIf
  If x >= r Or y >= r : ProcedureReturn 255 : EndIf
  For s = 0 To 15
    dy = (r - y) * 256 - s * 16 - 8
    inset = r * 256 - RefRoot(r * r * 65536 - dy * dy)
    inset = (x + 1) * 256 - inset
    If inset > 256 : inset = 256 : EndIf
    If inset > 0 : sum + inset : EndIf
  Next
  ProcedureReturn (sum * 255 + 2048) / 4096
EndProcedure

Procedure RefShape(x, y, w, h, radius, thickness, px, py)
  Protected limit = w, result, inner
  If h < w : limit = h : EndIf
  If radius > limit / 2 : radius = limit / 2 : EndIf
  If radius < 0 : radius = 0 : EndIf
  If thickness = 0 : ProcedureReturn 0 : EndIf
  result = RefCoverage(px - x, py - y, w, h, radius)
  If thickness > 0
    inner = radius - thickness
    If inner < 0 : inner = 0 : EndIf
    result - RefCoverage(px - x - thickness, py - y - thickness, w - 2 * thickness, h - 2 * thickness, inner)
  EndIf
  ProcedureReturn result
EndProcedure

; --- Hilfen ---

Procedure RandomColor() ; Alpha 0 und 255 kommen besonders oft vor
  Protected color = Random($FFFFFF)
  Select Random(3)
    Case 0 : ProcedureReturn color
    Case 1 : ProcedureReturn color | $FF000000
    Default : ProcedureReturn color | Random(255) << 24
  EndSelect
EndProcedure

Procedure.s Pixel(value)
  ProcedureReturn RSet(Hex(value & $FFFFFFFF), 8, "0")
EndProcedure

Define i, j, n, x, y, w, h, r, t, a, s, d, k, color, color2, expected, actual, ok, detail$, area.d, offset, count
Define canvas.Gfx::Canvas, paint.Gfx::Paint, edge.Gfx::Edge
Define *target = AllocateMemory(70000 * 4), *source = AllocateMemory(70000 * 4), *mask = AllocateMemory(1024)
Dim before.l(80)
RandomSeed(20261223)

; --- Überblenden: alle 16,7 Millionen Kombinationen aus Alpha, Farbe und Ziel ---

Dim row.a(65535)
ok = #True
For a = 0 To 255
  For s = 0 To 255
    For d = 0 To 255
      k = s * 256 + d
      PokeL(*source + k * 4, a << 24 | s * $010101)
      PokeL(*target + k * 4, d * $01010101)
      row(k) = (2 * (s * a + d * (255 - a)) + 255) / 510
    Next
  Next
  Gfx::SpanPixels(*target, *source, 65536)
  For k = 0 To 65535
    If PeekL(*target + k * 4) & $FFFFFF <> row(k) * $010101 : ok = #False : EndIf
  Next
Next
Check(ok, "Überblenden, alle Kombinationen exakt gerundet")

; --- Zeilenroutinen: alle Längen und Ausrichtungen, nichts daneben beschrieben ---

Dim good(3)
For j = 0 To 3 : good(j) = #True : Next
For n = 1 To 12000
  count = Random(37) : offset = Random(3) : color = RandomColor() : color2 = RandomColor()
  For j = 0 To 3
    For i = 0 To 63
      before(i) = Random($FFFFFF) | Random(255) << 24
      PokeL(*target + i * 4, before(i))
      PokeL(*source + i * 4, RandomColor())
      PokeA(*mask + i, Random(255))
    Next
    If Random(1) : FillMemory(*mask + Random(20), 12, Random(1) * 255) : EndIf
    k = *target + (#Pad + offset) * 4
    Select j
      Case 0 : Gfx::SpanSolid(k, count, color)
      Case 1 : Gfx::SpanMask(k, *mask + offset, count, color)
      Case 2 : Gfx::SpanPixels(k, *source + offset * 4, count)
      Case 3 : If count : Gfx::Gradient(k, color, color2, count + offset, offset, count) : EndIf
    EndSelect
    For i = 0 To 63
      expected = before(i)
      x = i - #Pad - offset
      If x >= 0 And x < count
        Select j
          Case 0 : expected = RefBlend(expected, color, 255)
          Case 1 : expected = RefBlend(expected, color, PeekA(*mask + offset + x))
          Case 2 : expected = RefBlend(expected, PeekL(*source + (offset + x) * 4), 255)
          Case 3 : expected = RefGradient(color, color2, count + offset, offset + x)
        EndSelect
      EndIf
      If (PeekL(*target + i * 4) ! expected) & $FFFFFFFF : good(j) = #False : EndIf
    Next
  Next
Next
Check(good(0), "SpanSolid gleich Referenz")
Check(good(1), "SpanMask gleich Referenz")
Check(good(2), "SpanPixels gleich Referenz")
Check(good(3), "Verlauf gleich Referenz")
Gfx::SpanSolid(*target, -5, -1) : Gfx::SpanMask(*target, *mask, -5, -1) : Gfx::SpanPixels(*target, *source, -5)
Check(Bool(PeekL(*target) = before(0)), "negative Länge zeichnet nichts")

ok = #True
For n = 1 To 20000 ; lange Verläufe an beliebiger Stelle
  w = Random(4000000, 1) : x = Random(w - 1)
  color = RandomColor() : color2 = RandomColor()
  Gfx::Gradient(*target, color, color2, w, x, 1)
  If (PeekL(*target) ! RefGradient(color, color2, w, x)) & $FFFFFFFF : ok = #False : EndIf
Next
Check(ok, "Verlauf bis 4 Millionen Pixel gleich Referenz")
Gfx::Gradient(*target, $00FF10FF, $FF0010FF, 1000, 0, 1000)
Check(Bool(PeekL(*target) & $FFFFFFFF = $00FF10FF And PeekL(*target + 3996) & $FFFFFFFF = $FF0010FF), "Verlauf beginnt und endet mit den genauen Farben")

; --- Kanten ---

ok = #True : detail$ = ""
For n = 0 To 103
  r = n
  If n > 100 : r = Val(StringField("500,4000,16384", n - 100, ",")) : EndIf
  area = 0
  For y = 0 To r - 1
    If r > 100 And y > 20 And y % 97 : Continue : EndIf
    Gfx::EdgeRow(@edge, y, r)
    If edge\count < 1 Or edge\count > 192 Or edge\start < 0 Or edge\start + edge\count > r
      ok = #False : detail$ = ": Bereich, Radius " + Str(r) : Break 2
    EndIf
    If edge\start > 0 And RefCoverage(edge\start - 1, y, 2 * r, 2 * r, r) <> 0 : ok = #False : detail$ = ": davor" : EndIf
    If edge\start + edge\count < r And RefCoverage(edge\start + edge\count, y, 2 * r, 2 * r, r) <> 255 : ok = #False : detail$ = ": dahinter" : EndIf
    area + (r - edge\start - edge\count)
    For i = 0 To edge\count - 1
      If edge\mask[i] <> RefCoverage(edge\start + i, y, 2 * r, 2 * r, r) : ok = #False : detail$ = ": Radius " + Str(r) : EndIf
      area + edge\mask[i] / 255
    Next
  Next
  If r > 0 And r <= 100 And Abs(area - #PI * r * r / 4) > 0.05 + r * 0.01
    ok = #False : detail$ = ": Fläche bei Radius " + Str(r) + ": " + StrD(area, 3)
  EndIf
Next
Check(ok, "Kanten gleich Referenz, Fläche entspricht dem Viertelkreis", detail$)
Gfx::EdgeRow(@edge, -1, 10)
Check(Bool(edge\start = 0 And edge\count = 0), "Zeile ohne Ecke")

; --- Ganze Formen auf einem Bild mit Schutzrand, auch auf dem Kopf stehend ---

Procedure CompareShape(*target, *canvas.Gfx::Canvas, *paint.Gfx::Paint, x, y, w, h, r, t, flip)
  Protected px, py, coverage, color, expected, *pixel, stride = (imageW + 2 * #Pad) * 4
  Protected *base = *target + #Pad * stride + #Pad * 4
  For py = -#Pad To imageH + #Pad - 1
    For px = -#Pad To imageW + #Pad - 1
      expected = #PadColor + px * 3 + py * 7
      If px >= *canvas\left And px < *canvas\right And py >= *canvas\top And py < *canvas\bottom
        coverage = RefShape(x, y, w, h, r, t, px, py)
        If coverage
          color = *paint\color1
          If *paint\type = Gfx::#Vertical : color = RefGradient(color, *paint\color2, h, py - y) : EndIf
          If *paint\type = Gfx::#Horizontal : color = RefGradient(color, *paint\color2, w, px - x) : EndIf
          expected = RefBlend(expected, color, coverage)
        EndIf
      EndIf
      If flip : *pixel = *base + (imageH - 1 - py) * stride + px * 4 : Else : *pixel = *base + py * stride + px * 4 : EndIf
      If (PeekL(*pixel) ! expected) & $FFFFFFFF : ProcedureReturn #False : EndIf
    Next
  Next
  ProcedureReturn #True
EndProcedure

Procedure DrawShape(*target, *canvas.Gfx::Canvas, *paint.Gfx::Paint, x, y, w, h, r, t, flip)
  Protected px, py, stride = (imageW + 2 * #Pad) * 4, *base = *target + #Pad * stride + #Pad * 4, line = stride
  If flip : *base + (imageH - 1) * stride : line = -stride : EndIf
  For py = -#Pad To imageH + #Pad - 1
    For px = -#Pad To imageW + #Pad - 1
      PokeL(*base + py * line + px * 4, #PadColor + px * 3 + py * 7)
    Next
  Next
  *canvas\bits = *base : *canvas\stride = line
  Gfx::Shape(*canvas, x, y, w, h, r, t, *paint)
EndProcedure

; Zeichnet zufällige Formen und vergleicht sie, Ergebnis ist die erste abweichende Form oder ""
Procedure.s RandomShapes(*target, number, maxRadius)
  Protected canvas.Gfx::Canvas, paint.Gfx::Paint, n, flip, x, y, w, h, r, t
  For n = 1 To number
    flip = Random(1)
    Gfx::CanvasInit(@canvas, 1, 1, imageW, imageH)
    If Random(2) = 0
      Gfx::ClipIntersect(@canvas, Random(imageW + 19) - 10, Random(imageH + 13) - 10, Random(imageW), Random(imageH + 3))
    EndIf
    x = Random(imageW + 29) - 25 : y = Random(imageH + 23) - 20
    w = Random(imageW + 14) - 2 : h = Random(imageH + 13) - 2
    r = Random(maxRadius) - 3
    t = Random(9) : If Random(1) : t = Gfx::#Fill : EndIf
    paint\type = Random(2) : paint\color1 = RandomColor() : paint\color2 = RandomColor()
    DrawShape(*target, @canvas, @paint, x, y, w, h, r, t, flip)
    If CompareShape(*target, @canvas, @paint, x, y, w, h, r, t, flip) = 0
      ProcedureReturn ": x=" + Str(x) + " y=" + Str(y) + " w=" + Str(w) + " h=" + Str(h) + " Radius=" + Str(r) + " Rahmen=" + Str(t) + " Farbe=" + Str(paint\type)
    EndIf
  Next
EndProcedure

detail$ = RandomShapes(*target, #Shapes, 40)
Check(Bool(detail$ = ""), Str(#Shapes) + " zufällige Formen gleich Referenz, Schutzrand unberührt", detail$)
; Breiter als GFX_CHUNK, damit waagerechte Verläufe über mehrere Blöcke laufen
imageW = 700 : imageH = 12
detail$ = RandomShapes(*target, #WideShapes, 10)
Check(Bool(detail$ = ""), Str(#WideShapes) + " breite Formen gleich Referenz", detail$)
imageW = 61 : imageH = 47

; --- Grenzwerte: riesige Formen, Lage am Rand des Zahlenbereichs ---

Procedure CheckExtreme(*target, type, x, y, w, h, r, t, name$)
  Protected canvas.Gfx::Canvas, paint.Gfx::Paint
  Gfx::CanvasInit(@canvas, 1, 1, imageW, imageH)
  paint\type = type : paint\color1 = $C0204060 : paint\color2 = $40F0E0D0
  DrawShape(*target, @canvas, @paint, x, y, w, h, r, t, 0)
  Check(CompareShape(*target, @canvas, @paint, x, y, w, h, r, t, 0), name$)
EndProcedure

CheckExtreme(*target, Gfx::#Solid, -1000000, -1000000, 2000000, 2000000, 16384, Gfx::#Fill, "riesige Fläche")
CheckExtreme(*target, Gfx::#Solid, -30, -30, 32768, 32768, 16384, Gfx::#Fill, "größter Radius")
CheckExtreme(*target, Gfx::#Vertical, -4790, -4790, 32768, 32768, 16384, 7, "Rahmen mit größtem Radius")
CheckExtreme(*target, Gfx::#Horizontal, -4790, -4790, 32768, 32768, 16384, 5000, "dicker Rahmen mit größtem Radius")
CheckExtreme(*target, Gfx::#Vertical, -2147483648, -2147483648, 2147483647, 2147483647, 5, 3, "kleinste Lage")
CheckExtreme(*target, Gfx::#Horizontal, 2147483647, 2147483647, 2147483647, 2147483647, 5, 3, "größte Lage")
CheckExtreme(*target, Gfx::#Horizontal, -1000, 5, 2147483647, 20, 5, 3, "größte Breite mit Verlauf")
CheckExtreme(*target, Gfx::#Solid, 5, 5, 20, 20, 2147483647, 2147483647, "größter Rahmen füllt die Form")
CheckExtreme(*target, Gfx::#Solid, 5, 5, 20, 20, -2147483648, -2147483648, "kleinster Radius und Rahmen")
CheckExtreme(*target, Gfx::#Solid, 5, 5, 0, 20, 3, Gfx::#Fill, "Breite 0")
CheckExtreme(*target, Gfx::#Solid, 5, 5, 20, -2147483648, 3, Gfx::#Fill, "negative Höhe")

; --- Clip ---

Gfx::CanvasInit(@canvas, 1, 1, 100, 80)
Gfx::ClipIntersect(@canvas, 10, 20, 50, 30)
Check(Bool(canvas\left = 10 And canvas\top = 20 And canvas\right = 60 And canvas\bottom = 50), "Clip verkleinern")
Gfx::ClipIntersect(@canvas, -2147483648, 0, 2147483647, 2147483647)
Check(Bool(canvas\right <= canvas\left), "Clip ohne Schnittmenge ist leer")
Gfx::ClipIntersect(@canvas, 0, 0, 100, 80)
Check(Bool(canvas\right <= canvas\left), "leerer Clip bleibt leer")
Gfx::CanvasInit(@canvas, 1, 1, 100, 80)
Gfx::ClipIntersect(@canvas, 5, 2147483647, 2147483647, 2147483647)
Check(Bool(canvas\right <= canvas\left Or canvas\bottom <= canvas\top), "Clip unterhalb des Bildes ist leer")
Gfx::CanvasInit(@canvas, 1, 1, 100, 80)
Gfx::ClipIntersect(@canvas, 5, 6, 2147483647, 2147483647)
Check(Bool(canvas\left = 5 And canvas\top = 6 And canvas\right = 100 And canvas\bottom = 80), "Clip läuft bei größter Breite und Höhe nicht über")

; --- Fertige Bilder: vormultiplizierte Pixel ---

Procedure RefLayer(target, source, alpha)
  Protected shift, result, a = RefDiv255((source >> 24 & 255) * alpha)
  For shift = 0 To 24 Step 8
    result | (RefDiv255((source >> shift & 255) * alpha) + RefDiv255((target >> shift & 255) * (255 - a))) << shift
  Next
  ProcedureReturn result
EndProcedure

Procedure RandomLayer() ; kein Kanal ist größer als das Alpha
  Protected a = Random(255), shift, result
  If Random(2) = 0 : a = Random(1) * 255 : EndIf
  result = a << 24
  For shift = 0 To 16 Step 8 : result | Random(a) << shift : Next
  ProcedureReturn result
EndProcedure

ok = #True
For n = 1 To 12000
  count = Random(23) : offset = Random(3) : a = Random(255) : If Random(1) : a = 255 : EndIf
  For i = 0 To 39
    before(i) = Random($FFFFFF) | Random(255) << 24
    PokeL(*target + i * 4, before(i)) : PokeL(*source + i * 4, RandomLayer())
  Next
  Gfx::SpanLayer(*target + (#Pad + offset) * 4, *source + offset * 4, count, a)
  For i = 0 To 39
    expected = before(i) : x = i - #Pad - offset
    If x >= 0 And x < count : expected = RefLayer(expected, PeekL(*source + (offset + x) * 4), a) : EndIf
    If (PeekL(*target + i * 4) ! expected) & $FFFFFFFF : ok = #False : EndIf
  Next
Next
Check(ok, "SpanLayer gleich Referenz")

ok = #True
For n = 1 To 3000 ; ein Bild von w x h auf 20 x 16 mit Schutzrand und Clip
  w = Random(24) : h = Random(20) : x = Random(50) - 25 : y = Random(40) - 20 : a = 255
  For i = 0 To w * h - 1 : PokeL(*source + i * 4, RandomLayer()) : Next
  For i = 0 To 30 * 26 - 1 : PokeL(*target + i * 4, #PadColor + i) : Next
  Gfx::CanvasInit(@canvas, *target + (5 * 30 + 5) * 4, 30 * 4, 20, 16)
  If Random(1) : Gfx::ClipIntersect(@canvas, Random(12), Random(9), Random(20), Random(16)) : EndIf
  Gfx::Image(@canvas, *source, x, y, w, h, a)
  For j = -5 To 20
    For i = -5 To 24
      k = (j + 5) * 30 + i + 5 : expected = #PadColor + k
      If i >= canvas\left And i < canvas\right And j >= canvas\top And j < canvas\bottom And i >= x And i < x + w And j >= y And j < y + h
        expected = RefLayer(expected, PeekL(*source + ((j - y) * w + i - x) * 4), a)
      EndIf
      If (PeekL(*target + k * 4) ! expected) & $FFFFFFFF : ok = #False : EndIf
    Next
  Next
Next
Check(ok, "3000 Bilder mit Clip gleich Referenz, Schutzrand unberührt")
Gfx::CanvasInit(@canvas, *target, 80, 20, 16)
Gfx::Image(@canvas, *source, 2147483647, -2147483648, 2147483647, 2147483647, 255)
Gfx::Image(@canvas, *source, 0, 0, -1, 5, 255)
Check(#True, "Bild außerhalb und mit negativer Breite")

; --- Feste Werte zum Nachrechnen ---

PokeL(*target, $FFFFFFFF) : Gfx::SpanSolid(*target, 1, $80000000)
CheckQuad(PeekL(*target) & $FFFFFFFF, $FF7F7F7F, "50 % Schwarz auf Weiß")
PokeL(*target, 0) : Gfx::SpanSolid(*target, 1, $80FFFFFF)
CheckQuad(PeekL(*target) & $FFFFFFFF, $80808080, "auf durchsichtigem Grund vormultipliziert")

CheckAllFunctions()
TestEnd()
