# Examples

*[Deutsch](README.de.md)*

The English programs are in the folder [English](English). The folder [Deutsch](Deutsch) contains the same programs in German, with German names.

## PureBasic

Open a file in the PureBasic IDE and start it with F5. The programs find the library in the folder `AsmUI` of this package, so keep the folders together. Start with `HelloWorld.pb`, then `AllControls.pb`.

| File | Shows |
|---|---|
| `HelloWorld.pb` | the smallest program |
| `AllControls.pb` | every control to try out, tabs at the top or on the left |
| `Form.pb` | a form with rows and columns that grows with the window, light and dark theme, Alt+letter, a check when leaving a field |
| `Settings.pb` | a settings page with a scroll area, theme and accent color |
| `Tasks.pb` | a task list with combo box, Enter in the text field, context menu, tooltips and reordering by drag and drop |
| `Files.pb` | menu bar with submenus, a list with pictures and multiple selection, files dropped from Explorer |
| `Table.pb` | a table whose columns can be sorted and resized, changing and removing rows |
| `Notes.pb` | a multi-line editor with menu bar, loading and saving, and a log |
| `Charts.pb` | line, bar and pie charts with zoom |
| `Pictures.pb` | SVG as a picture and as icons in buttons |
| `SvgForm.pb` | a form made entirely from `form.svg`; change it in Inkscape and start the program again |
| `SvgTabs.pb` | tabs, frames and all kinds of input from `settings.svg` |
| `CustomControls.pb` | four custom controls: stars, color picker, gauge and curve |
| `CustomList.pb` | an address book as a custom list with photos, your own fonts, a search field and zoom |

## C and C#

They are in the folder `English\dll`. The first lines of each file give the command to compile it.

| File | Shows |
|---|---|
| `HelloWorld.c`, `HelloWorld.cs` | the first program, with `asmui.dll` only |
| `SvgForm.c`, `SvgForm.cs` | a form from `form.svg`, with both DLLs |
| `AsmView.cs` | a view as a control for Windows Forms, ready to reuse |

`asmui.dll`, and for SVG `asmui_svg.dll`, must be next to the finished program. The SVG examples also need `form.svg`; the comment at the top of the file tells where.
