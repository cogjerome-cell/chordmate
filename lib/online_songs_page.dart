
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class OnlineSongsPage extends StatefulWidget {
  final void Function(
    String title,
    String artist,
    String referenceUrl,
  ) onAddSong;

  const OnlineSongsPage({
    super.key,
    required this.onAddSong,
  });

  @override
  State<OnlineSongsPage> createState() => _OnlineSongsPageState();
}

class _OnlineSongsPageState extends State<OnlineSongsPage> {
  final TextEditingController searchController = TextEditingController();

  String selectedCategory = 'English';
  bool isLoading = false;
  String? errorMessage;

  List<Map<String, dynamic>> songs = [];

  final List<String> categories = [
    'English',
    'Tagalog',
    'Bisaya',
  ];

  Future<void> searchSongs() async {
    final searchText = searchController.text.trim();

    if (searchText.isEmpty) {
      setState(() {
        errorMessage = 'Please enter a song title or artist.';
        songs = [];
      });
      return;
    }

    setState(() {
      isLoading = true;
      errorMessage = null;
      songs = [];
    });

    String categoryKeyword = '';

    switch (selectedCategory) {
      case 'Tagalog':
        categoryKeyword = 'Tagalog Filipino worship';
        break;
      case 'Bisaya':
        categoryKeyword = 'Bisaya Cebuano worship';
        break;
      default:
        categoryKeyword = 'English Christian worship';
    }

    final searchTerm = '$searchText $categoryKeyword';

    final uri = Uri.https(
      'itunes.apple.com',
      '/search',
      {
        'term': searchTerm,
        'entity': 'song',
        'limit': '50',
        'country': 'PH',
      },
    );

    HttpClient? client;

    try {
      client = HttpClient();

      final request = await client.getUrl(uri);
      final response = await request.close();

      final responseText = await response
          .transform(utf8.decoder)
          .join();

      if (response.statusCode != 200) {
        throw Exception('Online search failed.');
      }

      final data = jsonDecode(responseText);

      final List<dynamic> results = data['results'] ?? [];

      final foundSongs = results
          .where((item) =>
              item['trackName'] != null &&
              item['artistName'] != null)
          .map<Map<String, dynamic>>((item) {
        return {
          'title': item['trackName'] ?? 'Unknown Song',
          'artist': item['artistName'] ?? 'Unknown Artist',
          'url': item['trackViewUrl'] ?? '',
          'preview': item['previewUrl'] ?? '',
          'image': item['artworkUrl100'] ?? '',
          'album': item['collectionName'] ?? '',
        };
      }).toList();

      if (!mounted) return;

      setState(() {
        songs = foundSongs;
        if (foundSongs.isEmpty) {
          errorMessage = 'No songs found. Try another search.';
        }
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        errorMessage =
            'Unable to connect. Please check your internet connection.';
      });
    } finally {
      client?.close(force: true);

      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  Future<void> openSong(String url) async {
    if (url.isEmpty) return;

    final uri = Uri.tryParse(url);

    if (uri == null) return;

    await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
  }

  void addSong(Map<String, dynamic> song) {
    final title = song['title']?.toString() ?? '';
    final artist = song['artist']?.toString() ?? '';
    final url = song['url']?.toString() ?? '';

    widget.onAddSong(title, artist, url);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$title added to your library.'),
        backgroundColor: Colors.green.shade700,
      ),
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
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              controller: searchController,
              style: const TextStyle(color: Colors.white),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => searchSongs(),
              decoration: InputDecoration(
                hintText: 'Search worship songs or artists...',
                hintStyle: const TextStyle(color: Colors.white54),
                prefixIcon: const Icon(
                  Icons.search,
                  color: Colors.orange,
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
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(
              spacing: 8,
              children: categories.map((category) {
                final selected = selectedCategory == category;

                return ChoiceChip(
                  label: Text(category),
                  selected: selected,
                  selectedColor: Colors.orange,
                  backgroundColor: const Color(0xFF242424),
                  labelStyle: TextStyle(
                    color: selected ? Colors.black : Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                  onSelected: (_) {
                    setState(() {
                      selectedCategory = category;
                    });
                  },
                );
              }).toList(),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isLoading ? null : searchSongs,
                icon: const Icon(Icons.search),
                label: const Text('SEARCH ONLINE SONGS'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.all(14),
                ),
              ),
            ),
          ),

          Expanded(
            child: isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: Colors.orange,
                    ),
                  )
                : errorMessage != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            errorMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      )
                    : songs.isEmpty
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(24),
                              child: Text(
                                'Search for worship songs to get started.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white54,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          )
                        : ListView.builder(
                            itemCount: songs.length,
                            itemBuilder: (context, index) {
                              final song = songs[index];

                              final image =
                                  song['image']?.toString() ?? '';

                              return Card(
                                color: const Color(0xFF242424),
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                child: ListTile(
                                  contentPadding:
                                      const EdgeInsets.all(10),
                                  leading: image.isNotEmpty
                                      ? ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          child: Image.network(
                                            image,
                                            width: 52,
                                            height: 52,
                                            fit: BoxFit.cover,
                                            errorBuilder:
                                                (_, __, ___) {
                                              return const Icon(
                                                Icons.music_note,
                                                color: Colors.orange,
                                                size: 40,
                                              );
                                            },
                                          ),
                                        )
                                      : const Icon(
                                          Icons.music_note,
                                          color: Colors.orange,
                                          size: 40,
                                        ),
                                  title: Text(
                                    song['title'] ?? '',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  subtitle: Text(
                                    song['artist'] ?? '',
                                    style: const TextStyle(
                                      color: Colors.white60,
                                    ),
                                  ),
                                  trailing: PopupMenuButton<String>(
                                    icon: const Icon(
                                      Icons.more_vert,
                                      color: Colors.white,
                                    ),
                                    color: const Color(0xFF333333),
                                    onSelected: (value) {
                                      if (value == 'add') {
                                        addSong(song);
                                      } else if (value == 'open') {
                                        openSong(
                                          song['url'] ?? '',
                                        );
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'add',
                                        child: Text(
                                          'Add to My Songs',
                                          style: TextStyle(
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'open',
                                        child: Text(
                                          'Open Song Reference',
                                          style: TextStyle(
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
