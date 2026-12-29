# English.ps1 - macht aus der deutschen Referenz und den deutschen Beispielen die englischen
#
#   Referenz.md  mit src\package\Reference.en.txt
#   examples\Deutsch mit src\package\Examples.en.txt. Der Code bleibt derselbe, nur Texte, Kommentare und Namen sind übersetzt
#
# Fehlt ein Text oder gibt es einen nicht mehr, scheitert der Aufruf und nennt ihn. Build.ps1, Test.ps1 und Package.ps1
# binden diese Datei ein.

# --- Referenz ---

# Liest Reference.en.txt: je Art (de, code, name) eine Tabelle mit deutschem Schlüssel
function Read-Translation([string]$Path) {
    $tables = @{}
    foreach ($kind in 'de', 'code', 'name') { $tables[$kind] = New-Object System.Collections.Hashtable ([StringComparer]::Ordinal) }
    $kind = $null; $number = 0
    foreach ($line in [System.IO.File]::ReadAllLines($Path)) {
        $number++
        if ($line -eq '' -or $line.StartsWith('#')) { continue }
        $word, $text = $line -split ' ', 2
        if ($word -ceq 'name') { $german, $text = $text -split ' ', 2; $kind = 'name' }
        elseif ($word -ceq 'en' -and $kind) { }
        elseif ($word -cin 'de', 'code' -and -not $kind) { $kind = $word; $german = $text; continue }
        else { throw "$Path, Zeile ${number}: unerwartet: $line" }
        if (-not $text -or $tables[$kind].ContainsKey($german)) { throw "$Path, Zeile ${number}: leer oder doppelt: $german" }
        $tables[$kind][$german] = $text
        $kind = $null
    }
    $tables
}

# Übersetzt eine Zeile eines Beispiels: Texte, Kommentar und Namen. Ein Kommentar am Zeilenende behält seine Spalte
function Convert-CodeLine([string]$Line, [string]$Language, [hashtable]$Table) {
    $word = [System.Text.RegularExpressions.MatchEvaluator] {
        param($m) if ($Table.name.ContainsKey($m.Value)) { $Table.name[$m.Value] } else { $m.Value }
    }
    $any = {
        param($text)
        if ($Table.code.ContainsKey($text)) { $script:used["code $text"] = 1; $Table.code[$text] }
        elseif ($text -match '[äöüÄÖÜß]') { throw "Reference.en.txt: Es fehlt: code $text" }
        else { $text }
    }
    if ($Language -eq 'xml') {
        $Line = [regex]::Replace($Line, '(?<=>)[^<>]+(?=</)', $word)
        return [regex]::Replace($Line, '"([^"]*)"', [System.Text.RegularExpressions.MatchEvaluator] { param($m) '"' + (& $any $m.Groups[1].Value) + '"' })
    }
    $result = ''
    $comment = if ($Language -eq 'purebasic') { ';\s.*$' } else { '/\*.*?\*/' }
    foreach ($m in [regex]::Matches($Line, '"[^"]*"|' + $comment + '|[^";/]+|.')) {
        $part = $m.Value
        if ($part[0] -eq '"' -and $part.Length -gt 1) { $result += '"' + (& $any $part.Substring(1, $part.Length - 2)) + '"' }
        elseif ($part -match '^(;\s+)(.*)$' -or $part -match '^(/\*\s*)(.*?)\s*\*/$') {
            $start = $Matches[1]; $text = $Matches[2]
            if ($result.EndsWith('  ')) { $result = ($result.TrimEnd() + ' ').PadRight($m.Index) }
            $result += $start + (& $any $text) + $(if ($start[0] -eq '/') { ' */' })
        }
        else { $result += [regex]::Replace($part, '(?<!::|::#)\b[A-Za-z]\w*', $word) }
    }
    $result
}

