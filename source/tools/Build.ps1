# Build.ps1 - baut AsmUI
#
#   build\AsmUI    fertige Bibliothek: AsmUI.pbi, AsmUI_Svg.pbi, AsmUI_Chart.pbi, asmui.obj, Referenz.md, KI.md, auf Englisch
#                  Reference.md und AI.md, dazu LICENSE.txt und THIRD-PARTY.txt
#   build\AsmUI\dll dasselbe Objekt als asmui.dll für andere Sprachen, mit asmui.lib, asmui.h und AsmUI.cs, dazu
#                   AsmUI_Svg.pbi als asmui_svg.dll mit asmui_svg.lib, asmui_svg.h und AsmUI_Svg.cs
#   examples\English   die Beispiele auf Englisch
#   build\guard    dieselben Quellen mit ABI-Wächter, nur für die Tests

. (Join-Path $PSScriptRoot 'Common.ps1')
. (Join-Path $PSScriptRoot 'English.ps1')

try {
    Test-Encoding "$ProjectRoot\src", "$ProjectRoot\tests", "$ProjectRoot\tools", "$ProjectRoot\examples"

    Test-Select "$ProjectRoot\src\AsmUI.pbi", "$ProjectRoot\src\AsmUI_Svg.pbi", "$ProjectRoot\src\AsmUI_Chart.pbi"
    Test-PureUnit "$ProjectRoot\src\AsmUI.pbi", "$ProjectRoot\src\AsmUI_Svg.pbi", "$ProjectRoot\src\AsmUI_Chart.pbi"

    $files = @(Get-Sources)
    $library = @{
        Source   = "$ProjectRoot\src\asmui.asm"
        Template = "$ProjectRoot\src\AsmUI.pbi"
        Files    = $files
        Name     = 'AsmUI'
        Object   = 'asmui.obj'
        Extras   = "$ProjectRoot\src\AsmUI_Svg.pbi", "$ProjectRoot\src\AsmUI_Chart.pbi"
    }
    Build-Library @library -OutputDir "$ProjectRoot\build\AsmUI"
    Build-Library @library -OutputDir "$ProjectRoot\build\guard" -Define 'GUARD=1'
    $includes = "$ProjectRoot\build\AsmUI\AsmUI.pbi", "$ProjectRoot\build\AsmUI\AsmUI_Svg.pbi", "$ProjectRoot\build\AsmUI\AsmUI_Chart.pbi"

    $functions = @(Get-DllFunctions -Files $files -Template $library.Template -Extra "$ProjectRoot\src\dll\dll.asm")
    $private = @(Get-DllPrivate "$ProjectRoot\src\AsmUI_Svg.pbi")
    $svg = @(Get-ModuleFunctions "$ProjectRoot\src\AsmUI_Svg.pbi")
    $dll = "$ProjectRoot\build\AsmUI\dll"
    New-Item -ItemType Directory -Force $dll, "$ProjectRoot\build\dll" | Out-Null
    Invoke-Fasm "$ProjectRoot\src\dll\dll.asm" "$ProjectRoot\build\dll\dll.obj"
    Build-Dll "$ProjectRoot\build\AsmUI\asmui.obj", "$ProjectRoot\build\dll\dll.obj" "$dll\asmui.dll" ($functions + $private | Sort-Object Name)
    foreach ($name in 'asmui.h', 'AsmUI.cs') { Expand-Binding "$ProjectRoot\src\dll\$name" $files $functions "$dll\$name" }
    Build-SvgDll -Library "$dll\asmui.lib" -Output "$dll\asmui_svg.dll" -Files $files -Functions $functions -Exports $svg `
                 -WorkDir "$ProjectRoot\build\dll\svg"
    foreach ($name in 'asmui_svg.h', 'AsmUI_Svg.cs') { Expand-Binding "$ProjectRoot\src\dll\$name" $files $svg "$dll\$name" 'AUISvg_' }

    Test-PublicApi "$ProjectRoot\src\Api.txt" $includes (@(Get-DllApi $functions) + @(Get-DllApi $svg 'asmui_svg.dll::AUISvg_'))
    Build-Reference -Template "$ProjectRoot\src\Referenz.md" -Files $files -Examples "$ProjectRoot\tests\ReferenceTests.pb" `
                    -Include $includes[0] -Extras $includes[1, 2] -Output "$ProjectRoot\build\AsmUI\Referenz.md"
    Convert-Reference "$ProjectRoot\build\AsmUI\Referenz.md" "$ProjectRoot\src\package\Reference.en.txt" "$ProjectRoot\build\AsmUI\Reference.md"
    Copy-Item "$ProjectRoot\src\KI.md", "$ProjectRoot\src\AI.md" "$ProjectRoot\build\AsmUI"
    Copy-Item "$ProjectRoot\src\package\LICENSE.txt", "$ProjectRoot\src\package\THIRD-PARTY.txt" "$ProjectRoot\build\AsmUI"

    Build-EnglishExamples "$ProjectRoot\examples\Deutsch" "$ProjectRoot\src\package\Examples.en.txt" "$ProjectRoot\examples\English"

    $size = (Get-Item "$ProjectRoot\build\AsmUI\asmui.obj").Length
    $dllSize = (Get-Item "$dll\asmui.dll").Length
    $svgSize = (Get-Item "$dll\asmui_svg.dll").Length
    Write-Host "Build PASS: build\AsmUI (asmui.obj, $size Byte, asmui.dll, $dllSize Byte, asmui_svg.dll, $svgSize Byte) und build\guard"
    exit 0
}
catch {
    Write-Host "Build FAIL: $($_.Exception.Message)"
    exit 1
}
