; SvgReiter.pb - Reiter, Rahmen und alle Arten von Eingaben aus einstellungen.svg. Vorher tools\Build.ps1 ausführen.
;
; Auch die Überschrift steht als Text im SVG. Sie wird mit gezeichnet und wächst nicht mit dem Fenster.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI_Svg.pbi"

Global view

; Läuft schon, während der Benutzer am Fensterrand zieht
Procedure ResizeView()
  AUI::ViewResize(view, 0, 0, WindowWidth(0), WindowHeight(0))
EndProcedure

; Fenster und Titelleiste passen zu den Views
Procedure ShowTheme()
  SetWindowColor(0, AUI::ThemeBackground())
  AUI::ThemeTitleBar(WindowID(0))
EndProcedure

; Füllt die Liste passend zum Land
Procedure FillTowns(towns, country)
  Protected i, names$ = "Berlin,Hamburg,Köln,Leipzig,München"
  If country = 1 : names$ = "Graz,Innsbruck,Linz,Salzburg,Wien" : EndIf
  If country = 2 : names$ = "Basel,Bern,Genf,Luzern,Zürich" : EndIf
  AUI::ListClear(towns)
  For i = 1 To 5 : AUI::ListAdd(towns, StringField(names$, i, ",")) : Next
EndProcedure

Define gui, volume, number, country, towns, status, done, color, event

If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 560, 430, "Reiter aus SVG", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget | #PB_Window_ScreenCentered)
AUI::ThemeSet(AUI::#Theme_System)
view = AUI::ViewCreate(WindowID(0), 0, 0, 560, 430)
ShowTheme()

gui = AUISvg::GuiLoad(view, #PB_Compiler_FilePath + "einstellungen.svg")
If AUISvg::Report() : Debug AUISvg::Report() : EndIf ; vertippte und doppelte Namen
If gui = 0 : MessageRequester("Reiter", "Fehler " + Str(AUI::LastError())) : End 1 : EndIf

volume  = AUISvg::GuiControl(gui, "knob-laut")
number  = AUISvg::GuiControl(gui, "number-laut")
country = AUISvg::GuiControl(gui, "combo-land")
towns   = AUISvg::GuiControl(gui, "list-orte")
status  = AUISvg::GuiControl(gui, "label-status")
done    = AUISvg::GuiControl(gui, "button-fertig")
color   = AUISvg::GuiControl(gui, "option-farbe-blau")

AUI::LayoutFill(gui, 0)
WindowBounds(0, AUISvg::GuiWidth(gui), AUISvg::GuiHeight(gui), #PB_Ignore, #PB_Ignore)
BindEvent(#PB_Event_SizeWindow, @ResizeView(), 0)
AUI::ControlSetValue(volume, 30) : AUI::ControlSetValue(number, 30) : AUI::ControlSetValue(color, 1)
AUI::ListAdd(country, "Deutschland") : AUI::ListAdd(country, "Österreich") : AUI::ListAdd(country, "Schweiz")
AUI::ControlSetValue(country, 0) : FillTowns(towns, 0)
AUI::ControlFocus(AUISvg::GuiControl(gui, "field-name"))

Repeat
  event = WaitWindowEvent()
  If event = AUI::#Event And (EventType() = AUI::#Event_Change Or EventType() = AUI::#Event_Click)
    AUI::ControlSetText(status, "Geändert")
    Select EventData()
      Case volume : AUI::ControlSetValue(number, AUI::ControlGetValue(volume))
      Case number : AUI::ControlSetValue(volume, AUI::ControlGetValue(number))
      Case country : FillTowns(towns, AUI::ControlGetValue(country))
      Case done : event = #PB_Event_CloseWindow
    EndSelect
  EndIf
  If event = AUI::#Event And EventType() = AUI::#Event_Theme : ShowTheme() : EndIf ; Windows hat das Design gewechselt
Until event = #PB_Event_CloseWindow

AUI::Shutdown()
