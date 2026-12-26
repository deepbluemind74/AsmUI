; SvgTextTests.pb - Text in SVG-Bildern: Schrift, Lage, Ausrichtung, Teile, Leerraum, Hinweise
;
; Wie die Buchstaben aussehen müssen, sagt DWriteReference.pbi: Dort zeichnet Windows denselben Text
; selbst. Alles andere vergleicht zwei Schreibweisen, die dasselbe Bild ergeben müssen.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "fixtures/DWriteReference.pbi"

Import "../build/test/window1/asmui.obj" ; sonst nur im Modul AUISvg zu haben
  OutlineCreate.i(family.s, size.f, weight.l, italic.l, spacing.f, text.s) As "AUI_OutlineCreate"
  OutlineFree.l(outline.i) As "AUI_OutlineFree"
  OutlineFamily.l(family.s) As "AUI_OutlineFamily"
EndImport

#Pixels = #RefW * #RefH
Global *A = AllocateMemory(#Pixels * 4), *B = AllocateMemory(#Pixels * 4), Report$, ThreadResult, RefPlain.IUnknown

Procedure.s Q(text$) ; einfache Anführungszeichen lesen sich in PureBasic besser
  ProcedureReturn "<svg xmlns='http://www.w3.org/2000/svg' xmlns:xlink='http://www.w3.org/1999/xlink' width='" + Str(#RefW) + "' height='" + Str(#RefH) + "'>" + text$ + "</svg>"
EndProcedure

Procedure.s Half(code) ; Chr() lehnt die Hälften großer Zeichen ab
  Protected result$ = " "
  PokeC(@result$, code)
  ProcedureReturn result$
EndProcedure

Procedure Render(text$, *bits)
  Protected picture = AUISvg::Parse(Q(text$))
  Report$ = ReplaceString(AUISvg::Report(), #LF$, "; ")
  If picture = 0 : FillMemory(*bits, #Pixels * 4, 1) : ProcedureReturn #False : EndIf
  AUI::TestPicture(picture, *bits, #RefW, #RefH, $FF000000)
  AUI::ObjectFree(picture)
  ProcedureReturn #True
EndProcedure

Procedure Filled(*bits)
  Protected i, count
  For i = 0 To #Pixels - 1 : count + Bool(PeekL(*bits + i * 4)) : Next
  ProcedureReturn count
EndProcedure

; Größter Unterschied eines Kanals, *mean bekommt die Summe je gefülltem Pixel in Tausendsteln
Procedure Distance(*one, *two, channels = 4, *mean.Integer = 0)
  Protected i, k, delta, worst, sum.q, count
  For i = 0 To #Pixels - 1
    count + Bool(PeekL(*one + i * 4) & $FFFFFF Or PeekL(*two + i * 4) & $FFFFFF)
    For k = 0 To channels - 1
      delta = PeekA(*one + i * 4 + k) - PeekA(*two + i * 4 + k) : If delta < 0 : delta = -delta : EndIf
      sum + delta : If delta > worst : worst = delta : EndIf
    Next
  Next
  If *mean : If count = 0 : count = 1 : EndIf : *mean\i = sum * 1000 / (count * channels) : EndIf
  ProcedureReturn worst
EndProcedure

; Beide Schreibweisen müssen dasselbe Bild ergeben, und zwar kein leeres
Procedure Same(name$, one$, two$, tolerance = 1)
  Protected worst, count, ok = Render(one$, *A), first$ = Report$
  ok & Render(two$, *B) : worst = Distance(*A, *B) : count = Filled(*A)
  Check(Bool(ok And worst <= tolerance And count > 20 And first$ + Report$ = ""), name$, ": Abweichung " + Str(worst) + ", gefüllt " + Str(count) + " " + first$ + Report$)
EndProcedure

; Und diese beiden nicht, sonst sagt der Vergleich darüber nichts
Procedure Differs(name$, one$, two$)
  Protected ok = Render(one$, *A) : ok & Render(two$, *B)
  Check(Bool(ok And Distance(*A, *B) > 60 And Filled(*A) > 20 And Filled(*B) > 20), name$ + " macht einen Unterschied")
EndProcedure

Procedure Notes(name$, text$, expected$)
  Protected ok = Render(text$, *A)
  Check(Bool(ok And Report$ = expected$), name$, ": '" + Report$ + "'")
EndProcedure

; Wo steht etwas?
Procedure InkBox(*bits, *box.RECT)
  Protected x, y
  *box\left = 9999 : *box\top = 9999 : *box\right = -1 : *box\bottom = -1
  For y = 0 To #RefH - 1
    For x = 0 To #RefW - 1
      If PeekL(*bits + (y * #RefW + x) * 4) >> 24 & 255 > 40
        If x < *box\left : *box\left = x : EndIf : If x >= *box\right : *box\right = x + 1 : EndIf
        If y < *box\top : *box\top = y : EndIf : If y >= *box\bottom : *box\bottom = y + 1 : EndIf
      EndIf
    Next
  Next
EndProcedure

Procedure.s Edges(*box.RECT)
  ProcedureReturn ": " + Str(*box\left) + "," + Str(*box\top) + "," + Str(*box\right) + "," + Str(*box\bottom)
EndProcedure

; Derselbe Text von Windows selbst, Umrisse ohne Anpassung an das Raster. Ausgabe: Breite des Textes
Procedure.f Reference(family$, size.f, weight, italic, text$, x.f, y.f, color, anchor = 0)
  Protected layout.RefLayout = RefLayoutCreate(family$, size, weight, italic, text$, 9999, 999, 0), metrics.RefMetrics
  RefCheck(layout\GetMetrics(@metrics), #PB_Compiler_Line)
  RefDraw(layout, 0, 0, 0, 0) : GdiFlush_() : FillMemory(*RefBits, #Pixels * 4)
  RefColor = RGB(color >> 16 & 255, color >> 8 & 255, color & 255)
  RefCheck(layout\Draw(0, ?RefRenderer, x - metrics\fullWidth * anchor / 2, y - RefBaseline), #PB_Compiler_Line) : GdiFlush_()
  layout\Release()
  ProcedureReturn metrics\fullWidth
EndProcedure

; attributes$ ohne Lage und Farbe. Windows legt jeden Buchstaben auf eine Viertelstelle eines Pixels, an den
; Kanten sind deshalb Unterschiede bis 64 erlaubt
Procedure LikeWindows(name$, attributes$, family$, size.f, weight, italic, text$, x.f = 20, y.f = 100, color = $FFFFFF, anchor = 0)
  Protected mean, worst
  Reference(family$, size, weight, italic, text$, x, y, color, anchor)
  Render("<text x='" + StrF(x) + "' y='" + StrF(y) + "' fill='#" + RSet(Hex(color), 6, "0") + "' " + attributes$ + ">" + text$ + "</text>", *A)
  worst = Distance(*A, *RefBits, 3, @mean)
  Check(Bool(mean < 16000 And worst < 70 And Filled(*A) > 100 And Report$ = ""), name$, ": Mittel " + Str(mean) + "/1000, größte Abweichung " + Str(worst) + " " + Report$)
EndProcedure

Procedure ForeignThread(unused)
  ThreadResult = Bool(OutlineCreate("Arial", 10, 400, 0, 0, "x") = 0 And AUI::LastError() = AUI::#ErrorCode_WrongThread)
  ThreadResult + Bool(OutlineFamily("Arial") = 0 And AUI::LastError() = AUI::#ErrorCode_WrongThread)
  ThreadResult + Bool(OutlineFree(0) = 0 And AUI::LastError() = AUI::#ErrorCode_WrongThread)
EndProcedure

Define first, i, j, k, n, x, y, ok, before, picture, outline, thread, s$, t$, first$, value.f, box.RECT, second.RECT, start.q
Define nan.f : PokeL(@nan, $7FC00000)

; --- Falsche Werte ---

Check(Bool(OutlineCreate("Arial", 10, 400, 0, 0, "x") = 0 And AUI::LastError() = AUI::#ErrorCode_NotInitialized), "OutlineCreate ohne Init")
Check(Bool(OutlineFamily("Arial") = 0 And AUI::LastError() = AUI::#ErrorCode_NotInitialized), "OutlineFamily ohne Init")
AUI::Init() : RefStart()
RefCheck(RefFactory\CreateCustomRenderingParams(1.0, 0.0, 0.0, 0.0, 0, 5, 1, @RefPlain), #PB_Compiler_Line) : RefParams = RefPlain ; ohne Kontrast und Raster
CheckQuad(OutlineFamily("Segoe UI"), 1, "Segoe UI gibt es") : CheckQuad(OutlineFamily("segoe ui"), 1, "Groß- und Kleinschreibung ist egal")
Check(Bool(OutlineFamily("Gibt es nicht") = 0 And AUI::LastError() = 0), "fehlende Schrift ist kein Fehler")
Check(Bool(OutlineFamily("") = 0 And AUI::LastError() = 0), "leerer Name")
before = AUI::TestCounter(0) : ok = #True
For i = 0 To 6
  Select i
    Case 0 : outline = OutlineCreate("Arial", 0, 400, 0, 0, "x")
    Case 1 : outline = OutlineCreate("Arial", -5, 400, 0, 0, "x")
    Case 2 : outline = OutlineCreate("Arial", nan, 400, 0, 0, "x")
    Case 3 : outline = OutlineCreate("Arial", 10, 0, 0, 0, "x")
    Case 4 : outline = OutlineCreate("Arial", 10, 1000, 0, 0, "x")
    Case 5 : outline = OutlineCreate("Arial", 10, -1, 0, 0, "x")
    Case 6 : outline = OutlineCreate("Arial", 10, 400, 0, nan, "x")
  EndSelect
  If outline = 0 And AUI::LastError() = 0 : ok = #False : EndIf
  If outline : OutlineFree(outline) : EndIf
  If AUI::TestCounter(0) <> before : ok = #False : EndIf
Next
Check(ok, "unmögliche Größe, Stärke und Abstand")
For i = 0 To 1
  If i : s$ = "" : EndIf ; erst ohne Zeiger, dann leer
  outline = OutlineCreate("", 10, 400, 0, 0, s$)
  Check(Bool(outline And PeekL(outline + 16) = 0 And PeekL(outline + 20) = 0 And PeekF(outline) = 0), "leerer Text " + Str(i), ": Fehler " + Str(AUI::LastError())) : OutlineFree(outline)
Next
CheckQuad(OutlineFree(0), 1, "OutlineFree ohne Umrisse") : CheckQuad(AUI::TestCounter(0), before, "kein Leck bei falschen Werten")
thread = CreateThread(@ForeignThread(), 0) : WaitThread(thread) : CheckQuad(ThreadResult, 3, "fremder Thread")

; --- Wie Windows ---

LikeWindows("Segoe UI", "font-size='40'", "Segoe UI", 40, 400, 0, "Größe Ägypten fi")
LikeWindows("ohne Angabe 16 Pixel", "", "Segoe UI", 16, 400, 0, "The quick brown fox")
LikeWindows("fett und kursiv", "font-family='Arial' font-size='48' font-weight='bold' font-style='italic'", "Arial", 48, 700, 1, "Rand und Mitte")
LikeWindows("Times mit Kerning", "font-family='Times New Roman' font-size='60'", "Times New Roman", 60, 400, 0, "AVATAR To")
LikeWindows("feste Breite", "font-family='Consolas' font-size='30'", "Consolas", 30, 400, 0, "if (x == 0) {}")
LikeWindows("Zeichen aus anderen Schriften", "font-size='40'", "Segoe UI", 40, 400, 0, "a" + Chr($65E5) + Chr($672C) + Chr($3B1) + "b")
LikeWindows("von rechts nach links", "font-size='40'", "Segoe UI", 40, 400, 0, Chr($5E9) + Chr($5DC) + Chr($5D5) + Chr($5DD) + " abc")
LikeWindows("Farbe", "font-size='50'", "Segoe UI", 50, 400, 0, "Farbe", 20, 100, $E08020)
LikeWindows("mittig", "font-size='30' text-anchor='middle'", "Segoe UI", 30, 400, 0, "in der Mitte", 200, 80, $FFFFFF, 1)
LikeWindows("rechtsbündig", "font-size='30' text-anchor='end'", "Segoe UI", 30, 400, 0, "am Ende", 380, 80, $FFFFFF, 2)
LikeWindows("zwischen zwei Pixeln", "font-size='13'", "Segoe UI", 13, 400, 0, "kleine Schrift 123", 20.25, 100) ; das Ziel von Windows kennt nur ganze Größen
LikeWindows("sehr groß", "font-size='150'", "Segoe UI", 150, 400, 0, "gQ", 20, 110)
LikeWindows("Stärke 600", "font-size='40' font-weight='600'", "Segoe UI", 40, 600, 0, "halbfett")
LikeWindows("Stärke am Namen", "font-size='40' font-family='Segoe UI Semibold'", "Segoe UI", 40, 600, 0, "halbfett")
LikeWindows("Stärke am Namen, leicht", "font-size='40' style='font-family:&quot;Segoe UI Light&quot;'", "Segoe UI", 40, 300, 0, "leicht")
; Ohne die Prüfung wäre auch ein falscher Text gleich
Reference("Segoe UI", 40, 400, 0, "halbfett", 20, 100, $FFFFFF) : Render("<text x='20' y='100' fill='#fff' font-size='40' font-weight='600'>halbfett</text>", *A) : j = Distance(*A, *RefBits, 3, @i)
Check(Bool(i > 40000 And j > 200), "der Vergleich erkennt eine andere Stärke", ": Mittel " + Str(i) + ", größte Abweichung " + Str(j))
Reference("Segoe UI", 40, 400, 0, "halbfett", 20.5, 100, $FFFFFF) : Render("<text x='20' y='100' fill='#fff' font-size='40'>halbfett</text>", *A) : j = Distance(*A, *RefBits, 3, @i)
Check(Bool(j > 100), "und einen halben Pixel", ": Mittel " + Str(i) + ", größte Abweichung " + Str(j))

; --- Schrift wählen ---

t$ = ">Schrift 12</text>" : s$ = "<text x='9' y='90' font-size='40' "
Same("sans-serif", s$ + "font-family='sans-serif'" + t$, s$ + "font-family='Segoe UI'" + t$) : Same("serif", s$ + "font-family='serif'" + t$, s$ + "font-family='Times New Roman'" + t$)
Same("monospace", s$ + "font-family='monospace'" + t$, s$ + "font-family='Consolas'" + t$) : Same("erste vorhandene aus einer Liste", s$ + "font-family='Quatsch, &quot;Gibt es nicht&quot;, Georgia, Arial'" + t$, s$ + "font-family='georgia'" + t$)
Same("bolder", "<g font-weight='normal'>" + s$ + "font-weight='bolder'" + t$ + "</g>", s$ + "font-weight='700'" + t$) : Same("normal", "<g font-weight='bold'>" + s$ + "font-weight='normal'" + t$ + "</g>", s$ + t$) : Same("Stärke 1000", s$ + "font-weight='1000'" + t$, s$ + "font-weight='999'" + t$)
Same("font, umgekehrte Folge", s$ + "style='font:bold italic 40px Arial'" + t$, s$ + "font-family='Arial' font-weight='bold' font-style='italic'" + t$) : Same("font ersetzt die Schrift", "<g font-family='Georgia'>" + s$ + "style='font:40px Arial'" + t$ + "</g>", s$ + "font-family='Arial'" + t$)
Same("lighter", "<g font-weight='bold'>" + s$ + "font-weight='lighter'" + t$ + "</g>", s$ + "font-weight='400'" + t$)
Same("font", s$ + "style='font:italic 700 30px/1.2 &quot;Gibt es nicht&quot;, Georgia, serif'" + t$, s$ + "style='font-size:30px;font-weight:bold;font-style:italic;font-family:Georgia'" + t$)
Same("font mit bold, ohne Zeilenhöhe", s$ + "style='font:bold 2em Arial'" + t$, s$ + "style='font-size:80px;font-weight:bold;font-family:Arial'" + t$)
Same("font setzt Stärke und Neigung zurück", "<g font-weight='bold' font-style='italic'>" + s$ + "style='font:40px Arial'" + t$ + "</g>", s$ + "font-family='Arial'" + t$)
Same("vererbt", "<g font-family='Arial' font-weight='bold' font-style='oblique'>" + s$ + t$ + "</g>", s$ + "font-family='Arial' font-weight='bold' font-style='italic'" + t$) : Same("aus <style>", "<style>.a{font-family:Arial;font-size:30px}</style>" + s$ + "class='a'" + t$, s$ + "style='font-family:Arial;font-size:30px'" + t$)
Differs("fett", s$ + "font-weight='bold'" + t$, s$ + t$) : Differs("kursiv", s$ + "font-style='italic'" + t$, s$ + t$) : Differs("Arial", s$ + "font-family='Arial'" + t$, s$ + t$)
Same("Schriftgröße im transform", "<g transform='scale(200)'><text x='.05' y='.5' font-size='.2'" + t$ + "</g>", "<text x='10' y='100' font-size='40'" + t$, 3)
Same("gebrochene Größe", "<g transform='scale(.5)'><text x='20' y='201' font-size='27'" + t$ + "</g>", "<text x='10' y='100.5' font-size='13.5'" + t$)
Same("winzige Schrift vergrößert", "<g transform='scale(400000)'><text x='.000025' y='.00025' font-size='.0001'" + t$ + "</g>", "<text x='10' y='100' font-size='40'" + t$, 3)
Same("riesige Schrift verkleinert", "<g transform='scale(.01)'><text x='1000' y='10000' font-size='4000'" + t$ + "</g>", "<text x='10' y='100' font-size='40'" + t$, 3)

; --- Lage ---

Same("Teil auf eigenem Platz", "<text x='10' y='40' font-size='30'>eins<tspan x='30' y='90'>zwei</tspan></text>", "<text x='10' y='40' font-size='30'>eins</text><text x='30' y='90' font-size='30'>zwei</text>")
Same("Zeilen mit dy in em", "<text font-size='20'><tspan x='10' dy='1em'>eins</tspan><tspan x='10' dy='1.5em'>zwei</tspan></text>", "<text x='10' y='20' font-size='20'>eins</text><text x='10' y='50' font-size='20'>zwei</text>")
Same("jeder Buchstabe für sich", "<text x='10 60,110' y='40 50 60' font-size='30'>ABCD</text>", "<text x='10' y='40' font-size='30'>A</text><text x='60' y='50' font-size='30'>B</text><text x='110' y='60' font-size='30'>CD</text>")
Same("inneres Element geht vor", "<text x='10 60 110' y='40' font-size='30'>A<tspan x='200'>B</tspan>C</text>", "<text x='10' y='40' font-size='30'>A</text><text x='200' y='40' font-size='30'>B</text><text x='110' y='40' font-size='30'>C</text>")
s$ = Half($D83D) + Half($DE00) : Same("zwei Hälften sind ein Zeichen", "<text x='10 100 200' y='50' font-size='30'>" + s$ + "AB</text>", "<text x='10' y='50' font-size='30'>" + s$ + "</text><text x='100' y='50' font-size='30'>A</text><text x='200' y='50' font-size='30'>B</text>")
Same("mehr Angaben als Zeichen", "<text x='10 60 110 7 x' y='40 40 40 40' dx='0 , 0' font-size='30'>AB</text>", "<text x='10' y='40' font-size='30'>A</text><text x='60' y='40' font-size='30'>B</text>")
Same("letter-spacing", "<text x='10' y='50' font-size='30' letter-spacing='6'>IlI</text>", "<text x='10' y='50' font-size='30' dx='0 6 6'>IlI</text>", 3) : Same("letter-spacing in em, Größe dahinter", "<text x='10' y='50' style='letter-spacing:.2em;font-size:30px'>IlI</text>", "<text x='10' y='50' font-size='30' letter-spacing='6px'>IlI</text>")
Same("jeder Abschnitt richtet sich für sich aus", "<text text-anchor='middle' font-size='20'><tspan x='200' y='30'>kurz</tspan> " + #LF$ + " <tspan x='200' y='60'>eine lange Zeile</tspan></text>", "<text text-anchor='middle' font-size='20' x='200' y='30'>kurz</text><text text-anchor='middle' font-size='20' x='200' y='60'>eine lange Zeile</text>")
value = Reference("Segoe UI", 30, 400, 0, "abc", 0, 50, 0) + Reference("Segoe UI", 30, 700, 0, "def", 0, 50, 0)
Same("Teile zusammen mittig", "<text x='200' y='50' font-size='30' text-anchor='middle'>abc<tspan font-weight='bold'>def</tspan></text>", "<text x='" + StrF(200 - value / 2, 4) + "' y='50' font-size='30'>abc<tspan font-weight='bold'>def</tspan></text>", 2)
Same("und rechtsbündig", "<text x='300' y='50' font-size='30' text-anchor='end'>abc<tspan font-weight='bold'>def</tspan> </text>", "<text x='" + StrF(300 - value, 4) + "' y='50' font-size='30'>abc<tspan font-weight='bold'>def</tspan></text>", 2)
Same("y in Prozent", "<text x='10%' y='50%' font-size='30'>abc</text>", "<text x='42' y='80' font-size='30'>abc</text>")
Render("<text x='100' y='80' font-size='60'>xx</text>", *A) : InkBox(*A, @box) : Check(Bool(box\bottom = 81 Or box\bottom = 80), "auf der Grundlinie", Edges(@box))
Render("<text x='100' y='80' font-size='60' dominant-baseline='middle'>xx</text>", *A) : InkBox(*A, @second) : Check(Bool(Abs(second\top + second\bottom - 160) <= 1), "middle", Edges(@second))
Define dc = CreateCompatibleDC_(0), metric.TEXTMETRIC, font = CreateFont_(-2048, 0, 0, 0, 400, 0, 0, 0, 0, 0, 0, 0, 0, "Segoe UI") : SelectObject_(dc, font) : GetTextMetrics_(dc, @metric) : DeleteObject_(SelectObject_(dc, CreateFont_(-2048, 0, 0, 0, 400, 0, 0, 0, 0, 0, 0, 0, 0, "Courier New"))) : Define courier.TEXTMETRIC : GetTextMetrics_(dc, @courier) : font = GetCurrentObject_(dc, #OBJ_FONT) : DeleteDC_(dc) : DeleteObject_(font)
For i = 1 To 4
  Select i
    Case 1 : value = (metric\tmAscent - metric\tmDescent) / 2 : s$ = "central"
    Case 2 : value = metric\tmAscent * 0.8 : s$ = "hanging"
    Case 3 : value = metric\tmAscent : s$ = "text-before-edge"
    Case 4 : value = -metric\tmDescent : s$ = "text-after-edge"
  EndSelect
  Same("dominant-baseline " + s$, "<g dominant-baseline='" + s$ + "'><text x='20' y='70' font-size='30'>xg</text></g>", "<text x='20' y='" + StrF(70 + value * 30 / 2048, 4) + "' font-size='30'>xg</text>", 3)
Next

Same("Höhe der ersten Schrift gilt", "<text font-family='Courier New' dominant-baseline='text-before-edge' x='20' y='20' font-size='30'>a" + Chr($65E5) + "</text>", "<text font-family='Courier New' x='20' y='" + StrF(20 + courier\tmAscent * 30 / 2048, 4) + "' font-size='30'>a" + Chr($65E5) + "</text>", 3)

; Eine Drehung dreht das fertige Bild
Render("<text x='210' y='80' font-size='30' text-anchor='middle'>drehen</text>", *A) : Render("<text x='210' y='80' font-size='30' text-anchor='middle' transform='rotate(180 210 80)'>drehen</text>", *B)
k = 0 : For i = 0 To #Pixels - 1 : j = (PeekL(*A + i * 4) >> 24 & 255) - (PeekL(*B + (#Pixels - 1 - i) * 4) >> 24 & 255) : If Abs(j) > k : k = Abs(j) : EndIf : Next
Check(Bool(k <= 2 And Filled(*A) > 200), "um 180 Grad gedreht", ": Abweichung " + Str(k))
Render("<text transform='translate(30 10) rotate(90)' font-size='30'>drehen</text>", *A) : Render("<text x='10' y='130' font-size='30'>drehen</text>", *B) : k = 0
For y = 100 To 140 : For x = 0 To 139 : j = (PeekL(*B + (y * #RefW + x) * 4) >> 24 & 255) - (PeekL(*A + (x * #RefW + 159 - y) * 4) >> 24 & 255) : If Abs(j) > k : k = Abs(j) : EndIf : Next : Next
Check(Bool(k <= 10 And Filled(*B) > 200), "um 90 Grad gedreht", ": Abweichung " + Str(k))

; --- Aussehen ---

s$ = "<linearGradient id='g'><stop stop-color='red'/><stop offset='1' stop-color='blue'/></linearGradient>"
Same("ein Verlauf über alle Teile", s$ + "<text x='20' y='90' font-size='60' fill='url(#g)'>Ver<tspan>lauf</tspan></text>", s$ + "<text x='20' y='90' font-size='60' fill='url(#g)'>Ver<tspan dx='0'>lauf</tspan></text>", 3)
value = Reference("Segoe UI", 60, 400, 0, "Verlauf", 20, 90, $FFFFFF) ; reicht von der ersten bis zur letzten Stelle des Textes
Same("Verlauf über die Breite des Textes", s$ + "<text x='20' y='90' font-size='60' fill='url(#g)'>Verlauf</text>", "<linearGradient id='g' gradientUnits='userSpaceOnUse' x1='20' x2='" + StrF(20 + value, 3) + "'><stop stop-color='red'/><stop offset='1' stop-color='blue'/></linearGradient><text x='20' y='90' font-size='60' fill='url(#g)'>Verlauf</text>", 2)
Same("mit Ausschnitt", "<clipPath id='c'><rect width='90' height='160'/></clipPath><text clip-path='url(#c)' x='20' y='90' font-size='60'>Ausschnitt</text>", "<text x='20' y='90' font-size='60'>Ausschnitt</text><g/>", 255)
Render("<clipPath id='c'><rect width='90' height='160'/></clipPath><text clip-path='url(#c)' x='20' y='90' font-size='60'>Ausschnitt</text>", *A) : InkBox(*A, @box) : Check(Bool(box\right <= 90 And box\right > 80), "der Ausschnitt gilt", Edges(@box))
Differs("Kontur", "<text x='20' y='90' font-size='60' stroke='red' stroke-width='3'>Kontur</text>", "<text x='20' y='90' font-size='60'>Kontur</text>")
Render("<text x='20' y='90' font-size='90' fill='none' stroke='red' stroke-width='3'>I</text>", *A) : InkBox(*A, @box) : x = (box\left + box\right) / 2 : CheckQuad(PeekL(*A + (60 * #RefW + x) * 4), 0, "nur die Kontur, innen leer")
Same("Deckkraft der Teile", "<text opacity='.5' x='20' y='90' font-size='40'>a<tspan opacity='.5'>b</tspan></text>", "<text x='20' y='90' font-size='40' fill-opacity='.5'>a<tspan fill-opacity='.25'>b</tspan></text>")
Same("unsichtbarer Teil behält seinen Platz", "<text x='20' y='90' font-size='40'>a<tspan visibility='hidden'>b</tspan>c</text>", "<text x='20' y='90' font-size='40'>a<tspan fill='none'>b</tspan>c</text>")
Same("ausgeblendeter Teil nicht", "<text x='20' y='90' font-size='40'>a<tspan display='none'>bbb</tspan><tspan>c</tspan></text>", "<text x='20' y='90' font-size='40'>a<tspan>c</tspan></text>")
Same("fill-rule gilt nicht für Text", "<text fill-rule='evenodd' x='20' y='90' font-size='40'>e8" + Chr($111) + "</text>", "<text x='20' y='90' font-size='40'>e8" + Chr($111) + "</text>")
Same("als Verweis", "<defs><text id='t' font-size='40'>Ziel</text></defs><use href='#t' x='30' y='80'/>", "<text x='30' y='80' font-size='40'>Ziel</text>")
Same("im Link", "<text x='20' y='90' font-size='40'>a<a href='x'>b</a></text>", "<text x='20' y='90' font-size='40'>a<tspan>b</tspan></text>")

; --- Striche ---
;
; Wo sie liegen, sagt GDI aus derselben Schrift. Der erwartete Strich ist ein gewöhnliches Rechteck.

Procedure.s Bar(family$, size.f, weight, kind, x.d, y.d, w.d, look$) ; 0 unter, 1 über, 2 durch den Text
  Protected dc = CreateCompatibleDC_(0), font = CreateFont_(-2048, 0, 0, 0, weight, 0, 0, 0, 0, 0, 0, 0, 0, family$), old = SelectObject_(dc, font), *m.OUTLINETEXTMETRIC = AllocateMemory(2000), top.d, h.d
  GetOutlineTextMetrics_(dc, 2000, *m)
  Select kind
    Case 0 : top = -*m\otmsUnderscorePosition : h = *m\otmsUnderscoreSize
    Case 1 : top = -*m\otmTextMetrics\tmAscent : h = *m\otmsUnderscoreSize
    Case 2 : top = -*m\otmsStrikeoutPosition : h = *m\otmsStrikeoutSize
  EndSelect
  SelectObject_(dc, old) : DeleteObject_(font) : DeleteDC_(dc) : FreeMemory(*m)
  ProcedureReturn "<rect x='" + StrD(x, 4) + "' y='" + StrD(y + top * size / 2048, 4) + "' width='" + StrD(w, 4) + "' height='" + StrD(h * size / 2048, 4) + "' " + look$ + "/>"
EndProcedure
Define w1.f, w2.f, w3.f, a$, b$, name$
For i = 0 To 3
  name$ = StringField("Segoe UI,Arial,Times New Roman,Consolas", i + 1, ",") : w1 = Reference(name$, 60, 400, 0, "Hxg", 20, 90, 0) : a$ = "<text x='20' y='90' font-size='60' font-family='" + name$ + "'"
  Same(name$ + " unterstrichen", a$ + " text-decoration='underline'>Hxg</text>", Bar(name$, 60, 400, 0, 20, 90, w1, "") + a$ + ">Hxg</text>", 3)
  Same(name$ + " überstrichen", a$ + " text-decoration='overline'>Hxg</text>", Bar(name$, 60, 400, 1, 20, 90, w1, "") + a$ + ">Hxg</text>", 3)
  Same(name$ + " durchgestrichen", a$ + " text-decoration='line-through'>Hxg</text>", a$ + ">Hxg</text>" + Bar(name$, 60, 400, 2, 20, 90, w1, ""), 3)
Next
w1 = Reference("Segoe UI", 60, 400, 0, "abc", 20, 90, 0) : w2 = Reference("Segoe UI", 60, 700, 0, "def", 20, 90, 0) : a$ = "<text x='20' y='90' font-size='60'" : b$ = "abc<tspan font-weight='bold' fill='red'>def</tspan></text>"
Differs("unterstrichen", a$ + " text-decoration='underline'>abc</text>", a$ + ">abc</text>")
Same("alle drei, unten liegen die ersten zwei", a$ + " fill='#0a0' style='text-decoration:LINE-THROUGH underline overline'>g<tspan fill='red'>g</tspan></text>", a$ + " fill='#0a0' text-decoration='underline'><tspan text-decoration='overline' fill='#0a0'><tspan text-decoration='line-through' fill='#0a0'>g<tspan fill='red'>g</tspan></tspan></tspan></text>")
Same("ein Strich über alle Teile, in der Farbe des Textes", a$ + " fill='#00f' text-decoration='underline'>" + b$, Bar("Segoe UI", 60, 400, 0, 20, 90, w1 + w2, "fill='#00f'") + a$ + " fill='#00f'>" + b$, 3)
Same("halb durchsichtig ohne Naht", a$ + " fill-opacity='.5' text-decoration='underline'>" + "abc<tspan font-weight='bold'>def</tspan></text>", Bar("Segoe UI", 60, 400, 0, 20, 90, w1 + w2, "fill-opacity='.5'") + a$ + " fill-opacity='.5'>abc<tspan font-weight='bold'>def</tspan></text>", 3)
Same("Kontur des Strichs ohne Naht", a$ + " stroke='red' stroke-width='2' text-decoration='underline'>abc<tspan font-weight='bold'>def</tspan></text>", Bar("Segoe UI", 60, 400, 0, 20, 90, w1 + w2, "stroke='red' stroke-width='2'") + a$ + " stroke='red' stroke-width='2'>abc<tspan font-weight='bold'>def</tspan></text>", 3)
Same("nur ein Teil", a$ + ">abc<tspan font-weight='bold' text-decoration='underline'>def</tspan></text>", Bar("Segoe UI", 60, 700, 0, 20 + w1, 90, w2, "") + a$ + ">abc<tspan font-weight='bold'>def</tspan></text>", 3)
Same("none innen nimmt nichts weg", a$ + " text-decoration='underline'>abc<tspan text-decoration='none'>def</tspan></text>", a$ + " text-decoration='underline'>abcdef</text>", 3)
Same("none hebt die eigene Angabe auf", a$ + " text-decoration='underline' style='text-decoration:none'>abc</text>", a$ + ">abc</text>")
Same("eigene Farbe", a$ + " style='text-decoration:underline rgb(255, 0, 0)'>abc</text>", Bar("Segoe UI", 60, 400, 0, 20, 90, w1, "fill='red'") + a$ + ">abc</text>", 3) : Same("eigene Farbe als Name", a$ + " style='text-decoration:red underline'>abc</text>", a$ + " style='text-decoration-line:underline;text-decoration-color:#f00'>abc</text>")
Same("currentColor ist die des Textes", a$ + " fill='#00f' style='text-decoration:underline currentColor'>abc</text>", a$ + " fill='#00f' text-decoration='underline'>abc</text>") : Same("aus <style>", "<style>.u{text-decoration:underline}</style>" + a$ + " class='u'>abc</text>", a$ + " text-decoration='underline'>abc</text>")
Same("von einer Gruppe, Schrift vom Text", "<g fill='red' text-decoration='underline'>" + a$ + " fill='#00f'>abc</text></g>", Bar("Segoe UI", 60, 400, 0, 20, 90, w1, "fill='red'") + a$ + " fill='#00f'>abc</text>", 3)
Same("die kleinere Schrift eines Teils ändert ihn nicht", a$ + " text-decoration='underline'>abc<tspan font-size='.001'>x</tspan></text>", Bar("Segoe UI", 60, 400, 0, 20, 90, w1, "") + a$ + ">abc</text>", 3)
Same("mittig ausgerichtet", "<text x='200' y='90' font-size='60' text-anchor='middle' text-decoration='underline'>abc</text>", Bar("Segoe UI", 60, 400, 0, 200 - w1 / 2, 90, w1, "") + "<text x='200' y='90' font-size='60' text-anchor='middle'>abc</text>", 3)
Same("jede Zeile für sich", "<text font-size='30' text-decoration='underline'><tspan x='9' y='40'>eins</tspan><tspan x='99' y='90'>zwei</tspan></text>", "<text font-size='30' text-decoration='underline' x='9' y='40'>eins</text><text font-size='30' text-decoration='underline' x='99' y='90'>zwei</text>")
Same("Leerzeichen am Ende nicht", a$ + " text-decoration='underline'>abc  </text>", a$ + " text-decoration='underline'>abc</text>") : Same("verborgener Teil ohne Strich", a$ + " text-decoration='underline'>abc<tspan visibility='hidden'>def</tspan></text>", a$ + " text-decoration='underline'>abc</text>")
Same("gedreht", "<g transform='rotate(20) scale(.5)'>" + "<text x='90' y='90' font-size='60' text-decoration='underline'>abc</text></g>", "<g transform='rotate(20) scale(.5)'>" + Bar("Segoe UI", 60, 400, 0, 90, 90, w1, "") + "<text x='90' y='90' font-size='60'>abc</text></g>", 3)
s$ = "<linearGradient id='g'><stop stop-color='red'/><stop offset='1' stop-color='blue'/></linearGradient>" : Same("Verlauf über den Kasten des Textes", s$ + a$ + " fill='url(#g)' text-decoration='underline'>abc</text>", "<linearGradient id='g' gradientUnits='userSpaceOnUse' x1='20' x2='" + StrF(20 + w1, 3) + "'><stop stop-color='red'/><stop offset='1' stop-color='blue'/></linearGradient>" + Bar("Segoe UI", 60, 400, 0, 20, 90, w1, "fill='url(#g)'") + a$ + " fill='url(#g)'>abc</text>", 3)
Same("ohne Verdopplung daneben", a$ + " text-decoration='underline'><tspan opacity='.5'>abc</tspan><tspan font-weight='bold'>def</tspan></text>", Bar("Segoe UI", 60, 400, 0, 20, 90, w1, "fill-opacity='.5'") + Bar("Segoe UI", 60, 400, 0, 20 + w1, 90, w2, "") + a$ + "><tspan fill-opacity='.5'>abc</tspan><tspan font-weight='bold'>def</tspan></text>", 3)
t$ = " stroke='red' stroke-width='12' stroke-opacity='.4' stroke-linejoin='round' stroke-miterlimit='1' fill-opacity='.5'" : name$ = "abc<tspan font-weight='bold' stroke='#00f' stroke-width='1' stroke-opacity='1' stroke-linejoin='bevel' fill-opacity='1'>def</tspan></text>"
Same("Kontur wie am Element mit dem Strich", a$ + t$ + " text-decoration='underline'>" + name$, Bar("Segoe UI", 60, 400, 0, 20, 90, w1 + w2, t$) + a$ + t$ + ">" + name$, 3)
t$ = " stroke='red' stroke-width='12' stroke-miterlimit='1'" : name$ = "abc<tspan font-weight='bold' stroke='#00f' stroke-width='1' stroke-miterlimit='9'>def</tspan></text>"
Same("Ecken der Kontur auch", a$ + t$ + " text-decoration='underline'>" + name$, Bar("Segoe UI", 60, 400, 0, 20, 90, w1 + w2, t$) + a$ + t$ + ">" + name$, 3)
t$ = "<linearGradient id='g'><stop stop-color='red'/><stop offset='1' stop-color='blue'/></linearGradient>" + a$ + " fill-opacity='.5' stroke='url(#g)' stroke-width='6'"
Same("eigene Farbe ohne Kontur und ganz deckend", t$ + " style='text-decoration:underline #0a0'>abc</text>", Bar("Segoe UI", 60, 400, 0, 20, 90, w1, "fill='#0a0'") + t$ + ">abc</text>", 3)
Same("auch bei einfarbiger Kontur", a$ + " stroke='red' style='text-decoration:underline #0a0'>abc</text>", Bar("Segoe UI", 60, 400, 0, 20, 90, w1, "fill='#0a0'") + a$ + " stroke='red'>abc</text>", 3)
Same("Farbe mit Leerzeichen vorne", a$ + " style='text-decoration:rgb(255, 0, 0) underline'>abc</text>", a$ + " style='text-decoration:underline red'>abc</text>")
Same("die Kurzform setzt die Farbe zurück", a$ + " style='text-decoration-color:red;text-decoration:underline'>abc</text>", a$ + " text-decoration='underline'>abc</text>")
Same("currentColor auch", a$ + " style='text-decoration:underline red;text-decoration-color:currentColor'>abc</text>", a$ + " text-decoration='underline'>abc</text>")
Same("die Farbe eines Strichs erbt sich nicht", a$ + " style='text-decoration:underline red'>abc<tspan style='text-decoration-line:overline'>d</tspan></text>", a$ + " style='text-decoration:underline red'>abc<tspan style='text-decoration:overline #000'>d</tspan></text>")
w3 = Reference("Segoe UI", 20, 400, 0, "def", 20, 90, 0)
Same("Lage und Dicke nach der Schrift am Strich", a$ + " text-decoration='underline'>abc<tspan font-size='20'>def</tspan></text>", Bar("Segoe UI", 60, 400, 0, 20, 90, w1 + w3, "") + a$ + ">abc<tspan font-size='20'>def</tspan></text>", 3)
Same("Lücke im Text", a$ + " text-decoration='underline'>abc<tspan dx='30' font-weight='bold'>def</tspan></text>", Bar("Segoe UI", 60, 400, 0, 20, 90, w1, "") + Bar("Segoe UI", 60, 400, 0, 50 + w1, 90, w2, "") + a$ + ">abc<tspan dx='30' font-weight='bold'>def</tspan></text>", 3)
Same("Stufe im Text", a$ + " text-decoration='underline'>abc<tspan dy='20' font-weight='bold'>def</tspan></text>", Bar("Segoe UI", 60, 400, 0, 20, 90, w1, "") + Bar("Segoe UI", 60, 400, 0, 20 + w1, 110, w2, "") + a$ + ">abc<tspan dy='20' font-weight='bold'>def</tspan></text>", 3)
Same("Deckkraft eines Teils gilt auch für seinen Strich", a$ + " text-decoration='underline'><tspan opacity='.5'>abc</tspan></text>", a$ + " fill-opacity='.5' text-decoration='underline'>abc</text>", 1)

; --- Leerraum ---

s$ = "<text x='20' y='90' font-size='30' " : t$ = "</text>"
Same("Leerraum zusammengefasst", s$ + ">" + #CRLF$ + "  a " + #TAB$ + #LF$ + " b  " + t$, s$ + ">a b" + t$)
Same("auch über Teile hinweg", s$ + "> a <tspan> b </tspan> c " + t$, s$ + ">a <tspan>b </tspan>c" + t$)
Same("xml:space", s$ + "xml:space='preserve'>  a  b" + t$, s$ + ">" + Chr(160) + Chr(160) + "a" + Chr(160) + Chr(160) + "b" + t$) : Same("white-space", s$ + "style='white-space:pre'>a   b" + t$, s$ + "xml:space='preserve'>a   b" + t$)
Same("CDATA", s$ + ">a<![CDATA[ <b> ]]>c" + t$, s$ + ">a &lt;b&gt; c" + t$) : Same("title darin zählt nicht", s$ + "><title>Titel</title>a" + t$, s$ + ">a" + t$)
Render(s$ + "/><text/><text> </text><text><tspan/></text>", *A) : Check(Bool(Filled(*A) = 0 And Report$ = ""), "leerer Text", ": " + Report$)
Render("<text y='90' font-size='0'>a" + t$ + "<text font-size='-3'>a</text>", *A) : Check(Bool(Filled(*A) = 0 And AUI::LastError() = 0), "Schriftgröße 0")

; --- Hinweise ---

Notes("fehlende Schrift", "<text font-family='Quatsch, Unsinn'>a</text><text font-family='Quatsch'>b</text>", "Schrift Quatsch: 2; ")
Same("statt ihrer kommt Segoe UI", s$ + ">abc" + t$ + "<style/>", s$ + "font-family='Segoe UI'>abc" + t$)
Notes("Text am Pfad", "<text>a<textPath href='#x'>b</textPath></text>", "textPath: 1; ")
Notes("gepunktet", "<text text-decoration='underline dotted'>a<tspan>b</tspan></text>", "text-decoration-style: 1; ") : Notes("eigene Dicke", "<text style='text-decoration:underline;text-decoration-thickness:3px'>a</text>", "text-decoration-thickness: 1; ")
Notes("eigene Dicke in der Kurzform", "<text style='text-decoration:underline 3px'>a</text>", "text-decoration-thickness: 1; ") : Notes("eigener Abstand", "<text style='text-decoration:underline;text-underline-offset:3px'>a</text>", "text-underline-offset: 1; ")
Notes("Art als eigene Angabe", "<text style='text-decoration:underline;text-decoration-style:wavy'>a</text>", "text-decoration-style: 1; ") : Notes("Vorgaben der Schrift", "<text style='text-decoration:underline;text-decoration-thickness:auto;text-underline-offset:from-font'>a</text>", "")
Notes("die Kurzform setzt die Art zurück", "<text style='text-decoration-style:wavy;text-decoration:underline'>a</text>", "") : Notes("die Art erbt sich nicht", "<text style='text-decoration:underline dotted'>a<tspan style='text-decoration-line:overline'>b</tspan></text>", "text-decoration-style: 1; ")
Notes("Art ohne Strich", "<text style='text-decoration-style:wavy'>a</text>", "") : Notes("fehlende Schrift nur einmal", "<text font-family='Quatsch' text-decoration='underline line-through'>a</text>", "Schrift Quatsch: 1; ")
Notes("wie Inkscape es schreibt", "<text style='text-decoration:underline;text-decoration-line:underline;text-decoration-style:solid;text-decoration-color:#000000'>a</text>", "") : Notes("blinken", "<text text-decoration='blink'>a</text>", "text-decoration: 1; ")
Notes("übliche Angaben ohne Wirkung", "<text style='text-decoration:none solid;writing-mode:lr-tb;font-variant:normal;font-stretch:normal;word-spacing:0px;baseline-shift:baseline;direction:ltr;line-height:1.25;-inkscape-font-specification:x'>a</text>", "")
Notes("Kapitälchen in font", "<text style='font:small-caps 12px Arial'>a</text>", "font-variant: 1; ")
Notes("ohne Text keine Meldung", "<g text-decoration='underline dotted'><rect width='5' height='5'/></g>", "")
Notes("rotate und textLength", "<text rotate='5' textLength='90'>a</text>", "rotate: 1; textLength: 1; ")
s$ = "word-spacing=3|baseline-shift=super|writing-mode=tb|direction=rtl|font-stretch=condensed|font-variant=small-caps|text-transform=uppercase"
For i = 1 To 7 : t$ = StringField(s$, i, "|") : Notes(t$, "<text " + ReplaceString(t$, "=", "='") + "'>a</text>", StringField(t$, 1, "=") + ": 1; ") : Next

; --- Grenzen und Mangel ---

start = ElapsedMilliseconds() : ok = Render("<text x='1' y='9'>" + ReplaceString(Space(40000), " ", "l") + "</text>", *A)
Check(Bool(ok And ElapsedMilliseconds() - start < 6000), "40.000 Zeichen", ": " + Str(ElapsedMilliseconds() - start) + " ms")
Check(Bool(AUISvg::Parse(Q("<text>" + ReplaceString(Space(100001), " ", Chr(160)) + "</text>")) = 0 And AUI::LastError() = AUI::#ErrorCode_PictureTooBig), "mehr sind zu viele", ": Fehler " + Str(AUI::LastError()))
Check(Bool(AUISvg::Parse(Q("<text>" + ReplaceString(Space(200), " ", "<tspan>") + "a" + ReplaceString(Space(200), " ", "</tspan>") + "</text>")) = 0 And AUI::LastError() = AUI::#ErrorCode_PictureTooBig), "zu tief geschachtelt")

t$ = Q("<text x='20' y='50' font-family='Quatsch, Arial' letter-spacing='1' text-decoration='underline line-through'>ab<tspan font-weight='bold' stroke='red' opacity='.5'>cd</tspan></text>")
picture = AUISvg::Parse(t$) : AUI::ObjectFree(picture) : before = AUI::TestCounter(0) : ok = #True : j = 0 : k = 0
For n = 1 To 60
  AUI::TestFailAlloc(n) : picture = AUISvg::Parse(t$) : i = AUI::LastError() : AUI::TestFailAlloc(0)
  If picture : AUI::ObjectFree(picture) : Else : j + 1 : If i <> AUI::#ErrorCode_OutOfMemory : ok = #False : EndIf : EndIf
  If AUI::TestCounter(0) <> before : ok = #False : EndIf
Next
Check(Bool(ok And j > 5 And j < 60), "Speichermangel an jeder Stelle", ": " + Str(j) + " Fehler")
For n = 1 To 60
  AUI::TestFailCom(n) : picture = AUISvg::Parse(t$) : i = AUI::LastError() : AUI::TestFailCom(0)
  If picture : AUI::ObjectFree(picture) : first = n : Else : k + 1 : If i = 0 Or first : ok = #False : EndIf : EndIf ; geht es einmal gut, dann ab da immer
  If AUI::TestCounter(0) <> before : ok = #False : EndIf
Next
Check(Bool(ok And k > 8 And k < 60), "Fehler von DirectWrite an jeder Stelle", ": " + Str(k) + " Fehler")
picture = AUISvg::Parse(t$) : AUI::ObjectFree(picture) : CheckQuad(Bool(picture), 1, "danach geht es wieder")

s$ = "<text x='20 30' y='50' dx='1em' style='text-decoration:underline rgb(9 9 9) line-through' font='bold 12px Arial' font-size='20' text-anchor='middle' letter-spacing='.1em'>ab <tspan dy='1.2em' x='5' font-weight='700' xml:space='preserve'>c  d</tspan>" + Half($D83D) + Half($DE00) + "<tspan dominant-baseline='hanging' style='font:italic 9px/2 serif'>e</tspan></text>"
RandomSeed(15) : k = 0 : before = AUI::TestCounter(0) : ok = #True
For n = 1 To 1500
  t$ = s$
  For i = 0 To Random(3)
    j = 2 + Random(Len(s$) - 3)
    Select Random(3)
      Case 0 : t$ = Left(t$, j - 1) + Mid(t$, j + 1 + Random(6))
      Case 1 : t$ = InsertString(t$, Mid("0123456789.-eE, %/'<>&;" + Half($DC00) + Half($D800), 1 + Random(24), 1), j)
      Case 2 : t$ = InsertString(t$, StringField("99999999999999999999,1e999,-1e-999,NaN,0,em,%,inherit, ", 1 + Random(8), ","), j)
      Case 3 : t$ = InsertString(t$, Mid(s$, 1 + Random(Len(s$) - 1), Random(40)), j)
    EndSelect
  Next
  picture = AUISvg::Parse(Q(t$)) : If picture : k + 1 : AUI::TestPicture(picture, *A, #RefW, #RefH, $FF000000) : AUI::ObjectFree(picture) : ElseIf AUI::LastError() = 0 : ok = #False : EndIf
Next
Check(Bool(ok And k > 100), "1500 beschädigte Texte ohne Absturz", ": " + Str(k) + " lesbar, " + Str(AUI::TestCounter(0) - before) + " übrig") : CheckQuad(AUI::TestCounter(0), before, "danach kein Leck")

CheckQuad(AUI::Shutdown(), 0, "Shutdown ohne Leck")
CheckMask("OutlineCreate", 0, "OutlineCreate hält die ABI ein") : CheckMask("OutlineFree", 0, "OutlineFree hält die ABI ein") : CheckMask("OutlineFamily", 0, "OutlineFamily hält die ABI ein")
TestEnd()
