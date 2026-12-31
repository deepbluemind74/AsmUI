# AsmUI 1.12.0

*[Deutsch](README.de.md)*

AsmUI is a GUI framework for **PureBasic 6.50 x64**, written in assembly language. It draws modern controls in ordinary PureBasic windows, right next to your existing gadgets. It is linked into your program, so there is no DLL to ship. For **C, C# and other languages** the same framework comes as a DLL.

![All controls in the dark theme](images/controls-dark.png)

![Charts](images/charts.png)

## What it offers

- **Controls:** label, button, check box, radio button, switch, slider, knob, progress bar, text field, number field, multi-line editor, image, list, sortable table, combo box, tabs at the top or on the left, group frame, scroll area, menus and tooltips
- **Charts:** lines, bars and pies with a time axis and zoom (PureBasic only)
- **SVG:** sharp icons and pictures, or a whole form designed in Inkscape or Figma
- **Custom controls** that you draw yourself in PureBasic, including lists that screen readers can read
- **Any font, photos and your own mouse pointers,** and a zoom from 25 to 400 % for a whole view
- **Layout** with rows and columns that grow with the window
- **Light and dark theme,** custom colors, sharp at any display scaling
- **Drag and drop, smooth transitions, full keyboard operation**
- **Accessible:** screen readers read and operate every control through UI Automation, and the high contrast setting of Windows applies at once

## Made with AsmUI

[SysMonPB](https://github.com/deepbluemind74/SysMonPB) is a system monitor for Windows with 40 themes, charts and a sortable process table. Its interface was developed entirely with AsmUI. The source code is public, so it also shows how a larger program with AsmUI is put together.

## Requirements

- Windows 10 or later, 64-bit. It has been tested on Windows 10 (22H2), not yet on Windows 11.
- PureBasic 6.50 x64, ASM or C backend. The DLLs do not need PureBasic.

## Getting started in PureBasic

1. Copy the folder `AsmUI` into your project.
2. Include `AsmUI.pbi` and run this program:

```purebasic
EnableExplicit
XIncludeFile "AsmUI\AsmUI.pbi"

Define view, button, event
If AUI::Init() = 0 : End 1 : EndIf
OpenWindow(0, 0, 0, 420, 200, "Demo", #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
view = AUI::ViewCreate(WindowID(0), 0, 0, 420, 200)
button = AUI::ButtonCreate(view, 20, 20, 150, 40, "Apply")

Repeat
  event = WaitWindowEvent()
  If event = AUI::#Event And EventType() = AUI::#Event_Click And EventData() = button
    Debug "Clicked"
  EndIf
Until event = #PB_Event_CloseWindow
AUI::Shutdown()
```

Include `AsmUI_Svg.pbi` instead if you need SVG, and `AsmUI_Chart.pbi` for charts. Both include `AsmUI.pbi` themselves and can be used together. They are separate because PureBasic links everything that is included: SVG adds about 350 KB to your program, charts about 135 KB.

## Getting started in C and C#

Everything needed is in `AsmUI\dll`:

- **C and C++:** include `asmui.h`, link `asmui.lib`, ship `asmui.dll`.
- **C#:** compile `AsmUI.cs` along, ship `asmui.dll`. The project must target x64.
- **SVG:** additionally the files named `asmui_svg` or `AsmUI_Svg`.

The section "Other languages" of the [reference](AsmUI/Reference.md) explains the rest.

## Using AsmUI with an AI assistant

[AsmUI/AI.md](AsmUI/AI.md) is a short guide for AI assistants such as Claude Code, Codex, Cursor or ChatGPT. It tells the AI where to look things up, shows a complete starting program, lists the rules that are easy to break and explains how to convert a WebView2 interface to AsmUI. You do not have to read it yourself. The same guide in German is [AsmUI/KI.md](AsmUI/KI.md); one of the two is enough.

**If the AI can read the files of your project:**

1. Copy the folder `AsmUI` into your project. It contains `AI.md` and the reference.
2. Mention the guide in your task, for example:

```text
Read AsmUI/AI.md completely first and follow it. Then build a window with
AsmUI that manages addresses: a table, a search field and buttons to add
and delete.
```

```text
Read AsmUI/AI.md completely first and follow it, especially section 5.
Then convert the WebView2 interface of this project to AsmUI. Show me
first what cannot be converted.
```

3. So that you do not have to repeat it, write this line into the file your AI reads at every start, for example `CLAUDE.md` or `AGENTS.md`:

```text
The user interface uses AsmUI. Read AsmUI/AI.md before changing it.
```

**In a chat without access to your files:** attach `AI.md`, `AsmUI.pbi` and `Reference.md`, for SVG or charts also `AsmUI_Svg.pbi` or `AsmUI_Chart.pbi`, and describe what you want. Compile the result yourself and paste any error message back into the chat.

An AI can still make mistakes. Compile and try out the program before you pass it on.

## What is in here

| Path | Content |
|---|---|
| [AsmUI/Reference.md](AsmUI/Reference.md) | every function and constant, each function with an example |
| [examples](examples/README.md) | 14 programs in PureBasic, 2 each in C and C#, all in English and German |
| [CHANGELOG.md](CHANGELOG.md) | what changed in which version |
| `AsmUI` | the library for PureBasic |
| [AsmUI/AI.md](AsmUI/AI.md) | short guide for AI assistants that build a program with AsmUI or convert a WebView2 interface to it |
| `AsmUI\dll` | the DLLs with the files for C, C++ and C# |
| [source](https://github.com/deepbluemind74/AsmUI/tree/main/source) | the complete source code, on GitHub only |
| [AsmUI/LICENSE.txt](AsmUI/LICENSE.txt) | license of AsmUI (MIT) |
| [AsmUI/THIRD-PARTY.txt](AsmUI/THIRD-PARTY.txt) | license of the XML parser expat |

The manuals and the example programs exist in English and German. Only the comments in the library files, for example in `AsmUI.pbi` and `asmui.h`, and in the source code are in German.

## Source code

The [folder source on GitHub](https://github.com/deepbluemind74/AsmUI/tree/main/source) contains everything AsmUI is built from: the assembly code, the PureBasic modules, all tests and the build scripts. To compile it yourself:

1. Get the repository: `git clone https://github.com/deepbluemind74/AsmUI.git`, or "Code" and then "Download ZIP" on GitHub.
2. You need Windows, [FASM](https://flatassembler.net/download.php) 1.73.35 in `C:\fasm` and PureBasic 6.50 x64.
3. In PowerShell, in the folder `source`: `powershell -ExecutionPolicy Bypass -File tools\Build.ps1`

After a few seconds the library is in `source\build\AsmUI`. The [build guide](https://github.com/deepbluemind74/AsmUI/blob/main/source/README.md) explains other folders for the tools, the tests and what to watch out for when changing something. To only use AsmUI, you do not need any of this.

## Good to know

- **Compatibility:** functions and constants do not change in any version 1.x, things are only added.
- **Same version:** always take `AsmUI.pbi` and `asmui.obj`, or both DLLs, from the same package.
- **When you publish a program with SVG support,** include [THIRD-PARTY.txt](AsmUI/THIRD-PARTY.txt). Without SVG this is not necessary.
- **Known limits** and what has not been tested yet are listed at the end of the [reference](AsmUI/Reference.md).

## License

MIT: you may use AsmUI freely, also in commercial programs. Include [LICENSE.txt](AsmUI/LICENSE.txt) with your program.
