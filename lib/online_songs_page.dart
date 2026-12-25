
import 'dart:convert';

import 'package:file_picker/file_picker.dart';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

class OnlineSongsPage extends StatefulWidget {
  final void Function(
    String title,
    String artist,
    String referenceUrl,
    String key,
    String chordsAndLyrics,
  ) onAddSong;

  const OnlineSongsPage({
    super.key,
    required this.onAddSong,
  });

  @override
  State<OnlineSongsPage> createState() => _OnlineSongsPageState();
}

class _OnlineSongsPageState extends State<OnlineSongsPage> {
  static const String songsUrl =
      'https://guitarfretwork.com/data/songs.json';

  static const String chordsUrl =
      'https://guitarfretwork.com/data/chords.json';

  static const String sourceUrl =
      'https://guitarfretwork.com/';

  final TextEditingController searchController =
      TextEditingController();

  List<Map<String, dynamic>> songs = [];
  Map<String, Map<String, dynamic>> chordDatabase = {};

  bool isLoading = true;
  String? errorMessage;
  String selectedDifficulty = 'All';

  // LRCLIB provides searchable lyrics; Fretwork remains the chord-diagram source.
  List<Map<String, dynamic>> lyricsResults = [];
  bool isSearchingLyrics = false;
  bool hasSearchedLyrics = false;
  String? lyricsError;

  final List<String> difficulties = [
    'All',
    'Easy',
    'Intermediate',
    'Advanced',
  ];

  @override
  void initState() {
    super.initState();
    loadCatalog();
  }

  List<dynamic> extractList(dynamic decoded, String key) {
    if (decoded is List) {
      return decoded;
    }

    if (decoded is Map && decoded[key] is List) {
      return decoded[key] as List;
    }

    return [];
  }

  Future<void> loadCatalog() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final responses = await Future.wait([
        http.get(Uri.parse(songsUrl)).timeout(
          const Duration(seconds: 25),
        ),
        http.get(Uri.parse(chordsUrl)).timeout(
          const Duration(seconds: 25),
        ),
      ]);

      if (responses[0].statusCode != 200) {
        throw Exception(
          'Songs download failed: ${responses[0].statusCode}',
        );
      }

      if (responses[1].statusCode != 200) {
        throw Exception(
          'Chords download failed: ${responses[1].statusCode}',
        );
      }

      final decodedSongs = jsonDecode(responses[0].body);
      final decodedChords = jsonDecode(responses[1].body);

      final songList = extractList(decodedSongs, 'songs');
      final chordList = extractList(decodedChords, 'chords');

      final loadedSongs = songList
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      final loadedChords = <String, Map<String, dynamic>>{};

      for (final item in chordList) {
        if (item is Map) {
          final chord = Map<String, dynamic>.from(item);
          final symbol = chord['symbol']?.toString() ?? '';

          if (symbol.isNotEmpty) {
            loadedChords[symbol] = chord;
          }
        }
      }

      if (!mounted) return;

