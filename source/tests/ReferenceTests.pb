; ReferenceTests.pb - führt jedes Beispiel aus der Referenz aus
;
; Der Rumpf jeder Prozedur AUI_…, AUISvg_… und AUIChart_… ist das Beispiel zu dieser Funktion: tools\Build.ps1 setzt
; ihn in build\AsmUI\Referenz.md ein. Was ein Beispiel voraussetzt, bekommt die Prozedur als Parameter. Variablen sind
; darin nicht vereinbart, das erklärt die Referenz einmal am Anfang.

CompilerIf Not Defined(GUARD, #PB_Constant)
  #GUARD = 1
CompilerEndIf
XIncludeFile "Test.pbi"
XIncludeFile "../build/guard/AsmUI.pbi" : XIncludeFile "../build/guard/AsmUI_Svg.pbi" : XIncludeFile "../build/guard/AsmUI_Chart.pbi"
XIncludeFile "Window.pbi"
XIncludeFile "Uia.pbi"

Global view, Dim lied.s(99), anzahl

DisableExplicit
IncludePath "../examples/Deutsch" ; dort liegt formular.svg für IncludeBinary

; --- Framework ---

Procedure AUI_Init()
  If AUI::Init() = 0
    MessageRequester("Fehler", "AsmUI startet nicht, Fehlercode " + Str(AUI::LastError()))
    End 1
  EndIf
EndProcedure

Procedure AUI_Shutdown()
  If AUI::Shutdown() > 0
    Debug "AsmUI hat nicht alles freigegeben."     ; das wäre ein Fehler in AsmUI
  EndIf
EndProcedure

Procedure AUI_LastError()
  If AUI::ButtonCreate(view, 20, 20, 150, 40, "Übernehmen") = 0
    Select AUI::LastError()
      Case AUI::#ErrorCode_InvalidHandle : Debug "Diese View gibt es nicht."
      Case AUI::#ErrorCode_OutOfMemory   : Debug "Der Speicher reicht nicht."
    EndSelect
  EndIf
EndProcedure

Procedure AUI_Version()
  If AUI::Version() <> AUI::#Version
    MessageRequester("Fehler", "AsmUI.pbi und asmui.obj passen nicht zusammen.")
  EndIf
EndProcedure

; --- View ---

Procedure AUI_ViewCreate(view)
  view = AUI::ViewCreate(WindowID(0), 0, 0, WindowWidth(0), WindowHeight(0))   ; das ganze Fenster
  kopf = AUI::ViewCreate(GadgetID(1), 0, 0, 200, 40)                           ; oder in einem ContainerGadget
EndProcedure

Procedure AUI_ViewResize()
  ; in einer Prozedur, die BindEvent(#PB_Event_SizeWindow, …) aufruft
  AUI::ViewResize(view, 0, 0, WindowWidth(0), WindowHeight(0))
EndProcedure

Procedure AUI_ViewSetZoom()
  AUI::ViewSetZoom(view, 125)                      ; alles in der View um ein Viertel größer, auch die Schrift
EndProcedure

Procedure AUI_ViewGetZoom()
  AUI::ViewSetZoom(view, AUI::ViewGetZoom(view) - 25) ; eine Stufe kleiner, zum Beispiel für Strg und Minus
EndProcedure

Procedure AUI_ViewEnableZoom()
  AUI::ViewEnableZoom(view, #True)                 ; Strg+Mausrad vergrößert und verkleinert

  ; in der Hauptschleife
  If EventType() = AUI::#Event_Zoom And EventData() = view
    Debug AUI::ViewGetZoom(view)                   ; jetzt anordnen, was nicht in einem Layout liegt
  EndIf
EndProcedure

Procedure AUI_ViewGetFocus(anzeige)
  ; in einer Prozedur, die ein Timer alle 50 ms aufruft, fokus ist global
  If AUI::ViewGetFocus(view) <> fokus
    fokus = AUI::ViewGetFocus(view)
    AUI::CustomRedraw(anzeige)                     ; Farbe des eigenen Rahmens
  EndIf
EndProcedure

Procedure AUI_ViewEnableFocus(status)
  AUI::ViewEnableFocus(view, #True)

  ; in der Hauptschleife
  If EventType() = AUI::#Event_Focus
    Select EventData()                             ; Hilfe zu dem Control, in dem er jetzt ist
      Case name   : AUI::ControlSetText(status, "Vor- und Nachname")
      Case button : AUI::ControlSetText(status, "Speichert die Eingaben")
    EndSelect
  EndIf
EndProcedure

Procedure AUI_ViewEnableLeave(status)
  AUI::ViewEnableLeave(view, #True)

  ; in der Hauptschleife
  If EventType() = AUI::#Event_Leave And EventData() = name
    If Trim(AUI::ControlGetText(name)) = ""
      AUI::ControlSetText(status, "Der Name fehlt noch.")
    Else
      AUI::ControlSetText(status, "")
    EndIf
  EndIf
EndProcedure

Procedure AUI_ViewEnableSubmit()
  AUI::ViewEnableSubmit(view, #True)

  ; in der Hauptschleife
  If EventType() = AUI::#Event_Submit And EventData() = name
    Debug AUI::ControlGetText(name)                ; dasselbe wie ein Klick auf den Button daneben
  EndIf
EndProcedure

Procedure AUI_ViewWindow()
  GetClientRect_(AUI::ViewWindow(view), @innen.RECT)
  Debug innen\right                                ; Breite in echten Pixeln, bei 150 % also mehr als in ViewCreate
EndProcedure

Procedure AUI_ObjectFree()
  hinweis = AUI::LabelCreate(view, 20, 20, 200, 24, "Nur kurz zu sehen", AUI::#Label_Left)
  AUI::ObjectFree(hinweis)
EndProcedure

; --- Controls anlegen ---

Procedure AUI_LabelCreate()
  AUI::LabelCreate(view, 20, 20, 100, 30, "Name", AUI::#Label_Right)
  AUI::LabelCreate(view, 20, 60, 300, 60, "Ein längerer Text, der über mehrere Zeilen läuft.", AUI::#Label_Left | AUI::#Label_Wrap)
EndProcedure

Procedure AUI_ButtonCreate()
  speichern = AUI::ButtonCreate(view, 20, 20, 150, 40, "Speichern")

  ; in der Ereignisschleife
  If event = AUI::#Event And EventType() = AUI::#Event_Click And EventData() = speichern
    Debug "Der Benutzer will speichern."
  EndIf
EndProcedure

Procedure AUI_ImageCreate()
  logo = AUISvg::Load("logo.svg")
  AUI::ImageCreate(view, 20, 20, 64, 64, logo)
  AUI::ObjectFree(logo)                            ; das Control zeigt es weiter
EndProcedure

Procedure AUI_CheckboxCreate()
  start = AUI::CheckboxCreate(view, 20, 20, 250, 28, "Beim Start öffnen")
  AUI::ControlSetValue(start, 1)                   ; mit Haken

  ; in der Ereignisschleife
  If event = AUI::#Event And EventType() = AUI::#Event_Change And EventData() = start
    Debug AUI::ControlGetValue(start)              ; 1 oder 0
  EndIf
EndProcedure

Procedure AUI_OptionCreate()
  klein = AUI::OptionCreate(view, 20, 20, 150, 28, "Klein", 0)       ; beginnt eine Gruppe
  gross = AUI::OptionCreate(view, 20, 50, 150, 28, "Groß", klein)    ; gehört dazu
  AUI::ControlSetValue(gross, 1)
EndProcedure

Procedure AUI_SwitchCreate()
  ton = AUI::SwitchCreate(view, 20, 20, 200, 28, "Ton")
  AUI::ControlSetValue(ton, 1)                     ; eingeschaltet
EndProcedure

Procedure AUI_SliderCreate()
  helligkeit = AUI::SliderCreate(view, 20, 20, 200, 28, 0, 100)
  AUI::ControlSetValue(helligkeit, 80)
EndProcedure

Procedure AUI_KnobCreate()
  lautstaerke = AUI::KnobCreate(view, 20, 20, 60, 60, 0, 127)
  AUI::ControlSetValue(lautstaerke, 64)
EndProcedure

Procedure AUI_ProgressCreate()
  balken = AUI::ProgressCreate(view, 20, 20, 200, 8, 0, 500)
  AUI::ControlSetValue(balken, 125)                ; ein Viertel ist geschafft
EndProcedure

Procedure AUI_TextFieldCreate()
  AUI::LabelCreate(view, 20, 20, 60, 30, "Name", AUI::#Label_Left)   ; benennt das Feld auch für Screenreader
  name = AUI::TextFieldCreate(view, 90, 20, 200, 30, "")
EndProcedure

Procedure AUI_EditorCreate()
  notiz = AUI::EditorCreate(view, 20, 20, 400, 200, "Erste Zeile" + #LF$ + "Zweite Zeile")
EndProcedure

Procedure AUI_NumberFieldCreate()
  anzahl = AUI::NumberFieldCreate(view, 20, 20, 100, 30, 1, 99)
  AUI::ControlSetValue(anzahl, 5)
EndProcedure

Procedure AUI_GroupCreate()
  rahmen = AUI::GroupCreate(view, 20, 20, 300, 140, "Rechnung an")
  AUI::TextFieldCreate(rahmen, 12, 40, 276, 30, "")                  ; 12, 40 ab der Ecke des Rahmens
EndProcedure

; --- Controls benutzen ---

Procedure AUI_ControlSetText(status)
  AUI::ControlSetText(status, "3 Dateien kopiert")
EndProcedure

Procedure AUI_ControlGetText(name)
  If Trim(AUI::ControlGetText(name)) = ""
    Debug "Bitte einen Namen eingeben."
  EndIf
EndProcedure

Procedure AUI_ControlSetValue(balken, liste)
  AUI::ControlSetValue(balken, 50)
  AUI::ControlSetValue(liste, 0)                   ; wählt den ersten Eintrag
EndProcedure

Procedure AUI_ControlGetValue(liste)
  zeile = AUI::ControlGetValue(liste)
  If zeile >= 0
    Debug "Gewählt ist " + AUI::ListGetText(liste, zeile)
  EndIf
EndProcedure

Procedure AUI_ControlSetRange(balken, dateien)
  AUI::ControlSetRange(balken, 0, dateien)         ; so viele sind zu kopieren
  AUI::ControlSetValue(balken, 0)
EndProcedure

Procedure AUI_ControlResize(speichern)
  AUI::ControlResize(speichern, 20, 80, 200, 40)
EndProcedure

Procedure AUI_ControlShow(fehler)
  AUI::ControlShow(fehler, #False)                 ; verstecken
  AUI::ControlShow(fehler, #True)                  ; wieder zeigen
EndProcedure

Procedure AUI_ControlGetX(speichern)
  AUI::ControlResize(speichern, AUI::ControlGetX(speichern) + 10, AUI::ControlGetY(speichern), 120, 34) ; ein Stück nach rechts
EndProcedure

Procedure AUI_ControlGetY(speichern)
  unten = AUI::ControlGetY(speichern) + AUI::ControlGetHeight(speichern) ; dort ist darunter wieder Platz
EndProcedure

Procedure AUI_ControlGetWidth(speichern, name)
  AUI::ControlResize(name, 20, 20, AUI::ControlGetWidth(speichern), 30)  ; so breit wie der Button
EndProcedure

Procedure AUI_ControlGetHeight(speichern)
  Debug AUI::ControlGetHeight(speichern)
EndProcedure

Procedure AUI_ControlGetVisible(fehler)
  AUI::ControlShow(fehler, Bool(AUI::ControlGetVisible(fehler) = 0))     ; umschalten
EndProcedure

Procedure AUI_ControlEnable(speichern, name)
  AUI::ControlEnable(speichern, Bool(AUI::ControlGetText(name) <> ""))   ; nur mit Namen
EndProcedure

Procedure AUI_ControlFocus(name)
  AUI::ControlFocus(name)                          ; der Benutzer kann gleich tippen
EndProcedure

Procedure AUI_ControlSetPicture(speichern)
  diskette = AUISvg::Load("speichern.svg")
  AUI::ControlSetPicture(speichern, diskette)
  AUI::ObjectFree(diskette)                        ; der Button zeigt sie weiter
EndProcedure

; --- Schriften ---

Procedure AUI_FontCreate()
  uhr = AUI::FontCreate("Segoe UI", 600, 0.5, AUI::#Font_Tabular)   ; halbfett, etwas gesperrt, die Ziffern springen nicht
  AUI::ControlSetFont(AUI::LabelCreate(view, 20, 20, 120, 40, "12:59:31", 0), uhr, 24)
EndProcedure

Procedure AUI_FontFromMemory(label)
  datei = ReadFile(#PB_Any, "hausschrift.ttf")
  If datei
    *daten = AllocateMemory(Lof(datei))
    ReadData(datei, *daten, MemorySize(*daten))
    CloseFile(datei)
    schrift = AUI::FontFromMemory(*daten, MemorySize(*daten), 0, 0, 0)
    FreeMemory(*daten)                             ; AsmUI hat eine Kopie
    AUI::ControlSetFont(label, schrift, 20)
  EndIf
EndProcedure

Procedure AUI_ControlSetFont(editor)
  schrift = AUI::FontCreate("Consolas", 0, 0, 0)
  AUI::ControlSetFont(editor, schrift, 14)
  AUI::ObjectFree(schrift)                         ; der Editor behält sie
EndProcedure

Procedure AUI_FontTextWidth(schrift)
  ; ein Label, das genau so breit ist wie sein Text
  platz = Round(AUI::FontTextWidth(schrift, 24, "Überschrift"), #PB_Round_Up) + 1
  AUI::ControlSetFont(AUI::LabelCreate(view, 20, 20, platz, 36, "Überschrift", 0), schrift, 24)
EndProcedure

Procedure AUI_FontTextHeight(hinweis$)
  ; ein Label mit Umbruch, 300 breit und so hoch, wie der Text es braucht
  hoehe = Round(AUI::FontTextHeight(0, 0, hinweis$, 300), #PB_Round_Up)
  AUI::LabelCreate(view, 20, 20, 300, hoehe, hinweis$, AUI::#Label_Wrap)
EndProcedure

; --- Scrollbereich ---

Procedure AUI_ScrollAreaCreate()
  bereich = AUI::ScrollAreaCreate(view, 20, 20, 300, 200)
  For i = 0 To 99
    AUI::CheckboxCreate(bereich, 0, i * 32, 280, 28, "Eintrag " + i)
  Next
EndProcedure

Procedure AUI_ScrollAreaSetHorizontal(bereich)
  AUI::ScrollAreaSetHorizontal(bereich, #True)
  AUI::LabelCreate(bereich, 0, 0, 1000, 28, "Breiter als der Bereich", AUI::#Label_Left)
EndProcedure

Procedure AUI_ControlSetScrollX(tabelle)
  AUI::ControlSetScrollX(tabelle, 0)               ; wieder ganz nach links
EndProcedure

Procedure AUI_ControlGetScrollX(tabelle)
  links = AUI::ControlGetScrollX(tabelle)
  AUI::ListClear(tabelle)                          ; … und neu füllen
  AUI::ControlSetScrollX(tabelle, links)
EndProcedure

Procedure AUI_ControlReveal(bereich)
  neu = AUI::ButtonCreate(bereich, 0, 900, 200, 30, "Ganz unten")
  AUI::ControlReveal(neu)
EndProcedure

; --- Reiter ---

Procedure AUI_TabsCreate()
  reiter = AUI::TabsCreate(view, 20, 20, 400, 260)
  AUI::TabsAdd(reiter, "Allgemein")
  AUI::TabsAdd(reiter, "Farben")
  AUI::ControlSetValue(reiter, 1)                  ; zeigt die zweite Seite
EndProcedure

Procedure AUI_TabsAdd(reiter)
  farben = AUI::TabsAdd(reiter, "Farben")
  AUI::SliderCreate(farben, 12, 12, 300, 28, 0, 255)                 ; liegt auf dieser Seite
EndProcedure

Procedure AUI_TabsCount(reiter)
  anzahl = AUI::TabsCount(reiter)
  Debug Str(anzahl) + " Seiten"
EndProcedure

Procedure AUI_TabsGetPage(reiter)
  For i = 0 To AUI::TabsCount(reiter) - 1
    seite = AUI::TabsGetPage(reiter, i)
    Debug AUI::ControlGetText(seite)               ; Beschriftung des Reiters
  Next
EndProcedure

Procedure AUI_TabsGetIndex(farben)
  stelle = AUI::TabsGetIndex(farben) + 1
  Debug "Die Seite steht an Stelle " + Str(stelle)
EndProcedure

Procedure AUI_TabsMove(farben)
  AUI::TabsMove(farben, 0)                         ; ganz nach links
EndProcedure

Procedure AUI_TabsSetClosable(reiter)
  AUI::TabsSetClosable(reiter, #True)

  ; in der Ereignisschleife
  If event = AUI::#Event And EventType() = AUI::#Event_Close
    AUI::ObjectFree(EventData())                   ; die Seite mit allem darin
  EndIf
EndProcedure

Procedure AUI_TabsSetMovable(reiter)
  AUI::TabsSetMovable(reiter, #True)

  ; in der Ereignisschleife
  If event = AUI::#Event And EventType() = AUI::#Event_Move
    Debug "Neue Stelle: " + Str(AUI::TabsGetIndex(EventData()) + 1)
  EndIf
EndProcedure

Procedure AUI_TabsEnableMenu(reiter, menue)
  AUI::TabsEnableMenu(reiter, #True)

  ; in der Ereignisschleife
  If event = AUI::#Event And EventType() = AUI::#Event_Menu
    AUI::MenuShow(menue, EventData())              ; klappt unter dem Reiter auf
  EndIf
EndProcedure

Procedure AUI_TabsSetVertical(reiter)
  AUI::TabsSetVertical(reiter, #True)              ; links untereinander, die Seite rechts daneben
EndProcedure

; --- Liste ---

Procedure AUI_ListCreate()
  liste = AUI::ListCreate(view, 20, 20, 200, 180)
  AUI::ListAdd(liste, "Hammer")
  AUI::ListAdd(liste, "Zange")

  ; in der Ereignisschleife
  If event = AUI::#Event And EventData() = liste
    Select EventType()
      Case AUI::#Event_Change : Debug "Gewählt: " + AUI::ControlGetText(liste)
      Case AUI::#Event_Click  : Debug "Doppelklick oder Eingabetaste"
    EndSelect
  EndIf
EndProcedure

Procedure AUI_ListAdd(liste, tabelle)
  AUI::ListAdd(liste, "Hammer")
  AUI::ListAdd(tabelle, "Hammer" + #LF$ + "Halle 3" + #LF$ + "12,50")   ; drei Spalten
EndProcedure

Procedure AUI_ListInsert(liste)
  AUI::ListInsert(liste, 0, "Steht jetzt ganz oben")
EndProcedure

Procedure AUI_ListRemove(liste)
  AUI::ListRemove(liste, AUI::ControlGetValue(liste))                ; den gewählten Eintrag
EndProcedure

Procedure AUI_ListClear(liste)
  AUI::ListClear(liste)
EndProcedure

Procedure AUI_ListCount(liste)
  For i = 0 To AUI::ListCount(liste) - 1
    Debug AUI::ListGetText(liste, i)
  Next
EndProcedure

Procedure AUI_ListSetText(liste)
  AUI::ListSetText(liste, 0, "Hammer (ausverkauft)")
EndProcedure

Procedure AUI_ListGetText(liste)
  Debug AUI::ListGetText(liste, 0)                 ; der erste Eintrag
EndProcedure

Procedure AUI_ListSetPicture(liste)
  ordner = AUISvg::Load("ordner.svg")
  AUI::ListSetPicture(liste, 0, ordner)
  AUI::ListSetPicture(liste, 1, ordner)
  AUI::ObjectFree(ordner)
EndProcedure

Procedure AUI_ListSetData(liste)
  AUI::ListAdd(liste, "Hammer")
  AUI::ListSetData(liste, AUI::ListCount(liste) - 1, 4711)           ; Artikelnummer
EndProcedure

Procedure AUI_ListGetData(liste)
  artikel = AUI::ListGetData(liste, AUI::ControlGetValue(liste))     ; die Nummer aus ListSetData
EndProcedure

Procedure AUI_ListSetMultiSelect(liste)
  AUI::ListSetMultiSelect(liste, #True)
EndProcedure

Procedure AUI_ListSelect(liste)
  AUI::ListSelect(liste, -1, #True)                ; alle wählen
  AUI::ListSelect(liste, 0, #False)                ; nur den ersten nicht
EndProcedure

Procedure AUI_ListIsSelected(liste)
  If AUI::ListIsSelected(liste, 0)
    Debug "Der erste Eintrag ist gewählt."
  EndIf
EndProcedure

Procedure AUI_ListSelectedCount(liste, loeschen)
  AUI::ControlEnable(loeschen, Bool(AUI::ListSelectedCount(liste) > 0))
EndProcedure

Procedure AUI_ListNextSelected(liste)
  zeile = AUI::ListNextSelected(liste, -1)
  While zeile >= 0
    Debug AUI::ListGetText(liste, zeile)
    zeile = AUI::ListNextSelected(liste, zeile)
  Wend
EndProcedure

Procedure AUI_ListEnableMenu(liste, menue)
  AUI::ListEnableMenu(liste, #True)

  ; in der Ereignisschleife
  If event = AUI::#Event And EventType() = AUI::#Event_Menu And EventData() = liste
    AUI::MenuShow(menue, liste)                    ; an der Maus, mit der Tastatur unter der Zeile
  EndIf
EndProcedure

Procedure AUI_ListMenuRow(liste)
  ; bei #Event_Menu oder später, wenn der Benutzer im Menü gewählt hat
  zeile = AUI::ListMenuRow(liste)
  If zeile >= 0
    Debug "Menü für " + AUI::ListGetText(liste, zeile)
  EndIf
EndProcedure

; --- Tabelle ---

Procedure AUI_TableCreate()
  tabelle = AUI::TableCreate(view, 20, 20, 420, 240)
  AUI::TableAddColumn(tabelle, "Artikel", 180, AUI::#Column_Left)
  AUI::TableAddColumn(tabelle, "Preis", 90, AUI::#Column_Right | AUI::#Column_Number)
  AUI::ListAdd(tabelle, "Hammer" + #LF$ + "12,50")
EndProcedure

Procedure AUI_TableAddColumn(tabelle)
  AUI::TableAddColumn(tabelle, "Bestand", 80, AUI::#Column_Right | AUI::#Column_Number)
EndProcedure

Procedure AUI_TableColumnCount(tabelle)
  zeile$ = ""
  For spalte = 0 To AUI::TableColumnCount(tabelle) - 1
    zeile$ + AUI::TableGetText(tabelle, 0, spalte) + ";"             ; die erste Zeile für eine CSV-Datei
  Next
EndProcedure

Procedure AUI_TableSetColumnTitle(tabelle)
  AUI::TableSetColumnTitle(tabelle, 1, "Preis in Euro")
EndProcedure

Procedure AUI_TableSetColumnWidth(tabelle)
  AUI::TableSetColumnWidth(tabelle, 1, 120)
  AUI::TableSetColumnWidth(tabelle, 2, 0)          ; versteckt die dritte Spalte
EndProcedure

Procedure AUI_TableGetColumnWidth(tabelle)
  ; vor dem Beenden, damit die Spalten beim nächsten Start so breit sind wie jetzt
  WritePreferenceInteger("Breite", AUI::TableGetColumnWidth(tabelle, 0))
EndProcedure

Procedure AUI_TableSetText(tabelle)
  AUI::TableSetText(tabelle, 0, 1, "13,90")        ; erste Zeile, zweite Spalte
EndProcedure

Procedure AUI_TableGetText(tabelle)
  Debug AUI::TableGetText(tabelle, 0, 1)           ; erste Zeile, zweite Spalte
EndProcedure

Procedure AUI_TableSort(tabelle)
  AUI::TableSort(tabelle, 1, #True)                ; nach der zweiten Spalte, das Größte oben
EndProcedure

Procedure AUI_TableSortedBy(tabelle)
  ; nach neuen Zeilen wieder so sortieren wie vorher
  AUI::ListAdd(tabelle, "Zange" + #LF$ + "9,80")
  If AUI::TableSortedBy(tabelle) >= 0
    AUI::TableSort(tabelle, AUI::TableSortedBy(tabelle), AUI::TableIsDescending(tabelle))
  EndIf
EndProcedure

Procedure AUI_TableIsDescending(tabelle)
  ; ein Button, der die Reihenfolge umkehrt
  AUI::TableSort(tabelle, 0, 1 - AUI::TableIsDescending(tabelle))
EndProcedure

; --- ComboBox, Menü, Tooltip ---

Procedure AUI_ComboCreate()
  groesse = AUI::ComboCreate(view, 20, 20, 200, 30)
  AUI::ListAdd(groesse, "Klein")
  AUI::ListAdd(groesse, "Groß")
  AUI::ControlSetValue(groesse, 0)
EndProcedure

Procedure AUI_MenuCreate()
  menue = AUI::MenuCreate(view)
  oeffnen = AUI::MenuAdd(menue, "Öffnen")
  loeschen = AUI::MenuAdd(menue, "Löschen")

  ; in der Ereignisschleife
  If event = AUI::#Event And EventData() = oeffnen
    Debug "Öffnen gewählt"
  EndIf
EndProcedure

Procedure AUI_MenuAdd(menue)
  sichern = AUI::MenuAdd(menue, "&Speichern" + Chr(9) + "Strg+S")
  AUI::MenuAdd(menue, "")                          ; Trennlinie
  raster = AUI::MenuAdd(menue, "&Raster zeigen")
  AUI::ControlSetValue(raster, 1)                  ; mit Häkchen
EndProcedure

Procedure AUI_MenuAddSub(leiste)
  datei  = AUI::MenuAddSub(leiste, "&Datei")       ; ein Menü in der Leiste
  export = AUI::MenuAddSub(datei, "&Exportieren")  ; ein Untermenü darin
  png    = AUI::MenuAdd(export, "als &PNG")
EndProcedure

Procedure AUI_MenuShow(menue, mehr)
  AUI::MenuShow(menue, 0)                          ; an der Maus
  AUI::MenuShow(menue, mehr)                       ; oder unter einem Button
EndProcedure

Procedure AUI_MenuBarCreate()
  leiste  = AUI::MenuBarCreate(view, 0, 0, 600, 32)
  datei   = AUI::MenuAddSub(leiste, "&Datei")      ; Alt+D öffnet es
  beenden = AUI::MenuAdd(datei, "&Beenden")
EndProcedure

Procedure AUI_ControlSetTooltip(loeschen)
  AUI::ControlSetTooltip(loeschen, "Löscht die gewählten Dateien" + #LF$ + "Das lässt sich nicht zurücknehmen.")
EndProcedure

; --- Textfeld, Editor, Zahlenfeld ---

Procedure AUI_TextFieldSelect(name)
  AUI::ControlFocus(name)
  AUI::TextFieldSelect(name, 0, -1)                ; alles wählen, Tippen ersetzt es
EndProcedure

Procedure AUI_TextFieldReplace(notiz)
  ; fügt das Datum am Cursor ein, Strg+Z nimmt es zurück
  AUI::TextFieldReplace(notiz, FormatDate("%dd.%mm.%yyyy", Date()))
EndProcedure

Procedure AUI_TextFieldSelectionStart(notiz)
  vor$ = Left(AUI::ControlGetText(notiz), AUI::TextFieldSelectionStart(notiz))
  Debug "Der Cursor steht in Zeile " + Str(CountString(vor$, #LF$) + 1)
EndProcedure

Procedure AUI_TextFieldSelectionLength(notiz)
  wahl$ = Mid(AUI::ControlGetText(notiz), AUI::TextFieldSelectionStart(notiz) + 1, AUI::TextFieldSelectionLength(notiz))
  Debug "Ausgewählt: " + wahl$
EndProcedure

Procedure AUI_TextFieldSetPassword()
  passwort = AUI::TextFieldCreate(view, 20, 20, 200, 30, "")
  AUI::TextFieldSetPassword(passwort, #True)
EndProcedure

Procedure AUI_TextFieldSetReadOnly()
  pfad = AUI::TextFieldCreate(view, 20, 20, 400, 30, "C:\Bilder\Urlaub")
  AUI::TextFieldSetReadOnly(pfad, #True)           ; lesen und kopieren, nicht ändern
EndProcedure

Procedure AUI_TextFieldSetFrame()
  suche = AUI::TextFieldCreate(view, 32, 24, 176, 24, "")   ; die Fläche dafür zeichnet ein eigenes Control mit runden Ecken
  AUI::TextFieldSetFrame(suche, #False)
EndProcedure

Procedure AUI_EditorSetWrap(notiz)
  AUI::EditorSetWrap(notiz, #False)                ; lange Zeilen nicht umbrechen
EndProcedure

Procedure AUI_EditorAppend(protokoll)
  AUI::EditorAppend(protokoll, FormatDate("%hh:%ii:%ss", Date()) + "  Verbindung steht" + #LF$)
EndProcedure

Procedure AUI_NumberFieldSetDecimals()
  preis = AUI::NumberFieldCreate(view, 20, 20, 120, 30, 0, 100000)   ; 0,00 bis 1000,00
  AUI::NumberFieldSetDecimals(preis, 2)
  AUI::ControlSetValue(preis, 1995)                ; zeigt 19,95
  Debug AUI::ControlGetValue(preis) / 100.0        ; 19.95
EndProcedure

Procedure AUI_NumberFieldSetStep(preis)
  AUI::NumberFieldSetStep(preis, 25)               ; bei zwei Stellen zählen die Pfeile um 0,25
EndProcedure

; --- Bilder ---

Procedure AUI_PictureLoad()
  foto = AUI::PictureLoad("urlaub.jpg")
  If foto = 0
    Debug "Nicht geladen, Fehlercode " + Str(AUI::LastError())
  EndIf
EndProcedure

Procedure AUI_PictureFromImage()
  farben = CreateImage(#PB_Any, 256, 40)           ; ein Farbverlauf, den das Programm selbst zeichnet
  If StartDrawing(ImageOutput(farben))
    For x = 0 To 255
      Line(x, 0, 1, 40, RGB(x, 0, 255 - x))
    Next
    StopDrawing()
  EndIf
  bild = AUI::PictureFromImage(ImageID(farben))
  FreeImage(farben)                                ; AsmUI hat eine Kopie
  AUI::ImageCreate(view, 20, 20, 256, 40, bild)
  AUI::ObjectFree(bild)
EndProcedure

Procedure AUI_PictureWidth(bild)
  AUI::ImageCreate(view, 20, 20, AUI::PictureWidth(bild), AUI::PictureHeight(bild), bild)   ; in Originalgröße
EndProcedure

Procedure AUI_PictureHeight(bild)
  ; 300 breit und so hoch, dass nichts leer bleibt
  AUI::ImageCreate(view, 20, 20, 300, 300 * AUI::PictureHeight(bild) / AUI::PictureWidth(bild), bild)
EndProcedure

Procedure AUISvg_Load()
  logo = AUISvg::Load("logo.svg")
  If logo = 0
    Debug "Nicht geladen, Fehlercode " + Str(AUI::LastError())
  EndIf
EndProcedure

Procedure AUISvg_Parse()
  haken = AUISvg::Parse("<svg viewBox='0 0 16 16'><path d='M3 8l4 4 6-8' fill='none' stroke='currentColor' stroke-width='2'/></svg>")
  uebernehmen = AUI::ButtonCreate(view, 20, 20, 150, 40, "Übernehmen")
  AUI::ControlSetPicture(uebernehmen, haken)
  AUI::ObjectFree(haken)
EndProcedure

Procedure AUISvg_Report()
  logo = AUISvg::Load("logo.svg")
  If AUISvg::Report() <> ""
    Debug "Im Bild fehlt:" + #LF$ + AUISvg::Report()
  EndIf
EndProcedure

; --- Oberfläche aus SVG ---

Procedure AUISvg_GuiLoad()
  gui = AUISvg::GuiLoad(view, "formular.svg")
  If gui
    AUI::LayoutFill(gui, 0)                        ; wächst mit der View
  EndIf
EndProcedure

Procedure AUISvg_GuiParse()
  gui = AUISvg::GuiParse(view, PeekS(?Formular, ?FormularEnde - ?Formular, #PB_UTF8 | #PB_ByteLength))

  DataSection
    Formular: : IncludeBinary "formular.svg" : FormularEnde:
  EndDataSection
EndProcedure

Procedure AUISvg_GuiControl(gui)
  speichern = AUISvg::GuiControl(gui, "button-save")
  name = AUISvg::GuiControl(gui, "field-name")
  AUI::ControlFocus(name)
EndProcedure

Procedure AUISvg_GuiWidth(gui)
  WindowBounds(0, AUISvg::GuiWidth(gui), AUISvg::GuiHeight(gui), #PB_Ignore, #PB_Ignore)   ; nicht kleiner als der Entwurf
EndProcedure

Procedure AUISvg_GuiHeight(gui)
  ResizeWindow(0, #PB_Ignore, #PB_Ignore, AUISvg::GuiWidth(gui), AUISvg::GuiHeight(gui))   ; so groß wie der Entwurf
EndProcedure

; --- Zeilen und Spalten ---

Procedure AUI_RowCreate()
  zeile = AUI::RowCreate(view, 10)
  AUI::LayoutAdd(zeile, AUI::ButtonCreate(view, 0, 0, 0, 0, "Ja"), 100, 0)
  AUI::LayoutAdd(zeile, AUI::ButtonCreate(view, 0, 0, 0, 0, "Nein"), 100, 0)
  AUI::ControlResize(zeile, 20, 20, 210, 34)
EndProcedure

Procedure AUI_ColumnCreate()
  seite = AUI::ColumnCreate(view, 10)
  AUI::LayoutAdd(seite, AUI::TextFieldCreate(view, 0, 0, 0, 0, ""), 30, 0)   ; 30 hoch
  AUI::LayoutAdd(seite, AUI::ListCreate(view, 0, 0, 0, 0), 100, 1)           ; der Rest, mindestens 100
  AUI::LayoutFill(seite, 20)
EndProcedure

Procedure AUI_LayoutAdd(seite)
  zeile = AUI::RowCreate(view, 10)
  AUI::LayoutAdd(zeile, AUI::LabelCreate(view, 0, 0, 0, 0, "Name", AUI::#Label_Left), 80, 0)   ; 80 breit
  AUI::LayoutAdd(zeile, AUI::TextFieldCreate(view, 0, 0, 0, 0, ""), 100, 1)                    ; der Rest
  AUI::LayoutAdd(seite, zeile, 30, 0)                                                          ; 30 hoch
EndProcedure

Procedure AUI_LayoutSpace(zeile)
  AUI::LayoutSpace(zeile, 0, 1)                    ; schiebt den Button an den rechten Rand
  AUI::LayoutAdd(zeile, AUI::ButtonCreate(view, 0, 0, 0, 0, "Schließen"), 120, 0)
EndProcedure

Procedure AUI_LayoutFill(seite)
  AUI::LayoutFill(seite, 20)                       ; ringsum 20 Rand
EndProcedure

; --- Design ---

Procedure AUI_ThemeSet()
  AUI::ThemeSet(AUI::#Theme_System)                ; hell oder dunkel wie in Windows
EndProcedure

Procedure AUI_ThemeGet(eintrag)
  AUI::ControlSetValue(eintrag, Bool(AUI::ThemeGet() = AUI::#Theme_Dark))   ; Häkchen im Menü
EndProcedure

Procedure AUI_ThemeIsDark(logo)
  If AUI::ThemeIsDark()
    bild = AUISvg::Load("logo-hell.svg")
  Else
    bild = AUISvg::Load("logo.svg")
  EndIf
  AUI::ControlSetPicture(logo, bild)
  AUI::ObjectFree(bild)
EndProcedure

Procedure AUI_ThemeBackground()
  SetWindowColor(0, AUI::ThemeBackground())        ; das Fenster sieht aus wie die View
EndProcedure

Procedure AUI_ThemeGetColor()
  SetGadgetColor(2, #PB_Gadget_BackColor, AUI::ThemeGetColor(AUI::#Palette_Field))
  SetGadgetColor(2, #PB_Gadget_FrontColor, AUI::ThemeGetColor(AUI::#Palette_Text))
EndProcedure

Procedure AUI_ThemeSetColor()
  AUI::ThemeSetColor(AUI::#Theme_System, AUI::#Palette_Accent, RGB(16, 124, 16))   ; in beiden Designs grün
EndProcedure

Procedure AUI_ThemeContrast()
  AUI::ThemeSetColor(AUI::#Theme_Light, AUI::#Palette_Text, RGB(90, 90, 90))
  If AUI::ThemeContrast(AUI::#Theme_Light) < 4.5
    Debug "Diese Schrift ist schlecht zu lesen."
  EndIf
EndProcedure

Procedure AUI_ThemeTitleBar()
  AUI::ThemeSet(AUI::#Theme_Dark)
  AUI::ThemeTitleBar(WindowID(0))
EndProcedure

Procedure AUI_ThemeHighContrast()
  ; in der Ereignisschleife
  If event = AUI::#Event And EventType() = AUI::#Event_Theme
    If AUI::ThemeHighContrast() : Debug "Jetzt gelten nur die Farben von Windows." : EndIf
  EndIf
EndProcedure

; --- Drag-and-drop ---

Procedure AUI_DropEnable(liste)
  AUI::DropEnable(liste, AUI::#Drop_Files | AUI::#Drop_Text)

  ; in der Ereignisschleife
  If event = AUI::#Event And EventType() = AUI::#Event_Drop And EventData() = liste
    AUI::ListInsert(liste, AUI::DropIndex(), StringField(AUI::DropText(), 1, #LF$))
  EndIf
EndProcedure

Procedure AUI_DropText()
  dateien$ = AUI::DropText()
  For i = 1 To CountString(dateien$, #LF$) + 1
    Debug StringField(dateien$, i, #LF$)           ; Pfad einer Datei
  Next
EndProcedure

Procedure AUI_DropFormat()
  If AUI::DropFormat() = AUI::#Drop_Files
    Debug "Dateien: " + AUI::DropText()
  EndIf
EndProcedure

Procedure AUI_DropAction(liste, zeile)
  If AUI::DropAction() = AUI::#Drag_Move
    AUI::ListRemove(liste, zeile)                  ; verschoben: am alten Platz entfernen
  EndIf
EndProcedure

Procedure AUI_DropSource(liste)
  If AUI::DropSource() = liste
    Debug "Der Benutzer ordnet die Liste um."
  EndIf
EndProcedure

Procedure AUI_DropIndex(notiz)
  AUI::TextFieldSelect(notiz, AUI::DropIndex(), 0)
  AUI::TextFieldReplace(notiz, AUI::DropText())    ; Text dort einfügen, wo er abgelegt wurde
EndProcedure

Procedure AUI_DropX(view)
  AUI::LabelCreate(view, AUI::DropX(), AUI::DropY(), 200, 30, AUI::DropText(), 0)
EndProcedure

Procedure AUI_DropY(view)
  AUI::ButtonCreate(view, AUI::DropX(), AUI::DropY(), 100, 30, "Hier")
EndProcedure

Procedure AUI_DragEnable(liste)
  AUI::DragEnable(liste, #True)

  ; in der Ereignisschleife
  If event = AUI::#Event And EventType() = AUI::#Event_Drag
    AUI::DragStart(EventData(), AUI::#Drop_Text, AUI::ControlGetText(EventData()), AUI::#Drag_Copy)
  EndIf
EndProcedure

Procedure AUI_DragStart(bild, datei$)
  Select AUI::DragStart(bild, AUI::#Drop_Files, datei$, AUI::#Drag_Copy | AUI::#Drag_Move)
    Case AUI::#Drag_Copy : Debug "kopiert"
    Case AUI::#Drag_Move : Debug "verschoben"
    Case AUI::#Drag_None : Debug "abgebrochen"
  EndSelect
EndProcedure

; --- Weiche Übergänge ---

Procedure AUI_AnimationEnable()
  AUI::AnimationEnable(#True)                      ; einmal nach AUI::Init()
EndProcedure

Procedure AUI_AnimationIsActive()
  If AUI::AnimationIsActive()
    AddWindowTimer(0, 1, 20)                       ; der Benutzer möchte Bewegung sehen
  Else
    Debug "Gleich das fertige Bild zeigen."
  EndIf
EndProcedure

; --- Eigene Controls ---

; Die Prozedur aus dem Abschnitt „Eigene Controls“
Procedure.l Bewertung(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Protected i, farbe
  Select Event
    Case AUI::#Custom_Paint
      For i = 1 To 5
        farbe = AUI::ThemeGetColor(AUI::#Palette_Border)
        If i <= AUI::ControlGetValue(Control) : farbe = AUI::ThemeGetColor(AUI::#Palette_Accent) : EndIf
        AUI::PaintCircle(i * 24 - 12, Y / 2, 9, farbe, 0)
      Next
      AUI::PaintFocus()
    Case AUI::#Custom_MouseDown
      AUI::CustomChange(Control, X / 24 + 0.5)
      ProcedureReturn 1
  EndSelect
EndProcedure

Procedure AUI_CustomCreate()
  sterne = AUI::CustomCreate(view, 20, 20, 120, 30, "Bewertung", AUI::#Role_Slider, @Bewertung(), 0)
  AUI::ControlSetRange(sterne, 0, 5)
EndProcedure

Structure Messung
  Einheit.s
EndStructure

Procedure AUI_CustomInfo(anzeige)
  *daten.Messung = AUI::CustomInfo(anzeige)        ; der Zeiger aus CustomCreate
  *daten\Einheit = "°C"
  AUI::CustomRedraw(anzeige)
EndProcedure

Procedure AUI_CustomRedraw(anzeige)
  temperatur.f = 21.5                              ; neue Daten, von denen AsmUI nichts weiß
  AUI::CustomRedraw(anzeige)
EndProcedure

Procedure AUI_CustomState(Control)
  ; in #Custom_Paint
  farbe = AUI::ThemeGetColor(AUI::#Palette_Border)
  If AUI::CustomState(Control) & AUI::#State_Hover : farbe = AUI::ThemeGetColor(AUI::#Palette_Accent) : EndIf
EndProcedure

Procedure AUI_CustomWidth(Control, X)
  ; in #Custom_MouseDown: in welcher von fünf gleich breiten Spalten liegt die Maus?
  spalte = X * 5 / AUI::CustomWidth(Control)
EndProcedure

Procedure AUI_CustomHeight(Control, Y)
  ; in #Custom_MouseDown: obere oder untere Hälfte?
  oben = Bool(Y < AUI::CustomHeight(Control) / 2)
EndProcedure

Procedure AUI_CustomClick(Control, Value)
  ; mit #Role_General in #Custom_KeyDown: Die Eingabetaste wirkt wie ein Klick
  If Value = #VK_RETURN
    AUI::CustomClick(Control)
    ProcedureReturn 1
  EndIf
EndProcedure

Procedure AUI_CustomChange(Control, X)
  ; in #Custom_MouseDown: X von links nach rechts ergibt 0 bis 100
  AUI::CustomChange(Control, X * 100 / AUI::CustomWidth(Control))
EndProcedure

Procedure AUI_CustomSetCursor(Control, X)
  ; in #Custom_MouseMove: am rechten Rand lässt sich ziehen
  If X > AUI::CustomWidth(Control) - 5
    AUI::CustomSetCursor(Control, AUI::#Cursor_SizeX)
  Else
    AUI::CustomSetCursor(Control, AUI::#Cursor_Arrow)
  EndIf
EndProcedure

Procedure AUI_CustomSetCursorHandle(Control)
  AUI::CustomSetCursorHandle(Control, LoadCursor_(0, #IDC_UPARROW))   ; ein Zeiger, den #Cursor_... nicht nennt
EndProcedure

Procedure AUI_CustomSetRowCount(playlist)
  anzahl + 1
  lied(anzahl - 1) = "Steht jetzt ganz unten"
  AUI::CustomSetRowCount(playlist, anzahl)
  AUI::CustomRedraw(playlist)
EndProcedure

Procedure AUI_CustomRow(Control, Value, rollen.f)
  ; in #Custom_Row: Zeilen, die je 40 Einheiten hoch sind
  AUI::CustomRow(lied(Value), 0, Value * 40 - rollen, AUI::CustomWidth(Control), 40)
EndProcedure

; --- Zeichnen, immer in #Custom_Paint ---

Procedure AUI_PaintBox(X.f, Y.f)
  AUI::PaintBox(0, 0, X, Y, AUI::ThemeGetColor(AUI::#Palette_Surface), 6, 0)   ; Fläche mit runden Ecken
  AUI::PaintBox(0, 0, X, Y, AUI::ThemeGetColor(AUI::#Palette_Border), 6, 1)    ; Rahmen darum
EndProcedure

Procedure AUI_PaintCircle(X.f, Y.f)
  AUI::PaintCircle(X / 2, Y / 2, 10, RGB(196, 43, 28), 0)                      ; roter Punkt in der Mitte
  AUI::PaintCircle(X / 2, Y / 2, 14, RGB(196, 43, 28), 2)                      ; Ring darum
EndProcedure

Procedure AUI_PaintLine(X.f, Y.f)
  AUI::PaintLine(0, Y - 1, X, Y - 1, AUI::ThemeGetColor(AUI::#Palette_Border), 1)
EndProcedure

Procedure AUI_PaintText(Control, X.f, Y.f)
  AUI::PaintText(0, 0, X, Y, Str(AUI::ControlGetValue(Control)) + " %", AUI::ThemeGetColor(AUI::#Palette_Text), AUI::#Text_Center | AUI::#Text_Bold, 0)
EndProcedure

Procedure AUI_PaintSetFont(schrift, X.f)
  AUI::PaintSetFont(schrift)                       ; zum Beispiel aus FontCreate("Georgia", 700, 0, AUI::#Font_Italic)
  AUI::PaintText(0, 0, X, 30, "Titel", AUI::ThemeGetColor(AUI::#Palette_Text), 0, 22)
  AUI::PaintSetFont(0)                             ; ab hier wieder wie bei den Controls
  AUI::PaintText(0, 32, X, 20, "Name des Künstlers", AUI::ThemeGetColor(AUI::#Palette_Text), 0, 0)
EndProcedure

Procedure AUI_PaintTextWidth(Y.f)
  ; ein Schild, so breit wie sein Text
  breite.f = AUI::PaintTextWidth("Neu", AUI::#Text_Bold, 10) + 12
  AUI::PaintBox(0, 0, breite, 18, AUI::ThemeGetColor(AUI::#Palette_Accent), 9, 0)
  AUI::PaintText(0, 0, breite, 18, "Neu", AUI::ThemeGetColor(AUI::#Palette_AccentText), AUI::#Text_Center | AUI::#Text_Bold, 10)
EndProcedure

Procedure AUI_PaintPicture(bild)
  AUI::PaintPicture(4, 4, 24, 24, bild, AUI::ThemeGetColor(AUI::#Palette_Text), 255)
EndProcedure

Procedure AUI_PaintFocus()
  AUI::PaintFocus()                                ; als Letztes
EndProcedure

Procedure AUI_PaintClip(X.f, Y.f)
  AUI::PaintClip(0, 0, X / 2, Y)                   ; nur die linke Hälfte füllen
  AUI::PaintCircle(X / 2, Y / 2, Y / 2, RGB(0, 103, 192), 0)
  AUI::PaintClip(0, 0, X, Y)                       ; wieder alles
EndProcedure

Procedure AUI_PathMove()
  ; ein Pfeil nach unten
  AUI::PathMove(4, 6)
  AUI::PathLine(8, 10)
  AUI::PathLine(12, 6)
  AUI::PathStroke(AUI::ThemeGetColor(AUI::#Palette_Text), 1.5)
EndProcedure

Procedure AUI_PathLine()
  ; ein Dreieck
  AUI::PathMove(10, 0)
  AUI::PathLine(20, 18)
  AUI::PathLine(0, 18)
  AUI::PathFill(RGB(255, 185, 0))
EndProcedure

Procedure AUI_PathCurve(X.f, Y.f)
  ; eine Welle über die ganze Breite
  AUI::PathMove(0, Y / 2)
  AUI::PathCurve(X / 3, 0, X * 2 / 3, Y, X, Y / 2)
  AUI::PathStroke(AUI::ThemeGetColor(AUI::#Palette_Accent), 2)
EndProcedure

Procedure AUI_PathArc()
  ; ein Tortenstück von oben bis zum ersten Viertel
  AUI::PathMove(50, 50)
  AUI::PathArc(50, 50, 40, 0, 90)
  AUI::PathClose()
  AUI::PathFill(RGB(0, 103, 192))
EndProcedure

Procedure AUI_PathClose()
  ; ein Rechteck aus vier Linien, die letzte zieht PathClose
  AUI::PathMove(2, 2) : AUI::PathLine(30, 2) : AUI::PathLine(30, 20) : AUI::PathLine(2, 20)
  AUI::PathClose()
  AUI::PathStroke(RGB(0, 0, 0), 1)
EndProcedure

Procedure AUI_PathFill()
  AUI::PathArc(20, 20, 16, 0, 360)
  AUI::PathArc(20, 20, 8, 0, -360)                 ; andersherum: Es bleibt ein Loch
  AUI::PathFill(RGBA(0, 103, 192, 128))            ; halb durchsichtig
EndProcedure

Procedure AUI_PathStroke(Control)
  ; ein Bogen wie an einem Tacho, je nach Wert
  AUI::PathArc(40, 40, 32, -120, 240 * AUI::ControlGetValue(Control) / 100)
  AUI::PathStroke(AUI::ThemeGetColor(AUI::#Palette_Accent), 5)
EndProcedure

Procedure AUI_PathGradient(X.f, Y.f)
  ; oben hell, unten dunkel, über die ganze Fläche
  AUI::PathMove(0, 0) : AUI::PathLine(X, 0) : AUI::PathLine(X, Y) : AUI::PathLine(0, Y)
  AUI::PathGradient(0, 0, 0, Y, RGB(0, 62, 115))
  AUI::PathFill(RGB(76, 194, 255))
EndProcedure

Procedure AUI_PathGradientRadial()
  ; eine Kugel mit einem Glanzlicht links oben
  AUI::PathArc(40, 40, 30, 0, 360)
  AUI::PathGradientRadial(30, 28, 44, RGB(0, 62, 115))
  AUI::PathFill(RGB(200, 235, 255))
EndProcedure

Procedure AUI_PathGradientColor(X.f, Y.f)
  ; ein Balken von Grün über Gelb nach Rot
  AUI::PathMove(0, Y / 2) : AUI::PathLine(X, Y / 2)
  AUI::PathGradient(0, 0, X, 0, RGB(196, 43, 28))
  AUI::PathGradientColor(0.6, RGB(255, 200, 0))
  AUI::PathStroke(RGB(16, 124, 16), 10)
EndProcedure

Procedure AUI_PathDash(X.f, Y.f)
  ; Strich und Punkt im Wechsel
  AUI::PathMove(0, Y / 2) : AUI::PathLine(X, Y / 2)
  AUI::PathDash(12, 4, 0)
  AUI::PathDash(2, 4, 0)
  AUI::PathStroke(AUI::ThemeGetColor(AUI::#Palette_Text), 2)
EndProcedure

; --- Diagramme ---

Procedure AUIChart_Create()
  umsatz = AUIChart::Create(view, 20, 20, 400, 240, "Umsatz", AUIChart::#Type_Bar)
  AUIChart::SeriesAdd(umsatz, "2026")
  AUIChart::ValueAdd(umsatz, 0, 12.5)
  AUIChart::ValueAdd(umsatz, 0, 14)
EndProcedure

Procedure AUIChart_SeriesAdd(umsatz)
  AUIChart::SeriesAdd(umsatz, "Nord")                                ; Reihe 0, Farbe von AsmUI
  AUIChart::SeriesAdd(umsatz, "Süd", RGB(16, 124, 16))               ; Reihe 1, grün
EndProcedure

Procedure AUIChart_SeriesSetValues(messung)
  Dim werte.d(999)
  For i = 0 To 999 : werte(i) = Sin(i / 50) : Next
  AUIChart::SeriesSetValues(messung, 0, werte())
EndProcedure

Procedure AUIChart_SeriesSetColor(umsatz)
  AUIChart::SeriesSetColor(umsatz, 0, RGB(196, 43, 28))
EndProcedure

Procedure AUIChart_ValueAdd(messung)
  AUIChart::ValueAdd(messung, 0, 21.5)             ; hängt an Reihe 0 einen Wert an
  AUIChart::ValueAdd(messung, 0, NaN())            ; hier fehlt einer
EndProcedure

Procedure AUIChart_ValueSet(umsatz)
  AUIChart::ValueSet(umsatz, 0, 1, 15.2)           ; der zweite Wert der ersten Reihe
EndProcedure

Procedure AUIChart_ValueGet(umsatz)
  wert.d = AUIChart::ValueGet(umsatz, 0, 1)
  If IsNaN(wert) = 0
    Debug "Zweiter Wert: " + StrD(wert, 1)
  EndIf
EndProcedure

Procedure AUIChart_ValueCount(umsatz)
  AUI::ControlSetValue(umsatz, AUIChart::ValueCount(umsatz) - 1)     ; der Kasten zeigt die letzte Stelle
EndProcedure

Procedure AUIChart_ValueText(umsatz, status)
  ; in der Ereignisschleife: Der Benutzer ist an eine andere Stelle gegangen
  AUI::ControlSetText(status, AUIChart::ValueText(umsatz, AUI::ControlGetValue(umsatz)))
EndProcedure

Procedure AUIChart_LabelSet(umsatz)
  AUIChart::LabelSet(umsatz, 0, "Januar")
  AUIChart::LabelSet(umsatz, 1, "Februar")
EndProcedure

Procedure AUIChart_RangeSet(auslastung)
  AUIChart::RangeSet(auslastung, 0, 100)           ; die Achse geht immer von 0 bis 100
EndProcedure

Procedure AUIChart_FormatSet(umsatz)
  AUIChart::FormatSet(umsatz, 1, "T€")             ; zum Beispiel 12,5 T€
EndProcedure

Procedure AUIChart_Clear(umsatz)
  AUIChart::Clear(umsatz)                          ; leer, für neue Reihen
EndProcedure

Procedure AUIChart_TimeSet(messung)
  stelle = AUIChart::ValueAdd(messung, 0, 21.5) - 1
  AUIChart::TimeSet(messung, stelle, Date())       ; gemessen gerade eben
EndProcedure

Procedure AUIChart_TimeSetValues(messung)
  Dim zeiten.d(6)
  For i = 0 To 6 : zeiten(i) = Date(2026, 12, 1 + i, 8, 0, 0) : Next
  AUIChart::TimeSetValues(messung, zeiten())       ; jeden Tag um 8 Uhr
EndProcedure

Procedure AUIChart_TimeGet(messung)
  zeit.d = AUIChart::TimeGet(messung, AUI::ControlGetValue(messung))
  If IsNaN(zeit) = 0
    Debug FormatDate("%dd.%mm.%yyyy %hh:%ii", zeit)
  EndIf
EndProcedure

Procedure AUIChart_ZoomEnable(messung)
  AUIChart::ZoomEnable(messung, #True)             ; Mausrad, Ziehen, Plus, Minus und 0
EndProcedure

Procedure AUIChart_ZoomSet(messung)
  letzte = AUIChart::ValueCount(messung) - 1
  AUIChart::ZoomSet(messung, letzte - 49, letzte)  ; die letzten 50 Werte
EndProcedure

Procedure AUIChart_ZoomFrom(messung, zweite)
  ; zeigt in einem zweiten Diagramm denselben Ausschnitt
  AUIChart::ZoomSet(zweite, AUIChart::ZoomFrom(messung), AUIChart::ZoomTill(messung))
EndProcedure

Procedure AUIChart_ZoomTill(messung)
  If AUIChart::ZoomTill(messung) = AUIChart::ValueCount(messung) - 1
    Debug "Das Ende ist zu sehen"
  EndIf
EndProcedure

; --- Barrierefreiheit und Tastatur ---

Procedure AUI_ControlSetAccessibleName(suchen)
  AUI::ControlSetAccessibleName(suchen, "Suchen")  ; der Button zeigt nur eine Lupe
EndProcedure

Procedure AUI_ControlSetAccessibleHeading()
  titel = AUI::LabelCreate(view, 20, 20, 300, 30, "Einstellungen", AUI::#Label_Left)
  AUI::ControlSetAccessibleHeading(titel, 1)
EndProcedure

Procedure AUI_ControlSetAccessibleLandmark()
  filter = AUI::GroupCreate(view, 20, 20, 300, 140, "Filter")
  AUI::ControlSetAccessibleLandmark(filter, AUI::#Landmark_Search)
EndProcedure

Procedure AUI_ControlSetAccessibleLive()
  status = AUI::LabelCreate(view, 20, 20, 300, 24, "", AUI::#Label_Left)
  AUI::ControlSetAccessibleLive(status, AUI::#Live_Polite)
  AUI::ControlSetText(status, "Gespeichert")       ; ein Screenreader liest das vor
EndProcedure

Procedure AUI_ViewSetAccessKeys()
  AUI::ViewSetAccessKeys(view, #True)
  sichern = AUI::ButtonCreate(view, 20, 20, 150, 40, "&Speichern")   ; Alt+S
EndProcedure

EnableExplicit

; --- Ausführen ---

Global NewMap Done(), Georgia, ListName, RowName

; Nach jedem Beispiel: Seine Funktion lief, und der letzte Aufruf hatte keinen Fehler. Den Zähler hat der ABI-Wächter;
; Funktionen mit Text als Ergebnis und die anderen Module stehen dort nicht unter ihrem Namen.
Procedure Ran(name$)
  Protected *record.GuardRecord, error = AUI::LastError(), function$ = StringField(name$, 2, "_")
  Done(name$) = #True
  CheckQuad(error, 0, name$ + ", Fehlercode")
  If Left(name$, 4) = "AUI_" And FindString("ControlGetText ListGetText TableGetText DropText", function$) = 0
    *record = GuardFind(function$)
    Check(Bool(*record\calls > 0), name$ + " ruft die Funktion auf")
  EndIf
EndProcedure

; Beantwortet die Frage nach einer Zeile mit dem Beispiel dafür
Procedure.l Playlist(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  If Event = AUI::#Custom_Row : AUI_CustomRow(Control, Value, 0) : Ran("AUI_CustomRow") : EndIf
EndProcedure

; Fragt wie ein Screenreader nach der ersten Zeile des Controls ListName, in einem eigenen Thread. Ergebnis: BSTR in RowName
Procedure AskRow(window)
  Protected uia.IUIAutomation2, element.IUIAutomationElement, list.IUIAutomationElement, row.IUIAutomationElement
  Protected walker.IUIAutomationTreeWalker, condition.IUnknown, name.VARIANT
  CoInitializeEx_(0, 0) : CoCreateInstance_(?Guid_CUIAutomation8, 0, 1, ?Guid_IUIAutomation2, @uia)
  If uia
    name\vt = #VT_BSTR : name\bstrVal = ListName : uia\CreatePropertyCondition(#UIA_NamePropertyId, @name, @condition)
    uia\ElementFromHandle(window, @element) : uia\get_RawViewWalker(@walker)
    If element : element\FindFirst(4, condition, @list) : element\Release() : EndIf
    If list : walker\GetFirstChildElement(list, @row) : list\Release() : EndIf
    If row : row\get_CurrentName(@RowName) : row\Release() : EndIf
    condition\Release() : walker\Release() : uia\Release()
  EndIf
  CoUninitialize_()
EndProcedure

; Zeichnet mit jedem Beispiel dafür. info = Handle eines Bildes
Procedure.l Paint(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  If Event <> AUI::#Custom_Paint : ProcedureReturn 0 : EndIf
  AUI_CustomState(Control) : Ran("AUI_CustomState")
  AUI_PaintBox(X, Y) : Ran("AUI_PaintBox")
  AUI_PaintCircle(X, Y) : Ran("AUI_PaintCircle")
  AUI_PaintLine(X, Y) : Ran("AUI_PaintLine")
  AUI_PaintText(Control, X, Y) : Ran("AUI_PaintText")
  AUI_PaintSetFont(Georgia, X) : Ran("AUI_PaintSetFont")
  AUI_PaintTextWidth(Y) : Ran("AUI_PaintTextWidth")
  AUI_PaintPicture(*Info) : Ran("AUI_PaintPicture")
  AUI_PaintClip(X, Y) : Ran("AUI_PaintClip")
  AUI_PathMove() : Ran("AUI_PathMove")
  AUI_PathLine() : Ran("AUI_PathLine")
  AUI_PathCurve(X, Y) : Ran("AUI_PathCurve")
  AUI_PathArc() : Ran("AUI_PathArc")
  AUI_PathClose() : Ran("AUI_PathClose")
  AUI_PathFill() : Ran("AUI_PathFill")
  AUI_PathStroke(Control) : Ran("AUI_PathStroke")
  AUI_PathGradient(X, Y) : Ran("AUI_PathGradient")
  AUI_PathGradientRadial() : Ran("AUI_PathGradientRadial")
  AUI_PathGradientColor(X, Y) : Ran("AUI_PathGradientColor")
  AUI_PathDash(X, Y) : Ran("AUI_PathDash")
  AUI_PaintFocus() : Ran("AUI_PaintFocus")
EndProcedure

Procedure SaveText(file$, text$)
  Protected file = CreateFile(#PB_Any, file$)
  WriteString(file, text$, #PB_UTF8)
  CloseFile(file)
EndProcedure

Define folder$ = GetTemporaryDirectory() + "AsmUI-Referenz-" + Str(GetCurrentProcessId_()) + "\", old$ = GetCurrentDirectory()
Define svg$ = "<svg width='32' height='16'><path d='M2 2h28v12h-28z' fill='currentColor'/></svg>"
CreateDirectory(folder$) : SetCurrentDirectory(folder$)
UseJPEGImageEncoder() : SaveImage(CreateImage(#PB_Any, 60, 40, 24, RGB(0, 103, 192)), "urlaub.jpg", #PB_ImagePlugin_JPEG)
SaveText("logo.svg", svg$) : SaveText("logo-hell.svg", svg$) : SaveText("speichern.svg", svg$) : SaveText("ordner.svg", svg$) : CopyFile(GetEnvironmentVariable("WINDIR") + "\Fonts\georgia.ttf", "hausschrift.ttf")
SaveText("formular.svg", PeekS(?Form, ?FormEnd - ?Form, #PB_UTF8 | #PB_ByteLength))
CreatePreferences("fenster.prefs")

AUI_Init() : Ran("AUI_Init")
AUI_Version() : Ran("AUI_Version")
OpenTestWindow(0, 800, 600)
ContainerGadget(1, 600, 0, 200, 40) : CloseGadgetList()
ListViewGadget(2, 600, 50, 200, 100)
AUI_ViewCreate(0) : Ran("AUI_ViewCreate")
view = AUI::ViewCreate(WindowID(0), 0, 0, 800, 600)
AUI_LastError() : Ran("AUI_LastError")
AUI_ViewResize() : Ran("AUI_ViewResize")
AUI_ViewSetZoom() : Ran("AUI_ViewSetZoom")
AUI_ViewGetZoom() : Ran("AUI_ViewGetZoom") : AUI::ViewSetZoom(view, 100)
AUI_ViewWindow() : Ran("AUI_ViewWindow")
AUI_ViewEnableZoom() : Ran("AUI_ViewEnableZoom") : AUI::ViewEnableZoom(view, #False)
AUI_ViewEnableFocus(0) : Ran("AUI_ViewEnableFocus") : AUI::ViewEnableFocus(view, #False)
AUI_ViewEnableLeave(0) : Ran("AUI_ViewEnableLeave") : AUI::ViewEnableLeave(view, #False)
AUI_ViewEnableSubmit() : Ran("AUI_ViewEnableSubmit") : AUI::ViewEnableSubmit(view, #False)
AUI_ObjectFree() : Ran("AUI_ObjectFree")

AUI_LabelCreate() : Ran("AUI_LabelCreate")
AUI_ButtonCreate() : Ran("AUI_ButtonCreate")
AUI_ImageCreate() : Ran("AUI_ImageCreate")
AUI_CheckboxCreate() : Ran("AUI_CheckboxCreate")
AUI_OptionCreate() : Ran("AUI_OptionCreate")
AUI_SwitchCreate() : Ran("AUI_SwitchCreate")
AUI_SliderCreate() : Ran("AUI_SliderCreate")
AUI_KnobCreate() : Ran("AUI_KnobCreate")
AUI_ProgressCreate() : Ran("AUI_ProgressCreate")
AUI_TextFieldCreate() : Ran("AUI_TextFieldCreate")
AUI_EditorCreate() : Ran("AUI_EditorCreate")
AUI_NumberFieldCreate() : Ran("AUI_NumberFieldCreate")
AUI_GroupCreate() : Ran("AUI_GroupCreate")

; Was die Beispiele als vorhanden voraussetzen
Define label = AUI::LabelCreate(view, 0, 0, 100, 20, "Status", 0)
Define field = AUI::TextFieldCreate(view, 0, 0, 100, 30, "Müller")
Define button = AUI::ButtonCreate(view, 0, 0, 100, 30, "Text")
Define bar = AUI::ProgressCreate(view, 0, 0, 100, 8, 0, 100)
Define picture = AUISvg::Load("logo.svg")
Define image = AUI::ImageCreate(view, 0, 0, 50, 50, picture)
Define list = AUI::ListCreate(view, 0, 0, 200, 100)
Define table = AUI::TableCreate(view, 0, 0, 200, 200)
Define editor = AUI::EditorCreate(view, 0, 0, 200, 100, "Zeile" + #LF$ + "noch eine")
Define area = AUI::ScrollAreaCreate(view, 0, 0, 100, 100)
Define tabs = AUI::TabsCreate(view, 0, 0, 200, 200)
Define i
For i = 0 To 3 : AUI::ListAdd(list, "Eintrag " + Str(i)) : Next
For i = 0 To 2 : AUI::TableAddColumn(table, "Spalte " + Str(i), 150, AUI::#Column_Left) : Next
CheckQuad(AUI::LastError(), 0, "alles angelegt")

AUI_ControlSetText(label) : Ran("AUI_ControlSetText")
AUI_ControlGetText(field) : Ran("AUI_ControlGetText")
AUI_ControlSetValue(bar, list) : Ran("AUI_ControlSetValue")
AUI_ControlGetValue(list) : Ran("AUI_ControlGetValue")
AUI_ControlSetRange(bar, 3) : Ran("AUI_ControlSetRange")
AUI_ControlResize(button) : Ran("AUI_ControlResize")
AUI_ControlShow(label) : Ran("AUI_ControlShow")
AUI_ControlGetX(button) : Ran("AUI_ControlGetX")
AUI_ControlGetY(button) : Ran("AUI_ControlGetY")
AUI_ControlGetWidth(button, label) : Ran("AUI_ControlGetWidth")
AUI_ControlGetHeight(button) : Ran("AUI_ControlGetHeight")
AUI_ControlGetVisible(label) : Ran("AUI_ControlGetVisible") : AUI::ControlShow(label, #True)
AUI_ControlEnable(button, field) : Ran("AUI_ControlEnable")
AUI_ControlFocus(field) : Ran("AUI_ControlFocus")
AUI_ControlSetPicture(button) : Ran("AUI_ControlSetPicture")

Georgia = AUI::FontCreate("Georgia", 700, 0, AUI::#Font_Italic)
AUI_FontCreate() : Ran("AUI_FontCreate")
AUI_FontFromMemory(label) : Ran("AUI_FontFromMemory") : CheckQuad(AUI::LastError(), 0, "FontFromMemory lädt die Datei") : AUI::ControlSetFont(label, 0, 0)
AUI_ControlSetFont(editor) : Ran("AUI_ControlSetFont")
AUI_FontTextWidth(Georgia) : Ran("AUI_FontTextWidth")
AUI_FontTextHeight("Ein längerer Hinweis, der bei dieser Breite umbricht und deshalb mehrere Zeilen braucht.") : Ran("AUI_FontTextHeight")

AUI_ScrollAreaCreate() : Ran("AUI_ScrollAreaCreate")
AUI_ScrollAreaSetHorizontal(area) : Ran("AUI_ScrollAreaSetHorizontal")
AUI_ControlReveal(area) : Ran("AUI_ControlReveal")
CheckQuad(AUI::ControlGetValue(area), 844, "ControlReveal hat gescrollt")
AUI_TabsCreate() : Ran("AUI_TabsCreate")
AUI_TabsAdd(tabs) : Ran("AUI_TabsAdd")
AUI_TabsAdd(tabs) : Ran("AUI_TabsAdd")
AUI_TabsCount(tabs) : Ran("AUI_TabsCount")
AUI_TabsGetPage(tabs) : Ran("AUI_TabsGetPage")
AUI_TabsGetIndex(AUI::TabsGetPage(tabs, 1)) : Ran("AUI_TabsGetIndex")
AUI_TabsMove(AUI::TabsGetPage(tabs, 1)) : Ran("AUI_TabsMove")
AUI_TabsSetClosable(tabs) : Ran("AUI_TabsSetClosable")
AUI_TabsSetMovable(tabs) : Ran("AUI_TabsSetMovable")
AUI_TabsSetVertical(tabs) : Ran("AUI_TabsSetVertical") : AUI::TabsSetVertical(tabs, #False)

AUI_ListCreate() : Ran("AUI_ListCreate")
AUI_ListAdd(list, table) : Ran("AUI_ListAdd")
AUI_ListInsert(list) : Ran("AUI_ListInsert")
AUI_ListCount(list) : Ran("AUI_ListCount")
AUI_ListGetText(list) : Ran("AUI_ListGetText")
AUI_ListSetText(list) : Ran("AUI_ListSetText")
AUI_ListSetPicture(list) : Ran("AUI_ListSetPicture")
AUI_ListSetData(list) : Ran("AUI_ListSetData")
AUI_ListGetData(list) : Ran("AUI_ListGetData")
AUI_ListSetMultiSelect(list) : Ran("AUI_ListSetMultiSelect")
AUI_ListSelect(list) : Ran("AUI_ListSelect")
CheckQuad(AUI::ListSelectedCount(list), AUI::ListCount(list) - 1, "ListSelect: alle außer dem ersten")
AUI_ListIsSelected(list) : Ran("AUI_ListIsSelected")
AUI_ListSelectedCount(list, button) : Ran("AUI_ListSelectedCount")
AUI_ListNextSelected(list) : Ran("AUI_ListNextSelected")
AUI::ControlSetValue(list, 0)
AUI_ListRemove(list) : Ran("AUI_ListRemove")
AUI_ListClear(list) : Ran("AUI_ListClear")

AUI_TableCreate() : Ran("AUI_TableCreate")
AUI_TableAddColumn(table) : Ran("AUI_TableAddColumn")
AUI_TableColumnCount(table) : Ran("AUI_TableColumnCount")
AUI_TableSetColumnTitle(table) : Ran("AUI_TableSetColumnTitle")
AUI_TableSetColumnWidth(table) : Ran("AUI_TableSetColumnWidth")
AUI_TableGetColumnWidth(table) : Ran("AUI_TableGetColumnWidth")
CheckQuad(ReadPreferenceInteger("Breite", 0), 150, "TableGetColumnWidth gespeichert")
AUI_TableSetText(table) : Ran("AUI_TableSetText")
Check(Bool(AUI::TableGetText(table, 0, 1) = "13,90"), "TableSetText geändert")
AUI_TableGetText(table) : Ran("AUI_TableGetText")
AUI_TableSort(table) : Ran("AUI_TableSort")
AUI_TableSortedBy(table) : Ran("AUI_TableSortedBy")
AUI_TableIsDescending(table) : Ran("AUI_TableIsDescending")
AUI_ControlSetScrollX(table) : Ran("AUI_ControlSetScrollX")
AUI_ControlGetScrollX(table) : Ran("AUI_ControlGetScrollX")

AUI_ComboCreate() : Ran("AUI_ComboCreate")
AUI_MenuCreate() : Ran("AUI_MenuCreate")
Define menu = AUI::MenuCreate(view), menubar = AUI::MenuBarCreate(view, 0, 0, 600, 32)
AUI_MenuAdd(menu) : Ran("AUI_MenuAdd")
AUI_MenuAddSub(menubar) : Ran("AUI_MenuAddSub")
AUI_MenuShow(menu, button) : Ran("AUI_MenuShow")
AUI_TabsEnableMenu(tabs, menu) : Ran("AUI_TabsEnableMenu")
AUI_ListEnableMenu(list, menu) : Ran("AUI_ListEnableMenu")
AUI_ListMenuRow(list) : Ran("AUI_ListMenuRow")
Pump() : CheckQuad(AUI::ObjectFree(menu), 1, "Menü wieder weg") : AUI::ObjectFree(menubar)
AUI_MenuBarCreate() : Ran("AUI_MenuBarCreate")
AUI_ControlSetTooltip(button) : Ran("AUI_ControlSetTooltip")

AUI_TextFieldSelect(field) : Ran("AUI_TextFieldSelect")
CheckQuad(AUI::TextFieldSelectionLength(field), 6, "TextFieldSelect wählt alles")
AUI_TextFieldReplace(editor) : Ran("AUI_TextFieldReplace")
AUI_TextFieldSelectionStart(editor) : Ran("AUI_TextFieldSelectionStart")
AUI_TextFieldSelectionLength(editor) : Ran("AUI_TextFieldSelectionLength")
AUI_TextFieldSetPassword() : Ran("AUI_TextFieldSetPassword")
AUI_TextFieldSetReadOnly() : Ran("AUI_TextFieldSetReadOnly")
AUI_TextFieldSetFrame() : Ran("AUI_TextFieldSetFrame")
AUI_EditorSetWrap(editor) : Ran("AUI_EditorSetWrap")
AUI_EditorAppend(editor) : Ran("AUI_EditorAppend")
AUI_NumberFieldSetDecimals() : Ran("AUI_NumberFieldSetDecimals")
AUI_NumberFieldSetStep(AUI::NumberFieldCreate(view, 0, 0, 100, 30, 0, 9)) : Ran("AUI_NumberFieldSetStep")

AUI_PictureLoad() : Ran("AUI_PictureLoad")
AUI_PictureFromImage() : Ran("AUI_PictureFromImage")
AUI_PictureWidth(picture) : Ran("AUI_PictureWidth")
AUI_PictureHeight(picture) : Ran("AUI_PictureHeight")
AUISvg_Load() : Ran("AUISvg_Load")
AUISvg_Parse() : Ran("AUISvg_Parse")
AUISvg_Report() : Ran("AUISvg_Report")
AUISvg_GuiLoad() : Ran("AUISvg_GuiLoad")
AUISvg_GuiParse() : Ran("AUISvg_GuiParse")
Define gui = AUISvg::GuiParse(view, "<svg width='300' height='200'><rect id='button-save' width='90' height='30'/><rect id='field-name' y='40' width='90' height='30'/></svg>")
AUISvg_GuiControl(gui) : Ran("AUISvg_GuiControl")
AUISvg_GuiWidth(gui) : Ran("AUISvg_GuiWidth")
AUISvg_GuiHeight(gui) : Ran("AUISvg_GuiHeight")
Check(Bool(WindowWidth(0) = 300 And WindowHeight(0) = 200), "das Fenster ist so groß wie der Entwurf")

AUI_RowCreate() : Ran("AUI_RowCreate")
AUI_ColumnCreate() : Ran("AUI_ColumnCreate")
Define page = AUI::ColumnCreate(view, 10), row = AUI::RowCreate(view, 10)
AUI_LayoutAdd(page) : Ran("AUI_LayoutAdd")
AUI_LayoutSpace(row) : Ran("AUI_LayoutSpace")
AUI_LayoutFill(page) : Ran("AUI_LayoutFill")

AUI_ThemeSet() : Ran("AUI_ThemeSet")
AUI_ThemeGet(AUI::CheckboxCreate(view, 0, 0, 100, 20, "")) : Ran("AUI_ThemeGet")
AUI_ThemeIsDark(image) : Ran("AUI_ThemeIsDark")
AUI_ThemeBackground() : Ran("AUI_ThemeBackground")
AUI_ThemeGetColor() : Ran("AUI_ThemeGetColor")
AUI_ThemeSetColor() : Ran("AUI_ThemeSetColor")
AUI_ThemeContrast() : Ran("AUI_ThemeContrast")
AUI_ThemeTitleBar() : Ran("AUI_ThemeTitleBar")
AUI::ThemeHighContrast() ; das Beispiel ruft sie nur bei #Event_Theme auf
AUI_ThemeHighContrast() : Ran("AUI_ThemeHighContrast")

AUI_DropEnable(list) : Ran("AUI_DropEnable")
AUI_DropText() : Ran("AUI_DropText")
AUI_DropFormat() : Ran("AUI_DropFormat")
AUI_DropAction(list, 0) : Ran("AUI_DropAction")
AUI_DropSource(list) : Ran("AUI_DropSource")
AUI_DropIndex(field) : Ran("AUI_DropIndex")
AUI_DropX(view) : Ran("AUI_DropX")
AUI_DropY(view) : Ran("AUI_DropY")
AUI_DragEnable(list) : Ran("AUI_DragEnable")
AUI_DragStart(list, ProgramFilename()) : Ran("AUI_DragStart")
AUI::DropEnable(list, 0) : AUI::DragEnable(list, #False)
AUI_AnimationEnable() : Ran("AUI_AnimationEnable")
AUI_AnimationIsActive() : Ran("AUI_AnimationIsActive") : RemoveWindowTimer(0, 1)
AUI::AnimationEnable(#False)

Define reading.Messung, custom
AUI_CustomCreate() : Ran("AUI_CustomCreate")
custom = AUI::CustomCreate(view, 0, 0, 100, 60, "Anzeige", AUI::#Role_Slider, @Bewertung(), @reading)
AUI_CustomInfo(custom) : Ran("AUI_CustomInfo")
Check(Bool(reading\Einheit = "°C"), "CustomInfo liefert den Zeiger")
AUI_CustomRedraw(custom) : Ran("AUI_CustomRedraw")
AUI::ControlFocus(button) : AUI_ViewGetFocus(custom) : Ran("AUI_ViewGetFocus")
AUI_CustomWidth(custom, 50) : Ran("AUI_CustomWidth")
AUI_CustomHeight(custom, 50) : Ran("AUI_CustomHeight")
AUI_CustomClick(custom, #VK_RETURN) : Ran("AUI_CustomClick")
AUI_CustomChange(custom, 50) : Ran("AUI_CustomChange")
CheckQuad(AUI::ControlGetValue(custom), 50, "CustomChange: halbe Breite sind 50")
AUI_CustomSetCursor(custom, 98) : Ran("AUI_CustomSetCursor")
AUI_CustomSetCursorHandle(custom) : Ran("AUI_CustomSetCursorHandle")
anzahl = 0 ; andere Beispiele benutzen den Namen auch
Define playlist = AUI::CustomCreate(view, 0, 0, 100, 60, "Playlist", AUI::#Role_List, @Playlist(), 0)
AUI_CustomSetRowCount(playlist) : Ran("AUI_CustomSetRowCount")
ListName = SysAllocString_(@"Playlist") : Define asking = CreateThread(@AskRow(), AUI::ViewWindow(view)) : While WaitThread(asking, 0) = 0 : Pump(1) : Wend
CheckQuad(Done("AUI_CustomRow"), #True, "CustomRow: ein Client hat gefragt") : If RowName : Check(Bool(PeekS(RowName) = "Steht jetzt ganz unten"), "CustomRow: der Client bekommt den Text", ": " + PeekS(RowName)) : SysFreeString_(RowName) : EndIf : SysFreeString_(ListName)

Define chart = AUIChart::Create(view, 0, 0, 200, 100, "Werte", AUIChart::#Type_Line)
AUIChart_Create() : Ran("AUIChart_Create")
AUIChart_SeriesAdd(chart) : Ran("AUIChart_SeriesAdd")
AUIChart_SeriesSetValues(chart) : Ran("AUIChart_SeriesSetValues")
AUIChart_SeriesSetColor(chart) : Ran("AUIChart_SeriesSetColor")
AUIChart_ValueAdd(chart) : Ran("AUIChart_ValueAdd")
AUIChart_ValueSet(chart) : Ran("AUIChart_ValueSet")
AUIChart_ValueGet(chart) : Ran("AUIChart_ValueGet")
AUIChart_ValueCount(chart) : Ran("AUIChart_ValueCount")
CheckQuad(AUI::ControlGetValue(chart), 1001, "ValueCount: die letzte Stelle")
AUIChart_ValueText(chart, label) : Ran("AUIChart_ValueText")
AUIChart_LabelSet(chart) : Ran("AUIChart_LabelSet")
AUIChart_RangeSet(chart) : Ran("AUIChart_RangeSet")
AUIChart_FormatSet(chart) : Ran("AUIChart_FormatSet")
Check(Bool(FindString(AUIChart::ValueText(chart, 1), "T€")), "FormatSet: Einheit im Text")
AUIChart_ZoomEnable(chart) : Ran("AUIChart_ZoomEnable")
AUIChart_ZoomSet(chart) : Ran("AUIChart_ZoomSet")
Check(Bool(AUIChart::ZoomFrom(chart) = 952 And AUIChart::ZoomTill(chart) = 1001), "ZoomSet: die letzten 50")
Define second = AUIChart::Create(view, 0, 0, 200, 100, "Zweites", AUIChart::#Type_Line), Dim copy.d(1001)
AUIChart::SeriesAdd(second, "") : AUIChart::SeriesSetValues(second, 0, copy())
AUIChart_ZoomFrom(chart, second) : Ran("AUIChart_ZoomFrom")
CheckQuad(AUIChart::ZoomFrom(second), 952, "ZoomFrom: beide zeigen dasselbe")
AUIChart_ZoomTill(chart) : Ran("AUIChart_ZoomTill")
AUIChart_TimeSet(chart) : Ran("AUIChart_TimeSet")
Check(Bool(IsNAN(AUIChart::TimeGet(chart, 1002)) = 0), "TimeSet: die neue Stelle hat eine Zeit")
AUIChart_TimeSetValues(chart) : Ran("AUIChart_TimeSetValues")
CheckQuad(AUIChart::TimeGet(chart, 6), Date(2026, 12, 7, 8, 0, 0), "TimeSetValues: der siebte Tag")
AUIChart_TimeGet(chart) : Ran("AUIChart_TimeGet")
AUIChart_Clear(chart) : Ran("AUIChart_Clear")

AUI_ControlSetAccessibleName(button) : Ran("AUI_ControlSetAccessibleName")
AUI_ControlSetAccessibleHeading() : Ran("AUI_ControlSetAccessibleHeading")
AUI_ControlSetAccessibleLandmark() : Ran("AUI_ControlSetAccessibleLandmark")
AUI_ControlSetAccessibleLive() : Ran("AUI_ControlSetAccessibleLive")
AUI_ViewSetAccessKeys() : Ran("AUI_ViewSetAccessKeys")

; Zeichnen: Die View zeigt nur noch dieses Control und fordert es an
AUI::CustomCreate(view, 0, 0, 200, 100, "Bild", AUI::#Role_Slider, @Paint(), picture)
RedrawWindow_(AUI::ViewWindow(view), 0, 0, #RDW_INVALIDATE | #RDW_UPDATENOW)
CheckQuad(Done("AUI_PathStroke"), #True, "die Beispiele zum Zeichnen liefen")

AUI_Shutdown() : Done("AUI_Shutdown") = #True
CheckQuad(AUI::LastError(), AUI::#ErrorCode_None, "Shutdown, Fehlercode")

; Jede Beispielprozedur in dieser Datei muss oben an der Reihe gewesen sein
Define source$ = PeekS(?Source, ?SourceEnd - ?Source, #PB_UTF8 | #PB_ByteLength), line$, name$, count
For i = 1 To CountString(source$, #LF$)
  line$ = StringField(source$, i, #LF$)
  If Left(line$, 13) = "Procedure AUI"
    name$ = StringField(StringField(line$, 1, "("), 2, " ") : count + 1
    If Done(name$) = #False : Check(#False, name$ + " wurde ausgeführt") : EndIf
  EndIf
Next
CheckQuad(MapSize(Done()), count, "alle Beispiele ausgeführt")

ClosePreferences()
SetCurrentDirectory(old$)
DeleteDirectory(folder$, "*.*", #PB_FileSystem_Recursive | #PB_FileSystem_Force)
TestEnd()

DataSection
  Form: : IncludeBinary "formular.svg" : FormEnd:
  Source: : IncludeBinary #PB_Compiler_File : SourceEnd:
EndDataSection
