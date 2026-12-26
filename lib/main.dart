import 'package:flutter/foundation.dart' show kIsWeb;
import 'audio_mixer_page.dart';
import 'online_songs_page.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'click_stub.dart' if (dart.library.js_interop) 'click_web.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:record/record.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as path;

const Color black = Color(0xFF000000);
const Color cardBlack = Color(0xFF141414);
const Color skyBlue = Color(0xFF4FC3F7);
const Color mutedWhite = Colors.white54;

// Built-in songs are bundled with the app and are available offline.
Future<List<Song>> loadBuiltInSongs() async {
  final raw = await rootBundle.loadString('assets/songs/built_in_songs.json');
  final decoded = jsonDecode(raw.replaceFirst('\uFEFF', ''));
  if (decoded is! List) {
    throw const FormatException('Built-in song data must be a JSON list.');
  }
  return decoded
      .whereType<Map>()
      .map((item) => Song.fromJson(Map<String, dynamic>.from(item)))
      .map((song) => Song(
            title: song.title,
            artist: song.artist,
            key: song.key,
            lyrics: song.lyrics,
            referenceUrl: song.referenceUrl,
            favorite: song.favorite,
            isUserAdded: false,
          ))
      .toList();
}
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ChordmateApp());
}

Widget createdByFooter() {
  return Container(
    width: double.infinity,
    color: black,
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: const SafeArea(
      top: false,
      child: Text(
        'Created by Jerome Carolino',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Colors.white,
          fontSize: 8,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
        ),
      ),
    ),
  );
}

// ==================================================
// APP
// ==================================================

class ChordmateApp extends StatelessWidget {
  const ChordmateApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chordmate',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: black,
        colorScheme: const ColorScheme.dark(
          primary: skyBlue,
          secondary: skyBlue,
          surface: cardBlack,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: black,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: cardBlack,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      home: const HomePage(),
    );
  }
}

// ==================================================
// SONG MODEL
// ==================================================

class Song {
  String title;
  String artist;
  String key;
  String lyrics;
  String referenceUrl;
  bool favorite;
  bool isUserAdded;

  Song({
    required this.title,
    required this.artist,
    required this.key,
    required this.lyrics,
    this.referenceUrl = '',
    this.favorite = false,
    this.isUserAdded = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'artist': artist,
      'key': key,
      'lyrics': lyrics,
      'referenceUrl': referenceUrl,
      'favorite': favorite,
      'isUserAdded': isUserAdded,
    };
  }

  Map<String, Object?> toDatabaseMap() {
    return {
      'title': title,
      'artist': artist,
      'song_key': key,
      'lyrics': lyrics,
      'reference_url': referenceUrl,
      'favorite': favorite ? 1 : 0,
      'is_user_added': isUserAdded ? 1 : 0,
    };
  }

  factory Song.fromDatabaseMap(Map<String, Object?> row) {
    return Song(
      title: (row['title'] ?? '').toString(),
      artist: (row['artist'] ?? '').toString(),
      key: normalizeKey((row['song_key'] ?? 'C').toString()),
      lyrics: (row['lyrics'] ?? '').toString(),
      referenceUrl: (row['reference_url'] ?? '').toString(),
      favorite: row['favorite'] == 1,
      isUserAdded: row['is_user_added'] == 1,
    );
  }

  factory Song.fromJson(Map<String, dynamic> json) {
    return Song(
      title: (json['title'] ?? '').toString(),
      artist: (json['artist'] ?? '').toString(),
      key: normalizeKey((json['key'] ?? 'C').toString()),
      lyrics: (json['lyrics'] ?? '').toString(),
      referenceUrl: (json['referenceUrl'] ?? '').toString(),
      favorite: json['favorite'] == true,
      isUserAdded: json['isUserAdded'] == true,
    );
  }
}

// ==================================================
// LOCAL SQLITE DATABASE
// ==================================================

class SongDatabase {
  SongDatabase._();

  static final SongDatabase instance = SongDatabase._();
  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;

    final databaseFolder = await getDatabasesPath();
    final databasePath = path.join(databaseFolder, 'chordmate.db');

