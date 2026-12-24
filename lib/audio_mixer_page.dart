
import 'package:flutter/material.dart';

class AudioMixerPage extends StatefulWidget {
  const AudioMixerPage({super.key});

  @override
  State<AudioMixerPage> createState() => _AudioMixerPageState();
}

class _AudioMixerPageState extends State<AudioMixerPage> {
  double masterVolume = 1.0;

  final Map<String, double> volumes = {
    'Vocals': 1.0,
    'Guitar': 1.0,
    'Bass': 1.0,
    'Drums': 1.0,
    'Keyboard': 1.0,
    'Other': 1.0,
  };

  final Map<String, bool> muted = {
    'Vocals': false,
    'Guitar': false,
    'Bass': false,
    'Drums': false,
    'Keyboard': false,
    'Other': false,
  };

  final Map<String, IconData> trackIcons = {
    'Vocals': Icons.mic,
    'Guitar': Icons.music_note,
    'Bass': Icons.graphic_eq,
    'Drums': Icons.album,
    'Keyboard': Icons.piano,
    'Other': Icons.queue_music,
  };

  Color get backgroundColor => const Color(0xFF10131C);
  Color get panelColor => const Color(0xFF1B2030);
  Color get accentColor => const Color(0xFF00D4AA);

  String percentage(double value) {
    return '${(value * 100).round()}%';
  }

  void resetMixer() {
    setState(() {
      masterVolume = 1.0;

      for (final key in volumes.keys) {
        volumes[key] = 1.0;
        muted[key] = false;
      }
    });
  }

  Widget buildTrack(String name) {
    final volume = volumes[name] ?? 1.0;
    final isMuted = muted[name] ?? false;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: panelColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withOpacity(0.06),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  trackIcons[name],
                  color: accentColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                percentage(volume),
                style: TextStyle(
                  color: isMuted ? Colors.redAccent : accentColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 12),
              IconButton(
                tooltip: isMuted ? 'Unmute' : 'Mute',
                onPressed: () {
                  setState(() {
                    muted[name] = !isMuted;
                  });
                },
                icon: Icon(
                  isMuted ? Icons.volume_off : Icons.volume_up,
                  color: isMuted ? Colors.redAccent : Colors.white70,
                ),
              ),
            ],
          ),
          Slider(
            value: volume,
            min: 0,
            max: 1,
            activeColor: accentColor,
            inactiveColor: Colors.white12,
            onChanged: isMuted
                ? null
                : (value) {
                    setState(() {
                      volumes[name] = value;
                    });
                  },
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text(
                '0%',
                style: TextStyle(color: Colors.white38, fontSize: 11),
              ),
              Text(
                '50%',
                style: TextStyle(color: Colors.white38, fontSize: 11),
              ),
              Text(
                '100%',
                style: TextStyle(color: Colors.white38, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: backgroundColor,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Audio Mixer',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Reset Mixer',
            onPressed: resetMixer,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF174D50),
                    Color(0xFF202B43),
                  ],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.tune,
                        color: Colors.white,
                        size: 26,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'MASTER CONTROL',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Master Volume',
                        style: TextStyle(color: Colors.white70),
                      ),
                      Text(
                        percentage(masterVolume),
                        style: TextStyle(
                          color: accentColor,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: masterVolume,
                    min: 0,
                    max: 1,
                    activeColor: accentColor,
                    inactiveColor: Colors.white24,
                    onChanged: (value) {
                      setState(() {
                        masterVolume = value;
                      });
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'CHANNELS',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
                Text(
                  '${volumes.length} Tracks',
                  style: const TextStyle(color: Colors.white54),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ...volumes.keys.map(buildTrack),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: resetMixer,
              icon: const Icon(Icons.restart_alt),
              label: const Text('RESET ALL CHANNELS'),
              style: OutlinedButton.styleFrom(
                foregroundColor: accentColor,
                side: BorderSide(color: accentColor.withOpacity(0.5)),
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Note: These mixer controls currently manage the on-screen '
              'volume settings. They are not yet connected to actual '
              'audio playback.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white38,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

