$ErrorActionPreference = 'Stop'

$path = Join-Path (Get-Location) 'lib\main.dart'
if (-not (Test-Path $path)) {
    throw "Hindi makita ang lib\main.dart. Patakbuhin ito mula sa project folder."
}

$content = Get-Content -LiteralPath $path -Raw

$backup = "$path.bak_before_exact_chordpro_regex"
Copy-Item -LiteralPath $path -Destination $backup -Force

# Replace both chord-tag regex declarations with a valid Dart RegExp.
$chordPattern = '(?m)^\s*final chordTag = RegExp\([^\r\n]*\);'
$chordReplacement = "  final chordTag = RegExp(r'\[([A-G](?:#|b)?[^\]\r\n]*)\]');"
$chordMatches = [regex]::Matches($content, $chordPattern).Count
if ($chordMatches -lt 2) {
    throw "Inaasahan ang 2 chordTag declarations pero $chordMatches lang ang nakita. Walang binagong main.dart. Backup: $backup"
}
$content = [regex]::Replace($content, $chordPattern, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $chordReplacement })

# Fix the Available chords header matcher. The previous escaped asterisks
# could make it look for literal '*' characters instead of regex groups.
$availablePattern = '(?s)final available = RegExp\(\s*r''[^'']*''\s*,\s*caseSensitive:\s*false,\s*\)\.firstMatch\(line\);'
$availableReplacement = @"
final available = RegExp(
      r'^(Available chords:\s*)(.*)$',
      caseSensitive: false,
    ).firstMatch(line);
"@
$availableMatches = [regex]::Matches($content, $availablePattern).Count
if ($availableMatches -ne 1) {
    throw "Inaasahan ang 1 Available chords matcher pero $availableMatches ang nakita. Walang binagong main.dart. Backup: $backup"
}
$content = [regex]::Replace($content, $availablePattern, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $availableReplacement.TrimEnd() })

Set-Content -LiteralPath $path -Value $content -Encoding utf8

Write-Host ''
Write-Host 'Tapos na ang exact ChordPro regex repair.' -ForegroundColor Green
Write-Host "Backup: $backup"
Write-Host "Naayos na chordTag declarations: $chordMatches"
Write-Host "Naayos na Available chords matcher: $availableMatches"
Write-Host ''
Write-Host 'Susunod: flutter analyze'
