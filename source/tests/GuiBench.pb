; GuiBench.pb - misst Oberflächen aus SVG: anlegen, Größe ändern, zeichnen. Kein Test, nur Messwerte.
; Vorher tools\Build.ps1 ausführen, gemessen wird das ausgelieferte Objekt. Es erscheint kein Fenster.
EnableExplicit
XIncludeFile "../build/AsmUI/AsmUI_Svg.pbi"

#Rounds = 31

Global frequency.q, start.q, Dim times.d(#Rounds - 1)

Procedure.d Elapsed()
  Protected stop.q : QueryPerformanceCounter_(@stop)
  ProcedureReturn (stop - start) * 1000.0 / frequency
EndProcedure

Procedure.s Median()
  SortArray(times(), #PB_Sort_Ascending)
  ProcedureReturn RSet(StrD(times(#Rounds / 2), 3), 8) + " ms"
EndProcedure

Define i, k, n, view, gui, window, dc, bitmap, size$, width, height, svg$

QueryPerformanceFrequency_(@frequency)
OpenConsole() : AUI::Init()
OpenWindow(0, 0, 0, 100, 100, "AsmUI", #PB_Window_Invisible)
view = AUI::ViewCreate(WindowID(0), 0, 0, 460, 340) : window = AUI::ViewWindow(view)
dc = CreateCompatibleDC_(0)

For i = 0 To #Rounds - 1
  QueryPerformanceCounter_(@start) : gui = AUISvg::GuiLoad(view, #PB_Compiler_FilePath + "..\examples\Deutsch\formular.svg") : times(i) = Elapsed()
  If gui = 0 : PrintN("Fehler " + Str(AUI::LastError())) : End 1 : EndIf
  If i < #Rounds - 1 : AUI::ObjectFree(gui) : EndIf
Next
PrintN("examples\Deutsch\formular.svg, 12 Controls") : PrintN("  anlegen                " + Median())
For k = 1 To 3
  size$ = StringField("460x340 1600x900 2560x1440", k, " ") : width = Val(StringField(size$, 1, "x")) : height = Val(StringField(size$, 2, "x"))
  bitmap = CreateBitmap_(width, height, 1, 32, 0) : bitmap = SelectObject_(dc, bitmap)
  AUI::ViewResize(view, 0, 0, width, height) : AUI::LayoutFill(gui, 0)
  For i = 0 To #Rounds - 1
    QueryPerformanceCounter_(@start) : AUI::ControlResize(gui, 0, 0, width - i & 1, height) : times(i) = Elapsed()
  Next
  Print("  " + LSet(size$, 12) + "anordnen " + Median())
  AUI::ControlResize(gui, 0, 0, width, height)
  For i = 0 To #Rounds - 1
    QueryPerformanceCounter_(@start) : SendMessage_(window, #WM_PRINTCLIENT, dc, #PRF_CLIENT) : times(i) = Elapsed()
  Next
  PrintN(", ganz zeichnen " + Median())
  DeleteObject_(SelectObject_(dc, bitmap))
Next
AUI::ObjectFree(gui) : svg$ = "<svg width='900' height='900'>"
For i = 0 To 999 : svg$ + "<rect id='button-n" + Str(i) + "-lr' x='" + Str(i % 30 * 30) + "' y='" + Str(i / 30 * 26) + "' width='28' height='24'/>" : Next
For i = 0 To #Rounds - 1
  QueryPerformanceCounter_(@start) : gui = AUISvg::GuiParse(view, svg$ + "</svg>") : times(i) = Elapsed() : AUI::ObjectFree(gui)
Next
PrintN("1000 Buttons anlegen     " + Median())
AUI::Shutdown()
