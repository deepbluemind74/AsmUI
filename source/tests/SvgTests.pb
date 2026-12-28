; SvgTests.pb - SVG lesen, Bilder in Controls. Den Zeichner selbst prüft PathTests.pb.
;
; Die Dateien in tests\svg hat Inkscape 1.4.4 geschrieben, einmal in seinem eigenen Format, einmal als
; "Plain SVG" und einmal mit in Pfade umgewandelten Objekten. Die PNG-Bilder dazu sind auch von Inkscape.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

#P = 40 ; Kantenlänge der Vergleichsbilder
Global *A = AllocateMemory(400 * 400 * 4), *B = AllocateMemory(400 * 400 * 4), Report$, ThreadResult

Procedure.s Q(text$) ; einfache Anführungszeichen lesen sich in PureBasic besser
  ProcedureReturn "<svg xmlns='http://www.w3.org/2000/svg' xmlns:xlink='http://www.w3.org/1999/xlink' width='40' height='40'>" + text$ + "</svg>"
EndProcedure

Procedure Render(svg$, *bits, w = #P, h = #P, color = $FF000000)
  Protected picture = AUISvg::Parse(svg$)
  Report$ = ReplaceString(AUISvg::Report(), #LF$, "; ")
  If picture = 0 : FillMemory(*bits, w * h * 4, 1) : ProcedureReturn #False : EndIf
  AUI::TestPicture(picture, *bits, w, h, color)
  AUI::ObjectFree(picture)
  ProcedureReturn #True
EndProcedure

Procedure At(x, y, *bits = 0, w = #P)
  If *bits = 0 : *bits = *A : EndIf
  ProcedureReturn PeekL(*bits + (y * w + x) * 4) & $FFFFFFFF
EndProcedure

; Größter Unterschied eines Kanals, *mean bekommt den Mittelwert in Tausendsteln
Procedure Distance(*one, *two, count, *mean.Integer = 0)
  Protected i, delta, worst, sum.q
  For i = 0 To count * 4 - 1
    delta = PeekA(*one + i) - PeekA(*two + i) : If delta < 0 : delta = -delta : EndIf
    sum + delta : If delta > worst : worst = delta : EndIf
  Next
  If *mean : *mean\i = sum * 1000 / (count * 4) : EndIf
  ProcedureReturn worst
EndProcedure

; Beide Schreibweisen müssen dasselbe Bild ergeben, und zwar kein leeres
Procedure Same(name$, one$, two$, tolerance = 1)
  Protected i, filled, worst, ok = Render(Q(one$), *A), first$ = Report$
  ok & Render(Q(two$), *B)
  For i = 0 To #P * #P - 1 : filled + Bool(PeekL(*A + i * 4)) : Next
  worst = Distance(*A, *B, #P * #P)
  Check(Bool(ok And worst <= tolerance And filled > 20 And first$ + Report$ = ""), name$, ": Abweichung " + Str(worst) + ", gefüllt " + Str(filled) + " " + first$ + Report$)
EndProcedure

Procedure Notes(name$, svg$, expected$)
  Protected ok = Render(Q(svg$), *A)
  Check(Bool(ok And Report$ = expected$), name$, ": '" + Report$ + "'")
EndProcedure

Procedure Size(name$, attributes$, w.f, h.f)
  Protected picture = AUISvg::Parse("<svg " + attributes$ + "/>"), pw.f = AUI::PictureWidth(picture), ph.f = AUI::PictureHeight(picture)
  Check(Bool(picture And Abs(pw - w) < 0.01 And Abs(ph - h) < 0.01), name$, ": " + StrF(pw) + " x " + StrF(ph))
  AUI::ObjectFree(picture)
EndProcedure

Procedure Bad(name$, svg$, error)
  Protected picture = AUISvg::Parse(svg$)
  Check(Bool(picture = 0 And AUI::LastError() = error), name$, ": " + Str(picture) + ", Fehler " + Str(AUI::LastError()))
EndProcedure

Procedure ForeignThread(unused)
  ThreadResult = Bool(AUISvg::Parse(Q("")) = 0 And AUI::LastError() = AUI::#ErrorCode_WrongThread)
EndProcedure

Define i, j, k, n, ok, s$, t$, picture, other, image, button, before, file$, mean, worst, thread, box.RECT, second.RECT, name$, a$, b$, c$, d$

OpenTestWindow(0, #W, #H)

; --- Fehler ---

Check(Bool(AUISvg::Parse(Q("")) = 0 And AUI::LastError() = AUI::#ErrorCode_NotInitialized), "AUISvg::Parse ohne Init")
Check(Bool(AUISvg::Load("gibtesnicht.svg") = 0 And AUI::LastError() = AUI::#ErrorCode_NotInitialized), "AUISvg::Load ohne Init")
AUI::Init()
thread = CreateThread(@ForeignThread(), 0) : WaitThread(thread) : Check(ThreadResult, "AUISvg::Parse aus einem fremden Thread")
before = AUI::TestCounter(0)
Check(Bool(AUISvg::Load("gibtesnicht.svg") = 0 And AUI::LastError() = AUI::#ErrorCode_FileNotFound), "Datei fehlt")
Check(Bool(AUISvg::Load("") = 0 And AUI::LastError() = AUI::#ErrorCode_FileNotFound), "leerer Dateiname")
Check(Bool(AUISvg::Load(GetTemporaryDirectory()) = 0 And AUI::LastError() = AUI::#ErrorCode_FileNotFound), "Ordner statt Datei")
file$ = GetTemporaryDirectory() + "AsmUI-Test-" + Str(GetCurrentProcessId_()) + ".svg"
CreateFile(0, file$) : CloseFile(0)
Check(Bool(AUISvg::Load(file$) = 0 And AUI::LastError() = AUI::#ErrorCode_InvalidSvg), "leere Datei")
Define *large = AllocateMemory(16 << 20 + 1) : CreateFile(0, file$) : WriteData(0, *large, 16 << 20 + 1) : CloseFile(0) : FreeMemory(*large)
Check(Bool(AUISvg::Load(file$) = 0 And AUI::LastError() = AUI::#ErrorCode_PictureTooBig), "Datei über 16 MB")
CreateFile(0, file$) : WriteStringFormat(0, #PB_UTF8) : WriteString(0, "<?xml version='1.0' encoding='UTF-8'?><svg width='7' height='5'><title>Größe</title></svg>", #PB_UTF8) : CloseFile(0)
picture = AUISvg::Load(file$) : Check(Bool(AUI::PictureWidth(picture) = 7 And AUI::PictureHeight(picture) = 5), "UTF-8 mit BOM") : AUI::ObjectFree(picture)
CreateFile(0, file$) : WriteString(0, "<?xml version='1.0' encoding='ISO-8859-1'?><svg width='7' height='5'><title>Gr" + Chr($F6) + "e</title></svg>", #PB_Ascii) : CloseFile(0)
picture = AUISvg::Load(file$) : Check(picture, "ISO-8859-1") : AUI::ObjectFree(picture)
DeleteFile(file$)
Bad("leerer Text", "", AUI::#ErrorCode_InvalidSvg)
Bad("kein XML", "hallo", AUI::#ErrorCode_InvalidSvg)
Bad("anderes XML", "<html/>", AUI::#ErrorCode_InvalidSvg)
Bad("abgeschnittene Datei", "<svg><path d='M0 0", AUI::#ErrorCode_InvalidSvg)
Bad("Breite 0", "<svg width='0' height='5'/>", AUI::#ErrorCode_InvalidSvg)
Bad("negative Höhe", "<svg width='5' height='-5'/>", AUI::#ErrorCode_InvalidSvg)
Bad("riesige Breite", "<svg width='1e30' height='5'/>", AUI::#ErrorCode_InvalidSvg)
Bad("zu tief geschachtelt", "<svg>" + ReplaceString(Space(5000), " ", "<g>") + ReplaceString(Space(5000), " ", "</g>") + "</svg>", AUI::#ErrorCode_PictureTooBig)
Bad("use auf sich selbst", Q("<g id='a'><use href='#a'/></g>"), AUI::#ErrorCode_PictureTooBig)
s$ = "<g id='a0'><path d='M0 0h1v1z'/></g>"
For i = 1 To 40 : s$ + "<g id='a" + Str(i) + "'><use href='#a" + Str(i - 1) + "'/><use href='#a" + Str(i - 1) + "'/></g>" : Next
Bad("use, das sich verdoppelt", Q(s$), AUI::#ErrorCode_PictureTooBig)
Bad("zu viele Punkte", Q("<path d='M0 0 " + ReplaceString(Space(600000), " ", "h1") + "'/>"), AUI::#ErrorCode_PictureTooBig)
CheckQuad(AUI::TestCounter(0), before + Bool(before = 0), "nach allen Fehlern kein Leck")

; --- Größe ---

Size("ohne Angaben", "", 300, 150)
Size("Pixel", "width='20px' height='30'", 20, 30)
Size("Millimeter", "width='25.4mm' height='2.54cm'", 96, 96)
Size("Zoll und Punkt", "width='1in' height='72pt'", 96, 96)
Size("nur viewBox", "viewBox='5 5 24 12'", 24, 12)
Size("Prozent", "width='100%' height='50%' viewBox='0 0 40 80'", 40, 40)
Size("nur Breite", "width='48' viewBox='0 0 24 12'", 48, 24)
Size("nur Höhe", "height='48' viewBox='0,0,24,12'", 96, 48)
Size("unbrauchbare viewBox", "width='20' height='10' viewBox='0 0 0 5'", 20, 10)

; --- Pfade: jede Schreibweise gegen eine einfache ---

Same("relative Befehle", "<path d='m5 5 l20 0 l0 20 l-20 0 z'/>", "<path d='M5 5L25 5L25 25L5 25Z'/>")
Same("H, V und Wiederholung", "<path d='M5,5 25,5 25,25 H5V5'/>", "<path d='M5 5h20v20h-20z'/>")
Same("ohne Trennzeichen", "<path d='M5.5.5l20-.5-.5 20.5.0e1-1z'/>", "<path d='M5.5 0.5L25.5 0L25 20.5L25 19.5Z'/>")
Same("Exponent", "<path d='M5e0 .5e1H2.5E+1V250e-1H5z'/>", "<path d='M5 5h20v20h-20z'/>")
Same("nach Z geht es am Anfang weiter", "<path d='M5 5h10v10h-10zl20 20h5v5z'/>", "<path d='M5 5h10v10h-10zM5 5l20 20h5v5z'/>")
Same("S spiegelt den Kontrollpunkt", "<path d='M2 20C2 5 15 5 18 20S34 35 36 20z'/>", "<path d='M2 20C2 5 15 5 18 20C21 35 34 35 36 20z'/>")
Same("S ohne Kurve davor", "<path d='M2 20S34 35 36 20z'/>", "<path d='M2 20C2 20 34 35 36 20z'/>")
Same("Q als C", "<path d='M3 30Q18 0 33 30z'/>", "<path d='M3 30C13 10 23 10 33 30z'/>")
Same("T spiegelt", "<path d='M2 20Q8 5 14 20T26 20t10 0z'/>", "<path d='M2 20Q8 5 14 20Q20 35 26 20Q32 5 36 20z'/>", 90)
Same("Bogen als Kreis", "<path d='M5 20a15 15 0 1 1 30 0a15 15 0 1 1-30 0z'/>", "<circle cx='20' cy='20' r='15'/>", 3)
Same("Bogen mit Schaltern ohne Trennung", "<path d='M5 20a15 15 0 1130 0 15 15 0 11-30 0z'/>", "<circle cx='20' cy='20' r='15'/>", 3)
Same("zu kleiner Radius wächst", "<path d='M5 20a1 1 0 0 1 30 0z'/>", "<path d='M5 20a15 15 0 0 1 30 0z'/>")
Same("Bogen mit Radius 0", "<path d='M5 5a0 9 0 0 1 30 0v20z'/>", "<path d='M5 5h30v20z'/>")
Same("gedrehter Bogen", "<path d='M8 20a12 6 30 1 0 24 0z'/>", "<path d='M8 20a6 12 120 1 0 24 0z'/>", 2)
Same("langer und kurzer Bogen", "<path d='M20 5A15 15 0 0 1 35 20L20 20z'/><path d='M20 5A15 15 0 1 0 35 20L20 20z'/>", "<circle cx='20' cy='20' r='15'/>", 90)

; --- Grundformen ---

Same("rect", "<rect x='5' y='6' width='20' height='10'/>", "<path d='M5 6h20v10h-20z'/>")
Same("rect, nur rx", "<rect x='5' y='5' width='30' height='20' rx='6'/>", "<rect x='5' y='5' width='30' height='20' rx='6' ry='6'/>")
Same("rect, rx begrenzt", "<rect x='5' y='5' width='30' height='20' rx='99'/>", "<rect x='5' y='5' width='30' height='20' rx='15' ry='10'/>")
Same("rect in Prozent", "<rect x='25%' y='10%' width='50%' height='50%'/>", "<rect x='10' y='4' width='20' height='20'/>")
Same("ellipse", "<ellipse cx='20' cy='15' rx='12' ry='8'/>", "<rect x='8' y='7' width='24' height='16' rx='12' ry='8'/>", 2)
Same("polygon", "<polygon points='5,5 35,5 20,30'/>", "<path d='M5 5H35L20 30z'/>")
Same("polyline", "<polyline points='5 5 35 5 20 30' fill='none' stroke='red'/>", "<path d='M5 5H35L20 30' fill='none' stroke='red'/>")
Same("line", "<line x1='5' y1='6' x2='30' y2='28' stroke='#0a0' stroke-width='3'/>", "<path d='M5 6L30 28' stroke='#0a0' stroke-width='3'/>")

; --- Farben und Eigenschaften ---

Procedure Color(name$, fill$, expected)
  Render(Q("<rect width='40' height='40' " + fill$ + "/>"), *A)
  Check(Bool(At(20, 20) = expected And Report$ = ""), name$, ": $" + Hex(At(20, 20)) + " " + Report$)
EndProcedure
Color("schwarz ist Vorgabe", "", $FF000000)
Color("#rgb", "fill='#1aF'", $FF11AAFF)
Color("#rrggbb", "fill=' #12aBcD '", $FF12ABCD)
Color("#rgba", "fill='#f008'", $88880000)
Color("#rrggbbaa", "fill='#ff000080'", $80800000)
Color("rgb()", "fill='rgb(1, 2,3)'", $FF010203)
Color("rgb() in Prozent", "fill='rgb(100%,50%,0%)'", $FFFF8000)
Color("rgba()", "fill='rgba(255 0 0 / 50%)'", $80800000)
Color("Name", "fill='RebeccaPurple'", $FF663399)
Color("erster und letzter Name", "fill='yellowgreen'", $FF9ACD32)
Color("none", "fill='none'", 0)
Color("transparent", "fill='transparent'", 0)
Color("fill-opacity", "fill='red' fill-opacity='.5'", $80800000)
Color("opacity mal fill-opacity", "fill='red' fill-opacity='50%' opacity='0.5'", $40400000)
Color("style schlägt Attribut", "fill='red' style='fill:blue ; stroke : none'", $FF0000FF)
Color("!important", "style='fill:lime !important'", $FF00FF00)
Color("currentColor mit color", "color='#102030' fill='currentColor'", $FF102030)
Color("Ersatzfarbe", "fill='url(#fehlt) #00f'", $FF0000FF)
Color("Verweis ohne Ziel und Ersatz", "fill='url(#fehlt)'", 0)
Color("display", "fill='red' display='none'", 0)
Color("visibility", "fill='red' visibility='hidden'", 0)
Render(Q("<rect width='40' height='40' fill='currentColor' fill-opacity='.5'/>"), *A, #P, #P, $FFFF8000)
CheckQuad(At(5, 5), $80804000, "currentColor ist die Farbe des Controls")
Render(Q("<rect width='40' height='40' fill='currentColor' fill-opacity='.5'/>"), *A, #P, #P, $80FF8000)
CheckQuad(At(5, 5), $40402000, "currentColor mit eigener Deckkraft")

Same("Vererbung", "<g fill='red' stroke='blue' stroke-width='4'><g><rect x='9' y='9' width='20' height='20'/></g></g>", "<rect x='9' y='9' width='20' height='20' style='fill:red;stroke:blue;stroke-width:4px'/>")
Same("CSS", "<style>/* x { } */ rect{fill:red} .a, .b{fill:blue} #c{fill:lime} rect.d{stroke:red}</style><rect width='9' height='9'/><rect class='x a' x='10' width='9' height='9'/><rect class='a' id='c' x='20' width='9' height='9'/><rect class='d' y='20' width='9' height='9'/>", "<rect width='9' height='9' fill='red'/><rect x='10' width='9' height='9' fill='blue'/><rect x='20' width='9' height='9' fill='lime'/><rect y='20' width='9' height='9' fill='red' stroke='red'/>")
Same("CSS in CDATA mit Komma", "<style type='text/css'><![CDATA[ .cls-1,.cls-2{fill:#123456;} .cls-2{opacity:.5} ]]></style><rect class='cls-2' width='20' height='20'/>", "<rect width='20' height='20' fill='#123456' opacity='.5'/>")
Same("fill-rule", "<path fill-rule='evenodd' d='M5 5h30v30h-30zM15 15h10v10h-10z'/>", "<path d='M5 5h30v30h-30zM15 15v10h10v-10z'/>")
Same("paint-order", "<rect x='9' y='9' width='20' height='20' fill='red' stroke='blue' stroke-width='6' style='paint-order:stroke'/>", "<rect x='6' y='6' width='26' height='26' fill='blue'/><rect x='9' y='9' width='20' height='20' fill='red'/>")

; Deckkraft der Gruppe: die Überlappung ist nicht dichter
Render(Q("<g opacity='.5'><rect width='25' height='40' fill='red'/><rect x='15' width='25' height='40' fill='red'/></g>"), *A)
Check(Bool(At(5, 5) = $80800000 And At(20, 5) = $80800000), "Deckkraft einer Gruppe", ": $" + Hex(At(5, 5)) + " $" + Hex(At(20, 5)))
Render(Q("<rect x='10' y='10' width='20' height='20' fill='red' stroke='red' stroke-width='10' opacity='.5'/>"), *A)
Check(Bool(At(7, 20) = $80800000 And At(12, 20) = $80800000), "Deckkraft mit Fläche und Kontur")

; --- Anordnung ---

Same("translate und scale", "<rect width='5' height='5' transform='translate(10,8) scale(4 2)'/>", "<rect x='10' y='8' width='20' height='10'/>")
Same("rotate um einen Punkt", "<rect x='5' y='10' width='30' height='10' transform='rotate(90 20 20)'/>", "<rect x='20' y='5' width='10' height='30'/>")
Same("matrix und skewX", "<rect x='5' y='5' width='10' height='20' transform='matrix(1 0 .5 1 0 0)'/>", "<rect x='5' y='5' width='10' height='20' transform='skewX(26.565051)'/>")
Same("Gruppen in Gruppen", "<g transform='translate(5)'><g transform='scale(2)'><rect width='9' height='9' transform='translate(1 2)'/></g></g>", "<rect x='7' y='4' width='18' height='18'/>")
Same("use", "<defs><g id='a'><rect width='9' height='9'/></g></defs><use xlink:href='#a' x='5' y='6' fill='red'/><use href='#a' transform='translate(20 20)'/>", "<rect x='5' y='6' width='9' height='9' fill='red'/><rect x='20' y='20' width='9' height='9'/>")
Same("symbol mit viewBox", "<symbol id='s' viewBox='0 0 10 10'><rect x='1' y='1' width='8' height='8'/></symbol><use href='#s' x='10' y='5' width='20' height='20'/>", "<rect x='12' y='7' width='16' height='16'/>")
Same("svg im svg", "<svg x='4' y='6' width='20' height='10' viewBox='0 0 10 10'><rect width='10' height='10'/></svg>", "<rect x='9' y='6' width='10' height='10'/>")
Same("preserveAspectRatio", "<svg width='20' height='10' viewBox='0 0 10 10' preserveAspectRatio='xMaxYMid meet'><rect width='10' height='10'/></svg><svg y='20' width='20' height='10' viewBox='0 0 10 10' preserveAspectRatio='none'><rect width='10' height='10'/></svg>", "<rect x='10' width='10' height='10'/><rect y='20' width='20' height='10'/>")
Same("switch nimmt das erste passende", "<switch><foreignObject requiredExtensions='x'/><rect width='9' height='9'/><rect width='30' height='30'/></switch>", "<rect width='9' height='9'/>")
Same("rechteckiger Ausschnitt", "<clipPath id='c'><rect width='20' height='10' x='2'/></clipPath><g clip-path='url(#c)' transform='translate(3 4)'><circle cx='10' cy='10' r='20'/></g>", "<rect x='5' y='4' width='20' height='10'/>")
Same("svg: als Vorsilbe", "<s:g xmlns:s='http://www.w3.org/2000/svg'/><rect width='9' height='9'/>", "<rect width='9' height='9'/>")

; --- Verläufe ---

Same("Verlauf über die Form oder im Raum", "<linearGradient id='g'><stop offset='0' stop-color='red'/><stop offset='1' stop-color='blue'/></linearGradient><rect x='10' width='20' height='20' fill='url(#g)'/>", "<linearGradient id='g' gradientUnits='userSpaceOnUse' x1='10' y1='0' x2='30' y2='0'><stop offset='0%' stop-color='red'/><stop offset='100%' style='stop-color:blue'/></linearGradient><rect x='10' width='20' height='20' fill='url(#g)'/>")
Same("Verlauf erbt mit href", "<linearGradient id='a'><stop stop-color='red'/><stop offset='1' stop-opacity='0'/></linearGradient><linearGradient id='b' xlink:href='#a' x1='0' x2='0' y2='1'/><rect width='30' height='30' fill='url(#b)'/>", "<linearGradient id='b' gradientTransform='rotate(90)'><stop offset='0' stop-color='red'/><stop offset='1' stop-color='black' stop-opacity='0'/></linearGradient><rect width='30' height='30' fill='url(#b)'/>", 2)
Render(Q("<linearGradient id='g'><stop offset='.25' stop-color='red'/><stop offset='.5' stop-color='red'/><stop offset='.5' stop-color='#00f'/></linearGradient><rect width='40' height='40' fill='url(#g)'/>"), *A)
Check(Bool(At(2, 9) = $FFFF0000 And At(19, 9) = $FFFF0000 And At(21, 9) = $FF0000FF), "harter Übergang")
Render(Q("<radialGradient id='g'><stop offset='0' stop-color='#fff'/><stop offset='1' stop-color='#000'/></radialGradient><rect width='40' height='40' fill='url(#g)'/>"), *A)
i = At(20, 20) & 255 : j = At(30, 20) & 255 : k = At(1, 1) & 255
Check(Bool(i > 245 And j > 115 And j < 128 And k = 0 And At(20, 30) & 255 = j), "radialer Verlauf", ": " + Str(i) + " " + Str(j) + " " + Str(k))
Render("<svg viewBox='0 0 400 4'><linearGradient id='g'><stop stop-color='#000'/><stop offset='1' stop-color='#fff'/></linearGradient><rect width='400' height='4' fill='url(#g)'/></svg>", *A, 400, 4)
ok = #True : For i = 0 To 399 : j = At(i, 2, *A, 400) & 255 : If Abs(j - (i + 0.5) * 255 / 400) > 1.1 : ok = #False : EndIf : Next
Check(ok, "breiter Verlauf ohne Sprung")
Color("eine Farbe im Verlauf", "fill='url(#g)'/><linearGradient id='g'><stop stop-color='red'/></linearGradient><g", $FFFF0000)
Same("Verlauf in der Kontur", "<linearGradient id='g' gradientUnits='userSpaceOnUse' x2='40'><stop stop-color='red'/><stop offset='1' stop-color='blue'/></linearGradient><path d='M0 20h40' stroke='url(#g)' stroke-width='10'/>", "<linearGradient id='g' gradientUnits='userSpaceOnUse' x2='40'><stop stop-color='red'/><stop offset='1' stop-color='blue'/></linearGradient><rect y='15' width='40' height='10' fill='url(#g)'/>")

; --- Farben des Designs ---

Procedure.s Tone(index) ; eine Farbe des Designs als feste Farbe
  Protected color = AUI::ThemeGetColor(index)
  ProcedureReturn "#" + RSet(Hex(Red(color) << 16 | Green(color) << 8 | Blue(color)), 6, "0")
EndProcedure
AUI::ThemeSet(AUI::#Theme_Dark) : a$ = "var(--theme-accent)" : b$ = "var(--theme-text)" : c$ = Tone(AUI::#Palette_Accent) : d$ = Tone(AUI::#Palette_Text) : t$ = "<rect width='40' height='40' fill='url(#g)'/>"
Same("als Fläche und Kontur, halb durchsichtig", "<rect x='9' y='9' width='20' height='20' fill='" + a$ + "' stroke='" + b$ + "' stroke-width='4' opacity='.5'/>", "<rect x='9' y='9' width='20' height='20' fill='" + c$ + "' stroke='" + d$ + "' stroke-width='4' opacity='.5'/>")
Same("in <style>", "<style>.a{fill: var( --theme-accent , red ) !important}</style><rect class='a' width='20' height='20'/>", "<rect width='20' height='20' fill='" + c$ + "'/>") : Same("vererbt", "<g fill='" + a$ + "'><rect width='20' height='20'/></g>", "<rect width='20' height='20' fill='" + c$ + "'/>")
Same("statt eines Verlaufs", "<linearGradient id='g'><stop stop-color='red'/></linearGradient><rect width='20' height='20' fill='url(#g)' style='fill:" + a$ + "'/>", "<rect width='20' height='20' fill='" + c$ + "'/>")
Same("Verlauf", "<linearGradient id='g'><stop stop-color='" + a$ + "'/><stop offset='1' stop-color='" + b$ + "'/></linearGradient>" + t$, "<linearGradient id='g'><stop stop-color='" + c$ + "'/><stop offset='1' stop-color='" + d$ + "'/></linearGradient>" + t$)
Same("Verlauf mit festen, durchsichtigen und doppelten Stellen", "<linearGradient id='g'><stop offset='.2' stop-color='" + a$ + "' stop-opacity='.3'/><stop offset='.5' stop-color='red'/><stop offset='.5' stop-color='" + b$ + "'/><stop offset='.8' stop-color='none'/></linearGradient>" + t$,
     "<linearGradient id='g'><stop offset='.2' stop-color='" + c$ + "' stop-opacity='.3'/><stop offset='.5' stop-color='red'/><stop offset='.5' stop-color='" + d$ + "'/><stop offset='.8' stop-color='#000' stop-opacity='0'/></linearGradient>" + t$, 2)
Same("radialer Verlauf, von einem anderen geerbt", "<linearGradient id='h'><stop stop-color='" + a$ + "'/><stop offset='1' stop-color='#0f0'/></linearGradient><radialGradient id='g' href='#h'/>" + t$, "<radialGradient id='g'><stop stop-color='" + c$ + "'/><stop offset='1' stop-color='#0f0'/></radialGradient>" + t$)
Same("Verlauf ohne Ausdehnung", "<linearGradient id='g' x2='0'><stop stop-color='red'/><stop offset='1' stop-color='" + a$ + "'/></linearGradient>" + t$, "<rect width='40' height='40' fill='" + c$ + "'/>")
Same("currentColor im Verlauf", "<linearGradient id='g'><stop stop-color='currentColor'/><stop offset='1' stop-color='red'/></linearGradient>" + t$, "<linearGradient id='g'><stop stop-color='#000'/><stop offset='1' stop-color='red'/></linearGradient>" + t$)
Same("color im Verlauf", "<linearGradient id='g' ><stop color='" + a$ + "' stop-color='currentColor'/><stop offset='1' stop-color='red'/></linearGradient>" + t$, "<linearGradient id='g'><stop stop-color='" + c$ + "'/><stop offset='1' stop-color='red'/></linearGradient>" + t$)
Same("Farbmuster über einen Verweis, mit Deckkraft", "<linearGradient id='theme-accent'><stop stop-color='red' stop-opacity='.5'/></linearGradient><linearGradient id='g' href='#theme-accent'/>" + t$, "<rect width='40' height='40' fill='" + c$ + "' fill-opacity='.5'/>")
Same("mit zwei Farben ist es ein gewöhnlicher Verlauf", "<linearGradient id='theme-accent'><stop stop-color='red'/><stop offset='1' stop-color='#00f'/></linearGradient><rect width='40' height='40' fill='url(#theme-accent)'/>", "<linearGradient id='g'><stop stop-color='red'/><stop offset='1' stop-color='#00f'/></linearGradient>" + t$)
Render(Q("<rect width='40' height='40' fill='var(--marke, #123456)'/>"), *A) : CheckQuad(At(9, 9), $FF123456, "unbekannter Name: die Farbe dahinter") : Check(Bool(Report$ = "Farbe --marke: 1; "), "und ein Hinweis", ": " + Report$)
Render(Q("<rect width='40' height='40' fill='var(--marke, var(--theme-accent, red))'/>"), *A) : CheckQuad(At(9, 9), $FF000000 | Val("$" + Mid(c$, 2)), "ineinander") : Render(Q("<rect width='40' height='40' fill='red' style='fill:var(--marke, rgb(1, 2, 3))'/>"), *A) : CheckQuad(At(9, 9), $FF010203, "Klammern in der Farbe dahinter")
Notes("unbekannt ohne Farbe dahinter", "<rect fill='var(--theme-foo)'/>", "Farbe --theme-foo: 1; ") : Notes("unvollständig", "<rect fill='var('/><rect fill='var()'/><rect fill='var(,'/>", "Farbe : 3; ") : Notes("vertipptes Farbmuster", "<linearGradient id='theme-akzent'><stop/></linearGradient><rect width='9' height='9' fill='url(#theme-akzent)'/>", "Farbe theme-akzent: 1; ")
s$ = "" : For i = 0 To 64 : s$ + "<stop offset='" + StrD(i / 64, 4) + "' stop-color='" + a$ + "'/>" : Next
Same("currentColor mit einer festen durchsichtigen Farbe", "<g color='rgba(255,0,0,.4)'><rect width='40' height='40' fill='currentColor'/></g>", "<rect width='40' height='40' fill='red' fill-opacity='.4'/>")
Same("auch im Verlauf", "<linearGradient id='g'><stop color='rgba(255,0,0,.4)' stop-color='currentColor'/><stop offset='1' stop-color='#00f'/></linearGradient>" + t$, "<linearGradient id='g'><stop stop-color='red' stop-opacity='.4'/><stop offset='1' stop-color='#00f'/></linearGradient>" + t$)
Notes("Verlauf mit 64 Stellen", "<linearGradient id='g'>" + Mid(s$, FindString(s$, ">") + 1) + "</linearGradient>" + t$, "")
Notes("Verlauf mit 65 Stellen", "<linearGradient id='g'>" + s$ + "</linearGradient>" + t$, "Verlauf mit mehr als 64 Stellen: 1; ") : CheckQuad(At(20, 20), $FF000000 | Val("$" + Mid(c$, 2)), "er wird trotzdem gezeichnet")
AUI::ThemeSet(AUI::#Theme_Light)

; --- Gestrichelte Linien ---

Procedure.s D(attributes$, path$ = "M5 20H35") ; eine Linie, die 30 lang ist
  ProcedureReturn "<path d='" + path$ + "' fill='none' stroke='red' stroke-width='5' " + attributes$ + "/>"
EndProcedure
a$ = D("", "M5 20h6m4 0h6m4 0h6") : b$ = D("", "M5 20h3m4 0h6m4 0h6m4 0h3")
Same("Strich und Lücke", D("stroke-dasharray='6 4'"), a$) : Same("mit Komma", D("stroke-dasharray='6,4'"), a$) : Same("mit Komma und Leerraum", D("stroke-dasharray='  6 , 4 '"), a$) : Same("im style", D("style='stroke-dasharray:6 4'"), a$)
Same("in <style>", "<style>path{stroke-dasharray:6 4}</style>" + D(""), a$) : Same("vererbt", "<g stroke-dasharray='6 4'>" + D("") + "</g>", a$) : Same("ungerade Zahl", D("stroke-dasharray='5 3 2'"), D("", "M5 20h5m3 0h2m5 0h3m2 0h5m3 0h2")) : Same("eine Zahl", D("stroke-dasharray='6'"), D("stroke-dasharray='6 6'"))
Same("Versatz", D("stroke-dasharray='6 4' stroke-dashoffset='3'"), b$) : Same("Versatz über das Muster hinaus", D("stroke-dasharray='6 4' stroke-dashoffset='23'"), b$) : Same("Versatz bei ungerader Zahl", D("stroke-dasharray='6' stroke-dashoffset='9'"), D("", "M8 20h6m6 0h6m6 0h3"))
Same("negativer Versatz", D("stroke-dasharray='6 4' stroke-dashoffset='-3'"), D("", "M8 20h6m4 0h6m4 0h6")) : Same("negativer Versatz über das Muster hinaus", D("stroke-dasharray='6 4' stroke-dashoffset='-13'"), D("", "M8 20h6m4 0h6m4 0h6")) : Same("Versatz vererbt", "<g stroke-dashoffset='3'>" + D("stroke-dasharray='6 4'") + "</g>", b$)
Same("Einheiten", D("stroke-dasharray='2mm 3pt'"), D("stroke-dasharray='7.55906 4'")) : Same("Prozent von der Diagonale", D("stroke-dasharray='15% 10%' stroke-dashoffset='7.5%'"), b$)
Same("Länge des Pfads", D("stroke-dasharray='.6 .4' pathLength='3'"), a$) : Same("Länge des Pfads und Versatz", D("stroke-dasharray='.6 .4' stroke-dashoffset='.3' pathLength='3'"), b$) : Same("Länge des Pfads gilt auch, wenn er gedreht ist", D("stroke-dasharray='.6 .4' pathLength='3' transform='rotate(90 20 20)'"), D("transform='rotate(90 20 20)'", "M5 20h6m4 0h6m4 0h6"))
For i = 1 To 5 : Same("ohne brauchbare Länge des Pfads " + Str(i), D("stroke-dasharray='6 4' pathLength='" + StringField("0,-3,x,1e300,1e-60", i, ",") + "'"), a$) : Next
For i = 1 To 5 : Same("nicht gestrichelt " + Str(i), D("stroke-dasharray='" + StringField("none,0,0 0,,100", i, ",") + "'"), D("")) : Next
Same("none hebt es wieder auf", "<g stroke-dasharray='6 4'>" + D("stroke-dasharray='none'") + "</g>", D("")) : Same("vergrößert", D("style='stroke-dasharray:3 2;stroke-width:2.5' transform='scale(2)'", "M2.5 10H17.5"), a$) : Same("quer gestreckt", D("stroke-dasharray='3 4' transform='scale(2 1)'", "M2.5 20h15"), D("", "M5 20h6m8 0h6m8 0h2"))
Same("Rechteck", "<rect x='5' y='5' width='20' height='10' fill='none' stroke='red' stroke-width='2' stroke-dasharray='10 5'/>", "<path d='M5 5h10M20 5h5v5M25 15h-10M10 15h-5v-5' fill='none' stroke='red' stroke-width='2'/>")
Same("Rechteck, Strich über den Anfang", "<rect x='5' y='5' width='20' height='10' fill='none' stroke='red' stroke-width='2' stroke-dasharray='10 5' stroke-dashoffset='5'/>", "<path d='M5 10v-5h5M15 5h10M25 10v5h-5M15 15h-10' fill='none' stroke='red' stroke-width='2'/>")
Same("Kreis", "<circle cx='20' cy='20' r='12' fill='none' stroke='red' stroke-width='4' stroke-dasharray='1' pathLength='4'/>", "<path d='M34 20A14 14 0 0 1 20 34V30A10 10 0 0 0 30 20zM6 20A14 14 0 0 1 20 6V10A10 10 0 0 0 10 20z' fill='red'/>", 20)
Same("runde Punkte", D("stroke-dasharray='0 10' stroke-linecap='round'"), "<g fill='red'><circle cx='5' cy='20' r='2.5'/><circle cx='15' cy='20' r='2.5'/><circle cx='25' cy='20' r='2.5'/></g>", 6)
Same("Fläche bleibt ganz", "<rect x='5' y='5' width='20' height='20' fill='blue' stroke='red' stroke-width='4' stroke-dasharray='20 20'/>", "<rect x='5' y='5' width='20' height='20' fill='blue'/><path d='M5 5h20M25 25h-20' stroke='red' stroke-width='4'/>")
Same("mit Verlauf und Deckkraft", "<linearGradient id='g' gradientUnits='userSpaceOnUse' x2='40'><stop stop-color='red'/><stop offset='1' stop-color='#00f'/></linearGradient><path d='M5 20H35' stroke-width='5' opacity='.5' stroke='url(#g)' stroke-dasharray='6 4'/>", "<linearGradient id='g' gradientUnits='userSpaceOnUse' x2='40'><stop stop-color='red'/><stop offset='1' stop-color='#00f'/></linearGradient><path d='M5 20h6m4 0h6m4 0h6' stroke-width='5' opacity='.5' stroke='url(#g)'/>")
CheckQuad(AUI::TestCounter(0), before + Bool(before = 0), "gestrichelte Linien ohne Leck") : i = AUI::TestCounter(0)
b$ = "<text x='2' y='30' font-size='30' fill='none' stroke='red' stroke-width='2' "
Same("Länge des Pfads gilt nicht für Text", b$ + "stroke-dasharray='3 2' pathLength='1'>A</text>", b$ + "stroke-dasharray='3 2'>A</text>")
Render(Q(b$ + "stroke-dasharray='3 2'>A</text>"), *A) : Render(Q(b$ + ">A</text>"), *B) : Check(Bool(Distance(*A, *B, #P * #P) > 200), "Text mit gestrichelter Kontur") : Check(Bool(AUI::TestCounter(0) <= i + 1), "bis auf die Schrift kein Leck") : before = AUI::TestCounter(0) ; die Schrift bleibt bis Shutdown
s$ = "1" : For i = 2 To 128 : s$ + " 1" : Next
Same("128 Längen", D("stroke-dasharray='" + s$ + "'"), D("stroke-dasharray='1'"))
For i = 1 To 5
  t$ = StringField("6 -4|6 foo|-1|" + s$ + " 1|foo", i, "|") : Notes("unbrauchbares Muster " + Str(i), D("stroke-dasharray='" + t$ + "'"), "stroke-dasharray: 1; ") : CopyMemory(*A, *B, #P * #P * 4) : Render(Q(D("")), *A) : CheckQuad(Distance(*A, *B, #P * #P), 0, "die Linie bleibt durchgezogen")
Next
Notes("ohne Kontur stört ein unbrauchbares Muster nicht", "<rect width='9' height='9' stroke-dasharray='-1'/>", "")
Notes("sehr viele Striche", D("stroke-dasharray='.000001'"), "") : CheckQuad(At(20, 20), $FFFF0000, "sie sind durchgezogen")

; --- Verweise, wie Figma sie schreibt ---

a$ = "<rect width='20' height='20' fill='red'/>"
Same("Leerzeichen im Verweis", "<defs><g id='Repeat group 10_inner'>" + a$ + "</g></defs><use xlink:href='#Repeat%20group%2010_inner'/>", a$) : Same("Umlaute und kleine Ziffern", "<defs><g id='Größe'>" + a$ + "</g></defs><use href='#Gr%c3%B6%C3%9fe'/>", a$)
Same("Leerzeichen ohne Umschreibung", "<defs><g id='a b'>" + a$ + "</g></defs><use href='#a b'/>", a$) : Same("Prozentzeichen in der id geht vor", "<defs><g id='a%20b'>" + a$ + "</g><g id='a b'/></defs><use href='#a%20b'/>", a$)
Same("im Verlauf", "<linearGradient id='x y'><stop stop-color='red'/></linearGradient><linearGradient id='a b' href='#x%20y'/><rect width='20' height='20' fill='url(#a%20b)'/>", a$) : Same("im Ausschnitt", "<clipPath id='a b'><rect width='20' height='20'/></clipPath><rect width='40' height='40' fill='red' clip-path='url(#a%20b)'/>", a$)
For i = 1 To 6 : Notes("Verweis ins Leere " + Str(i), "<g id='a'/><g id='a b'/><use href='#" + StringField("%|%2|b%|a%2|a%zz|a%00", i, "|") + "'/>", StringField("use ohne Ziel: 1; |use ohne Ziel: 1; |use ohne Ziel: 1; |use ohne Ziel: 1; |use ohne Ziel: 1; |", i, "|")) : Next

; --- Hinweise ---

Notes("Hinweis auf Unbekanntes", "<foreignObject/><foreignObject/>", "foreignObject: 2; ")
Notes("Hinweis auf Filter", "<rect width='5' height='5' filter='url(#a)'/>", "filter: 1; ")
Notes("Hinweis auf einen unbekannten Ausschnitt", "<clipPath id='c'><circle r='5'/></clipPath><rect width='5' height='5' clip-path='url(#c)'/>", "clip-path: 1; ")
Notes("Hinweis auf fehlerhafte Pfade", "<path d='M0 0h9v9zX'/>", "Pfad mit Fehler: 1; ")
Check(Bool(At(5, 3) = $FF000000), "der Teil vor dem Fehler ist zu sehen")
Notes("Hinweis auf Farben", "<rect fill='hsl(1,2%,3%)'/>", "Farbe hsl(1,2%,3%): 1; ")
Notes("Hinweis auf CSS", "<style>@import 'a.css'; g > a{fill:red}</style>", "CSS @import: 1; CSS g > a: 1; ")
Notes("fremde Elemente stören nicht", "<metadata/><x:y xmlns:x='urn:x'/><title>t</title>", "")

; --- Dateien aus Inkscape ---

UsePNGImageDecoder()
Define file, w, h, x, y, color
For file = 1 To 5
  name$ = StringField("logo-inkscape,logo-plain,logo-paths,form-inkscape,form-plain", file, ",")
  picture = AUISvg::Load(#PB_Compiler_FilePath + "svg\" + name$ + ".svg")
  If picture = 0 : Check(#False, "Inkscape-Datei " + name$, ": Fehler " + Str(AUI::LastError())) : Continue : EndIf
  LoadImage(0, #PB_Compiler_FilePath + "svg\" + StringField(name$, 1, "-") + ".png")
  w = ImageWidth(0) : h = ImageHeight(0)
  AUI::TestPicture(picture, *A, w, h, $FF000000)
  StartDrawing(ImageOutput(0))
  For y = 0 To h - 1
    For x = 0 To w - 1
      color = Point(x, y) : PokeL(*B + (y * w + x) * 4, RGBA(Blue(color), Green(color), Red(color), 0))
      color = PeekL(*A + (y * w + x) * 4) : i = 255 - (color >> 24 & 255) ; auf den Grund der Vorlage legen
      PokeL(*A + (y * w + x) * 4, (color & $FFFFFF) + ((i * $F0 + 127) / 255) * $010101)
    Next
  Next
  StopDrawing() : FreeImage(0)
  worst = Distance(*A, *B, w * h, @mean)
  Check(Bool(mean < 300 And AUISvg::Report() = ""), "Inkscape-Datei " + name$, ": Mittel " + Str(mean) + "/1000, größte Abweichung " + Str(worst) + " " + AUISvg::Report())
  AUI::ObjectFree(picture)
Next

; --- Zufällig beschädigte Dateien ---

s$ = Q("<style>.a{fill:red}</style><defs><linearGradient id='g'><stop offset='0' stop-color='red'/><stop offset='1'/></linearGradient><linearGradient id='theme-text'><stop offset='.3' stop-color='var(--theme-accent, red)'/><stop offset='1' stop-color='currentColor'/></linearGradient><clipPath id='c'><rect width='9' height='9'/></clipPath></defs><path d='M0 0h9v9z' fill='url(#theme-text)' stroke='var(--theme-border, var(--a, #123))'/><g opacity='.5' transform='rotate(30 5 5)' clip-path='url(#c)'><path class='a' d='M5,5a9 9 0 1 0 9 9zq1 2 3 4t5 6s1 2 3 4' stroke='url(#g)' stroke-width='3mm'/><use href='#g'/><polygon points='1 2 3 4 5 6'/></g>")
RandomSeed(20261224) : k = 0
For n = 1 To 4000
  t$ = s$
  For i = 0 To Random(3)
    j = 130 + Random(Len(s$) - 140)
    Select Random(3)
      Case 0 : t$ = Left(t$, j - 1) + Mid(t$, j + 1 + Random(8))
      Case 1 : t$ = InsertString(t$, Mid("0123456789.-eE, #()%;:zZaAmMcC", 1 + Random(29), 1), j)
      Case 2 : t$ = InsertString(t$, StringField("99999999999999999999,1e999,-1e-999,NaN,0,url(#g),url(#c),#c,inherit,%", 1 + Random(9), ","), j)
      Case 3 : t$ = InsertString(t$, Mid(s$, 130 + Random(Len(s$) - 200), Random(40)), j)
    EndSelect
  Next
  k + Render(t$, *A)
Next
Check(Bool(k > 300), "4000 beschädigte Dateien ohne Absturz, davon lesbar: " + Str(k))
CheckQuad(AUI::TestCounter(0), before + Bool(before = 0), "danach kein Leck")

; --- Controls ---

view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : AUI::TestSetDpi(view, 96) : window = AUI::ViewWindow(view)
i = GetSysColor_(#COLOR_BTNFACE) : Ground = RGB(Blue(i), Green(i), Red(i))
picture = AUISvg::Parse("<svg width='20' height='10'><rect width='10' height='10' fill='red'/><rect x='10' width='10' height='10' fill='currentColor'/></svg>")
before = AUI::TestCounter(0)
CheckQuad(AUI::ImageCreate(view, 0, 0, 10, 10, 4711), 0, "ImageCreate mit falschem Bild") : CheckError(AUI::#ErrorCode_InvalidHandle, "ImageCreate mit falschem Bild")
CheckQuad(AUI::ImageCreate(view, 0, 0, 10, 10, view), 0, "ImageCreate mit einer View als Bild") : CheckError(AUI::#ErrorCode_WrongType, "ImageCreate mit einer View als Bild")
CheckQuad(AUI::ImageCreate(4711, 0, 0, 10, 10, picture), 0, "ImageCreate ohne View") : CheckError(AUI::#ErrorCode_InvalidHandle, "ImageCreate ohne View")
CheckQuad(AUI::TestCounter(0), before, "gescheitertes ImageCreate hinterlässt nichts")
CheckQuad(AUI::PictureWidth(view), 0, "PictureWidth einer View") : CheckError(AUI::#ErrorCode_WrongType, "PictureWidth einer View")
image = AUI::ImageCreate(view, 10, 10, 60, 60, picture)
ShotAway()
CheckPixel(12, 40, $FF0000, "Bild im Control") : CheckPixel(60, 40, #Ink, "currentColor ist die Textfarbe")
CheckPixel(12, 20, #Ground, "über dem Bild") : CheckPixel(39, 54, $FF0000, "unterste Zeile des Bildes") : CheckPixel(39, 55, #Ground, "unter dem Bild")
CheckQuad(AUI::ObjectFree(picture), 1, "Bild freigeben")
AUI::ControlResize(image, 10, 10, 40, 40) : ShotAway()
CheckPixel(12, 30, $FF0000, "freigegebenes Bild bleibt, neue Größe") : CheckPixel(55, 40, #Ground, "alte Fläche ist leer")
AUI::ThemeSet(AUI::#Theme_Dark) : ShotAway() : CheckPixel(45, 30, $F3F3F3, "currentColor im dunklen Design") : AUI::ThemeSet(AUI::#Theme_Light)
AUI::ControlEnable(image, #False) : ShotAway()
Check(Bool(Pixel(12, 30) <> $FF0000 And Pixel(12, 30) >> 16 > 200 And Pixel(12, 30) & 255 > 100), "gesperrtes Bild ist blass", ": $" + Hex(Pixel(12, 30)))
AUI::ControlEnable(image, #True)
CheckQuad(AUI::ControlSetPicture(image, 4711), 0, "falsches Bild") : CheckError(AUI::#ErrorCode_InvalidHandle, "falsches Bild")
ShotAway() : CheckPixel(12, 30, $FF0000, "danach steht noch das alte")
other = AUISvg::Parse("<svg width='20' height='20'><rect width='20' height='20' fill='lime'/></svg>")
AUI::ControlSetPicture(image, other) : AUI::ObjectFree(other) : ShotAway() : CheckPixel(12, 30, $00FF00, "anderes Bild in gleicher Größe")
CheckQuad(AUI::ControlSetPicture(image, 0), 1, "Bild entfernen") : ShotAway() : CheckPixel(12, 30, #Ground, "kein Bild mehr")
CheckQuad(AUI::ControlSetPicture(4711, 0), 0, "ControlSetPicture ohne Control") : CheckError(AUI::#ErrorCode_InvalidHandle, "ControlSetPicture ohne Control")
other = AUI::LabelCreate(view, 0, 0, 1, 1, "", 0)
CheckQuad(AUI::ControlSetPicture(other, 0), 0, "Label nimmt kein Bild") : CheckError(AUI::#ErrorCode_WrongType, "Label nimmt kein Bild")
CheckQuad(AUI::ControlSetText(image, "x"), 0, "Bild hat keinen Text") : CheckError(AUI::#ErrorCode_WrongType, "Bild hat keinen Text")
Click(20, 20) : CheckEvents(0, 0, 0, "Bild meldet keinen Klick")

; Button: Bild und Text stehen zusammen mittig
picture = AUISvg::Parse("<svg width='16' height='16'><rect width='16' height='16' fill='red'/></svg>")
button = AUI::ButtonCreate(view, 100, 100, 200, 40, "Speichern")
CheckQuad(AUI::ControlSetPicture(button, picture), 1, "Icon in einem Button")
ShotAway() : Ink(104, 104, 296, 136, #Fill, @box)
Check(Bool(Abs((box\left - 100) - (300 - box\right)) <= 2), "Icon und Text zusammen mittig", Edges(@box))
x = box\left
Check(Bool(Pixel(x, 112) = $FF0000 And Pixel(x + 15, 127) = $FF0000 And Pixel(x, 111) = #Fill And Pixel(x, 128) = #Fill And Pixel(x + 16, 120) = #Fill And Pixel(x + 22, 120) = #Fill), "Icon ist 16 x 16 groß und hat Abstand")
Click(120, 120) : CheckEvents(1, AUI::#Event_Click, button, "Button mit Icon meldet Klicks")
AUI::ControlSetText(button, "") : ShotAway() : Ink(104, 102, 296, 138, #Fill, @box)
Check(Bool(box\left = 188 And box\right = 212 And box\top = 108 And box\bottom = 132), "Icon ohne Text füllt den Button", Edges(@box))
AUI::ControlSetText(button, "Eine viel zu lange Beschriftung für diesen Button") : ShotAway() : Ink(104, 104, 296, 136, #Fill, @box)
Check(Bool(box\left >= 107 And box\left <= 110 And box\right <= 293 And Pixel(box\left, 120) = $FF0000), "langer Text wird neben dem Icon gekürzt", Edges(@box))
AUI::TestSetDpi(view, 192) : AUI::ControlSetText(button, "x") : AUI::ControlResize(button, 0, 0, 200, 40) : ShotAway() : Ink(8, 8, 392, 72, #Fill, @box)
Check(Bool(Pixel(box\left + 31, 40) = $FF0000 And Pixel(box\left + 33, 40) = #Fill And Pixel(box\left, 24) = $FF0000 And Pixel(box\left, 23) = #Fill), "Icon bei 200 % doppelt so groß", Edges(@box))
AUI::TestSetDpi(view, 96)
AUI::ControlSetPicture(button, 0) : ShotAway() : Ink(4, 4, 196, 36, #Fill, @second)
Check(Bool(second\right - second\left < 12), "ohne Icon steht nur noch der Text da", Edges(@second))
AUI::ControlSetPicture(button, picture) : AUI::ControlSetPicture(button, picture)
AUI::ControlResize(button, 0, 0, 5, 3) : ShotAway() : AUI::ControlResize(button, 0, 0, 0, 0) : ShotAway()
Check(#True, "winziger Button mit Icon")

Procedure Reds() ; rote Pixel dort, wo der Button liegt
  Protected x, y, count
  For y = 0 To 39 : For x = 0 To 199 : count + Bool(Pixel(x, y) = $FF0000) : Next : Next
  ProcedureReturn count
EndProcedure

; Kein Speicher: Fehler, aber alles bleibt benutzbar
s$ = Q("<g opacity='.5'><rect width='9' height='9' stroke='red'/></g>") : ok = #True : before = AUI::TestCounter(0)
For n = 1 To 12
  AUI::TestFailAlloc(n) : other = AUISvg::Parse(s$) : i = AUI::LastError() : AUI::TestFailAlloc(0)
  If other : AUI::ObjectFree(other) : ElseIf i <> AUI::#ErrorCode_OutOfMemory : ok = #False : EndIf
  AUI::TestFailAlloc(n) : other = AUI::ImageCreate(view, 0, 0, 20, 20, picture) : AUI::TestFailAlloc(0)
  If other : AUI::ObjectFree(other) : EndIf
  If AUI::TestCounter(0) <> before : ok = #False : EndIf
Next
Check(ok, "Speichermangel beim Lesen und Anlegen")
AUI::ControlResize(button, 0, 0, 200, 40) : ShotAway() : i = Reds() : Check(i, "Bild zum Vergleichen") : ok = #True : n = 0
Repeat ; geht der Speicher mitten im Rechnen aus, darf das halbfertige Bild nicht stehen bleiben
  n + 1 : AUI::ControlResize(button, 0, 0, 199, 39) : AUI::ControlSetPicture(button, 0) : ShotAway() : AUI::ControlResize(button, 0, 0, 200, 40) : AUI::ControlSetPicture(button, picture)
  AUI::TestFailAlloc(n) : UpdateWindow_(window) : other = AUI::TestFailAlloc(0) : InvalidateRect_(window, 0, 0) : ShotAway() : If Reds() <> i : ok = #False : EndIf
Until other Or n > 50
Check(Bool(ok And n > 2), "Speichermangel beim Zeichnen: beim nächsten Mal ist das Bild ganz da", ": " + Str(n))

AUI::ObjectFree(view) : CloseWindow(0)
CheckQuad(AUI::Shutdown(), 0, "Shutdown ohne Leck")
CheckAllFunctions("ControlGetX,ControlGetY,ControlGetWidth,ControlGetHeight,ControlGetVisible,ViewEnableZoom,PictureLoad,PictureFromImage,Font,ControlSetFont,ViewSetZoom,ViewGetZoom,ViewGetFocus,Animation,Drop,Drag,ViewSetAccessKeys,ControlSetAccessible,Custom,Paint,Path,Outline,Tabs,Group,NumberField,Knob,ControlSetAccessible,List,Combo,Menu,ControlSetTooltip,ControlReveal,ScrollArea,Option,Board,Test,Row,Column,Layout,Theme,TextField,Version,Event,ViewResize,Label,Checkbox,Switch,Slider,Progress,ControlTextPointer,ControlSetValue,ControlGetValue,ControlSetRange,ControlShow,ControlFocus,Table,ControlSetScrollX,ControlGetScrollX,Editor")
TestEnd()
