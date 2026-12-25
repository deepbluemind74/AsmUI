# Examples

*[Deutsch](README.de.md)*

## PureBasic

Open a file in the PureBasic IDE and start it with F5. The programs find the library in the folder `AsmUI` next to this one. Start with `HalloWelt.pb`, then `AlleControls.pb`. The programs show German text.

| File | Shows |
|---|---|
| `HalloWelt.pb` | the smallest program ("Hello World") |
| `AlleControls.pb` | every control to try out |
| `Formular.pb` | a form with rows and columns that grows with the window, light and dark theme, Alt+letter |
| `Einstellungen.pb` | a settings page with a scroll area, theme and accent color |
| `Aufgaben.pb` | a task list with combo box, context menu, tooltips and reordering by drag and drop |
| `Dateien.pb` | menu bar with submenus, a list with pictures and multiple selection, files dropped from Explorer |
| `Tabelle.pb` | a table whose columns can be sorted and resized, changing and removing rows |
| `Notizen.pb` | a multi-line editor with menu bar, loading and saving, and a log |
| `Diagramme.pb` | line, bar and pie charts with zoom |
| `Bilder.pb` | SVG as a picture and as icons in buttons |
| `SvgFormular.pb` | a form made entirely from `formular.svg`; change it in Inkscape and start the program again |
| `SvgReiter.pb` | tabs, frames and all kinds of input from `einstellungen.svg` |
| `EigeneControls.pb` | four custom controls: stars, color picker, gauge and curve |

## C and C#

They are in the folder `dll`. The first lines of each file give the command to compile it.

| File | Shows |
|---|---|
| `HalloWelt.c`, `HalloWelt.cs` | the first program, with `asmui.dll` only |
| `SvgFormular.c`, `SvgFormular.cs` | a form from `formular.svg`, with both DLLs |
| `AsmView.cs` | a view as a control for Windows Forms, ready to reuse |

`asmui.dll`, and for SVG `asmui_svg.dll`, must be next to the finished program. The SVG examples also need `formular.svg`; the comment at the top of the file tells where.
