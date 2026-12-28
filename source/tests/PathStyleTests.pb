; PathStyleTests.pb - prüft Farbverläufe und gestrichelte Linien in eigenen Controls
;
; Links zeichnet eine Prozedur mit den Path-Funktionen, rechts zeigt ein Bild dasselbe aus SVG. Beide müssen gleich
; aussehen. Ob SVG stimmt, prüfen SvgTests.pb und PathTests.pb; Farben und Längen rechnet dieses Programm auch selbst nach.

#GUARD = 1
XIncludeFile "Test.pbi"
XIncludeFile "../build/test/window1/AsmUI_Svg.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Control.pbi"

#A = 100 : #B = 60 ; Größe eines Motivs
#Rot = $C81E1E     ; wie Pixel() es liefert

Global Scene, Result, Calls, Failed, FailStep, FailDone, Armed, Dim Odd.f(15)

Procedure CheckText(is$, expected$, name$)
  Check(Bool(is$ = expected$), name$, ": " + is$ + " statt " + expected$)
EndProcedure

Procedure Zigzag() : AUI::PathMove(10, 50) : AUI::PathLine(35, 10) : AUI::PathLine(60, 50) : AUI::PathCurve(70, 10, 85, 10, 90, 45) : EndProcedure
Procedure Whole() : AUI::PathMove(0, 0) : AUI::PathLine(#A, 0) : AUI::PathLine(#A, #B) : AUI::PathLine(0, #B) : AUI::PathClose() : EndProcedure

; Die Motive von 1 bis 14 stehen auch im DataSection am Ende
Procedure Draw(scene)
  Protected red = RGB(200, 30, 30), blue = RGB(0, 80, 220), i, bad.f = NaN(), endless.f = Infinity()
  Select scene
    Case 1 : Whole() : AUI::PathGradient(0, 0, #A, 0, blue) : AUI::PathFill(red)
    Case 2 : Whole() : AUI::PathGradient(20, 10, 70, 50, blue) : AUI::PathFill(red)
    Case 3 : Whole() : AUI::PathGradientRadial(40, 25, 35, blue) : AUI::PathFill(red)
    Case 4 : Whole() : AUI::PathGradient(10, 0, 90, 0, blue) : AUI::PathGradientColor(0.7, RGB(0, 200, 0)) : AUI::PathGradientColor(0.25, RGB(255, 255, 0)) : AUI::PathFill(red)
    Case 5 : Whole() : AUI::PathGradientColor(0.5, blue) : AUI::PathGradientColor(0.5, RGB(255, 255, 0)) : AUI::PathGradient(0, 10, 0, 50, blue) : AUI::PathFill(red)
    Case 6 : Zigzag() : AUI::PathGradient(10, 0, 90, 0, blue) : AUI::PathStroke(red, 8)
    Case 7 : Zigzag() : AUI::PathDash(12, 6, 0) : AUI::PathStroke(red, 4)
    Case 8 : Zigzag() : AUI::PathDash(12, 5, 7) : AUI::PathDash(3, 5, 0) : AUI::PathStroke(red, 3)
    Case 9 : Zigzag() : AUI::PathDash(0, 9, 0) : AUI::PathStroke(red, 5)
    Case 10 : Zigzag() : AUI::PathDash(12, 6, -5) : AUI::PathStroke(red, 4)
    Case 11 : AUI::PathArc(50, 30, 25, 0, 360) : AUI::PathClose() : AUI::PathMove(5, 5) : AUI::PathLine(95, 5) : AUI::PathDash(7, 4, 2) : AUI::PathGradientRadial(50, 30, 45, blue) : AUI::PathStroke(red, 3)
    Case 12 : Whole() : AUI::PathGradient(0, 0, #A, 0, RGBA(0, 80, 220, 1)) : AUI::PathFill(RGBA(200, 30, 30, 200))
    Case 13 : Whole() : AUI::PathGradient(30, 30, 30, 30, blue) : AUI::PathFill(red) ; ohne Länge
    Case 14 : Whole() : AUI::PathGradientRadial(30, 30, 0, blue) : AUI::PathFill(red)
    ; Was danach übrig bleibt: links gilt es, rechts nicht mehr
    Case 20 : AUI::PathMove(0, 0) : AUI::PathLine(40, 0) : AUI::PathLine(40, 40) : AUI::PathLine(0, 40) : AUI::PathGradient(0, 0, 40, 0, blue) : AUI::PathFill(red) : AUI::PathMove(50, 0) : AUI::PathLine(90, 0) : AUI::PathLine(90, 40) : AUI::PathLine(50, 40) : AUI::PathFill(red)
    Case 21 : AUI::PathMove(0, 10) : AUI::PathLine(90, 10) : AUI::PathDash(5, 5, 0) : AUI::PathStroke(red, 4) : AUI::PathMove(2, 30) : AUI::PathLine(88, 30) : AUI::PathStroke(red, 4)
    Case 22 : AUI::PathMove(10, 10) : AUI::PathDash(5, 5, 0) : AUI::PathLine(50, 10) : AUI::PathLine(50, 40) : AUI::PathLine(10, 40) : AUI::PathClose() : AUI::PathFill(red) : AUI::PathStroke(RGB(0, 0, 0), 4) ; PathFill verbraucht das Muster nicht
    Case 23 : AUI::PathGradient(0, 0, 40, 0, blue) : AUI::PathFill(red) : AUI::PathDash(5, 5, 0) : AUI::PathStroke(red, 0) : AUI::PathMove(10, 10) : AUI::PathLine(80, 10) : AUI::PathStroke(red, 4) : AUI::PathGradient(0, 0, 40, 0, blue) : AUI::PathStroke(red, 0) : AUI::PathMove(10, 20) : AUI::PathLine(80, 20) : AUI::PathLine(80, 50) : AUI::PathLine(10, 50) : AUI::PathFill(red) ; leer gezeichnet ist auch gezeichnet
    Case 24 : AUI::PathMove(10, 10) : AUI::PathLine(80, 10) : AUI::PathGradient(0, 0, 90, 0, blue) : AUI::PathDash(5, 5, 0) : AUI::PaintLine(10, 30, 80, 35, red, 3) : AUI::PaintCircle(45, 48, 8, red, 0) : AUI::PathStroke(red, 4) ; andere Formen berührt es nicht
    Case 25 : AUI::PaintLine(10, 30, 80, 35, red, 3) : AUI::PaintCircle(45, 48, 8, red, 0)
    Case 26 : AUI::PathGradient(0, 0, #A, 0, blue) : AUI::PathGradientColor(0.5, RGB(255, 255, 0)) : AUI::PathFill(red) : Whole() : AUI::PathGradient(0, 0, #A, 0, blue) : AUI::PathFill(red)
    Case 27 : AUI::PathGradient(0, 0, #A, 0, blue) : AUI::PathGradientColor(0.5, RGB(255, 255, 0)) : AUI::PathStroke(red, 0) : Whole() : AUI::PathGradient(0, 0, #A, 0, blue) : AUI::PathFill(red)
    Case 28 : AUI::PathDash(10, 10, 5) : AUI::PathStroke(red, 0) : AUI::PathMove(0, 20) : AUI::PathLine(#A, 20) : AUI::PathDash(10, 10, 0) : AUI::PathStroke(red, 4)
    ; Muster, die keine sind
    Case 30 : Zigzag() : AUI::PathDash(5, 0, 0) : AUI::PathStroke(red, 4)
    Case 31 : Zigzag() : AUI::PathDash(0, 0, 0) : AUI::PathStroke(red, 4)
    Case 32 : Zigzag() : AUI::PathDash(-5, -5, 3) : AUI::PathStroke(red, 4)
    Case 33 : Zigzag() : AUI::PathDash(bad, bad, bad) : AUI::PathStroke(red, 4)
    Case 34 : Zigzag() : AUI::PathDash(endless, 5, 0) : AUI::PathStroke(red, 4)
    Case 35 : Zigzag() : AUI::PathDash(0.001, 0.001, 0) : AUI::PathStroke(red, 4)
    Case 39 : Zigzag() : AUI::PathStroke(red, 4)
    Case 40 : AUI::PathMove(0, 20) : AUI::PathLine(#A, 20) : AUI::PathDash(10, 10, 0) : AUI::PathStroke(red, 4)
    Case 41 : AUI::PathMove(0, 20) : AUI::PathLine(#A, 20) : AUI::PathDash(10, 10, 2000005) : AUI::PathStroke(red, 4)
    Case 42 : AUI::PathMove(0, 20) : AUI::PathLine(#A, 20) : AUI::PathDash(10, 10, -15) : AUI::PathStroke(red, 4)
    Case 43 : AUI::PathMove(0, 20) : AUI::PathLine(#A, 20) : For i = 1 To 300 : AUI::PathDash(10, 10, 0) : Next : AUI::PathStroke(red, 4) ; mehr als jeder Puffer am Anfang fasst
    Case 44 : Whole() : AUI::PathGradient(0, 0, #A, 0, blue) : For i = 299 To 1 Step -1 : AUI::PathGradientColor(i / 300, RGB(200 - 200 * i / 300, 30 + 50 * i / 300, 30 + 190 * i / 300)) : Next : AUI::PathFill(red)
  EndSelect
EndProcedure

Procedure.l Proc(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Protected i, a, b, c, d, e, f
  If Event <> AUI::#Custom_Paint : ProcedureReturn 0 : EndIf
  Calls + 1
  If *Info = 1 ; zufällige Zahlen, siehe unten
    For i = 1 To 25
      a = Random(15) : b = Random(15) : c = Random(15) : d = Random(15) : e = Random(15) : f = Random(15)
      Select Random(9)
        Case 0 : Result = AUI::PathMove(Odd(a), Odd(b))
        Case 1, 2 : Result = AUI::PathLine(Odd(a), Odd(b))
        Case 3 : Result = AUI::PathCurve(Odd(a), Odd(b), Odd(c), Odd(d), Odd(e), Odd(f))
        Case 4 : Result = AUI::PathGradient(Odd(a), Odd(b), Odd(c), Odd(d), Random($7FFFFFFF))
        Case 5 : Result = AUI::PathGradientRadial(Odd(a), Odd(b), Odd(c), Random($7FFFFFFF))
        Case 6 : Result = AUI::PathGradientColor(Odd(a), Random($7FFFFFFF))
        Case 7 : Result = AUI::PathDash(Odd(a), Odd(b), Odd(c))
        Case 8 : Result = AUI::PathFill(Random($7FFFFFFF))
        Case 9 : Result = AUI::PathStroke(Random($7FFFFFFF), Odd(a))
      EndSelect
      If Result = 0 : Failed + 1 : EndIf
    Next
  ElseIf *Info = 2 And Armed ; Speichermangel an einer Stelle, nur beim ersten Mal
    Armed = 0 : AUI::TestFailAlloc(FailStep) : Draw(Scene) : FailDone = AUI::TestFailAlloc(0)
  Else
    Draw(Scene)
  EndIf
EndProcedure

; Größter Abstand zweier Farben in einem Kanal
Procedure Far(one, two)
  Protected r = Red(one) - Red(two), g = Green(one) - Green(two), b = Blue(one) - Blue(two) : r = Abs(r) : g = Abs(g) : b = Abs(b)
  If g > r : r = g : EndIf : If b > r : r = b : EndIf : ProcedureReturn r
EndProcedure

Procedure Show(control, number)
  Scene = number : AUI::CustomRedraw(control) : Pump() : Capture(window, #Wide, #High)
EndProcedure

; Striche in einer Zeile: "Anfang-Ende ..." ab x, gezählt wird, was ganz in Rot ist
Procedure.s Runs(x, y, width)
  Protected i, inside, all$ : For i = 0 To width : If i < width And Pixel(x + i, y) = #Rot : If inside = 0 : all$ + " " + Str(i) + "-" : inside = 1 : EndIf : ElseIf inside : all$ + Str(i) : inside = 0 : EndIf : Next : ProcedureReturn Trim(all$)
EndProcedure

Procedure Colored(x, y, width, height)
  Protected i, j, n : For j = 0 To height - 1 : For i = 0 To width - 1 : n + Bool(Pixel(x + i, y + j) <> Ground) : Next : Next : ProcedureReturn n
EndProcedure

Define a, b, i, j, k, n, limit, x, y, worst, ok, before, dpi, w, h, one, two, svg$, detail$, name$, picture, image, sum.q
Define Dim Old.l(#Wide * #High)
AUI::Init() : OpenTestWindow(0, #W, #H) : view = AUI::ViewCreate(WindowID(0), 0, 0, #Wide, #High) : window = AUI::ViewWindow(view) : AUI::TestSetDpi(view, 96) : Shot() : Ground = Pixel(5, 5)

; --- Gleich wie SVG ---

a = AUI::CustomCreate(view, 12, 12, #A, #B, "", 0, @Proc(), 0) : b = AUI::ImageCreate(view, 120, 12, #A, #B, 0) ; auch bei 120 DPI auf ganzen Pixeln
For i = 1 To 14
  Read.s name$ : Read.s svg$ : picture = AUISvg::Parse("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 100 60' width='100' height='60'>" + svg$ + "</svg>") : If picture = 0 Or AUISvg::Report() <> "" : Check(#False, name$ + ": SVG", ": " + AUISvg::Report()) : EndIf
  AUI::ControlSetPicture(b, picture) : AUI::ObjectFree(picture)
  For j = 1 To 4
    dpi = Val(StringField("96,120,144,192", j, ",")) : AUI::TestSetDpi(view, dpi) : Show(a, i) : w = #A * dpi / 96 : h = #B * dpi / 96 : one = 12 * dpi / 96 : two = 120 * dpi / 96 : worst = 0 : n = 0
    For y = 0 To h - 1 : For x = 0 To w - 1 : k = Far(Pixel(one + x, one + y), Pixel(two + x, one + y)) : If k > worst : worst = k : EndIf : n + Bool(k) : Next : Next
    Check(Bool(worst <= 2 And Colored(one, one, w, h) > 100), name$ + " wie SVG bei " + Str(dpi) + " DPI", ": Abstand " + Str(worst) + " an " + Str(n) + " Pixeln, " + Str(Colored(one, one, w, h)) + " bunt")
  Next
Next
AUI::ObjectFree(b) : AUI::ObjectFree(a) : AUI::TestSetDpi(view, 96) : a = AUI::CustomCreate(view, 10, 10, #A, #B, "", 0, @Proc(), 0)

; --- Nachgerechnet ---

Show(a, 1) : worst = 0 : For x = 0 To #A - 1 : k = Int((x + 0.5) / #A * 255 + 0.5) : n = Int(200 - 200 * k / 255 + 0.5) << 16 | Int(30 + 50 * k / 255 + 0.5) << 8 | Int(30 + 190 * k / 255 + 0.5) : k = Far(Pixel(10 + x, 40), n) : If k > worst : worst = k : EndIf : Next : Check(Bool(worst <= 1), "waagerechter Verlauf nachgerechnet", ": " + Str(worst))
Show(a, 44) : worst = 0 : For x = 0 To #A - 1 : k = Int((x + 0.5) / #A * 255 + 0.5) : n = Int(200 - 200 * k / 255 + 0.5) << 16 | Int(30 + 50 * k / 255 + 0.5) << 8 | Int(30 + 190 * k / 255 + 0.5) : k = Far(Pixel(10 + x, 40), n) : If k > worst : worst = k : EndIf : Next : Check(Bool(worst <= 2), "300 Farben, rückwärts angegeben", ": " + Str(worst))
Show(a, 3) : Check(Bool(Far(Pixel(50, 35), #Rot) <= 6), "Mitte des runden Verlaufs", ": " + Hex(Pixel(50, 35))) : CheckQuad(Pixel(100, 60), $0050DC, "außerhalb des Radius gilt die zweite Farbe")
Show(a, 5) : CheckQuad(Bool(Far(Pixel(50, 39), $0050DC) < 12 And Far(Pixel(50, 40), $FFFF00) < 12), 1, "zwei Farben an derselben Stelle ergeben eine Kante")
Show(a, 40) : CheckText(Runs(10, 30, #A), "0-10 20-30 40-50 60-70 80-90", "Striche und Lücken") : CheckQuad(Colored(10, 10, #A, #B), 5 * 10 * 4, "gerade Enden, sonst nichts")
Show(a, 41) : CheckText(Runs(10, 30, #A), "0-5 15-25 35-45 55-65 75-85 95-100", "ein großer offset") : Show(a, 42) : CheckText(Runs(10, 30, #A), "0-5 15-25 35-45 55-65 75-85 95-100", "ein negativer offset") : Show(a, 43) : CheckText(Runs(10, 30, #A), "0-10 20-30 40-50 60-70 80-90", "300 Paare")
AUI::TestSetDpi(view, 192) : Show(a, 40) : CheckText(Runs(20, 60, #A * 2), "0-20 40-60 80-100 120-140 160-180", "bei 192 DPI doppelt so lang") : AUI::TestSetDpi(view, 96)

; --- Für wen es gilt ---

Show(a, 20) : Check(Bool(Far(Pixel(48, 20), $0050DC) < 12), "der Verlauf gilt für das nächste PathFill") : CheckQuad(Bool(Pixel(62, 20) = #Rot And Pixel(98, 20) = #Rot), 1, "danach nicht mehr")
Show(a, 21) : CheckText(Runs(10, 20, 90), "0-5 10-15 20-25 30-35 40-45 50-55 60-65 70-75 80-85", "das Muster gilt für das nächste PathStroke") : CheckText(Runs(12, 40, 86), "0-86", "danach nicht mehr")
Show(a, 22) : n = 0 : For x = 20 To 59 : n + Bool(Pixel(x, 20) = 0) : Next : Check(Bool(n >= 15 And n <= 25), "PathFill lässt das Muster für PathStroke übrig", ": " + Str(n))
Show(a, 23) : CheckText(Runs(20, 20, 70), "0-70", "auch ein leeres PathStroke verbraucht das Muster") : CheckQuad(Bool(Pixel(21, 45) = #Rot And Pixel(85, 45) = #Rot), 1, "und den Verlauf")
Show(a, 24) : CopyMemory(*Image, @Old(0), #Wide * #High * 4) : Check(Bool(Runs(20, 20, 70) = "" And Colored(20, 18, 70, 4) > 100), "Verlauf und Muster zusammen") : Show(a, 25) : n = 0 : For y = 35 To 69 : For x = 10 To 109 : n + Bool(Pixel(x, y) <> PeekL(@Old(0) + (y * #Wide + x) * 4) & $FFFFFF) : Next : Next : CheckQuad(n, 0, "PaintLine und PaintCircle berührt es nicht")

Show(a, 1) : CopyMemory(*Image, @Old(0), #Wide * #High * 4) : For i = 26 To 27 : Show(a, i) : n = 0 : For y = 10 To 69 : For x = 10 To 109 : n + Bool(Pixel(x, y) <> PeekL(@Old(0) + (y * #Wide + x) * 4) & $FFFFFF) : Next : Next : CheckQuad(n, 0, "der nächste Verlauf beginnt ohne die Farben des vorigen, " + Str(i)) : Next
Show(a, 28) : CheckText(Runs(10, 30, #A), "0-10 20-30 40-50 60-70 80-90", "das nächste Muster beginnt ohne den offset des vorigen")

; --- Muster, die keine sind: durchgezogen ---

Show(a, 39) : CopyMemory(*Image, @Old(0), #Wide * #High * 4)
For i = 30 To 35
  limit = 0 : If i = 34 : limit = 12 : EndIf ; für Striche werden Kurven feiner zerlegt, das ändert Randpixel ein wenig
  Show(a, i) : n = 0 : For y = 10 To 69 : For x = 10 To 109 : n + Bool(Far(Pixel(x, y), PeekL(@Old(0) + (y * #Wide + x) * 4)) > limit) : Next : Next
  k = 0 : If i = 34 : k = 40 : EndIf ; ein Strich ohne Ende endet gerade statt rund
  Check(Bool(n <= k), StringField("keine Lücke,0 und 0,negativ,keine Zahl,unendlich,zu fein", i - 29, ","), ": " + Str(n) + " Pixel anders")
Next

; --- Nur ein Teil wird neu gezeichnet: Das Bild bleibt gleich ---

For i = 1 To 3
  Scene = Val(StringField("2,3,11", i, ",")) : AUI::CustomRedraw(a) : Pump() : Capture(window, #Wide, #High) : CopyMemory(*Image, @Old(0), #Wide * #High * 4) : n = Calls : RandomSeed(i) : worst = 0
  For j = 1 To 40 : Define part.RECT : part\left = Random(100) : part\top = Random(60) : part\right = part\left + 1 + Random(40) : part\bottom = part\top + 1 + Random(30) : InvalidateRect_(window, @part, 0) : UpdateWindow_(window) : Next : Capture(window, #Wide, #High)
  For y = 0 To 79 : For x = 0 To 119 : k = Far(Pixel(x, y), PeekL(@Old(0) + (y * #Wide + x) * 4)) : If k > worst : worst = k : EndIf : Next : Next : Check(Bool(worst <= 1), "in Teilen gezeichnet, Motiv " + Str(i), ": " + Str(worst)) : CheckQuad(Calls, n, "dafür läuft die Prozedur nicht noch einmal, Motiv " + Str(i))
Next

; --- Rückgabewerte, jede Zahl, Speichermangel ---

CheckQuad(AUI::PathGradient(0, 0, 1, 1, 0) + AUI::PathGradientRadial(0, 0, 1, 0) + AUI::PathGradientColor(0, 0) + AUI::PathDash(1, 1, 0), 0, "außerhalb von #Custom_Paint") : CheckError(AUI::#ErrorCode_NotPainting, "außerhalb von #Custom_Paint")
Restore Odds : For i = 0 To 15 : Read.f Odd(i) : Next : Odd(9) = Infinity() : Odd(10) = -Infinity() : Odd(11) = NaN()
AUI::ObjectFree(a) : a = AUI::CustomCreate(view, 10, 10, #A, #B, "", 0, @Proc(), 1) : RandomSeed(20261228) : For i = 1 To 400 : AUI::CustomRedraw(a) : UpdateWindow_(window) : Next : Shot() : CheckQuad(Failed, 0, "10.000 zufällige Aufrufe") : CheckQuad(Colored(0, 0, #Wide, 10) + Colored(0, 70, #Wide, 100) + Colored(110, 0, 200, 100), 0, "nichts ragt hinaus")
AUI::ObjectFree(a) : Pump() : before = AUI::TestCounter(0)
For i = 1 To 3
  Scene = Val(StringField("4,8,11", i, ",")) : FailStep = 0 : n = 0 : k = 0
  a = AUI::CustomCreate(view, 10, 10, #A, #B, "", 0, @Proc(), 0) : Show(a, Scene) : CopyMemory(*Image, @Old(0), #Wide * #High * 4) : AUI::ObjectFree(a) : Pump(1)
  Repeat : FailStep + 1 : Armed = 1 : a = AUI::CustomCreate(view, 10, 10, #A, #B, "", 0, @Proc(), 2) : UpdateWindow_(window) : n + 1
    InvalidateRect_(window, 0, 0) : UpdateWindow_(window) : Capture(window, #Wide, #High) : k + Bool(CompareMemory(*Image, @Old(0), #Wide * #High * 4) = 0) : AUI::ObjectFree(a) : Pump(1) : Until FailDone Or FailStep > 100
  CheckQuad(k, 0, "beim nächsten Zeichnen ist alles da, Motiv " + Str(Scene))
  Check(Bool(FailDone And n > 3), "Speichermangel, Motiv " + Str(Scene), ": " + Str(n)) : CheckQuad(AUI::TestCounter(0), before, "Speichermangel, nichts bleibt übrig, Motiv " + Str(Scene))
Next
CheckQuad(AUI::Shutdown(), 0, "keine Lecks") : TestEnd()

DataSection
  Data.s "waagerechter Verlauf", "<linearGradient id='g' gradientUnits='userSpaceOnUse' x1='0' y1='0' x2='100' y2='0'><stop offset='0' stop-color='#C81E1E'/><stop offset='1' stop-color='#0050DC'/></linearGradient><path d='M0 0H100V60H0Z' fill='url(#g)'/>"
  Data.s "schräger Verlauf", "<linearGradient id='g' gradientUnits='userSpaceOnUse' x1='20' y1='10' x2='70' y2='50'><stop offset='0' stop-color='#C81E1E'/><stop offset='1' stop-color='#0050DC'/></linearGradient><path d='M0 0H100V60H0Z' fill='url(#g)'/>"
  Data.s "runder Verlauf", "<radialGradient id='g' gradientUnits='userSpaceOnUse' cx='40' cy='25' r='35'><stop offset='0' stop-color='#C81E1E'/><stop offset='1' stop-color='#0050DC'/></radialGradient><path d='M0 0H100V60H0Z' fill='url(#g)'/>"
  Data.s "vier Farben", "<linearGradient id='g' gradientUnits='userSpaceOnUse' x1='10' y1='0' x2='90' y2='0'><stop offset='0' stop-color='#C81E1E'/><stop offset='.25' stop-color='#FFFF00'/><stop offset='.7' stop-color='#00C800'/><stop offset='1' stop-color='#0050DC'/></linearGradient><path d='M0 0H100V60H0Z' fill='url(#g)'/>"
  Data.s "Kante im Verlauf", "<linearGradient id='g' gradientUnits='userSpaceOnUse' x1='0' y1='10' x2='0' y2='50'><stop offset='0' stop-color='#C81E1E'/><stop offset='.5' stop-color='#0050DC'/><stop offset='.5' stop-color='#FFFF00'/><stop offset='1' stop-color='#0050DC'/></linearGradient><path d='M0 0H100V60H0Z' fill='url(#g)'/>"
  Data.s "Linie mit Verlauf", "<linearGradient id='g' gradientUnits='userSpaceOnUse' x1='10' y1='0' x2='90' y2='0'><stop offset='0' stop-color='#C81E1E'/><stop offset='1' stop-color='#0050DC'/></linearGradient><path d='M10 50L35 10L60 50C70 10 85 10 90 45' fill='none' stroke='url(#g)' stroke-width='8' stroke-linecap='round' stroke-linejoin='round'/>"
  Data.s "gestrichelt", "<path d='M10 50L35 10L60 50C70 10 85 10 90 45' fill='none' stroke='#C81E1E' stroke-width='4' stroke-linejoin='round' stroke-dasharray='12 6'/>"
  Data.s "Strich und Punkt", "<path d='M10 50L35 10L60 50C70 10 85 10 90 45' fill='none' stroke='#C81E1E' stroke-width='3' stroke-linejoin='round' stroke-dasharray='12 5 3 5' stroke-dashoffset='7'/>"
  Data.s "runde Punkte", "<path d='M10 50L35 10L60 50C70 10 85 10 90 45' fill='none' stroke='#C81E1E' stroke-width='5' stroke-linecap='round' stroke-linejoin='round' stroke-dasharray='0 9'/>"
  Data.s "negativer offset", "<path d='M10 50L35 10L60 50C70 10 85 10 90 45' fill='none' stroke='#C81E1E' stroke-width='4' stroke-linejoin='round' stroke-dasharray='12 6' stroke-dashoffset='-5'/>"
  Data.s "zwei Teile mit Muster und Verlauf", "<radialGradient id='g' gradientUnits='userSpaceOnUse' cx='50' cy='30' r='45'><stop offset='0' stop-color='#C81E1E'/><stop offset='1' stop-color='#0050DC'/></radialGradient><path d='M50 5A25 25 0 0 1 75 30A25 25 0 0 1 50 55A25 25 0 0 1 25 30A25 25 0 0 1 50 5ZM5 5H95' fill='none' stroke='url(#g)' stroke-width='3' stroke-linejoin='round' stroke-dasharray='7 4' stroke-dashoffset='2'/>"
  Data.s "halb durchsichtig", "<linearGradient id='g' gradientUnits='userSpaceOnUse' x1='0' y1='0' x2='100' y2='0'><stop offset='0' stop-color='#C81E1E' stop-opacity='.7843'/><stop offset='1' stop-color='#0050DC' stop-opacity='.0039'/></linearGradient><path d='M0 0H100V60H0Z' fill='url(#g)'/>"
  Data.s "Strecke ohne Länge", "<path d='M0 0H100V60H0Z' fill='#0050DC'/>"
  Data.s "Radius 0", "<path d='M0 0H100V60H0Z' fill='#0050DC'/>"
  Odds:
  Data.f 0, 1, -1, 0.5, 20, 33.3, 1e9, -1e9, 1e30, 0, 0, 0, 90, 359.9, 1e-20, 7
EndDataSection
