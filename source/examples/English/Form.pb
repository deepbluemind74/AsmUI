; Form.pb - rows and columns, light and dark theme.
; Run tools\Build.ps1 first.
;
; No control has a fixed position here. The window can be enlarged and the text fields grow with it. Alt and the
; underlined letter go to a field or press a button. If you leave the name empty, a hint appears at the bottom.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI.pbi"

Global view, page

; A row of a caption and a text field, result: the text field
Procedure AddField(title$, text$)
  Protected row = AUI::RowCreate(view, 10), field
  AUI::LayoutAdd(row, AUI::LabelCreate(view, 0, 0, 0, 0, title$, AUI::#Label_Left), 80, 0)
  field = AUI::TextFieldCreate(view, 0, 0, 0, 0, text$)
  AUI::LayoutAdd(row, field, 100, 1)
  AUI::LayoutAdd(page, row, 30, 0)
  ProcedureReturn field
EndProcedure

; Already runs while the user is dragging the window border
Procedure ResizeView()
  AUI::ViewResize(view, 0, 0, WindowWidth(0), WindowHeight(0))
EndProcedure

; The window and its title bar belong to the program, the views color themselves
Procedure ShowTheme()
  SetWindowColor(0, AUI::ThemeBackground())
  AUI::ThemeTitleBar(WindowID(0))
EndProcedure

Define name, city, password, row, post, pickup, news, mail, dark, status, save, cancel, buttons, text$

If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 460, 410, "Form", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget | #PB_Window_ScreenCentered)
WindowBounds(0, 360, 410, #PB_Ignore, #PB_Ignore)
view = AUI::ViewCreate(WindowID(0), 0, 0, 460, 410)
AUI::ViewSetAccessKeys(view, #True) ; from here on & underlines the letter after it
page = AUI::ColumnCreate(view, 10)

name = AddField("&Name", "")
city = AddField("&Town", "")
password = AddField("&Password", "")
AUI::TextFieldSetPassword(password, #True)
row = AUI::RowCreate(view, 10)
AUI::LayoutAdd(row, AUI::LabelCreate(view, 0, 0, 0, 0, "Shipping", AUI::#Label_Left), 80, 0)
post = AUI::OptionCreate(view, 0, 0, 0, 0, "By mail", 0)       ; 0 starts a new group
pickup = AUI::OptionCreate(view, 0, 0, 0, 0, "Pickup", post) ; belongs to the same group as post
AUI::ControlSetValue(post, 1)
AUI::LayoutAdd(row, post, 110, 0)
AUI::LayoutAdd(row, pickup, 110, 0)
AUI::LayoutAdd(page, row, 28, 0)
news = AUI::CheckboxCreate(view, 0, 0, 0, 0, "Send me news")
AUI::LayoutAdd(page, news, 28, 0)
mail = AUI::TextFieldCreate(view, 0, 0, 0, 0, "Email address")
AUI::LayoutAdd(page, mail, 30, 0)
AUI::ControlSetAccessibleName(mail, "Email address") ; for screen readers, because there is no caption next to it
AUI::ControlShow(mail, #False) ; takes up no space this way
dark = AUI::SwitchCreate(view, 0, 0, 0, 0, "Dark theme")
AUI::LayoutAdd(page, dark, 28, 0)
status = AUI::LabelCreate(view, 0, 0, 0, 0, "", AUI::#Label_Wrap)
AUI::LayoutAdd(page, status, 20, 1)
AUI::ControlSetAccessibleLive(status, AUI::#Live_Polite) ; a screen reader reads every message aloud

buttons = AUI::RowCreate(view, 10)
AUI::LayoutSpace(buttons, 0, 1) ; pushes the buttons to the right
save = AUI::ButtonCreate(view, 0, 0, 0, 0, "&Save")
AUI::LayoutAdd(buttons, save, 120, 0)
cancel = AUI::ButtonCreate(view, 0, 0, 0, 0, "&Close")
AUI::LayoutAdd(buttons, cancel, 120, 0)
AUI::LayoutAdd(page, buttons, 34, 0)

AUI::LayoutFill(page, 20)
AUI::ControlFocus(name)
AUI::ViewEnableLeave(view, #True) ; reports leaving a control
BindEvent(#PB_Event_SizeWindow, @ResizeView(), 0)

Repeat
  Select WaitWindowEvent()
    Case AUI::#Event
      If EventType() = AUI::#Event_Leave
        If EventData() = name
          If Trim(AUI::ControlGetText(name)) = "" : text$ = "The name is still missing." : Else : text$ = "" : EndIf
          AUI::ControlSetText(status, text$)
        EndIf
        Continue ; everything else below means a click or a change
      EndIf
      Select EventData()
        Case news
          AUI::ControlShow(mail, AUI::ControlGetValue(news)) ; the others move up
        Case dark
          AUI::ThemeSet(AUI::ControlGetValue(dark))
          ShowTheme()
        Case view ; #Event_Theme: high contrast was turned on or off in Windows
          ShowTheme()
        Case save
          text$ = AUI::ControlGetText(name)
          If text$ = ""
            AUI::ControlSetText(status, "Please enter a name.")
            AUI::ControlFocus(name)
          Else
            text$ + ", " + AUI::ControlGetText(city)
            If AUI::ControlGetValue(pickup) : text$ + ", pickup" : Else : text$ + ", by mail" : EndIf
            AUI::ControlSetText(status, "Saved: " + text$)
          EndIf
        Case cancel
          Break
      EndSelect
    Case #PB_Event_CloseWindow
      Break
  EndSelect
ForEver

AUI::Shutdown()
