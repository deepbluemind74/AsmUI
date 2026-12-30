; AlleControls.pb - jedes Control von AsmUI zum Ausprobieren, unten ein normales Gadget von PureBasic.
; Vorher tools\Build.ps1 ausführen.
;
; Tab und Umschalt+Tab wechseln das Control, Strg+Tab die Seite, Alt öffnet die Menüleiste. Welche Tasten es sonst gibt,
; steht in der Referenz unter „Tastatur“. Eigene Controls zeigt EigeneControls.pb, Diagramme zeigt Diagramme.pb.
EnableExplicit
XIncludeFile "../../build/AsmUI/AsmUI_Svg.pbi"

#W = 660 : #H = 440
Define view, bar, menu, light, dark, system, quit, tabs, page, status, group, popup, first, second
Define button, more, icon, check, switch, small, middle, large, slider, knob, progress
Define name, password, path, number, price, editor
Define list, table, combo, image, area, picture, i, text$
Define tabMenu, front, chosen, side

If AUI::Init() = 0 : MessageRequester("AsmUI", "Init: Fehler " + Str(AUI::LastError())) : End 1 : EndIf
OpenWindow(0, 0, 0, #W, #H, "AsmUI – alle Controls", #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
view = AUI::ViewCreate(WindowID(0), 0, 0, #W, 400)

AUI::AnimationEnable(#True) ; weiche Übergänge, wenn sie in Windows nicht abgeschaltet sind

; Menüleiste mit einem Untermenü
bar = AUI::MenuBarCreate(view, 0, 0, #W, 32)
menu = AUI::MenuAddSub(bar, "&Datei")
quit = AUI::MenuAdd(menu, "&Beenden" + Chr(9) + "Alt+F4")
menu = AUI::MenuAddSub(bar, "&Ansicht")
side = AUI::MenuAdd(menu, "&Reiter links")
menu = AUI::MenuAddSub(menu, "&Design")
light = AUI::MenuAdd(menu, "&Hell")
dark = AUI::MenuAdd(menu, "&Dunkel")
system = AUI::MenuAdd(menu, "&Wie in Windows")

tabs = AUI::TabsCreate(view, 12, 44, #W - 24, 316)
AUI::TabsSetMovable(tabs, #True)
AUI::TabsEnableMenu(tabs, #True)                         ; Rechtsklick, Menütaste und Umschalt+F10 auf einem Reiter
tabMenu = AUI::MenuCreate(view)
front = AUI::MenuAdd(tabMenu, "Ganz nach vorn")
status = AUI::LabelCreate(view, 20, 368, #W - 40, 24, "Noch nichts passiert", AUI::#Label_Center)
AUI::ControlSetAccessibleLive(status, AUI::#Live_Polite) ; ein Screenreader liest jede Änderung vor

; Erste Seite: Schalten und Regeln
page = AUI::TabsAdd(tabs, "Schalten")
picture = AUISvg::Parse("<svg viewBox='0 0 16 16'><path d='M2.5 8.5l4 4 7-9' fill='none' stroke='currentColor' stroke-width='2'/></svg>")
button = AUI::ButtonCreate(page, 12, 12, 150, 36, "Übernehmen")
AUI::ControlSetTooltip(button, "Jedes Control kann einen Tooltip haben.")
icon = AUI::ButtonCreate(page, 174, 12, 36, 36, "")
AUI::ControlSetPicture(icon, picture)
AUI::ControlSetAccessibleName(icon, "Bestätigen")        ; ohne Beschriftung braucht er einen Namen
more = AUI::ButtonCreate(page, 222, 12, 120, 36, "Menü …")
AUI::ControlEnable(AUI::ButtonCreate(page, 354, 12, 150, 36, "Gesperrt"), #False)
popup = AUI::MenuCreate(view)
first = AUI::MenuAdd(popup, "Erster Eintrag")
second = AUI::MenuAdd(popup, "Zweiter Eintrag")
check = AUI::CheckboxCreate(page, 12, 64, 220, 28, "Checkbox")
switch = AUI::SwitchCreate(page, 12, 96, 220, 28, "Schalter")
group = AUI::GroupCreate(page, 12, 136, 220, 124, "Größe")
small = AUI::OptionCreate(group, 12, 28, 190, 28, "Klein", 0)      ; 0 = neue Gruppe
middle = AUI::OptionCreate(group, 12, 58, 190, 28, "Mittel", small)
large = AUI::OptionCreate(group, 12, 88, 190, 28, "Groß", small)
AUI::ControlSetValue(middle, 1)
AUI::LabelCreate(page, 260, 64, 240, 24, "Slider", AUI::#Label_Left)
slider = AUI::SliderCreate(page, 260, 88, 240, 28, 0, 100)
AUI::LabelCreate(page, 260, 128, 240, 24, "Drehregler", AUI::#Label_Left)
knob = AUI::KnobCreate(page, 260, 152, 64, 64, 0, 100)
AUI::LabelCreate(page, 260, 224, 240, 24, "Fortschrittsbalken", AUI::#Label_Left)
progress = AUI::ProgressCreate(page, 260, 250, 240, 8, 0, 100)

; Zweite Seite: Eingeben. Ein Label unmittelbar davor gibt dem Feld auch seinen Namen für Screenreader
page = AUI::TabsAdd(tabs, "Eingeben")
AUI::LabelCreate(page, 12, 12, 80, 30, "Textfeld", AUI::#Label_Left)
name = AUI::TextFieldCreate(page, 100, 12, 160, 30, "")
AUI::LabelCreate(page, 276, 12, 80, 30, "Passwort", AUI::#Label_Left)
password = AUI::TextFieldCreate(page, 356, 12, 150, 30, "geheim")
AUI::TextFieldSetPassword(password, #True)
AUI::LabelCreate(page, 12, 50, 80, 30, "Nur lesen", AUI::#Label_Left)
path = AUI::TextFieldCreate(page, 100, 50, 160, 30, "C:\Bilder\Urlaub")
AUI::TextFieldSetReadOnly(path, #True)
AUI::LabelCreate(page, 276, 50, 80, 30, "Zahl", AUI::#Label_Left)
number = AUI::NumberFieldCreate(page, 356, 50, 70, 30, 0, 99)
price = AUI::NumberFieldCreate(page, 436, 50, 70, 30, 0, 9999)
AUI::ControlSetAccessibleName(price, "Kommazahl")
AUI::NumberFieldSetDecimals(price, 2)
AUI::NumberFieldSetStep(price, 25)
AUI::LabelCreate(page, 12, 88, 200, 24, "Editor", AUI::#Label_Left)
editor = AUI::EditorCreate(page, 12, 114, 494, 146, "Mehrere Zeilen, mit Umbruch, Rückgängig und Kontextmenü." + #LF$ + "Strg+Tab wechselt hier die Seite.")

; Dritte Seite: Auswählen
page = AUI::TabsAdd(tabs, "Auswählen")
AUI::LabelCreate(page, 12, 8, 150, 24, "Liste", AUI::#Label_Left)
list = AUI::ListCreate(page, 12, 34, 150, 226)
For i = 1 To 100000 : AUI::ListAdd(list, "Eintrag " + Str(i)) : Next
AUI::LabelCreate(page, 176, 8, 330, 24, "Tabelle", AUI::#Label_Left)
table = AUI::TableCreate(page, 176, 34, 330, 170)
AUI::TableAddColumn(table, "Werkzeug", 170, AUI::#Column_Left)
AUI::TableAddColumn(table, "Preis", 100, AUI::#Column_Right | AUI::#Column_Number)
AUI::ListAdd(table, "Hammer" + #LF$ + "12,50")
AUI::ListAdd(table, "Zange" + #LF$ + "9,80")
AUI::ListAdd(table, "Bohrmaschine" + #LF$ + "129,00")
AUI::LabelCreate(page, 176, 230, 80, 30, "ComboBox", AUI::#Label_Left)
combo = AUI::ComboCreate(page, 266, 230, 240, 30)
AUI::ListAdd(combo, "Abholen") : AUI::ListAdd(combo, "Liefern") : AUI::ControlSetValue(combo, 0)

; Vierte Seite: Bild und Scrollbereich
page = AUI::TabsAdd(tabs, "Zeigen")
AUI::LabelCreate(page, 12, 8, 200, 24, "Bild aus SVG", AUI::#Label_Left)
image = AUI::ImageCreate(page, 12, 34, 120, 120, picture)
AUI::ControlSetAccessibleName(image, "Haken")
AUI::ObjectFree(picture)                                 ; Button und Bild zeigen es weiter
AUI::LabelCreate(page, 176, 8, 330, 24, "Scrollbereich", AUI::#Label_Left)
area = AUI::ScrollAreaCreate(page, 176, 34, 330, 226)
For i = 0 To 19 : AUI::CheckboxCreate(area, 0, i * 32, 300, 28, "Zeile " + Str(i + 1)) : Next

ButtonGadget(0, 20, 406, #W - 40, 26, "Ein Gadget von PureBasic")

Repeat
  Select WaitWindowEvent()
    Case AUI::#Event
      text$ = ""
      If EventType() = AUI::#Event_Move ; der Benutzer hat einen Reiter verschoben
        text$ = AUI::ControlGetText(EventData()) + " steht jetzt an Stelle " + Str(AUI::TabsGetIndex(EventData()) + 1)
      EndIf
      If EventType() = AUI::#Event_Menu ; er will ein Kontextmenü für einen Reiter
        chosen = EventData()
        AUI::MenuShow(tabMenu, chosen)
      EndIf
      Select EventData()
        Case quit : Break
        Case front : AUI::TabsMove(chosen, 0) : text$ = AUI::ControlGetText(chosen) + " steht jetzt ganz vorn"
        Case side ; Reiter links untereinander oder oben, das Häkchen zeigt es
          AUI::ControlSetValue(side, 1 - AUI::ControlGetValue(side))
          AUI::TabsSetVertical(tabs, AUI::ControlGetValue(side))
        Case light, dark, system
          AUI::ThemeSet(Bool(EventData() = dark) * AUI::#Theme_Dark + Bool(EventData() = system) * AUI::#Theme_System)
          SetWindowColor(0, AUI::ThemeBackground()) : AUI::ThemeTitleBar(WindowID(0))
        Case view ; #Event_Theme: in Windows änderten sich die Farben
          SetWindowColor(0, AUI::ThemeBackground()) : AUI::ThemeTitleBar(WindowID(0))
        Case more : AUI::MenuShow(popup, more)
        Case button, icon : text$ = "Button betätigt"
        Case first, second : text$ = AUI::ControlGetText(EventData()) + " gewählt"
        Case check, switch : text$ = AUI::ControlGetText(EventData()) + StringField(" aus| an", AUI::ControlGetValue(EventData()) + 1, "|")
        Case small, middle, large : text$ = "Größe: " + AUI::ControlGetText(EventData())
        Case slider, knob
          i = AUI::ControlGetValue(EventData())
          AUI::ControlSetValue(slider, i) : AUI::ControlSetValue(knob, i) : AUI::ControlSetValue(progress, i)
          text$ = Str(i) + " %"
        Case name, password, editor : text$ = Str(Len(AUI::ControlGetText(EventData()))) + " Zeichen"
        Case number : text$ = "Zahl: " + Str(AUI::ControlGetValue(number))
        Case price : text$ = "Kommazahl: " + StrF(AUI::ControlGetValue(price) / 100.0, 2)
        Case list, combo : text$ = "Gewählt: " + AUI::ControlGetText(EventData())
        Case table
          If EventType() = AUI::#Event_Sort
            text$ = "Sortiert nach Spalte " + Str(AUI::TableSortedBy(table) + 1)
          Else
            text$ = AUI::ControlGetText(table) + " kostet " + AUI::TableGetText(table, AUI::ControlGetValue(table), 1)
          EndIf
      EndSelect
      If text$ : AUI::ControlSetText(status, text$) : EndIf
    Case #PB_Event_Gadget
      AUI::ControlSetText(status, "Das war das Gadget")
    Case #PB_Event_CloseWindow
      Break
  EndSelect
ForEver
AUI::Shutdown()
