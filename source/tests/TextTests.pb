; TextTests.pb - vergleicht Maße und Pixel des Textmoduls mit der Ausgabe von Windows

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/text1/TextFixture.pbi"
XIncludeFile "fixtures/DWriteReference.pbi"

#Texts = 400
#Clips = 400
#Tolerance = 3       ; größte erlaubte Abweichung je Farbkanal, DirectWrite rundet anders
#Ground = $5A5A5A5A

Global canvas.Text::Canvas, *bits = AllocateMemory(#RefW * #RefH * 4), *full = AllocateMemory(#RefW * #RefH * 4)

Procedure CheckError(expected, name$)
  CheckQuad(Text::LastError(), expected, name$ + ", Fehlercode")
EndProcedure

Procedure ExpectedWidth(*metrics.RefMetrics) ; Leerzeichen am Zeilenende nur bis zum Rand des Kastens
  Protected result.f = *metrics\fullWidth
  If result > *metrics\layoutWidth : result = *metrics\layoutWidth : EndIf
  If result < *metrics\width : result = *metrics\width : EndIf
  ProcedureReturn Round(result, #PB_Round_Up)
EndProcedure

Procedure.q PrivateBytes()
  Protected info.PROCESS_MEMORY_COUNTERS
  info\cb = SizeOf(PROCESS_MEMORY_COUNTERS)
  GetProcessMemoryInfo_(GetCurrentProcess_(), @info, info\cb)
  ProcedureReturn info\PagefileUsage
EndProcedure

DisableDebugger ; reine Pixelschleifen, mit Debugger dauern sie sehr lange

Procedure Clear(ground)
  Protected i
  For i = 0 To #RefW * #RefH - 1 : PokeL(*bits + i * 4, ground) : Next
  Text::CanvasInit(@canvas, *bits, #RefW * 4, #RefW, #RefH)
EndProcedure

; Größter Unterschied eines Farbkanals zwischen unserem Bild und dem von Windows
Procedure Difference()
  Protected i, shift, a, b, d, result
  For i = 0 To #RefW * #RefH - 1
    a = PeekL(*bits + i * 4) : b = PeekL(*RefBits + i * 4)
    If (a ! b) & $FFFFFF
      For shift = 0 To 16 Step 8
        d = (a >> shift & 255) - (b >> shift & 255) : If d < 0 : d = -d : EndIf
        If d > result : result = d : EndIf
      Next
    EndIf
  Next
  ProcedureReturn result
EndProcedure

; Anzahl der Pixel, die nicht mehr den Grund zeigen, innerhalb oder außerhalb eines Rechtecks
Procedure CountInk(ground, x, y, w, h, inside)
  Protected px, py, result
  For py = 0 To #RefH - 1
    For px = 0 To #RefW - 1
      If Bool(px >= x And px < x + w And py >= y And py < y + h) = inside
        If (PeekL(*bits + (py * #RefW + px) * 4) ! ground) & $FFFFFFFF : result + 1 : EndIf
      EndIf
    Next
  Next
  ProcedureReturn result
EndProcedure

EnableDebugger

Define i, n, x, y, w, h, cx, cy, cw, ch, px, py, flags, weight, italic, color, ground, size.f, text$, family$, detail$, ok, d, worst, trimmed, wrapped, stage
Define *font.Text::Font, *layout.Text::Layout, *other.Text::Layout, *reference.RefLayout, measured.Text::TextSize, again.Text::TextSize, metrics.RefMetrics
Define *unknown.IUnknown, before.q, growth.q, renderer.IUnknown

; --- Ohne Init ---

CheckQuad(Text::FontCreate("Segoe UI", 15, 400, 0), 0, "Schrift ohne Init")
CheckError(Text::#ErrorCode_NotInitialized, "Schrift ohne Init")
Check(Text::Init(), "Init")
RefStart()

; --- HRESULT auswerten ---

Check(Bool(Text::CheckResult(0) = 1 And Text::CheckResult(1) = 1), "S_OK und S_FALSE sind Erfolg")
CheckQuad(Text::CheckResult($8007000E), 0, "E_OUTOFMEMORY")
CheckError(Text::#ErrorCode_OutOfMemory, "E_OUTOFMEMORY")
CheckQuad(Text::CheckResult($80004005), 0, "E_FAIL")
CheckError(Text::#ErrorCode_System, "E_FAIL")

; --- Maße und Pixel wie Windows ---

Dim words.s(15)
Restore Words
For i = 0 To 15 : Read.s words(i) : Next
Dim families.s(4)
For i = 0 To 4 : families(i) = StringField("Segoe UI,Consolas,Times New Roman,Arial,Gibt es nicht", i + 1, ",") : Next

RandomSeed(20261223)
ok = #True : detail$ = "" : worst = 0
For n = 1 To #Texts
  text$ = ""
  For i = 0 To Random(14)
    text$ + words(Random(15)) + Mid("    " + #LF$, Random(5, 1), 1)
  Next
  family$ = families(Random(4)) : size = 7 + Random(260) / 10 : weight = 100 * (1 + Random(8)) : italic = Random(1)
  If n % 40 = 0 : size = 60 + Random(200) : EndIf
  w = Random(300) : h = Random(110) : flags = Random(2) | Random(2) << 2 | Random(3) << 4
  color = Random($FFFFFF) : ground = Random($FFFFFF)
  Select Random(3)
    Case 0 : color = 0 : ground = $FFFFFF
    Case 1 : color = $FFFFFF : ground = $202020
  EndSelect
  x = Random(80) - 20 : y = Random(60) - 20
  detail$ = ": '" + ReplaceString(text$, #LF$, "|") + "' " + family$ + " " + StrF(size, 1) + " Kasten " + Str(w) + "x" + Str(h) + " Flags " + Str(flags)

  *font = Text::FontCreate(family$, size, weight, italic)
  *layout = Text::LayoutCreate(*font, text$, w, h, flags)
  *reference = RefLayoutCreate(family$, size, weight, italic, text$, w, h, flags)
  If *font = 0 Or *layout = 0 Or Text::Measure(*layout, @measured) = 0
    ok = #False : detail$ + ": Fehlercode " + Str(Text::LastError()) : Break
  EndIf
  *reference\GetMetrics(@metrics)
  If measured\width <> ExpectedWidth(@metrics) Or measured\height <> Round(metrics\height, #PB_Round_Up) Or measured\lines <> metrics\lines
    ok = #False : detail$ + ": Maße " + Str(measured\width) + "x" + Str(measured\height) + " statt " + Str(ExpectedWidth(@metrics)) + "x" + StrF(metrics\height) : Break
  EndIf
  If metrics\lines > CountString(text$, #LF$) + 1 : wrapped + 1 : EndIf
  Clear(ground)
  If Text::Draw(@canvas, *layout, x, y, color | $FF000000) = 0
    ok = #False : detail$ + ": Zeichnen, Fehlercode " + Str(Text::LastError()) : Break
  EndIf
  RefDraw(*reference, x, y, color, ground)
  d = Difference()
  If d > worst : worst = d : EndIf
  If d > #Tolerance : ok = #False : detail$ + ": Abweichung " + Str(d) : Break : EndIf
  *reference\Release()
  Text::LayoutFree(*layout) : Text::FontFree(*font)
Next
Check(ok, Str(#Texts) + " Texte: Maße gleich DirectWrite, Pixel höchstens " + Str(#Tolerance) + " Stufen neben Windows", detail$)
PrintN("      größte Abweichung " + Str(worst) + ", davon umbrochen " + Str(wrapped))
Check(Bool(wrapped > 20), "Umbruch kam in den Vergleichen vor")

; --- Gemessener Kasten fasst den Text ---

*font = Text::FontCreate("Segoe UI", 15, 400, 0)
ok = #True
For n = 1 To 300
  text$ = ""
  For i = 0 To Random(12) : text$ + words(Random(15)) + " " : Next
  *layout = Text::LayoutCreate(*font, text$, 50 + Random(400), 0, Text::#Wrap)
  Text::Measure(*layout, @measured)
  Text::LayoutResize(*layout, measured\width, measured\height)
  Text::Measure(*layout, @again)
  If CompareMemory(@measured, @again, SizeOf(Text::TextSize)) = 0 : ok = #False : EndIf
  Text::LayoutFree(*layout)
Next
Check(ok, "Kasten in gemessener Größe ändert den Umbruch nicht")

; --- Kürzung ---

text$ = "Ein ziemlich langer Text, der nicht in den Kasten passt"
*layout = Text::LayoutCreate(*font, text$, 120, 20, Text::#Ellipsis)
Text::Measure(*layout, @measured)
Clear(#Ground) : Text::Draw(@canvas, *layout, 50, 50, $FF000000)
Check(Bool(measured\width <= 120 And measured\width > 90 And measured\lines = 1), "gekürzter Text passt in den Kasten", ": " + Str(measured\width))
Check(Bool(CountInk(#Ground, 50, 50, 120, 20, #False) = 0 And CountInk(#Ground, 50, 50, 120, 20, #True) > 100), "gekürzter Text ragt nicht heraus")
Check(Bool(CountInk(#Ground, 155, 50, 15, 20, #True) > 0 And CountInk(#Ground, 155, 50, 15, 12, #True) = 0), "am Ende stehen nur die Punkte")
Text::LayoutFree(*layout)
*layout = Text::LayoutCreate(*font, text$, 120, 20, 0)
Clear(#Ground) : Text::Draw(@canvas, *layout, 50, 50, $FF000000)
Check(Bool(CountInk(#Ground, 50, 50, 120, 20, #False) > 100), "ohne Kürzung ragt er heraus")

; --- Kasten ändern: gleiches Bild wie ein neues Layout ---

Text::LayoutResize(*layout, 200, 60)
*other = Text::LayoutCreate(*font, text$, 200, 60, 0)
Clear(#Ground) : Text::Draw(@canvas, *other, 5, 5, $FF102030) : CopyMemory(*bits, *full, #RefW * #RefH * 4)
Clear(#Ground) : Text::Draw(@canvas, *layout, 5, 5, $FF102030)
Check(CompareMemory(*bits, *full, #RefW * #RefH * 4), "Resize gleich neuem Layout, links oben")
Text::LayoutFree(*layout) : Text::LayoutFree(*other)
*layout = Text::LayoutCreate(*font, text$, 100, 20, Text::#Wrap | Text::#Center | Text::#Middle)
Clear(#Ground) : Text::Draw(@canvas, *layout, 5, 5, $FF102030)
Check(Text::LayoutResize(*layout, 180, 120), "Resize nach dem Zeichnen")
*other = Text::LayoutCreate(*font, text$, 180, 120, Text::#Wrap | Text::#Center | Text::#Middle)
Clear(#Ground) : Text::Draw(@canvas, *other, 5, 5, $FF102030) : CopyMemory(*bits, *full, #RefW * #RefH * 4)
Clear(#Ground) : Text::Draw(@canvas, *layout, 5, 5, $FF102030)
Check(CompareMemory(*bits, *full, #RefW * #RefH * 4), "Resize gleich neuem Layout, umbrochen und zentriert")
Text::LayoutFree(*layout) : Text::LayoutFree(*other)

; --- Clip: innen gleich dem ganzen Bild, außen unberührt; auch auf dem Kopf stehend ---

text$ = "Clip an jeder Kante: Übergrößen, fjord, Ägypten" + #LF$ + "zweite Zeile mit mehr Text, die sehr weit nach rechts hinausgeht und kein Ende nimmt"
*layout = Text::LayoutCreate(*font, text$, 300, 60, 0)
ok = #True : detail$ = ""
For n = 1 To #Clips
  x = Random(500) - 200 : y = Random(200) - 40 : color = Random($FFFFFF) | Random(255) << 24
  Clear(#Ground) : Text::Draw(@canvas, *layout, x, y, color) : CopyMemory(*bits, *full, #RefW * #RefH * 4)
  Clear(#Ground)
  If n & 1 : canvas\bits = *bits + (#RefH - 1) * #RefW * 4 : canvas\stride = -#RefW * 4 : EndIf
  cx = Random(#RefW + 20) - 10 : cy = Random(#RefH + 20) - 10 : cw = Random(200) : ch = Random(60)
  Text::ClipIntersect(@canvas, cx, cy, cw, ch)
  Text::Draw(@canvas, *layout, x, y, color)
  DisableDebugger
  For py = 0 To #RefH - 1
    For px = 0 To #RefW - 1
      d = #Ground
      If px >= cx And px < cx + cw And py >= cy And py < cy + ch : d = PeekL(*full + (py * #RefW + px) * 4) : EndIf
      i = py : If n & 1 : i = #RefH - 1 - py : EndIf
      If (PeekL(*bits + (i * #RefW + px) * 4) ! d) & $FFFFFFFF
        ok = #False : detail$ = ": x=" + Str(x) + " y=" + Str(y) + " Clip " + Str(cx) + "," + Str(cy) + "," + Str(cw) + "," + Str(ch) : Break 3
      EndIf
    Next
  Next
  EnableDebugger
Next
EnableDebugger
Check(ok, Str(#Clips) + " zufällige Ausschnitte gleich dem ganzen Bild", detail$)

; --- Lage und Farbe ---

Clear(#Ground)
For i = 0 To 3
  x = PeekL(?Corners + i * 8) : y = PeekL(?Corners + i * 8 + 4)
  Text::Draw(@canvas, *layout, x, y, $FFFFFFFF)
Next
Check(Bool(CountInk(#Ground, 0, 0, #RefW, #RefH, #True) = 0), "Lage am Rand des Zahlenbereichs zeichnet nichts")
Text::Draw(@canvas, *layout, 10, 10, $00FFFFFF)
Check(Bool(CountInk(#Ground, 0, 0, #RefW, #RefH, #True) = 0), "durchsichtige Farbe zeichnet nichts")
Text::LayoutFree(*layout)

; --- Grenzfälle ---

*layout = Text::LayoutCreate(*font, "", 100, 20, 0)
Check(Bool(*layout And Text::Measure(*layout, @measured) And measured\width = 0 And measured\height > 10 And measured\lines = 1), "leerer Text hat Zeilenhöhe")
Check(Text::Draw(@canvas, *layout, 0, 0, -1), "leeren Text zeichnen")
Text::LayoutFree(*layout)
*layout = Text::LayoutCreateNull(*font)
Check(Bool(*layout And Text::Measure(*layout, @measured) And measured\width = 0), "Textzeiger 0 gilt als leerer Text")
Text::LayoutFree(*layout)
*layout = Text::LayoutCreate(*font, "   ", 100, 20, 0)
Check(Bool(Text::Measure(*layout, @measured) And measured\width > 5 And Text::Draw(@canvas, *layout, 0, 0, -1)), "nur Leerzeichen")
Text::LayoutFree(*layout)
*layout = Text::LayoutCreate(*font, "Text", -5, -2147483648, Text::#Wrap | Text::#Ellipsis)
Check(Bool(*layout And Text::Draw(@canvas, *layout, 0, 0, -1)), "negativer Kasten")
Text::LayoutFree(*layout)
*layout = Text::LayoutCreate(*font, "Text", 2147483647, 2147483647, Text::#Right | Text::#Bottom)
Check(Bool(*layout And Text::Draw(@canvas, *layout, 0, 0, -1)), "größter Kasten")
Text::LayoutFree(*layout)
*layout = Text::LayoutCreate(*font, LSet("", 100000, "Wort "), 400, 100, Text::#Wrap)
Check(Bool(*layout And Text::Measure(*layout, @measured) And measured\lines > 1000 And Text::Draw(@canvas, *layout, 0, 0, -1)), "100.000 Zeichen umbrochen", ": Fehlercode " + Str(Text::LastError()))
Text::LayoutFree(*layout)
*layout = Text::LayoutCreate(*font, LSet("", 100000, "Wort "), 400, 100, 0)
Check(Bool(*layout And Text::Draw(@canvas, *layout, 0, 0, -1)), "100.000 Zeichen in einer Zeile", ": Fehlercode " + Str(Text::LastError()))
Text::LayoutFree(*layout)
CheckQuad(Text::LayoutCreate(*font, "Text", 10, 10, 3 << 2), 0, "ungültige Ausrichtung")
CheckError(Text::#ErrorCode_System, "ungültige Ausrichtung")
CheckQuad(Text::FontCreate("Segoe UI", 0, 400, 0), 0, "Schriftgröße 0")
CheckError(Text::#ErrorCode_System, "Schriftgröße 0")
CheckQuad(Text::FontCreate("Segoe UI", NaN(), 400, 0), 0, "Schriftgröße NaN")
Text::LayoutFree(0) : Text::FontFree(0)
Text::FontFree(*font)
CheckQuad(Text::Count(), 1, "übrig ist nur die Fabrik von DirectWrite")

; --- Rückrufe, die DirectWrite selbst nicht nutzt ---

renderer = Text::Renderer() : i = 1
CheckQuad(renderer\QueryInterface(?RefFactoryID, @i) & $FFFFFFFF, $80004002, "QueryInterface: nicht vorhanden")
CheckQuad(i, 0, "QueryInterface löscht den Zeiger")

; --- Fehler an jeder Stelle: Fehlercode, nichts bleibt übrig ---

For stage = 0 To 1
  ok = #True : detail$ = "" : d = Text::Count() : n = 0
  Repeat
    n + 1 : i = 0
    If stage = 0 : Text::FailAt(n, 0) : Else : Text::FailAt(0, n) : EndIf
    *font = Text::FontCreate("Segoe UI", 15, 400, 0)
    If *font
      *layout = Text::LayoutCreate(*font, "Sehr langer Text mit 漢字", 60, 20, Text::#Ellipsis)
      If *layout
        If Text::Draw(@canvas, *layout, 0, 0, -1) = 0
          i = Text::LastError()
          If *layout\runs Or *layout\rendered : ok = #False : detail$ = ": Reste nach Fehler " + Str(n) : EndIf
          If Text::Draw(@canvas, *layout, 0, 0, -1) = 0 : ok = #False : detail$ = ": zweites Zeichnen nach Fehler " + Str(n) : EndIf
        ElseIf Text::LayoutResize(*layout, 50, 20) = 0 Or Text::Measure(*layout, @measured) = 0
          i = Text::LastError()
        EndIf
        Text::LayoutFree(*layout)
      Else
        i = Text::LastError()
      EndIf
      Text::FontFree(*font)
    Else
      i = Text::LastError()
    EndIf
    If Text::Count() <> d : ok = #False : detail$ = ": " + Str(Text::Count() - d) + " übrig nach Fehler " + Str(n) : EndIf
    If i And ((stage = 0 And i <> Text::#ErrorCode_OutOfMemory) Or (stage = 1 And i <> Text::#ErrorCode_System))
      ok = #False : detail$ = ": Fehlercode " + Str(i) + " bei " + Str(n)
    EndIf
  Until i = 0 Or ok = #False Or n > 200
  Text::FailAt(0, 0)
  Check(Bool(ok And n > 4 + stage * 10), StringField("Speichermangel,COM-Fehler", stage + 1, ",") + " an jeder Stelle (" + Str(n - 1) + ")", detail$)
Next

; --- Lecks: DirectWrite muss die Objekte wirklich los sein ---

*font = Text::FontCreate("Segoe UI", 15, 400, 0)
*layout = Text::LayoutCreate(*font, "Text", 60, 20, Text::#Ellipsis)
Text::Draw(@canvas, *layout, 0, 0, -1)
*unknown = *layout\layout : *unknown\AddRef()
Text::LayoutFree(*layout)
CheckQuad(*unknown\Release(), 0, "Layout hat danach keine Referenz mehr")
Dim unknown.IUnknown(1)
unknown(0) = *font\ellipsis : unknown(1) = *font\format
unknown(0)\AddRef() : unknown(1)\AddRef()
Text::FontFree(*font)
CheckQuad(unknown(0)\Release(), 0, "Kürzungszeichen hat danach keine Referenz mehr")
CheckQuad(unknown(1)\Release(), 0, "Schrift hat danach keine Referenz mehr")

d = Text::Count()
For n = 1 To 15000
  If n = 5000 : before = PrivateBytes() : EndIf
  *font = Text::FontCreate("Segoe UI", 15, 400, 0)
  *layout = Text::LayoutCreate(*font, "Übernehmen und schließen", 60, 20, Text::#Ellipsis)
  Text::Draw(@canvas, *layout, 0, 0, -1)
  Text::LayoutFree(*layout) : Text::FontFree(*font)
Next
growth = PrivateBytes() - before
CheckQuad(Text::Count(), d, "15000 Zyklen: Zähler unverändert")
Check(Bool(growth < 256 * 1024), "15000 Zyklen: Prozessspeicher wächst nicht", ": " + Str(growth / 1024) + " KB")

; --- Shutdown ---

*font = Text::FontCreate("Segoe UI", 15, 400, 0)
CheckQuad(Text::Shutdown(), 3, "Shutdown meldet eine vergessene Schrift")
Check(Text::Init(), "erneutes Init")
Text::FailAt(0, 1)
CheckQuad(Text::FontCreate("Segoe UI", 15, 400, 0), 0, "DirectWrite lässt sich nicht starten")
CheckError(Text::#ErrorCode_System, "DirectWrite lässt sich nicht starten")
*font = Text::FontCreate("Segoe UI", 15, 400, 0)
Check(*font, "Schrift nach erneutem Init")
Text::FontFree(*font)
CheckQuad(Text::Shutdown(), 0, "Shutdown ohne Leck")

CheckAllFunctions("Animation,Drop,Drag,ErrorSet,Table,ListSetData,ListGetData,ScrollAreaSetHorizontal,ControlSetScrollX,ControlGetScrollX,Editor,TextFieldReplace")
TestEnd()

DataSection
  Words:
  Data.s "Übernehmen", "Straße", "Hamburgefonstiv", "AVATAR", "fjord", "0123456789", "(xyz)", "Ägypten"
  Data.s "Größenänderung", "漢字かな", "Привет", "Ελληνικά", "שלום", "مرحبا", "😀", "i"
  Corners:
  Data.l -2147483648, -2147483648, 2147483647, 2147483647, -2147483648, 10, 10, 2147483647
EndDataSection
