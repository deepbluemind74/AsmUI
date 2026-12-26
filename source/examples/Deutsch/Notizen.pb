; Notizen.pb - mehrzeiliger Editor mit Menüleiste, Laden und Speichern, dazu ein Protokoll. Vorher tools\Build.ps1 ausführen.
;
; Das Protokoll unten ist auch ein Editor, nur ohne Umbruch und nicht änderbar. Eine Datei aus dem Explorer öffnet sich,
; wenn der Benutzer sie in den Editor zieht; Text aus einem anderen Programm fügt er so ein.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI.pbi"

Global view, editor, journal, status

; Läuft schon, während der Benutzer am Fensterrand zieht
Procedure ResizeView()
  AUI::ViewResize(view, 0, 0, WindowWidth(0), WindowHeight(0))
EndProcedure

; Fenster und Titelleiste gehören dem Programm, die Views färben sich selbst
Procedure ShowTheme()
  SetWindowColor(0, AUI::ThemeBackground())
  AUI::ThemeTitleBar(WindowID(0))
EndProcedure

; Hängt eine Zeile an. Wer im Protokoll nach oben gescrollt hat, bleibt dort
Procedure Report(text$)
  AUI::EditorAppend(journal, FormatDate("%hh:%ii:%ss  ", Date()) + text$ + #LF$)
EndProcedure

Procedure ShowStatus()
  Protected text$ = AUI::ControlGetText(editor)
  AUI::ControlSetText(status, Str(CountString(text$, #LF$) + 1) + " Zeilen, " + Str(Len(text$)) + " Zeichen")
EndProcedure

Procedure LoadText(name$)
  Protected format, text$
  If name$ = "" : ProcedureReturn : EndIf
  If ReadFile(0, name$)
    format = ReadStringFormat(0) ; ohne Kennung am Anfang ist es meistens UTF-8
    If format = #PB_Ascii : format = #PB_UTF8 : EndIf
    text$ = ReadString(0, format | #PB_File_IgnoreEOL)
    CloseFile(0)
    If AUI::ControlSetText(editor, text$)
      Report("Geöffnet: " + name$)
    Else
      Report("Zu groß: " + name$)
    EndIf
  Else
    Report("Nicht lesbar: " + name$)
  EndIf
  ShowStatus()
EndProcedure

Procedure SaveText(name$)
  If name$ = "" : ProcedureReturn : EndIf
  If GetExtensionPart(name$) = "" : name$ + ".txt" : EndIf
  If CreateFile(0, name$)
    ; Im Editor ist ein Umbruch ein Zeichen, in Textdateien sind es unter Windows zwei
    WriteString(0, ReplaceString(AUI::ControlGetText(editor), #LF$, #CRLF$), #PB_UTF8)
    CloseFile(0)
    Report("Gespeichert: " + name$)
  Else
    Report("Nicht gespeichert: " + name$)
  EndIf
EndProcedure

Define main, bar, file, show, open, save, wrap, dark, label

If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 640, 480, "Notizen", #PB_Window_SystemMenu | #PB_Window_SizeGadget | #PB_Window_MaximizeGadget | #PB_Window_ScreenCentered)
WindowBounds(0, 320, 300, #PB_Ignore, #PB_Ignore)
view = AUI::ViewCreate(WindowID(0), 0, 0, 640, 480)

main = AUI::ColumnCreate(view, 8)
bar = AUI::MenuBarCreate(view, 0, 0, 0, 0)
file = AUI::MenuAddSub(bar, "&Datei")
open = AUI::MenuAdd(file, "Ö&ffnen …")
save = AUI::MenuAdd(file, "&Speichern unter …")
show = AUI::MenuAddSub(bar, "&Ansicht")
wrap = AUI::MenuAdd(show, "&Zeilenumbruch")
dark = AUI::MenuAdd(show, "&Dunkles Design")
AUI::ControlSetValue(wrap, 1)
AUI::LayoutAdd(main, bar, 32, 0)

editor = AUI::EditorCreate(view, 0, 0, 0, 0, "Hier schreiben." + #LF$ + #LF$ + "Strg+Tab fügt einen Tabulator ein, Tab wechselt zum nächsten Control.")
AUI::LayoutAdd(main, editor, 100, 3)
status = AUI::LabelCreate(view, 0, 0, 0, 0, "", AUI::#Label_Right)
AUI::LayoutAdd(main, status, 20, 0)

label = AUI::LabelCreate(view, 0, 0, 0, 0, "Protokoll", AUI::#Label_Left) ; zugleich der Name des Protokolls für Screenreader
AUI::LayoutAdd(main, label, 20, 0)
journal = AUI::EditorCreate(view, 0, 0, 0, 0, "")
AUI::TextFieldSetReadOnly(journal, #True)
AUI::EditorSetWrap(journal, #False)
AUI::LayoutAdd(main, journal, 60, 1)
AUI::LayoutFill(main, 12)

AUI::ControlSetAccessibleName(editor, "Notiz")
AUI::DropEnable(editor, AUI::#Drop_Text | AUI::#Drop_Files)
Report("Gestartet")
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
          LoadText(OpenFileRequester("Öffnen", "", "Text (*.txt)|*.txt|Alle Dateien|*.*", 0))
        Case save
          SaveText(SaveFileRequester("Speichern unter", "Notiz.txt", "Text (*.txt)|*.txt|Alle Dateien|*.*", 0))
        Case wrap
          AUI::ControlSetValue(wrap, 1 - AUI::ControlGetValue(wrap))
          AUI::EditorSetWrap(editor, AUI::ControlGetValue(wrap))
        Case dark
          AUI::ControlSetValue(dark, 1 - AUI::ControlGetValue(dark))
          AUI::ThemeSet(AUI::ControlGetValue(dark))
          ShowTheme()
        Case view ; #Event_Theme: der hohe Kontrast von Windows ging an oder aus
          ShowTheme()
      EndSelect
    Case #PB_Event_CloseWindow
      Break
  EndSelect
ForEver

AUI::Shutdown()
