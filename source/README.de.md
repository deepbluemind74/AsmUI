# AsmUI 1.10.0 – Quelltext

*[English](README.md)*

Aus diesem Ordner entsteht alles, woraus AsmUI besteht: `asmui.obj` mit den PureBasic-Dateien, `asmui.dll`, `asmui_svg.dll`, die Dateien für C und C# und die Referenz. Wer AsmUI nur benutzen will, nimmt das fertige Paket `AsmUI-1.10.0.zip` aus den [Releases](https://github.com/deepbluemind74/AsmUI/releases), dort muss nichts gebaut werden.

## Was man braucht

| Werkzeug | Wofür |
|---|---|
| Windows 10 oder neuer, 64 Bit | bringt PowerShell 5.1 und den C#-Compiler für die Tests mit |
| [FASM](https://flatassembler.net/download.php) für Windows, genau **1.73.35** | übersetzt `asmui.obj`; andere Versionen lehnt der Build ab |
| PureBasic **6.50 x64** | bringt den Linker für die DLLs mit, übersetzt `asmui_svg.dll`, Tests und Beispiele |
| gcc, zum Beispiel aus MSYS2, im `PATH` | freiwillig: übersetzt in den Tests die Beispiele in C |
| Windows SDK 10.0.26100.0 | freiwillig: nur für `tools\Constants.ps1` |

## Bauen

FASM wird in `C:\fasm` erwartet, PureBasic in `C:\Program Files\PureBasic`. Liegt es woanders, zuerst diese Variablen setzen. In PowerShell, in diesem Ordner:

```powershell
$env:ASMUI_FASM = 'C:\Pfad\zu\fasm'            # darin liegen FASM.EXE und INCLUDE
$env:ASMUI_PUREBASIC = 'C:\Pfad\zu\PureBasic'  # darin liegt Compilers

powershell -ExecutionPolicy Bypass -File tools\Build.ps1
```

Nach wenigen Sekunden steht dort `Build PASS`. Die Bibliothek liegt dann in `build\AsmUI` zusammen mit der Referenz (`Referenz.md`, auf Englisch `Reference.md`), die DLLs in `build\AsmUI\dll`. Die Beispiele in `examples\Deutsch` finden sie dort und lassen sich aus der PureBasic-IDE starten. Dieselben Programme auf Englisch liegen in `examples\English`.

| Skript | Wofür |
|---|---|
| `tools\Build.ps1` | baut Bibliothek, DLLs, die deutsche Referenz und die englischen Beispiele |
| `tools\Test.ps1` | baut und startet alle Tests mit beiden Compilern von PureBasic, rund drei Minuten. Solange Maus und Tastatur ruhen lassen, manche Tests öffnen Fenster |
| `tools\Package.ps1` | baut in `build\release` das Paket zum Weitergeben, mit der englischen Referenz |
| `tools\Constants.ps1` | erzeugt `src\abi\sdk.inc` und `tests\Uia.pbi` neu aus dem Windows SDK |

Eine selbst gebaute Datei gleicht der veröffentlichten nicht Byte für Byte, denn darin steht, wann sie gebaut wurde.

## Was wo liegt

| Pfad | Inhalt |
|---|---|
| `src\asmui.asm` | Hauptdatei, bindet alle anderen Teile ein |
| `src\abi` | Makros für Funktionen, Konstanten von Windows, der ABI-Wächter für die Tests |
| `src\core`, `src\gfx`, `src\text` | Speicher und Handles, Zeichnen, Text |
| `src\widget`, `src\window` | Controls und Layout, Fenster, Menüs und Eingabe |
| `src\access` | UI Automation für Screenreader |
| `src\dll` | was nur die DLLs brauchen, Vorlagen für C und C# |
| `src\AsmUI*.pbi` | die Module für PureBasic |
| `src\Referenz.md`, `src\package` | Texte der Anleitungen |
| `src\KI.md`, `src\AI.md` | Kurzanleitung für KI-Assistenten, die AsmUI benutzen, auf Deutsch und Englisch |
| `src\Api.txt` | die festgeschriebene Schnittstelle |
| `tests`, `examples` | Tests und Beispielprogramme |

## Wer etwas ändert

- **Funktionen** entstehen nur mit den Makros `func` (intern) und `api` (öffentlich). Aus der `api`-Zeile entstehen die Deklarationen für PureBasic, C und C#.
- **Aufrufe** halten die Win64-Aufrufkonvention ein und benutzen nur `invoke` und `fastcall`.
- **Nie `[label+register]` schreiben,** sondern `lea rdx,[label]` und dann `[rdx+rcx*8]`. Die Kurzform würde abstürzen, der Build lehnt sie ab.
- **Die Schnittstelle steht fest.** Vorhandene Zeilen in `src\Api.txt` ändern sich nicht, neue kommen unten dazu.
- **Eine neue öffentliche Funktion** braucht eine Zeile in `src\Api.txt`, einen Abschnitt in `src\Referenz.md`, ein Beispiel in `tests\ReferenceTests.pb`, einen Aufruf in `tests\dll\Binding.cs` und mindestens einen Test. Ihre Texte gehören auf Englisch in `src\package\Reference.en.txt`, sonst scheitert der Build.
- **Beispiele** stehen auf Deutsch in `examples\Deutsch`. Die englischen macht der Build daraus und aus `src\package\Examples.en.txt` in `examples\English`; fehlt dort ein Text, nennt er ihn.
- **Kodierung:** `.asm` und `.inc` als UTF-8 ohne BOM, `.pb`, `.pbi`, `.ps1`, `.c`, `.h` und `.cs` mit BOM. Der Build prüft das.

## Lizenz

MIT, siehe [LICENSE.txt](LICENSE.txt). Der XML-Parser expat im SVG-Teil hat eine eigene Lizenz, siehe [THIRD-PARTY.txt](THIRD-PARTY.txt). FASM und PureBasic sind nicht enthalten.
