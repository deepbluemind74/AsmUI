; Settings.pb - scroll area with rows and columns, theme and accent color.
; Run tools\Build.ps1 first.
;
; The title and the buttons stay in place, a long page scrolls between them: with the mouse wheel, the scroll bar or
; Tab.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI.pbi"

Global view, area, page

; Already runs while the user is dragging the window border
Procedure ResizeView()
  AUI::ViewResize(view, 0, 0, WindowWidth(0), WindowHeight(0))
EndProcedure

; A heading. Everything on the page is created in area instead of view
Procedure AddTitle(text$)
  AUI::LayoutSpace(page, 6, 0)
  AUI::LayoutAdd(page, AUI::LabelCreate(area, 0, 0, 0, 0, text$, AUI::#Label_Left), 24, 0)
EndProcedure

Procedure AddSwitch(text$, value)
  Protected control = AUI::SwitchCreate(area, 0, 0, 0, 0, text$)
  AUI::ControlSetValue(control, value)
  AUI::LayoutAdd(page, control, 30, 0)
  ProcedureReturn control
EndProcedure

; A choice, items$ separates the items with |
Procedure AddCombo(title$, items$, value)
  Protected row = AUI::RowCreate(area, 10), combo, i
  AUI::LayoutAdd(row, AUI::LabelCreate(area, 0, 0, 0, 0, title$, AUI::#Label_Left), 110, 0)
  combo = AUI::ComboCreate(area, 0, 0, 0, 0)
  For i = 1 To CountString(items$, "|") + 1 : AUI::ListAdd(combo, StringField(items$, i, "|")) : Next
  AUI::ControlSetValue(combo, value)
  AUI::LayoutAdd(row, combo, 100, 1)
  AUI::LayoutAdd(page, row, 30, 0)
  ProcedureReturn combo
EndProcedure

Procedure AddField(title$, text$)
  Protected row = AUI::RowCreate(area, 10)
  AUI::LayoutAdd(row, AUI::LabelCreate(area, 0, 0, 0, 0, title$, AUI::#Label_Left), 110, 0)
  AUI::LayoutAdd(row, AUI::TextFieldCreate(area, 0, 0, 0, 0, text$), 100, 1)
  AUI::LayoutAdd(page, row, 30, 0)
EndProcedure

; The window and its title bar belong to the program, the views color themselves
Procedure ShowTheme()
  SetWindowColor(0, AUI::ThemeBackground())
  AUI::ThemeTitleBar(WindowID(0))
EndProcedure

; The same accent color in both themes: 0 = that of AsmUI, 1 = that of Windows, otherwise a custom one
Procedure SetAccent(choice)
  Protected color = AUI::#Palette_Default
  Select choice
    Case 1 : color = AUI::#Palette_System
    Case 2 : color = RGB(16, 124, 16)
    Case 3 : color = RGB(136, 23, 152)
  EndSelect
  AUI::ThemeSetColor(AUI::#Theme_System, AUI::#Palette_Accent, color)
EndProcedure

Define main, buttons, theme, accent, top, cancel, i

If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 440, 420, "Settings", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget | #PB_Window_ScreenCentered)
WindowBounds(0, 340, 260, #PB_Ignore, #PB_Ignore)
view = AUI::ViewCreate(WindowID(0), 0, 0, 440, 420)

; Outside: the scroll area gets all the space the buttons leave
main = AUI::ColumnCreate(view, 12)
area = AUI::ScrollAreaCreate(view, 0, 0, 0, 0)
AUI::LayoutAdd(main, area, 100, 1)
buttons = AUI::RowCreate(view, 10)
top = AUI::ButtonCreate(view, 0, 0, 0, 0, "Back to top")
AUI::LayoutAdd(buttons, top, 120, 0)
AUI::LayoutSpace(buttons, 0, 1)
cancel = AUI::ButtonCreate(view, 0, 0, 0, 0, "Close")
AUI::LayoutAdd(buttons, cancel, 120, 0)
AUI::LayoutAdd(main, buttons, 34, 0)

; Inside: the page. If it is taller than the area, the scroll bar appears
page = AUI::ColumnCreate(area, 6)
AddTitle("Appearance")
theme = AddCombo("Theme", "Light|Dark|Same as Windows", AUI::#Theme_System) ; the order of the values of ThemeSet()
accent = AddCombo("Accent color", "Blue|Same as Windows|Green|Purple", 0)
AddSwitch("Large icons", 1)
AddSwitch("Show sidebar", 1)
AddTitle("Account")
AddField("Name", "")
AddField("Email", "")
AddTitle("Notifications")
AddSwitch("New messages", 1)
AddSwitch("Events", 1)
AddSwitch("New versions", 0)
AddTitle("Folders")
For i = 1 To 8 : AddField("Folder " + Str(i), "D:\Data\" + Str(i)) : Next
AUI::LayoutFill(page, 4)

AUI::LayoutFill(main, 16)
AUI::ThemeSet(AUI::#Theme_System)
ShowTheme()
BindEvent(#PB_Event_SizeWindow, @ResizeView(), 0)

Repeat
  Select WaitWindowEvent()
    Case AUI::#Event
      Select EventData()
        Case theme
          AUI::ThemeSet(AUI::ControlGetValue(theme))
          ShowTheme()
        Case accent
          SetAccent(AUI::ControlGetValue(accent))
        Case view ; #Event_Theme: the theme, the accent color or high contrast changed in Windows
          ShowTheme()
        Case top
          AUI::ControlSetValue(area, 0)
        Case cancel
          Break
      EndSelect
    Case #PB_Event_CloseWindow
      Break
  EndSelect
ForEver

AUI::Shutdown()
