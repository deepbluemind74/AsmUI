; LayoutBench.pb - misst Anordnen, Größenänderung und Designwechsel. Kein Test, nur Messwerte.
; Vorher tools\Build.ps1 ausführen, gemessen wird das ausgelieferte Objekt.
; Das Fenster ist durchsichtig, belegt aber seine volle Größe.
EnableExplicit
XIncludeFile "../build/AsmUI/AsmUI.pbi"

#W = 1600 : #H = 900 : #Rounds = 41

Global frequency.q, start.q, view, page, controls, Dim times.d(#Rounds - 1)

Procedure.d Elapsed()
  Protected stop.q : QueryPerformanceCounter_(@stop)
  ProcedureReturn (stop - start) * 1000.0 / frequency
EndProcedure

Procedure Report(name$)
  SortArray(times(), #PB_Sort_Ascending)
  PrintN(LSet(name$, 44) + StrD(times(#Rounds / 2), 3) + " ms   (schnellstes " + StrD(times(0), 3) + ")")
EndProcedure

; Zeilen mit je zehn Controls. early: das Layout füllt die View schon vor dem Eintragen
Procedure Build(rows, early)
  Protected x, y, row, control
  view = AUI::ViewCreate(WindowID(0), 0, 0, #W, #H) : page = AUI::ColumnCreate(view, 2) : controls = rows * 10
  If early : AUI::LayoutFill(page, 10) : EndIf
  For y = 1 To rows
    row = AUI::RowCreate(view, 4) : AUI::LayoutAdd(page, row, 0, 1)
    For x = 1 To 10
      Select x % 4
        Case 0 : control = AUI::ButtonCreate(view, 0, 0, 0, 0, "Button " + Str(x))
        Case 1 : control = AUI::LabelCreate(view, 0, 0, 0, 0, "Beschriftung", 0)
        Case 2 : control = AUI::CheckboxCreate(view, 0, 0, 0, 0, "Auswahl")
        Case 3 : control = AUI::TextFieldCreate(view, 0, 0, 0, 0, "Eingabe")
      EndSelect
      AUI::LayoutAdd(row, control, 40, x % 3)
    Next
  Next
  AUI::LayoutFill(page, 10)
EndProcedure

Define i, rows, early
OpenConsole()
QueryPerformanceFrequency_(@frequency)
OpenWindow(0, 0, 0, #W, #H, "AsmUI-Messung", #PB_Window_BorderLess | #PB_Window_Invisible | #PB_Window_NoActivate)
SetWindowLongPtr_(WindowID(0), #GWL_EXSTYLE, GetWindowLongPtr_(WindowID(0), #GWL_EXSTYLE) | #WS_EX_LAYERED | #WS_EX_TRANSPARENT | #WS_EX_TOOLWINDOW)
SetLayeredWindowAttributes_(WindowID(0), 0, 0, #LWA_ALPHA)
ShowWindow_(WindowID(0), #SW_SHOWNOACTIVATE)
If AUI::Init() = 0 : End 1 : EndIf
For rows = 10 To 100 Step 90
  For early = 0 To 1
    For i = 0 To #Rounds - 1
      QueryPerformanceCounter_(@start) : Build(rows, early) : times(i) = Elapsed()
      If i < #Rounds - 1 Or early = 0 : AUI::ObjectFree(view) : EndIf
    Next
    Report(Str(controls) + " Controls anlegen, LayoutFill " + StringField("zuletzt,zuerst", early + 1, ","))
  Next
  UpdateWindow_(AUI::ViewWindow(view))
  For i = 0 To #Rounds - 1
    QueryPerformanceCounter_(@start) : AUI::ViewResize(view, 0, 0, #W - (i & 1) * 100, #H) : times(i) = Elapsed()
  Next
  Report("  ViewResize, nur anordnen")
  For i = 0 To #Rounds - 1
    QueryPerformanceCounter_(@start) : AUI::ViewResize(view, 0, 0, #W - (i & 1) * 100, #H) : UpdateWindow_(AUI::ViewWindow(view)) : GdiFlush_() : times(i) = Elapsed()
  Next
  Report("  ViewResize mit Zeichnen")
  For i = 0 To #Rounds - 1
    QueryPerformanceCounter_(@start) : AUI::ThemeSet(i & 1) : UpdateWindow_(AUI::ViewWindow(view)) : GdiFlush_() : times(i) = Elapsed()
  Next
  Report("  Designwechsel mit Zeichnen")
  AUI::ThemeSet(0) : AUI::ObjectFree(view)
Next
PrintN("Lecks: " + Str(AUI::Shutdown()))
