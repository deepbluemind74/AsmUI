# AsmUI @VERSION@ – Referenz

AsmUI zeichnet moderne Controls in normale PureBasic-Fenster. Es gehört zum Programm, eine DLL ist
nicht nötig. Voraussetzung: PureBasic 6.50 x64 mit ASM- oder C-Backend, Windows 10 oder neuer. Für C, C# und andere
Sprachen gibt es `asmui.dll` und `asmui_svg.dll`, siehe „Andere Sprachen“.

## Einbinden

`AsmUI.pbi` und `asmui.obj` in einen gemeinsamen Ordner legen und die `.pbi` einbinden:

```purebasic
EnableExplicit
XIncludeFile "AsmUI\AsmUI.pbi"

Define view, button, event
If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 420, 200, "Demo", #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
view = AUI::ViewCreate(WindowID(0), 0, 0, 420, 200)
button = AUI::ButtonCreate(view, 20, 20, 150, 40, "Übernehmen")

Repeat
  event = WaitWindowEvent()
  If event = AUI::#Event And EventType() = AUI::#Event_Click And EventData() = button
    Debug "Geklickt"
  EndIf
Until event = #PB_Event_CloseWindow
AUI::Shutdown()
```

- **View:** Eine View ist die Fläche im Fenster, auf der die Controls liegen. Daneben haben normale
  Gadgets Platz, auch mehrere Views sind möglich.
- **Maße:** Alle Maße zählen wie bei Gadgets. Mit der Compiler-Option „Enable DPI aware executable“
  (`/DPIAWARE`) richtet sich die Darstellung nach dem Hauptbildschirm. Mit `/DPIWINDOWAWARE` folgt sie
  der Skalierung des Bildschirms, auf dem das Fenster gerade liegt.
- **Thread:** Alle Funktionen gehören in den Thread, der `AUI::Init()` aufgerufen hat.

Bei jeder Funktion steht ein kurzes Beispiel. `view` ist darin eine View, `event` das Ergebnis von `WaitWindowEvent()`, andere Namen
stehen für Controls, die es schon gibt. Variablen sind der Kürze halber nicht vereinbart, mit `EnableExplicit` gehört ein `Define` oder
`Protected` davor.

## Was sich nicht mehr ändert

Seit Version 1.0 gilt für alle Versionen, die mit 1 beginnen: Jede öffentliche Funktion behält Namen, Parameter und Ergebnis, jede Konstante
ihren Wert. Ein Programm für 1.0 lässt sich mit jeder späteren Version 1.x ohne Änderung übersetzen. Neues kommt nur dazu. Damit das
gutgeht, gilt für das Programm:

- **`AsmUI.pbi` und `asmui.obj` gehören zusammen,** beide immer aus derselben Version nehmen. `AUI::Version()` prüft das.
- **Neue Ereignisse und Nachrichten sind möglich.** Ein unbekannter `EventType()` wird übergangen, die Prozedur eines eigenen Controls gibt bei
  einer unbekannten Nachricht 0 zurück. Das geschieht von selbst, wenn nur behandelt wird, was das Programm kennt.
- **Übrige Werte sind für später reserviert.** Als Flag, Rolle, Design und so weiter nur übergeben, was hier steht, auch wenn anderes
  derzeit keinen Fehler ergibt.
- **Aussehen im Einzelnen ist nicht festgelegt:** Farbtöne, Abstände im Control und Textbreiten dürfen sich um Kleinigkeiten ändern. Ein Handle ist
  nur eine Kennung, sein Zahlenwert sagt nichts aus.

## Fehler

Scheitert eine Funktion, liefert sie 0 und `AUI::LastError()` den Grund. Ein falsches oder schon
freigegebenes Handle führt nie zum Absturz.

@CONSTANTS ErrorCode@

## Ereignisse

`WaitWindowEvent()` liefert `AUI::#Event`. `EventType()` sagt, was geschah, `EventData()` ist das Handle
des Controls und `EventWindow()` das Fenster. Gemeldet wird nur, was der Benutzer tut, nicht was das
Programm selbst setzt. Eine Ausnahme ist `#Event_Theme`, siehe „Hoher Kontrast“.

@CONSTANTS Event@

**Eingabetaste und Fokus.** Drei Ereignisse sind am Anfang aus, jede View schaltet sie für sich ein:

```purebasic
AUI::ViewEnableSubmit(view, #True)
AUI::ViewEnableFocus(view, #True)
AUI::ViewEnableLeave(view, #True)      ; seit 1.12, die anderen beiden seit 1.11

; in der Ereignisschleife
If event = AUI::#Event
  Select EventType()
    Case AUI::#Event_Submit             ; Eingabetaste in einem Textfeld oder Zahlenfeld
      If EventData() = suchfeld : Debug "Suche nach " + AUI::ControlGetText(suchfeld) : EndIf
    Case AUI::#Event_Focus              ; der Benutzer ist jetzt in diesem Control
      If EventData() = suchfeld : AUI::ControlSetText(status, "Name oder Ort eingeben") : EndIf
    Case AUI::#Event_Leave              ; er hat dieses Control verlassen
      If EventData() = plz And Len(AUI::ControlGetText(plz)) <> 5 : AUI::ControlSetText(status, "Die Postleitzahl hat fünf Ziffern") : EndIf
  EndSelect
EndIf
```

`#Event_Submit` kommt einmal je Tastendruck, im Zahlenfeld erst nach dem `#Event_Change` für einen neuen Wert. `#Event_Focus` kommt, wenn der
Benutzer bei einem Control ankommt, das die Tastatur vorher nicht hatte. Was der Klick oder die Taste dort auslöst, meldet sich danach. Verlässt er ein
Zahlenfeld, kommt dessen `#Event_Change` noch davor.

| Was geschieht | `#Event_Focus` | `#Event_Leave` |
|---|---|---|
| Klick, Tab, Pfeiltasten im Optionsfeld, Strg+Tab in Reitern, Alt+Buchstabe, Screenreader | ja | ja, vom vorigen Control |
| `ControlFocus`; das Programm versteckt oder sperrt das Control mit dem Fokus oder gibt es frei | nein, `ViewGetFocus` nennt das neue | nein |
| Wechsel zu einem Gadget | nein, das meldet PureBasic mit `#PB_EventType_Focus` | ja, auch nach `SetActiveGadget` |
| Wechsel zu einer anderen View im selben Fenster | nur die neue View | nur die alte View |
| zurück aus einem Gadget | ja, auch auf dasselbe Control | nein, das Gadget meldet PureBasic mit `#PB_EventType_LostFocus` |
| Wechsel in ein anderes Fenster, einen Dialog oder ein anderes Programm | nein | nein |
| Rückkehr ins Fenster, zum Beispiel aus einem Dialog | nein | nein |

**Eingaben prüfen:** `#Event_Leave` kommt, sobald der Benutzer ein Feld verlässt, nach dessen `#Event_Change` und vor dem `#Event_Focus` des neuen
Controls. Meist genügt ein Hinweis neben dem Feld. `ControlFocus` schickt ihn auch zurück, ohne dass sich dabei wieder ein Ereignis meldet. Das hält ihn
aber fest, auch wenn er gerade auf „Abbrechen“ klickt. Dieser Klick meldet sich danach trotzdem. Wer speichert, prüft dabei noch einmal alle Felder: Ein
Feld, in dem der Benutzer nie war, hat er auch nicht verlassen.

## Framework

@FUNCTIONS Init Shutdown LastError Version@

## View

@FUNCTIONS ViewCreate ViewResize ViewSetZoom ViewGetZoom ViewEnableZoom ViewGetFocus ViewEnableFocus ViewEnableLeave ViewEnableSubmit ViewWindow ObjectFree@

### Eine View als Bild

Schickt das Programm dem Fenster einer View `#WM_PRINTCLIENT`, zeichnet sie sich in ein Bild, zum Speichern oder Drucken:

```purebasic
GetClientRect_(AUI::ViewWindow(view), @innen.RECT)
CreateImage(0, innen\right, innen\bottom, 24)
dc = StartDrawing(ImageOutput(0))
SendMessage_(AUI::ViewWindow(view), #WM_PRINTCLIENT, dc, #PRF_CLIENT)
StopDrawing()
SaveImage(0, "fenster.bmp")
```

- **Das Bild** ist genau das, was auf dem Bildschirm steht, in echten Pixeln. Es ist auch dann vollständig, wenn die View verdeckt oder
  versteckt ist.
- **Nicht dabei** sind Gadgets des Programms und was gerade darüber offen ist, also Menüs, Klapplisten und Tooltips. Was aus einem
  Scrollbereich herausragt, fehlt wie auf dem Bildschirm.
- **Drucken:** Die View vergrößert sich dabei nicht selbst. Erst in ein Bild zeichnen, dann dieses mit `DrawImage()` in der gewünschten
  Größe auf `PrinterOutput()`.

## Controls anlegen

@FUNCTIONS LabelCreate ButtonCreate ImageCreate CheckboxCreate OptionCreate SwitchCreate SliderCreate KnobCreate ProgressCreate TextFieldCreate EditorCreate NumberFieldCreate GroupCreate@

Optionsfelder gehören über das Handle zusammen, nicht über die Reihenfolge:

```purebasic
klein = AUI::OptionCreate(view, 20, 20, 150, 28, "Klein", 0)       ; beginnt eine Gruppe
gross = AUI::OptionCreate(view, 20, 50, 150, 28, "Groß", klein)    ; gehört dazu
AUI::ControlSetValue(klein, 1)
```

In einen Gruppenrahmen kommen Controls genauso wie in einen Scrollbereich, siehe unten:

```purebasic
rahmen = AUI::GroupCreate(view, 20, 20, 300, 140, "Rechnung an")
AUI::TextFieldCreate(rahmen, 12, 40, 276, 30, "")                  ; 12, 40 ab der Ecke des Rahmens
```

Flags für `LabelCreate`, `#Label_Wrap` lässt sich mit den anderen verknüpfen:

@CONSTANTS Label@

## Controls benutzen

Passt eine Funktion nicht zum Control, liefert sie `#ErrorCode_WrongType`.

@FUNCTIONS ControlSetText@

### ControlGetText

`Text.s = AUI::ControlGetText(control.i)`

Liefert die Beschriftung oder den Inhalt des Textfelds, bei einem Fehler einen leeren Text.

@EXAMPLE AUI::ControlGetText@

@FUNCTIONS ControlSetValue ControlGetValue ControlSetRange ControlResize ControlGetX ControlGetY ControlGetWidth ControlGetHeight ControlShow ControlGetVisible ControlEnable ControlFocus ControlSetPicture@

## Schriften

Controls benutzen Segoe UI in der Größe 12. Eine andere Schrift legt das Programm einmal an und gibt sie beliebig vielen
Controls, jedem in seiner Größe. In einem eigenen Control wählt `PaintSetFont` die Schrift.

```purebasic
code = AUI::FontCreate("Consolas", 0, 0, 0)
AUI::ControlSetFont(AUI::EditorCreate(view, 20, 20, 400, 200, ""), code, 14)
AUI::ControlSetFont(AUI::LabelCreate(view, 20, 240, 400, 40, "Überschrift", 0), 0, 24)   ; nur größer
AUI::ObjectFree(code)                                              ; der Editor behält sie
```

- **Größe:** Sie zählt in denselben Einheiten wie die Maße und wächst mit der Skalierung und dem Zoom der View. Ein Control wird durch eine
  größere Schrift nicht größer, `FontTextWidth` und `FontTextHeight` sagen, wie viel Platz ein Text braucht.
- **Fehlende Schriften:** Gibt es die Schrift auf dem Rechner nicht, nimmt Windows eine andere, ohne Fehler. Zeichen, die einer Schrift
  fehlen, zum Beispiel Emoji, kommen wie überall in Windows aus einer anderen.
- **Welche Controls:** Label, Button, Checkbox, Schalter, Optionsfeld, Textfeld, Zahlenfeld und Editor. Listen, Tabellen, Reiter, Gruppenrahmen und
  Menüs bleiben bei der üblichen Schrift, `ControlSetFont` liefert dort `#ErrorCode_WrongType`.

**Eigene Schriftdateien** lädt `FontFromMemory`, ohne sie zu installieren. Soll die Schrift in der EXE stecken, liest
`FontFromMemory(?Schrift, ?SchriftEnde - ?Schrift, 0, 0, 0)` eine Datei, die mit `IncludeBinary` eingebunden ist.

- **Name:** Jede geladene Schrift gilt bis `Shutdown()` auch unter ihrem Namen, in `FontCreate` und für Text in SVG. Sie geht vor einer
  installierten mit demselben Namen. Es ist der Name der Familie, bei „Inter Bold“ also `Inter`.
- **Mehrere Stärken:** Normal, fett und kursiv sind meist eigene Dateien. Alle am Anfang laden, bevor ein Control sie benutzt, dann
  findet `FontCreate` zu jeder Stärke die richtige. Fehlt die fette Datei, macht Windows die normale künstlich fetter.
- **Formate:** TTF, OTF und TTC, aus einer TTC gehört das Handle zur ersten Familie. Webschriften (WOFF, WOFF2) vorher umwandeln. Was
  keine Schrift ist, ergibt `#ErrorCode_InvalidFont`.
- **Windows:** Nötig ist Windows 10 ab Version 1703, sonst ist der Fehlercode `#ErrorCode_System`.
- **Lizenz:** Nicht jede Schrift darf man mit einem Programm weitergeben.

@FUNCTIONS FontCreate FontFromMemory ControlSetFont FontTextWidth FontTextHeight@

@CONSTANTS Font@

## Scrollbereich

Überall, wo eine Create-Funktion die View erwartet, geht auch ein Scrollbereich. Das Control liegt dann
in dessen Inhalt, und `x` und `y` zählen ab der linken oberen Ecke des Inhalts:

```purebasic
bereich = AUI::ScrollAreaCreate(view, 20, 20, 300, 200)
For i = 0 To 99
  AUI::CheckboxCreate(bereich, 0, i * 32, 280, 28, "Eintrag " + i)
Next
```

