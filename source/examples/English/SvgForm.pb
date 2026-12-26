; SvgForm.pb - a form created entirely from form.svg.
; Run tools\Build.ps1 first.
;
; The file can be changed in Inkscape: move rectangles, save, restart the program. Its colors are swatches such as
; "theme-accent", which is why it matches light, dark and high contrast.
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

Define gui, name, mail, size, amount, news, progress, status, save, cancel, event

If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 460, 340, "Form from SVG", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget | #PB_Window_ScreenCentered)
AUI::ThemeSet(AUI::#Theme_System)
view = AUI::ViewCreate(WindowID(0), 0, 0, 460, 340)
ShowTheme()

gui = AUISvg::GuiLoad(view, #PB_Compiler_FilePath + "form.svg")
If AUISvg::Report() : Debug AUISvg::Report() : EndIf ; mistyped and duplicate names
If gui = 0 : MessageRequester("Form", "Error " + Str(AUI::LastError())) : End 1 : EndIf

name     = AUISvg::GuiControl(gui, "field-name")
mail     = AUISvg::GuiControl(gui, "field-mail")
size     = AUISvg::GuiControl(gui, "slider-storage")
amount   = AUISvg::GuiControl(gui, "label-amount")
news     = AUISvg::GuiControl(gui, "checkbox-news")
progress = AUISvg::GuiControl(gui, "progress-level")
status   = AUISvg::GuiControl(gui, "label-status")
cancel   = AUISvg::GuiControl(gui, "button-cancel")
save     = AUISvg::GuiControl(gui, "button-create")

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
        AUI::ControlSetText(status, "Account created")
        If AUI::ControlGetValue(news) : AUI::ControlSetText(status, "Created, with news") : EndIf
      Case view ; #Event_Theme: the theme or high contrast changed in Windows
        ShowTheme()
      Case cancel
        event = #PB_Event_CloseWindow
    EndSelect
  EndIf
Until event = #PB_Event_CloseWindow

AUI::Shutdown()
