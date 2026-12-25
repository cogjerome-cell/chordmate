$ErrorActionPreference = "Stop"

$file = Join-Path (Get-Location) "lib\online_songs_page.dart"
if (-not (Test-Path -LiteralPath $file)) {
    throw "Hindi makita ang lib\online_songs_page.dart. Patakbuhin ito mula sa Chordmate project root."
}

$content = Get-Content -LiteralPath $file -Raw
$startMarker = "class LyricsDetailsSheet extends StatelessWidget {"
$endMarker = "class ChordShapeCard extends StatelessWidget {"

if (([regex]::Matches($content, [regex]::Escape($startMarker))).Count -ne 1) {
    throw "Hindi natagpuan ang eksaktong isang LyricsDetailsSheet marker. Walang binago."
}
if (([regex]::Matches($content, [regex]::Escape($endMarker))).Count -ne 1) {
    throw "Hindi natagpuan ang eksaktong isang ChordShapeCard marker. Walang binago."
}

$start = $content.IndexOf($startMarker)
$end = $content.IndexOf($endMarker)
if ($end -le $start) {
    throw "Mali ang pagkakasunod ng class markers. Walang binago."
}

$replacement = @'
class LyricsDetailsSheet extends StatefulWidget {
  final Map<String, dynamic> lyric;
  final String lyrics;
  final List<String> chords;
  final Map<String, Map<String, dynamic>> chordDatabase;
  final ValueChanged<String> onAddSong;

  const LyricsDetailsSheet({
    super.key,
    required this.lyric,
    required this.lyrics,
    required this.chords,
    required this.chordDatabase,
    required this.onAddSong,
  });

  @override
  State<LyricsDetailsSheet> createState() => _LyricsDetailsSheetState();
}

class _LyricsDetailsSheetState extends State<LyricsDetailsSheet> {
  late final TextEditingController lyricsController;

  @override
  void initState() {
    super.initState();
    lyricsController = TextEditingController(text: widget.lyrics);
  }

  @override
  void dispose() {
    lyricsController.dispose();
    super.dispose();
  }

  void insertChord(String chord) {
    final text = lyricsController.text;
    final selection = lyricsController.selection;

    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;

    final updated = text.replaceRange(start, end, '[$chord]');
    final cursor = start + chord.length + 2;

    lyricsController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.lyric['trackName']?.toString() ?? 'Unknown title';
    final artist = widget.lyric['artistName']?.toString() ?? 'Unknown artist';

    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.90,
        minChildSize: 0.55,
        maxChildSize: 0.97,
        builder: (context, scrollController) {
          return ListView(
            controller: scrollController,
            padding: const EdgeInsets.all(20),
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white30,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                artist,
                style: const TextStyle(color: Colors.white70),
              ),
              const Divider(color: Colors.white24, height: 30),
              const Text(
                'AVAILABLE CHORDS — TAP TO INSERT',
                style: TextStyle(
                  color: Colors.orange,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 10),
              if (widget.chords.isEmpty)
                const Text(
                  'Walang matching Fretwork chord list. Maaari ka pa ring mag-type ng ChordPro tags, halimbawa [C] o [G].',
                  style: TextStyle(color: Colors.white60, height: 1.5),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: widget.chords.map((chord) {
                    return ActionChip(
                      label: Text(
                        chord,
                        style: const TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      backgroundColor: Colors.orange,
                      onPressed: () => insertChord(chord),
                    );
                  }).toList(),
                ),
              if (widget.chords.isNotEmpty) ...[
                const SizedBox(height: 14),
                ...widget.chords.map((symbol) {
                  final chord = widget.chordDatabase[symbol];
                  if (chord == null || chord['shapes'] is! List) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        '$symbol — diagram not available',
                        style: const TextStyle(color: Colors.white54),
                      ),
                    );
                  }

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: (chord['shapes'] as List)
                          .whereType<Map>()
                          .map(
                            (shape) => ChordShapeCard(
                              chordName: symbol,
                              shape: Map<String, dynamic>.from(shape),
                            ),
                          )
                          .toList(),
                    ),
                  );
                }),
              ],
              const Divider(color: Colors.white24, height: 30),
              const Text(
                'EDIT LYRICS + CHORD POSITIONS',
                style: TextStyle(
                  color: Colors.orange,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'I-tap ang lyrics kung saan dapat ilagay ang chord, pagkatapos i-tap ang chord button sa itaas. Halimbawa: [C]Amazing [G]grace.',
                style: TextStyle(color: Colors.white60, height: 1.5),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: lyricsController,
                keyboardType: TextInputType.multiline,
                minLines: 10,
                maxLines: null,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  height: 1.7,
                  fontFamily: 'monospace',
                ),
                decoration: InputDecoration(
                  hintText: 'Ilagay ang lyrics at chord tags dito...',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: const Color(0xFF292929),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.white24),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.white24),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.orange),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: lyricsController.text.trim().isEmpty
                    ? null
                    : () => widget.onAddSong(lyricsController.text),
                icon: const Icon(Icons.library_add),
                label: const Text('SAVE CHORDS + LYRICS TO MY SONGS'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.all(15),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Lyrics source: LRCLIB. Chord diagrams, when available, are from the Fretwork Open Guitar Dataset. Chord placements are added by editing the lyrics above.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white38,
                  fontSize: 10,
                  height: 1.5,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

'@

$newContent = $content.Substring(0, $start) + $replacement + $content.Substring($end)

$backup = "$file.bak_before_chord_editor"
if (-not (Test-Path -LiteralPath $backup)) {
    Copy-Item -LiteralPath $file -Destination $backup
}

Set-Content -LiteralPath $file -Value $newContent -Encoding UTF8

Write-Host "Na-update ang LyricsDetailsSheet: editable lyrics, chord insertion buttons, at ChordPro save callback." -ForegroundColor Green
Write-Host "Backup: $backup"
Write-Host "Hindi binago ang ibang bahagi ng online_songs_page.dart."