Wie hoch der Inhalt ist, ergibt sich aus den Controls. Die Bildlaufleiste erscheint, sobald sie nötig ist,
und verdeckt rechts 14 Einheiten. Das Mausrad bewegt den Bereich unter der Maus; ist er am Ende, den
Bereich darum herum. Kommt der Fokus auf ein Control, das nicht zu sehen ist, scrollt es ins Bild.
Eine Spalte mit `LayoutFill` nutzt den Bereich in der ganzen Breite und lässt der Leiste ihren Platz.

Was rechts über den Bereich hinausragt, ist zunächst abgeschnitten. Mit `AUI::ScrollAreaSetHorizontal(bereich, #True)`
scrollt er auch waagerecht, und unten erscheint bei Bedarf eine zweite Leiste. Eine Spalte mit `LayoutFill` ist dann
mindestens so breit wie ihre Einträge. Für die Seiten eines Reiters geht das genauso.

@FUNCTIONS ScrollAreaCreate ScrollAreaSetHorizontal ControlSetScrollX ControlGetScrollX ControlReveal@

## Reiter

```purebasic
reiter    = AUI::TabsCreate(view, 20, 20, 400, 260)
allgemein = AUI::TabsAdd(reiter, "Allgemein")
farben    = AUI::TabsAdd(reiter, "Farben")
AUI::CheckboxCreate(allgemein, 12, 12, 300, 28, "Beim Start öffnen")   ; liegt auf der ersten Seite
AUI::SliderCreate(farben, 12, 12, 300, 28, 0, 255)
AUI::ControlSetValue(reiter, 1)                                        ; zeigt die zweite
```

Eine Seite ist ein Scrollbereich: Sie scrollt, wenn ihr Inhalt höher ist, und eine Spalte mit `LayoutFill`
füllt sie aus. Die Reiter selbst sind 36 Einheiten hoch. Sind sie zusammen breiter als die Fläche, werden
alle schmaler und kürzen ihren Text. Controls auf einer verborgenen Seite behalten ihren Zustand, bekommen aber
weder Fokus noch Maus.

`#Event_Change` kommt vom Handle aus `TabsCreate`, `ControlGetValue` nennt dann die neue Seite. Die Handles
der Seiten sind für ihre Controls da, dazu gehen `ControlSetText`, `ControlGetText`, `ControlEnable` und
`ControlSetTooltip` für den Reiter sowie `ObjectFree`.

**Schließen.** Nach `TabsSetClosable` steht in jedem Reiter ein Kreuz. Will der Benutzer eine Seite schließen, kommt `#Event_Close`, und das
Programm entscheidet. Schließen heißt, sie mit allem darin freizugeben; war sie zu sehen, erscheint die nächste:

```purebasic
AUI::TabsSetClosable(reiter, #True)      ; alle, auch die später angelegten
AUI::TabsSetClosable(allgemein, #False)  ; diese eine nicht

; in der Ereignisschleife
If event = AUI::#Event And EventType() = AUI::#Event_Close
  AUI::ObjectFree(EventData())           ; oder vorher fragen, ob gesichert werden soll
EndIf
```

Entf auf dem Reiter und Strg+F4 von überall in der Seite melden dasselbe, ebenso die mittlere Maustaste. Wird es eng, verschwinden die Kreuze,
der Rest geht weiter.

**Verschieben.** Nach `TabsSetMovable` zieht der Benutzer die Reiter mit der Maus oder verschiebt sie mit Strg+Umschalt+Pfeil. Dann
ändern sich die Nummern der Seiten, ihre Handles bleiben. `#Event_Move` kommt einmal am Ende.

**Kontextmenü (seit 1.8).** Nach `TabsEnableMenu` melden Rechtsklick, Menütaste und Umschalt+F10 auf einem Reiter `#Event_Menu`:

```purebasic
AUI::TabsEnableMenu(reiter, #True)

; in der Ereignisschleife
If event = AUI::#Event And EventType() = AUI::#Event_Menu
  seite = EventData()          ; merken, bis der Benutzer im Menü wählt
  AUI::MenuShow(menu, seite)   ; unter dem Reiter, mit 0 an der Maus
EndIf
```

Ein Rechtsklick wählt den Reiter nicht, das kann das Programm mit `ControlSetValue` und `TabsGetIndex` selbst tun. Neben den Reitern, auf einem gesperrten
und in der Seite bekommt das Fenster wie sonst `#WM_CONTEXTMENU`.

**Reiter links (seit 1.10).** Mit `TabsSetVertical` stehen die Reiter links untereinander, die Seite rechts daneben in der vollen Höhe:

```purebasic
AUI::TabsSetVertical(reiter, #True)
```

Alle Reiter sind so breit wie der breiteste, höchstens aber halb so breit wie die Fläche. Reicht die Höhe nicht für 36 Einheiten je Reiter, werden
alle flacher; ab etwa 20 Einheiten wird der Text eng. Pfeil auf und ab wählen den nächsten, mit Strg und Umschalt verschieben sie ihn. Alles andere
bleibt gleich, und umstellen lässt es sich jederzeit.

In einer Oberfläche aus SVG wird keine Seite schmaler als im Entwurf. Mit Reitern links
braucht sie deshalb um den Streifen mehr Breite, sonst ist rechts etwas abgeschnitten.

@FUNCTIONS TabsCreate TabsAdd TabsCount TabsGetPage TabsGetIndex TabsMove TabsSetClosable TabsSetMovable TabsEnableMenu TabsSetVertical@

## Liste

```purebasic
liste = AUI::ListCreate(view, 20, 20, 200, 180)
For i = 1 To 100000
  AUI::ListAdd(liste, "Eintrag " + i)
Next
AUI::ControlSetValue(liste, 0)                ; wählt den ersten
```

Eine Zeile ist 28 Einheiten hoch. Auch bei sehr vielen Einträgen kostet das Zeichnen nur die sichtbaren.
`#Event_Change` heißt, der Benutzer hat einen anderen Eintrag gewählt; `ControlGetValue` nennt ihn.

`ListSetPicture` setzt ein Bild vor einen Eintrag, bei der ComboBox genauso. Alle Texte rücken dann so weit
ein, dass sie untereinander stehen. Ein Bild darf bei beliebig vielen Einträgen stehen.

Mit `ListSetMultiSelect` wählt der Benutzer mehrere Einträge. `ControlGetValue` nennt dann den, auf dem er
steht, gewählt sind diese:

```purebasic
AUI::ListSetMultiSelect(liste, #True)
; ...
zeile = AUI::ListNextSelected(liste, -1)
While zeile >= 0
  Debug AUI::ListGetText(liste, zeile)
  zeile = AUI::ListNextSelected(liste, zeile)
Wend
```

**Kontextmenü (seit 1.9).** Nach `ListEnableMenu` melden Rechtsklick, Menütaste und Umschalt+F10 in einer Liste oder Tabelle `#Event_Menu`:

```purebasic
AUI::ListEnableMenu(liste, #True)

; in der Ereignisschleife
If event = AUI::#Event And EventType() = AUI::#Event_Menu And EventData() = liste
  If AUI::ListMenuRow(liste) >= 0   ; -1 = freie Fläche unter den Zeilen
    AUI::MenuShow(menu, liste)      ; an der Maus, mit der Tastatur unter der Zeile
  EndIf
EndIf
```

Der Rechtsklick wählt die Zeile wie ein Klick, `#Event_Change` kommt dann zuerst. Ist sie bei Mehrfachauswahl schon gewählt, bleibt die Auswahl,
und das Menü gilt für alle gewählten. `ListMenuRow` nennt die Zeile auch dann noch, wenn der Benutzer im Menü gewählt hat. `MenuShow` öffnet nach jedem
`#Event_Menu` einmal an der Maus oder unter der Zeile, sonst wie bei anderen Controls unter der ganzen Liste. Auf der Überschrift einer Tabelle, auf den Bildlaufleisten und in einer
gesperrten Liste bekommt das Fenster wie sonst `#WM_CONTEXTMENU`.

@FUNCTIONS ListCreate ListAdd ListInsert ListRemove ListClear ListCount ListSetText ListSetPicture ListSetData ListGetData ListSetMultiSelect ListSelect ListIsSelected ListSelectedCount ListNextSelected ListEnableMenu ListMenuRow@

### ListGetText

`Text.s = AUI::ListGetText(list.i, index.l)`

Liefert den Text eines Eintrags, bei einem Fehler einen leeren Text. Bei einer Tabelle ist es der Text der ersten
Spalte.

@EXAMPLE AUI::ListGetText@

## Tabelle

```purebasic
tabelle = AUI::TableCreate(view, 20, 20, 420, 240)
AUI::TableAddColumn(tabelle, "Artikel", 180, AUI::#Column_Left)
AUI::TableAddColumn(tabelle, "Lager", 90, AUI::#Column_Center)
AUI::TableAddColumn(tabelle, "Preis", 90, AUI::#Column_Right | AUI::#Column_Number)
For i = 1 To 100000
  AUI::ListAdd(tabelle, "Artikel " + i + #LF$ + "Halle " + Str(i % 7) + #LF$ + StrF(i * 0.25, 2))
  AUI::ListSetData(tabelle, i - 1, i)                             ; Nummer des Datensatzes
Next
```

Eine Tabelle ist eine Liste mit Spalten. `Chr(10)` trennt die Spalten einer Zeile wie beim ListIconGadget. Alle
Funktionen für Listen gelten auch hier: `ListInsert`, `ListRemove`, `ListCount`, `ListSetPicture` für ein Bild in der
ersten Spalte, `ListSetMultiSelect`, `ListEnableMenu` für ein Kontextmenü und so weiter. `#Event_Change` und `#Event_Click` kommen wie bei der Liste.

@CONSTANTS Column@

- **Sortieren:** Ein Klick auf eine Überschrift sortiert aufsteigend, der nächste absteigend, danach kommt `#Event_Sort`.
  Zeilen mit gleichem Inhalt behalten dabei ihre Reihenfolge. Wer erst nach Preis und dann nach Lager sortiert, sieht also
  in jedem Lager die Preise geordnet. Ein Datum sortiert richtig, wenn es mit dem Jahr beginnt, zum Beispiel `2026-12-24`,
  in einer Spalte ohne `#Column_Number`.
- **Zahlen:** Mit `#Column_Number` zählt die erste Zahl in der Zelle, Text davor und dahinter stört nicht: `€ 4,99`, `Regal 12`.
  Ein Strich ist nur dann ein Minus, wenn er nicht direkt hinter einem Buchstaben oder einer Ziffer steht, `A-12` ist also 12. Punkt und
  Komma gelten beide. Kommen beide vor, ist das letzte das Dezimalzeichen; steht dasselbe mehrmals da, gliedert es Tausender. Gibt es nur ein einziges
  und folgen genau drei Ziffern, entscheidet Windows: `1.234` ist auf einem deutschen Rechner 1234, auf einem englischen 1,234. Nach einer 0 oder
  mehr als drei Ziffern kann es nur das Dezimalzeichen sein, `0.125` ist überall ein Achtel. Vorsicht mit `StrD(x, 3)`, das immer einen Punkt schreibt:
  Zwei oder vier Stellen sind überall eindeutig. Zellen ohne Zahl kommen aufsteigend zuerst.
- **Zeilen wiederfinden:** Beim Sortieren ändern sich die Nummern der Zeilen. Was zu welcher gehört, sagt `ListGetData`:

```purebasic
If event = AUI::#Event And EventType() = AUI::#Event_Change And EventData() = tabelle
  Debug "Datensatz " + AUI::ListGetData(tabelle, AUI::ControlGetValue(tabelle))
EndIf
```

- **Breite:** Am rechten Rand einer Überschrift zieht der Benutzer die Spalte breiter oder schmaler, mindestens auf 24.
  Damit sie beim nächsten Start wieder so ist, speichert das Programm am Ende `TableGetColumnWidth`.
- **Waagerecht scrollen:** Sind die Spalten zusammen breiter als die Tabelle, erscheint unten eine zweite Leiste. Dazu gehören
  `ControlSetScrollX` und `ControlGetScrollX`.

Ein fertiges Beispiel ist `examples\Deutsch\Tabelle.pb`.

@FUNCTIONS TableCreate TableAddColumn TableColumnCount TableSetColumnTitle TableSetColumnWidth TableGetColumnWidth TableSetText TableSort TableSortedBy TableIsDescending@

### TableGetText

`Text.s = AUI::TableGetText(table.i, row.l, column.l)`

Liefert den Text einer Zelle, bei einem Fehler einen leeren Text.

@EXAMPLE AUI::TableGetText@

## ComboBox

```purebasic
combo = AUI::ComboCreate(view, 20, 20, 200, 30)
AUI::ListAdd(combo, "Hell")
AUI::ListAdd(combo, "Dunkel")
AUI::ControlSetValue(combo, 0)
```

Die Einträge verwalten dieselben Funktionen wie bei der Liste. Aufgeklappt sind höchstens acht Zeilen zu
sehen, das Übrige scrollt. Ändert das Programm währenddessen Einträge oder Auswahl, klappt sie zu.

@FUNCTIONS ComboCreate@

## Menü

```purebasic
menu    = AUI::MenuCreate(view)
oeffnen = AUI::MenuAdd(menu, "Öffnen" + Chr(9) + "Strg+O")
AUI::MenuAdd(menu, "")                        ; Trennlinie
raster  = AUI::MenuAdd(menu, "Raster zeigen")
AUI::ControlSetValue(raster, 1)               ; mit Häkchen

AUI::MenuShow(menu, button)                   ; klappt unter einem Button auf
AUI::MenuShow(menu, 0)                        ; an der Maus, zum Beispiel bei #WM_CONTEXTMENU
AUI::MenuShow(menu, seite)                    ; unter dem Reiter dieser Seite
AUI::MenuShow(menu, liste)                    ; nach #Event_Menu an der Maus oder unter der Zeile
```

Wählt der Benutzer einen Eintrag, meldet dieser `#Event_Click`. Das Häkchen ändert sich dabei nicht von
selbst. `MenuAddSub` hängt statt eines Eintrags ein Untermenü an.

