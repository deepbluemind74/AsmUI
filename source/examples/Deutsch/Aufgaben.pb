; Aufgaben.pb - Liste, ComboBox, Menü und Tooltip. Vorher tools\Build.ps1 ausführen.
;
; Das Menü öffnet der Button unten oder ein Rechtsklick auf die Liste. Die Reihenfolge ändert der Benutzer mit der Maus,
; also mit Drag-and-drop innerhalb der Liste, oder mit dem Menü.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI.pbi"

Global view, tasks, menu, remove, clear, up, down

; Läuft schon, während der Benutzer am Fensterrand zieht
Procedure ResizeView()
  AUI::ViewResize(view, 0, 0, WindowWidth(0), WindowHeight(0))
EndProcedure

; Fenster und Titelleiste gehören dem Programm, die Views färben sich selbst
Procedure ShowTheme()
  SetWindowColor(0, AUI::ThemeBackground())
  AUI::ThemeTitleBar(WindowID(0))
EndProcedure

; Zeigt nur an, was gerade geht. control = 0: an der Maus
Procedure ShowMenu(control)
  AUI::ControlEnable(remove, Bool(AUI::ControlGetValue(tasks) >= 0))
  AUI::ControlEnable(up, Bool(AUI::ControlGetValue(tasks) > 0))
  AUI::ControlEnable(down, Bool(AUI::ControlGetValue(tasks) >= 0 And AUI::ControlGetValue(tasks) < AUI::ListCount(tasks) - 1))
  AUI::ControlEnable(clear, Bool(AUI::ListCount(tasks) > 0))
  AUI::MenuShow(menu, control)
EndProcedure

; Stellt eine Aufgabe vor eine andere, before = Zahl der Aufgaben: ans Ende
Procedure MoveTask(row, before)
  AUI::ListInsert(tasks, before, AUI::ListGetText(tasks, row))
  If before <= row : row + 1 : Else : before - 1 : EndIf ; das Einfügen und das Entfernen verschieben die Nummern
  AUI::ListRemove(tasks, row)
  AUI::ControlSetValue(tasks, before)
EndProcedure

; Einen Rechtsklick und die Menütaste meldet die View ihrem Fenster, wenn kein Textfeld sie braucht
Procedure Callback(window, message, wParam, lParam)
  If message = #WM_CONTEXTMENU
    If lParam = -1 : ShowMenu(tasks) : Else : ShowMenu(0) : EndIf
    ProcedureReturn 0
  EndIf
  ProcedureReturn #PB_ProcessPureBasicEvents
EndProcedure

Define main, top, bottom, field, priority, add, more, dark, count, text$

If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 480, 400, "Aufgaben", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget | #PB_Window_ScreenCentered)
WindowBounds(0, 420, 240, #PB_Ignore, #PB_Ignore)
view = AUI::ViewCreate(WindowID(0), 0, 0, 480, 400)

; Oben: neue Aufgabe mit Wichtigkeit
main = AUI::ColumnCreate(view, 12)
top = AUI::RowCreate(view, 10)
field = AUI::TextFieldCreate(view, 0, 0, 0, 0, "")
AUI::LayoutAdd(top, field, 100, 1)
priority = AUI::ComboCreate(view, 0, 0, 0, 0)
AUI::ListAdd(priority, "Wichtig")
AUI::ListAdd(priority, "Normal")
AUI::ListAdd(priority, "Irgendwann")
AUI::ControlSetValue(priority, 1)
AUI::LayoutAdd(top, priority, 130, 0)
add = AUI::ButtonCreate(view, 0, 0, 0, 0, "Hinzufügen")
AUI::LayoutAdd(top, add, 110, 0)
AUI::LayoutAdd(main, top, 34, 0)

; Mitte: die Liste bekommt den ganzen übrigen Platz
tasks = AUI::ListCreate(view, 0, 0, 0, 0)
AUI::ListAdd(tasks, "Wichtig: Steuererklärung abgeben")
AUI::ListAdd(tasks, "Normal: Fahrrad reparieren")
AUI::ListAdd(tasks, "Irgendwann: Keller aufräumen")
AUI::LayoutAdd(main, tasks, 100, 1)

bottom = AUI::RowCreate(view, 10)
more = AUI::ButtonCreate(view, 0, 0, 0, 0, "Menü")
AUI::LayoutAdd(bottom, more, 100, 0)
count = AUI::LabelCreate(view, 0, 0, 0, 0, "3 Aufgaben", AUI::#Label_Right)
AUI::LayoutAdd(bottom, count, 100, 1)
AUI::LayoutAdd(main, bottom, 34, 0)
AUI::LayoutFill(main, 16)

; Ein Menü entsteht einmal und lässt sich beliebig oft öffnen
menu = AUI::MenuCreate(view)
remove = AUI::MenuAdd(menu, "Erledigt")
up = AUI::MenuAdd(menu, "Nach oben")
down = AUI::MenuAdd(menu, "Nach unten")
clear = AUI::MenuAdd(menu, "Alle entfernen")
AUI::MenuAdd(menu, "")
dark = AUI::MenuAdd(menu, "Dunkles Design")

; Die Nummer der Aufgabe geht nur dieses Programm etwas an
AUI::DragEnable(tasks, #True)
AUI::DropEnable(tasks, AUI::#Drop_Private)

AUI::ControlSetTooltip(add, "Hängt die Aufgabe unten an die Liste an")
AUI::ControlSetTooltip(priority, "Wie wichtig ist die neue Aufgabe?")
AUI::ControlSetTooltip(clear, "Entfernt auch, was noch nicht erledigt ist") ; geht auch im Menü

; Ohne Beschriftung daneben braucht ein Control einen Namen für Screenreader
AUI::ControlSetAccessibleName(field, "Neue Aufgabe")
AUI::ControlSetAccessibleName(priority, "Wichtigkeit")
AUI::ControlSetAccessibleName(tasks, "Aufgaben")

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
            AUI::ControlSetValue(tasks, AUI::ListCount(tasks) - 1) ; wählt sie und scrollt hin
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
        Case view ; #Event_Theme: der hohe Kontrast von Windows ging an oder aus
          ShowTheme()
      EndSelect
      AUI::ControlSetText(count, Str(AUI::ListCount(tasks)) + " Aufgaben")
    Case #PB_Event_CloseWindow
      Break
  EndSelect
ForEver

AUI::Shutdown()