    _database = await openDatabase(
      databasePath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE songs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            artist TEXT NOT NULL DEFAULT '',
            song_key TEXT NOT NULL DEFAULT 'C',
            lyrics TEXT NOT NULL DEFAULT '',
            reference_url TEXT NOT NULL DEFAULT '',
            favorite INTEGER NOT NULL DEFAULT 0,
            is_user_added INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await db.execute('''
          CREATE UNIQUE INDEX songs_title_artist_unique
          ON songs(title COLLATE NOCASE, artist COLLATE NOCASE)
        ''');

        await db.execute('''
          CREATE TABLE app_meta (
            meta_key TEXT PRIMARY KEY,
            meta_value TEXT NOT NULL
          )
        ''');
      },
    );

    return _database!;
  }

  Future<bool> hasCompletedLegacyMigration() async {
    final db = await database;

    final rows = await db.query(
      'app_meta',
      columns: ['meta_value'],
      where: 'meta_key = ?',
      whereArgs: ['legacy_migration_v1'],
      limit: 1,
    );

    return rows.isNotEmpty && rows.first['meta_value'] == 'done';
  }

  Future<void> markLegacyMigrationComplete() async {
    final db = await database;

    await db.insert(
      'app_meta',
      {
        'meta_key': 'legacy_migration_v1',
        'meta_value': 'done',
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Song>> getAllSongs() async {
    final db = await database;

    final rows = await db.query(
      'songs',
      orderBy: 'title COLLATE NOCASE ASC',
    );

    return rows.map(Song.fromDatabaseMap).toList();
  }

  Future<void> replaceAllSongs(List<Song> songs) async {
    final db = await database;

    await db.transaction((txn) async {
      await txn.delete('songs');

      final batch = txn.batch();

      for (final song in songs) {
        batch.insert(
          'songs',
          song.toDatabaseMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      await batch.commit(noResult: true);
    });
  }
}

// ==================================================
// HOME PAGE
// ==================================================

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final List<Song> songs = [];

  final TextEditingController searchController =
      TextEditingController();

  int selectedTab = 0;
  String searchText = '';
  bool loading = true;

  @override
  void initState() {
    super.initState();
    loadSongs();
  }
  
Future<void> loadSongs() async {
  try {
    if (kIsWeb) {
      // WEB STORAGE
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList('chordmate_songs');

      final webSongs = <Song>[];

      if (saved != null) {
        for (final item in saved) {
          try {
            final decoded = jsonDecode(item);

            if (decoded is Map) {
              webSongs.add(
                Song.fromJson(
                  Map<String, dynamic>.from(decoded),
                ),
              );
            }
          } catch (e) {
            debugPrint('Skipped invalid web song: $e');
          }
        }
      }


      songs
        ..clear()
        ..addAll(webSongs);

      await prefs.setStringList(
        'chordmate_songs',
        webSongs.map((song) => jsonEncode(song.toJson())).toList(),
      );
    } else {
      // NATIVE STORAGE: SQLite
      final database = SongDatabase.instance;
      final migrationDone =
          await database.hasCompletedLegacyMigration();

      if (!migrationDone) {
        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getStringList('chordmate_songs');
        final migratedSongs = <Song>[];

        if (saved != null) {
          for (final item in saved) {
            try {
              final decoded = jsonDecode(item);

              if (decoded is Map) {
                migratedSongs.add(
                  Song.fromJson(
                    Map<String, dynamic>.from(decoded),
                  ),
                );
              }
            } catch (e) {
              debugPrint('Skipped invalid legacy song: $e');
            }
          }
        }


        await database.replaceAllSongs(migratedSongs);
        await database.markLegacyMigrationComplete();
      }

      songs
        ..clear()
        ..addAll(await database.getAllSongs());
    }

    // Merge bundled songs without deleting or overwriting existing songs.
    final builtIns = await loadBuiltInSongs();
    for (final builtIn in builtIns) {
      final i = songs.indexWhere((song) =>
          song.title.trim().toLowerCase() == builtIn.title.trim().toLowerCase() &&
          song.artist.trim().toLowerCase() == builtIn.artist.trim().toLowerCase());
      if (i == -1) {
        songs.add(builtIn);
      } else if (!songs[i].isUserAdded) {
        builtIn.favorite = songs[i].favorite;
        songs[i] = builtIn;
      }
    }

    // Persist the merged list so built-in favorites are stored with user songs.
    await saveSongs();
  } catch (e) {
    debugPrint('Error loading songs: $e');
  }

  if (mounted) {
    setState(() => loading = false);
  }
}
Future<void> saveSongs() async {
  if (kIsWeb) {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setStringList(
      'chordmate_songs',
      songs.map((song) => jsonEncode(song.toJson())).toList(),
    );
  } else {
    await SongDatabase.instance.replaceAllSongs(songs);
  }
}

  // Add a song selected from the Online tab.
  Future<void> addOnlineSong(
    String title,
    String artist,
    String referenceUrl,
    String key,
    String chordsAndLyrics,
  ) async {
    final cleanTitle = title.trim();
    final cleanArtist = artist.trim();
    final cleanContent = chordsAndLyrics.trim();

    if (cleanTitle.isEmpty || cleanContent.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cannot add this song because its lyrics/content are empty.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final existingIndex = songs.indexWhere((song) {
      final sameTitle = song.title.trim().toLowerCase() ==
          cleanTitle.toLowerCase();
      final sameArtist = song.artist.trim().toLowerCase() ==
          cleanArtist.toLowerCase();
      // Older Fretwork entries used the placeholder artist "Traditional".
      // Match an empty placeholder by title so it can be repaired.
      return sameTitle && (sameArtist || song.lyrics.trim().isEmpty);
    });

    if (existingIndex >= 0) {
      final existing = songs[existingIndex];

      // Replace an older empty placeholder instead of blocking the repaired song
      // as a duplicate. Preserve the user's favorite state.
      if (existing.lyrics.trim().isEmpty) {
        setState(() {
          existing.artist = cleanArtist;
          existing.key = normalizeKey(key);
          existing.lyrics = cleanContent;
          existing.referenceUrl = referenceUrl;
          existing.isUserAdded = true;
          selectedTab = 1;
        });

        await saveSongs();
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$cleanTitle updated with lyrics!'),
            backgroundColor: Colors.green,
          ),
        );
        return;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This song is already in your library.'),
          backgroundColor: skyBlue,
        ),
      );
      return;
    }

    final newSong = Song(
      title: cleanTitle,
      artist: cleanArtist,
      key: normalizeKey(key),
      lyrics: cleanContent,
      referenceUrl: referenceUrl,
      isUserAdded: true,
    );

    setState(() {
      songs.add(newSong);
      selectedTab = 1;
    });

    await saveSongs();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$cleanTitle added to My Songs!'),
        backgroundColor: Colors.green,
      ),
    );
  }

  List<Song> get displayedSongs {
    List<Song> result = List.from(songs);

    if (selectedTab == 0) {
      result = result.where((song) => !song.isUserAdded).toList();
    }

    if (selectedTab == 1) {
      result = result.where((song) => song.isUserAdded).toList();
    }

    if (selectedTab == 2) {
      result = result.where((song) => song.favorite).toList();
    }

    if (searchText.isNotEmpty) {
      final query = searchText.toLowerCase();

      result = result.where((song) {
        return song.title.toLowerCase().contains(query) ||
            song.artist.toLowerCase().contains(query);
      }).toList();
    }

    return result;
  }

  // ==================================================
  // IMPORT SONGS
  // ==================================================

  Future<void> importSongs() async {
    final controller = TextEditingController();

    final jsonText = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: cardBlack,
          title: const Text('IMPORT SONGS'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: TextField(
                controller: controller,
                maxLines: 12,
                decoration: const InputDecoration(
                  hintText: 'Paste JSON song list here...',
                  alignLabelWithHint: true,
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('CANCEL'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: skyBlue,
                foregroundColor: black,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, controller.text);
              },
              child: const Text('IMPORT'),
            ),
          ],
        );
      },
    );

    if (jsonText == null || jsonText.trim().isEmpty) {
      controller.dispose();
      return;
    }

    try {
      final decoded = jsonDecode(jsonText);

      if (decoded is! List) {
        throw const FormatException(
          'JSON must contain a list of songs.',
        );
      }

      int added = 0;
      int skipped = 0;

      for (final item in decoded) {
        if (item is! Map) continue;

        final data = Map<String, dynamic>.from(item);
        final title = (data['title'] ?? '').toString().trim();

        if (title.isEmpty) continue;

        data['isUserAdded'] = true;
        final song = Song.fromJson(data);

        final exists = songs.any((existing) {
          return existing.title.toLowerCase() ==
                  song.title.toLowerCase() &&
              existing.artist.toLowerCase() ==
                  song.artist.toLowerCase();
        });

        if (!exists) {
          songs.add(song);
          added++;
        } else {
          skipped++;
        }
      }

      await saveSongs();

      if (mounted) {
        setState(() {
          selectedTab = 0;
          searchText = '';
          searchController.clear();
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '$added songs imported. $skipped duplicates skipped.',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Import failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }

    controller.dispose();
  }

  // ==================================================
  // EXPORT ALL SONGS
  // ==================================================

  Future<void> exportSongs() async {
    final exportData = songs.map((song) => song.toJson()).toList();

    final jsonText = const JsonEncoder.withIndent(
      '  ',
    ).convert(exportData);

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: cardBlack,
          title: const Text('EXPORT ALL SONGS'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: SelectableText(
                jsonText,
                style: const TextStyle(
                  fontSize: 11,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('CLOSE'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: skyBlue,
                foregroundColor: black,
              ),
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: jsonText),
                );

                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'All songs copied successfully!',
                      ),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              },
              icon: const Icon(Icons.copy),
              label: const Text('COPY ALL'),
            ),
          ],
        );
      },
    );
  }

  // ==================================================
  // ADD AND EDIT SONG
  // ==================================================

  Future<void> addSong({Song? existing}) async {
    final titleController =
        TextEditingController(text: existing?.title ?? '');
    final artistController =
        TextEditingController(text: existing?.artist ?? '');
    final keyController =
        TextEditingController(text: existing?.key ?? 'C');
    final lyricsController =
        TextEditingController(text: existing?.lyrics ?? '');
    final urlController =
        TextEditingController(text: existing?.referenceUrl ?? '');

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: cardBlack,
          title: Text(existing == null ? 'Add Song' : 'Edit Song'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Song Title',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: artistController,
                  decoration: const InputDecoration(
                    labelText: 'Artist',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: keyController,
                  decoration: const InputDecoration(
                    labelText: 'Original Key',
                    hintText: 'Example: G, A, Bb',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: lyricsController,
                  maxLines: 7,
                  decoration: const InputDecoration(
                    labelText: 'Chords and Lyrics',
                    hintText: '[G]Amazing [D]grace...',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: urlController,
                  decoration: const InputDecoration(
                    labelText: 'Reference URL (optional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('CANCEL'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: skyBlue,
                foregroundColor: black,
              ),
              onPressed: () async {
                if (titleController.text.trim().isEmpty) return;

                final newKey =
                    normalizeKey(keyController.text.trim());

                setState(() {
                  if (existing == null) {
                    songs.add(
                      Song(
                        title: titleController.text.trim(),
                        artist: artistController.text.trim(),
                        key: newKey,
                        lyrics: lyricsController.text,
                        referenceUrl: urlController.text.trim(),
                        isUserAdded: true,
                      ),
                    );
                  } else {
                    existing.title = titleController.text.trim();
                    existing.artist = artistController.text.trim();
                    existing.key = newKey;
                    existing.lyrics = lyricsController.text;
                    existing.referenceUrl =
                        urlController.text.trim();
                  }
                });

                await saveSongs();

                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
              },
              child: const Text('SAVE'),
            ),
          ],
        );
      },
    );

    titleController.dispose();
    artistController.dispose();
    keyController.dispose();
    lyricsController.dispose();
    urlController.dispose();
  }

  Future<void> toggleFavorite(Song song) async {
    setState(() {
      song.favorite = !song.favorite;
    });

    await saveSongs();
  }

  Future<void> deleteSong(Song song) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: cardBlack,
        title: const Text('Delete Song?'),
        content: Text('Delete "${song.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'DELETE',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      setState(() => songs.remove(song));
      await saveSongs();
    }
  }

  