Eine Menüleiste enthält Menüs, die sofort aufklappen. Sie gehört an den oberen Rand der View:

```purebasic
leiste = AUI::MenuBarCreate(view, 0, 0, 600, 32)
datei  = AUI::MenuAddSub(leiste, "&Datei")      ; Alt+D öffnet es
neu    = AUI::MenuAdd(datei, "&Neu" + Chr(9) + "Strg+N")
export = AUI::MenuAddSub(datei, "&Exportieren") ; ein Untermenü
png    = AUI::MenuAdd(export, "als &PNG")
```

Alt oder F10 allein geht in die Leiste, auch wenn ein Gadget von PureBasic im selben Fenster den Fokus hat.
Die Unterstriche sind wie in Windows erst zu sehen, wenn der Benutzer die Tastatur nimmt. `&` hat nur in
Menüs diese Bedeutung, in der Beschriftung anderer Controls ist es ein gewöhnliches Zeichen. Wie lange die Maus
auf einem Eintrag ruhen muss, bis sein Untermenü aufklappt, bestimmt ebenfalls Windows. Gibt es im
Fenster mehrere Leisten, gilt die zuerst angelegte.

@FUNCTIONS MenuCreate MenuAdd MenuAddSub MenuShow MenuBarCreate@

## Tooltip

An einem Eintrag eines Menüs kann er erklären, was dieser tut oder warum er gerade gesperrt ist. Bei einem Eintrag mit Untermenü ist
er selten zu sehen, weil das Untermenü meist vorher aufgeht. Screenreader bekommen den Tooltip als Hilfetext, auch wenn ihn die
Maus nicht zeigt.

@FUNCTIONS ControlSetTooltip@

## Textfeld

@FUNCTIONS TextFieldSelect TextFieldReplace TextFieldSelectionStart TextFieldSelectionLength TextFieldSetPassword TextFieldSetReadOnly TextFieldSetFrame@

Ein Rechtsklick, die Menütaste oder Umschalt+F10 öffnen im Textfeld ein Kontextmenü. Es ist deutsch, wenn
Windows deutsch eingestellt ist, sonst englisch; die Windows-Funktion `SetThreadUILanguage` ändert das für das Programm, in
PureBasic mit `Import "kernel32.lib"`. Reiter, Listen und Tabellen
melden sich auf Wunsch mit `#Event_Menu`, siehe `TabsEnableMenu` und `ListEnableMenu`. Bei allen anderen Controls bekommt das übergeordnete
Fenster die Nachricht `#WM_CONTEXTMENU`. Dort lässt sich mit `MenuShow` ein eigenes Menü öffnen.

Die Eingabetaste meldet sich mit `#Event_Submit`, wenn die View es mit `ViewEnableSubmit` erlaubt, siehe „Ereignisse“.

`TextFieldReplace` fügt Text am Cursor ein oder ersetzt die Auswahl, auch im Editor. Anders als nach `ControlSetText` kann der Benutzer
das mit Strg+Z zurücknehmen. So wird alles auf einmal ersetzt, als ein Schritt:

```purebasic
neu$ = ReplaceString(AUI::ControlGetText(notiz), "alt", "neu")
AUI::TextFieldSelect(notiz, 0, -1)
AUI::TextFieldReplace(notiz, neu$)
```

## Editor

@FUNCTIONS EditorSetWrap EditorAppend@

Der Editor ist ein Textfeld mit mehreren Zeilen. `ControlGetText`, `ControlSetText`, `TextFieldSelect`, `TextFieldReplace`,
`TextFieldSelectionStart`, `TextFieldSelectionLength`, `TextFieldSetReadOnly` und `TextFieldSetFrame` gehen bei ihm genauso, auch
Kontextmenü, Rückgängig und Eingabemethoden.

```purebasic
notiz = AUI::EditorCreate(view, 20, 20, 400, 200, "Erste Zeile" + #LF$ + "Zweite Zeile")
zeilen = CountString(AUI::ControlGetText(notiz), #LF$) + 1

protokoll = AUI::EditorCreate(view, 20, 240, 400, 120, "")
AUI::TextFieldSetReadOnly(protokoll, #True)
AUI::EditorSetWrap(protokoll, #False)
AUI::EditorAppend(protokoll, "Gestartet" + #LF$)                   ; scrollt mit, solange das Ende zu sehen ist
```

**Zeilen.** Im Text steht für jeden Zeilenumbruch ein Zeichen, `#LF$`, auch wenn er mit `#CRLF$` gesetzt oder eingefügt
wurde. Dadurch zählt `TextFieldSelect` dieselben Zeichen wie `Mid` und `FindString`, nur ab 0 statt ab 1:
`TextFieldSelect(notiz, FindString(text$, "x") - 1, 1)` wählt den ersten Treffer. In die Zwischenablage kopiert der Editor
`#CRLF$`, wie es andere Programme erwarten. Wer den Text als Datei speichert, schreibt je nach Bedarf
`ReplaceString(text$, #LF$, #CRLF$)`.

**Tabulator.** Tab wechselt wie überall das Control, damit niemand in einem Editor festsitzt. Einen Tabulator fügt
Strg+Tab ein, in einem Reiter wechselt das dessen Seite; Einfügen aus der Zwischenablage geht immer.

**Lange Texte.** Ein Editor fasst 16.777.216 Zeichen. Mehr lehnt `ControlSetText` mit `#ErrorCode_TextTooLong` ab, und der
alte Text bleibt. Gesetzt wird nur, was zu sehen ist. Auf einem i7-12700K dauert ein Tastendruck bis zum fertigen Bild:

| Text | üblich | längster |
|---|---|---|
| 1.000 bis 1.000.000 Zeichen | 0,4 bis 0,6 ms | 2 ms |
| 16 Millionen Zeichen in Zeilen zu 80 | 0,5 bis 2,4 ms | 8 ms |
| 16 Millionen Zeichen in einer einzigen Zeile, mit Umbruch | 5 ms | 25 ms |
| dasselbe ohne Umbruch | 5 ms | 110 ms |

Der Text belegt 2,2 Byte je Zeichen, beim Schreiben wegen der Reserve bis zu 3,6. Rückgängig reicht 1.000 Schritte zurück und merkt
sich dafür höchstens 16 Millionen Zeichen. Weil nicht jede Reihe gesetzt ist, schätzt die Bildlaufleiste in langen Texten mit Umbruch
deren Zahl und wird beim Scrollen genauer. Ohne Umbruch kennt sie nur die Breite der Zeilen, die schon einmal zu sehen
waren. Eine Zeile mit mehr als 4096 Zeichen teilt der Editor auch ohne Umbruch, möglichst an einem Leerzeichen.

Für ein Protokoll ist `EditorAppend` der richtige Weg. `ControlSetText` mit dem ganzen Text baut alles neu auf, setzt den Cursor
an den Anfang und leert den Verlauf.

Ein fertiges Beispiel ist `examples\Deutsch\Notizen.pb`.

## Zahlenfeld

@FUNCTIONS NumberFieldSetDecimals NumberFieldSetStep@

```purebasic
preis = AUI::NumberFieldCreate(view, 20, 20, 120, 30, 0, 100000)   ; 0,00 bis 1000,00
AUI::NumberFieldSetDecimals(preis, 2)
AUI::NumberFieldSetStep(preis, 25)                                 ; die Pfeile zählen in Schritten von 0,25
AUI::ControlSetValue(preis, 1995)                                  ; 19,95
Debug AUI::ControlGetValue(preis) / 100.0
```

Weil Wert und Bereich 32 Bit haben, reicht es mit zwei Stellen bis rund 21 Millionen. Eingefügter Text wird nur
übernommen, wenn er ganz als Zahl passt: Aus „1.234,50“ mit Tausenderpunkt wird nichts anderes.

## Fotos und andere Bilder

`PictureLoad` liest PNG, JPEG, BMP, TIFF und GIF, `PictureFromImage` übernimmt ein Bild von PureBasic. Danach geht es überall, wo auch
eines aus SVG geht: in `ImageCreate`, `ControlSetPicture`, `ListSetPicture` und in eigenen Controls mit `PaintPicture`. Einen Decoder wie
`UsePNGImageDecoder()` braucht `PictureLoad` nicht, das erledigt Windows.

```purebasic
foto = AUI::PictureLoad("urlaub.jpg")
AUI::ImageCreate(view, 20, 20, 300, 200, foto)
AUI::ObjectFree(foto)                        ; das Control zeigt es weiter
```

- **Größe:** Ein Foto erscheint so groß, wie es in die Fläche passt, ohne es zu verzerren. Beim Verkleinern zählt jedes Pixel mit, feine
  Muster flimmern deshalb nicht. Passt es genau, bleibt jedes Pixel, wie es ist.
- **Speicher:** Jedes Pixel braucht vier Byte, ein Foto mit 24 Millionen Pixeln also 96 MB. Zeigt ein Programm viele kleine Vorschaubilder,
  verkleinert es sie besser vorher mit `ResizeImage()` und nimmt `PictureFromImage`.
- **Grenzen:** Mehr als 64 Millionen Pixel oder 1 GB große Dateien ergeben `#ErrorCode_PictureTooBig`. Kaputte und abgeschnittene Dateien ergeben
  `#ErrorCode_InvalidPicture`, fehlende `#ErrorCode_FileNotFound`.
- **Drehung:** Steht in einem JPEG oder TIFF, wie herum die Kamera gehalten wurde, kommt das Foto aufrecht. In PNG gilt diese Angabe nicht.
- **Nicht beachtet** werden Farbprofile und alle weiteren Bilder in GIF und TIFF. Formate wie WebP oder HEIC gehen nur, wenn Windows sie auf
  dem Rechner lesen kann, zugesagt sind sie nicht.

@FUNCTIONS PictureLoad PictureFromImage PictureWidth PictureHeight@

## Bilder aus SVG

AsmUI liest SVG-Dateien und zeichnet sie in jeder Größe scharf, als eigenes Control oder als Icon in einem
Button. Der Leser steckt in `AsmUI_Svg.pbi`. Diese Datei statt `AsmUI.pbi` einbinden, das Programm wird
dadurch rund 350 KB größer.

```purebasic
XIncludeFile "AsmUI\AsmUI_Svg.pbi"

bild = AUISvg::Load("speichern.svg")
AUI::ImageCreate(view, 20, 20, 64, 64, bild)
AUI::ControlSetPicture(button, bild)
AUI::ObjectFree(bild)                        ; beide Controls zeigen es weiter
```

Soll das SVG im Programm stecken, liest `AUISvg::Parse(PeekS(?Bild, ?BildEnde - ?Bild, #PB_UTF8 | #PB_ByteLength))`
eine Datei, die mit `IncludeBinary` eingebunden ist.

Unterstützt werden alle Grundformen und Pfade, Gruppen, `use` und `symbol`, `transform`, `viewBox`, Flächen
und Konturen, auch gestrichelte, Deckkraft, lineare und radiale Verläufe, rechteckige Ausschnitte und einfache
Regeln in `<style>`. Nicht gezeichnet werden eingebettete Bilder, Filter, Masken, Muster und Pfeilspitzen. Wie im Browser ist von `symbol`
und einem inneren `svg` nur zu sehen, was in ihrer Fläche liegt, außer mit `overflow="visible"`. Sind sie schräg gedreht, gilt das kleinste
gerade Rechteck darum, und `Report()` nennt `gedrehter Ausschnitt`. Selbst vereinbarte Abkürzungen
(`<!ENTITY name "...">`) wirken in Attributen, im Text einer Zeichnung bleiben sie als `&name;` stehen.

**SVG aus fremder Quelle** darf beliebig kaputt sein: Was nicht geht, liefert 0 und einen Fehlercode. Zu groß, zu tief verschachtelt oder zu
aufwendig bedeutet `#ErrorCode_PictureTooBig`. Eine kleine Datei kann trotzdem lange dauern, denn mit `use` und Strichmustern beschreiben wenige
Zeichen Tausende Formen. Wer Dateien von Unbekannten öffnet, sollte damit rechnen, dass eine absichtlich bösartige das Fenster aufhält: beim Lesen
einige Sekunden, beim Zeichnen in einer großen Fläche auch länger. Mit eingeschaltetem Debugger dauert das Lesen ein Mehrfaches.

**Gestrichelte Linien** folgen `stroke-dasharray`, `stroke-dashoffset` und `pathLength`. Durchgezogen bleibt eine Linie,
wenn ihr Muster ungültig ist oder mehr als 128 Längen hat, dann nennt es `Report()`, und wenn mehr als 65.536 Striche und
Lücken entstünden.

**Text** in der Zeichnung wird zu einer Form wie jede andere: Drehen, Verläufe und Konturen funktionieren. Es
gelten Schriftart, Größe, Stärke, kursiv, `letter-spacing`, `text-anchor`, `dominant-baseline`, `tspan` mit
eigenem Platz und `text-decoration` für Striche unter, über und durch den Text. Zu beachten ist:

- Fehlt die Schrift auf dem Rechner und unter denen aus `FontFromMemory`, erscheint die nächste aus `font-family`, sonst Segoe UI. Dann ist der Text
  anders breit, und `Report()` nennt die Schrift.
- Schriften, die im SVG stecken, Text an einem Pfad und automatischer Umbruch werden nicht unterstützt.
- Striche am Text liegen, wo die Schrift es vorgibt. Gepunktete, gewellte und doppelte erscheinen als einfacher
  Strich, eine eigene Dicke oder ein eigener Abstand gilt nicht. `Report()` nennt beides.
- Sehr kleine Schrift wirkt etwas weicher als die eines Labels.
- Screenreader lesen den Text eines Bildes nicht. Seinen Sinn nennt `AUI::ControlSetAccessibleName`. Anders ist es im
  Hintergrund einer Oberfläche, siehe „Oberfläche aus SVG“.

### Farben des Designs in SVG

Eine Farbe in der Zeichnung kann aus dem Design kommen. Sie wechselt dann mit hell und dunkel, mit eigenen
Farben und mit dem hohen Kontrast von Windows, in Bildern, Icons und Oberflächen. Eine Datei reicht so für alle Designs.

