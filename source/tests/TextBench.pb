; TextBench.pb - misst das Textmodul ohne ABI-Wächter, Median aus mehreren Läufen.
; Vorher tools\Test.ps1 ausführen, das baut den Prüfkörper. Zum Messen ohne Debugger starten.
EnableExplicit
XIncludeFile "../build/test/text0/TextFixture.pbi"

#W = 1000 : #H = 700
#Runs = 31

Global canvas.Text::Canvas, *bits = AllocateMemory(#W * #H * 4), frequency.q, start.q, *font, *big
QueryPerformanceFrequency_(@frequency)

Procedure Bench(name$, repetitions, create, text$, w, h, flags)
  Protected run, i, stop.q, *layout, size.Text::TextSize
  Protected Dim times.d(#Runs - 1)
  *layout = Text::LayoutCreate(*font, text$, w, h, flags)
  Text::Draw(@canvas, *layout, 5, 5, $FF202020)
  For run = 0 To #Runs - 1
    QueryPerformanceCounter_(@start)
    For i = 1 To repetitions
      If create
        Text::LayoutFree(*layout)
        *layout = Text::LayoutCreate(*font, text$, w, h, flags)
        If create = 1 : Text::Measure(*layout, @size) : Else : Text::Draw(@canvas, *layout, 5, 5, $FF202020) : EndIf
      Else
        Text::Draw(@canvas, *layout, 5, 5, $FF202020)
      EndIf
    Next
    QueryPerformanceCounter_(@stop)
    times(run) = (stop - start) * 1000000.0 / frequency / repetitions
  Next
  Text::LayoutFree(*layout)
  SortArray(times(), #PB_Sort_Ascending)
  PrintN(LSet(name$, 52) + RSet(StrD(times(#Runs / 2), 2), 10) + " µs")
EndProcedure

OpenConsole()
Text::Init()
Text::CanvasInit(@canvas, *bits, #W * 4, #W, #H)
QueryPerformanceCounter_(@start)
*font = Text::FontCreate("Segoe UI", 15, 400, 0)
Define stop.q : QueryPerformanceCounter_(@stop)
PrintN(LSet("DirectWrite laden, erste Schrift", 52) + RSet(StrD((stop - start) * 1000000.0 / frequency, 0), 10) + " µs")
Define long$ = LSet("", 6000, "Der schnelle braune Fuchs springt über den faulen Hund. ")
Bench("Beschriftung 'Übernehmen': setzen und messen", 200, 1, "Übernehmen", 150, 40, Text::#Center | Text::#Middle)
Bench("Beschriftung: setzen und zeichnen", 100, 2, "Übernehmen", 150, 40, Text::#Center | Text::#Middle)
Bench("Beschriftung: erneut zeichnen", 1000, 0, "Übernehmen", 150, 40, Text::#Center | Text::#Middle)
Bench("6000 Zeichen umbrochen: setzen und zeichnen", 1, 2, long$, 980, 690, Text::#Wrap)
Bench("6000 Zeichen umbrochen: erneut zeichnen", 5, 0, long$, 980, 690, Text::#Wrap)
Text::FontFree(*font)
PrintN("Lecks: " + Str(Text::Shutdown()))
CompilerIf #PB_Compiler_Debugger
  Input()
CompilerEndIf
