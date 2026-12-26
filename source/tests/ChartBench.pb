; ChartBench.pb - misst Diagramme mit vielen Werten. Kein Test, nur Messwerte.
; Vorher tools\Build.ps1 ausführen, gemessen wird das ausgelieferte Objekt.
; Das Fenster ist durchsichtig, belegt aber seine volle Größe.
EnableExplicit
XIncludeFile "../build/AsmUI/AsmUI_Chart.pbi"
#W = 1200 : #H = 600 : #Rounds = 21
Global frequency.q, start.q, view, Dim times.d(#Rounds - 1)

Procedure.d Elapsed()
  Protected stop.q : QueryPerformanceCounter_(@stop)
  ProcedureReturn (stop - start) * 1000.0 / frequency
EndProcedure

Procedure Report(name$)
  SortArray(times(), #PB_Sort_Ascending)
  PrintN("  " + LSet(name$, 44) + StrD(times(#Rounds / 2), 3) + " ms   (schnellstes " + StrD(times(0), 3) + ")")
EndProcedure

Define spot.POINT, n, i, k, k2, type, count, chart, value.d
OpenConsole() : QueryPerformanceFrequency_(@frequency)
OpenWindow(0, 0, 0, #W, #H, "AsmUI-Messung", #PB_Window_BorderLess | #PB_Window_Invisible | #PB_Window_NoActivate)
SetWindowLongPtr_(WindowID(0), #GWL_EXSTYLE, GetWindowLongPtr_(WindowID(0), #GWL_EXSTYLE) | #WS_EX_LAYERED | #WS_EX_TRANSPARENT | #WS_EX_TOOLWINDOW)
SetLayeredWindowAttributes_(WindowID(0), 0, 0, #LWA_ALPHA) : ShowWindow_(WindowID(0), #SW_SHOWNOACTIVATE)
If AUI::Init() = 0 : End 1 : EndIf
view = AUI::ViewCreate(WindowID(0), 0, 0, #W, #H)
For type = 0 To 2
  For k = 1 To 4
    count = Val(StringField("12,1000,100000,1000000", k, ",")) : PrintN(StringField("Linie,Balken,Kreis", type + 1, ",") + ", " + Str(count) + " Werte")
    Dim values.d(count - 1) : value = 50 : For i = 0 To count - 1 : value + Random(200) / 100.0 - 1 : values(i) = Abs(value) : Next
    chart = AUIChart::Create(view, 0, 0, #W, #H, "Messung", type) : AUIChart::SeriesAdd(chart, "")
    For i = 0 To #Rounds - 1 : QueryPerformanceCounter_(@start) : AUIChart::SeriesSetValues(chart, 0, values()) : times(i) = Elapsed() : Next : Report("alle Werte setzen")
    For i = 0 To #Rounds - 1 : AUI::CustomRedraw(chart) : QueryPerformanceCounter_(@start) : UpdateWindow_(AUI::ViewWindow(view)) : times(i) = Elapsed() : Next : Report("neu gezeichnet")
    AUI::ObjectFree(chart)
  Next
Next
For n = 0 To 4 ; seit 1.1
  For k = 2 To 4 Step 2
    count = Val(StringField("12,1000,100000,1000000", k, ",")) : PrintN(StringField("gestapelt aus zwei Reihen,waagerecht,Linie auf Zeitachse,Balken auf Zeitachse,Linie mit Zoom auf ein Hundertstel", n + 1, ",") + ", " + Str(count) + " Werte")
    Dim values.d(count - 1) : Dim clock.d(count - 1) : value = 50 : For i = 0 To count - 1 : value + Random(200) / 100.0 - 1 : values(i) = Abs(value) : clock(i) = i * 60 + Random(30) : Next
    chart = AUIChart::Create(view, 0, 0, #W, #H, "Messung", Val(StringField("3,4,0,1,0", n + 1, ","))) : AUIChart::SeriesAdd(chart, "") : AUIChart::SeriesSetValues(chart, 0, values())
    If n = 0 : AUIChart::SeriesAdd(chart, "") : AUIChart::SeriesSetValues(chart, 1, values()) : ElseIf n = 2 Or n = 3 : AUIChart::TimeSetValues(chart, clock()) : ElseIf n = 4 : AUIChart::ZoomSet(chart, count / 2, count / 2 + count / 100) : EndIf
    For i = 0 To #Rounds - 1 : AUI::CustomRedraw(chart) : QueryPerformanceCounter_(@start) : UpdateWindow_(AUI::ViewWindow(view)) : times(i) = Elapsed() : Next : Report("neu gezeichnet")
    AUI::ObjectFree(chart)
  Next
Next
For n = 0 To 1 ; seit 1.2
  For k = 2 To 4 Step 2
    count = Val(StringField("12,1000,100000,1000000", k, ",")) : PrintN(StringField("waagerecht auf Zeitachse,Kreis mit dem Mausrad vergrößert", n + 1, ",") + ", " + Str(count) + " Werte")
    Dim values.d(count - 1) : Dim clock.d(count - 1) : value = 50 : For i = 0 To count - 1 : value + Random(200) / 100.0 - 1 : values(i) = Abs(value) : clock(i) = i * 60 + Random(30) : Next
    chart = AUIChart::Create(view, 0, 0, #W, #H, "Messung", 4 - 2 * n) : AUIChart::SeriesAdd(chart, "") : AUIChart::SeriesSetValues(chart, 0, values())
    If n = 0 : AUIChart::TimeSetValues(chart, clock()) : Else : AUIChart::ZoomEnable(chart, #True) : UpdateWindow_(AUI::ViewWindow(view)) : spot\x = 700 : spot\y = 300 : ClientToScreen_(AUI::ViewWindow(view), @spot)
      SendMessage_(AUI::ViewWindow(view), #WM_MOUSEMOVE, 0, 300 << 16 | 700) : For i = 1 To 6 : SendMessage_(AUI::ViewWindow(view), #WM_MOUSEWHEEL, 120 << 16, (spot\x & $FFFF) | (spot\y & $FFFF) << 16) : Next : i = 0
      Repeat : k2 = WindowEvent() : If k2 = AUI::#Event And EventType() = AUI::#Event_Zoom : i + 1 : EndIf : Until k2 = 0 : If i <> 6 : PrintN("  nicht vergrößert: " + Str(i)) : EndIf
    EndIf
    For i = 0 To #Rounds - 1 : AUI::CustomRedraw(chart) : QueryPerformanceCounter_(@start) : UpdateWindow_(AUI::ViewWindow(view)) : times(i) = Elapsed() : Next : Report("neu gezeichnet")
    AUI::ObjectFree(chart)
  Next
Next
chart = AUIChart::Create(view, 0, 0, #W, #H, "Messung", 0) : AUIChart::SeriesAdd(chart, "")
QueryPerformanceCounter_(@start) : For i = 1 To 100000 : AUIChart::ValueAdd(chart, 0, i) : Next : PrintN("100.000-mal ValueAdd: " + StrD(Elapsed(), 1) + " ms")
PrintN("Lecks: " + Str(AUI::Shutdown()))
