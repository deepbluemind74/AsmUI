# Beispiele

*[English](README.md)*

Die deutschen Programme liegen im Ordner [Deutsch](Deutsch). Der Ordner [English](English) enthält dieselben auf Englisch, mit englischen Namen.

## PureBasic

Eine Datei in der PureBasic-IDE öffnen und mit F5 starten. Die Programme finden die Bibliothek im Ordner `AsmUI` neben diesem hier. Am besten mit `HalloWelt.pb` anfangen, dann `AlleControls.pb`.

| Datei | Zeigt |
|---|---|
| `HalloWelt.pb` | das kleinste Programm |
| `AlleControls.pb` | jedes Control zum Ausprobieren, Reiter oben oder links |
| `Formular.pb` | ein Formular aus Zeilen und Spalten, das mit dem Fenster wächst, helles und dunkles Design, Alt+Buchstabe, Prüfung beim Verlassen eines Felds |
| `Einstellungen.pb` | eine Seite mit Einstellungen im Scrollbereich, Design und Akzentfarbe |
| `Aufgaben.pb` | eine Aufgabenliste mit ComboBox, Eingabetaste im Textfeld, Kontextmenü, Tooltips und Umordnen mit Drag-and-drop |
| `Dateien.pb` | Menüleiste mit Untermenüs, Liste mit Bildern und Mehrfachauswahl, Dateien aus dem Explorer |
| `Tabelle.pb` | eine Tabelle, deren Spalten sich sortieren und ziehen lassen, Ändern und Entfernen von Zeilen |
| `Notizen.pb` | ein mehrzeiliger Editor mit Menüleiste, Laden und Speichern, dazu ein Protokoll |
| `Diagramme.pb` | Linien, Balken und Kreis mit Zoom |
| `Bilder.pb` | SVG als Bild und als Icon in Buttons |
| `SvgFormular.pb` | ein Formular, das vollständig aus `formular.svg` entsteht; in Inkscape ändern und neu starten |
| `SvgReiter.pb` | Reiter, Rahmen und alle Arten von Eingaben aus `einstellungen.svg` |
| `EigeneControls.pb` | vier eigene Controls: Sterne, Farbwahl, Anzeigeinstrument und Verlauf |
| `EigeneListe.pb` | ein Adressbuch als eigene Liste mit Fotos, eigenen Schriften, Suchfeld und Zoom |

## C und C#

Sie liegen im Ordner `Deutsch\dll`. Am Anfang jeder Datei steht der Befehl zum Übersetzen.

| Datei | Zeigt |
|---|---|
| `HalloWelt.c`, `HalloWelt.cs` | das erste Programm, nur mit `asmui.dll` |
| `SvgFormular.c`, `SvgFormular.cs` | ein Formular aus `formular.svg`, mit beiden DLLs |
| `AsmView.cs` | eine View als Control für Windows Forms, zum Übernehmen |

Neben dem fertigen Programm muss `asmui.dll` liegen, für SVG auch `asmui_svg.dll`. Die SVG-Beispiele brauchen außerdem `formular.svg`; wo, steht im Kommentar am Anfang der Datei.