void openTuner() {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => const TunerPage(),
    ),
  );
}

void openAudioMixer() {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => const AudioMixerPage(),
    ),
  );
}


  Widget tabButton(String label, int index) {
    final selected = selectedTab == index;

    return Expanded(
      child: InkWell(
        onTap: () => setState(() => selectedTab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? skyBlue : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? skyBlue : mutedWhite,
              fontWeight:
                  selected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  Widget buildArtistList() {
    final groups = <String, List<Song>>{};
    for (final song in displayedSongs) {
      final name = song.artist.trim().isEmpty ? 'Unknown' : song.artist.trim();
      groups.putIfAbsent(name, () => []).add(song);
    }
    final names = groups.keys.toList()..sort();
    return ListView(children: [
      for (final name in names)
        ExpansionTile(
          leading: const Icon(Icons.person, color: skyBlue),
          title: Text('$name (${groups[name]!.length})'),
          children: [
            for (final song in groups[name]!)
              ListTile(
                title: Text(song.title),
                trailing: Text(song.key),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SongPage(song: song, onSave: saveSongs),
                  ),
                ),
              ),
          ],
        ),
    ]);
  }

  Widget buildSongList() {
    if (displayedSongs.isEmpty) {
      return const Center(
        child: Text(
          'No songs found.',
          style: TextStyle(color: mutedWhite),
        ),
      );
    }

    return ListView.builder(
      itemCount: displayedSongs.length,
      itemBuilder: (context, index) {
        final song = displayedSongs[index];

        return Card(
          color: cardBlack,
          margin: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 6,
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 6,
            ),
            leading: const CircleAvatar(
              backgroundColor: skyBlue,
              foregroundColor: black,
              child: Icon(Icons.music_note),
            ),
            title: Text(
              song.title,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: Text(
              '${song.artist}\nKey: ${song.key}',
              style: const TextStyle(color: mutedWhite),
            ),
            isThreeLine: true,
            trailing: PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'edit') {
                  addSong(existing: song);
                }

                if (value == 'delete') {
                  deleteSong(song);
                }

                if (value == 'favorite') {
                  toggleFavorite(song);
                }
              },
              itemBuilder: (_) => [
                if (song.isUserAdded)
                  const PopupMenuItem(
                    value: 'edit',
                    child: Text('Edit'),
                  ),
                PopupMenuItem(
                  value: 'favorite',
                  child: Text(
                    song.favorite
                        ? 'Remove Favorite'
                        : 'Add Favorite',
                  ),
                ),
                if (song.isUserAdded)
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text('Delete'),
                  ),
              ],
            ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SongPage(song: song, onSave: saveSongs),
                ),
              );
            },
          ),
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
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.music_note, color: skyBlue, size: 30),
            SizedBox(width: 8),
            Text(
              'CHORDMATE',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Import Songs',
            icon: const Icon(Icons.library_add, color: skyBlue),
            onPressed: importSongs,
          ),
          IconButton(
            tooltip: 'Export Songs',
            icon: const Icon(Icons.download, color: skyBlue),
            onPressed: exportSongs,
          ),
          IconButton(
            tooltip: 'Guitar Tuner',
            icon: const Icon(Icons.graphic_eq, color: skyBlue),
            onPressed: openTuner,
          ),
          IconButton(
            tooltip: 'Audio Mixer',
            icon: const Icon(Icons.tune, color: skyBlue),
            onPressed: openAudioMixer,
          ),
        ],
      ),
      floatingActionButton: (selectedTab == 0 || selectedTab == 3 || selectedTab == 4)
          ? null
          : FloatingActionButton(
              backgroundColor: skyBlue,
              foregroundColor: black,
              onPressed: () => addSong(),
              child: const Icon(Icons.add),
            ),
      bottomNavigationBar: createdByFooter(),
      body: loading
          ? const Center(
              child: CircularProgressIndicator(color: skyBlue),
            )
          : Column(
              children: [
                if (selectedTab != 3)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: TextField(
                      controller: searchController,
                      onChanged: (value) {
                        setState(() => searchText = value);
                      },
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Search worship and praise songs...',
                      ),
                    ),
                  ),
                Row(
                  children: [
                    tabButton('Built-in Songs', 0),
                    tabButton('My Songs', 1),
                    tabButton('Favorites', 2),
                    tabButton('Online', 3),
                    tabButton('Artists', 4),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: selectedTab == 3
                      ? OnlineSongsPage(
                          onAddSong: addOnlineSong,
                        )
                      : selectedTab == 4
                          ? buildArtistList()
                          : buildSongList(),
                ),
              ],
            ),
    );
  }
}

