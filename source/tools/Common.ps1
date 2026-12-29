# Common.ps1 - gemeinsame Funktionen für Build.ps1 und Test.ps1

Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'

# In einer Pipe käme die Ausgabe sonst in der OEM-Codepage an, Umlaute wären dann unlesbar
if ([Console]::IsOutputRedirected) { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 }

$ProjectRoot  = Split-Path -Parent $PSScriptRoot

# Wo FASM und PureBasic liegen, sagen die Umgebungsvariablen ASMUI_FASM und ASMUI_PUREBASIC, sonst tools\Local.ps1
$FasmDir = 'C:\fasm'
$PureBasicHome = 'C:\Program Files\PureBasic'
if (Test-Path -LiteralPath "$PSScriptRoot\Local.ps1") { . "$PSScriptRoot\Local.ps1" }
if ($env:ASMUI_FASM) { $FasmDir = $env:ASMUI_FASM }
if ($env:ASMUI_PUREBASIC) { $PureBasicHome = $env:ASMUI_PUREBASIC }

$FasmExe      = "$FasmDir\FASM.EXE"
$FasmInclude  = "$FasmDir\INCLUDE"
$FasmVersion  = '1.73.35'
$PureBasicDir = "$PureBasicHome\Compilers"
$LinkerExe    = "$PureBasicDir\lld-link.exe"
$LibraryDir   = "$PureBasicHome\PureLibraries\Windows\Libraries"

# Startet ein Programm ohne Fenster, die Ausgabe wird im Hintergrund gelesen
function Start-Tool {
    param([string]$Exe, [string]$Arguments, [string]$WorkingDirectory = $ProjectRoot,
          [hashtable]$Environment = @{})

    $info = New-Object System.Diagnostics.ProcessStartInfo
    $info.FileName = $Exe
    $info.Arguments = $Arguments
    $info.WorkingDirectory = $WorkingDirectory
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $info.StandardErrorEncoding = [System.Text.Encoding]::UTF8
    foreach ($key in $Environment.Keys) { $info.EnvironmentVariables[$key] = $Environment[$key] }

    $process = [System.Diagnostics.Process]::Start($info)
    [pscustomobject]@{
        Process = $process
        Out     = $process.StandardOutput.ReadToEndAsync()
        Err     = $process.StandardError.ReadToEndAsync()
    }
}

# Wartet auf ein mit Start-Tool gestartetes Programm und beendet es nach Ablauf der Zeit
function Wait-Tool {
    param($Tool, [int]$TimeoutSeconds = 60)

    $finished = $Tool.Process.WaitForExit($TimeoutSeconds * 1000)
    if (-not $finished) {
        $Tool.Process.Kill()
        $Tool.Process.WaitForExit()
    }
    [pscustomobject]@{
        ExitCode = $Tool.Process.ExitCode
        TimedOut = -not $finished
        Output   = ($Tool.Out.Result + $Tool.Err.Result).Trim()
    }
}

# Assembliert eine Datei und prüft das Objekt. Schlägt etwas fehl, bleibt kein Objekt zurück.
# FASMs Symboldatei landet neben dem Ausgabeordner, zum Beispiel build\AsmUI.fas.
# Eine andere FASM-Datei übergibt nur der Selbsttest der Versionsprüfung.
function Invoke-Fasm {
    param([string]$Source, [string]$Object, [string[]]$Define = @(), [string]$Fasm = $FasmExe)

    if (-not (Test-Path -LiteralPath $Fasm)) { throw "$Fasm fehlt. ASMUI_FASM muss den Ordner von FASM $FasmVersion nennen." }
    $symbols = "$(Split-Path -Parent $Object).fas"
    Remove-Item -LiteralPath $Object, $symbols -ErrorAction SilentlyContinue

    $arguments = "`"$Source`" `"$Object`" -s `"$symbols`""
    foreach ($item in $Define) { $arguments += " -d $item" }
    $run = Wait-Tool (Start-Tool $Fasm $arguments -Environment @{ INCLUDE = $FasmInclude })

    try {
        if ($run.Output -notmatch '^flat assembler\s+version\s+(\S+)') {
            throw "$Fasm ist kein FASM."
        }
        if ($Matches[1] -ne $FasmVersion) {
            throw "Falsche FASM-Version: $($Matches[1]) statt $FasmVersion ($Fasm)"
        }
        if ($run.TimedOut -or $run.ExitCode -ne 0) {
            throw "FASM lehnt $(Split-Path -Leaf $Source) ab:`n$($run.Output)"
        }
        Test-Relocations $Object $symbols $Source
    }
    catch {
        Remove-Item -LiteralPath $Object -ErrorAction SilentlyContinue
        throw
    }
}

