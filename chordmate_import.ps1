# Chordmate importer: reads songs.txt and adds/updates assets\songs\built_in_songs.json
# Song header in songs.txt:  === Title | Artist | Key
$ErrorActionPreference = 'Stop'
$jsonPath = Join-Path (Get-Location) 'assets\songs\built_in_songs.json'
$txtPath = Join-Path (Get-Location) 'songs.txt'
if (-not (Test-Path $jsonPath)) { throw "Run this from the Chordmate project folder." }
if (-not (Test-Path $txtPath)) { throw "songs.txt not found in the project folder." }

$chord = '(?<![A-Za-z#])[A-G][#b]?(?:maj|min|m|sus|add|aug|dim|\+)?\d*(?:sus\d?)?(?:/[A-G][#b]?)?(?![A-Za-z#])'
$section = '^\[?\s*(intro|verse|pre-?chorus|chorus|bridge|coda|outro|tag|vamp|interlude|break|rap|modulation|riff|post-?rap)\b.{0,30}$'

function Clean($line) {
    $l = $line -replace '&#x20;', ' '
    $l = $l -replace '\[([^\]]+)\]\(https?[^)]*\)', '$1'
    $l = $l -replace '\*\*', ''
    $l = $l -replace '\\\[', '[' -replace '\\\]', ']'
    return ($l -replace '\\\s*$', '').TrimEnd()
}

function Test-ChordLine($line) {
    if ($line -cnotmatch $chord) { return $false }
    $rest = $line -creplace $chord, ''
    $rest = $rest -replace 'PAUSE|N\.C\.?|\d+\s*[xX]|[xX]\s*\d+', ''
    return ($rest -match '^[\s\|\-=,\.\d\(\)]*$')
}

function Convert-Song($lines) {
    $out = @()
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        if ($line.Trim() -match $section) {
            $out += '[' + $line.Trim().Trim('[', ']', ':', ' ') + ']'
        } elseif (Test-ChordLine $line) {
            $next = ''
            if ($i + 1 -lt $lines.Count) { $next = $lines[$i + 1] }
            if ($next.Trim() -and $next.Trim() -notmatch $section -and -not (Test-ChordLine $next)) {
                # merge chords into the lyric line below, by column position
                $found = [regex]::Matches($line, $chord)
                $merged = $next.PadRight($line.Length)
                for ($m = $found.Count - 1; $m -ge 0; $m--) {
                    $merged = $merged.Insert($found[$m].Index, '[' + $found[$m].Value + ']')
                }
                if ($line -match 'PAUSE') { $merged = $merged.TrimEnd() + ' (PAUSE)' }
                $out += $merged.Trim()
                $i++
            } else {
                $out += ($line -creplace $chord, '[$0]').Trim()
            }
        } else {
            $out += $line.Trim()
        }
    }
    return ($out -join "`n").Trim()
}

$songs = @()
$current = $null
foreach ($raw in (Get-Content $txtPath -Encoding UTF8)) {
    $line = Clean $raw
    if ($line -match '^===\s*(.+)$') {
        $p = $Matches[1] -split '\|'
        if ($p.Count -ne 3) { throw "Header must be: === Title | Artist | Key  ->  $line" }
        $current = @{ title = $p[0].Trim(); artist = $p[1].Trim(); key = $p[2].Trim(); lines = @() }
        $songs += $current
    } elseif ($current) {
        $current.lines += $line
    }
}
if ($songs.Count -eq 0) { throw "No '=== Title | Artist | Key' header found in songs.txt." }

$parsed = Get-Content $jsonPath -Raw -Encoding UTF8 | ConvertFrom-Json
$catalog = @($parsed)
$backup = "$jsonPath.backup_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
Copy-Item $jsonPath $backup

foreach ($s in $songs) {
    $lyrics = Convert-Song $s.lines
    if (-not $lyrics) { throw "No content for '$($s.title)'. Nothing was saved." }
    $song = $catalog | Where-Object { $_.title -eq $s.title } | Select-Object -First 1
    if (-not $song) {
        $song = [PSCustomObject]@{ title = $s.title; favorite = $false }
        $catalog += $song
        Write-Host "Added: $($s.title)"
    } else {
        Write-Host "Updated: $($s.title)"
    }
    $values = @{ artist = $s.artist; key = $s.key; lyrics = $lyrics; referenceUrl = 'User-provided'; isUserAdded = $false }
    foreach ($name in $values.Keys) {
        $song | Add-Member -NotePropertyName $name -NotePropertyValue $values[$name] -Force
    }
}

$json = ConvertTo-Json -InputObject @($catalog) -Depth 100
[System.IO.File]::WriteAllText($jsonPath, $json, (New-Object System.Text.UTF8Encoding($false)))
Write-Host "SUCCESS! Total songs: $($catalog.Count)"
Write-Host "Backup: $backup"