// ==================================================
// ==================================================
// TRANSPOSE FUNCTIONS
// ==================================================

const List<String> sharpKeys = [
  'C', 'C#', 'D', 'D#', 'E', 'F',
  'F#', 'G', 'G#', 'A', 'A#', 'B',
];

const List<String> flatKeys = [
  'C', 'Db', 'D', 'Eb', 'E', 'F',
  'Gb', 'G', 'Ab', 'A', 'Bb', 'B',
];

const Map<String, int> noteValues = {
  'C': 0, 'B#': 0, 'C#': 1, 'Db': 1,
  'D': 2, 'D#': 3, 'Eb': 3, 'E': 4,
  'Fb': 4, 'F': 5, 'E#': 5, 'F#': 6,
  'Gb': 6, 'G': 7, 'G#': 8, 'Ab': 8,
  'A': 9, 'A#': 10, 'Bb': 10, 'B': 11, 'Cb': 11,
};

String normalizeKey(String key) {
  final value = key.trim();
  return noteValues.containsKey(value) ? value : 'C';
}

String transposeNote(String note, int semitones) {
  final value = noteValues[note];
  if (value == null) return note;
  final newValue = (value + semitones % 12 + 12) % 12;
  return note.contains('b') ? flatKeys[newValue] : sharpKeys[newValue];
}