| Name | Farbe |
|---|---|
| `theme-background` | Grund der View |
| `theme-surface` | Fläche von Buttons und Karten |
| `theme-field` | Grund von Eingabefeldern und Listen |
| `theme-text` | Schrift |
| `theme-border` | Ränder und Linien |
| `theme-accent` | Akzentfarbe |
| `theme-accent-text` | Schrift auf der Akzentfarbe |
| `theme-disabled-text` | Schrift gesperrter Controls |

Es sind dieselben Farben wie bei `ThemeGetColor`. Es gibt zwei Schreibweisen, beide für Flächen, Konturen und Verläufe:

- **Im Zeichenprogramm als Farbmuster.** In Inkscape bei „Füllung und Kontur“ die Art „Farbmuster“ wählen und das Farbmuster
  `theme-accent` nennen. Seine Farbe gilt im Zeichenprogramm, in AsmUI gilt die des Designs. Allgemein ist das ein Verlauf mit
  nur einer Farbe, dessen `id` oder Bezeichnung so heißt.
- **Von Hand als Variable:** `fill="var(--theme-accent, #0067c0)"`. Die zweite Farbe gilt in Browsern. Inkscape zeigt
  solche Flächen schwarz, lässt die Angabe beim Speichern aber stehen.

```xml
<rect width="560" height="60" fill="var(--theme-accent, #0067c0)"/>
<text x="20" y="38" fill="var(--theme-accent-text, #fff)">Einstellungen</text>
```

Einen vertippten Namen nennt `AUISvg::Report()` als `Farbe --theme-akzent`. Was bei hohem Kontrast gilt, steht unter „Hoher
Kontrast“. Beispiele sind `examples\Deutsch\SvgFormular.pb` mit Farbmustern und `examples\Deutsch\SvgReiter.pb` mit Variablen.

### AUISvg::Load

`Ergebnis.i = AUISvg::Load(file$)`

Liest ein Bild aus einer SVG-Datei, höchstens 16 MB groß.

**Ausgabe:** Handle des Bildes, bei Fehler 0

@EXAMPLE AUISvg::Load@

### AUISvg::Parse

`Ergebnis.i = AUISvg::Parse(svg$)`

Liest ein Bild aus einem Text, der das SVG enthält.

**Ausgabe:** Handle des Bildes, bei Fehler 0

@EXAMPLE AUISvg::Parse@

### AUISvg::Report

`Text.s = AUISvg::Report()`

Nennt, was im zuletzt gelesenen SVG nicht unterstützt ist, je Zeile mit der Anzahl, zum Beispiel
`filter: 2` oder `Schrift Frutiger: 1`, bei einer Oberfläche auch fragliche Namen wie `doppelter Name button-save: 1`. Leer bedeutet:
Es gibt nichts zu melden. Nach 1000 verschiedenen Zeilen zählt `weitere` den Rest.

@EXAMPLE AUISvg::Report@

## Oberfläche aus SVG

Ein ganzes Formular lässt sich in Inkscape, Figma oder einem anderen Zeichenprogramm gestalten. Für jedes
Control liegt dort ein Rechteck oder eine Gruppe, deren Name sagt, was daraus wird. Alles ohne einen
solchen Namen bleibt Bild und liegt als Hintergrund darunter.

```xml
<svg xmlns="http://www.w3.org/2000/svg" width="420" height="200">
  <rect id="back-card-lrtb" x="10" y="10" width="400" height="180" rx="8" fill="#fff"/>
  <text id="label-name" x="30" y="50">Name</text>
  <rect id="field-name-lr" x="100" y="30" width="290" height="30"/>
  <g id="button-save-rb"><rect x="270" y="140" width="120" height="34"/><text>Speichern</text></g>
</svg>
```

```purebasic
XIncludeFile "AsmUI\AsmUI_Svg.pbi"

gui = AUISvg::GuiLoad(view, "formular.svg")
AUI::LayoutFill(gui, 0)                      ; wächst mit der View
speichern = AUISvg::GuiControl(gui, "button-save")
name      = AUISvg::GuiControl(gui, "field-name")
```

Der Name besteht aus Art, eigenem Namen und auf Wunsch den Rändern: `button-save-rb`. In Inkscape ist das die
Bezeichnung oder die ID in den Objekteigenschaften, in Figma der Name der Ebene (beim Export „id“-Attribut
einschalten). Groß- und Kleinschreibung ist egal.

| Name | Ergebnis |
|---|---|
| `label-…` | Label. Es darf auch direkt ein Text sein, dann steht es an dessen Stelle |
| `button-…` | Button |
| `checkbox-…`, `switch-…` | Checkbox, Schalter |
| `option-farbe-rot` | Optionsfeld. Alle mit demselben Mittelteil, hier `option-farbe-`, gehören zu einer Gruppe |
| `field-…`, `password-…`, `readonly-…` | Textfeld, Passwortfeld, Nur-Lesen-Feld |
| `editor-…` | Editor; mehrere Zeilen setzt das Programm mit `ControlSetText` |
| `number-…` | Zahlenfeld von 0 bis 100 |
| `slider-…`, `knob-…`, `progress-…` | Slider, Drehregler, Fortschrittsbalken von 0 bis 100 |
| `list-…`, `combo-…` | Liste, ComboBox; die Einträge fügt das Programm mit `ListAdd` hinzu |
| `table-…` | Tabelle; die Spalten fügt das Programm mit `TableAddColumn` hinzu |
| `menubar-…` | Menüleiste; die Menüs fügt das Programm mit `MenuAddSub` hinzu |
| `group-…` | Gruppenrahmen mit den Controls, die in dieser Gruppe der Zeichnung liegen |
| `tabs-…`, darin `page-…` | Reiter und ihre Seiten |
| `scroll-…` | Scrollbereich |
| `image-…` | Bild-Control, das genau diesen Teil der Zeichnung zeigt |
| `back-…` | bleibt Hintergrund, geht aber mit der Größe mit, siehe Ränder |

Den Bereich 0 bis 100 ändert `ControlSetRange`.

**Ränder.** Die Buchstaben am Ende sagen, woran etwas haftet, wenn die Oberfläche größer wird als der
Entwurf: `l` links, `r` rechts, `t` oben, `b` unten. `lr` wird also breiter, `rb` bleibt in der rechten
unteren Ecke, ohne Angabe gilt links oben. Eine Fläche `back-…-lr` wird breiter, ohne dass sich runde Ecken
oder Linien verziehen; bei einer Gruppe gilt das für alles darin, auch für Controls ohne eigene Ränder. Text
darin wird nicht breiter: Er rückt mit dem Rand, auf dessen Seite er steht, über der Mitte bleibt er mittig.
Kleiner als der Entwurf wird nichts, dann ist nur ein Ausschnitt zu sehen.

**Behälter.** Gruppenrahmen, Seiten und Scrollbereiche enthalten, was in ihrer Gruppe der Zeichnung einen Namen
hat, jedes an der Stelle, an der es gezeichnet ist. Auch Behälter dürfen darin liegen. Alles ohne Namen ist nur
Platzhalter: Seine Fläche bestimmt die Größe, gezeichnet wird es nicht. Was zu sehen sein soll, heißt
`image-…` oder `back-…`. Ränder zählen innerhalb eines Behälters bis zu dessen Rand.

```xml
<g id="tabs-main-lrtb"><rect x="20" y="20" width="400" height="260"/>
  <g id="page-allgemein"><title>Allgemein</title>
    <g id="group-kunde"><rect x="36" y="70" width="180" height="90"/><text x="44" y="82">Kunde</text>
      <rect id="field-name" x="48" y="106" width="150" height="30"/></g></g>
  <g id="page-anzeige" display="none"><title>Anzeige</title>
    <g id="option-farbe-rot"><rect x="36" y="70" width="120" height="24"/><text>Rot</text></g>
    <g id="option-farbe-blau"><rect x="36" y="98" width="120" height="24"/><text>Blau</text></g></g>
</g>
```

Die Seiten liegen in der Zeichnung übereinander, am besten als Ebenen. Sie zählen auch dann, wenn ihre Ebene
gerade ausgeblendet ist. Die Reiter selbst sind 36 hoch, darunter beginnt die Seite. In einem Scrollbereich
darf der Inhalt unten über die Fläche hinausragen, rechts sind 14 für die Leiste freizuhalten. Ein
Ausschnitt (`clip-path`) darf nicht um die Controls liegen, er schneidet sie ab.

**Beschriftung.** Es gilt der Titel des Elements (`<title>`, in Inkscape in den Objekteigenschaften), sonst
der Text in der Gruppe, bei Rahmen und Seiten der erste, der zu keinem Control darin gehört. Bei Textfeld,
Nur-Lesen-Feld und Editor ist es der Inhalt. Controls zeichnen sich selbst: Von einem
Platzhalter zählt nur die Fläche, nicht Farbe oder Schrift. Ein Label, das aus einem Text entsteht, ist genau
so breit wie dieser. Soll das Programm später einen längeren Text eintragen, besser ein Rechteck nehmen.

**Name für Screenreader.** Eine Beschreibung (`<desc>`, in Inkscape in den Objekteigenschaften) wirkt wie
`AUI::ControlSetAccessibleName`. Bei Controls ohne eigene Beschriftung genügt dafür der Titel. Nötig ist
das nur, wenn sich kein Name von selbst ergibt, siehe „Barrierefreiheit“.

**Text im Hintergrund.** Was in der Zeichnung ein `<text>` ohne eigenen Namen ist, lesen Screenreader an seiner Stelle vor,
auch wenn der Hintergrund mit der Größe mitgeht. Zu tun ist dafür nichts. Zu beachten ist:

- Er benennt kein Feld. Steht der Text für ein Eingabefeld, gehört er in ein Label: `label-…` unmittelbar vor dem Feld.
- Nicht vorgelesen wird, was niemand sieht: ausgeblendeter Text, solcher ganz außerhalb der Zeichnung oder ganz hinter Button,
  Eingabefeld, Liste, Tabelle, ComboBox oder Menüleiste, und Zeichen aus Symbolschriften.
- In Pfade umgewandelter Text ist kein Text mehr. Figma exportiert Schrift so, solange „Outline text“ eingeschaltet ist.
- Text in `image-…` gehört zum Bild, dort gilt dessen Titel oder Beschreibung.
- Nach 2.000 Texten ist Schluss, dann nennt `Report()` den Rest.
- Bei hohem Kontrast verschwindet Text in festen Farben vom Bildschirm, vorgelesen wird er trotzdem.

**Reihenfolge.** Die Tabulatortaste folgt der Reihenfolge in der Datei, also der Ebenenliste von unten nach
oben. Der Hintergrund liegt immer unter allen Controls.

Doppelte, unvollständige und vermutlich vertippte Namen nennt `AUISvg::Report()`, von mehreren gleichen
Namen entsteht nur das erste Control, auch wenn sie in verschiedenen Behältern liegen. Ausgeblendete Elemente
ergeben kein Control, außer Seiten. Fertige Beispiele sind
`examples\Deutsch\SvgFormular.pb` und `examples\Deutsch\SvgReiter.pb`.

Das Handle verhält sich wie das einer Zeile oder Spalte: `LayoutFill`, `LayoutAdd` in ein anderes Layout und
`ControlResize` funktionieren, eigene Einträge nimmt es nicht an. `AUI::ObjectFree` entfernt die Oberfläche
samt allen Controls darin.

### AUISvg::GuiLoad

`Ergebnis.i = AUISvg::GuiLoad(view, file$)`

Legt alle Controls aus einer SVG-Datei an, höchstens 16 MB groß. Sie stehen zuerst links oben, so groß wie
im Entwurf. Scheitert etwas, bleibt nichts zurück.

**Ausgabe:** Handle der Oberfläche, bei Fehler 0

@EXAMPLE AUISvg::GuiLoad@

### AUISvg::GuiParse

`Ergebnis.i = AUISvg::GuiParse(view, svg$)`

Wie `GuiLoad`, aber aus einem Text, der das SVG enthält.

**Ausgabe:** Handle der Oberfläche, bei Fehler 0

@EXAMPLE AUISvg::GuiParse@

### AUISvg::GuiControl

`Ergebnis.i = AUISvg::GuiControl(gui, name$)`

Sucht ein Control nach Art und Namen ohne die Ränder, zum Beispiel `"button-save"`.

**Ausgabe:** Handle des Controls, bei Fehler 0. `AUI::#ErrorCode_NameNotFound` heißt: Es gibt keins mit
diesem Namen.

@EXAMPLE AUISvg::GuiControl@

### AUISvg::GuiWidth

`Ergebnis.l = AUISvg::GuiWidth(gui)`

Breite des Entwurfs in logischen Einheiten, zum Beispiel als kleinste Breite des Fensters.

**Ausgabe:** Breite, bei Fehler 0

@EXAMPLE AUISvg::GuiWidth@

### AUISvg::GuiHeight

`Ergebnis.l = AUISvg::GuiHeight(gui)`

Höhe des Entwurfs in logischen Einheiten.

**Ausgabe:** Höhe, bei Fehler 0

@EXAMPLE AUISvg::GuiHeight@

## Zeilen und Spalten

Ein Layout berechnet Lage und Größe seiner Controls. Beim Anlegen genügen dann überall Nullen. Zeilen und
Spalten lassen sich schachteln. Am schnellsten geht der Aufbau, wenn `LayoutFill` zuletzt kommt.

```purebasic
seite = AUI::ColumnCreate(view, 10)
zeile = AUI::RowCreate(view, 10)
AUI::LayoutAdd(zeile, AUI::LabelCreate(view, 0, 0, 0, 0, "Name", 0), 80, 0)  ; 80 breit
AUI::LayoutAdd(zeile, AUI::TextFieldCreate(view, 0, 0, 0, 0, ""), 100, 1)    ; der Rest, mindestens 100
AUI::LayoutAdd(seite, zeile, 30, 0)                                          ; 30 hoch
AUI::LayoutFill(seite, 20)
```