# Lehnt 32-Bit-Adressen ab. Sie entstehen durch [label+register] und stürzen zur Laufzeit ab,
# weil Windows das Programm oberhalb von 4 GB lädt.
function Test-Relocations {
    param([string]$Object, [string]$Symbols, [string]$Source)

    $data = [System.IO.File]::ReadAllBytes($Object)
    if ([BitConverter]::ToUInt16($data, 0) -ne 0x8664) { throw "$Object ist kein x64-Objekt." }

    $found = @()
    $sections = [BitConverter]::ToUInt16($data, 2)
    for ($section = 1; $section -le $sections; $section++) {
        $header = 20 + ($section - 1) * 40
        $table = [BitConverter]::ToUInt32($data, $header + 24)
        $count = [BitConverter]::ToUInt16($data, $header + 32)
        for ($i = 0; $i -lt $count; $i++) {
            $entry = $table + $i * 10
            if ([BitConverter]::ToUInt16($data, $entry + 8) -eq 2) {      # IMAGE_REL_AMD64_ADDR32
                $offset = [BitConverter]::ToUInt32($data, $entry)
                $found += Find-SourceLine $Symbols $Source $section $offset
            }
        }
    }
    if ($found) {
        throw ("32-Bit-Adresse (ADDR32), [label+register] ist verboten:`n" +
               (($found | Select-Object -Unique) -join "`n"))
    }
}

# Sucht zu einer Stelle im Objekt die Quellzeile. Das Format steht in FASM\TOOLS\FAS.TXT.
function Find-SourceLine {
    param([string]$Symbols, [string]$Source, [int]$Section, [uint32]$Offset)

    $fas = [System.IO.File]::ReadAllBytes($Symbols)
    $text = [BitConverter]::ToUInt32($fas, 32)
    $dump = [BitConverter]::ToUInt32($fas, 40)
    $size = [BitConverter]::ToUInt32($fas, 44)

    # Die letzte Zeile des Abschnitts, die nicht hinter der Stelle beginnt
    $line = $null
    for ($row = $dump; $row + 28 -le $dump + $size; $row += 28) {
        if ([BitConverter]::ToUInt32($fas, $row + 20) -eq $Section -and
            ($fas[$row + 26] -band 1) -eq 0 -and
            [BitConverter]::ToUInt64($fas, $row + 8) -le $Offset) {
            $line = [BitConverter]::ToUInt32($fas, $row + 4)
        }
    }
    if ($null -eq $line) { return "Abschnitt $Section, Offset $Offset" }

    # Zeilen aus Makros bis zum Aufruf zurückverfolgen
    $number = [BitConverter]::ToUInt32($fas, $text + $line + 4)
    while ($number -ge 0x80000000L) {
        $line = [BitConverter]::ToUInt32($fas, $text + $line + 8)
        $number = [BitConverter]::ToUInt32($fas, $text + $line + 4)
    }
    $name = [BitConverter]::ToUInt32($fas, $text + $line)
    $file = $Source
    if ($name -ne 0) {
        $end = [Array]::IndexOf($fas, [byte]0, [int]($text + $name))
        $file = [System.Text.Encoding]::Default.GetString($fas, $text + $name, $end - $text - $name)
        if (-not [System.IO.Path]::IsPathRooted($file)) {
            $file = Join-Path (Split-Path -Parent $Source) $file
        }
    }
    $file = [System.IO.Path]::GetFullPath($file)
    $code = [System.IO.File]::ReadAllLines($file)[$number - 1].Trim()
    "${file}:${number}: $code"
}

