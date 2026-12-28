; Tasks.pb - list, combo box, menu and tooltip.
; Run tools\Build.ps1 first.
;
; The menu is opened by the button at the bottom or by a right click on the list. The user changes the order with the
; mouse, by drag and drop inside the list, or with the menu.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI.pbi"

Global view, tasks, menu, remove, clear, up, down

; Already runs while the user is dragging the window border
Procedure ResizeView()
  AUI::ViewResize(view, 0, 0, WindowWidth(0), WindowHeight(0))
EndProcedure

; The window and its title bar belong to the program, the views color themselves
Procedure ShowTheme()
  SetWindowColor(0, AUI::ThemeBackground())
  AUI::ThemeTitleBar(WindowID(0))
EndProcedure

; Enables only what is possible right now. control = 0: at the mouse
Procedure ShowMenu(control)
  AUI::ControlEnable(remove, Bool(AUI::ControlGetValue(tasks) >= 0))
  AUI::ControlEnable(up, Bool(AUI::ControlGetValue(tasks) > 0))
  AUI::ControlEnable(down, Bool(AUI::ControlGetValue(tasks) >= 0 And AUI::ControlGetValue(tasks) < AUI::ListCount(tasks) - 1))
  AUI::ControlEnable(clear, Bool(AUI::ListCount(tasks) > 0))
  AUI::MenuShow(menu, control)
EndProcedure

; Moves a task in front of another one, before = number of tasks: to the end
Procedure MoveTask(row, before)
  AUI::ListInsert(tasks, before, AUI::ListGetText(tasks, row))
  If before <= row : row + 1 : Else : before - 1 : EndIf ; inserting and removing shift the numbers
  AUI::ListRemove(tasks, row)
  AUI::ControlSetValue(tasks, before)
EndProcedure

; The view reports a right click and the menu key to its window unless a text field needs them
Procedure Callback(window, message, wParam, lParam)
  If message = #WM_CONTEXTMENU
    If lParam = -1 : ShowMenu(tasks) : Else : ShowMenu(0) : EndIf
    ProcedureReturn 0
  EndIf
  ProcedureReturn #PB_ProcessPureBasicEvents
EndProcedure

Define main, top, bottom, field, priority, add, more, dark, count, text$

If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 480, 400, "Tasks", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget | #PB_Window_ScreenCentered)
WindowBounds(0, 420, 240, #PB_Ignore, #PB_Ignore)
view = AUI::ViewCreate(WindowID(0), 0, 0, 480, 400)

; Top: new task with its priority
main = AUI::ColumnCreate(view, 12)
top = AUI::RowCreate(view, 10)
field = AUI::TextFieldCreate(view, 0, 0, 0, 0, "")
AUI::LayoutAdd(top, field, 100, 1)
priority = AUI::ComboCreate(view, 0, 0, 0, 0)
AUI::ListAdd(priority, "Important")
AUI::ListAdd(priority, "Normal")
AUI::ListAdd(priority, "Someday")
AUI::ControlSetValue(priority, 1)
AUI::LayoutAdd(top, priority, 130, 0)
add = AUI::ButtonCreate(view, 0, 0, 0, 0, "Add")
AUI::LayoutAdd(top, add, 110, 0)
AUI::LayoutAdd(main, top, 34, 0)

; Middle: the list gets all the remaining space
tasks = AUI::ListCreate(view, 0, 0, 0, 0)
AUI::ListAdd(tasks, "Important: file the tax return")
AUI::ListAdd(tasks, "Normal: repair the bike")
AUI::ListAdd(tasks, "Someday: tidy up the basement")
AUI::LayoutAdd(main, tasks, 100, 1)

bottom = AUI::RowCreate(view, 10)
more = AUI::ButtonCreate(view, 0, 0, 0, 0, "Menu")
AUI::LayoutAdd(bottom, more, 100, 0)
count = AUI::LabelCreate(view, 0, 0, 0, 0, "3 tasks", AUI::#Label_Right)
AUI::LayoutAdd(bottom, count, 100, 1)
AUI::LayoutAdd(main, bottom, 34, 0)
AUI::LayoutFill(main, 16)

; A menu is created once and can be opened as often as you like
menu = AUI::MenuCreate(view)
remove = AUI::MenuAdd(menu, "Done")
up = AUI::MenuAdd(menu, "Move up")
down = AUI::MenuAdd(menu, "Move down")
clear = AUI::MenuAdd(menu, "Remove all")
AUI::MenuAdd(menu, "")
dark = AUI::MenuAdd(menu, "Dark theme")

; The number of the task matters only to this program
AUI::DragEnable(tasks, #True)
AUI::DropEnable(tasks, AUI::#Drop_Private)

AUI::ControlSetTooltip(add, "Appends the task to the end of the list")
AUI::ControlSetTooltip(priority, "How important is the new task?")
AUI::ControlSetTooltip(clear, "Also removes what is not done yet") ; works in a menu too

; Without a caption next to it, a control needs a name for screen readers
AUI::ControlSetAccessibleName(field, "New task")
AUI::ControlSetAccessibleName(priority, "Priority")
AUI::ControlSetAccessibleName(tasks, "Tasks")

SetWindowCallback(@Callback(), 0)
BindEvent(#PB_Event_SizeWindow, @ResizeView(), 0)
AUI::ControlFocus(field)

Repeat
  Select WaitWindowEvent()
    Case AUI::#Event
      Select EventData()
        Case add
          text$ = Trim(AUI::ControlGetText(field))
          If text$
            AUI::ListAdd(tasks, AUI::ControlGetText(priority) + ": " + text$)
            AUI::ControlSetValue(tasks, AUI::ListCount(tasks) - 1) ; selects it and scrolls to it
            AUI::ControlSetText(field, "")
          EndIf
          AUI::ControlFocus(field)
        Case tasks
          Select EventType()
            Case AUI::#Event_Drag
              AUI::DragStart(tasks, AUI::#Drop_Private, Str(AUI::ControlGetValue(tasks)), AUI::#Drag_Move)
            Case AUI::#Event_Drop
              text$ = AUI::DropText()
              MoveTask(Val(text$), AUI::DropIndex())
          EndSelect
        Case up
          MoveTask(AUI::ControlGetValue(tasks), AUI::ControlGetValue(tasks) - 1)
        Case down
          MoveTask(AUI::ControlGetValue(tasks), AUI::ControlGetValue(tasks) + 2)
        Case more
          ShowMenu(more)
        Case remove
          AUI::ListRemove(tasks, AUI::ControlGetValue(tasks))
        Case clear
          AUI::ListClear(tasks)
        Case dark
          AUI::ControlSetValue(dark, 1 - AUI::ControlGetValue(dark))
          AUI::ThemeSet(AUI::ControlGetValue(dark))
          ShowTheme()
        Case view ; #Event_Theme: high contrast was turned on or off in Windows
          ShowTheme()
      EndSelect
      AUI::ControlSetText(count, Str(AUI::ListCount(tasks)) + " tasks")
    Case #PB_Event_CloseWindow
      Break
  EndSelect
ForEver

AUI::Shutdown()
