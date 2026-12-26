; Dateien.pb - Menüleiste mit Untermenüs, dazu eine Liste mit Bildern und Mehrfachauswahl.
; Vorher tools\Build.ps1 ausführen.
;
; Die Dateien sind erfunden, echte lassen sich aus dem Explorer in die Liste ziehen. Alt+D öffnet das Menü Datei, in der Liste wählen Strg, Umschalt und Strg+A
; mehrere Einträge.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI_Svg.pbi"

Global view, files, count, remove, all

; Läuft schon, während der Benutzer am Fensterrand zieht
Procedure ResizeView()
  AUI::ViewResize(view, 0, 0, WindowWidth(0), WindowHeight(0))
EndProcedure

Procedure ShowTheme()
  SetWindowColor(0, AUI::ThemeBackground())
  AUI::ThemeTitleBar(WindowID(0))
EndProcedure

; Sagt unten, wie viele gewählt sind, und sperrt, was gerade nicht geht
Procedure ShowCount()
  Protected selected = AUI::ListSelectedCount(files)
  AUI::ControlSetText(count, Str(selected) + " von " + Str(AUI::ListCount(files)) + " gewählt")
  AUI::ControlEnable(remove, Bool(selected > 0))
  AUI::ControlEnable(all, Bool(selected < AUI::ListCount(files)))
EndProcedure

Procedure AddFile(name$, picture)
  AUI::ListAdd(files, name$)
  AUI::ListSetPicture(files, AUI::ListCount(files) - 1, picture)
EndProcedure

; Der Benutzer hat Dateien aus dem Explorer abgelegt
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

; Von hinten nach vorn wäre auch möglich, so stimmt aber jede Nummer sofort
Procedure RemoveSelected()
  Protected row = AUI::ListNextSelected(files, -1)
  While row >= 0
    AUI::ListRemove(files, row)
    row = AUI::ListNextSelected(files, row - 1)
  Wend
EndProcedure

Define main, bar, file, add, addText, addPicture, quit, edit, show, design, light, dark, system, text, picture, number

If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 480, 400, "Dateien", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget | #PB_Window_ScreenCentered)
WindowBounds(0, 320, 240, #PB_Ignore, #PB_Ignore)
view = AUI::ViewCreate(WindowID(0), 0, 0, 480, 400)

; currentColor nimmt die Farbe der Schrift an, auch im dunklen Design
text = AUISvg::Parse("<svg viewBox='0 0 16 16'><path d='M3 1.5h7l3 3v10H3zM5.5 7h5M5.5 9.5h5M5.5 12h3' fill='none' stroke='currentColor'/></svg>")
picture = AUISvg::Parse("<svg viewBox='0 0 16 16'><rect x='1.5' y='2.5' width='13' height='11' rx='1' fill='none' stroke='currentColor'/><path d='M3 12l3.5-4 2.5 2.5 2-2 2.5 3.5z' fill='#2E8B57'/><circle cx='11' cy='6' r='1.3' fill='#E0A000'/></svg>")

; Das & steht vor dem Buchstaben, der das Menü öffnet oder den Eintrag wählt
bar = AUI::MenuBarCreate(view, 0, 0, 0, 0)
file = AUI::MenuAddSub(bar, "&Datei")
add = AUI::MenuAddSub(file, "&Neu")
addText = AUI::MenuAdd(add, "&Text")
addPicture = AUI::MenuAdd(add, "&Bild")
AUI::ControlSetPicture(addText, text)
AUI::ControlSetPicture(addPicture, picture)
AUI::MenuAdd(file, "")
quit = AUI::MenuAdd(file, "&Beenden" + Chr(9) + "Alt+F4")
edit = AUI::MenuAddSub(bar, "&Bearbeiten")
all = AUI::MenuAdd(edit, "&Alle auswählen" + Chr(9) + "Strg+A")
remove = AUI::MenuAdd(edit, "&Entfernen" + Chr(9) + "Entf")
show = AUI::MenuAddSub(bar, "&Ansicht")
design = AUI::MenuAddSub(show, "&Design")
light = AUI::MenuAdd(design, "&Hell")
dark = AUI::MenuAdd(design, "D&unkel")
system = AUI::MenuAdd(design, "Wie &Windows")
AUI::ControlSetValue(light, 1)

files = AUI::ListCreate(view, 0, 0, 0, 0)
AUI::ListSetMultiSelect(files, #True)
AUI::ControlSetAccessibleName(files, "Dateien")
AUI::DropEnable(files, AUI::#Drop_Files)
AddFile("Einkauf.txt", text)
AddFile("Garten.png", picture)
AddFile("Rechnung März.txt", text)
AddFile("Rechnung April.txt", text)
AddFile("Urlaub.png", picture)
count = AUI::LabelCreate(view, 0, 0, 0, 0, "", 0)

main = AUI::ColumnCreate(view, 8)
AUI::LayoutAdd(main, bar, 32, 0)
AUI::LayoutAdd(main, files, 100, 1)
AUI::LayoutAdd(main, count, 28, 0)
AUI::LayoutFill(main, 0)

; Das Kürzel im Menü ist nur Text, auslösen muss es das Programm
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
          number + 1 : AddFile("Neu " + Str(number) + ".txt", text)
        Case addPicture
          number + 1 : AddFile("Neu " + Str(number) + ".png", picture)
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
        Case view ; #Event_Theme: Windows hat das Design gewechselt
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
