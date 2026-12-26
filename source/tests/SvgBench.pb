; SvgBench.pb - misst Lesen und Zeichnen von SVG-Bildern. Kein Test, nur Messwerte.
; Vorher tools\Build.ps1 ausführen, gemessen wird das ausgelieferte Objekt. Es erscheint kein Fenster.
EnableExplicit
XIncludeFile "../build/AsmUI/AsmUI_Svg.pbi"

#Rounds = 31

Global frequency.q, start.q, view, image, bitmap, memory, Dim times.d(#Rounds - 1)

Procedure.d Elapsed()
  Protected stop.q : QueryPerformanceCounter_(@stop)
  ProcedureReturn (stop - start) * 1000000.0 / frequency
EndProcedure

Procedure.d Median()
  SortArray(times(), #PB_Sort_Ascending)
  ProcedureReturn times(#Rounds / 2)
EndProcedure

; Zeit je WM_PRINTCLIENT. Mit resize wechselt die Breite, dann wird das Bild jedes Mal neu gerechnet
Procedure.d Draw(width, height, resize)
  Protected i, n, repeats = 1 + 200 / width
  For i = 0 To #Rounds - 1
    QueryPerformanceCounter_(@start)
    For n = 1 To repeats
      If resize : AUI::ControlResize(image, 0, 0, width - (n + i) & 1, height) : EndIf
      SendMessage_(AUI::ViewWindow(view), #WM_PRINTCLIENT, memory, #PRF_CLIENT)
    Next
    times(i) = Elapsed() / repeats
  Next
  ProcedureReturn Median()
EndProcedure

Procedure Bench(name$, svg$, sizes$)
  Protected i, picture, width, height, item, fresh.d, size$
  For i = 0 To #Rounds - 1
    QueryPerformanceCounter_(@start) : picture = AUISvg::Parse(svg$) : times(i) = Elapsed()
    If i < #Rounds - 1 : AUI::ObjectFree(picture) : EndIf
  Next
  PrintN(name$ + ", " + Str(Len(svg$)) + " Zeichen, lesen " + StrD(Median(), 0) + " µs")
  For item = 1 To CountString(sizes$, " ") + 1
    size$ = StringField(sizes$, item, " ")
    width = Val(StringField(size$, 1, "x")) : height = Val(StringField(size$, 2, "x"))
    AUI::ViewResize(view, 0, 0, width, height) : AUI::ControlSetPicture(image, picture)
    fresh = Draw(width, height, #True)
    AUI::ControlResize(image, 0, 0, width, height) : Draw(width, height, #False)
    PrintN("  " + LSet(Str(width) + " x " + Str(height), 14) + "neu gerechnet " + RSet(StrD(fresh, 1), 9) + " µs, aus dem Vorrat " + RSet(StrD(Median(), 1), 8) + " µs")
  Next
  AUI::ControlSetPicture(image, 0) : AUI::ObjectFree(picture)
EndProcedure

Procedure.s FileText(name$)
  Protected text$, file = ReadFile(#PB_Any, #PB_Compiler_FilePath + "svg\" + name$)
  If file : text$ = ReadString(file, #PB_UTF8 | #PB_File_IgnoreEOL) : CloseFile(file) : EndIf
  ProcedureReturn text$
EndProcedure

Define icon$ = "<svg viewBox='0 0 24 24' fill='none' stroke='currentColor' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'>" +
               "<path d='M19 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11l5 5v11a2 2 0 0 1-2 2z'/><path d='M17 21v-8H7v8M7 3v5h8'/></svg>"
Define back$ = "<svg viewBox='0 0 1600 900'><defs><linearGradient id='a' x2='1' y2='1'><stop stop-color='#204060'/><stop offset='1' stop-color='#80a0c0'/></linearGradient></defs>"
Define flat$ = "<svg viewBox='0 0 1600 900'>", waves$, i
For i = 0 To 5
  waves$ + "<path d='M0 " + Str(400 + i * 80) + "C400 " + Str(200 + i * 80) + " 800 " + Str(700 + i * 40) + " 1600 " + Str(350 + i * 90) + "V900H0z' fill='#fff' fill-opacity='.1'/>"
Next
back$ + "<rect width='1600' height='900' fill='url(#a)'/>" + waves$ + "</svg>"
flat$ + "<rect width='1600' height='900' fill='#204060'/></svg>"

OpenConsole()
QueryPerformanceFrequency_(@frequency)
OpenWindow(0, 0, 0, 100, 100, "AsmUI-Messung", #PB_Window_Invisible)
memory = CreateCompatibleDC_(0) : bitmap = CreateImage(#PB_Any, 2560, 1440, 32) : SelectObject_(memory, ImageID(bitmap))
If AUI::Init() = 0 : End 1 : EndIf
view = AUI::ViewCreate(WindowID(0), 0, 0, 100, 100) : image = AUI::ImageCreate(view, 0, 0, 100, 100, 0)
Bench("Icon aus Linien", icon$, "16x16 24x24 48x48")
Bench("Logo aus Inkscape", FileText("logo-inkscape.svg"), "64x64 256x256 1024x1024")
Bench("Eine Fläche", flat$, "2560x1440")
Bench("Verlauf mit sechs Wellen", back$, "800x450 2560x1440")
PrintN("Lecks: " + Str(AUI::Shutdown()))
DeleteDC_(memory)
