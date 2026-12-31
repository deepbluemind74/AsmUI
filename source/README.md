# AsmUI 1.11.0 – source code

*[Deutsch](README.de.md)*

This folder builds everything AsmUI consists of: `asmui.obj` with its PureBasic files, `asmui.dll`, `asmui_svg.dll`, the files for C and C#, and the reference. If you only want to use AsmUI, take the finished package `AsmUI-1.11.0.zip` from the [releases](https://github.com/deepbluemind74/AsmUI/releases) instead; nothing has to be built there.

## What you need

| Tool | Purpose |
|---|---|
| Windows 10 or later, 64-bit | includes PowerShell 5.1 and the C# compiler used by the tests |
| [FASM](https://flatassembler.net/download.php) for Windows, exactly **1.73.35** | assembles `asmui.obj`; the build rejects other versions |
| PureBasic **6.50 x64** | brings the linker for the DLLs, compiles `asmui_svg.dll`, tests and examples |
| gcc, for example from MSYS2, in the `PATH` | optional: compiles the C examples in the tests |
| Windows SDK 10.0.26100.0 | optional: only for `tools\Constants.ps1` |

## Building

FASM is expected in `C:\fasm` and PureBasic in `C:\Program Files\PureBasic`. If yours are elsewhere, set these variables first. In PowerShell, in this folder:

```powershell
$env:ASMUI_FASM = 'C:\path\to\fasm'            # contains FASM.EXE and INCLUDE
$env:ASMUI_PUREBASIC = 'C:\path\to\PureBasic'  # contains Compilers

powershell -ExecutionPolicy Bypass -File tools\Build.ps1
```

After a few seconds it says `Build PASS`. The library is then in `build\AsmUI` together with the reference (`Reference.md`, in German `Referenz.md`), the DLLs in `build\AsmUI\dll`. The examples in `examples\Deutsch` find it there and can be started from the PureBasic IDE. The same programs in English are in `examples\English`.

| Script | Purpose |
|---|---|
| `tools\Build.ps1` | builds the library, the DLLs, the German reference and the English examples |
| `tools\Test.ps1` | builds and runs all tests with both PureBasic compilers, about three minutes. Leave mouse and keyboard alone meanwhile, some tests open windows |
| `tools\Package.ps1` | builds the package to pass on, with the English reference, in `build\release` |
| `tools\Constants.ps1` | regenerates `src\abi\sdk.inc` and `tests\Uia.pbi` from the Windows SDK |

A rebuilt file is not identical byte for byte to the published one, because it contains the time it was built.

## Where things are

| Path | Content |
|---|---|
| `src\asmui.asm` | main file, includes all other parts |
| `src\abi` | macros for functions, Windows constants, the ABI guard for tests |
| `src\core`, `src\gfx`, `src\text` | memory and handles, drawing, text |
| `src\widget`, `src\window` | controls and layout, windows, menus and input |
| `src\access` | UI Automation for screen readers |
| `src\dll` | what only the DLLs need, templates for C and C# |
| `src\AsmUI*.pbi` | the PureBasic modules |
| `src\Referenz.md`, `src\package` | texts of the manuals |
| `src\AI.md`, `src\KI.md` | short guide for AI assistants that use AsmUI, in English and German |
| `src\Api.txt` | the fixed interface |
| `tests`, `examples` | tests and example programs |

## If you change something

- **Functions** are created only with the macros `func` (internal) and `api` (public). The PureBasic, C and C# declarations are generated from the `api` line.
- **Calls** follow the Win64 calling convention and use only `invoke` and `fastcall`.
- **Never write `[label+register]`.** Use `lea rdx,[label]` and then `[rdx+rcx*8]`; the build rejects the short form because it would crash.
- **The interface is fixed.** Existing lines in `src\Api.txt` do not change, new ones are added at the bottom.
- **A new public function** needs a line in `src\Api.txt`, a section in `src\Referenz.md`, an example in `tests\ReferenceTests.pb`, a call in `tests\dll\Binding.cs` and at least one test. Its texts in English belong in `src\package\Reference.en.txt`, otherwise the build fails.
- **Examples** are written in German in `examples\Deutsch`. The build creates the English ones in `examples\English` from them and `src\package\Examples.en.txt`, and names every text that is missing there.
- **File encoding:** `.asm` and `.inc` as UTF-8 without BOM, `.pb`, `.pbi`, `.ps1`, `.c`, `.h` and `.cs` with BOM. The build checks this.

Comments and messages of the scripts are in German.

## License

MIT, see [LICENSE.txt](LICENSE.txt). The XML parser expat in the SVG part has its own license, see [THIRD-PARTY.txt](THIRD-PARTY.txt). FASM and PureBasic are not included.
