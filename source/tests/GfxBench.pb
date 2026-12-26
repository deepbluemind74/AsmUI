; GfxBench.pb - misst den Rasterizer ohne ABI-Wächter, Median aus mehreren Läufen.
; Vorher tools\Test.ps1 ausführen, das baut den Prüfkörper. Zum Messen ohne Debugger starten.
EnableExplicit
XIncludeFile "../build/test/gfx0/GfxFixture.pbi"

#W = 2560 : #H = 1440
#Runs = 31

Global canvas.Gfx::Canvas, *bits = AllocateMemory(#W * #H * 4), frequency.q
QueryPerformanceFrequency_(@frequency)
Gfx::CanvasInit(@canvas, *bits, #W * 4, #W, #H)

Procedure Bench(name$, repetitions, type, color1, color2, x, y, w, h, radius, thickness)
  Protected run, i, start.q, stop.q, paint.Gfx::Paint
  Protected Dim times.d(#Runs - 1)
  paint\type = type : paint\color1 = color1 : paint\color2 = color2
  For run = 0 To #Runs - 1
    QueryPerformanceCounter_(@start)
    For i = 1 To repetitions
      Gfx::Shape(@canvas, x, y, w, h, radius, thickness, @paint)
    Next
    QueryPerformanceCounter_(@stop)
    times(run) = (stop - start) * 1000000.0 / frequency / repetitions
  Next
  SortArray(times(), #PB_Sort_Ascending)
  PrintN(LSet(name$, 52) + RSet(StrD(times(#Runs / 2), 2), 10) + " µs")
EndProcedure

OpenConsole()
PrintN("Ganzes Bild " + Str(#W) + " x " + Str(#H))
Bench("  deckende Fläche", 3, Gfx::#Solid, $FF204060, 0, 0, 0, #W, #H, 0, Gfx::#Fill)
Bench("  halbtransparente Fläche", 3, Gfx::#Solid, $80204060, 0, 0, 0, #W, #H, 0, Gfx::#Fill)
Bench("  senkrechter Verlauf, deckend", 3, Gfx::#Vertical, $FF204060, $FF80A0C0, 0, 0, #W, #H, 0, Gfx::#Fill)
Bench("  waagerechter Verlauf", 3, Gfx::#Horizontal, $FF204060, $8080A0C0, 0, 0, #W, #H, 0, Gfx::#Fill)
PrintN("Einzelne Formen")
Bench("  Button 160 x 40, Radius 8, Fläche", 500, Gfx::#Solid, $FF3060C0, 0, 101, 100, 160, 40, 8, Gfx::#Fill)
Bench("  Button 160 x 40, Radius 8, senkrechter Verlauf", 500, Gfx::#Vertical, $FF3060C0, $FF204080, 101, 100, 160, 40, 8, Gfx::#Fill)
Bench("  Button 160 x 40, Radius 8, Rahmen 1", 500, Gfx::#Solid, $FF3060C0, 0, 101, 100, 160, 40, 8, 1)
Bench("  Kreis 24 x 24", 500, Gfx::#Solid, $FF3060C0, 0, 101, 100, 24, 24, 12, Gfx::#Fill)
Bench("  Karte 600 x 400, Radius 16, halbtransparent", 50, Gfx::#Solid, $803060C0, 0, 101, 100, 600, 400, 16, Gfx::#Fill)
CompilerIf #PB_Compiler_Debugger
  Input()
CompilerEndIf