Beim Ändern der Fenstergröße genügt ein `AUI::ViewResize()`, am besten in einer Prozedur, die
`BindEvent(#PB_Event_SizeWindow, …)` aufruft: So läuft es schon, während der Benutzer am Rand zieht. Die
Tab-Reihenfolge ist die, in der die Controls angelegt wurden. Fertig zum Ausprobieren steht das im
Beispiel `examples\Deutsch\Formular.pb`.

@FUNCTIONS RowCreate ColumnCreate LayoutAdd LayoutSpace LayoutFill@

## Helles und dunkles Design

@CONSTANTS Theme@

Mit `AUI::ThemeSet(AUI::#Theme_System)` sind die Views so hell oder dunkel, wie es in Windows für Apps
eingestellt ist, und folgen auch einem Wechsel im laufenden Betrieb. Jede View meldet ihn mit `#Event_Theme`,
`EventData()` ist dann die View. Das Fenster daneben gehört dem Programm. Eine kleine Prozedur passt es an:

```purebasic
Procedure Anpassen()
  SetWindowColor(0, AUI::ThemeBackground())
  AUI::ThemeTitleBar(WindowID(0))
  SetGadgetColor(#Liste, #PB_Gadget_BackColor, AUI::ThemeGetColor(AUI::#Palette_Field))
  SetGadgetColor(#Liste, #PB_Gadget_FrontColor, AUI::ThemeGetColor(AUI::#Palette_Text))
EndProcedure

AUI::ThemeSet(AUI::#Theme_System)
Anpassen()
; … und in der Ereignisschleife:
If event = AUI::#Event And EventType() = AUI::#Event_Theme
  Anpassen()
EndIf
```

Ohne `ThemeTitleBar` bleibt die Titelleiste, wie sie ist. Nicht jedes Gadget von PureBasic lässt sich färben:
Buttons und Bildlaufleisten zeichnet Windows immer hell.

### Eigene Farben

@CONSTANTS Palette@

Sechs Farben genügen für eine eigene Palette, alle anderen leitet AsmUI daraus ab. Jedes Design hat seine
eigenen. Wer nur die Akzentfarbe ändern will, setzt nur diese:

```purebasic
AUI::ThemeSetColor(AUI::#Theme_System, AUI::#Palette_Accent, RGB(16, 124, 16))          ; in beiden Designs grün
AUI::ThemeSetColor(AUI::#Theme_System, AUI::#Palette_Accent, AUI::#Palette_System)        ; oder wie in Windows
AUI::ThemeSetColor(AUI::#Theme_Dark, AUI::#Palette_Background, RGB(24, 26, 38))         ; dunkelblauer Grund
If AUI::ThemeContrast(AUI::#Theme_Dark) < 4.5
  Debug "Mit diesen Farben ist nicht jede Schrift gut zu lesen."
EndIf
```

Die Schrift auf der Akzentfarbe wählt AsmUI selbst, Schwarz oder Weiß, sie ist deshalb immer lesbar. Die
Akzentfarbe von Windows wird dafür bei Bedarf etwas dunkler oder heller. Eine eigene Akzentfarbe bleibt, wie sie
ist. Ob sie sich genug vom Hintergrund abhebt, prüft `ThemeContrast` nicht, es betrachtet nur Schrift.

### Hoher Kontrast

Schaltet der Benutzer in Windows den hohen Kontrast ein, zeigen alle Views sofort nur noch dessen Farben,
gleich welches Design und welche eigenen Farben gewählt sind. Dafür ist nichts zu tun. Jede View meldet den
Wechsel mit `#Event_Theme`, die Prozedur von oben passt dann auch das Fenster an.

Bilder behalten ihre festen Farben. Einfarbige Icons zeichnet man deshalb am besten mit `currentColor`, dann gehen
sie mit der Schrift mit. Farben des Designs gehen immer mit, siehe „Farben des Designs in SVG“.

Vom gezeichneten Hintergrund einer Oberfläche aus SVG bleibt nur, was Farben des Designs oder `currentColor` hat.
Alles mit festen Farben fällt weg, sonst wäre die Schrift darauf vielleicht nicht zu lesen. Durchscheinendes wird ganz
deckend, unter 50 % Deckkraft entfällt es, und von einem Verlauf gilt nur die erste Farbe. Schrift auf einer Fläche
braucht deshalb die passende Farbe, auf `theme-accent` also `theme-accent-text`. Was mit festen Farben sichtbar bleiben
muss, gehört in ein `image-…`.

@FUNCTIONS ThemeSet ThemeGet ThemeIsDark ThemeBackground ThemeGetColor ThemeSetColor ThemeContrast ThemeTitleBar ThemeHighContrast@

## Drag-and-drop

**Annehmen.** `DropEnable` macht ein Control oder die ganze View zum Ziel, für Text, für Dateien aus dem Explorer oder für beides. Während der
Benutzer etwas darüber zieht, bekommt das Ziel einen Rahmen, in Listen, Tabellen und Texten zeigt ein Strich die Stelle, und am Rand scrollt es
von selbst. Beim Loslassen kommt `#Event_Drop`:

```purebasic
AUI::DropEnable(liste, AUI::#Drop_Files)
AUI::DropEnable(notiz, AUI::#Drop_Text)

; in der Ereignisschleife
If event = AUI::#Event And EventType() = AUI::#Event_Drop
  Select EventData()
    Case liste
      dateien$ = AUI::DropText()                                     ; volle Pfade, getrennt durch Chr(10)
      For i = CountString(dateien$, #LF$) + 1 To 1 Step -1
        AUI::ListInsert(liste, AUI::DropIndex(), StringField(dateien$, i, #LF$))
      Next
    Case notiz
      AUI::TextFieldSelect(notiz, AUI::DropIndex(), 0)
      AUI::TextFieldReplace(notiz, AUI::DropText())
  EndSelect
EndIf
```

AsmUI fügt nichts selbst ein, darüber entscheidet das Programm. Was die Drop-Funktionen liefern, gilt bis zum nächsten Ablegen oder `DragStart`.

**Ziehen lassen.** Nach `DragEnable` meldet eine Liste, eine Tabelle, ein Bild oder ein Label `#Event_Drag`, sobald der Benutzer daran zieht.
Mit `DragStart` gibt das Programm die Daten heraus, auch an andere Programme. Ein eigenes Control ruft `DragStart` selbst auf, wenn die
Maustaste unten ist und sich die Maus bewegt.

```purebasic
AUI::DragEnable(liste, #True)

; in der Ereignisschleife
If event = AUI::#Event And EventType() = AUI::#Event_Drag
  zeile = AUI::ControlGetValue(liste)
  ergebnis = AUI::DragStart(liste, AUI::#Drop_Text, AUI::ListGetText(liste, zeile), AUI::#Drag_Copy | AUI::#Drag_Move)
  If ergebnis = AUI::#Drag_Move And AUI::DropSource() = 0
    AUI::ListRemove(liste, zeile)                                    ; ein anderes Programm hat ihn übernommen
  EndIf
EndIf
```

Landen die Daten im eigenen Programm, sagt `DropSource`, woher sie kamen. Dann erledigt am besten `#Event_Drop` beides, einfügen und
entfernen: Es kommt erst nach der Rückkehr von `DragStart`, und nur dort steht fest, wohin die Zeile soll. `#Drop_Private` nimmt man für
Daten, mit denen andere Programme nichts anfangen können, zum Beispiel eine Nummer.

Mit Strg kopiert der Benutzer, mit Umschalt verschiebt er, Escape bricht ab. Mit der Tastatur geht Drag-and-drop in Windows nicht; dafür
gehört dieselbe Aufgabe auch in ein Menü oder auf Tasten.

OLE steckt in Windows hinter alldem. Im Hauptthread hat PureBasic es schon eingeschaltet. Läuft AsmUI in einem anderen Thread, ruft dieser
vor `DropEnable` einmal `OleInitialize_(0)` auf, sonst ist der Fehlercode `#ErrorCode_System`.

@CONSTANTS Drop@

@CONSTANTS Drag@

@FUNCTIONS DropEnable DropFormat DropAction DropSource DropIndex DropX DropY DragEnable DragStart@

### DropText

`Text.s = AUI::DropText()`

Liefert den zuletzt abgelegten Text, bei Dateien ihre vollen Pfade, getrennt durch `Chr(10)`. Wurde noch nichts abgelegt und bei einem Fehler ist
er leer.

@EXAMPLE AUI::DropText@

## Weiche Übergänge

```purebasic
AUI::AnimationEnable(#True)
```

Danach blenden Buttons, Kästchen, Schalter, Optionsfelder, Regler, ComboBoxen und Reiter ihre Farben über, statt zu springen, und
Schalter und Fortschrittsbalken gleiten zum neuen Wert. Das dauert 150 Millisekunden und gilt für alle Views. Für das Programm ändert sich
sonst nichts: `ControlGetValue` kennt den neuen Wert sofort, und Ereignisse kommen wie immer.

Hat der Benutzer in Windows Animationen abgeschaltet oder hohen Kontrast eingeschaltet, springt alles weiter wie ohne. Gezeichnet wird nur,
solange sich etwas bewegt; danach braucht AsmUI wieder keine Rechenzeit. Eigene Controls blenden nicht von selbst über. Animieren sie selbst,
sagt `AnimationIsActive`, ob der Benutzer das möchte.

@FUNCTIONS AnimationEnable AnimationIsActive@

## Eigene Controls

Fehlt ein Control, zeichnet das Programm es selbst. AsmUI kümmert sich um den Rest: Es liegt in Layout und
Scrollbereich wie jedes andere, wird bei jeder Skalierung scharf gezeichnet, nimmt den Fokus an, kennt alle
Funktionen für Controls von `ControlResize` bis `ControlSetTooltip`, und Screenreader lesen und bedienen es.

Alles, was mit dem Control geschieht, erfährt eine Prozedur. Diese hier macht daraus eine Bewertung mit fünf
Punkten:

```purebasic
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

sterne = AUI::CustomCreate(view, 20, 20, 120, 30, "Bewertung", AUI::#Role_Slider, @Bewertung(), 0)
AUI::ControlSetRange(sterne, 0, 5)
```

Mehr ist nicht nötig: Die Pfeiltasten, der Fokus und die Meldung `#Event_Change` kommen von der Rolle. Ein größeres
Beispiel ist `examples\Deutsch\EigeneControls.pb`.

@CONSTANTS Role@

Die Prozedur bekommt das Handle, den eigenen Wert `Info`, die Nachricht und dazu, was unter der Nachricht steht.
`X` und `Y` sind bei der Maus ihre Stelle im Control. Sie zählen wie alle Maße in Einheiten, die mit der Skalierung
und dem Zoom der View wachsen.

@CONSTANTS Custom@

- **Rechte Maustaste:** Um ein Kontextmenü zu öffnen, genügt `#Custom_Menu`, diese Nachricht kommt auch mit der
  Menütaste und Umschalt+F10. Wer mit der rechten Taste etwas ziehen will, gibt bei `#Custom_RightDown` 1 zurück: Dann
  gehört die Maus dem Control, bis `#Custom_RightUp` oder `#Custom_MouseCancel` kommt. `Value` von `#Custom_MouseMove`
  bleibt dabei 0. Benutzt die Prozedur nichts davon, bekommt das Fenster des Programms wie überall `#WM_CONTEXTMENU`.
- **Rückgabewert:** 1 heißt „erledigt“. Bei 0 macht das Control, was zu seiner Rolle gehört. Benutzt auch die
  Rolle Mausrad oder Taste nicht, scrollt der Bereich, in dem das Control liegt. Mit `#Role_Slider` ändert das Mausrad
  den Wert, solange das Control den Fokus hat.
- **Doppelklick:** Der zweite schnelle Klick an derselben Stelle meldet erst `#Custom_MouseDown` und gleich danach
  `#Custom_DoubleClick`, dann `#Custom_MouseUp`. Zeit und Abstand richten sich nach Windows, der dritte Klick beginnt von vorn. Der
  Rückgabewert ist hier gleich. Soll der Doppelklick auslösen wie die Eingabetaste, genügt `CustomClick`.
- **Umschalt und Strg:** `GetKeyState_(#VK_SHIFT) & $8000` sagt, ob die Taste bei der Eingabe unten ist.
- **Tooltip je Stelle:** `ControlSetTooltip` in `#Custom_MouseMove` aufrufen, wenn die Maus die Stelle wechselt, mit leerem
  Text, wo es keinen geben soll. Nicht bei jeder Bewegung: Auch derselbe Text schließt den Tooltip, der gerade zu sehen ist.
  Rollen, die nur anzeigen (`#Role_Progress`, `#Role_Image`, `#Role_Text`), bekommen keine Maus.
  `examples\Deutsch\EigeneControls.pb` zeigt es an der Farbwahl.
- **Eigene Daten:** Mit `AllocateStructure()` bekommt jedes Control seine eigenen, `Info` ist der Zeiger darauf.
  Freigeben mit `FreeStructure(*Info)` bei `#Custom_Free`: Diese Nachricht kommt genau einmal, auch wenn der
  Benutzer nur das Fenster schließt. Das Handle gilt dann nicht mehr.
- **Freigaben:** Die Prozedur darf jedes Control freigeben, auch ihr eigenes, und sogar das Fenster schließen. Nur
  `Shutdown()` geht dort nicht, der Fehlercode ist dann `#ErrorCode_Busy`.
- **Dialoge:** `MessageRequester()` und die Dateiauswahl gehen auch in der Prozedur, eine Schleife mit
  `WaitWindowEvent()` nicht: Das erlaubt PureBasic in keinem Rückruf. Ein eigenes Dialogfenster öffnet das Programm
  deshalb in seiner Hauptschleife, wenn das Ereignis des Controls dort ankommt.

```purebasic
Case AUI::#Custom_Menu
  If Value : AUI::MenuShow(menu, Control) : Else : AUI::MenuShow(menu, 0) : EndIf ; mit der Maus an der Maus
  ProcedureReturn 1
```

@FUNCTIONS CustomCreate CustomInfo CustomRedraw CustomState CustomWidth CustomHeight CustomClick CustomChange CustomSetCursor CustomSetCursorHandle CustomSetRowCount CustomRow@

