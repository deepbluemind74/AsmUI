; Diagramme.pb - Linien, Balken und Kreis mit AsmUI_Chart.pbi. Vorher tools\Build.ps1 ausführen.
;
; Mit der Maus oder nach einem Klick mit den Pfeiltasten von Wert zu Wert gehen, auch ein Screenreader liest sie so vor.
; In der Auslastung vergrößert das Mausrad, Ziehen verschiebt; ebenso Plus, Minus und 0.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI_Chart.pbi"

Global view

; Läuft schon, während der Benutzer am Fensterrand zieht
Procedure ResizeView()
  AUI::ViewResize(view, 0, 0, WindowWidth(0), WindowHeight(0))
EndProcedure

; Beschriftet ein Diagramm mit Texten, die durch Komma getrennt sind
Procedure SetLabels(chart, labels$)
  Protected i
  For i = 0 To CountString(labels$, ",") : AUIChart::LabelSet(chart, i, StringField(labels$, i + 1, ",")) : Next
EndProcedure

; Hängt eine Reihe aus Zahlen an, die durch Komma getrennt sind. Was fehlt, ist leer
Procedure AddSeries(chart, name$, values$)
  Protected i, value$, series = AUIChart::SeriesAdd(chart, name$) - 1
  For i = 1 To CountString(values$, ",") + 1
    value$ = StringField(values$, i, ",")
    If value$ : AUIChart::ValueAdd(chart, series, ValD(value$)) : Else : AUIChart::ValueAdd(chart, series, NaN()) : EndIf
  Next
EndProcedure

Define page, row, bars, pie, hours, lines, status, dark, event, chart, i, load.d = 40, Dim history.d(299), Dim times.d(299)

If AUI::Init() = 0 : End 1 : EndIf
AUI::ThemeSet(AUI::#Theme_System)
OpenWindow(0, 0, 0, 1160, 680, "Diagramme", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget | #PB_Window_ScreenCentered)
WindowBounds(0, 700, 400, #PB_Ignore, #PB_Ignore)
SetWindowColor(0, AUI::ThemeBackground()) : AUI::ThemeTitleBar(WindowID(0))
view = AUI::ViewCreate(WindowID(0), 0, 0, 1160, 680)
page = AUI::ColumnCreate(view, 10) : row = AUI::RowCreate(view, 10)

bars = AUIChart::Create(view, 0, 0, 0, 0, "Ergebnis je Quartal", AUIChart::#Type_Bar)
AddSeries(bars, "Nord", "12.5,14,-3.2,18") : AddSeries(bars, "Süd", "8,9.5,11,") : AddSeries(bars, "West", "-2,4,6.5,7")
SetLabels(bars, "1. Quartal,2. Quartal,3. Quartal,4. Quartal") : AUIChart::FormatSet(bars, 1, "T€")

pie = AUIChart::Create(view, 0, 0, 0, 0, "Ausgaben", AUIChart::#Type_Pie)
AddSeries(pie, "Betrag", "820,340,210,145,95") : SetLabels(pie, "Miete,Essen,Auto,Freizeit,Sonstiges") : AUIChart::FormatSet(pie, 0, "€") : AUIChart::ZoomEnable(pie, #True)

hours = AUIChart::Create(view, 0, 0, 0, 0, "Stunden je Projekt", AUIChart::#Type_BarHorizontalStacked)
AddSeries(hours, "Entwurf", "12,8,3,20") : AddSeries(hours, "Umsetzung", "30,14,22,6") : AddSeries(hours, "Tests", "9,6,11,2")
SetLabels(hours, "Webseite,Lagerverwaltung,Kundenportal,Handbuch") : AUIChart::FormatSet(hours, 0, "h")

lines = AUIChart::Create(view, 0, 0, 0, 0, "Auslastung", AUIChart::#Type_Line) ; läuft mit
AUIChart::SeriesAdd(lines, "Prozessor") : AUIChart::RangeSet(lines, 0, 100) : AUIChart::FormatSet(lines, 0, "%") : AUIChart::ZoomEnable(lines, #True)
For i = 0 To 299 : history(i) = NaN() : times(i) = Date() - (299 - i) / 10 : Next

status = AUI::LabelCreate(view, 0, 0, 0, 0, "", 0) : dark = AUI::SwitchCreate(view, 0, 0, 0, 0, "Dunkel") : AUI::ControlSetValue(dark, AUI::ThemeIsDark())
AUI::LayoutAdd(row, bars, 200, 3) : AUI::LayoutAdd(row, pie, 200, 2) : AUI::LayoutAdd(row, hours, 200, 3)
AUI::LayoutAdd(page, row, 200, 3) : AUI::LayoutAdd(page, lines, 120, 2) : AUI::LayoutAdd(page, status, 24, 0) : AUI::LayoutAdd(page, dark, 28, 0)
AUI::LayoutFill(page, 16)
BindEvent(#PB_Event_SizeWindow, @ResizeView(), 0)
AddWindowTimer(0, 0, 100)

Repeat
  event = WaitWindowEvent()
  If event = #PB_Event_Timer
    For i = 0 To 298 : history(i) = history(i + 1) : times(i) = times(i + 1) : Next : times(299) + 0.1
    load + Random(20) - 10 : If load < 0 : load = 0 : EndIf : If load > 100 : load = 100 : EndIf
    history(299) = load : AUIChart::SeriesSetValues(lines, 0, history()) : AUIChart::TimeSetValues(lines, times())
  ElseIf event = AUI::#Event And EventType() = AUI::#Event_Change
    chart = EventData()
    If chart = dark
      AUI::ThemeSet(AUI::ControlGetValue(dark)) : SetWindowColor(0, AUI::ThemeBackground()) : AUI::ThemeTitleBar(WindowID(0))
    Else
      AUI::ControlSetText(status, AUIChart::ValueText(chart, AUI::ControlGetValue(chart)))
    EndIf
  ElseIf event = AUI::#Event And EventType() = AUI::#Event_Zoom And EventData() = lines ; Mausrad, Ziehen, Plus, Minus und 0
    AUI::ControlSetText(status, "Zu sehen: " + FormatDate("%hh:%ii:%ss", AUIChart::ZoomFrom(lines)) + " bis " + FormatDate("%hh:%ii:%ss", AUIChart::ZoomTill(lines)))
  EndIf
Until event = #PB_Event_CloseWindow

AUI::Shutdown()
