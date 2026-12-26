; ScrollBench.pb - misst Anlegen, Scrollen und Freigeben mit vielen Controls. Kein Test, nur Messwerte.
; Vorher tools\Build.ps1 ausführen, gemessen wird das ausgelieferte Objekt.
; Das Fenster ist durchsichtig, belegt aber seine volle Größe.
EnableExplicit
XIncludeFile "../build/AsmUI/AsmUI.pbi"

#W = 800 : #H = 900 : #Rounds = 41

Global frequency.q, start.q, view, area, control, Dim times.d(#Rounds - 1)

Procedure.d Elapsed()
  Protected stop.q : QueryPerformanceCounter_(@stop)
  ProcedureReturn (stop - start) * 1000.0 / frequency
EndProcedure

Procedure Report(name$)
  SortArray(times(), #PB_Sort_Ascending)
  PrintN(LSet(name$, 44) + StrD(times(#Rounds / 2), 3) + " ms   (schnellstes " + StrD(times(0), 3) + ")")
EndProcedure

Procedure Paint()
  UpdateWindow_(AUI::ViewWindow(view)) : GdiFlush_()
EndProcedure

Define i, k, count
OpenConsole()
QueryPerformanceFrequency_(@frequency)
OpenWindow(0, 0, 0, #W, #H, "AsmUI-Messung", #PB_Window_BorderLess | #PB_Window_Invisible | #PB_Window_NoActivate)
SetWindowLongPtr_(WindowID(0), #GWL_EXSTYLE, GetWindowLongPtr_(WindowID(0), #GWL_EXSTYLE) | #WS_EX_LAYERED | #WS_EX_TRANSPARENT | #WS_EX_TOOLWINDOW)
SetLayeredWindowAttributes_(WindowID(0), 0, 0, #LWA_ALPHA)
ShowWindow_(WindowID(0), #SW_SHOWNOACTIVATE)
If AUI::Init() = 0 : End 1 : EndIf
view = AUI::ViewCreate(WindowID(0), 0, 0, #W, #H)
For count = 100 To 10000 Step 0
  area = AUI::ScrollAreaCreate(view, 0, 0, #W, #H)
  QueryPerformanceCounter_(@start)
  For i = 0 To count - 1
    Select i % 3
      Case 0 : control = AUI::ButtonCreate(area, 10, i * 30, 300, 28, "Button " + Str(i))
      Case 1 : control = AUI::LabelCreate(area, 10, i * 30, 300, 28, "Beschriftung", 0)
      Case 2 : control = AUI::TextFieldCreate(area, 10, i * 30, 300, 28, "Eingabe")
    EndSelect
  Next
  AUI::ControlGetValue(area)
  PrintN(Str(count) + " Controls anlegen: " + StrD(Elapsed(), 3) + " ms") : Paint()
  For i = 0 To #Rounds - 1
    QueryPerformanceCounter_(@start) : AUI::ControlSetValue(area, i * 40 + 1) : times(i) = Elapsed()
  Next
  Report("  scrollen, nur verschieben")
  For i = 0 To #Rounds - 1
    QueryPerformanceCounter_(@start) : AUI::ControlSetValue(area, i * 40) : Paint() : times(i) = Elapsed()
  Next
  Report("  scrollen mit Zeichnen, neue Texte")
  For i = 0 To #Rounds - 1
    QueryPerformanceCounter_(@start) : AUI::ControlSetValue(area, (i & 1) * 40) : Paint() : times(i) = Elapsed()
  Next
  Report("  scrollen mit Zeichnen, bekannte Texte")
  QueryPerformanceCounter_(@start) : AUI::ObjectFree(area)
  PrintN("  freigeben: " + StrD(Elapsed(), 3) + " ms")
  If count = 10000 : Break : EndIf
  count * 10
Next
PrintN("Lecks: " + Str(AUI::Shutdown()))
