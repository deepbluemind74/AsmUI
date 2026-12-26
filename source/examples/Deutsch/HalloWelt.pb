; HalloWelt.pb - das kleinste Programm mit AsmUI. Vorher tools\Build.ps1 ausführen.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI.pbi"

Define view, button, label, clicks, event

If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 320, 140, "Hallo Welt", #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
view = AUI::ViewCreate(WindowID(0), 0, 0, 320, 140)
label = AUI::LabelCreate(view, 20, 20, 280, 24, "Noch kein Klick", AUI::#Label_Center)
button = AUI::ButtonCreate(view, 85, 70, 150, 40, "Klick mich")

Repeat
  event = WaitWindowEvent()
  If event = AUI::#Event And EventType() = AUI::#Event_Click And EventData() = button
    clicks + 1
    AUI::ControlSetText(label, "Klicks: " + Str(clicks))
  EndIf
Until event = #PB_Event_CloseWindow

AUI::Shutdown()
