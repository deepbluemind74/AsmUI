# AsmUI 1.11.0

*[English](README.md)*

AsmUI ist ein GUI-Framework für **PureBasic 6.50 x64**, geschrieben in Assembler. Es zeichnet moderne Controls in normale PureBasic-Fenster, direkt neben vorhandene Gadgets. Es wird in das Programm gelinkt, eine DLL muss also nicht mit. Für **C, C# und andere Sprachen** gibt es dasselbe Framework als DLL.

![Alle Controls im dunklen Design](images/controls-dark.png)

![Diagramme](images/charts.png)

## Was es kann

- **Controls:** Label, Button, Checkbox, Optionsfeld, Schalter, Slider, Drehregler, Fortschrittsbalken, Textfeld, Zahlenfeld, mehrzeiliger Editor, Bild, Liste, sortierbare Tabelle, ComboBox, Reiter oben oder links, Gruppenrahmen, Scrollbereich, Menüs und Tooltips
- **Diagramme:** Linien, Balken und Kreise mit Zeitachse und Zoom (nur in PureBasic)
- **SVG:** scharfe Icons und Bilder oder ein ganzes Formular, gestaltet in Inkscape oder Figma
- **Eigene Controls,** die du in PureBasic selbst zeichnest, auch Listen, die ein Screenreader lesen kann
- **Jede Schrift, Fotos und eigene Mauszeiger,** dazu ein Zoom von 25 bis 400 % für eine ganze View
- **Anordnung** in Zeilen und Spalten, die mit dem Fenster wachsen
- **Helles und dunkles Design,** eigene Farben, scharf bei jeder Skalierung
- **Drag-and-drop, weiche Übergänge, vollständige Bedienung mit der Tastatur**
- **Barrierefrei:** Screenreader lesen und bedienen jedes Control über UI Automation, der hohe Kontrast von Windows gilt sofort

## Mit AsmUI entwickelt