      setState(() {
        songs = loadedSongs;
        chordDatabase = loadedChords;
        isLoading = false;

        if (songs.isEmpty) {
          errorMessage = 'No songs were found in the dataset.';
        }
      });
    } catch (e) {
      debugPrint('FRETWORK LOAD ERROR: $e');

      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage = 'Unable to load songs.\n$e';
      });
    }
  }

  Future<void> searchLyrics() async {
    final query = searchController.text.trim();

    if (query.isEmpty) {
      setState(() {
        lyricsResults = [];
        hasSearchedLyrics = false;
        lyricsError = null;
      });
      return;
    }

    setState(() {
      isSearchingLyrics = true;
      hasSearchedLyrics = true;
      lyricsError = null;
    });

    try {
      final uri = Uri.https(
        'lrclib.net',
        '/api/search',
        {'q': query},
      );

      final response = await http.get(
        uri,
        headers: const {
          // Browser clients may use X-User-Agent because User-Agent is restricted.
          'X-User-Agent': 'Chordmate/1.0 (https://github.com/cogjerome-cell/chordmate)',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 25));

      if (response.statusCode == 429) {
        final retryAfter = response.headers['retry-after'];
        throw Exception(
          retryAfter == null
              ? 'Too many searches. Please wait before trying again.'
              : 'Too many searches. Please try again after $retryAfter seconds.',
        );
      }

      if (response.statusCode != 200) {
        throw Exception('Lyrics search failed (${response.statusCode}).');
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! List) {
        throw const FormatException('Unexpected lyrics response.');
      }

      final results = decoded
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .where((item) =>
              (item['plainLyrics']?.toString().trim().isNotEmpty ?? false) ||
              (item['syncedLyrics']?.toString().trim().isNotEmpty ?? false))
          .toList();

      if (!mounted) return;
      setState(() {
        lyricsResults = results;
        isSearchingLyrics = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        lyricsResults = [];
        isSearchingLyrics = false;
        lyricsError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Map<String, dynamic>? findFretworkMatch(
    Map<String, dynamic> lyric,
  ) {
    final title = (lyric['trackName'] ?? '').toString().trim().toLowerCase();
    if (title.isEmpty) return null;

    for (final song in songs) {
      final fretworkTitle =
          (song['title'] ?? '').toString().trim().toLowerCase();
      if (fretworkTitle == title) return song;
    }
    return null;
  }

  String lyricsText(Map<String, dynamic> lyric) {
    final plain = lyric['plainLyrics']?.toString().trim() ?? '';
    if (plain.isNotEmpty) return plain;

    final synced = lyric['syncedLyrics']?.toString() ?? '';
    return synced.replaceAll(
      RegExp(r'\[\d{2}:\d{2}(?:\.\d{1,3})?\]\s*'),
      '',
    ).trim();
  }

  void showLyricsDetails(Map<String, dynamic> lyric) {
    final match = findFretworkMatch(lyric);
    final chords = match == null ? <String>[] : getSongChords(match);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B1B1B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return LyricsDetailsSheet(
          lyric: lyric,
          lyrics: lyricsText(lyric),
          chords: chords,
          chordDatabase: chordDatabase,
          onAddSong: () => addLyricsSong(lyric, match, chords),
        );
      },
    );
  }

  void addLyricsSong(
    Map<String, dynamic> lyric,
    Map<String, dynamic>? fretworkMatch,
    List<String> chords,
  ) {
    final title = (lyric['trackName'] ?? 'Unknown Song').toString();
    final artist = (lyric['artistName'] ?? 'Unknown Artist').toString();
    final lyrics = lyricsText(lyric);
    final key = fretworkMatch?['key']?.toString() ?? 'C';

    // Chords are included only as a separate available-chords list.
    // LRCLIB does not provide chord positions inside the lyrics.
    final savedText = chords.isEmpty
        ? lyrics
        : 'Available chords: ${chords.join('  ')}\n\n$lyrics';

    widget.onAddSong(
      title,
      artist,
      'https://lrclib.net/',
      key,
      savedText,
    );

    Navigator.pop(context);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$title lyrics added to My Songs.'),
        backgroundColor: Colors.green.shade700,
      ),
    );
  }

  Future<void> openUltimateGuitarSearch() async {
    final query = searchController.text.trim();
    if (query.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a song title or artist first.')),
      );
      return;
    }

    final uri = Uri.https(
      'www.ultimate-guitar.com',
      '/search.php',
      {
        'search_type': 'title',
        'value': query,
      },
    );

    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> importChordProFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pro', 'cho', 'crd', 'txt'],
        withData: true,
      );

      if (result == null || result.files.isEmpty) return;

      final file = result.files.single;
      final bytes = file.bytes;
      if (bytes == null) {
        throw Exception('Could not read the selected file. Try a text-based .pro or .cho file.');
      }

      final text = utf8.decode(bytes, allowMalformed: true);
      importChordProText(text, fallbackTitle: file.name.replaceAll(RegExp(r'\.[^.]+$'), ''));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ChordPro import failed: $e')),
      );
    }
  }

  Future<void> pasteChordProText() async {
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF242424),
        title: const Text('PASTE CHORDPRO'),
        content: SizedBox(
          width: double.maxFinite,
          child: TextField(
            controller: controller,
            minLines: 8,
            maxLines: 14,
            decoration: const InputDecoration(
              hintText: '{title: Amazing Grace}\\n{artist: Traditional}\\n\\n[C]Amazing [G]grace...',
              alignLabelWithHint: true,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('CANCEL'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('IMPORT'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (text != null && text.trim().isNotEmpty) {
      importChordProText(text);
    }
  }

  void importChordProText(String source, {String fallbackTitle = 'Imported Song'}) {
    var title = fallbackTitle.trim().isEmpty ? 'Imported Song' : fallbackTitle.trim();
    var artist = 'Unknown Artist';
    var key = 'C';
    final body = <String>[];

    for (final rawLine in source.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n')) {
      final directive = RegExp(r'^\s*\{\s*([a-zA-Z_]+)\s*:\s*(.*?)\s*\}\s*$').firstMatch(rawLine);
      if (directive != null) {
        final name = directive.group(1)!.toLowerCase();
        final value = directive.group(2)!.trim();
        if (name == 'title' && value.isNotEmpty) title = value;
        if (name == 'artist' && value.isNotEmpty) artist = value;
        if (name == 'key' && value.isNotEmpty) key = value;
        if (name == 'comment' || name == 'c') body.add(value);
        continue;
      }

      // Keep section labels; remove structural directives that are not lyrics.
      if (RegExp(r'^\s*\{\s*(start_of_chorus|end_of_chorus|soc|eoc|start_of_verse|end_of_verse|sov|eov|new_song|ns)\s*\}\s*$', caseSensitive: false).hasMatch(rawLine)) {
        final marker = rawLine.toLowerCase();
        if (marker.contains('start_of_chorus') || marker.contains('{soc')) {
          body.add('CHORUS');
        } else if (marker.contains('start_of_verse') || marker.contains('{sov')) {
          body.add('VERSE');
        }
        continue;
      }

      // Strip other metadata directives but leave inline [Chord] tags intact.
      if (RegExp(r'^\s*\{[^}]*\}\s*$').hasMatch(rawLine)) continue;
      body.add(rawLine);
    }

    final lyrics = body.join('\n').trim();
    if (lyrics.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No lyrics or chord lines were found in this ChordPro content.')),
      );
      return;
    }

    widget.onAddSong(
      title,
      artist,
      '',
      key,
      lyrics,
    );

  }

  List<Map<String, dynamic>> get filteredSongs {
    final query = searchController.text.trim().toLowerCase();

    return songs.where((song) {
      final title = song['title']?.toString().toLowerCase() ?? '';
      final key = song['key']?.toString().toLowerCase() ?? '';
      final tradition =
          song['tradition']?.toString().toLowerCase() ?? '';
      final difficulty =
          song['difficulty']?.toString().toLowerCase() ?? '';

      final rawChords = song['chords'];
      final chordText = rawChords is List
          ? rawChords.join(' ').toLowerCase()
          : '';

      final matchesSearch = query.isEmpty ||
          title.contains(query) ||
          key.contains(query) ||
          chordText.contains(query) ||
          tradition.contains(query);

      final matchesDifficulty =
          selectedDifficulty == 'All' ||
          difficulty == selectedDifficulty.toLowerCase();

      return matchesSearch && matchesDifficulty;
    }).toList();
  }

  List<String> getSongChords(Map<String, dynamic> song) {
    final raw = song['chords'];

    if (raw is! List) return [];

    return raw.map((item) => item.toString()).toList();
  }

  void addSong(Map<String, dynamic> song) {
    final title = song['title']?.toString() ?? 'Unknown Song';

    final key = song['key']?.toString() ?? 'C';
    final chords = getSongChords(song);
    final chordsAndLyrics = chords.isEmpty
        ? ''
        : 'Available chords:\\n${chords.join('  ')}';

    widget.onAddSong(
      title,
      'Traditional',
      sourceUrl,
      key,
      chordsAndLyrics,
    );

    Navigator.pop(context);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$title added to My Songs.'),
        backgroundColor: Colors.green.shade700,
      ),
    );
  }

  void showSongDetails(Map<String, dynamic> song) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B1B1B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(22),
        ),
      ),
      builder: (context) {
        return SongDetailsSheet(
          song: song,
          chordDatabase: chordDatabase,
          onAddSong: () => addSong(song),
        );
      },
    );
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF111111),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: searchController,
              style: const TextStyle(color: Colors.white),
              onChanged: (_) {
                setState(() {
                  lyricsResults = [];
                  hasSearchedLyrics = false;
                  lyricsError = null;
                });
              },
              onSubmitted: (_) => searchLyrics(),
              decoration: InputDecoration(
                hintText: 'Search song title or artist, then tap search...',
                hintStyle: const TextStyle(color: Colors.white54),
                prefixIcon: const Icon(
                  Icons.search,
                  color: Colors.orange,
                ),
                suffixIcon: IconButton(
                  tooltip: 'Search online lyrics',
                  icon: const Icon(Icons.search, color: Colors.orange),
                  onPressed: isSearchingLyrics ? null : searchLyrics,
                ),
                filled: true,
                fillColor: const Color(0xFF242424),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: openUltimateGuitarSearch,
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: const Text('ULTIMATE GUITAR SEARCH'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.orange,
                    side: const BorderSide(color: Colors.orange),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: importChordProFile,
                  icon: const Icon(Icons.upload_file, size: 18),
                  label: const Text('IMPORT .PRO / .CHO'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.orange,
                    side: const BorderSide(color: Colors.orange),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: pasteChordProText,
                  icon: const Icon(Icons.content_paste, size: 18),
                  label: const Text('PASTE CHORDPRO'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.orange,
                    side: const BorderSide(color: Colors.orange),
                  ),
                ),
              ],
            ),
          ),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: difficulties.map((difficulty) {
                final selected =
                    selectedDifficulty == difficulty;

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(difficulty),
                    selected: selected,
                    selectedColor: Colors.orange,
                    backgroundColor: const Color(0xFF242424),
                    labelStyle: TextStyle(
                      color: selected ? Colors.black : Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                    onSelected: (_) {
                      setState(() {
                        selectedDifficulty = difficulty;
                      });
                    },
                  ),
                );
              }).toList(),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'ONLINE LYRICS + CHORD LIBRARY',
                    style: TextStyle(
                      color: Colors.orange,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: isLoading ? null : loadCatalog,
                  icon: const Icon(
                    Icons.refresh,
                    color: Colors.orange,
                  ),
                  tooltip: 'Refresh songs',
                ),
              ],
            ),
          ),

          Expanded(
            child: isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Colors.orange),
                  )
                : ListView(
                        padding: const EdgeInsets.only(bottom: 12),
                        children: [
                          if (errorMessage != null)
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  const Icon(Icons.cloud_off, color: Colors.orange),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Fretwork chord library unavailable: $errorMessage',
                                      style: const TextStyle(color: Colors.white70),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: loadCatalog,
                                    child: const Text('RETRY'),
                                  ),
                                ],
                              ),
                            ),
                          if (isSearchingLyrics)
                            const Padding(
                              padding: EdgeInsets.all(18),
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: Colors.orange,
                                ),
                              ),
                            ),
                          if (lyricsError != null)
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Text(
                                lyricsError!,
                                style: const TextStyle(color: Colors.orange),
                              ),
                            ),
                          if (hasSearchedLyrics && !isSearchingLyrics)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                              child: Text(
                                'ONLINE LYRICS RESULTS (${lyricsResults.length})',
                                style: const TextStyle(
                                  color: Colors.orange,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          if (hasSearchedLyrics &&
                              !isSearchingLyrics &&
                              lyricsResults.isEmpty &&
                              lyricsError == null)
                            const Padding(
                              padding: EdgeInsets.all(16),
                              child: Text(
                                'No lyrics found for this search. Try adding the artist name.',
                                style: TextStyle(color: Colors.white60),
                              ),
                            ),
                          ...lyricsResults.map((lyric) {
                            final title =
                                lyric['trackName']?.toString() ?? 'Unknown title';
                            final artist =
                                lyric['artistName']?.toString() ?? 'Unknown artist';
                            final hasLyrics = lyricsText(lyric).isNotEmpty;
                            final match = findFretworkMatch(lyric);
                            final chords = match == null
                                ? <String>[]
                                : getSongChords(match);

                            return Card(
                              color: const Color(0xFF242424),
                              margin: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              child: ListTile(
                                leading: const CircleAvatar(
                                  backgroundColor: Colors.orange,
                                  child: Icon(
                                    Icons.lyrics,
                                    color: Colors.black,
                                  ),
                                ),
                                title: Text(
                                  title,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Text(
                                  '$artist\n'
                                  '${hasLyrics ? 'Lyrics available' : 'No lyrics text'}'
                                  '${chords.isNotEmpty ? '  •  Chords: ${chords.join(', ')}' : '  •  No matching Fretwork chord set'}',
                                  style: const TextStyle(
                                    color: Colors.white60,
                                    height: 1.5,
                                  ),
                                ),
                                isThreeLine: true,
                                trailing: const Icon(
                                  Icons.chevron_right,
                                  color: Colors.orange,
                                ),
                                onTap: () => showLyricsDetails(lyric),
                              ),
                            );
                          }),
                          const Padding(
                            padding: EdgeInsets.fromLTRB(16, 18, 16, 8),
                            child: Text(
                              'FRETWORK CHORD LIBRARY',
                              style: TextStyle(
                                color: Colors.orange,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          if (filteredSongs.isEmpty)
                            const Padding(
                              padding: EdgeInsets.all(16),
                              child: Text(
                                'No matching Fretwork chord sets. Search above for lyrics, or try another title.',
                                style: TextStyle(color: Colors.white60),
                              ),
                            ),
                          ...filteredSongs.map((song) {
                            final chords = getSongChords(song);

                            return Card(
                              color: const Color(0xFF242424),
                              margin: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.all(14),
                                leading: const CircleAvatar(
                                  backgroundColor: Colors.orange,
                                  child: Icon(
                                    Icons.music_note,
                                    color: Colors.black,
                                  ),
                                ),
                                title: Text(
                                  song['title']?.toString() ?? '',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    'Key: ${song['key'] ?? 'N/A'}'
                                    '  •  ${song['time_signature'] ?? 'N/A'}'
                                    '\nDifficulty: ${song['difficulty'] ?? 'N/A'}'
                                    '\nChords: ${chords.join(', ')}',
                                    style: const TextStyle(
                                      color: Colors.white60,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                                trailing: const Icon(
                                  Icons.chevron_right,
                                  color: Colors.orange,
                                ),
                                onTap: () => showSongDetails(song),
                              ),
                            );
                          }),
                        ],
                      ),
          ),

          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'Song and chord data: Fretwork Open Guitar Dataset',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white38,
                fontSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SongDetailsSheet extends StatelessWidget {
  final Map<String, dynamic> song;
  final Map<String, Map<String, dynamic>> chordDatabase;
  final VoidCallback onAddSong;

  const SongDetailsSheet({
    super.key,
    required this.song,
    required this.chordDatabase,
    required this.onAddSong,
  });

  @override
  Widget build(BuildContext context) {
    final rawChords = song['chords'];
    final chords = rawChords is List
        ? rawChords.map((e) => e.toString()).toList()
        : <String>[];

    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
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
                song['title']?.toString() ?? '',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 12),

              Text(
                'Key: ${song['key'] ?? 'N/A'}\n'
                'Time Signature: ${song['time_signature'] ?? 'N/A'}\n'
                'Difficulty: ${song['difficulty'] ?? 'N/A'}',
                style: const TextStyle(
                  color: Colors.white70,
                  height: 1.7,
                ),
              ),

              const Divider(
                color: Colors.white24,
                height: 32,
              ),

              const Text(
                'AVAILABLE CHORDS',
                style: TextStyle(
                  color: Colors.orange,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),

              const SizedBox(height: 12),

              if (chords.isEmpty)
                const Text(
                  'No chord list available.',
                  style: TextStyle(color: Colors.white60),
                ),

              ...chords.map((symbol) {
                final chord = chordDatabase[symbol];

                return Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        symbol,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      if (chord == null)
                        const Text(
                          'Chord diagram not available.',
                          style: TextStyle(color: Colors.white54),
                        )
                      else ...[
                        Text(
                          chord['quality_name']?.toString() ?? '',
                          style: const TextStyle(
                            color: Colors.white54,
                          ),
                        ),

                        const SizedBox(height: 10),

                        if (chord['shapes'] is List)
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: (chord['shapes'] as List)
                                .whereType<Map>()
                                .map((shape) {
                              return ChordShapeCard(
                                chordName: symbol,
                                shape: Map<String, dynamic>.from(
                                  shape,
                                ),
                              );
                            }).toList(),
                          ),
                      ],
                    ],
                  ),
                );
              }),

              const SizedBox(height: 20),

              ElevatedButton.icon(
                onPressed: onAddSong,
                icon: const Icon(Icons.library_add),
                label: const Text('ADD TO MY SONGS'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.all(15),
                ),
              ),

              const SizedBox(height: 20),

              const Text(
                'Source: Fretwork Open Guitar Dataset',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white38,
                  fontSize: 11,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class LyricsDetailsSheet extends StatelessWidget {
  final Map<String, dynamic> lyric;
  final String lyrics;
  final List<String> chords;
  final Map<String, Map<String, dynamic>> chordDatabase;
  final VoidCallback onAddSong;

  const LyricsDetailsSheet({
    super.key,
    required this.lyric,
    required this.lyrics,
    required this.chords,
    required this.chordDatabase,
    required this.onAddSong,
  });

  @override
  Widget build(BuildContext context) {
    final title = lyric['trackName']?.toString() ?? 'Unknown title';
    final artist = lyric['artistName']?.toString() ?? 'Unknown artist';

    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.88,
        minChildSize: 0.55,
        maxChildSize: 0.96,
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
                'AVAILABLE CHORDS',
                style: TextStyle(
                  color: Colors.orange,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 8),
              if (chords.isEmpty)
                const Text(
                  'No matching chord arrangement was found in the Fretwork library. The lyrics below do not contain chord placements.',
                  style: TextStyle(color: Colors.white60, height: 1.5),
                )
              else
                Text(
                  chords.join('   •   '),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    height: 1.6,
                  ),
                ),
              if (chords.isNotEmpty) ...[
                const SizedBox(height: 12),
                ...chords.map((symbol) {
                  final chord = chordDatabase[symbol];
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
                'LYRICS',
                style: TextStyle(
                  color: Colors.orange,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 10),
              SelectableText(
                lyrics.isEmpty ? 'Lyrics are not available for this result.' : lyrics,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  height: 1.7,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: lyrics.isEmpty ? null : onAddSong,
                icon: const Icon(Icons.library_add),
                label: const Text('ADD LYRICS TO MY SONGS'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.all(15),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Lyrics source: LRCLIB. Chord diagrams, when available, are from the Fretwork Open Guitar Dataset. LRCLIB does not provide chord placements.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white38, fontSize: 10, height: 1.5),
              ),
            ],
          );
        },
      ),
    );
  }
}