final RegExp chordPattern = RegExp(r'^([A-G](?:#|b)?)(.*)$');

String transposeChord(String chord, int semitones) {
  final match = chordPattern.firstMatch(chord);
  if (match == null) return chord;

  final root = match.group(1)!;
  final rest = match.group(2)!;
  var result = transposeNote(root, semitones);

  final bassMatch = RegExp(r'^/([A-G](?:#|b)?)(.*)$').firstMatch(rest);
  if (bassMatch != null) {
    result += '/${transposeNote(bassMatch.group(1)!, semitones)}';
    result += bassMatch.group(2)!;
    return result;
  }

  return result + rest;
}

bool isChordLine(String line) {
  final trimmed = line.trim();
  if (trimmed.isEmpty) return false;

  final chordRegex = RegExp(
    r'^[A-G](?:#|b)?(?:m|maj|min|sus|dim|aug|add)?[0-9]*(?:sus[0-9]*)?(?:add[0-9]*)?(?:/[A-G](?:#|b)?)?$',
    caseSensitive: false,
  );

  return trimmed.split(RegExp(r'\s+')).every(
    (token) => chordRegex.hasMatch(token),
  );
}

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
// SONG DETAILS PAGE
// ==================================================
// ==================================================

class SongPage extends StatefulWidget {
  final Song song;
  final Future<void> Function()? onSave;

  const SongPage({super.key, required this.song, this.onSave});

  @override
  State<SongPage> createState() => _SongPageState();
}

class _SongPageState extends State<SongPage> {
  int semitones = 0;
  int rating = 0;
  double fontSize = 17;
  int bpm = 100;
  int beat = 0;
  bool playing = false;
  bool showMetronome = false;
  Timer? metronome;
  final AudioPlayer click = AudioPlayer();

  String get prefKey => 'songpref|${widget.song.title}|${widget.song.artist}';

  @override
  void initState() {
    super.initState();
    click.setReleaseMode(ReleaseMode.stop);
    click.setSource(AssetSource('sounds/click.wav'));
    loadSongSettings();
  }

