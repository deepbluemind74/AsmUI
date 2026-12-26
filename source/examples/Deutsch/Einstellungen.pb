; Einstellungen.pb - Scrollbereich mit Zeilen und Spalten, Design und Akzentfarbe. Vorher tools\Build.ps1 ausführen.
;
; Titel und Buttons stehen fest, dazwischen scrollt eine lange Seite: mit Mausrad, Leiste oder Tab.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI.pbi"

Global view, area, page

; Läuft schon, während der Benutzer am Fensterrand zieht
Procedure ResizeView()
  AUI::ViewResize(view, 0, 0, WindowWidth(0), WindowHeight(0))
EndProcedure

; Eine Überschrift. Alles auf der Seite entsteht in area statt in view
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

; Eine Auswahl, items$ trennt die Einträge mit |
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

; Fenster und Titelleiste gehören dem Programm, die Views färben sich selbst
Procedure ShowTheme()
  SetWindowColor(0, AUI::ThemeBackground())
  AUI::ThemeTitleBar(WindowID(0))
EndProcedure

; In beiden Designs dieselbe Akzentfarbe: 0 = die von AsmUI, 1 = die von Windows, sonst eine eigene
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
OpenWindow(0, 0, 0, 440, 420, "Einstellungen", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget | #PB_Window_ScreenCentered)
WindowBounds(0, 340, 260, #PB_Ignore, #PB_Ignore)
view = AUI::ViewCreate(WindowID(0), 0, 0, 440, 420)

; Außen: der Scrollbereich bekommt den ganzen Platz, den die Buttons übrig lassen
main = AUI::ColumnCreate(view, 12)
area = AUI::ScrollAreaCreate(view, 0, 0, 0, 0)
AUI::LayoutAdd(main, area, 100, 1)
buttons = AUI::RowCreate(view, 10)
top = AUI::ButtonCreate(view, 0, 0, 0, 0, "Zum Anfang")
AUI::LayoutAdd(buttons, top, 120, 0)
AUI::LayoutSpace(buttons, 0, 1)
cancel = AUI::ButtonCreate(view, 0, 0, 0, 0, "Schließen")
AUI::LayoutAdd(buttons, cancel, 120, 0)
AUI::LayoutAdd(main, buttons, 34, 0)

; Innen: die Seite. Ist sie höher als der Bereich, erscheint die Bildlaufleiste
page = AUI::ColumnCreate(area, 6)
AddTitle("Darstellung")
theme = AddCombo("Design", "Hell|Dunkel|Wie Windows", AUI::#Theme_System) ; die Reihenfolge der Werte von ThemeSet()
accent = AddCombo("Akzentfarbe", "Blau|Wie Windows|Grün|Violett", 0)
AddSwitch("Große Symbole", 1)
AddSwitch("Seitenleiste anzeigen", 1)
AddTitle("Konto")
AddField("Name", "")
AddField("E-Mail", "")
AddTitle("Benachrichtigungen")
AddSwitch("Neue Nachrichten", 1)
AddSwitch("Termine", 1)
AddSwitch("Neue Versionen", 0)
AddTitle("Ordner")
For i = 1 To 8 : AddField("Ordner " + Str(i), "D:\Daten\" + Str(i)) : Next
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
        Case view ; #Event_Theme: in Windows änderte sich das Design, die Akzentfarbe oder der hohe Kontrast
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
