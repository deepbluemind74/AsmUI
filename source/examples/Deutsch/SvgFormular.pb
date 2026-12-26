; SvgFormular.pb - ein Formular, das vollständig aus formular.svg entsteht. Vorher tools\Build.ps1 ausführen.
;
; Die Datei lässt sich in Inkscape ändern: Rechtecke verschieben, speichern, Programm neu starten. Ihre Farben
; sind Farbmuster wie "theme-accent", deshalb passt sie zu Hell, Dunkel und hohem Kontrast.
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

Define gui, name, mail, size, amount, news, progress, status, save, cancel, event

If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 460, 340, "Formular aus SVG", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget | #PB_Window_ScreenCentered)
AUI::ThemeSet(AUI::#Theme_System)
view = AUI::ViewCreate(WindowID(0), 0, 0, 460, 340)
ShowTheme()

gui = AUISvg::GuiLoad(view, #PB_Compiler_FilePath + "formular.svg")
If AUISvg::Report() : Debug AUISvg::Report() : EndIf ; vertippte und doppelte Namen
If gui = 0 : MessageRequester("Formular", "Fehler " + Str(AUI::LastError())) : End 1 : EndIf

name     = AUISvg::GuiControl(gui, "field-name")
mail     = AUISvg::GuiControl(gui, "field-mail")
size     = AUISvg::GuiControl(gui, "slider-speicher")
amount   = AUISvg::GuiControl(gui, "label-menge")
news     = AUISvg::GuiControl(gui, "checkbox-news")
progress = AUISvg::GuiControl(gui, "progress-stand")
status   = AUISvg::GuiControl(gui, "label-status")
cancel   = AUISvg::GuiControl(gui, "button-abbrechen")
save     = AUISvg::GuiControl(gui, "button-anlegen")

AUI::LayoutFill(gui, 0)
WindowBounds(0, AUISvg::GuiWidth(gui), AUISvg::GuiHeight(gui), #PB_Ignore, #PB_Ignore)
BindEvent(#PB_Event_SizeWindow, @ResizeView(), 0)
AUI::ControlSetValue(size, 50) : AUI::ControlSetText(amount, "50 GB")
AUI::ControlEnable(save, #False)
AUI::ControlFocus(name)

Repeat
  event = WaitWindowEvent()
  If event = AUI::#Event
    Select EventData()
      Case size
        AUI::ControlSetText(amount, Str(AUI::ControlGetValue(size)) + " GB")
      Case name, mail
        AUI::ControlSetValue(progress, 50 * Bool(AUI::ControlGetText(name) <> "") + 50 * Bool(AUI::ControlGetText(mail) <> ""))
        AUI::ControlEnable(save, Bool(AUI::ControlGetValue(progress) = 100))
      Case save
        AUI::ControlSetText(status, "Konto angelegt")
        If AUI::ControlGetValue(news) : AUI::ControlSetText(status, "Angelegt, mit Neuigkeiten") : EndIf
      Case view ; #Event_Theme: in Windows änderte sich das Design oder der hohe Kontrast
        ShowTheme()
      Case cancel
        event = #PB_Event_CloseWindow
    EndSelect
  EndIf
Until event = #PB_Event_CloseWindow

AUI::Shutdown()