@CONSTANTS State@

@CONSTANTS Cursor@

### Listen und Texte

Für eine Liste, die es so noch nicht gibt, ist `#Role_List` da: eine Wiedergabeliste mit Bildern oder Zeilen in
verschiedener Höhe. Das Programm zeichnet die Zeilen, rollt sie und behält ihre Daten. AsmUI kennt nur ihre Zahl aus
`CustomSetRowCount` und die gewählte Zeile, das ist der Wert des Controls. Will ein Screenreader wissen, was in einer Zeile
steht, fragt AsmUI die Prozedur mit `#Custom_Row`:

```purebasic
Global Dim lied.s(99999), anzahl, rollen.f         ; rollen = so weit ist nach unten gerollt

Procedure.l Playlist(Control.i, *Info, Event.l, Value.l, X.f, Y.f)
  Protected zeile, farbe
  Select Event
    Case AUI::#Custom_Paint
      For zeile = Int(rollen / 40) To anzahl - 1
        If zeile * 40 >= rollen + Y : Break : EndIf
        farbe = AUI::ThemeGetColor(AUI::#Palette_Text)
        If zeile = AUI::ControlGetValue(Control) : farbe = AUI::ThemeGetColor(AUI::#Palette_Accent) : EndIf
        AUI::PaintText(12, zeile * 40 - rollen, X - 24, 40, lied(zeile), farbe, 0, 0)
      Next
      AUI::PaintFocus()
    Case AUI::#Custom_Row                          ; Was steht in Zeile Value, und wo liegt sie?
      AUI::CustomRow(lied(Value), 0, Value * 40 - rollen, AUI::CustomWidth(Control), 40)
    Case AUI::#Custom_RowShow                      ; Zeile Value soll zu sehen sein
      If Value * 40 < rollen : rollen = Value * 40 : EndIf
      If Value * 40 + 40 > rollen + AUI::CustomHeight(Control) : rollen = Value * 40 + 40 - AUI::CustomHeight(Control) : EndIf
      AUI::CustomRedraw(Control)
    Case AUI::#Custom_MouseDown
      zeile = Int((rollen + Y) / 40)
      If zeile < anzahl : AUI::CustomChange(Control, zeile) : EndIf
      ProcedureReturn 1
  EndSelect
EndProcedure

playlist = AUI::CustomCreate(view, 20, 20, 300, 200, "Playlist", AUI::#Role_List, @Playlist(), 0)
AUI::CustomSetRowCount(playlist, anzahl)
```

- **Tasten:** Pfeil auf und ab, Pos1 und Ende wählen eine Zeile und melden `#Event_Change`, die Eingabetaste meldet
  `#Event_Click`. Danach kommt jedes Mal `#Custom_RowShow`. Bild auf und ab macht die Prozedur bei `#Custom_KeyDown` selbst, denn
  nur sie weiß, wie viele Zeilen zu sehen sind.
- **Screenreader** lesen, wählen, lösen aus und rollen jede Zeile. Gefragt wird nur nach Zeilen, für die sich einer interessiert:
  Auch 100.000 Zeilen kosten nichts, und ohne Screenreader kommt `#Custom_Row` nie.
- **Antworten:** Bei `#Custom_Row` nur antworten und nichts ändern. Ohne Aufruf von `CustomRow` hat die Zeile keinen Namen und
  keine Lage.
- **Geänderte Daten:** Nach jeder Änderung an den Zeilen `CustomSetRowCount` aufrufen, auch wenn ihre Zahl gleich bleibt. Sind
  sie auch anders zu zeichnen, gehört `CustomRedraw` dazu.

Ein größeres Beispiel ist `examples\Deutsch\EigeneListe.pb`, ein Adressbuch mit Fotos, eigenen Schriften, Suchfeld und Zoom.

`#Role_Text` ist für Text, den das Programm selbst zeichnet, zum Beispiel eine große Uhr oder eine Laufschrift. Ein Screenreader
liest den Text des Controls vor. `ControlSetText` hält ihn aktuell, und mit `ControlSetAccessibleLive` sagt der Screenreader jede
Änderung von selbst an. Ohne Text gilt das Control als Schmuck und wird übergangen.

### Zeichnen

Die folgenden Funktionen gehen nur, während die Prozedur `#Custom_Paint` bekommt, sonst ist der Fehlercode
`#ErrorCode_NotPainting`. Jedes Mal beginnt sie auf leerer Fläche, durch die der Hintergrund der View scheint. Was sie
zeichnet, merkt sich AsmUI: Beim Scrollen oder wenn ein anderes Fenster zur Seite geht, wird sie nicht noch einmal
aufgerufen. Ändern sich Daten, von denen AsmUI nichts weiß, hilft `CustomRedraw`. Beim Zeichnen selbst sollte das Control
weder Text noch Wert ändern, denn danach zeichnet es wieder.

Farben kommen am besten aus `ThemeGetColor`, dann passt das Control zu hellem und dunklem Design und zu hohem
Kontrast. `RGBA(r, g, b, 128)` zeichnet halb durchsichtig. Eine Deckkraft von 0 zählt wie `RGB()`, also deckend.

Rechtecke und gerade Linien liegen auf ganzen Pixeln, alles andere wird geglättet.

```purebasic
; ein Tortenstück von oben bis zum ersten Viertel, mit Rand
AUI::PathMove(50, 50)
AUI::PathArc(50, 50, 40, 0, 90)
AUI::PathClose()
AUI::PathFill(RGB(0, 103, 192))
AUI::PathStroke(RGB(255, 255, 255), 2)
```

@FUNCTIONS PaintBox PaintCircle PaintLine PaintSetFont PaintText PaintTextWidth PaintPicture PaintFocus PaintClip@

@CONSTANTS Text@

@FUNCTIONS PathMove PathLine PathCurve PathArc PathClose PathFill PathStroke@

**Farbverläufe und Striche** gehören zum Pfad wie seine Linien und stehen vor `PathFill` oder `PathStroke`. Ein Verlauf gilt für den
nächsten dieser beiden Aufrufe, ein Muster aus Strichen für das nächste `PathStroke`. Danach ist er verbraucht.

```purebasic
; eine Fläche, die nach unten verschwindet, mit gestricheltem Rand
AUI::PathMove(10, 60) : AUI::PathLine(40, 20) : AUI::PathLine(90, 60) : AUI::PathClose()
AUI::PathGradient(0, 20, 0, 60, RGBA(0, 103, 192, 1))
AUI::PathFill(RGB(0, 103, 192))
AUI::PathDash(6, 3, 0)
AUI::PathStroke(RGB(0, 62, 115), 2)
```

Weil eine Deckkraft von 0 wie `RGB()` zählt, endet ein Verlauf ins Durchsichtige mit einer Deckkraft von 1. Zu sehen ist sie nicht.

@FUNCTIONS PathGradient PathGradientRadial PathGradientColor PathDash@

## Diagramme

Linien, Balken und Kreise aus Zahlenreihen, auf Wunsch mit Zeitachse und Zoom. Sie stecken in `AsmUI_Chart.pbi`. Wer Diagramme braucht, bindet diese Datei
statt `AsmUI.pbi` ein; mit `AsmUI_Svg.pbi` zusammen geht es auch.

```purebasic
XIncludeFile "AsmUI\AsmUI_Chart.pbi"

umsatz = AUIChart::Create(view, 20, 20, 400, 240, "Umsatz", AUIChart::#Type_Bar)
AUIChart::SeriesAdd(umsatz, "2025")                 ; Reihe 0
AUIChart::SeriesAdd(umsatz, "2026")                 ; Reihe 1
AUIChart::ValueAdd(umsatz, 0, 12.5)
AUIChart::ValueAdd(umsatz, 0, 14)
AUIChart::ValueAdd(umsatz, 1, 13)
AUIChart::ValueAdd(umsatz, 1, NaN())                ; noch kein Wert
AUIChart::LabelSet(umsatz, 0, "Januar")
AUIChart::LabelSet(umsatz, 1, "Februar")
AUIChart::FormatSet(umsatz, 1, "T€")
```

| Konstante | Bedeutung |
|---|---|
| `AUIChart::#Type_Line` | Linien |
| `AUIChart::#Type_Bar` | senkrechte Balken, mehrere Reihen stehen nebeneinander |
| `AUIChart::#Type_Pie` | Kreis aus einer Reihe |
| `AUIChart::#Type_BarStacked` | senkrechte Balken, die Reihen stehen übereinander (seit 1.1) |
| `AUIChart::#Type_BarHorizontal` | waagerechte Balken, die erste Stelle ist oben; gut für lange Beschriftungen (seit 1.1) |
| `AUIChart::#Type_BarHorizontalStacked` | waagerechte Balken, die Reihen liegen hintereinander (seit 1.1) |
| `AUIChart::#Color_Auto` | Farbe von AsmUI, passend zu hellem und dunklem Design und zu hohem Kontrast |

- **Ein Control wie jedes andere:** Layout, Scrollbereich, `ControlResize`, `ControlEnable`, Tooltip und `ObjectFree`
  funktionieren. `ControlSetText` ändert den Titel. Bereich und Namen für Screenreader setzt das Diagramm selbst, deshalb
  liefern `ControlSetRange` und `ControlSetAccessibleName` hier `#ErrorCode_WrongType`.
- **Werte lesen:** Unter der Maus erscheint ein Kasten mit den Werten dieser Stelle. Hat das Diagramm den Fokus, wandert er
  mit Pfeiltasten, Bild auf und ab, Pos1 und Ende. Screenreader lesen dabei denselben Text vor, den `ValueText` liefert.
- **Ereignis:** Geht der Benutzer mit Klick oder Taste an eine andere Stelle, kommt `AUI::#Event_Change`.
  `AUI::ControlGetValue` nennt sie, 0 ist die erste. `AUI::ControlSetValue` setzt sie.
- **Leere Werte** sind `NaN()`. Eine Linie hat dort eine Lücke, ein Balken fehlt. Unendlich und Zahlen über 1e300 zählen auch als
  leer. Im Kreis haben leere und negative Werte kein Stück, vorgelesen werden sie trotzdem.
- **Viele Werte:** Eine Reihe fasst 4.194.304. Liegen mehrere auf einer Einheit, zeigt das Bild deren kleinsten und größten Wert,
  Spitzen gehen also nicht verloren. Für viele Werte auf einmal ist `SeriesSetValues` am schnellsten.
- **Gestapelt:** Positive Werte wachsen von der Null aus in die eine Richtung, negative in die andere. Das Ende eines Stapels ist
  also die Summe seiner positiven oder seiner negativen Werte.
- **Viele Reihen:** Ab der neunten wiederholen sich die Farben, bei hohem Kontrast ab der fünften. Der Kasten zeigt höchstens acht,
  `ValueText` nennt alle.
- Zahlen erscheinen mit den Trennzeichen, die in Windows eingestellt sind. Eigene Texte wie „leer“ sind deutsch oder englisch wie das
  Kontextmenü des Textfelds.

**Zeitachse (seit 1.1).** Kommen Messwerte nicht in gleichen Abständen, bekommt jede Stelle mit `TimeSet` oder `TimeSetValues` ihre Zeit.
Das geht bei Linien und Balken. Sobald eine Stelle eine Zeit hat, liegt jede dort, wo sie zeitlich hingehört, und unter der Fläche
stehen runde Uhrzeiten, Tage, Monate oder Jahre, je nachdem, was zu sehen ist. Bei waagerechten Balken läuft die Zeit von oben nach
unten, und die Zeiten stehen links (seit 1.2).

```purebasic
messung = AUIChart::Create(view, 20, 20, 400, 240, "Temperatur", AUIChart::#Type_Line)
AUIChart::SeriesAdd(messung, "Keller")
stelle = AUIChart::ValueAdd(messung, 0, 17.5) - 1
AUIChart::TimeSet(messung, stelle, Date())
AUIChart::ZoomEnable(messung, #True)
```

- **Zeiten** sind Sekunden wie von `Date()`, Bruchteile gehen auch. AsmUI zeigt sie so an, wie sie sind, ohne Zeitzone und Sommerzeit.
- **Pausen** in der Messung überbrückt die Linie. Soll dort eine Lücke sein, gehört ein leerer Wert mit einer Zeit dazwischen.
- **Reihenfolge:** Tasten und Screenreader gehen die Stellen nach ihrer Nummer durch. Springt die Zeit zurück, etwa am Ende der Sommerzeit,
  geht die Linie ebenfalls zurück.
- **Ohne Zeit** ist eine Stelle im Bild nicht zu sehen, mit Tasten und Screenreader aber zu lesen.
- **Beschriftung:** Ohne `LabelSet` nennen Kasten und `ValueText` Datum und Uhrzeit, so genau, wie die Zeiten es sind. Mit `LabelSet`
  steht dort der eigene Text, an der Achse stehen trotzdem Zeiten.
- **Balken** sind höchstens so breit wie der kleinste Abstand zweier Zeiten.

**Zoom (seit 1.1).** Ein Diagramm kann einen Ausschnitt zeigen. Ein kleiner Balken am Rand zeigt dann, welcher Teil zu sehen
ist. Das Programm bestimmt ihn mit `ZoomSet`, der Benutzer nur, wenn `ZoomEnable` es erlaubt:

| Eingabe | Wirkung |
|---|---|
| Mausrad | vergrößert und verkleinert an der Maus; ist schon alles zu sehen, scrollt es rückwärts den Bereich um das Diagramm |
| Umschalt+Mausrad, Ziehen mit der Maus | verschiebt den Ausschnitt |
| Plus und Minus | vergrößern und verkleinern um die Stelle, auf der der Benutzer steht |
| 0 | zeigt wieder alles |

Alle Werte bleiben erreichbar: Geht der Benutzer mit Tasten oder ein Screenreader zu einer Stelle außerhalb, rückt der Ausschnitt nach.
Die Achse der Werte ändert sich beim Zoomen nicht. Reicht der Ausschnitt bis zum Ende und kommen neue Werte dazu, bleibt er am Ende.