  Future<void> loadSongSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(prefKey);
    if (saved == null || saved.length != 3 || !mounted) return;
    setState(() {
      semitones = int.tryParse(saved[0]) ?? 0;
      fontSize = double.tryParse(saved[1]) ?? 17;
      rating = int.tryParse(saved[2]) ?? 0;
    });
  }

  Future<void> saveSong() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(prefKey, ['$semitones', '$fontSize', '$rating']);
    widget.song.favorite = true;
    await widget.onSave?.call();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Song saved to favorites.')),
    );
  }

  final Map<int, GlobalKey> sectionKeys = {};

  // Splits the song at header lines such as [Chorus] or "Verse 2".
  List<MapEntry<String, String>> get sections {
    final header = RegExp(
      r'^\[?\s*((intro|verse|pre[- ]?chorus|chorus|bridge|refrain|coda|outro|tag|vamp|interlude|rap|post[- ]?rap)\b[^\[\]]{0,25}?)\s*\]?\s*:?$',
      caseSensitive: false,
    );
    final result = <MapEntry<String, String>>[];
    var title = '';
    var body = <String>[];
    var verses = 0;
    void flush() {
      final text = body.join('\n').trimRight();
      if (title.isNotEmpty || text.trim().isNotEmpty) {
        result.add(MapEntry(title, text));
      }
      body = [];
    }

    for (final line in widget.song.lyrics.split('\n')) {
      final match = header.firstMatch(line.trim());
      if (match == null) {
        body.add(line);
        continue;
      }
      flush();
      title = match.group(1)!.trim().toUpperCase();
      if (title.startsWith('VERSE')) {
        verses++;
        if (title == 'VERSE') title = 'VERSE $verses';
      }
    }
    flush();
    return result;
  }

  String formatBody(String text) =>
      formatChordProForDisplay(transposeLyrics(text, semitones));

  String get displayLyrics => sections
      .map((part) => '${part.key}\n${formatBody(part.value)}'.trim())
      .join('\n\n');

  void goToSection(int index) {
    final target = sectionKeys[index]?.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(target,
          duration: const Duration(milliseconds: 400));
    }
  }

  Future<void> shareSong() async {
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(ShareParams(
      text: '${widget.song.title} - ${widget.song.artist}\n'
          'Key: ${transposeNote(widget.song.key, semitones)}\n\n'
          '$displayLyrics',
      sharePositionOrigin:
          box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
  }

  Future<void> tick() async {
    await click.stop();
    await click.setVolume(beat == 0 ? 1.0 : 0.5);
    await click.resume();
  }

  void startMetronome() {
    metronome?.cancel();
    setState(() {
      playing = true;
      beat = 0;
    });
    if (kIsWeb) {
      playLoop(barDataUri(bpm));
    } else {
      tick();
    }
    metronome = Timer.periodic(
      Duration(milliseconds: (60000 / bpm).round()),
      (_) {
        if (!mounted) return;
        setState(() => beat = (beat + 1) % 4);
        if (!kIsWeb) tick();
      },
    );
  }

  void stopMetronome() {
    metronome?.cancel();
    stopLoop();
    click.stop();
    setState(() {
      playing = false;
      beat = 0;
    });
  }

  @override
  void dispose() {
    metronome?.cancel();
    stopLoop();
    click.dispose();
    super.dispose();
  }

  Widget panel(Widget child) => Card(
        color: cardBlack,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: skyBlue, width: 0.6),
        ),
        child: Padding(padding: const EdgeInsets.all(12), child: child),
      );

  Widget floatingMetronome() {
    if (!showMetronome) {
      return FloatingActionButton(
        backgroundColor: skyBlue,
        foregroundColor: black,
        onPressed: () => setState(() => showMetronome = true),
        child: const Icon(Icons.av_timer),
      );
    }
    return SizedBox(
      width: 260,
      child: panel(Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            Expanded(child: Text('$bpm BPM', style: const TextStyle(fontSize: 22))),
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => setState(() => showMetronome = false),
            ),
          ]),
          Slider(
            value: bpm.toDouble(),
            min: 40,
            max: 240,
            activeColor: skyBlue,
            onChanged: (value) => setState(() => bpm = value.round()),
            onChangeEnd: (_) {
              if (playing) startMetronome();
            },
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (var i = 0; i < 4; i++)
                CircleAvatar(
                  radius: 9,
                  backgroundColor:
                      playing && beat == i ? skyBlue : Colors.white24,
                ),
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: skyBlue,
                  foregroundColor: black,
                ),
                onPressed: playing ? stopMetronome : startMetronome,
                icon: Icon(playing ? Icons.stop : Icons.play_arrow),
              ),
            ],
          ),
        ],
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.song.title)),
      bottomNavigationBar: createdByFooter(),
      floatingActionButton: floatingMetronome(),
      body: Column(children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            for (final entry in sections.asMap().entries)
              if (entry.value.key.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    label: Text(entry.value.key),
                    side: const BorderSide(color: skyBlue),
                    onPressed: () => goToSection(entry.key),
                  ),
                ),
          ]),
        ),
        Expanded(child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            16, 8, 16, MediaQuery.of(context).size.height * 0.7),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.song.artist, style: const TextStyle(color: mutedWhite)),
          panel(Column(children: [
            Row(children: [
              Expanded(
                child: Text(
                  'KEY: ${transposeNote(widget.song.key, semitones)}',
                  style: const TextStyle(
                      color: skyBlue, fontSize: 24, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.remove, color: skyBlue),
                onPressed: () => setState(() => semitones--),
              ),
              TextButton(
                onPressed: () => setState(() => semitones = 0),
                child: Text('${semitones > 0 ? '+' : ''}$semitones'),
              ),
              IconButton(
                icon: const Icon(Icons.add, color: skyBlue),
                onPressed: () => setState(() => semitones++),
              ),
            ]),
            Row(children: [
              const Text('Rating'),
              for (var i = 1; i <= 5; i++)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(i <= rating ? Icons.star : Icons.star_border,
                      color: skyBlue),
                  onPressed: () => setState(() => rating = i),
                ),
            ]),
            Row(children: [
              const Text('Font size'),
              Expanded(
                child: Slider(
                  value: fontSize,
                  min: 12,
                  max: 30,
                  divisions: 18,
                  activeColor: skyBlue,
                  onChanged: (value) => setState(() => fontSize = value),
                ),
              ),
              Text('${fontSize.round()}'),
            ]),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                OutlinedButton.icon(
                  onPressed: shareSong,
                  icon: const Icon(Icons.share),
                  label: const Text('SHARE'),
                ),
                FilledButton.icon(
                  onPressed: saveSong,
                  icon: const Icon(Icons.save),
                  label: const Text('SAVE SONG'),
                ),
              ],
            ),
          ])),
          const MusicPlayerCard(),
          if (widget.song.lyrics.isEmpty)
            panel(const Text('No chords or lyrics have been added yet.')),
          for (final entry in sections.asMap().entries)
            KeyedSubtree(
              key: sectionKeys.putIfAbsent(entry.key, () => GlobalKey()),
              child: panel(Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (entry.value.key.isNotEmpty)
                    Text(entry.value.key,
                        style: const TextStyle(
                            color: skyBlue, fontWeight: FontWeight.bold)),
                  SelectableText(
                    formatBody(entry.value.value),
                    style: TextStyle(
                        fontSize: fontSize,
                        height: 1.8,
                        fontFamily: 'monospace'),
                  ),
                ],
              )),
            ),
        ]),
        )),
      ]),
    );
  }
}

