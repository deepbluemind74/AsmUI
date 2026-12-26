; Notes.pb - multi-line editor with a menu bar, loading and saving, plus a log.
; Run tools\Build.ps1 first.
;
; The log at the bottom is an editor too, but read-only and without word wrap. A file from Explorer opens when the
; user drags it into the editor; text from another program is inserted the same way.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI.pbi"

Global view, editor, journal, status

; Already runs while the user is dragging the window border
Procedure ResizeView()
  AUI::ViewResize(view, 0, 0, WindowWidth(0), WindowHeight(0))
EndProcedure

; The window and its title bar belong to the program, the views color themselves
Procedure ShowTheme()
  SetWindowColor(0, AUI::ThemeBackground())
  AUI::ThemeTitleBar(WindowID(0))
EndProcedure

; Appends a line. If the user has scrolled up in the log, it stays there
Procedure Report(text$)
  AUI::EditorAppend(journal, FormatDate("%hh:%ii:%ss  ", Date()) + text$ + #LF$)
EndProcedure

Procedure ShowStatus()
  Protected text$ = AUI::ControlGetText(editor)
  AUI::ControlSetText(status, Str(CountString(text$, #LF$) + 1) + " lines, " + Str(Len(text$)) + " characters")
EndProcedure

Procedure LoadText(name$)
  Protected format, text$
  If name$ = "" : ProcedureReturn : EndIf
  If ReadFile(0, name$)
    format = ReadStringFormat(0) ; without a byte order mark it is usually UTF-8
    If format = #PB_Ascii : format = #PB_UTF8 : EndIf
    text$ = ReadString(0, format | #PB_File_IgnoreEOL)
    CloseFile(0)
    If AUI::ControlSetText(editor, text$)
      Report("Opened: " + name$)
    Else
      Report("Too large: " + name$)
    EndIf
  Else
    Report("Not readable: " + name$)
  EndIf
  ShowStatus()
EndProcedure

Procedure SaveText(name$)
  If name$ = "" : ProcedureReturn : EndIf
  If GetExtensionPart(name$) = "" : name$ + ".txt" : EndIf
  If CreateFile(0, name$)
    ; In the editor a line break is one character, in Windows text files it is two
    WriteString(0, ReplaceString(AUI::ControlGetText(editor), #LF$, #CRLF$), #PB_UTF8)
    CloseFile(0)
    Report("Saved: " + name$)
  Else
    Report("Not saved: " + name$)
  EndIf
EndProcedure

Define main, bar, file, show, open, save, wrap, dark, label

If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 640, 480, "Notes", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget | #PB_Window_ScreenCentered)
WindowBounds(0, 320, 300, #PB_Ignore, #PB_Ignore)
view = AUI::ViewCreate(WindowID(0), 0, 0, 640, 480)

main = AUI::ColumnCreate(view, 8)
bar = AUI::MenuBarCreate(view, 0, 0, 0, 0)
file = AUI::MenuAddSub(bar, "&File")
open = AUI::MenuAdd(file, "&Open …")
save = AUI::MenuAdd(file, "Save &as …")
show = AUI::MenuAddSub(bar, "&View")
wrap = AUI::MenuAdd(show, "&Word wrap")
dark = AUI::MenuAdd(show, "&Dark theme")
AUI::ControlSetValue(wrap, 1)
AUI::LayoutAdd(main, bar, 32, 0)

editor = AUI::EditorCreate(view, 0, 0, 0, 0, "Write here." + #LF$ + #LF$ + "Ctrl+Tab inserts a tab character, Tab moves to the next control.")
AUI::LayoutAdd(main, editor, 100, 3)
status = AUI::LabelCreate(view, 0, 0, 0, 0, "", AUI::#Label_Right)
AUI::LayoutAdd(main, status, 20, 0)

label = AUI::LabelCreate(view, 0, 0, 0, 0, "Log", AUI::#Label_Left) ; also the name of the log for screen readers
AUI::LayoutAdd(main, label, 20, 0)
journal = AUI::EditorCreate(view, 0, 0, 0, 0, "")
AUI::TextFieldSetReadOnly(journal, #True)
AUI::EditorSetWrap(journal, #False)
AUI::LayoutAdd(main, journal, 60, 1)
AUI::LayoutFill(main, 12)

AUI::ControlSetAccessibleName(editor, "Note")
AUI::DropEnable(editor, AUI::#Drop_Text | AUI::#Drop_Files)
Report("Started")
ShowStatus()
BindEvent(#PB_Event_SizeWindow, @ResizeView(), 0)
AUI::ControlFocus(editor)

Repeat
  Select WaitWindowEvent()
    Case AUI::#Event
      Select EventData()
        Case editor
          If EventType() = AUI::#Event_Drop
            If AUI::DropFormat() = AUI::#Drop_Files
              LoadText(StringField(AUI::DropText(), 1, #LF$))
            Else
              AUI::TextFieldSelect(editor, AUI::DropIndex(), 0)
              AUI::TextFieldReplace(editor, AUI::DropText())
            EndIf
          EndIf
          ShowStatus()
        Case open
          LoadText(OpenFileRequester("Open", "", "Text (*.txt)|*.txt|All files|*.*", 0))
        Case save
          SaveText(SaveFileRequester("Save as", "Note.txt", "Text (*.txt)|*.txt|All files|*.*", 0))
        Case wrap
          AUI::ControlSetValue(wrap, 1 - AUI::ControlGetValue(wrap))
          AUI::EditorSetWrap(editor, AUI::ControlGetValue(wrap))
        Case dark
          AUI::ControlSetValue(dark, 1 - AUI::ControlGetValue(dark))
          AUI::ThemeSet(AUI::ControlGetValue(dark))
          ShowTheme()
        Case view ; #Event_Theme: high contrast was turned on or off in Windows
          ShowTheme()
      EndSelect
    Case #PB_Event_CloseWindow
      Break
  EndSelect
ForEver

AUI::Shutdown()