**Kreis (seit 1.2).** Mit `ZoomEnable` vergrößert der Benutzer auch einen Kreis, mit denselben Eingaben und bis auf das Fünfzigfache. So
sind auch schmale Stücke zu treffen. Ziehen verschiebt den Kreis in jede Richtung, ein kleiner Kreis in der Ecke zeigt, welcher Teil zu
sehen ist, und die Legende bleibt stehen. Eine erste und letzte Stelle hat dieser Ausschnitt nicht, deshalb gelten `ZoomSet`, `ZoomFrom`
und `ZoomTill` hier nicht. `Clear` und `ZoomEnable(chart, #False)` zeigen wieder den ganzen Kreis.

**Ereignis (seit 1.2).** Ändert der Benutzer mit Maus oder Tastatur, was zu sehen ist, kommt `AUI::#Event_Zoom`. Das gilt auch, wenn der
Ausschnitt nachrückt, weil er mit den Pfeiltasten über den Rand geht; davor kommt dann `#Event_Change`. `ZoomSet`, neue Werte und
`ControlSetValue` melden nichts. Zwei Diagramme zeigen damit immer denselben Ausschnitt:

```purebasic
If event = AUI::#Event And EventType() = AUI::#Event_Zoom And EventData() = messung
  AUIChart::ZoomSet(zweite, AUIChart::ZoomFrom(messung), AUIChart::ZoomTill(messung))
EndIf
```

### AUIChart::Create

`Ergebnis.i = AUIChart::Create(parent, x.l, y.l, width.l, height.l, title$, type.l)`

Legt ein leeres Diagramm an. In sehr niedrigen Diagrammen fallen erst die Legende, dann die Beschriftung und der Titel weg.

**Eingabe:** parent = View oder Behälter darin; title$ = Überschrift und Name für Screenreader; type = `#Type_…`, andere
Werte zählen wie `#Type_Line`

**Ausgabe:** Handle, bei Fehler 0

@EXAMPLE AUIChart::Create@

### AUIChart::SeriesAdd

`Ergebnis.l = AUIChart::SeriesAdd(chart, name$, color.l = #Color_Auto)`

Fügt eine leere Reihe hinzu. Die erste hat die Nummer 0. Ein Kreis hat nur eine, eine zweite ergibt
`#ErrorCode_WrongType`.

**Eingabe:** name$ = Name in Legende und Kasten; color = Farbe von `RGB()`

**Ausgabe:** Zahl der Reihen danach, bei Fehler 0

@EXAMPLE AUIChart::SeriesAdd@

### AUIChart::SeriesSetValues

`Ergebnis.l = AUIChart::SeriesSetValues(chart, series.l, Array values.d(1))`

Ersetzt alle Werte einer Reihe durch die eines Arrays, vom Index 0 bis zu seinem Ende.

**Ausgabe:** 1, bei Fehler 0

@EXAMPLE AUIChart::SeriesSetValues@

### AUIChart::SeriesSetColor

`Ergebnis.l = AUIChart::SeriesSetColor(chart, series.l, color.l)`

Ändert die Farbe einer Reihe, beim Kreis die eines Stücks: `series` ist dann dessen Nummer. Bei hohem Kontrast gelten nur
die Farben von Windows.

**Ausgabe:** 1, bei Fehler 0

@EXAMPLE AUIChart::SeriesSetColor@

### AUIChart::ValueAdd

`Ergebnis.l = AUIChart::ValueAdd(chart, series.l, value.d)`

Hängt einen Wert an eine Reihe an.

**Ausgabe:** Zahl der Werte in dieser Reihe danach, bei Fehler 0

@EXAMPLE AUIChart::ValueAdd@

### AUIChart::ValueSet

`Ergebnis.l = AUIChart::ValueSet(chart, series.l, index.l, value.d)`

Ändert einen Wert. Liegt die Stelle hinter dem Ende der Reihe, wird sie länger, dazwischen entstehen leere Werte.

**Ausgabe:** 1, bei Fehler 0

@EXAMPLE AUIChart::ValueSet@

### AUIChart::ValueGet

`Ergebnis.d = AUIChart::ValueGet(chart, series.l, index.l)`

**Ausgabe:** Wert, `NaN()`, wenn er leer ist oder bei einem Fehler. Ob es ein Fehler war, sagt `AUI::LastError()`

@EXAMPLE AUIChart::ValueGet@

### AUIChart::ValueCount

`Ergebnis.l = AUIChart::ValueCount(chart)`

**Ausgabe:** Zahl der Stellen, das ist die Länge der längsten Reihe, bei Fehler 0

@EXAMPLE AUIChart::ValueCount@

### AUIChart::ValueText

`Text.s = AUIChart::ValueText(chart, index.l)`

Alle Werte einer Stelle als Text, zum Beispiel `Januar: 2025 12,5 T€; 2026 13,0 T€`.

**Ausgabe:** Text, bei Fehler leer

@EXAMPLE AUIChart::ValueText@

### AUIChart::LabelSet

`Ergebnis.l = AUIChart::LabelSet(chart, index.l, text$)`

Beschriftet eine Stelle, beim Kreis ein Stück. Ohne Text gilt die Nummer, gezählt ab 1. Gezeichnet werden unter der Achse nur so
viele, wie nebeneinander passen.

**Ausgabe:** 1, bei Fehler 0

@EXAMPLE AUIChart::LabelSet@

### AUIChart::RangeSet

`Ergebnis.l = AUIChart::RangeSet(chart, minimum.d, maximum.d)`

Legt fest, was die Achse der Werte zeigt. Werte außerhalb werden abgeschnitten. Ist `maximum` nicht größer als `minimum`, passt
sich die Achse wieder von selbst an.

**Ausgabe:** 1, bei Fehler 0

@EXAMPLE AUIChart::RangeSet@

### AUIChart::FormatSet

`Ergebnis.l = AUIChart::FormatSet(chart, decimals.l, unit$)`

Bestimmt, wie Werte erscheinen.

**Eingabe:** decimals = Stellen nach dem Komma bis 12, -1 = so viele wie nötig, höchstens sechs geltende Ziffern; unit$ = Einheit oder leer.
Die Striche an der Achse haben immer so viele Stellen, wie sie brauchen

**Ausgabe:** 1, bei Fehler 0

@EXAMPLE AUIChart::FormatSet@

### AUIChart::Clear

`Ergebnis.l = AUIChart::Clear(chart)`

Entfernt alle Reihen, Beschriftungen, Farben und Zeiten, danach ist wieder alles zu sehen. Titel, Bereich, Format und `ZoomEnable` bleiben.

**Ausgabe:** 1, bei Fehler 0

@EXAMPLE AUIChart::Clear@

### AUIChart::TimeSet

`Ergebnis.l = AUIChart::TimeSet(chart, index.l, time.d)`

Gibt einer Stelle ihre Zeit, auch schon, bevor sie Werte hat. Ein Kreis ergibt `#ErrorCode_WrongType`, bis 1.1 auch
waagerechte Balken. Seit 1.1.

**Eingabe:** time = Sekunden wie von `Date()`, von 1601 bis 9999; `NaN()` und alles außerhalb nehmen der Stelle ihre Zeit wieder. Hat
keine mehr eine, liegen alle wieder in gleichen Abständen

**Ausgabe:** 1, bei Fehler 0

@EXAMPLE AUIChart::TimeSet@

### AUIChart::TimeSetValues

`Ergebnis.l = AUIChart::TimeSetValues(chart, Array times.d(1))`

Ersetzt alle Zeiten durch die eines Arrays, vom Index 0 bis zu seinem Ende. Seit 1.1.

**Ausgabe:** 1, bei Fehler 0

@EXAMPLE AUIChart::TimeSetValues@

### AUIChart::TimeGet

`Ergebnis.d = AUIChart::TimeGet(chart, index.l)`

Seit 1.1.

**Ausgabe:** Zeit einer Stelle, `NaN()`, wenn sie keine hat oder bei einem Fehler. Ob es ein Fehler war, sagt `AUI::LastError()`

@EXAMPLE AUIChart::TimeGet@

### AUIChart::ZoomEnable

`Ergebnis.l = AUIChart::ZoomEnable(chart, on.l)`

Erlaubt dem Benutzer, mit Maus und Tastatur zu zoomen. Am Anfang ist es aus, denn über dem Diagramm scrollt das Mausrad dann nicht mehr
den Bereich darum. Ausschalten lässt den Ausschnitt stehen, nur ein Kreis ist danach wieder ganz zu sehen. Seit 1.1, im Kreis seit 1.2.

**Ausgabe:** 1, bei Fehler 0

@EXAMPLE AUIChart::ZoomEnable@

### AUIChart::ZoomSet

`Ergebnis.l = AUIChart::ZoomSet(chart, from.d, till.d)`

Zeigt nur einen Teil des Diagramms. Es muss dafür schon Werte haben, sonst ist der Fehlercode `#ErrorCode_InvalidIndex`. Ein Kreis ergibt
`#ErrorCode_WrongType`. Seit 1.1.

**Eingabe:** from, till = erste und letzte Stelle, 0 ist die erste; mit Zeitachse stattdessen Zeiten. Was darüber hinausreicht, wird
verschoben oder gekürzt, kleiner als eine Stelle oder eine Hundertstelsekunde wird der Ausschnitt nicht. Ist `till` kleiner als `from`,
ist wieder alles zu sehen

**Ausgabe:** 1, bei Fehler 0

@EXAMPLE AUIChart::ZoomSet@

### AUIChart::ZoomFrom

`Ergebnis.d = AUIChart::ZoomFrom(chart)`

Seit 1.1.

**Ausgabe:** Anfang dessen, was zu sehen ist, gezählt wie bei `ZoomSet`. Hat der Benutzer den Ausschnitt verschoben, liegt er oft
zwischen zwei Stellen. Bei Fehler 0

@EXAMPLE AUIChart::ZoomFrom@

### AUIChart::ZoomTill

`Ergebnis.d = AUIChart::ZoomTill(chart)`

Seit 1.1.

**Ausgabe:** Ende dessen, was zu sehen ist, sonst wie `ZoomFrom`

@EXAMPLE AUIChart::ZoomTill@

## Barrierefreiheit

Hilfsmittel wie Screenreader lesen und bedienen alle Controls über UI Automation, die Schnittstelle von
Windows dafür. Einzuschalten ist nichts. Sie erfahren Art, Name, Zustand, Wert und Lage jedes Controls und
jedes Eintrags in Listen, Tabellen und Menüs, und sie erfahren, wenn sich Fokus, Auswahl oder Wert ändern. Was ein
Hilfsmittel auslöst, meldet AsmUI mit denselben Ereignissen wie bei Maus und Tastatur. Aus einem
Passwortfeld ist nur zu erfahren, dass es eines ist und wie viele Zeichen darin stehen.

Von einer Tabelle erfahren sie außerdem Zeile, Spalte und Überschrift jeder Zelle und wonach sie sortiert ist. Eine Zeile lesen
sie im Ganzen vor, zum Beispiel „Hammer; Gruppe: Werkzeug; Bestand: 12“. Eine Überschrift auszulösen wirkt wie ein Klick darauf.

Bei Liste, Tabelle, Scrollbereich und Editor erfahren sie, welcher Teil zu sehen ist, und können ihn verschieben. In langen Texten mit
Umbruch ist die Stelle wie bei der Bildlaufleiste geschätzt, Anfang und Ende stimmen immer.

**Namen.** Ein Screenreader liest zu jedem Control einen Namen vor. Es gilt der erste, den es gibt:

1. der von `ControlSetAccessibleName`
2. die eigene Beschriftung, bei Textfeld und Editor zählt der Inhalt nicht dazu
3. bei Textfeld, Editor, Zahlenfeld, Slider, Drehregler, Fortschrittsbalken, Liste, Tabelle, ComboBox und eigenen Controls mit `#Role_Slider`,
   `#Role_Progress` oder `#Role_List` das Label, das unmittelbar davor angelegt wurde
4. der Tooltip

Selbst sorgen muss man also nur für Buttons, die bloß ein Icon zeigen, für Bilder und für Controls, deren
Label an anderer Stelle angelegt wird. Ein Bild ohne Namen gilt als Schmuck und wird übergangen. Die Namen der Zeilen eines eigenen
Controls mit `#Role_List` nennt das Programm, siehe `CustomRow`.

```purebasic
suchen = AUI::ButtonCreate(view, 20, 20, 34, 34, "")
AUI::ControlSetPicture(suchen, lupe)
AUI::ControlSetAccessibleName(suchen, "Suchen")
```

Ob alles seinen Namen hat, zeigt das Programm Accessibility Insights von Microsoft oder die
Sprachausgabe von Windows (Strg+Windows+Eingabetaste).

**Überschriften und Bereiche.** Benutzer eines Screenreaders springen gern von Überschrift zu Überschrift oder von Bereich zu
Bereich, statt jedes Control zu hören. In einem Fenster mit mehreren Abschnitten lohnt sich das, bei drei Buttons nicht:

```purebasic
AUI::ControlSetAccessibleHeading(titel, 1)                         ; ein Label
AUI::ControlSetAccessibleLandmark(suche, AUI::#Landmark_Search)    ; ein Gruppenrahmen
```

**Meldungen.** Ändert das Programm ein Label, merkt ein Screenreader das, liest es aber nicht vor, denn der Benutzer ist gerade
woanders. Mit `ControlSetAccessibleLive` tut er es doch. Dafür muss das Label schon da sein, wenn die Meldung kommt: Am besten
legt das Programm es leer oder versteckt an.

```purebasic
AUI::ControlSetAccessibleLive(status, AUI::#Live_Polite)
AUI::ControlSetText(status, "Gespeichert") ; wird vorgelesen
```

@FUNCTIONS ControlSetAccessibleName ControlSetAccessibleHeading ControlSetAccessibleLandmark ControlSetAccessibleLive@

@CONSTANTS Landmark@

@CONSTANTS Live@

## Tastatur