// ==================================================
// GUITAR TUNER
// ==================================================

class TunerPage extends StatefulWidget {
  const TunerPage({super.key});

  @override
  State<TunerPage> createState() => _TunerPageState();
}

class _TunerPageState extends State<TunerPage> {
  final AudioRecorder recorder = AudioRecorder();

  StreamSubscription<Uint8List>? subscription;

  bool listening = false;
  String detectedNote = '--';
  String tuningString = 'Play a string';
  double frequency = 0;
  double cents = 0;
  String status = 'Tap START to tune';

  final List<Map<String, dynamic>> guitarStrings = [
    {'name': 'E2', 'frequency': 82.41},
    {'name': 'A2', 'frequency': 110.00},
    {'name': 'D3', 'frequency': 146.83},
    {'name': 'G3', 'frequency': 196.00},
    {'name': 'B3', 'frequency': 246.94},
    {'name': 'E4', 'frequency': 329.63},
  ];

  Future<void> startTuner() async {
    try {
      final permission = await recorder.hasPermission();

      if (!permission) {
        if (mounted) {
          setState(() {
            status = 'Microphone permission is required.';
          });
        }
        return;
      }

      final stream = await recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 44100,
          numChannels: 1,
        ),
      );

      if (!mounted) {
        await recorder.stop();
        return;
      }

      setState(() {
        listening = true;
        status = 'Listening... Play one guitar string.';
      });

