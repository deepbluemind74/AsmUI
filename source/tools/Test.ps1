# Test.ps1 - baut AsmUI und führt alle Tests in beiden PureBasic-Backends aus
#
# Ergebnisse: PASS, FAIL, BLOCKED (konnte nicht laufen) oder NOT TESTED (hier fehlt die Hardware,
# das lässt den Lauf nicht scheitern). Die Protokolle liegen in
# build\test-runs\<Zeitpunkt>, kein Lauf überschreibt einen früheren.

. (Join-Path $PSScriptRoot 'Common.ps1')
. (Join-Path $PSScriptRoot 'English.ps1')

$tests    = "$ProjectRoot\tests"
$work     = "$ProjectRoot\build\test"
$logs     = "$ProjectRoot\build\test-runs\$(Get-Date -Format 'yyyy-MM-dd_HH-mm-ss-fff')"
$oldFasm  = "$PureBasicDir\fasm.exe"
$backends = [ordered]@{ pbcompiler = 'ASM-Backend'; pbcompilerc = 'C-Backend' }
$results  = New-Object System.Collections.Generic.List[string]
New-Item -ItemType Directory -Force $work, $logs | Out-Null

function Add-Result([string]$Status, [string]$Name, [string]$Detail = '') {
    $line = ('{0,-8}{1,-46}{2}' -f $Status, $Name, $Detail).TrimEnd()
    $results.Add($line)
    Write-Host $line
}

# Erwartet, dass der Block mit einer passenden Meldung scheitert
function Test-Rejected([string]$Name, [string]$Expected, [scriptblock]$Action) {
    try {
        & $Action
        Add-Result FAIL "Ablehnung: $Name" 'wurde angenommen'
    }
    catch {
        $message = $_.Exception.Message
        [System.IO.File]::AppendAllText("$logs\Ablehnungen.txt", "=== $Name`r`n$message`r`n`r`n")
        if ($message -match $Expected) { Add-Result PASS "Ablehnung: $Name" }
        else { Add-Result FAIL "Ablehnung: $Name" "anderer Grund, siehe Ablehnungen.txt" }
    }
}

# --- Build ---

