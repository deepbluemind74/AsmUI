; ListBench.pb - misst Füllen, Scrollen und Leeren einer Liste mit vielen Einträgen. Kein Test, nur Messwerte.
; Vorher tools\Build.ps1 ausführen, gemessen wird das ausgelieferte Objekt.
; Das Fenster ist durchsichtig, belegt aber seine volle Größe.
EnableExplicit
XIncludeFile "../build/AsmUI/AsmUI.pbi"

#W = 800 : #H = 900 : #Rounds = 41

Global frequency.q, start.q, view, list, Dim times.d(#Rounds - 1)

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

Define i, count
OpenConsole()
QueryPerformanceFrequency_(@frequency)
OpenWindow(0, 0, 0, #W, #H, "AsmUI-Messung", #PB_Window_BorderLess | #PB_Window_Invisible | #PB_Window_NoActivate)
SetWindowLongPtr_(WindowID(0), #GWL_EXSTYLE, GetWindowLongPtr_(WindowID(0), #GWL_EXSTYLE) | #WS_EX_LAYERED | #WS_EX_TRANSPARENT | #WS_EX_TOOLWINDOW)
SetLayeredWindowAttributes_(WindowID(0), 0, 0, #LWA_ALPHA)
ShowWindow_(WindowID(0), #SW_SHOWNOACTIVATE)
If AUI::Init() = 0 : End 1 : EndIf
view = AUI::ViewCreate(WindowID(0), 0, 0, #W, #H)
For count = 1000 To 100000 Step 0
  list = AUI::ListCreate(view, 0, 0, #W, #H) : Paint()
  QueryPerformanceCounter_(@start)
  For i = 0 To count - 1 : AUI::ListAdd(list, "Eintrag " + Str(i)) : Next
  PrintN(Str(count) + " Einträge anhängen: " + StrD(Elapsed(), 3) + " ms") : Paint()
  QueryPerformanceCounter_(@start)
  For i = 0 To 999 : AUI::ListInsert(list, 0, "Eintrag " + Str(i)) : Next
  PrintN("  1000 ganz vorn einfügen: " + StrD(Elapsed(), 3) + " ms") : Paint()
  For i = 0 To #Rounds - 1
    QueryPerformanceCounter_(@start) : AUI::ControlSetValue(list, i * (count / #Rounds)) : Paint() : times(i) = Elapsed()
  Next
  Report("  springen mit Zeichnen, neue Texte")
  For i = 0 To #Rounds - 1
    QueryPerformanceCounter_(@start) : AUI::ControlSetValue(list, 100 + (i & 1)) : Paint() : times(i) = Elapsed()
  Next
  Report("  Auswahl bewegen, bekannte Texte")
  QueryPerformanceCounter_(@start) : AUI::ListClear(list)
  PrintN("  leeren: " + StrD(Elapsed(), 3) + " ms") : AUI::ObjectFree(list)
  If count = 100000 : Break : EndIf
  count * 10
Next
PrintN("Lecks: " + Str(AUI::Shutdown()))
