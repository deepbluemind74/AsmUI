; CustomControls.pb - four controls that AsmUI does not have: stars, color picker, gauge and history.
; Run tools\Build.ps1 first.
;
; Each one is a single procedure that draws and responds to input. AsmUI takes care of scaling, layout, scrolling,
; focus, theme and screen readers.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI.pbi"

Structure COLORS ; own data of a color picker
  count.l
  under.l ; field under the mouse or -1
  color.l[8]
EndStructure

Global view, starMenu

; Already runs while the user is dragging the window border
Procedure ResizeView()
  AUI::ViewResize(view, 0, 0, WindowWidth(0), WindowHeight(0))
EndProcedure

; --- Stars: value from 0 to 5, otherwise like a slider, with a context menu ---

Procedure.l Stars(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Protected i, k, radius.f, angle.f
  Select Event
    Case AUI::#Custom_Paint ; here X and Y are width and height
      For i = 0 To 4
        For k = 0 To 9 ; outside and inside in turn
          radius = 12 : If k & 1 : radius = 5 : EndIf
          angle = Radian(k * 36 - 90)
          AUI::PathLine(i * 30 + 16 + Cos(angle) * radius, Y / 2 + Sin(angle) * radius)
        Next
        AUI::PathClose()
        If i < AUI::ControlGetValue(Control)
          AUI::PathFill(AUI::ThemeGetColor(AUI::#Palette_Accent))
        Else
          AUI::PathStroke(AUI::ThemeGetColor(AUI::#Palette_Border), 1.5)
        EndIf
      Next
      AUI::PaintFocus()

    Case AUI::#Custom_MouseDown, AUI::#Custom_MouseMove
      If Value ; the button is down
        If X < 8 : X = -30 : EndIf ; far left means: no star
        AUI::CustomChange(Control, X / 30 + 0.5)
        ProcedureReturn 1
      EndIf

    Case AUI::#Custom_Menu ; right mouse button or menu key
      If Value : AUI::MenuShow(starMenu, Control) : Else : AUI::MenuShow(starMenu, 0) : EndIf
      ProcedureReturn 1
  EndSelect
EndProcedure

; --- Gauge: value with range 0 to 100, display only ---

Procedure.l Gauge(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Protected radius.f, angle.f, percent
  If Event = AUI::#Custom_Paint
    percent = AUI::ControlGetValue(Control) : angle = percent * 2.4 - 120 ; 0 degrees is at the top
    radius = Y * 0.55 : If radius > X / 2 - 8 : radius = X / 2 - 8 : EndIf
    AUI::PathArc(X / 2, radius + 8, radius, -120, 240) : AUI::PathStroke(AUI::ThemeGetColor(AUI::#Palette_Border), 8)
    AUI::PathArc(X / 2, radius + 8, radius, -120, percent * 2.4) : AUI::PathStroke(AUI::ThemeGetColor(AUI::#Palette_Accent), 8)
    AUI::PaintLine(X / 2, radius + 8, X / 2 + Sin(Radian(angle)) * radius * 0.7, radius + 8 - Cos(Radian(angle)) * radius * 0.7, AUI::ThemeGetColor(AUI::#Palette_Text), 3)
    AUI::PaintCircle(X / 2, radius + 8, 5, AUI::ThemeGetColor(AUI::#Palette_Text), 0)
    AUI::PaintText(0, Y - 34, X, 30, Str(percent) + " %", AUI::ThemeGetColor(AUI::#Palette_Text), AUI::#Text_Center | AUI::#Text_Bold, 16)
  EndIf
EndProcedure

; --- Color picker: own data, own keys ---

Procedure.l Colors(Control.i, *Info.COLORS, Event.l, Value.l, X.f, Y.f)
  Protected i, field, name$
  Select Event
    Case AUI::#Custom_Paint
      For i = 0 To *Info\count - 1
        AUI::PaintBox(i * 40 + 4, 4, 32, 32, *Info\color[i], 6, 0)
        If i = AUI::ControlGetValue(Control)
          AUI::PaintBox(i * 40 + 1, 1, 38, 38, AUI::ThemeGetColor(AUI::#Palette_Text), 8, 2)
        ElseIf i = *Info\under And AUI::CustomState(Control) & AUI::#State_Hover
          AUI::PaintBox(i * 40 + 1, 1, 38, 38, AUI::ThemeGetColor(AUI::#Palette_Border), 8, 2)
        EndIf
      Next
      AUI::PaintFocus()

    Case AUI::#Custom_MouseMove, AUI::#Custom_MouseDown
      field = Int(X / 40) : If X < 0 Or field >= *Info\count : field = -1 : EndIf ; without Int() PureBasic rounds, and the right half would already count as the next field
      If Event = AUI::#Custom_MouseDown And field >= 0 : AUI::CustomChange(Control, field) : EndIf
      If field <> *Info\under
        *Info\under = field : AUI::CustomRedraw(Control) ; AsmUI knows nothing about this
        If field >= 0 : name$ = StringField("Red,Orange,Green,Blue,Purple", field + 1, ",") : EndIf
        AUI::ControlSetTooltip(Control, name$) ; every field has its own
      EndIf
      ProcedureReturn 1

    Case AUI::#Custom_KeyDown ; the digits select directly, the role does everything else
      If Value >= '1' And Value < '1' + *Info\count
        AUI::CustomChange(Control, Value - '1')
        ProcedureReturn 1
      EndIf

    Case AUI::#Custom_Free ; comes exactly once, also when the window is closed
      FreeStructure(*Info)
  EndSelect
EndProcedure

Procedure ColorsCreate(parent, text$)
  Protected *info.COLORS = AllocateStructure(COLORS), i, control
  If *info = 0 : ProcedureReturn 0 : EndIf
  *info\count = 5 : *info\under = -1
  Restore Colors
  For i = 0 To *info\count - 1 : Read.l *info\color[i] : Next
  control = AUI::CustomCreate(parent, 0, 0, 0, 0, text$, AUI::#Role_Slider, @Colors(), *info)
  If control = 0 : FreeStructure(*info) : ProcedureReturn 0 : EndIf ; then there will be no #Custom_Free
  AUI::ControlSetRange(control, 0, *info\count - 1)
  ProcedureReturn control

  DataSection
    Colors:
    Data.l $3643F4, $0098FF, $50AF4C, $F39621, $B0279C ; blue, green, red as with RGB()
  EndDataSection
EndProcedure

; --- History: draws the latest values collected by the program ---

Global Dim History(60)

Procedure.l Trend(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Protected i, accent = AUI::ThemeGetColor(AUI::#Palette_Accent) & $FFFFFF
  If Event = AUI::#Custom_Paint
    AUI::PaintBox(0, 0, X, Y, AUI::ThemeGetColor(AUI::#Palette_Border), 6, 1)
    ; the middle, dashed
    AUI::PathMove(8, Y / 2) : AUI::PathLine(X - 8, Y / 2)
    AUI::PathDash(4, 4, 0) : AUI::PathStroke(AUI::ThemeGetColor(AUI::#Palette_Border), 1)
    ; the area below the curve, more and more transparent towards the bottom
    AUI::PathMove(8, Y - 8)
    For i = 0 To 60 : AUI::PathLine(8 + i * (X - 16) / 60, Y - 8 - History(i) * (Y - 16) / 100) : Next
    AUI::PathLine(X - 8, Y - 8)
    AUI::PathGradient(0, 8, 0, Y - 8, accent | 1 << 24)
    AUI::PathFill(accent | 120 << 24)
    ; and the curve itself
    For i = 0 To 60 : AUI::PathLine(8 + i * (X - 16) / 60, Y - 8 - History(i) * (Y - 16) / 100) : Next
    AUI::PathStroke(AUI::ThemeGetColor(AUI::#Palette_Accent), 2)
  EndIf
EndProcedure

; --- Program ---

Define main, area, column, stars, noStars, allStars, gauge, colors, trend, status, event, i, changed

If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 420, 480, "Custom controls", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget | #PB_Window_ScreenCentered)
WindowBounds(0, 300, 200, #PB_Ignore, #PB_Ignore)
view = AUI::ViewCreate(WindowID(0), 0, 0, 420, 480)
main = AUI::ColumnCreate(view, 0) : AUI::LayoutFill(main, 0)
area = AUI::ScrollAreaCreate(view, 0, 0, 0, 0) : AUI::LayoutAdd(main, area, 0, 1)
column = AUI::ColumnCreate(area, 10) : AUI::LayoutFill(column, 20)

AUI::LayoutAdd(column, AUI::LabelCreate(area, 0, 0, 0, 0, "Rating", 0), 24, 0)
stars = AUI::CustomCreate(area, 0, 0, 0, 0, "", AUI::#Role_Slider, @Stars(), 0) : AUI::LayoutAdd(column, stars, 34, 0) ; the label before it is its name
AUI::LayoutAdd(column, AUI::LabelCreate(area, 0, 0, 0, 0, "Color, also with keys 1 to 5", 0), 24, 0)
colors = ColorsCreate(area, "Color") : AUI::LayoutAdd(column, colors, 40, 0)
AUI::LayoutAdd(column, AUI::LabelCreate(area, 0, 0, 0, 0, "Load", 0), 24, 0)
gauge = AUI::CustomCreate(area, 0, 0, 0, 0, "Load", AUI::#Role_Progress, @Gauge(), 0) : AUI::LayoutAdd(column, gauge, 170, 0)
trend = AUI::CustomCreate(area, 0, 0, 0, 0, "History of the last minute", AUI::#Role_Image, @Trend(), 0) : AUI::LayoutAdd(column, trend, 120, 0)
status = AUI::LabelCreate(area, 0, 0, 0, 0, "", 0) : AUI::LayoutAdd(column, status, 24, 0)

AUI::ControlSetRange(stars, 0, 5) : AUI::ControlSetValue(stars, 3) : AUI::ControlFocus(stars) : AUI::CustomSetCursor(stars, AUI::#Cursor_Hand)
starMenu = AUI::MenuCreate(view) : noStars = AUI::MenuAdd(starMenu, "&No star") : allStars = AUI::MenuAdd(starMenu, "&All stars")
BindEvent(#PB_Event_SizeWindow, @ResizeView(), 0)
AddWindowTimer(0, 0, 1000)

Repeat
  event = WaitWindowEvent()
  If event = #PB_Event_Timer
    For i = 0 To 59 : History(i) = History(i + 1) : Next
    History(60) = 50 + Random(20) - 10 + (History(60) - 50) * 0.8
    If History(60) < 0 : History(60) = 0 : EndIf : If History(60) > 100 : History(60) = 100 : EndIf
    AUI::ControlSetValue(gauge, History(60)) : AUI::CustomRedraw(trend)
  ElseIf event = AUI::#Event And EventType() = AUI::#Event_Click ; from the context menu
    If EventData() = noStars : AUI::CustomChange(stars, 0) : EndIf
    If EventData() = allStars : AUI::CustomChange(stars, 5) : EndIf
  ElseIf event = AUI::#Event And EventType() = AUI::#Event_Change
    changed = EventData()
    If changed = stars : AUI::ControlSetText(status, Str(AUI::ControlGetValue(stars)) + " of 5 stars") : EndIf
    If changed = colors : AUI::ControlSetText(status, "Color " + Str(AUI::ControlGetValue(colors) + 1)) : EndIf
  EndIf
Until event = #PB_Event_CloseWindow

AUI::Shutdown()
