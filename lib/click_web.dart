import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:web/web.dart' as web;

web.HTMLAudioElement? _audio;

// One bar of four clicks as a WAV, so the browser only has to loop it.
String barDataUri(int bpm) {
  const rate = 22050;
  final beatLength = (rate * 60 / bpm).round();
  final samples = beatLength * 4;
  final data = ByteData(44 + samples * 2);
  void text(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(at + i, s.codeUnitAt(i));
    }
  }
  text(0, 'RIFF');
  data.setUint32(4, 36 + samples * 2, Endian.little);
  text(8, 'WAVEfmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, rate, Endian.little);
  data.setUint32(28, rate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  text(36, 'data');
  data.setUint32(40, samples * 2, Endian.little);
  for (var beat = 0; beat < 4; beat++) {
    final freq = beat == 0 ? 1800 : 1200;
    for (var i = 0; i < 1100; i++) {
      final v = 30000 * math.sin(2 * math.pi * freq * i / rate) * math.exp(-i / 200);
      data.setInt16(44 + (beat * beatLength + i) * 2, v.round(), Endian.little);
    }
  }
  return 'data:audio/wav;base64,${base64Encode(data.buffer.asUint8List())}';
}

void playLoop(String uri) {
  stopLoop();
  _audio = web.HTMLAudioElement()
    ..src = uri
    ..loop = true;
  _audio!.play();
}

void stopLoop() {
  _audio?.pause();
  _audio = null;
}
web.HTMLAudioElement? _music;

void loadMusic(Uint8List bytes, String type) {
  _music?.pause();
  final mime = type == 'mp3' ? 'mpeg' : (type == 'm4a' ? 'mp4' : type);
  _music = web.HTMLAudioElement()
    ..src = 'data:audio/$mime;base64,${base64Encode(bytes)}';
}

void playMusic() {
  _music?.play();
}

void pauseMusic() {
  _music?.pause();
}