# Liest die api-Zeilen und macht daraus PureBasic-Deklarationen
function Get-ApiDeclarations {
    param([string[]]$Files)

    foreach ($file in $Files) {
        $number = 0
        $line = ''
        foreach ($raw in [System.IO.File]::ReadAllLines($file)) {
            $number++
            $code = ($raw -replace ';.*$', '').Trim()
            if ($line -eq '' -and $code -notmatch '^api\s') { continue }
            $line += $code.TrimEnd('\') + ' '
            if ($code.EndsWith('\')) { continue }

            if ($line -notmatch '^api\s+(\w+):([ilfd])(\s+uses\s+[\w\s]+?)?((\s*,\s*\w+:[ilfds])*)\s*$') {
                throw "${file}:${number}: api-Zeile nicht lesbar: $line"
            }
            $name, $result = $Matches[1], $Matches[2]
            $parameters = $Matches[4].Trim(' ,') -replace '\s*,\s*', ', ' -replace ':', '.'
            "$name.$result($parameters) As `"AUI_$name`""
            $line = ''
        }
    }
}

# Alle Quellen von asmui.obj. src\dll gehört nur zu asmui.dll
function Get-Sources {
    Get-ChildItem "$ProjectRoot\src" -Recurse -File -Include *.asm, *.inc |
        Where-Object { $_.Directory.Name -ne 'dll' } | ForEach-Object FullName
}

# Was asmui.dll nach außen gibt: alles Öffentliche aus dem Modul AUI, dazu die Funktionen aus $Extra. Name ist der Name
# nach außen, Symbol das im Objekt.
function Get-DllFunctions {
    param([string[]]$Files, [string]$Template, [string]$Extra)

    if ([System.IO.File]::ReadAllText($Template) -notmatch '@PRIVATE ([\w ]+)@') { throw "${Template}: @PRIVATE@ fehlt" }
    $private = $Matches[1] -split ' '
    # Diese vier macht in PureBasic das Modul zu Texten
    $texts = @{ ControlTextPointer = 'ControlGetText'; ListTextPointer = 'ListGetText'
                TableTextPointer = 'TableGetText'; DropTextPointer = 'DropText' }
    # und um diese beiden kümmert sich dll.asm noch
    $wrapped = @{ ViewCreate = 'dll_ViewCreate'; Shutdown = 'dll_Shutdown' }

    $found = foreach ($line in Get-ApiDeclarations ($Files + $Extra)) {
        $null = $line -match '^(\w+)\.(\w)\((.*)\) As "(\w+)"$'
        $name, $result, $list, $symbol = $Matches[1], $Matches[2], $Matches[3], $Matches[4]
        if ($texts[$name]) { $name = $texts[$name]; $result = 's' }
        elseif ($name -in $private) { continue }
        if ($wrapped[$name]) { $symbol = $wrapped[$name] }
        $parameters = @(foreach ($item in $list -split ', ' | Where-Object { $_ }) {
            [pscustomobject]@{ Name = ($item -split '\.')[0]; Type = ($item -split '\.')[1] }
        })
        [pscustomobject]@{ Name = $name; Result = $result; Parameters = $parameters; Symbol = $symbol }
    }
    $found | Sort-Object Name
}

# Was asmui.dll nur für asmui_svg.dll anbietet: alles, was in AsmUI_Svg.pbi hinter @PRIVATE steht, als AUI_Private_...
# Es gehört nicht zur festgeschriebenen Schnittstelle, deshalb prüft asmui_svg.dll die Version.
function Get-DllPrivate {
    param([string]$Template)

    if ([System.IO.File]::ReadAllText($Template) -notmatch '@PRIVATE ([\w ]+)@') { throw "${Template}: @PRIVATE@ fehlt" }
    foreach ($name in $Matches[1] -split ' ') { [pscustomobject]@{ Name = "Private_$name"; Symbol = "AUI_$name" } }
}

# Die öffentlichen Funktionen einer .pbi mit eigenem Modul, gelesen aus ihren Declare-Zeilen
function Get-ModuleFunctions {
    param([string]$File)

    $part = [regex]::Match([System.IO.File]::ReadAllText($File), '(?ms)^DeclareModule \w+(.*?)^EndDeclareModule')
    $found = foreach ($match in [regex]::Matches($part.Groups[1].Value, '(?m)^\s*Declare\.(\w) (\w+)\(([^\r\n]*)\)\s*$')) {
        $parameters = @(foreach ($item in $match.Groups[3].Value -split ',\s*' | Where-Object { $_ }) {
            if ($item -notmatch '^(\w+)(\$|\.\w)?$') { throw "${File}: Parameter nicht lesbar: $item" }
            $type = switch ("$($Matches[2])") { '' { 'i' } '$' { 's' } default { $_.Substring(1) } }
            [pscustomobject]@{ Name = $Matches[1]; Type = $type }
        })
        [pscustomobject]@{ Name = $match.Groups[2].Value; Result = $match.Groups[1].Value; Parameters = $parameters }
    }
    if (-not $found) { throw "${File}: keine Funktionen" }
    $found | Sort-Object Name
}

# Linkt die DLL mit ihrer Importbibliothek und prüft, ob sie genau diese Funktionen anbietet
function Build-Dll {
    param([string[]]$Objects, [string]$Output, $Functions)

    $import = [System.IO.Path]::ChangeExtension($Output, '.lib')
    Remove-Item -LiteralPath $Output, $import -ErrorAction SilentlyContinue
    if (-not (Test-Path -LiteralPath $LinkerExe)) { throw "$LinkerExe fehlt. ASMUI_PUREBASIC muss den Ordner von PureBasic 6.50 nennen." }
    # Eine höhere Version als 6.0 lehnt Windows 10 in manchen Programmen mit Fehler 193 ab
    $arguments = '/nologo', '/dll', '/machine:x64', '/subsystem:windows,6.0', '/entry:dll_Main', '/nodefaultlib', '/Brepro',
                 '/dynamicbase', '/highentropyva', '/nxcompat', "/out:`"$Output`"", "/implib:`"$import`"",
                 "/libpath:`"$LibraryDir`"", 'kernel32.lib', 'user32.lib', 'gdi32.lib'
    $arguments += $Objects | ForEach-Object { "`"$_`"" }
    $arguments += $Functions | ForEach-Object { "/export:AUI_$($_.Name)=$($_.Symbol)" }
    $run = Wait-Tool (Start-Tool $LinkerExe ($arguments -join ' '))
    if ($run.TimedOut -or $run.ExitCode -ne 0 -or $run.Output) {
        Remove-Item -LiteralPath $Output, $import -ErrorAction SilentlyContinue
        throw "Die DLL lässt sich nicht linken:`n$($run.Output)"
    }
    $wanted = ($Functions | ForEach-Object { "AUI_$($_.Name)" }) -join ' '
    if (((Get-DllExports $Output) -join ' ') -cne $wanted) { throw "$Output bietet andere Funktionen an als gewünscht." }
}

# Namen in der Exporttabelle einer x64-DLL, nach Windows-Art sortiert
function Get-DllExports {
    param([string]$File)

    $data = [System.IO.File]::ReadAllBytes($File)
    $header = [BitConverter]::ToInt32($data, 0x3C)
    $sections = $header + 24 + [BitConverter]::ToUInt16($data, $header + 20)
    $count = [BitConverter]::ToUInt16($data, $header + 6)
    $offset = {
        param($rva)
        for ($i = 0; $i -lt $count; $i++) {
            $start = [BitConverter]::ToUInt32($data, $sections + $i * 40 + 12)
            if ($rva -ge $start -and $rva -lt $start + [BitConverter]::ToUInt32($data, $sections + $i * 40 + 16)) {
                return [int]($rva - $start + [BitConverter]::ToUInt32($data, $sections + $i * 40 + 20))
            }
        }
        throw "${File}: Adresse $rva liegt in keinem Abschnitt"
    }
    $table = & $offset ([BitConverter]::ToUInt32($data, $header + 24 + 112))
    $names = & $offset ([BitConverter]::ToUInt32($data, $table + 32))
    $found = for ($i = 0; $i -lt [BitConverter]::ToInt32($data, $table + 24); $i++) {
        $start = & $offset ([BitConverter]::ToUInt32($data, $names + $i * 4))
        [System.Text.Encoding]::ASCII.GetString($data, $start, [Array]::IndexOf($data, [byte]0, $start) - $start)
    }
    $found | Sort-Object
}

# Übersetzt asmui_svg.dll aus AsmUI_Svg.pbi und src\dll\asmui_svg.pb. $Library ist die Importbibliothek von asmui.dll,
# $Functions sind deren Funktionen und $Exports die von asmui_svg.dll. AsmUI_Svg.pbi bindet AsmUI.pbi aus ihrem Ordner
# ein, dort liegt hier eine, deren Funktionen aus asmui.dll kommen. So gibt es Handles und Fehlercode nur einmal.
# Eine andere Version übergibt nur der Test.
function Build-SvgDll {
    param([string]$Library, [string]$Output, [string[]]$Files, $Functions, $Exports, [string]$WorkDir, [int]$Version = 0)

    New-Item -ItemType Directory -Force $WorkDir | Out-Null
    $import = [System.IO.Path]::ChangeExtension($Output, '.lib')
    Remove-Item -LiteralPath $Output, $import -ErrorAction SilentlyContinue
    Write-DllModule "$WorkDir\AsmUI.pbi" $Library $Functions $Version

    $wrappers = foreach ($function in $Exports) {
        $list = ($function.Parameters | ForEach-Object { if ($_.Type -eq 's') { "*$($_.Name)" } else { "$($_.Name).$($_.Type)" } }) -join ', '
        $values = ($function.Parameters | ForEach-Object { if ($_.Type -eq 's') { "Text(*$($_.Name))" } else { $_.Name } }) -join ', '
        $call = "AUISvg::$($function.Name)($values)"
        if ($function.Result -eq 's') { "ProcedureDLL.i AUISvg_$($function.Name)($list) : If Here() : ProcedureReturn Keep($call) : EndIf : ProcedureReturn @Nothing : EndProcedure" }
        else { "ProcedureDLL.$($function.Result) AUISvg_$($function.Name)($list) : If Ready() : ProcedureReturn $call : EndIf : EndProcedure" }
    }
    foreach ($source in "$ProjectRoot\src\AsmUI_Svg.pbi", "$ProjectRoot\src\dll\asmui_svg.pb") {
        $file = "$WorkDir\$(Split-Path -Leaf $source)"
        Expand-Template $source $Files $file
        $text = [System.IO.File]::ReadAllText($file)
        $object = '#PB_Compiler_FilePath + "asmui.obj"'
        if (-not $text.Contains($object)) { throw "${source}: $object fehlt" }
        $text = $text.Replace($object, "`"$Library`"").Replace(' As "AUI_', ' As "AUI_Private_').Replace('@EXPORTS@', $wrappers -join "`r`n")
        [System.IO.File]::WriteAllText($file, $text, (New-Object System.Text.UTF8Encoding $true))
    }

    $run = Wait-Tool (Start-Tool "$PureBasicDir\pbcompiler.exe" "`"$WorkDir\asmui_svg.pb`" /DLL /QUIET /OUTPUT `"$Output`"") 120
    if ($run.TimedOut -or $run.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $Output) -or -not (Test-Path -LiteralPath $import)) {
        throw "asmui_svg.dll lässt sich nicht übersetzen:`n$($run.Output)"
    }
    $wanted = ($Exports | ForEach-Object { "AUISvg_$($_.Name)" }) -join ' '
    if (((Get-DllExports $Output) -join ' ') -cne $wanted) { throw "$Output bietet andere Funktionen an als gewünscht." }
}

# Je Funktion der DLL eine Zeile für src\Api.txt
function Get-DllApi {
    param($Functions, [string]$Prefix = 'asmui.dll::AUI_')

    foreach ($function in $Functions) {
        "$Prefix$($function.Name).$($function.Result)($(($function.Parameters | ForEach-Object Type) -join ', '))"
    }
}

# Schreibt für asmui_svg.dll und tests\DllTests.pb ein Modul AUI, dessen Funktionen aus asmui.dll kommen
function Write-DllModule {
    param([string]$Output, [string]$Library, $Functions, [int]$Version = 0)

    $lines = @('DeclareModule AUI')
    $lines += [System.IO.File]::ReadAllLines("$ProjectRoot\build\AsmUI\AsmUI.pbi") | Where-Object { $_ -match '^\s*#\w+ = ' }
    if ($Version) { $lines = $lines -replace '#Version = \d+', "#Version = $Version" }
    $lines += "  Import `"$Library`""
    foreach ($function in $Functions) {
        $list = ($function.Parameters | ForEach-Object { "$($_.Name).$($_.Type)" }) -join ', '
        $lines += "    $($function.Name).$($function.Result.Replace('s', 'i'))($list) As `"AUI_$($function.Name)`""
    }
    $lines += '  EndImport', 'EndDeclareModule', 'Module AUI', 'EndModule'
    [System.IO.File]::WriteAllLines($Output, [string[]]$lines, (New-Object System.Text.UTF8Encoding $true))
}

# Erzeugt den Header für C oder die Datei für C#, je nach Endung der Vorlage
function Expand-Binding {
    param([string]$Template, [string[]]$Files, $Functions, [string]$Output, [string]$Prefix = 'AUI_')

    $sharp = $Template.EndsWith('.cs')
    $types = if ($sharp) { @{ i = 'IntPtr '; l = 'int '; f = 'float '; d = 'double '; s = 'string ' } }
             else { @{ i = 'intptr_t '; l = 'int32_t '; f = 'float '; d = 'double '; s = 'const wchar_t *' } }
    $callbacks = @{ EventSetCallback = 'EventProc'; CustomCreate = 'CustomProc' }
    $reserved = 'object', 'event', 'params', 'in', 'out', 'ref', 'is', 'as', 'base', 'checked', 'fixed', 'string', 'lock'

    $constants = foreach ($line in @(Get-ErrorConstants $Files) + @(Get-EventConstants $Files) + @(Get-FlagConstants $Files)) {
        if ($line -notmatch '^#(\w+) = (?:#PB_EventType_FirstCustomValue \+ )?(-?\d+)\s*(?:; (.*))?$') { throw "Konstante nicht lesbar: $line" }
        $name, $value, $comment = $Matches[1], $Matches[2], $Matches[3]
        $comment = $comment -replace '(AUI::)?#(?=[A-Z]\w*_)', $(if ($sharp) { '' } else { 'AUI_' }) -replace 'EventData\(\)', 'handle'
        if ($sharp) { "public const int $name = $value; // $comment".TrimEnd(' /') -replace ';? *$', $(if ($comment) { '' } else { ';' }) }
        elseif ($comment) { "#define AUI_$name $value /* $comment */" }
        else { "#define AUI_$name $value" }
    }

    $native = @()
    $api = foreach ($function in $Functions) {
        $name, $result = $function.Name, $function.Result
        $list = foreach ($parameter in $function.Parameters) {
            $type = $types[$parameter.Type]
            if ($callbacks[$name] -and $parameter.Name -eq 'callback') {
                $type = "$(if (-not $sharp) { 'AUI_' })$($callbacks[$name]) "
            }
            "$type$(if ($sharp -and $parameter.Name -in $reserved) { '@' })$($parameter.Name)"
        }
        $list = $list -join ', '
        if (-not $sharp) {
            if (-not $list) { $list = 'void' }
            "__declspec(dllimport) $($types[$result])$Prefix$name($list);"
            continue
        }
        $import = "[DllImport(Dll, CharSet = CharSet.Unicode, ExactSpelling = true, EntryPoint = `"$Prefix$name`")]"
        $native += $import, "public static extern $(if ($result -eq 's') { 'IntPtr ' } else { $types[$result] })$name($list);"
        $values = ($function.Parameters | ForEach-Object { 
            if ($_.Name -eq 'callback') { 'Keep(callback)' } elseif ($_.Name -in $reserved) { "@$($_.Name)" } else { $_.Name } }) -join ', '
        $call = "Native.$name($values)"
        if ($result -eq 's') { $call = "Text($call)" }
        "public static $($types[$result])$name($list) { return $call; }"
    }

    $version = [int][regex]::Match((($Files | ForEach-Object { [System.IO.File]::ReadAllText($_) }) -join "`n"), '(?m)^AUI_VERSION\s*=\s*(\d+)').Groups[1].Value
    $text = [System.IO.File]::ReadAllText($Template).Replace("`r`n", "`n").Replace('@VERSION@', "$version")
    $text = $text.Replace('@VERSION_TEXT@', (Format-Version $version))
    foreach ($part in @{ CONSTANTS = $constants; API = $api; NATIVE = $native }.GetEnumerator()) {
        $text = [regex]::Replace($text, "(?m)^( *)@$($part.Key)@", {
            param($marker)
            ($part.Value | ForEach-Object { $marker.Groups[1].Value + $_ }) -join "`n"
        })
    }
    [System.IO.File]::WriteAllText($Output, $text.Replace("`n", "`r`n"), (New-Object System.Text.UTF8Encoding $true))
}

# 10203 wird zu 1.2.3
function Format-Version([int]$Version) {
    '{0}.{1}.{2}' -f [int][Math]::Floor($Version / 10000), [int][Math]::Floor($Version / 100 % 100), ($Version % 100)
}

# Macht aus AUI_ERROR_WRONG_THREAD = 3 die Konstante #ErrorCode_WrongThread = 3
function Get-ErrorConstants {
    param([string[]]$Files)

    foreach ($file in $Files) {
        foreach ($line in [System.IO.File]::ReadAllLines($file)) {
            if ($line -match '^AUI_ERROR_(\w+)\s*=\s*(\d+)\s*(;.*)?$') {
                $value = $Matches[2]
                $comment = $Matches[3]
                $name = ($Matches[1] -split '_' | ForEach-Object {
                    $_.Substring(0, 1) + $_.Substring(1).ToLowerInvariant() }) -join ''
                "#ErrorCode_$name = $value $comment".TrimEnd()
            }
        }
    }
}

# Macht aus AUI_EVENT_CLICK = 1 die Konstante #Event_Click
function Get-EventConstants {
    param([string[]]$Files)

    foreach ($file in $Files) {
        foreach ($line in [System.IO.File]::ReadAllLines($file)) {
            if ($line -match '^AUI_EVENT_([A-Z])(\w*)\s*=\s*(\d+)\s*(;.*)?$') {
                "#Event_$($Matches[1])$($Matches[2].ToLowerInvariant()) = #PB_EventType_FirstCustomValue + $($Matches[3]) $($Matches[4])".TrimEnd()
            }
        }
    }
}

# Macht aus AUI_LABEL_CENTER = 2 die Konstante #Label_Center, ebenso für die anderen Gruppen im Muster
function Get-FlagConstants {
    param([string[]]$Files)

    foreach ($file in $Files) {
        foreach ($line in [System.IO.File]::ReadAllLines($file)) {
            if ($line -match '^AUI_(LABEL|FONT|COLUMN|THEME|PALETTE|ROLE|CUSTOM|STATE|TEXT|CURSOR|LANDMARK|LIVE|DROP|DRAG)_(\w+)\s*=\s*(-?\d+)\s*(;.*)?$') {
                $value = "$($Matches[3]) $($Matches[4])"
                $group, $name = $Matches[1], $Matches[2] | ForEach-Object {
                    ($_ -split '_' | ForEach-Object { $_.Substring(0, 1) + $_.Substring(1).ToLowerInvariant() }) -join '' }
                "#${group}_$name = $value".TrimEnd()
            }
        }
    }
}

# Baut ein Objekt und die passende .pbi. $Files sind die Quellen mit api-Zeilen und Fehlercodes.
# $Extras sind Vorlagen für weitere Dateien, die dasselbe Objekt benutzen.
function Build-Library {
    param([string]$Source, [string]$Template, [string[]]$Files, [string]$OutputDir, [string]$Name,
          [string]$Object = "$Name.obj", [string[]]$Define = @(), [string[]]$Extras = @())

    New-Item -ItemType Directory -Force $OutputDir | Out-Null
    $includes = @{ $Template = Join-Path $OutputDir "$Name.pbi" }
    foreach ($extra in $Extras) { $includes[$extra] = Join-Path $OutputDir (Split-Path -Leaf $extra) }
    Remove-Item -LiteralPath @($includes.Values) -ErrorAction SilentlyContinue
    Invoke-Fasm $Source (Join-Path $OutputDir $Object) $Define
    foreach ($item in $includes.Keys) { Expand-Template $item $Files $includes[$item] }
}

# Setzt Deklarationen und Konstanten in eine Vorlage ein. Dort steht @API@ für alle Funktionen außer
# denen, die @PRIVATE Name Name@ aufzählt.
function Expand-Template {
    param([string]$Template, [string[]]$Files, [string]$Output)

    $text = [System.IO.File]::ReadAllText($Template)
    $functions = @(Get-ApiDeclarations $Files)
    $hidden = @()
    if ($text -match '@PRIVATE ([\w ]+)@') {
        $marker = $Matches[0]
        $names = $Matches[1] -split ' '
        $hidden = @($functions | Where-Object { ($_ -split '\.')[0] -in $names })
        if ($hidden.Count -ne $names.Count) { throw "${Template}: nicht jede Funktion aus '$marker' gibt es." }
        $functions = @($functions | Where-Object { $_ -notin $hidden })
        $text = $text.Replace($marker, $hidden -join "`r`n    ")
    }
    $functions = $functions -join "`r`n    "
    $constants = @(Get-ErrorConstants $Files) -join "`r`n  "
    $events = @(Get-EventConstants $Files) -join "`r`n  "
    $flags = @(Get-FlagConstants $Files) -join "`r`n  "
    $version = ''
    foreach ($file in $Files) {
        if ([System.IO.File]::ReadAllText($file) -match '(?m)^AUI_VERSION\s*=\s*(\d+)') { $version = $Matches[1] }
    }
    $text = $text.Replace('@API@', $functions).Replace('@VERSION@', $version).Replace('@CONSTANTS@', $constants).Replace('@EVENTS@', $events).Replace('@FLAGS@', $flags)
    [System.IO.File]::WriteAllText($Output, $text, (New-Object System.Text.UTF8Encoding $true))
}

# Erzeugt die Referenz aus der Vorlage: @FUNCTIONS Name Name@ wird zu Aufruf und Kommentar jeder
# Funktion, @CONSTANTS Gruppe@ zu einer Tabelle. $Include ist die fertige .pbi, dort muss alles
# herkommen, und alles, was dort öffentlich ist, muss vorkommen. Für $Extras, die .pbi mit eigenem
# Modul, gilt dasselbe, die Überschrift nennt dort auch das Modul. Jede Funktion braucht ein Beispiel aus $Examples:
# Bei @FUNCTIONS kommt es von selbst dazu, sonst steht dafür @EXAMPLE Modul::Name@.
function Build-Reference {
    param([string]$Template, [string[]]$Files, [string]$Include, [string]$Output, [string]$Examples, [string[]]$Extras = @())

    $code = Get-Examples $Examples

    # Kommentar über jeder api-Zeile
    $comments = @{}
    foreach ($file in $Files) {
        $block = @()
        foreach ($line in [System.IO.File]::ReadAllLines($file)) {
            if ($line -match '^; ?(.*)$') { $block += $Matches[1].Trim(); continue }
            if ($line -match '^api\s+(\w+)') { $comments[$Matches[1]] = $block }
            $block = @()
        }
    }

    $public = ([System.IO.File]::ReadAllText($Include) -split '(?m)^EndDeclareModule')[0]
    $text = [System.IO.File]::ReadAllText($Template).Replace("`r`n", "`n")
    $version = [int][regex]::Match($public, '#Version = (\d+)').Groups[1].Value
    $text = $text.Replace('@VERSION@', (Format-Version $version))

    $text = [regex]::Replace($text, '@CONSTANTS (\w+)@', {
        param($marker)
        $rows = foreach ($match in [regex]::Matches($public, "(?m)^\s*(#$($marker.Groups[1].Value)_\w+) = [^;\r\n]*(; ([^\r\n]*))?")) {
            "| ``$($match.Groups[1].Value)`` | $($match.Groups[3].Value.Trim()) |"
        }
        if (-not $rows) { throw "${Template}: keine Konstanten für '$($marker.Value)'" }
        "| Konstante | Bedeutung |`n|---|---|`n" + ($rows -join "`n")
    })

    $text = [regex]::Replace($text, '@FUNCTIONS ([\w ]+)@', {
        param($marker)
        $parts = foreach ($name in $marker.Groups[1].Value -split ' ') {
            $line = [regex]::Match($public, "(?m)^\s*$name\.(\w)(\(.*?\)) As ")
            if (-not $line.Success) { throw "${Template}: öffentliche Funktion $name gibt es nicht" }
            if (-not $comments[$name]) { throw "Kommentar über 'api $name' fehlt" }
            $body = ''
            foreach ($row in $comments[$name]) {
                if ($row -match '^(Eingabe|Ausgabe): (.*)$') { $body += "`n`n**$($Matches[1]):** $($Matches[2])" }
                else { $body += "`n$row" }
            }
            "### $name`n`n``Ergebnis.$($line.Groups[1].Value) = AUI::$name$($line.Groups[2].Value)```n`n" + $body.Trim() + "`n`n@EXAMPLE AUI::$name@"
        }
        $parts -join "`n`n"
    })

    $shown = @{}
    $text = [regex]::Replace($text, '@EXAMPLE (\w+::\w+)@', {
        param($marker)
        $name = $marker.Groups[1].Value
        if (-not $code[$name]) { throw "${Examples}: Beispiel für $name fehlt" }
        $shown[$name] = 1
        "``````purebasic`n$($code[$name])`n``````"
    })
    foreach ($name in $code.Keys) { if (-not $shown[$name]) { throw "${Template}: Das Beispiel für $name kommt nicht vor" } }

    $modules = @{ '' = $public }
    foreach ($extra in $Extras) {
        $parts = [regex]::Match([System.IO.File]::ReadAllText($extra), '(?ms)^DeclareModule (\w+)(.*?)^EndDeclareModule')
        if (-not $parts.Success) { throw "${extra}: kein Modul" }
        $modules["$($parts.Groups[1].Value)::"] = $parts.Groups[2].Value
    }
    foreach ($module in $modules.Keys) {
        foreach ($match in [regex]::Matches($modules[$module], '(?m)^\s*(?:Declare\S* )?(\w+)(?:\.\w)?\([^\r\n]*\)(?= As |\s*$)')) {
            $name = $module + $match.Groups[1].Value
            if ($text -notmatch "(?m)^### $name$") { throw "${Template}: $name fehlt" }
            if ($module -eq '') { $name = "AUI::$name" }
            if (-not $shown[$name]) { throw "${Template}: Beispiel für $name fehlt" }
        }
    }
    foreach ($match in [regex]::Matches($public, '(?m)^\s*#(\w+_\w+) =')) {
        if (-not $text.Contains("| ``#$($match.Groups[1].Value)`` |")) { throw "${Template}: #$($match.Groups[1].Value) fehlt" }
    }
    [System.IO.File]::WriteAllText($Output, $text.Replace("`n", "`r`n"), (New-Object System.Text.UTF8Encoding $false))
}

# Liest die Beispiele zur Referenz: Der Rumpf der Prozedur AUI_ButtonCreate gehört zu AUI::ButtonCreate
function Get-Examples {
    param([string]$File)

    $examples = @{}
    $text = [System.IO.File]::ReadAllText($File).Replace("`r`n", "`n")
    foreach ($match in [regex]::Matches($text, '(?ms)^Procedure (AUI|AUISvg|AUIChart)_(\w+)\([^\n]*\n(.*?)\nEndProcedure$')) {
        $body = ($match.Groups[3].Value -split "`n" | ForEach-Object { $_ -replace '^  ', '' }) -join "`n"
        $examples["$($match.Groups[1].Value)::$($match.Groups[2].Value)"] = $body
    }
    $examples
}

# Alles Öffentliche einer fertigen .pbi, je Funktion und Konstante eine Zeile. Von Parametern zählt nur der Typ, ihre
# Namen dürfen sich ändern: AUI::ButtonCreate.i(i, l, l, l, l, s)
function Get-PublicApi {
    param([string[]]$Includes)

    foreach ($file in $Includes) {
        $part = [regex]::Match([System.IO.File]::ReadAllText($file), '(?ms)^DeclareModule (\w+)(.*?)^EndDeclareModule')
        if (-not $part.Success) { throw "${file}: kein Modul" }
        $module = $part.Groups[1].Value
        foreach ($line in $part.Groups[2].Value -split '\r?\n') {
            if ($line -match '^\s*(#\w+) = ([^;]+?)\s*(;.*)?$') {
                if ($Matches[1] -ne '#Version') { "${module}::$($Matches[1]) = $($Matches[2])" }
            }
            elseif ($line -match '^\s*(\w+)\.(\w)\((.*?)\) As ' -or $line -match '^\s*Declare\.(?<2>\w) (?<1>\w+)\((?<3>.*)\)\s*$') {
                $name, $result = $Matches[1], $Matches[2]
                $types = foreach ($parameter in ($Matches[3] -split ',\s*' | Where-Object { $_ })) {
                    if ($parameter -notmatch '^(?<array>Array )?\*?\w+((?<text>\$)|\.(?<type>\w))?(?<rest>(\(\d\))?( = .+)?)$') {
                        throw "${file}: Parameter nicht lesbar: $parameter"
                    }
                    $type = if ($Matches['text']) { 's' } elseif ($Matches['type']) { $Matches['type'] } else { 'i' }
                    "$($Matches['array'])$type$($Matches['rest'])"
                }
                "${module}::$name.$result($($types -join ', '))"
            }
            elseif ($line -match '\S' -and $line -notmatch '^\s*(;|Import |EndImport)') { throw "${file}: Zeile nicht lesbar: $line" }
        }
    }
}

# Vergleicht die Schnittstelle mit der festgeschriebenen. Was dort steht, bleibt bis zu einer Version 2 unverändert;
# was neu ist, kommt in derselben Version dazu.
function Test-PublicApi {
    param([string]$Frozen, [string[]]$Includes, [string[]]$Dll = @())

    $known = @([System.IO.File]::ReadAllLines($Frozen) | Where-Object { $_ -and $_ -notmatch '^;' })
    $now = @(Get-PublicApi $Includes) + $Dll
    $lost = @($known | Where-Object { $_ -cnotin $now })
    if ($lost) { throw "Festgeschrieben, aber geändert oder entfernt ($(Split-Path -Leaf $Frozen)):`n$($lost -join "`n")" }
    $new = @($now | Where-Object { $_ -cnotin $known })
    if ($new) { throw "Neu, noch nicht in $(Split-Path -Leaf $Frozen):`n$($new -join "`n")" }
}

# PureBasic 6.50 verliert den Speicher eines berechneten Texts hinter Select: im ASM-Backend mit Default, in beiden, wenn
# die Prozedur in einem Zweig endet. Erlaubt sind dort nur Variablen und Ausdrücke, die Zahlen sind
function Test-Select {
    param([string[]]$Files)

    foreach ($file in $Files) {
        $number = 0
        foreach ($line in [System.IO.File]::ReadAllLines($file)) {
            $number++
            if (($line -replace ';.*$', '') -match '(?:^|:)\s*Select\s+([^:]+)' -and $Matches[1].Trim() -notmatch '^(\*?[\w\\]+\$?|XMLNodeType\(\w+\)|(\*r\\)?commands\(i\))$') {
                throw "${file}:${number}: Select mit einem berechneten Text verliert Speicher, erst in eine Variable damit."
            }
        }
    }
}

# Wer PureUnit aus dem SDK von PureBasic als Resident einrichtet, hat dessen Makros in jedem Programm, auch innerhalb von
# Modulen. Eine eigene Prozedur mit so einem Namen lässt sich dort nicht übersetzen
function Test-PureUnit {
    param([string[]]$Files)

    foreach ($file in $Files) {
        $number = 0
        foreach ($line in [System.IO.File]::ReadAllLines($file)) {
            $number++
            if (($line -replace ';.*$', '') -match '\b(Fail|Assert|AssertString|UnitDebug|PureUnitOptions|DeclareUnit|(End)?ProcedureUnit(Startup|Shutdown|Before|After)?)\b') {
                throw "${file}:${number}: $($Matches[1]) ist ein Makro von PureUnit, die Datei braucht einen anderen Namen."
            }
        }
    }
}

# FASM verträgt kein BOM, PureBasic, PowerShell 5.1 und die Compiler für C# und C brauchen eins für Umlaute
function Test-Encoding {
    param([string[]]$Folders)

    foreach ($file in Get-ChildItem $Folders -Recurse -File) {
        $head = [System.IO.File]::ReadAllBytes($file.FullName) | Select-Object -First 3
        $bom = ($head -join ',') -eq '239,187,191'
        if ($file.Extension -in '.asm', '.inc' -and $bom) {
            throw "$($file.FullName): UTF-8 mit BOM, FASM braucht UTF-8 ohne BOM."
        }
        if ($file.Extension -in '.pb', '.pbi', '.ps1', '.cs', '.c', '.h' -and -not $bom) {
            throw "$($file.FullName): UTF-8 mit BOM fehlt."
        }
    }
}