class ChordShapeCard extends StatelessWidget {
  final String chordName;
  final Map<String, dynamic> shape;

  const ChordShapeCard({
    super.key,
    required this.chordName,
    required this.shape,
  });

  @override
  Widget build(BuildContext context) {
    final rawFrets = shape['frets'];
    final frets = rawFrets is List
        ? rawFrets
        : <dynamic>[];

    final position = shape['position']?.toString() ?? '';

    return Container(
      width: 155,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF292929),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        children: [
          Text(
            position,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 10,
            ),
          ),

          const SizedBox(height: 8),

          SizedBox(
            width: 125,
            height: 145,
            child: CustomPaint(
              painter: ChordDiagramPainter(
                frets: frets,
                barre: shape['barre'] == true,
              ),
            ),
          ),

          Text(
            shape['fret_string']?.toString() ?? '',
            style: const TextStyle(
              color: Colors.orange,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class ChordDiagramPainter extends CustomPainter {
  final List<dynamic> frets;
  final bool barre;

  ChordDiagramPainter({
    required this.frets,
    required this.barre,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (frets.length != 6) return;

    final paint = Paint()
      ..color = Colors.white70
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    final left = 12.0;
    final right = size.width - 12;
    final top = 28.0;
    final bottom = size.height - 12;

    final stringGap = (right - left) / 5;
    final fretGap = (bottom - top) / 4;

    final numericFrets = frets
        .whereType<num>()
        .map((e) => e.toInt())
        .where((e) => e > 0)
        .toList();

    final lowestFret = numericFrets.isEmpty
        ? 1
        : numericFrets.reduce((a, b) => a < b ? a : b);

    final startFret = lowestFret > 4
        ? lowestFret - 1
        : 1;

    final textStyle = const TextStyle(
      color: Colors.white70,
      fontSize: 10,
      fontWeight: FontWeight.bold,
    );

    void drawLabel(String label, double x, double y) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout();

      painter.paint(
        canvas,
        Offset(x - painter.width / 2, y),
      );
    }

    // Six guitar strings.
    for (int i = 0; i < 6; i++) {
      final x = left + (i * stringGap);

      canvas.drawLine(
        Offset(x, top),
        Offset(x, bottom),
        paint,
      );
    }

    // Five horizontal fret lines.
    for (int i = 0; i <= 4; i++) {
      final y = top + (i * fretGap);

      canvas.drawLine(
        Offset(left, y),
        Offset(right, y),
        paint,
      );
    }

    if (startFret > 1) {
      drawLabel(
        '$startFret',
        4,
        top + 2,
      );
    }

    final dotPaint = Paint()
      ..color = Colors.orange
      ..style = PaintingStyle.fill;

    for (int i = 0; i < 6; i++) {
      final x = left + (i * stringGap);
      final fretValue = frets[i];

      if (fretValue == null) {
        drawLabel('X', x, 4);
        continue;
      }

      if (fretValue is! num) continue;

      final fret = fretValue.toInt();

      if (fret == 0) {
        drawLabel('O', x, 4);
        continue;
      }

      final row = fret - startFret;

      if (row < 0 || row >= 4) continue;

      final y = top + (row * fretGap) + (fretGap / 2);

      canvas.drawCircle(
        Offset(x, y),
        5,
        dotPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant ChordDiagramPainter oldDelegate) {
    return true;
  }
}