      subscription = stream.listen((data) {
        final result = detectFrequency(data);

        if (result > 40 && result < 1000 && mounted) {
          updateTuning(result);
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          status = 'Unable to start microphone: $e';
          listening = false;
        });
      }
    }
  }

  double detectFrequency(Uint8List bytes) {
    const sampleRate = 44100;

    final length = bytes.length ~/ 2;

    if (length < 1000) return 0;

    final samples = List<double>.generate(length, (i) {
      final value = bytes[i * 2] | (bytes[i * 2 + 1] << 8);
      final signed = value > 32767 ? value - 65536 : value;
      return signed.toDouble();
    });

    double energy = 0;

    for (final sample in samples) {
      energy += sample * sample;
    }

    if (energy / samples.length < 10000) return 0;

    int bestLag = 0;
    double bestCorrelation = 0;

    final minLag = sampleRate ~/ 1000;
    final maxLag = sampleRate ~/ 40;

    for (int lag = minLag; lag <= maxLag; lag++) {
      double correlation = 0;

      for (int i = 0; i < samples.length - lag; i += 2) {
        correlation += samples[i] * samples[i + lag];
      }

      if (correlation > bestCorrelation) {
        bestCorrelation = correlation;
        bestLag = lag;
      }
    }

    if (bestLag == 0) return 0;

    return sampleRate / bestLag;
  }

  void updateTuning(double hz) {
    final midi =
        (69 + 12 * (math.log(hz / 440) / math.ln2)).round();

    const noteNames = [
      'C', 'C#', 'D', 'D#', 'E', 'F',
      'F#', 'G', 'G#', 'A', 'A#', 'B',
    ];

    final note = noteNames[(midi % 12 + 12) % 12];
    final target = 440 * math.pow(2, (midi - 69) / 12);
    final centsValue =
        1200 * (math.log(hz / target) / math.ln2);

    String nearestString = '';
    double smallestDifference = double.infinity;

    for (final string in guitarStrings) {
      final difference =
          (hz - (string['frequency'] as double)).abs();

      if (difference < smallestDifference) {
        smallestDifference = difference;
        nearestString = string['name'] as String;
      }
    }

    if (!mounted) return;

    setState(() {
      frequency = hz;
      detectedNote = '${note}${(midi ~/ 12) - 1}';
      cents = centsValue;
      tuningString = nearestString;

      if (centsValue.abs() < 5) {
        status = 'IN TUNE';
      } else if (centsValue < 0) {
        status = 'TOO LOW - Tighten the string';
      } else {
        status = 'TOO HIGH - Loosen the string';
      }
    });
  }

  Future<void> stopTuner() async {
    await subscription?.cancel();
    subscription = null;

    if (listening) {
      await recorder.stop();
    }

    if (mounted) {
      setState(() {
        listening = false;
        status = 'Tuner stopped';
      });
    }
  }

  @override
  void dispose() {
    subscription?.cancel();
    recorder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('GUITAR TUNER'),
      ),
      bottomNavigationBar: createdByFooter(),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Center(
            child: Text(
              'STANDARD GUITAR TUNING',
              style: TextStyle(
                color: skyBlue,
                letterSpacing: 2,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 25),
          Card(
            color: cardBlack,
            child: Padding(
              padding: const EdgeInsets.all(25),
              child: Column(
                children: [
                  Text(
                    detectedNote,
                    style: const TextStyle(
                      color: skyBlue,
                      fontSize: 65,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    frequency > 0
                        ? '${frequency.toStringAsFixed(2)} Hz'
                        : '--- Hz',
                    style: const TextStyle(fontSize: 18),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    tuningString,
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 15),
                  Text(
                    '${cents >= 0 ? '+' : ''}${cents.toStringAsFixed(1)} cents',
                    style: const TextStyle(fontSize: 18),
                  ),
                  const SizedBox(height: 15),
                  Text(
                    status,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: status == 'IN TUNE'
                          ? Colors.greenAccent
                          : skyBlue,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'STANDARD TUNING',
            style: TextStyle(
              color: skyBlue,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: guitarStrings.map((string) {
              return Column(
                children: [
                  CircleAvatar(
                    backgroundColor: cardBlack,
                    child: Text(
                      string['name'] as String,
                      style: const TextStyle(color: skyBlue),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${string['frequency']} Hz',
                    style: const TextStyle(fontSize: 10),
                  ),
                ],
              );
            }).toList(),
          ),
          const SizedBox(height: 25),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: skyBlue,
              foregroundColor: black,
              padding: const EdgeInsets.all(15),
            ),
            onPressed: listening ? stopTuner : startTuner,
            icon: Icon(listening ? Icons.stop : Icons.mic),
            label: Text(
              listening ? 'STOP TUNER' : 'START TUNER',
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Tip: Place your phone near the guitar and play one '
            'string at a time. Use a quiet environment for better results.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white54,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}






class MusicPlayerCard extends StatefulWidget {
  const MusicPlayerCard({super.key});

  @override
  State<MusicPlayerCard> createState() => _MusicPlayerCardState();
}

class _MusicPlayerCardState extends State<MusicPlayerCard> {
  final AudioPlayer player = AudioPlayer();
  String? name;
  bool playing = false;

  Future<void> pick() async {
    final result = await FilePicker.platform
        .pickFiles(type: FileType.audio, withData: kIsWeb);
    if (result == null || !mounted) return;
    final file = result.files.single;
    if (kIsWeb) {
      loadMusic(file.bytes!, file.extension ?? 'mp3');
    } else {
      await player.setSource(DeviceFileSource(file.path!));
    }
    setState(() {
      name = file.name;
      playing = false;
    });
  }

  void toggle() {
    if (kIsWeb) {
      playing ? pauseMusic() : playMusic();
    } else {
      playing ? player.pause() : player.resume();
    }
    setState(() => playing = !playing);
  }

  @override
  void initState() {
    super.initState();
    player.setReleaseMode(ReleaseMode.stop);
    player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => playing = false);
    });
  }

  @override
  void dispose() {
    pauseMusic();
    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: cardBlack,
      child: ListTile(
        leading: IconButton(
          icon: Icon(playing ? Icons.pause : Icons.play_arrow, color: skyBlue),
          onPressed: name == null ? null : toggle,
        ),
        title: Text(name ?? 'Play music'),
        trailing: IconButton(
          icon: const Icon(Icons.library_music, color: skyBlue),
          onPressed: pick,
        ),
      ),
    );
  }
}