# Chordmate: repair ChordPro transpose and display formatter
$ErrorActionPreference = 'Stop'

$path = Join-Path (Get-Location) 'lib\main.dart'
if (-not (Test-Path $path)) {
    throw "Hindi makita ang lib\main.dart. Patakbuhin ang script mula sa project folder."
}

$source = Get-Content -LiteralPath $path -Raw
$startMarker = 'String transposeLyrics(String lyrics, int semitones) {'
$endMarker = '// SONG DETAILS PAGE'

$start = $source.IndexOf($startMarker)
$end = $source.IndexOf($endMarker, [Math]::Max(0, $start))

if ($start -lt 0 -or $end -lt 0 -or $end -le $start) {
    throw "Hindi nakita ang inaasahang boundaries ng transpose/formatter functions. Walang binagong file."
}

$backup = "$path.bak_before_chordpro_regex_repair"
Copy-Item -LiteralPath $path -Destination $backup -Force

$replacement = @'
String transposeLyrics(String lyrics, int semitones) {
  if (semitones == 0) return lyrics;

  final chordTag = RegExp(r'\[([A-G](?:#|b)?[^\]\r\n]*)\]');

  return lyrics.split('\n').map((line) {
    final available = RegExp(
      r'^(Available chords:\s*)(.*)$',
      caseSensitive: false,
    ).firstMatch(line);

    if (available != null) {
      final prefix = available.group(1)!;
      final chordText = available.group(2)!;
      final transposed = chordText.splitMapJoin(
        RegExp(r'\s+'),
        onMatch: (m) => m.group(0)!,
        onNonMatch: (part) =>
            part.isEmpty ? part : transposeChord(part, semitones),
      );
      return '$prefix$transposed';
    }

    if (isChordLine(line)) {
      return line.splitMapJoin(
        RegExp(r'\s+'),
        onMatch: (m) => m.group(0)!,
        onNonMatch: (part) =>
            part.isEmpty ? part : transposeChord(part, semitones),
      );
    }

    return line.replaceAllMapped(
      chordTag,
      (match) => '[${transposeChord(match.group(1)!, semitones)}]',
    );
  }).join('\n');
}

// Convert inline ChordPro tags such as [C]Amazing [G]grace into
// two aligned monospace rows so chords appear above the lyrics.
String formatChordProForDisplay(String source) {
  final output = <String>[];
  final chordTag = RegExp(r'\[([A-G](?:#|b)?[^\]\r\n]*)\]');

  for (final line in source.split('\n')) {
    final matches = chordTag.allMatches(line).toList();

    if (matches.isEmpty) {
      output.add(line);
      continue;
    }

    final lyrics = StringBuffer();
    final chordRow = StringBuffer();
    var sourcePosition = 0;
    var lyricPosition = 0;

    for (final match in matches) {
      final before = line.substring(sourcePosition, match.start);
      lyrics.write(before);
      lyricPosition += before.length;

      while (chordRow.length < lyricPosition) {
        chordRow.write(' ');
      }

      // Keep chord labels separated if two chords share a lyric position.
      if (chordRow.isNotEmpty && chordRow.length == lyricPosition) {
        chordRow.write(' ');
      }

      chordRow.write(match.group(1)!);
      sourcePosition = match.end;
    }

    lyrics.write(line.substring(sourcePosition));

    output
      ..add(chordRow.toString())
      ..add(lyrics.toString());
  }

  return output.join('\n');
}

'@

$updated = $source.Substring(0, $start) + $replacement + $source.Substring($end)
Set-Content -LiteralPath $path -Value $updated -Encoding UTF8

Write-Host ""
Write-Host "Tapos na ang ChordPro regex repair." -ForegroundColor Green
Write-Host "Backup: $backup"
Write-Host "Naayos ang regex para sa [C], [D], [Em], [F#], at iba pang chord tags."
Write-Host "Na-update ang transposeLyrics() at formatChordProForDisplay()."