[SysMonPB](https://github.com/deepbluemind74/SysMonPB) ist ein Systemmonitor für Windows mit 40 Designs, Diagrammen und einer sortierbaren Prozesstabelle. Seine Oberfläche ist komplett mit AsmUI entwickelt. Der Quelltext ist öffentlich und zeigt damit auch, wie ein größeres Programm mit AsmUI aufgebaut ist.

## Voraussetzungen

- Windows 10 oder neuer, 64 Bit. Geprüft ist es unter Windows 10 (22H2), noch nicht unter Windows 11.
- PureBasic 6.50 x64, ASM- oder C-Backend. Die DLLs brauchen kein PureBasic.

## Erste Schritte in PureBasic

1. Den Ordner `AsmUI` in dein Projekt kopieren.
2. `AsmUI.pbi` einbinden und dieses Programm starten:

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

Für SVG bindest du stattdessen `AsmUI_Svg.pbi` ein, für Diagramme `AsmUI_Chart.pbi`. Beide binden `AsmUI.pbi` selbst ein und gehen auch zusammen. Sie sind getrennt, weil PureBasic alles Eingebundene mit in das Programm packt: SVG macht es rund 350 KB größer, Diagramme rund 135 KB.

## Erste Schritte in C und C#

Alles Nötige liegt in `AsmUI\dll`:

- **C und C++:** `asmui.h` einbinden, mit `asmui.lib` linken, `asmui.dll` mitgeben.
- **C#:** `AsmUI.cs` mit übersetzen, `asmui.dll` mitgeben. Das Projekt muss auf x64 stehen.
- **SVG:** zusätzlich die Dateien mit `asmui_svg` oder `AsmUI_Svg` im Namen.

Den Rest erklärt der Abschnitt „Andere Sprachen“ der [Referenz](AsmUI/Referenz.md).

## AsmUI mit einem KI-Assistenten verwenden

[AsmUI/KI.md](AsmUI/KI.md) ist eine Kurzanleitung für KI-Assistenten wie Claude Code, Codex, Cursor oder ChatGPT. Sie sagt der KI, wo sie nachschlagen soll, zeigt ein vollständiges Grundgerüst, nennt die Regeln, gegen die man leicht verstößt, und erklärt, wie man eine Oberfläche mit WebView2 auf AsmUI umstellt. Du selbst musst sie nicht lesen. Dieselbe Anleitung auf Englisch ist [AsmUI/AI.md](AsmUI/AI.md), eine von beiden genügt.

**Wenn die KI die Dateien deines Projekts lesen kann:**

1. Den Ordner `AsmUI` in dein Projekt kopieren. `KI.md` und die Referenz liegen darin.
2. Die Anleitung im Auftrag nennen, zum Beispiel:

```text
Lies zuerst AsmUI/KI.md ganz und halte dich daran. Baue dann mit AsmUI
ein Fenster, das Adressen verwaltet: eine Tabelle, ein Suchfeld und
Buttons zum Hinzufügen und Löschen.
```

```text
Lies zuerst AsmUI/KI.md ganz und halte dich daran, besonders an
Abschnitt 5. Stelle dann die WebView2-Oberfläche dieses Projekts auf
AsmUI um. Zeig mir vorher, was sich nicht umstellen lässt.
```

3. Damit du das nicht jedes Mal schreiben musst, kommt diese Zeile in die Datei, die deine KI bei jedem Start liest, zum Beispiel `CLAUDE.md` oder `AGENTS.md`:

```text
Die Oberfläche benutzt AsmUI. Lies AsmUI/KI.md, bevor du sie änderst.
```

**In einem Chat ohne Zugriff auf deine Dateien:** `KI.md`, `AsmUI.pbi` und `Referenz.md` anhängen, für SVG oder Diagramme auch `AsmUI_Svg.pbi` oder `AsmUI_Chart.pbi`, und beschreiben, was du möchtest. Das Ergebnis übersetzt du selbst und kopierst Fehlermeldungen zurück in den Chat.

Auch eine KI macht Fehler. Übersetze das Programm und probiere es aus, bevor du es weitergibst.

## Was hier liegt

| Pfad | Inhalt |
|---|---|
| [AsmUI/Referenz.md](AsmUI/Referenz.md) | jede Funktion und Konstante, jede Funktion mit einem Beispiel |
| [examples](examples/README.de.md) | 14 Programme in PureBasic, je 2 in C und C#, alle auf Deutsch und Englisch |
| [CHANGELOG.de.md](CHANGELOG.de.md) | was sich in welcher Version geändert hat |
| `AsmUI` | die Bibliothek für PureBasic |
| [AsmUI/KI.md](AsmUI/KI.md) | Kurzanleitung für KI-Assistenten, die mit AsmUI ein Programm bauen oder eine Oberfläche mit WebView2 umstellen |
| `AsmUI\dll` | die DLLs mit den Dateien für C, C++ und C# |
| [source](https://github.com/deepbluemind74/AsmUI/tree/main/source) | der vollständige Quelltext, nur auf GitHub |
| [AsmUI/LICENSE.txt](AsmUI/LICENSE.txt) | Lizenz von AsmUI (MIT) |
| [AsmUI/THIRD-PARTY.txt](AsmUI/THIRD-PARTY.txt) | Lizenz des XML-Parsers expat |

Die Anleitungen und die Beispielprogramme gibt es auf Deutsch und Englisch. Nur die Kommentare in den Dateien der Bibliothek, zum Beispiel in `AsmUI.pbi` und `asmui.h`, und im Quelltext sind deutsch.

## Quelltext

Der [Ordner source auf GitHub](https://github.com/deepbluemind74/AsmUI/tree/main/source) enthält alles, woraus AsmUI entsteht: den Assembler-Code, die Module für PureBasic, alle Tests und die Skripte zum Bauen. So kompilierst du es selbst:

1. Das Repository holen: `git clone https://github.com/deepbluemind74/AsmUI.git` oder auf GitHub „Code“ und dann „Download ZIP“.
2. Nötig sind Windows, [FASM](https://flatassembler.net/download.php) 1.73.35 in `C:\fasm` und PureBasic 6.50 x64.
3. In PowerShell, im Ordner `source`: `powershell -ExecutionPolicy Bypass -File tools\Build.ps1`

Nach wenigen Sekunden liegt die Bibliothek in `source\build\AsmUI`. Die [Bauanleitung](https://github.com/deepbluemind74/AsmUI/blob/main/source/README.de.md) erklärt andere Ordner für die Werkzeuge, die Tests und worauf es bei Änderungen ankommt. Wer AsmUI nur benutzen will, braucht das alles nicht.

## Gut zu wissen

- **Verträglichkeit:** Funktionen und Konstanten ändern sich in keiner Version 1.x, es kommt nur etwas dazu.
- **Gleiche Version:** `AsmUI.pbi` und `asmui.obj` oder beide DLLs immer aus demselben Paket nehmen.
- **Wer ein Programm mit SVG veröffentlicht,** legt [THIRD-PARTY.txt](AsmUI/THIRD-PARTY.txt) bei. Ohne SVG ist das nicht nötig.
- **Grenzen** und was noch nicht geprüft ist, stehen am Ende der [Referenz](AsmUI/Referenz.md).

## Lizenz

MIT: Du darfst AsmUI frei benutzen, auch in Programmen, die du verkaufst. Lege deinem Programm [LICENSE.txt](AsmUI/LICENSE.txt) bei.
