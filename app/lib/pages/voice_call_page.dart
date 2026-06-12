import 'dart:async';

import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:livekit_app/config/app_config.dart';
import 'package:livekit_app/models/call_token.dart';
import 'package:livekit_app/services/api_service.dart';
import 'package:livekit_app/services/audio_service.dart';
import 'package:livekit_app/widgets/wave_animation.dart';
import 'package:permission_handler/permission_handler.dart';

enum CallStatus {
  connecting,
  listening,
  thinking,
  speaking,
  error,
}

class VoiceCallPage extends StatefulWidget {
  const VoiceCallPage({super.key});

  @override
  State<VoiceCallPage> createState() => _VoiceCallPageState();
}

class _VoiceCallPageState extends State<VoiceCallPage> {
  final _api = ApiService();
  final _audio = AudioService();

  Room? _room;
  CallToken? _callToken;
  CallStatus _status = CallStatus.connecting;
  String? _error;
  Timer? _timer;
  Duration _duration = Duration.zero;
  bool _ending = false;

  @override
  void initState() {
    super.initState();
    _startCall();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _disconnect();
    _audio.dispose();
    super.dispose();
  }

  Future<void> _startCall() async {
    final micGranted = await Permission.microphone.request();
    if (!micGranted.isGranted) {
      setState(() {
        _status = CallStatus.error;
        _error = '需要麦克风权限才能通话';
      });
      return;
    }

    try {
      final token = await _api.requestCallToken();
      final room = Room(
        roomOptions: const RoomOptions(
          adaptiveStream: true,
          dynacast: true,
          defaultAudioPublishOptions: AudioPublishOptions(
            dtx: true,
          ),
        ),
      );

      room.addListener(_onRoomUpdate);

      await room.connect(
        AppConfig.resolveLiveKitUrl(token.url),
        token.token,
      );

      await room.localParticipant?.setMicrophoneEnabled(true);

      setState(() {
        _room = room;
        _callToken = token;
        _status = CallStatus.listening;
      });

      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _duration += const Duration(seconds: 1));
      });
    } catch (e) {
      setState(() {
        _status = CallStatus.error;
        _error = '连接失败：$e';
      });
    }
  }

  void _onRoomUpdate() {
    if (_room == null || !mounted) return;

    var remoteSpeaking = false;
    for (final participant in _room!.remoteParticipants.values) {
      for (final pub in participant.audioTrackPublications) {
        if (pub.track != null && !pub.muted) {
          remoteSpeaking = true;
          break;
        }
      }
    }

    setState(() {
      if (_status == CallStatus.error || _status == CallStatus.connecting) {
        return;
      }
      _status = remoteSpeaking ? CallStatus.speaking : CallStatus.listening;
    });
  }

  Future<void> _hangUp() async {
    if (_ending) return;
    setState(() => _ending = true);

    final roomId = _callToken?.roomId;
    await _disconnect();

    if (roomId != null) {
      try {
        await _api.endCall(roomId);
      } catch (_) {}
    }

    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _disconnect() async {
    _timer?.cancel();
    final room = _room;
    _room = null;
    if (room != null) {
      room.removeListener(_onRoomUpdate);
      await room.disconnect();
      await room.dispose();
    }
  }

  String get _statusText {
    return switch (_status) {
      CallStatus.connecting => '连接中...',
      CallStatus.listening => '正在聆听...',
      CallStatus.thinking => '思考中...',
      CallStatus.speaking => '正在说话...',
      CallStatus.error => _error ?? '连接失败',
    };
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isError = _status == CallStatus.error;

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  onPressed: _ending ? null : _hangUp,
                  icon: const Icon(Icons.close, color: Colors.white70),
                ),
              ),
              const Spacer(),
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: isError
                        ? [Colors.red.shade300, Colors.red.shade700]
                        : [const Color(0xFF6C8CFF), const Color(0xFF4C6FFF)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF4C6FFF).withValues(alpha: 0.35),
                      blurRadius: 30,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.smart_toy_outlined,
                  size: 56,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 28),
              Text(
                _statusText,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 24),
              WaveAnimation(
                active: !isError && _status != CallStatus.connecting,
                color: Colors.white,
              ),
              const SizedBox(height: 16),
              Text(
                _formatDuration(_duration),
                style: const TextStyle(color: Colors.white70, fontSize: 18),
              ),
              const Spacer(),
              if (isError)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    _error ?? '',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white60),
                  ),
                ),
              GestureDetector(
                onTap: _ending ? null : _hangUp,
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: const BoxDecoration(
                    color: Color(0xFFE53935),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.call_end,
                    color: Colors.white,
                    size: 34,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text('挂断', style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
