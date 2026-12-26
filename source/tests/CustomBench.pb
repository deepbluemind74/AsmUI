; CustomBench.pb - misst eigene Controls neben eingebauten Buttons. Kein Test, nur Messwerte.
; Vorher tools\Build.ps1 ausführen, gemessen wird das ausgelieferte Objekt.
; Das Fenster ist durchsichtig, belegt aber seine volle Größe.
EnableExplicit
XIncludeFile "../build/AsmUI/AsmUI.pbi"
#W = 1600 : #H = 900 : #Rounds = 41
Global frequency.q, start.q, view, calls, Dim times.d(#Rounds - 1), Dim controls(999)

Procedure.d Elapsed()
  Protected stop.q : QueryPerformanceCounter_(@stop)
  ProcedureReturn (stop - start) * 1000.0 / frequency
EndProcedure

Procedure Report(name$)
  SortArray(times(), #PB_Sort_Ascending)
  PrintN("  " + LSet(name$, 44) + StrD(times(#Rounds / 2), 3) + " ms   (schnellstes " + StrD(times(0), 3) + ")")
EndProcedure

; Sieht aus wie ein Button: Fläche, Rand, Text
Procedure.l Like(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  If Event = AUI::#Custom_Paint
    calls + 1
    AUI::PaintBox(0, 0, X, Y, RGB(251, 251, 251), 4, 0) : AUI::PaintBox(0, 0, X, Y, AUI::ThemeGetColor(AUI::#Palette_Border), 4, 1)
    AUI::PaintText(0, 0, X, Y, "Nr. " + Str(*Info), AUI::ThemeGetColor(AUI::#Palette_Text), AUI::#Text_Center, 0)
  EndIf
EndProcedure

; Ein Verlauf mit 2000 Punkten
Procedure.l Chart(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Protected i
  If Event = AUI::#Custom_Paint
    For i = 0 To 1999 : AUI::PathLine(i * X / 2000, Y / 2 + Sin(i / 30) * Y / 3) : Next : AUI::PathStroke(RGB(0, 103, 192), 2)
  EndIf
EndProcedure

Define i, k, own, name$
OpenConsole() : QueryPerformanceFrequency_(@frequency)
OpenWindow(0, 0, 0, #W, #H, "AsmUI-Messung", #PB_Window_BorderLess | #PB_Window_Invisible | #PB_Window_NoActivate)
SetWindowLongPtr_(WindowID(0), #GWL_EXSTYLE, GetWindowLongPtr_(WindowID(0), #GWL_EXSTYLE) | #WS_EX_LAYERED | #WS_EX_TRANSPARENT | #WS_EX_TOOLWINDOW)
SetLayeredWindowAttributes_(WindowID(0), 0, 0, #LWA_ALPHA) : ShowWindow_(WindowID(0), #SW_SHOWNOACTIVATE)
If AUI::Init() = 0 : End 1 : EndIf
For own = 0 To 1
  name$ = StringField("Buttons,eigene Controls", own + 1, ",") : PrintN("1000 " + name$)
  view = AUI::ViewCreate(WindowID(0), 0, 0, #W, #H) : QueryPerformanceCounter_(@start)
  For i = 0 To 999
    If own : controls(i) = AUI::CustomCreate(view, i % 25 * 63, i / 25 * 22, 60, 20, "", 1, @Like(), i) : Else : controls(i) = AUI::ButtonCreate(view, i % 25 * 63, i / 25 * 22, 60, 20, "Nr. " + Str(i)) : EndIf
  Next
  times(0) = Elapsed() : UpdateWindow_(AUI::ViewWindow(view)) : PrintN("  anlegen " + StrD(times(0), 3) + " ms, mit dem ersten Bild " + StrD(Elapsed(), 3) + " ms")
  For i = 0 To #Rounds - 1 : InvalidateRect_(AUI::ViewWindow(view), 0, 0) : QueryPerformanceCounter_(@start) : UpdateWindow_(AUI::ViewWindow(view)) : times(i) = Elapsed() : Next : Report("alles aufgedeckt")
  For i = 0 To #Rounds - 1 : AUI::ThemeSet(i & 1) : QueryPerformanceCounter_(@start) : UpdateWindow_(AUI::ViewWindow(view)) : times(i) = Elapsed() : Next : Report("Designwechsel")
  For i = 0 To #Rounds - 1 : QueryPerformanceCounter_(@start) : AUI::ControlSetText(controls(i), "neu " + Str(i)) : UpdateWindow_(AUI::ViewWindow(view)) : times(i) = Elapsed() : Next : Report("ein Control ändern")
  QueryPerformanceCounter_(@start) : AUI::ObjectFree(view) : PrintN("  freigeben " + StrD(Elapsed(), 3) + " ms")
Next
view = AUI::ViewCreate(WindowID(0), 0, 0, #W, #H) : k = AUI::CustomCreate(view, 0, 0, 1200, 600, "", 5, @Chart(), 0) : PrintN("Verlauf mit 2000 Punkten, 1200x600")
For i = 0 To #Rounds - 1 : AUI::CustomRedraw(k) : QueryPerformanceCounter_(@start) : UpdateWindow_(AUI::ViewWindow(view)) : times(i) = Elapsed() : Next : Report("neu gezeichnet")
For i = 0 To #Rounds - 1 : InvalidateRect_(AUI::ViewWindow(view), 0, 0) : QueryPerformanceCounter_(@start) : UpdateWindow_(AUI::ViewWindow(view)) : times(i) = Elapsed() : Next : Report("aufgedeckt")
PrintN("Lecks: " + Str(AUI::Shutdown()))
