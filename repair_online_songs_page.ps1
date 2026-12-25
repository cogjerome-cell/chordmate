$ErrorActionPreference = "Stop"

$file = Join-Path (Get-Location) "lib\online_songs_page.dart"

if (-not (Test-Path $file)) {
    throw "Hindi makita ang lib\online_songs_page.dart. Patakbuhin ang script mula sa project root folder."
}

$content = Get-Content -LiteralPath $file -Raw

$startMarker = "void showLyricsDetails(Map<String, dynamic> lyric) {"
$endMarker = "Future<void> openUltimateGuitarSearch()"

$startCount = ([regex]::Matches($content, [regex]::Escape($startMarker))).Count
$endCount = ([regex]::Matches($content, [regex]::Escape($endMarker))).Count

if ($startCount -ne 1) {
    throw "Inaasahan ang eksaktong isang showLyricsDetails() marker; nakita: $startCount. Walang binago sa file."
}
if ($endCount -ne 1) {
    throw "Inaasahan ang eksaktong isang openUltimateGuitarSearch() marker; nakita: $endCount. Walang binago sa file."
}

$start = $content.IndexOf($startMarker)
$end = $content.IndexOf($endMarker)

if ($end -le $start) {
    throw "Mali ang pagkakasunod ng function markers. Walang binago sa file."
}

$replacement = @'
void showLyricsDetails(Map<String, dynamic> lyric) {
    final match = findFretworkMatch(lyric);
    final chords =
        match == null ? <String>[] : getSongChords(match);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B1B1B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(22),
        ),
      ),
      builder: (sheetContext) {
        return LyricsDetailsSheet(
          lyric: lyric,
          lyrics: lyricsText(lyric),
          chords: chords,
          chordDatabase: chordDatabase,
          onAddSong: (editedLyrics) {
            addLyricsSong(
              lyric,
              match,
              chords,
              editedLyrics: editedLyrics,
            );
          },
        );
      },
    );
  }

  void addLyricsSong(
    Map<String, dynamic> lyric,
    Map<String, dynamic>? fretworkMatch,
    List<String> chords, {
    String? editedLyrics,
  }) {
    final title =
        (lyric['trackName'] ?? 'Unknown Song').toString();
    final artist =
        (lyric['artistName'] ?? 'Unknown Artist').toString();
    final lyrics = editedLyrics ?? lyricsText(lyric);
    final key = fretworkMatch?['key']?.toString() ?? 'C';

    widget.onAddSong(
      title,
      artist,
      'https://lrclib.net/',
      key,
      lyrics,
    );

    Navigator.pop(context);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$title added to My Songs.'),
        backgroundColor: Colors.green.shade700,
      ),
    );
  }

'@

$newContent = $content.Substring(0, $start) + $replacement + $content.Substring($end)

$backup = "$file.bak_before_lyrics_repair"
if (-not (Test-Path $backup)) {
    Copy-Item -LiteralPath $file -Destination $backup
}

Set-Content -LiteralPath $file -Value $newContent -Encoding UTF8

Write-Host "Naipasok ang targeted repair sa showLyricsDetails() at addLyricsSong()." -ForegroundColor Green
Write-Host "Backup: $backup"
Write-Host "Hindi pinalitan ang ibang bahagi ng online_songs_page.dart."

