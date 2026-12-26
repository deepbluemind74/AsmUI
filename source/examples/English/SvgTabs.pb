; SvgTabs.pb - tabs, groups and all kinds of input from settings.svg.
; Run tools\Build.ps1 first.
;
; The heading is text in the SVG as well. It is drawn along with it and does not grow with the window.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI_Svg.pbi"

Global view

; Already runs while the user is dragging the window border
Procedure ResizeView()
  AUI::ViewResize(view, 0, 0, WindowWidth(0), WindowHeight(0))
EndProcedure

; Window and title bar match the views
Procedure ShowTheme()
  SetWindowColor(0, AUI::ThemeBackground())
  AUI::ThemeTitleBar(WindowID(0))
EndProcedure

; Fills the list to match the country
Procedure FillTowns(towns, country)
  Protected i, names$ = "Berlin,Hamburg,Cologne,Leipzig,Munich"
  If country = 1 : names$ = "Graz,Innsbruck,Linz,Salzburg,Vienna" : EndIf
  If country = 2 : names$ = "Basel,Bern,Geneva,Lucerne,Zurich" : EndIf
  AUI::ListClear(towns)
  For i = 1 To 5 : AUI::ListAdd(towns, StringField(names$, i, ",")) : Next
EndProcedure

Define gui, volume, number, country, towns, status, done, color, event

If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 560, 430, "Tabs from SVG", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget | #PB_Window_ScreenCentered)
AUI::ThemeSet(AUI::#Theme_System)
view = AUI::ViewCreate(WindowID(0), 0, 0, 560, 430)
ShowTheme()

gui = AUISvg::GuiLoad(view, #PB_Compiler_FilePath + "settings.svg")
If AUISvg::Report() : Debug AUISvg::Report() : EndIf ; mistyped and duplicate names
If gui = 0 : MessageRequester("Tabs", "Error " + Str(AUI::LastError())) : End 1 : EndIf

volume  = AUISvg::GuiControl(gui, "knob-volume")
number  = AUISvg::GuiControl(gui, "number-volume")
country = AUISvg::GuiControl(gui, "combo-country")
towns   = AUISvg::GuiControl(gui, "list-towns")
status  = AUISvg::GuiControl(gui, "label-status")
done    = AUISvg::GuiControl(gui, "button-done")
color   = AUISvg::GuiControl(gui, "option-color-blue")

AUI::LayoutFill(gui, 0)
WindowBounds(0, AUISvg::GuiWidth(gui), AUISvg::GuiHeight(gui), #PB_Ignore, #PB_Ignore)
BindEvent(#PB_Event_SizeWindow, @ResizeView(), 0)
AUI::ControlSetValue(volume, 30) : AUI::ControlSetValue(number, 30) : AUI::ControlSetValue(color, 1)
AUI::ListAdd(country, "Germany") : AUI::ListAdd(country, "Austria") : AUI::ListAdd(country, "Switzerland")
AUI::ControlSetValue(country, 0) : FillTowns(towns, 0)
AUI::ControlFocus(AUISvg::GuiControl(gui, "field-name"))

Repeat
  event = WaitWindowEvent()
  If event = AUI::#Event And (EventType() = AUI::#Event_Change Or EventType() = AUI::#Event_Click)
    AUI::ControlSetText(status, "Changed")
    Select EventData()
      Case volume : AUI::ControlSetValue(number, AUI::ControlGetValue(volume))
      Case number : AUI::ControlSetValue(volume, AUI::ControlGetValue(number))
      Case country : FillTowns(towns, AUI::ControlGetValue(country))
      Case done : event = #PB_Event_CloseWindow
    EndSelect
  EndIf
  If event = AUI::#Event And EventType() = AUI::#Event_Theme : ShowTheme() : EndIf ; Windows has changed the theme
Until event = #PB_Event_CloseWindow

AUI::Shutdown()