# Macht aus Referenz.md die englische Fassung
function Convert-Reference([string]$Source, [string]$Translation, [string]$Output) {
    $table = Read-Translation $Translation
    $script:used = New-Object System.Collections.Hashtable ([StringComparer]::Ordinal)
    $missing = New-Object System.Collections.Generic.List[string]
    $text = [System.IO.File]::ReadAllText($Source).Replace("`r`n", "`n")
    $parts = foreach ($part in [regex]::Split($text, '(?s)(```.*?\n```)')) {
        if ($part.StartsWith('```')) {
            $lines = $part -split "`n"
            $language = $lines[0].Substring(3)
            # Zwei deutsche Namen dürfen im selben Beispiel nicht zum selben englischen werden
            $code = [regex]::Replace($part, '"[^"]*"|;\s.*|/\*.*?\*/', '')
            $names = @([regex]::Matches($code, '(?<!::|::#|[#\\.?])\b[A-Za-z]\w*(?!\w*\()') | ForEach-Object { $_.Value } | Sort-Object -Unique -CaseSensitive)
            foreach ($group in $names | Group-Object { if ($table.name.ContainsKey($_)) { $table.name[$_] } else { $_ } } | Where-Object Count -gt 1) {
                if ($language -ne 'xml') { throw "Reference.en.txt: $($group.Group -join ' und ') werden in einem Beispiel beide zu $($group.Name)." }
            }
            (@($lines[0]) + @($lines[1..($lines.Count - 2)] | ForEach-Object { Convert-CodeLine $_ $language $table }) + '```') -join "`n"
            continue
        }
        $blocks = foreach ($block in [regex]::Split($part.Trim("`n"), '\n\s*\n')) {
            if (-not $block.Trim()) { continue }
            # Funktionen heißen in jeder Sprache gleich, andere Überschriften aus einem Wort nicht
            if ($block -match '^### (?:\w+::)?(\w+)$' -and $text.Contains("::$($Matches[1])(")) { $block; continue }
            if ($block -cmatch '^`(Ergebnis|Text)(\.\w = [^`]*`)$') { '`' + $(if ($Matches[1] -ceq 'Text') { 'Text' } else { 'Result' }) + $Matches[2]; continue }
            $units = if ($block.StartsWith('|')) { $block -split "`n" } else { [regex]::Split($block, '\n(?=- )') }
            $done = foreach ($unit in $units) {
                if ($unit.StartsWith('|---')) { $unit; continue }
                $key = if ($unit -match '^1\. ') { [regex]::Replace($unit, '\n(?=\d\. )', '\n') } else { $unit }
                $key = [regex]::Replace($key, '\s*\n\s*', ' ')
                if ($table.de.ContainsKey($key)) { $script:used["de $key"] = 1; $table.de[$key].Replace('\n', "`n") }
                else { $missing.Add("de $key") }
            }
            $done -join "`n"
        }
        $blocks -join "`n`n"
    }
    if ($missing.Count) { throw "Reference.en.txt: Es fehlen $($missing.Count) Texte:`n$($missing -join "`n")" }
    $old = @(foreach ($kind in 'de', 'code') { foreach ($key in $table[$kind].Keys) { if (-not $script:used.ContainsKey("$kind $key")) { "$kind $key" } } })
    if ($old.Count) { throw "Reference.en.txt: Diese Texte gibt es nicht mehr:`n$($old -join "`n")" }
    [System.IO.File]::WriteAllText($Output, (($parts | Where-Object { $_ }) -join "`n`n") + "`n", (New-Object System.Text.UTF8Encoding $false))
}

# --- Beispiele ---

# Für das Paket: Dort liegt AsmUI neben examples und nicht in build, und Build.ps1 gibt es nicht
function Convert-ExamplePaths([string]$Text) {
    $Text = $Text.Replace('../../build/AsmUI/', '../../AsmUI/').Replace('..\..\..\build\AsmUI\', '..\..\..\AsmUI\')
    $Text = Remove-ExampleHint $Text
    $Text = $Text.Replace("; $EnglishHint`n", '').Replace(" $EnglishHint", '')
    if ($Text -match 'tools\\|build[\\/]') { throw "Ein Beispiel verweist noch auf den Quellordner: $($Matches[0])" }
    $Text
}

# Der Hinweis auf Build.ps1 steht in jedem Beispiel. Er fällt beim Übersetzen weg und kommt auf Englisch neu dazu
$EnglishHint = 'Run tools\Build.ps1 first.'
function Remove-ExampleHint([string]$Text) {
    $Text = [regex]::Replace($Text, '(?m)^; Vorher tools\\Build\.ps1 ausführen\.\r?\n', '')
    $Text = [regex]::Replace($Text, ' Vorher tools\\Build\.ps1\s+(// )?ausführen, dann in diesem\s+(// )?Ordner', ' Übersetzen in diesem Ordner')
    $Text.Replace(' Vorher tools\Build.ps1 ausführen.', '')
}
function Add-ExampleHint([string]$Text, [string]$Extension) {
    # Nicht als default in switch: Dort landet der Text in der Zuweisung, und die SVG-Dateien sind leer
    if ($Extension -notin '.pb', '.c', '.cs') { return $Text }
    $pattern, $new = switch ($Extension) { '.pb' { '\A((; .*\n)+)', "`$1; $EnglishHint`n" } '.c' { ' Compile in ', " $EnglishHint Compile in " } '.cs' { ' Compile in ', " $EnglishHint Compile in " } }
    ([regex]$pattern).Replace($Text, $new, 1)
}

# Liest Examples.en.txt, der Aufbau steht dort am Anfang
function Read-ExampleTable([string]$Path) {
    $table = @{ File = $Path; Used = (New-Object System.Collections.Hashtable ([StringComparer]::Ordinal)); Missing = (New-Object System.Collections.Generic.List[string]) }
    foreach ($kind in 'file', 'word', 'de', 'line') { $table[$kind] = New-Object System.Collections.Specialized.OrderedDictionary ([StringComparer]::Ordinal) }
    $open = $null; $number = 0
    foreach ($line in [System.IO.File]::ReadAllLines($Path)) {
        $number++
        if ($line -eq '' -or $line.StartsWith('#')) { continue }
        $kind, $text = $line -split ' ', 2
        if ($open) {
            if ($kind -cne 'en' -or -not $text) { throw "$Path, Zeile ${number}: Hier fehlt die Zeile en." }
            $kind, $german, $open = $open[0], $open[1], $null
        }
        elseif ($kind -cin 'file', 'word') { $german, $text = $text -split ' ', 2 }
        elseif ($kind -ceq 'same') { $kind, $german = 'de', $text }
        elseif ($kind -cin 'de', 'line') { $open = $kind, $text; continue }
        else { throw "$Path, Zeile ${number}: unerwartet: $line" }
        if (-not $text -or $table[$kind].Contains($german)) { throw "$Path, Zeile ${number}: leer oder doppelt: $german" }
        $table[$kind][$german] = $text
    }
    $table
}

# Ein ganzer Text oder Kommentar. Nur ohne Wörter und Umlaute darf er fehlen
function Get-ExampleText([string]$Text, [hashtable]$Table) {
    if ($Table.de.Contains($Text)) { $Table.Used["de $Text"] = 1; return $Table.de[$Text] }
    if ($Text -cmatch '[A-Za-z]{2}|[ÄÖÜäöüß]') { $Table.Missing.Add("de $Text") }
    $Text
}

# Ersetzt Namen aus file und word, wo sie als ganzes Wort stehen, lange zuerst. Sie sind in einer Zeichnung und im Code dieselben
function Convert-ExampleNames([string]$Text, [hashtable]$Table, [string[]]$Kinds) {
    foreach ($kind in $Kinds) {
        foreach ($name in @($Table[$kind].Keys) | Sort-Object Length -Descending) {
            $changed = [regex]::Replace($Text, "(?<![A-Za-z])$([regex]::Escape($name))(?![A-Za-z])", $Table[$kind][$name])
            if ($changed -cne $Text) { $Table.Used["$kind $name"] = 1; $Text = $changed }
        }
    }
    $Text
}

# Der Inhalt zwischen zwei Anführungszeichen: eine Zeichnung, ein Name darin, eine Datei oder ein Text
function Convert-ExampleString([string]$Text, [hashtable]$Table) {
    if ($Table.de.Contains($Text)) { return Get-ExampleText $Text $Table }
    if ($Text -match "^<|='|/>$" -or $Text -cmatch '^[a-z]+(-[a-z]+)+$') { return Convert-ExampleNames $Text $Table 'word' }
    if ($Text -match '\.(svg|cs|c|pb|pbi|h|dll)$|^M[\d ]' -or $Table.file.Contains($Text)) { return Convert-ExampleNames $Text $Table 'file' }
    Get-ExampleText $Text $Table
}

# Bricht einen Kommentar um. Eingabe: Anfang der ersten und der weiteren Zeilen
function Format-ExampleComment([string]$Text, [string]$First, [string]$Next) {
    $lines = New-Object System.Collections.Generic.List[string]
    $line = $First
    foreach ($word in $Text -split ' ') {
        if ($line.Length + $word.Length -gt 118 -and $line -ne $First) { $lines.Add($line.TrimEnd()); $line = $Next }
        $line += "$word "
    }
    $lines.Add($line.TrimEnd())
    $lines
}

# Übersetzt eine Zeile Code. Ein Kommentar am Ende behält seine Spalte
function Convert-ExampleLine([string]$Line, [string]$Mark, [hashtable]$Table) {
    $trimmed = $Line.Trim()
    if ($Table.line.Contains($trimmed)) {
        $Table.Used["line $trimmed"] = 1
        return $Line.Substring(0, $Line.Length - $Line.TrimStart().Length) + $Table.line[$trimmed]
    }
    $comment = switch ($Mark) { ';' { ';\s.*$' } '//' { '//\s.*$' } '/*' { '/\*.*?\*/' } }
    $result = ''
    foreach ($m in [regex]::Matches($Line, '"[^"]*"|' + $comment + '|[^";/]+|.')) {
        $part = $m.Value
        if ($part.Length -gt 1 -and $part[0] -eq '"') { $result += '"' + (Convert-ExampleString $part.Substring(1, $part.Length - 2) $Table) + '"' }
        elseif ($part -match '^(;\s+|//\s+|/\*\s*)(.*?)(\s*\*/)?$') {
            $start, $text, $end = $Matches[1], $Matches[2], $Matches[3]
            if ($result.EndsWith('  ')) { $result = ($result.TrimEnd() + ' ').PadRight($m.Index) }
            $result += $start + (Get-ExampleText $text $Table) + $end
        }
        else { $result += Convert-ExampleNames $part $Table 'file' }
    }
    $result
}

# Übersetzt eine ganze Datei. Kommentare über mehrere Zeilen zählen als ein Text je Absatz
function Convert-Example([string]$Text, [string]$Extension, [hashtable]$Table) {
    if ($Extension -eq '.svg') {
        $Text = [regex]::Replace($Text, '(?s)(?<=<!-- ).*?(?= -->)', { param($m) Get-ExampleText $m.Value $Table })
        $Text = [regex]::Replace($Text, '(?<=>)[^<>]*[^<>\s][^<>]*(?=</)', { param($m) Get-ExampleText $m.Value $Table })
        return [regex]::Replace($Text, '(?<=\bid=")[a-z-]+(?=")', { param($m) Convert-ExampleNames $m.Value $Table 'word' })
    }
    $mark = switch ($Extension) { '.pb' { ';' } '.cs' { '//' } '.c' { '/*' } }
    $prefix = if ($mark -eq '/*') { '   ' } else { "$mark " }
    $result = New-Object System.Collections.Generic.List[string]
    $paragraph = $null                                       # Absatz: Einrückung, Anfang der ersten Zeile, Text
    $block = $false                                          # in C: innerhalb von /* */
    $flush = {
        if ($paragraph) {
            $result.AddRange([string[]]@(Format-ExampleComment (Get-ExampleText $paragraph[2] $Table) ($paragraph[0] + $paragraph[1]) ($paragraph[0] + $prefix)))
        }
        $paragraph = $null
    }
    foreach ($line in $Text.Replace("`r`n", "`n").Split("`n")) {
        $body = $null
        if ($mark -eq '/*') {
            if ($line -match '^()(/\* )(?!.*\*/)(.*)$') { $block = $true; $body = $Matches[1], $Matches[2], $Matches[3] }
            elseif ($block -and $line -match '^()(   )(.*)$') { $body = $Matches[1], $Matches[2], $Matches[3] }
        }
        elseif ($line -match "^(\s*)($([regex]::Escape($mark)) )(.*)$") { $body = $Matches[1], $Matches[2], $Matches[3] }
        if ($body -and $body[2] -match '^--- (.*) ---$') { . $flush; $result.Add($body[0] + $body[1] + "--- $(Get-ExampleText $Matches[1] $Table) ---"); continue }
        # Befehle zum Übersetzen stehen im Kommentar, wie sie sind
        if ($body -and $body[2] -match '^\s*(gcc|cl|C:\\)\S*\s') { . $flush; $result.Add((Convert-ExampleNames $line $Table 'file')); continue }
        if ($body) {
            $end = $block -and $body[2].EndsWith(' */')
            $text = if ($end) { $body[2].Substring(0, $body[2].Length - 3) } else { $body[2] }
            if ($paragraph) { $paragraph[2] += " $text" } else { $paragraph = $body[0], $body[1], $text }
            if ($end) { . $flush; $result[$result.Count - 1] += ' */'; $block = $false }
            continue
        }
        . $flush
        $result.Add((Convert-ExampleLine $line $mark $Table))
    }
    . $flush
    $result -join "`n"
}

# Macht aus examples\Deutsch den Ordner examples\English. Geschrieben wird erst, wenn alle Texte da sind
function Build-EnglishExamples([string]$Source, [string]$Translation, [string]$Output) {
    $table = Read-ExampleTable $Translation
    $files = [ordered]@{}
    foreach ($file in Get-ChildItem $Source -Recurse -File -Include *.pb, *.c, *.cs, *.svg) {
        $text = Convert-Example (Remove-ExampleHint ([System.IO.File]::ReadAllText($file.FullName))) $file.Extension $table
        $files[$Output + $file.DirectoryName.Substring($Source.Length) + '\' + (Convert-ExampleNames $file.Name $table 'file')] = Add-ExampleHint $text $file.Extension
    }
    if ($table.Missing.Count) { throw "$(Split-Path -Leaf $Translation): Es fehlen Texte:`n$(($table.Missing | Select-Object -Unique) -join "`n")" }
    $old = @(foreach ($kind in 'file', 'word', 'de', 'line') { foreach ($key in $table[$kind].Keys) { if (-not $table.Used.ContainsKey("$kind $key")) { "$kind $key" } } })
    if ($old.Count) { throw "$(Split-Path -Leaf $Translation): Das gibt es nicht mehr:`n$($old -join "`n")" }
    foreach ($target in $files.Keys) {
        New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
        [System.IO.File]::WriteAllText($target, $files[$target], (New-Object System.Text.UTF8Encoding (-not $target.EndsWith('.svg'))))
    }
    $foreign = @(Get-ChildItem $Output -Recurse -File -Include *.pb, *.c, *.cs, *.svg | Where-Object { -not $files.Contains($_.FullName) })
    if ($foreign.Count) { throw "Diese englischen Beispiele haben keine deutsche Vorlage: $($foreign.Name -join ', ')" }
}