& (Join-Path $PSScriptRoot 'Build.ps1')
if ($LASTEXITCODE -ne 0) { exit 1 }
try {
    $fixture = "$tests\fixtures\AbiFixture"
    Build-Library -Source "$fixture.asm" -Template "$fixture.pbi" -Files "$fixture.asm" `
                  -OutputDir $work -Name 'AbiFixture' -Define 'GUARD=1'
    $fixture = "$tests\fixtures\CoreFixture"
    $core = @(Get-ChildItem "$ProjectRoot\src\core" -File -Filter *.inc | ForEach-Object FullName)
    Build-Library -Source "$fixture.asm" -Template "$fixture.pbi" -Files (@("$fixture.asm") + $core) `
                  -OutputDir $work -Name 'CoreFixture' -Define 'GUARD=1'
    foreach ($guard in 0, 1) {
        $fixture = "$tests\fixtures\GfxFixture"
        Build-Library -Source "$fixture.asm" -Template "$fixture.pbi" -Files "$fixture.asm" `
                      -OutputDir "$work\gfx$guard" -Name 'GfxFixture' -Define "GUARD=$guard"
        $fixture = "$tests\fixtures\TextFixture"
        Build-Library -Source "$fixture.asm" -Template "$fixture.pbi" -Files (@("$fixture.asm") + $core) `
                      -OutputDir "$work\text$guard" -Name 'TextFixture' -Define "GUARD=$guard"
        $fixture = "$tests\fixtures\PathFixture"
        Build-Library -Source "$fixture.asm" -Template "$fixture.pbi" `
                      -Files (@("$fixture.asm", "$ProjectRoot\src\gfx\picture.inc") + $core) `
                      -OutputDir "$work\path$guard" -Name 'PathFixture' -Define "GUARD=$guard"
        $fixture = "$tests\fixtures\WindowFixture"
        $all = @(Get-Sources)
        Build-Library -Source "$fixture.asm" -Template "$ProjectRoot\src\AsmUI.pbi" -Files (@("$fixture.asm") + $all) `
                      -OutputDir "$work\window$guard" -Name 'AsmUI' -Object 'asmui.obj' -Define "GUARD=$guard" `
                      -Extras "$ProjectRoot\src\AsmUI_Svg.pbi", "$ProjectRoot\src\AsmUI_Chart.pbi"
    }
    Invoke-Fasm "$tests\fixtures\Rejected.asm" "$work\Rejected.obj"

    # Für DllTests.pb: ein Modul AUI, dessen Funktionen aus der ausgelieferten DLL kommen
    $dll = "$ProjectRoot\build\AsmUI\dll"
    Copy-Item -LiteralPath "$dll\asmui.dll" $work -Force
    $dllFunctions = @(Get-DllFunctions -Files $all -Template "$ProjectRoot\src\AsmUI.pbi" -Extra "$ProjectRoot\src\dll\dll.asm")
    Write-DllModule "$work\Dll.pbi" "$dll\asmui.lib" $dllFunctions

    # Für DllSvgTests.pb: asmui_svg.dll mit dem ABI-Wächter davor und dieselbe DLL aus einer anderen Version
    Copy-Item -LiteralPath "$dll\asmui_svg.dll", "$dll\asmui_svg.lib" $work -Force
    Invoke-Fasm "$tests\fixtures\SvgDllFixture.asm" "$work\SvgDllFixture.obj" 'GUARD=1'
    $svgFunctions = @(Get-ModuleFunctions "$ProjectRoot\src\AsmUI_Svg.pbi")
    Build-SvgDll -Library "$dll\asmui.lib" -Output "$work\asmui_svg_alt.dll" -Files $all -Functions $dllFunctions -Exports $svgFunctions `
                 -WorkDir "$work\svg_alt" -Version 10499
}
catch {
    Add-Result FAIL 'Prüfkörper' $_.Exception.Message
    exit 1
}

# --- Testprogramme übersetzen und ausführen ---

# Das ausgelieferte Objekt läuft mit eingeschaltetem Optimierer: Der C-Compiler verlässt sich dann
# am stärksten darauf, dass die ABI eingehalten wird.
$variants = @(
    @{ Test = 'AbiTests'; Suffix = '';        Title = '';                            Options = '' }
    @{ Test = 'CoreTests'; Suffix = '';       Title = '';                            Options = '' }
    @{ Test = 'GfxTests'; Suffix = '';        Title = '';                            Options = '' }
    @{ Test = 'PathTests'; Suffix = '';       Title = '';                            Options = '' }
    @{ Test = 'TextTests'; Suffix = '';       Title = '';                            Options = '' }
    @{ Test = 'WindowTests'; Suffix = '';     Title = '';                            Options = '' }
    @{ Test = 'WindowTests'; Suffix = '_dpi'; Title = 'DPI je Bildschirm';           Options = '/DPIWINDOWAWARE' }
    @{ Test = 'ControlTests'; Suffix = '';    Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'FieldTests'; Suffix = '';      Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'OptionTests'; Suffix = '';     Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'FadeTests'; Suffix = '';       Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'FieldModeTests'; Suffix = '';  Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'EditorTests'; Suffix = '';     Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'EditorModeTests'; Suffix = ''; Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'LayoutTests'; Suffix = '';     Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'ScrollTests'; Suffix = '';     Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'ZoomTests'; Suffix = '';       Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'FontTests'; Suffix = '';       Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'EmbedTests'; Suffix = '';      Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'FrameTests'; Suffix = '';      Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'MixTests'; Suffix = '';        Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'PhotoTests'; Suffix = '';      Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'FocusTests'; Suffix = '';      Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'FocusEventTests'; Suffix = ''; Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'LeaveTests'; Suffix = '';      Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'SubmitTests'; Suffix = '';     Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'TabTests'; Suffix = '';        Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'TabMoveTests'; Suffix = '';    Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'TabMenuTests'; Suffix = '';    Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'TabSideTests'; Suffix = '';    Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'DragTests'; Suffix = '';       Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'TableTests'; Suffix = '';      Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'NumberTests'; Suffix = '';     Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'DecimalTests'; Suffix = '';    Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'ListTests'; Suffix = '';       Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'SelectTests'; Suffix = '';     Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'ListMenuTests'; Suffix = '';   Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'PopupTests'; Suffix = '';      Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'MenuTests'; Suffix = '';       Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'MenuScrollTests'; Suffix = ''; Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'MenuTipTests'; Suffix = '';    Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'LetterTests'; Suffix = '';     Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'CustomTests'; Suffix = '';     Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'ViewTests'; Suffix = '';       Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'PathStyleTests'; Suffix = '';  Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'CustomMouseTests'; Suffix = ''; Title = '';                           Options = '/DPIWINDOWAWARE' }
    @{ Test = 'RowTests'; Suffix = '';        Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'ChartTests'; Suffix = '';     Title = '';                             Options = '/DPIWINDOWAWARE' }
    @{ Test = 'ChartZoomTests'; Suffix = ''; Title = '';                             Options = '/DPIWINDOWAWARE' }
    @{ Test = 'ChartPieTests'; Suffix = ''; Title = '';                              Options = '/DPIWINDOWAWARE' }
    @{ Test = 'AccessTests'; Suffix = '';     Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'AccessTextTests'; Suffix = ''; Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'AccessEditorTests'; Suffix = ''; Title = '';                          Options = '/DPIWINDOWAWARE' }
    @{ Test = 'AccessFormTests'; Suffix = ''; Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'AccessMenuTests'; Suffix = ''; Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'AccessLiveTests'; Suffix = ''; Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'AccessTableTests'; Suffix = '';Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'AccessCustomTests'; Suffix = ''; Title = '';                          Options = '/DPIWINDOWAWARE' }
    @{ Test = 'AccessRowTests'; Suffix = '';  Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'AccessChartTests'; Suffix = ''; Title = '';                          Options = '/DPIWINDOWAWARE' }
    @{ Test = 'AccessBackTests'; Suffix = ''; Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'AccessHostTests'; Suffix = ''; Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'AccessHostTests'; Suffix = '_mta'; Title = 'MTA';                     Options = '/DPIWINDOWAWARE /CONSTANT MTA=1' }
    @{ Test = 'ThemeTests'; Suffix = '';      Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'PaletteTests'; Suffix = '';    Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'SvgTests'; Suffix = '';        Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'SvgTextTests'; Suffix = '';    Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'GuiTests'; Suffix = '';        Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'HostTests'; Suffix = '';       Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'ReferenceTests'; Suffix = '';  Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'ExampleTests'; Suffix = '';    Title = 'EigeneControls';              Options = '/DPIWINDOWAWARE' }
    @{ Test = 'ExampleTests'; Suffix = '_list'; Title = 'EigeneListe';               Options = '/DPIWINDOWAWARE /CONSTANT LISTE=1' }
    @{ Test = 'ReviewTests'; Suffix = '';     Title = '';                            Options = '/DPIWINDOWAWARE' }
    @{ Test = 'DllTests'; Suffix = '';        Title = '';                            Options = '/DPIWINDOWAWARE /THREAD' }
    @{ Test = 'DllSvgTests'; Suffix = '';     Title = '';                            Options = '/DPIWINDOWAWARE /THREAD' }
    @{ Test = 'ApiTests'; Suffix = '_guard';  Title = 'mit Wächter';                 Options = '/CONSTANT GUARD=1' }
    @{ Test = 'ApiTests'; Suffix = '';        Title = 'Auslieferung, optimiert';     Options = '/CONSTANT GUARD=0 /OPTIMIZER' }
)
$programs = foreach ($compiler in $backends.Keys) {
    foreach ($variant in $variants) {
        $file = "$($variant.Test)_$compiler$($variant.Suffix)"
        [pscustomobject]@{
            Name     = "$($variant.Test) $($backends[$compiler]) $($variant.Title)".Trim()
            File     = $file
            Exe      = "$work\$file.exe"
            Compiler = "$PureBasicDir\$compiler.exe"
            Source   = "$tests\$($variant.Test).pb"
            Options  = $variant.Options
            Tool     = $null
        }
    }
}

# Die Beispiele warten auf Eingaben und werden deshalb nur übersetzt, zwei davon bedient ExampleTests.pb
$programs += foreach ($compiler in $backends.Keys) {
    foreach ($example in Get-ChildItem "$ProjectRoot\examples\Deutsch", "$ProjectRoot\examples\English" -File -Filter *.pb) {
        [pscustomobject]@{
            Name     = "Beispiel $($example.BaseName) $($backends[$compiler]), übersetzt"
            File     = $null
            Exe      = "$work\Beispiel_$($example.BaseName)_$compiler.exe"
            Compiler = "$PureBasicDir\$compiler.exe"
            Source   = $example.FullName
            Options  = '/DPIAWARE'
            Tool     = $null
        }
    }
}

# Die DLL aus anderen Sprachen. Der Compiler für C# gehört zu Windows, gcc nicht. Binding.cs läuft auch mit
# Optimierer, denn dann räumt .NET Rückrufe weg, sobald sie niemand mehr braucht
$csc = "$env:windir\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
$gcc = @(Get-Command gcc.exe -ErrorAction SilentlyContinue) + '' | Select-Object -First 1
if ($gcc) { $gcc = $gcc.Source }
$header = "$ProjectRoot\build\AsmUI\dll"
$views = "`"$ProjectRoot\examples\Deutsch\dll\AsmView.cs`""
$english = "$ProjectRoot\examples\English\dll"
$automation = ("UIAutomationClient", "UIAutomationTypes", "WindowsBase" | ForEach-Object { "`"/reference:$env:windir\Microsoft.NET\Framework64\v4.0.30319\WPF\$_.dll`"" }) -join ' '
$foreign = @(
    @{ Name = 'Binding C#';           File = 'Binding_debug';   Source = "$tests\dll\Binding.cs"; Options = '/target:exe /debug'; More = $automation }
    @{ Name = 'Binding C# optimiert'; File = 'Binding_release'; Source = "$tests\dll\Binding.cs"; Options = '/target:exe /optimize'; More = $automation }
    @{ Name = 'Beispiel HalloWelt C#, übersetzt'; File = $null; Source = "$ProjectRoot\examples\Deutsch\dll\HalloWelt.cs"; Options = '/target:winexe'; More = $views }
    @{ Name = 'Beispiel SvgFormular C#, übersetzt'; File = $null; Source = "$ProjectRoot\examples\Deutsch\dll\SvgFormular.cs"; Options = '/target:winexe'; More = $views }
    @{ Name = 'Beispiel HelloWorld C#, übersetzt'; File = $null; Source = "$english\HelloWorld.cs"; Options = '/target:winexe'; More = "`"$english\AsmView.cs`"" }
    @{ Name = 'Beispiel SvgForm C#, übersetzt'; File = $null; Source = "$english\SvgForm.cs"; Options = '/target:winexe'; More = "`"$english\AsmView.cs`"" }
)
$programs += foreach ($item in $foreign) {
    $exe = "$work\$(if ($item.File) { $item.File } else { "Beispiel_$([System.IO.Path]::GetFileNameWithoutExtension($item.Source))_CSharp" }).exe"
    [pscustomobject]@{ Name = $item.Name; File = $item.File; Exe = $exe; Compiler = $csc; Source = $item.Source; Options = $item.Options; Tool = $null
        Arguments = "/nologo /utf8output /platform:x64 /warn:4 /warnaserror $($item.Options) `"/out:$exe`" `"$($item.Source)`" $($item.More) `"$header\AsmUI.cs`" `"$header\AsmUI_Svg.cs`"" }
}
foreach ($language in 'c', 'c++') { foreach ($source in "$ProjectRoot\examples\Deutsch\dll\HalloWelt.c", "$ProjectRoot\examples\Deutsch\dll\SvgFormular.c", "$english\HelloWorld.c", "$english\SvgForm.c") {
    $example = [System.IO.Path]::GetFileNameWithoutExtension($source)
    if (-not $gcc) { Add-Result 'NOT TESTED ' "Beispiel $example $language, gcc fehlt"; continue }
    $exe = "$work\Beispiel_${example}_$($language.Replace('+', 'p')).exe"
    $programs += [pscustomobject]@{ Name = "Beispiel $example $language, übersetzt"; File = $null; Exe = $exe; Compiler = $gcc; Source = $source; Options = ''; Tool = $null
        Arguments = "-x $language `"$source`" -x none -municode -mwindows -Wall -Wextra -Werror `"-I$header`" `"$header\asmui_svg.lib`" `"$header\asmui.lib`" -o `"$exe`"" }
} }

foreach ($program in $programs) {
    Remove-Item -LiteralPath $program.Exe -ErrorAction SilentlyContinue
    if (Test-Path -LiteralPath $program.Compiler) {
        $console = if ($program.File) { '/CONSOLE' }
        $arguments = if ($program.PSObject.Properties['Arguments']) { $program.Arguments }
                     else { "`"$($program.Source)`" /QUIET $console $($program.Options) /OUTPUT `"$($program.Exe)`"" }
        # Alle Compiler auf einmal legen den Rechner lahm
        while (@($programs | Where-Object { $_.Tool -and -not $_.Tool.Process.HasExited }).Count -ge 32) { Start-Sleep -Milliseconds 20 }
        $program.Tool = Start-Tool $program.Compiler $arguments
    }
}
foreach ($program in $programs) {
    if (-not $program.Tool) { Add-Result BLOCKED $program.Name 'Compiler fehlt'; continue }
    $run = Wait-Tool $program.Tool 120
    $program.Tool = $null
    if ($run.TimedOut -or $run.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $program.Exe)) {
        Add-Result FAIL $program.Name "nicht übersetzt: $($run.Output)"
    }
    elseif ($program.Name -like '*HalloWelt *Backend*' -and (Get-Item -LiteralPath $program.Exe).Length -gt 580KB) {
        Add-Result FAIL $program.Name 'größer als 580 KB, zieht AsmUI.pbi eine weitere PureBasic-Bibliothek hinein?'
    }
    elseif (-not $program.File) { Add-Result PASS $program.Name }
}
# Höchstens vier zugleich: Windows lässt immer nur einen an seine Fenster. Mit acht überschritten einzelne Tests auf
# einem ausgelasteten Rechner ihre Zeit, siehe Version 1.7.1 und 1.7.2 in PLAN.md. Die langen zuerst, sonst wartet am Ende alles auf sie
$long = 'EditorModeTests', 'EditorTests', 'CustomTests', 'ListTests', 'TableTests', 'AccessTests', 'MenuTests', 'AccessMenuTests', 'AccessHostTests', 'PopupTests', 'FieldModeTests', 'FieldTests', 'ControlTests', 'WindowTests'
$ready = @($programs | Where-Object { $_.File -and (Test-Path -LiteralPath $_.Exe) } | Sort-Object {
    $place = $long.IndexOf(($_.File -replace '_.*'))
    if ($place -lt 0) { $long.Count } else { $place }
})
foreach ($program in $ready) {
    while ($true) {
        $running = @($ready | Where-Object { $_.Tool -and -not $_.Tool.Process.HasExited })
        if ($running.Count -lt 4) { break }
        $running | Where-Object { ((Get-Date) - $_.Tool.Process.StartTime).TotalSeconds -gt 70 } |
            ForEach-Object { $_.Tool.Process.Kill() }
        Start-Sleep -Milliseconds 20
    }
    $program.Tool = Start-Tool $program.Exe '' $work
}
foreach ($program in $programs) {
    if (-not $program.Tool) { continue }
    $run = Wait-Tool $program.Tool 70
    [System.IO.File]::WriteAllText("$logs\$($program.File).txt", $run.Output)
    if ($run.TimedOut) { Add-Result FAIL $program.Name 'nach 70 Sekunden abgebrochen' }
    elseif ($run.ExitCode -eq 0 -and $run.Output -match '(?m)^RESULT ok=(\d+) fail=0\s*\z') {
        $count = $Matches[1]
        Add-Result PASS $program.Name "$count $(if ($count -eq '1') { 'Prüfung' } else { 'Prüfungen' })"
        foreach ($match in [regex]::Matches($run.Output, '(?m)^NOT TESTED  ([^\r\n]*)')) {
            Add-Result 'NOT TESTED ' $match.Groups[1].Value
        }
    }
    else {
        Add-Result FAIL $program.Name "Rückgabewert $($run.ExitCode)"
        $run.Output -split '\r?\n' | Where-Object { $_ -match '^(FAIL|CRASH)' } | Select-Object -First 20 |
            ForEach-Object { Write-Host "          $_" }
    }
}

# --- Der Build muss diese Fehler ablehnen ---

$cases = [ordered]@{
    CALL_OUTSIDE        = 'call nur innerhalb einer Funktion'
    CALL_WITHOUT_SHADOW = 'Shadow Space fehlt'
    PUSH_IN_BODY        = 'push im Rumpf'
    FRAME_TOO_BIG       = 'framebytes@proc <= 4000'
    WRONG_REGISTER      = 'assert rax in'
    WIDE_READ           = 'operand sizes do not match'
    ARGUMENT_ORDER      = 'Register ist schon mit einem Argument belegt'
    ARGUMENT_MEMORY     = 'Register ist schon mit einem Argument belegt'
    ARGUMENT_STACK      = 'Register ist schon mit einem Argument belegt'
    ARGUMENT_FLOAT      = 'Register ist schon mit einem Argument belegt'
    ARGUMENT_TARGET     = 'Register ist schon mit einem Argument belegt'
    ADDR32              = 'Rejected\.asm:\d+: mov\s+rax,\[table\+rcx\*8\]'
}
foreach ($case in $cases.Keys) {
    Test-Rejected $case $cases[$case] {
        Invoke-Fasm "$tests\fixtures\Rejected.asm" "$work\Rejected.obj" "CASE=$case"
    }
}
if (Test-Path -LiteralPath $oldFasm) {
    Test-Rejected 'falsche FASM-Version' 'Falsche FASM-Version: ' {
        Invoke-Fasm "$tests\fixtures\Rejected.asm" "$work\Rejected.obj" -Fasm $oldFasm
    }
}
else { Add-Result BLOCKED 'Ablehnung: falsche FASM-Version' "$oldFasm fehlt" }

Test-Rejected 'unbekanntes Symbol in der DLL' 'lässt sich nicht linken' {
    Build-Dll "$ProjectRoot\build\AsmUI\asmui.obj", "$ProjectRoot\build\dll\dll.obj" "$work\kaputt.dll" @([pscustomobject]@{ Name = 'Weg'; Symbol = 'AUI_Weg' })
}

[System.IO.File]::WriteAllText("$work\Select.pb", "Select name$ ; Select LCase(name$)`nEndSelect`nIf a : Select LCase(name$) : EndSelect : EndIf`n")
Test-Rejected 'Select mit berechnetem Text' 'Select\.pb:3: Select mit einem berechneten Text' { Test-Select "$work\Select.pb" }

[System.IO.File]::WriteAllText("$work\PureUnit.pb", "Procedure Failure(code) ; Fail(code)`nEndProcedure`nProcedure Fail(code)`nEndProcedure`n")
Test-Rejected 'Name eines Makros von PureUnit' 'PureUnit\.pb:3: Fail ist ein Makro von PureUnit' { Test-PureUnit "$work\PureUnit.pb" }

# Was mit 1.0 festgeschrieben ist, darf sich nicht ändern, und jede Funktion braucht ein Beispiel
$includes = 'AsmUI', 'AsmUI_Svg', 'AsmUI_Chart' | ForEach-Object { "$ProjectRoot\build\AsmUI\$_.pbi" }
$frozen = [System.IO.File]::ReadAllText("$ProjectRoot\src\Api.txt")
$dllApi = @(Get-DllApi $dllFunctions) + @(Get-DllApi $svgFunctions 'asmui_svg.dll::AUISvg_')
$changes = [ordered]@{
    'anderer Parameter'  = @('AUI::ButtonCreate.i(i, l, l, l, l, s)', 'AUI::ButtonCreate.i(i, l, l, l, s)', 'geändert oder entfernt')
    'andere Konstante'   = @('#Role_Image = 5', '#Role_Image = 6', 'geändert oder entfernt')
    'entfernte Funktion' = @('AUI::Version.l()', "AUI::Version.l()`nAUI::Gone.l()", 'geändert oder entfernt')
    'neue Funktion'      = @("AUI::Version.l()", '', 'Neu, noch nicht in')
    'Funktion der DLL'   = @('asmui.dll::AUI_ButtonCreate.i(i, l, l, l, l, s)', 'asmui.dll::AUI_ButtonCreate.i(i, s)', 'geändert oder entfernt')
    'Funktion der SVG-DLL' = @('asmui_svg.dll::AUISvg_GuiLoad.i(i, s)', 'asmui_svg.dll::AUISvg_GuiLoad.i(s)', 'geändert oder entfernt')
}
foreach ($change in $changes.Keys) {
    if (-not $frozen.Contains($changes[$change][0])) { Add-Result FAIL "Ablehnung: $change" 'steht nicht in Api.txt'; continue }
    [System.IO.File]::WriteAllText("$work\Api.txt", $frozen.Replace($changes[$change][0], $changes[$change][1]))
    Test-Rejected $change $changes[$change][2] { Test-PublicApi "$work\Api.txt" $includes $dllApi }
}
$examples = [System.IO.File]::ReadAllText("$tests\ReferenceTests.pb")
[System.IO.File]::WriteAllText("$work\Beispiele.pb", $examples.Replace('Procedure AUI_ListClear(', 'Procedure Ohne('))
Test-Rejected 'Funktion ohne Beispiel' 'Beispiel für AUI::ListClear fehlt' {
    Build-Reference -Template "$ProjectRoot\src\Referenz.md" -Files $all -Examples "$work\Beispiele.pb" `
                    -Include $includes[0] -Extras $includes[1, 2] -Output "$work\Referenz.md"
}

# --- Jeder Text der Beispiele und der Referenz braucht seine englische Fassung ---

$texts = "$ProjectRoot\src\package\Examples.en.txt"
$translations = [ordered]@{
    'Beispiel ohne Übersetzung'      = @("de Hallo Welt`nen Hello World`n", '', 'Es fehlen Texte:\s+de Hallo Welt\s*$')
    'Beispiel mit altem Text'        = @("same Hammer`n", "same Hammer`nsame Gibt es nicht`n", 'Das gibt es nicht mehr:\s+de Gibt es nicht\s*$')
}
foreach ($case in $translations.Keys) {
    $old, $new, $expected = $translations[$case]
    [System.IO.File]::WriteAllText("$work\Examples.en.txt", [System.IO.File]::ReadAllText($texts).Replace("`r`n", "`n").Replace($old, $new))
    Test-Rejected $case $expected { Build-EnglishExamples "$ProjectRoot\examples\Deutsch" "$work\Examples.en.txt" "$work\en" }
}
$reference = "$ProjectRoot\build\AsmUI\Referenz.md"
try {
    Convert-Reference $reference "$ProjectRoot\src\package\Reference.en.txt" "$work\Reference.md"
    Add-Result PASS 'Referenz auf Englisch'
}
catch { Add-Result FAIL 'Referenz auf Englisch' $_.Exception.Message }
[System.IO.File]::WriteAllText("$work\Referenz.md", [System.IO.File]::ReadAllText($reference) + "`n### Einwort`n")
Test-Rejected 'Überschrift aus einem Wort' 'Es fehlen 1 Texte:\s+de ### Einwort' {
    Convert-Reference "$work\Referenz.md" "$ProjectRoot\src\package\Reference.en.txt" "$work\Reference.md"
}

# Die Projektdokumente gibt es von Hand in beiden Sprachen. Vergleichen lässt sich nur der Aufbau: Überschriften, Tabellen,
# Listen und Code. In der ZIP mit dem Quelltext fehlen sie
function Get-Outline([string]$Path) {
    $code = $false
    foreach ($line in [System.IO.File]::ReadAllLines($Path)) {
        if ($line.StartsWith('```')) { $code = -not $code; $line }
        elseif ($code) { 'Code' }
        elseif ($line -match '^(#+) ') { $Matches[1] }
        elseif ($line -match '^\|') { "Zeile mit $([regex]::Matches($line, '(?<!\\)\|').Count - 1) Spalten" }
        elseif ($line -match '^\s*(-|\d+\.) ') { 'Listenpunkt' }
    }
}
function Test-Outline([string]$German, [string]$English) {
    $de = @(Get-Outline $German); $en = @(Get-Outline $English)
    for ($i = 0; $i -lt [Math]::Max($de.Count, $en.Count); $i++) {
        if ($de[$i] -cne $en[$i]) { throw "Der Aufbau ist verschieden, Element $($i + 1) von $($de.Count): '$($de[$i])' und '$($en[$i])', im Abschnitt $(@($de[0..$i] -match '^#').Count)" }
    }
}
try { Test-Outline "$ProjectRoot\src\KI.md" "$ProjectRoot\src\AI.md"; Add-Result PASS 'KI.md auf Englisch, gleicher Aufbau' }
catch { Add-Result FAIL 'KI.md auf Englisch, gleicher Aufbau' $_.Exception.Message }
if (Test-Path "$ProjectRoot\PLAN.md") {
    foreach ($name in 'README', 'STAND', 'PLAN', 'ROADMAP', 'AGENTS') {
        try { Test-Outline "$ProjectRoot\$name.md" "$ProjectRoot\$name.en.md"; Add-Result PASS "$name auf Englisch, gleicher Aufbau" }
        catch { Add-Result FAIL "$name auf Englisch, gleicher Aufbau" $_.Exception.Message }
    }
    [System.IO.File]::WriteAllText("$work\README.en.md", [System.IO.File]::ReadAllText("$ProjectRoot\README.en.md") + "`n- More`n")
    Test-Rejected 'Dokument mit anderem Aufbau' 'Der Aufbau ist verschieden' { Test-Outline "$ProjectRoot\README.md" "$work\README.en.md" }
}

# --- Auch die übrigen Codeblöcke der Referenz und die der KI-Anleitung müssen sich übersetzen lassen ---

$blocks = foreach ($name in 'Referenz', 'KI', 'AI') {
$text = [System.IO.File]::ReadAllText("$ProjectRoot\src\$name.md").Replace("`r`n", "`n")
foreach ($match in [regex]::Matches($text, '(?s)```purebasic\n(.*?)\n```')) {
    $code = $match.Groups[1].Value -replace 'XIncludeFile "AsmUI\\AsmUI\w*\.pbi"', ''
    if ($code -match '^Case ') { $code = "Procedure.l P(Control.i, *Info, Event.l, Value.l, X.f, Y.f)`nSelect Event`n$code`nEndSelect`nEndProcedure" }
    $line = $text.Substring(0, $match.Index).Split("`n").Count
    $file = "$work\${name}_$line.pb"
    [System.IO.File]::WriteAllText($file, "XIncludeFile `"$($includes[1])`"`nXIncludeFile `"$($includes[2])`"`n#Liste = 1`n$code`n", (New-Object System.Text.UTF8Encoding $true))
    [pscustomobject]@{ Line = "$line in $name.md"; Tool = Start-Tool "$PureBasicDir\pbcompiler.exe" "`"$file`" /CHECK /QUIET" }
}
}
$bad = foreach ($block in $blocks) {
    $run = Wait-Tool $block.Tool
    if ($run.ExitCode -ne 0) { "Zeile $($block.Line): $($run.Output)" }
}
if ($bad) { Add-Result FAIL 'Codeblöcke der Referenz' ($bad -join '; ') }
else { Add-Result PASS 'Codeblöcke der Referenz' "$(@($blocks).Count) übersetzt" }

# --- src\abi\sdk.inc muss zu den Headern passen ---

$run = Wait-Tool (Start-Tool 'powershell.exe' "-NoProfile -ExecutionPolicy Bypass -File `"$PSScriptRoot\Constants.ps1`" -Check")
switch ($run.ExitCode) {
    0       { Add-Result PASS 'Konstanten gleich Windows SDK' }
    2       { Add-Result BLOCKED 'Konstanten gleich Windows SDK' $run.Output }
    default { Add-Result FAIL 'Konstanten gleich Windows SDK' $run.Output }
}

# --- Ergebnis ---

$open   = @($results | Where-Object { $_ -match '^NOT TESTED' }).Count
$failed = @($results | Where-Object { $_ -notmatch '^(PASS|NOT TESTED)' }).Count
$count  = $results.Count - $open
$total = if ($failed) { "FAIL: $failed von $count Punkten nicht bestanden" }
         else { "PASS: alle $count Punkte bestanden" }
if ($open) { $total += ", $open nicht getestet" }
$system = "Windows $([Environment]::OSVersion.Version), FASM $FasmVersion, " +
          (Wait-Tool (Start-Tool "$PureBasicDir\pbcompiler.exe" '/VERSION')).Output
[System.IO.File]::WriteAllLines("$logs\Ergebnis.txt", [string[]]($system, '') + $results + ('', $total))
Write-Host "`n$total`nProtokoll: $logs"
exit [int]($failed -gt 0)