| Control | Tasten |
|---|---|
| alle | Tab und Umschalt+Tab wechseln das Control, dann das Gadget |
| Reiter | Pfeil links und rechts, Pos1, Ende; Strg+Tab, Strg+Umschalt+Tab und Strg+Bild auf und ab wechseln von jedem Control darin aus |
| Reiter, mit `TabsSetClosable` | Entf auf dem Reiter; Strg+F4 von jedem Control darin aus |
| Reiter, mit `TabsSetMovable` | Strg+Umschalt+Pfeil links und rechts auf dem Reiter; Strg+Umschalt+Bild auf und ab von jedem Control darin aus |
| Reiter, mit `TabsEnableMenu` | Menütaste oder Umschalt+F10 auf dem Reiter |
| Reiter, mit `TabsSetVertical` | Pfeil auf und ab statt links und rechts, auch beim Verschieben |
| Button | Leertaste, Eingabetaste |
| Button, Checkbox, Optionsfeld, Schalter, Label | Alt+Buchstabe, wenn `ViewSetAccessKeys` es einschaltet |
| Checkbox, Schalter | Leertaste |
| Optionsfeld | Pfeile wählen in der Gruppe, Leertaste; Tab hält in jeder Gruppe nur einmal |
| Slider, Drehregler | Pfeile, Bild auf und ab, Pos1, Ende |
| eigene Controls | mit `#Role_Button`, `#Role_Switch` und `#Role_Slider` wie Button, Schalter und Slider; mit `#Role_List` Pfeil auf und ab, Pos1, Ende und Eingabetaste; sonst was ihre Prozedur vorsieht |
| Diagramm | wie Slider: von Stelle zu Stelle; bei waagerechten Balken gehen Pfeil ab und Bild ab nach unten; mit `ZoomEnable` dazu Plus, Minus und 0 |
| Zahlenfeld | Pfeil auf und ab, Bild auf und ab; Eingabetaste übernimmt die getippte Zahl; sonst wie Textfeld |
| Textfeld und Zahlenfeld, mit `ViewEnableSubmit` | Eingabetaste meldet `#Event_Submit` |
| Liste | Pfeile, Bild auf und ab, Pos1, Ende; Tippen springt zum Eintrag, der so beginnt |
| Liste mit Mehrfachauswahl | dazu Umschalt für einen Bereich, Strg zum Bewegen ohne zu wählen, Strg+Leertaste schaltet um, Strg+A wählt alle |
| Tabelle | wie Liste, gesucht wird in der ersten Spalte; Pfeil links und rechts scrollen waagerecht |
| Liste und Tabelle, mit `ListEnableMenu` | Menütaste oder Umschalt+F10 |
| ComboBox | dieselben Tasten wie Liste; Leertaste, F4 und Alt+Pfeil klappen auf, Eingabetaste, Tab und F4 übernehmen, Escape verwirft |
| Menü | Pfeile, Pos1, Ende; unterstrichener Buchstabe, sonst Anfangsbuchstabe; Eingabetaste und Leertaste wählen; Pfeil rechts öffnet ein Untermenü, Pfeil links und Escape schließen es |
| Menüleiste | Alt oder F10 geht hinein und hinaus, Alt+Buchstabe öffnet ein Menü; darin Pfeil links und rechts zum nächsten, Pfeil ab und Eingabetaste öffnen, Escape verlässt sie |
| Scrollbereich | Pfeile, auch links und rechts, wenn er waagerecht scrollt, Bild auf und ab, Pos1 und Ende, wenn das Control darin sie nicht selbst braucht |
| Textfeld | Pfeile, Pos1, Ende, mit Strg wortweise, mit Umschalt auswählend; Strg+A, C, X, V, Z, Y; Menütaste |
| Editor | dazu Pfeil auf und ab, mit Strg absatzweise, Bild auf und ab; Pos1 und Ende gelten für die Reihe, mit Strg für den Text; Strg+Tab fügt einen Tabulator ein, außer in einem Reiter |

**Mausrad.** Slider, Drehregler, Zahlenfeld und eine zugeklappte ComboBox ändern ihren Wert, wenn sie den Fokus haben und die
Maus über ihnen steht. Ohne Fokus scrollt der Bereich, in dem sie liegen: So verstellt niemand beim Scrollen aus Versehen etwas.
Mit Strg ändert es den Zoom der ganzen View, wenn das Programm es mit `ViewEnableZoom` erlaubt. Sonst bekommt es das Fenster des Programms.

**Alt+Buchstabe.** In Menüs wirkt ein `&` immer. Für Buttons und andere Beschriftungen schaltet das Programm es je View
ein:

```purebasic
AUI::ViewSetAccessKeys(view, #True)
AUI::LabelCreate(view, 20, 20, 80, 30, "&Name", AUI::#Label_Left)   ; Alt+N geht in das Feld dahinter
name = AUI::TextFieldCreate(view, 100, 20, 200, 30, "")
sichern = AUI::ButtonCreate(view, 100, 60, 200, 34, "&Speichern && schließen")   ; Alt+S, zu sehen ist ein &
```

Die Buchstaben sind wie in Windows erst unterstrichen, wenn der Benutzer Alt drückt. `ControlGetText` liefert den Text mit
`&`, ein Screenreader den ohne. Benutzt das Programm Alt+Buchstabe selbst mit `AddKeyboardShortcut`, geht das vor.

@FUNCTIONS ViewSetAccessKeys@

## Andere Sprachen

Im Ordner `dll` liegt AsmUI als DLL für Windows x64. Sie enthält dieselben Funktionen, PureBasic ist dafür nicht nötig:

| Datei | Wofür |
|---|---|
| `asmui.dll` | gehört neben das fertige Programm |
| `asmui.h`, `asmui.lib` | für C und C++ |
| `AsmUI.cs` | für C#, einfach mit übersetzen |
| `asmui_svg.dll` | nur für Bilder und Oberflächen aus SVG, gehört dann daneben |
| `asmui_svg.h`, `asmui_svg.lib`, `AsmUI_Svg.cs` | dasselbe wie oben für `asmui_svg.dll` |

**Namen.** Aus `AUI::ButtonCreate()` wird in C `AUI_ButtonCreate()` und in C# `AUI.ButtonCreate()`, aus `AUI::#Event_Click` wird
`AUI_Event_Click` und `AUI.Event_Click`. `AUISvg::Load()` heißt `AUISvg_Load()` und `AUISvg.Load()`. Damit gilt alles in dieser Referenz auch dort. Wer eine andere Sprache benutzt, übersetzt die Typen so:

| PureBasic | C | C# | Größe |
|---|---|---|---|
| `.i` Handle, Fenster, Zeiger | `intptr_t` | `IntPtr` | 64 Bit |
| `.l` Zahl | `int32_t` | `int` | 32 Bit |
| `.f` | `float` | `float` | 32 Bit |
| `.s` Text | `const wchar_t *` | `string` | UTF-16, am Ende eine Null |

**Ereignisse** kommen über einen Rückruf statt über `WaitWindowEvent()`. AsmUI ruft ihn auf, sobald die Nachrichtenschleife des Programms
an der Reihe ist, nie mitten in einem Aufruf. Er darf deshalb alles, auch Controls freigeben, Dialoge zeigen und `Shutdown()` aufrufen:

```c
static void on_event(intptr_t window, int32_t event, intptr_t handle, intptr_t info)
{
    if (event == AUI_Event_Click && handle == button) AUI_ControlSetText(label, L"Geklickt");
}

AUI_Init();
AUI_EventSetCallback(on_event, 0);                          /* nach jedem Init neu */
view = AUI_ViewCreate((intptr_t)window, 0, 0, 420, 200);
button = AUI_ButtonCreate(view, 20, 20, 150, 40, L"Übernehmen");
```

`AUI_EventSetCallback(callback, info)` gibt es nur in der DLL. `info` ist ein beliebiger Wert, den der Rückruf wiederbekommt, 0 als `callback`
schaltet ihn ab. Das Ergebnis ist 1, bei einem Fehler 0. Der Rückruf bekommt das Fenster, in dem die View liegt, das Ereignis und das Handle.
Wo in dieser Referenz `EventType()` und `EventData()` stehen, sind diese beiden gemeint.

In C# geht es genauso:

```csharp
AUI.EventSetCallback(delegate(IntPtr window, int type, IntPtr handle, IntPtr info)
{
    if (type == AUI.Event_Click && handle == button) AUI.ControlSetText(label, "Geklickt");
}, IntPtr.Zero);
```

**Bilder und Oberflächen aus SVG** liest `asmui_svg.dll`. Die Handles daraus gelten in `asmui.dll` und umgekehrt, den Fehlercode nennt immer
`AUI_LastError()`:

```c
#include "asmui_svg.h"                                      /* bindet asmui.h mit ein */

icon = AUISvg_Load(L"speichern.svg");
AUI_ControlSetPicture(button, icon);
AUI_ObjectFree(icon);
gui = AUISvg_GuiLoad(view, L"formular.svg");
save = AUISvg_GuiControl(gui, L"button-anlegen");
AUI_LayoutFill(gui, 0);
```

- **Beide DLLs müssen aus derselben Version stammen.** Sonst liefern alle Funktionen von `asmui_svg.dll` 0 und `AUI_LastError()`
  `AUI_ErrorCode_WrongVersion`. `asmui.dll` muss dafür ihren Namen behalten.
- **Den Text von `AUISvg_Report()`** gibt es in C bis zum nächsten Aufruf davon, er ist nie `NULL`.
- **`asmui.dll` exportiert auch Namen, die mit `AUI_Private_` anfangen.** Sie gehören `asmui_svg.dll` und ändern sich ohne Ankündigung.

Außerdem gilt für beide DLLs:

- **Texte:** `ControlGetText`, `ListGetText`, `TableGetText` und `DropText` liefern in C einen Zeiger auf den Text in AsmUI. Er gilt bis zur nächsten
  Änderung, wer ihn länger braucht, kopiert ihn. Bei einem Fehler ist er `NULL`. In C# kommt immer eine Kopie, bei einem Fehler ein leerer Text.
- **Maße:** AsmUI rechnet in Einheiten, die mit der Skalierung wachsen. In einem Programm, das die Skalierung selbst beachtet, sind das Pixel mal 96
  geteilt durch `GetDpiForWindow()`. Der Zoom einer View ändert daran nichts.
- **Eigene Controls** gehen ebenso, `AUI_CustomProc` in `asmui.h` und `AUI.CustomProc` in `AsmUI.cs` zeigen die Parameter.
- **Ausnahmen:** Aus einem Rückruf darf in C++ und C# keine Ausnahme nach außen dringen, sie muss vorher abgefangen sein.
- **Tasten:** Schleifen mit `IsDialogMessage()` brauchen nichts weiter. Windows Forms behält Pfeiltasten und Eingabetaste sonst für sich, die Klasse
  `AsmView` in `examples\Deutsch\dll\AsmView.cs` ändert das und lässt sich so übernehmen.
- **Drag-and-drop:** Vor `DropEnable` gehört in C einmal `OleInitialize(NULL)`. In Windows Forms genügt `[STAThread]` über `Main` zusammen mit
  `Application.OleRequired()`.
- **Entladen:** `FreeLibrary()` lässt `asmui.dll` im Speicher, bis das Programm endet. Ein Screenreader darf sie noch benutzen. `asmui_svg.dll`
  verschwindet wirklich, ihre Bilder und Oberflächen bleiben.
- **Nicht enthalten** sind Diagramme.

Fertige Beispiele stehen in `examples\Deutsch\dll`: `HalloWelt.c` und `HalloWelt.cs` nur mit `asmui.dll`, `SvgFormular.c` und `SvgFormular.cs` mit einer
Oberfläche aus SVG.

## Grenzen dieser Version

- Eigene Controls haben keine Eingabemethode für Chinesisch, Japanisch oder Koreanisch.
- Tabellen sortiert der Benutzer mit der Maus, für die Tastatur sieht das Programm bei Bedarf einen Button mit `TableSort` vor. Spalten
  lassen sich anhängen und verstecken, aber nicht umordnen oder entfernen. Zellen ändert nur das Programm.
- Emoji erscheinen einfarbig, Beschriftungen laufen immer von links nach rechts.
- Das dunkle Design ändert von selbst nur Views. Gadgets von PureBasic färbt das Programm, soweit sie es zulassen.
- Drag-and-drop überträgt Text und Dateien, keine Bilder und keinen formatierten Text. In breiten Tabellen scrollt es dabei nur senkrecht.
- Diagramme gibt es nur in PureBasic, nicht in den DLLs für andere Sprachen.
- In Menüs überspringt die Tastatur gesperrte Einträge. Alt+Buchstabe gibt es nicht für Reiter und Gruppenrahmen.

### Noch nicht geprüft

Alles andere in dieser Referenz ist auf Windows 10 (22H2) mit beiden Compilern von PureBasic 6.50 geprüft, beide DLLs außerdem mit C# (.NET Framework 4.8), GCC und
Visual C++. Offen ist:

- **Windows 11.** AsmUI benutzt nichts, was es dort nicht gibt, gelaufen ist es dort aber noch nicht.
- **Ein Mensch mit einem Screenreader.** Geprüft ist die Schnittstelle von Windows, über die alle Screenreader lesen und bedienen, mit zwei
  verschiedenen Programmen dafür.
- **Eine echte Eingabemethode** für Chinesisch, Japanisch oder Koreanisch. Sie ist eingebaut und mit nachgestellten Eingaben geprüft.
- **Mehrere Bildschirme mit verschiedener Skalierung.** Der Wechsel dazwischen ist nur nachgestellt, der Prüfrechner hat überall 100 %.
- **Eine in Figma oder Illustrator gestaltete Oberfläche** mit Text und benannten Controls. Bilder aus beiden Programmen sind geprüft, Oberflächen
  nur aus Inkscape.
- **Ziehen mit vertauschten Maustasten.** `DragStart` berücksichtigt die Einstellung von Windows, ausprobiert ist es nicht.
- **Beide DLLs in WPF, in .NET ab Version 5 und in weiteren Sprachen.**
- **Alt+Tab, bei dem die Tab-Taste erst nach dem Wechsel losgelassen wird.**
