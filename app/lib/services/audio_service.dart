import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

class AudioService {
  AudioService()
      : _recorder = AudioRecorder(),
        _player = AudioPlayer();

  final AudioRecorder _recorder;
  final AudioPlayer _player;
  DateTime? _recordStart;

  Future<bool> ensureMicPermission() async {
    final status = await Permission.microphone.request();
    return status.isGranted;
  }

  Future<void> startRecording() async {
    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

    _recordStart = DateTime.now();
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 128000,
        sampleRate: 44100,
      ),
      path: path,
    );
  }

  Future<({File file, int durationMs})?> stopRecording() async {
    final started = _recordStart;
    final path = await _recorder.stop();
    _recordStart = null;
    if (path == null) return null;

    final file = File(path);
    if (!await file.exists()) return null;

    final durationMs = started != null
        ? DateTime.now().difference(started).inMilliseconds
        : 1000;
    return (file: file, durationMs: durationMs.clamp(1000, 60000));
  }

  Future<void> cancelRecording() async {
    final path = await _recorder.stop();
    _recordStart = null;
    if (path != null) {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  Future<bool> isRecording() => _recorder.isRecording();

  Future<void> playUrl(String url) async {
    await _player.stop();
    await _player.play(UrlSource(url));
  }

  Future<void> stopPlayback() => _player.stop();

  Future<void> dispose() async {
    await _recorder.dispose();
    await _player.dispose();
  }
}
