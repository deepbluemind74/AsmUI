; Files.pb - menu bar with submenus, plus a list with pictures and multiple selection.
; Run tools\Build.ps1 first.
;
; The files are made up, real ones can be dragged from Explorer into the list. Alt+F opens the File menu; in the list,
; Ctrl, Shift and Ctrl+A select several items.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI_Svg.pbi"

Global view, files, count, remove, all

; Already runs while the user is dragging the window border
Procedure ResizeView()
  AUI::ViewResize(view, 0, 0, WindowWidth(0), WindowHeight(0))
EndProcedure

Procedure ShowTheme()
  SetWindowColor(0, AUI::ThemeBackground())
  AUI::ThemeTitleBar(WindowID(0))
EndProcedure

; Shows at the bottom how many are selected and disables what is not possible right now
Procedure ShowCount()
  Protected selected = AUI::ListSelectedCount(files)
  AUI::ControlSetText(count, Str(selected) + " of " + Str(AUI::ListCount(files)) + " selected")
  AUI::ControlEnable(remove, Bool(selected > 0))
  AUI::ControlEnable(all, Bool(selected < AUI::ListCount(files)))
EndProcedure

Procedure AddFile(name$, picture)
  AUI::ListAdd(files, name$)
  AUI::ListSetPicture(files, AUI::ListCount(files) - 1, picture)
EndProcedure

; The user has dropped files from Explorer
Procedure TakeFiles(text, picture)
  Protected paths$ = AUI::DropText(), row = AUI::DropIndex(), i, path$, kind$
  For i = 1 To CountString(paths$, #LF$) + 1
    path$ = StringField(paths$, i, #LF$)
    kind$ = LCase(GetExtensionPart(path$))
    AUI::ListInsert(files, row, GetFilePart(path$))
    If FindString("png jpg jpeg gif bmp svg", kind$) And kind$ : AUI::ListSetPicture(files, row, picture) : Else : AUI::ListSetPicture(files, row, text) : EndIf
    row + 1
  Next
EndProcedure

; Going from back to front would work too, but this way every number is right immediately
Procedure RemoveSelected()
  Protected row = AUI::ListNextSelected(files, -1)
  While row >= 0
    AUI::ListRemove(files, row)
    row = AUI::ListNextSelected(files, row - 1)
  Wend
EndProcedure

Define main, bar, file, add, addText, addPicture, quit, edit, show, design, light, dark, system, text, picture, number

If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 480, 400, "Files", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget | #PB_Window_ScreenCentered)
WindowBounds(0, 320, 240, #PB_Ignore, #PB_Ignore)
view = AUI::ViewCreate(WindowID(0), 0, 0, 480, 400)

; currentColor takes on the text color, in the dark theme too
text = AUISvg::Parse("<svg viewBox='0 0 16 16'><path d='M3 1.5h7l3 3v10H3zM5.5 7h5M5.5 9.5h5M5.5 12h3' fill='none' stroke='currentColor'/></svg>")
picture = AUISvg::Parse("<svg viewBox='0 0 16 16'><rect x='1.5' y='2.5' width='13' height='11' rx='1' fill='none' stroke='currentColor'/><path d='M3 12l3.5-4 2.5 2.5 2-2 2.5 3.5z' fill='#2E8B57'/><circle cx='11' cy='6' r='1.3' fill='#E0A000'/></svg>")

; The & goes before the letter that opens the menu or chooses the item
bar = AUI::MenuBarCreate(view, 0, 0, 0, 0)
file = AUI::MenuAddSub(bar, "&File")
add = AUI::MenuAddSub(file, "&New")
addText = AUI::MenuAdd(add, "&Text")
addPicture = AUI::MenuAdd(add, "&Picture")
AUI::ControlSetPicture(addText, text)
AUI::ControlSetPicture(addPicture, picture)
AUI::MenuAdd(file, "")
quit = AUI::MenuAdd(file, "E&xit" + Chr(9) + "Alt+F4")
edit = AUI::MenuAddSub(bar, "&Edit")
all = AUI::MenuAdd(edit, "Select &all" + Chr(9) + "Ctrl+A")
remove = AUI::MenuAdd(edit, "&Remove" + Chr(9) + "Del")
show = AUI::MenuAddSub(bar, "&View")
design = AUI::MenuAddSub(show, "&Theme")
light = AUI::MenuAdd(design, "&Light")
dark = AUI::MenuAdd(design, "&Dark")
system = AUI::MenuAdd(design, "Same as &Windows")
AUI::ControlSetValue(light, 1)

files = AUI::ListCreate(view, 0, 0, 0, 0)
AUI::ListSetMultiSelect(files, #True)
AUI::ControlSetAccessibleName(files, "Files")
AUI::DropEnable(files, AUI::#Drop_Files)
AddFile("Shopping.txt", text)
AddFile("Garden.png", picture)
AddFile("Invoice March.txt", text)
AddFile("Invoice April.txt", text)
AddFile("Holiday.png", picture)
count = AUI::LabelCreate(view, 0, 0, 0, 0, "", 0)

main = AUI::ColumnCreate(view, 8)
AUI::LayoutAdd(main, bar, 32, 0)
AUI::LayoutAdd(main, files, 100, 1)
AUI::LayoutAdd(main, count, 28, 0)
AUI::LayoutFill(main, 0)

; The shortcut in the menu is only text, the program has to trigger it
AddKeyboardShortcut(0, #PB_Shortcut_Delete, 1)
ShowTheme() : ShowCount()
BindEvent(#PB_Event_SizeWindow, @ResizeView(), 0)
AUI::ControlFocus(files)

Repeat
  Select WaitWindowEvent()
    Case #PB_Event_Menu
      RemoveSelected() : ShowCount()
    Case AUI::#Event
      Select EventData()
        Case files
          If EventType() = AUI::#Event_Drop : TakeFiles(text, picture) : EndIf
        Case addText
          number + 1 : AddFile("New " + Str(number) + ".txt", text)
        Case addPicture
          number + 1 : AddFile("New " + Str(number) + ".png", picture)
        Case all
          AUI::ListSelect(files, -1, #True)
        Case remove
          RemoveSelected()
        Case light, dark, system
          AUI::ControlSetValue(light, Bool(EventData() = light))
          AUI::ControlSetValue(dark, Bool(EventData() = dark))
          AUI::ControlSetValue(system, Bool(EventData() = system))
          Select EventData()
            Case light : AUI::ThemeSet(AUI::#Theme_Light)
            Case dark : AUI::ThemeSet(AUI::#Theme_Dark)
            Case system : AUI::ThemeSet(AUI::#Theme_System)
          EndSelect
          ShowTheme()
        Case view ; #Event_Theme: Windows has changed the theme
          ShowTheme()
        Case quit
          Break
      EndSelect
      ShowCount()
    Case #PB_Event_CloseWindow
      Break
  EndSelect
ForEver

AUI::Shutdown()
