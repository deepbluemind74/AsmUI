# Änderungen

*[English](CHANGELOG.md)*

Programme für eine frühere Version 1.x lassen sich mit jeder späteren unverändert übersetzen.

## 1.12.0

- Verlassen: Nach `ViewEnableLeave` kommt `#Event_Leave`, wenn der Benutzer ein Control verlässt, auch zu einem Gadget oder einer anderen View. So lässt sich eine Eingabe gleich prüfen
- Ein Dialog oder ein anderes Programm zählt nicht als Verlassen, `ControlFocus` auch nicht
- Zum Ausprobieren: `Formular.pb` meldet einen fehlenden Namen, sobald man das Feld verlässt

## 1.11.0

- Eingabetaste: Nach `ViewEnableSubmit` meldet sie in Textfeld und Zahlenfeld `#Event_Submit`, einmal je Tastendruck. Ein Zahlenfeld übernimmt vorher seinen Wert
- Fokus: Nach `ViewEnableFocus` kommt `#Event_Focus`, wenn der Benutzer zu einem anderen Control wechselt, nicht bei `ControlFocus`
- Ohne die beiden Funktionen bleibt alles wie bisher

## 1.10.0

- Reiter links: Mit `TabsSetVertical` stehen die Reiter links untereinander, die Seite rechts daneben in der vollen Höhe
- Pfeil auf und ab wählen dort den nächsten Reiter. Ohne `TabsSetVertical` bleibt alles wie bisher

## 1.9.0

- Kontextmenü für Listen und Tabellen: Nach `ListEnableMenu` melden Rechtsklick, Menütaste und Umschalt+F10 `#Event_Menu`, `ListMenuRow` nennt die Zeile
- `MenuShow` klappt danach an der Maus auf, bei der Tastatur unter der Zeile. Ohne `ListEnableMenu` bleibt alles wie bisher

## 1.8.0

- Kontextmenü für Reiter: Nach `TabsEnableMenu` melden Rechtsklick, Menütaste und Umschalt+F10 auf einem Reiter `#Event_Menu`
- `MenuShow` klappt mit der Seite eines Reiters jetzt unter dem Reiter auf, bisher unter der ganzen Seite

## 1.7.2

- Behoben: In `examples\English` waren `form.svg` und `settings.svg` leer, deshalb liefen die englischen Beispiele mit SVG nicht
- Die Bibliothek selbst ist bis auf die Versionsnummer unverändert

## 1.7.1

- Behoben: `AsmUI_Chart.pbi` ließ sich nicht übersetzen, wenn `PureUnit.res` aus dem SDK von PureBasic im Ordner `Residents` liegt. Die Fehlermeldung war „'Defined' is not a valid operator“
- Sonst ist die Bibliothek bis auf die Versionsnummer unverändert

## 1.7.0

- Eigene Schriftdateien, ohne sie zu installieren: `FontFromMemory` lädt TTF, OTF und TTC aus dem Speicher, auch für Text in SVG. Neuer Fehlercode `#ErrorCode_InvalidFont`
- Farbverläufe und gestrichelte Linien in eigenen Controls: `PathGradient`, `PathGradientRadial`, `PathGradientColor`, `PathDash`
- Lage, Größe und Sichtbarkeit jedes Controls abfragen: `ControlGetX`, `ControlGetY`, `ControlGetWidth`, `ControlGetHeight`, `ControlGetVisible`
- Doppelklick in eigenen Controls: `#Custom_DoubleClick`
- Zoom einer View mit Strg+Mausrad: `ViewEnableZoom`, danach kommt `#Event_Zoom`
- Eine View als Bild, zum Speichern und Drucken: `#WM_PRINTCLIENT` ist jetzt zugesichert und in der Referenz beschrieben
- Tooltips für die Einträge von Menüs und Menüleisten: `ControlSetTooltip` nimmt sie jetzt an, auch gesperrte
- Behoben im Beispiel `EigeneListe.pb`: Strg+Mausrad änderte den Zoom nicht. Ein Doppelklick wählt jetzt ein Foto
- Behoben: Ein Tooltip, den ein eigenes Control in `#Custom_MouseMove` setzt, erschien erst nach einer weiteren Mausbewegung. So bekommt jede Stelle ihren eigenen, das Beispiel `EigeneControls.pb` zeigt es an der Farbwahl

## 1.6.1

- Behoben im Beispiel `EigeneListe.pb`: Die Bildlaufleiste ließ sich mit der Maus nicht bedienen
- Behoben im Beispiel `EigeneControls.pb`: Ein Klick auf die rechte Hälfte einer Farbe wählte die nächste, bei der letzten gar keine
- Die Bibliothek selbst ist bis auf die Versionsnummer unverändert

## 1.6.0

- Zoom für eine ganze View, von 25 bis 400 %: `ViewSetZoom`, `ViewGetZoom`
- Jede installierte Schrift für Controls und beim Zeichnen, mit Stärke, kursiv, Zeichenabstand und gleich breiten Ziffern: `FontCreate`, `ControlSetFont`, `PaintSetFont`, `FontTextWidth`, `FontTextHeight`
- Fotos: `PictureLoad` liest JPEG, PNG und andere Formate aus einer Datei, `PictureFromImage` übernimmt ein Bild von PureBasic
- Eigene Listen und Texte, die ein Screenreader lesen kann: `#Role_List`, `#Role_Text`, `CustomSetRowCount`, `CustomRow`
- Textfelder ohne eigenen Rahmen: `TextFieldSetFrame`
- Eigene Mauszeiger für eigene Controls: `CustomSetCursorHandle`
- `ViewGetFocus` sagt, welches Control den Fokus hat
- Neue Fehlercodes `#ErrorCode_InvalidPicture` und `#ErrorCode_NotAsked`
- Alle Beispiele jetzt auch auf Englisch, in `examples\English`. Neues Beispiel: ein Adressbuch als eigene Liste

## 1.5.1

- Behoben: Das Mausrad änderte den Slider nicht, auch nicht mit Fokus. Ebenso eigene Controls mit `#Role_Slider`
- Eine zugeklappte ComboBox mit Fokus wählt mit dem Mausrad den nächsten oder vorigen Eintrag

## 1.5.0

- Bilder und ganze Oberflächen aus SVG auch in C, C# und anderen Sprachen, mit `asmui_svg.dll`
- `asmui.dll` hat jetzt die Funktionen für Bilder, zum Beispiel `ImageCreate`, `ControlSetPicture` und `ListSetPicture`
- Neuer Fehlercode `#ErrorCode_WrongVersion`, wenn die beiden DLLs nicht zusammenpassen

## 1.4.0

- `asmui.dll` für C, C++, C# und andere Sprachen

## 1.3.0

- Weiche Übergänge: `AnimationEnable`
- Reiter, die der Benutzer schließen und verschieben kann: `TabsSetClosable`, `TabsSetMovable`
- Drag-and-drop von Text und Dateien, auch mit anderen Programmen: `DropEnable`, `DragEnable`, `DragStart`

## 1.2.0

- Zoom in Kreisdiagrammen und eine Zeitachse für waagerechte Balken
- Neues Ereignis `#Event_Zoom`
- Screenreader erfahren, wie weit ein Editor gescrollt ist, und können ihn scrollen

## 1.1.0

- Diagramme: gestapelte und waagerechte Balken, Zeitachse, Zoom

## 1.0.0

- Erste Version mit festgeschriebener Schnittstelle
