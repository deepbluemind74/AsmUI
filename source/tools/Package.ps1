# Package.ps1 - baut AsmUI und packt es zum Weitergeben
#
#   build\release\AsmUI-<Version>      Bibliothek, Beispiele und Beschreibungen auf Englisch und Deutsch
#   build\release\AsmUI-<Version>.zip  dasselbe gepackt
#
# Die englische Referenz entsteht aus der deutschen und src\package\Reference.en.txt, die englischen Beispiele hat schon
# Build.ps1 gemacht. Fehlt ein Text, scheitert das Skript und nennt ihn. Zum Schluss übersetzt es alle Beispiele aus der ausgepackten ZIP-Datei.

. (Join-Path $PSScriptRoot 'Common.ps1')
. (Join-Path $PSScriptRoot 'English.ps1')

try {
    & powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\Build.ps1"
    if ($LASTEXITCODE) { throw 'Der Build ist gescheitert.' }

    if ([System.IO.File]::ReadAllText("$ProjectRoot\build\AsmUI\AsmUI.pbi") -notmatch '#Version\s*=\s*(\d+)') { throw 'AsmUI.pbi nennt keine Version.' }
    $version = Format-Version ([int]$Matches[1])
    $release = "$ProjectRoot\build\release"
    $name = "AsmUI-$version"
    $folder = "$release\$name"
    $zip = "$folder.zip"
    foreach ($old in $folder, $zip, "$release\test") { if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Recurse -Force } }
    New-Item -ItemType Directory -Force $folder | Out-Null

    Copy-Item "$ProjectRoot\src\package\*" $folder -Recurse -Exclude 'Reference.en.txt', 'Examples.en.txt'
    Copy-Item "$ProjectRoot\build\AsmUI" "$folder\AsmUI" -Recurse
    Remove-Item "$folder\AsmUI\KI.md" -ErrorAction Ignore # nicht öffentlich
    Move-Item "$folder\AsmUI\Referenz.md" "$folder\Referenz.md"
    Convert-Reference "$folder\Referenz.md" "$ProjectRoot\src\package\Reference.en.txt" "$folder\Reference.md"

    Copy-Item "$ProjectRoot\examples\*" "$folder\examples" -Recurse -Force
    foreach ($file in Get-ChildItem "$folder\examples" -Recurse -File -Include *.pb, *.c, *.cs) {
        [System.IO.File]::WriteAllText($file.FullName, (Convert-ExamplePaths ([System.IO.File]::ReadAllText($file.FullName))), (New-Object System.Text.UTF8Encoding $true))
    }

    # Jede Beschreibung gibt es in beiden Sprachen, jeder Verweis hat ein Ziel, die Version stimmt
    foreach ($file in Get-ChildItem $folder -Recurse -File -Filter *.md) {
        $twin = switch -Regex ($file.Name) { '^Referenz\.md$' { 'Reference.md' } '^Reference\.md$' { 'Referenz.md' } '\.de\.md$' { $file.Name -replace '\.de\.md$', '.md' } default { $file.Name -replace '\.md$', '.de.md' } }
        if (-not (Test-Path "$($file.DirectoryName)\$twin")) { throw "$($file.Name): $twin fehlt." }
        $text = [System.IO.File]::ReadAllText($file.FullName)
        foreach ($link in [regex]::Matches($text, '\]\(([^)#:]+)\)')) {
            if (-not (Test-Path (Join-Path $file.DirectoryName $link.Groups[1].Value))) { throw "$($file.Name): $($link.Groups[1].Value) gibt es nicht." }
        }
    }
    foreach ($file in 'README.md', 'README.de.md', 'CHANGELOG.md', 'CHANGELOG.de.md') {
        if (-not [System.IO.File]::ReadAllText("$folder\$file").Contains($version)) { throw "$file nennt die Version $version nicht." }
    }

    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $archive = [System.IO.Compression.ZipFile]::Open($zip, 'Create')
    try {
        foreach ($file in Get-ChildItem $folder -Recurse -File) {
            $entry = $name + $file.FullName.Substring($folder.Length).Replace('\', '/')
            [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $file.FullName, $entry, 'Optimal') | Out-Null
        }
    }
    finally { $archive.Dispose() }

    # Probe: auspacken und alle Beispiele von dort übersetzen
    $test = "$release\test"
    [System.IO.Compression.ZipFile]::ExtractToDirectory($zip, $test)
    $jobs = foreach ($compiler in 'pbcompiler', 'pbcompilerc') {
        foreach ($example in Get-ChildItem "$test\$name\examples\Deutsch", "$test\$name\examples\English" -File -Filter *.pb) {
            $exe = "$test\$($example.BaseName)_$compiler.exe"
            @{ Name = "$($example.Name) ($compiler)"; Exe = $exe
               Tool = Start-Tool "$PureBasicDir\$compiler.exe" "`"$($example.FullName)`" /QUIET /DPIAWARE /OUTPUT `"$exe`"" }
        }
    }
    $dll = "$test\$name\AsmUI\dll"
    $sources = [ordered]@{ HalloWelt = 'Deutsch\dll'; SvgFormular = 'Deutsch\dll'; HelloWorld = 'English\dll'; SvgForm = 'English\dll' }
    $jobs += foreach ($example in $sources.Keys) {
        $source = "$test\$name\examples\$($sources[$example])"
        $exe = "$test\${example}_cs.exe"
        @{ Name = "$example.cs"; Exe = $exe
           Tool = Start-Tool "$env:windir\Microsoft.NET\Framework64\v4.0.30319\csc.exe" "/nologo /platform:x64 /target:winexe `"/out:$exe`" `"$source\$example.cs`" `"$source\AsmView.cs`" `"$dll\AsmUI.cs`" `"$dll\AsmUI_Svg.cs`"" }
    }
    $gcc = Get-Command gcc.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($gcc) {
        $jobs += foreach ($example in $sources.Keys) {
            $source = "$test\$name\examples\$($sources[$example])"
            $exe = "$test\${example}_c.exe"
            @{ Name = "$example.c"; Exe = $exe
               Tool = Start-Tool $gcc.Source "`"$source\$example.c`" -municode -mwindows `"-I$dll`" `"$dll\asmui_svg.lib`" `"$dll\asmui.lib`" -o `"$exe`"" }
        }
    }
    else { Write-Host 'NOT TESTED  Beispiele in C, gcc fehlt' }
    $failed = @(foreach ($job in $jobs) {
        $run = Wait-Tool $job.Tool 120
        if ($run.ExitCode -or -not (Test-Path -LiteralPath $job.Exe)) { "$($job.Name): $($run.Output)" }
    })
    if ($failed.Count) { throw "Aus dem Paket nicht übersetzt:`n$($failed -join "`n")" }
    Remove-Item -LiteralPath $test -Recurse -Force

    Write-Host "Paket PASS: build\release\$name.zip ($((Get-Item $zip).Length) Byte), $(@($jobs).Count) Beispiele daraus übersetzt"
    exit 0
}
catch {
    Write-Host "Paket FAIL: $($_.Exception.Message)"
    exit 1
}
