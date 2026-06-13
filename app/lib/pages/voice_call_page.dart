import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:livekit_app/config/app_config.dart';
import 'package:livekit_app/models/call_token.dart';
import 'package:livekit_app/services/api_service.dart';
import 'package:livekit_app/widgets/agent_call_avatar.dart';
import 'package:livekit_app/widgets/wave_animation.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:permission_handler/permission_handler.dart';

enum CallStatus {
  connecting,
  waitingAgent,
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
  static const _agentJoinTimeout = Duration(seconds: 30);
  static const _thinkingHold = Duration(seconds: 6);

  final _api = ApiService();

  Room? _room;
  EventsListener<RoomEvent>? _roomListener;
  CallToken? _callToken;
  CallStatus _status = CallStatus.connecting;
  String? _error;
  String? _agentName;
  Timer? _durationTimer;
  Timer? _agentWaitTimer;
  Timer? _thinkingTimer;
  Duration _duration = Duration.zero;
  bool _ending = false;
  bool _micEnabled = true;
  bool _wasLocalSpeaking = false;
  bool _pendingThinking = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _startCall();
  }

  @override
  void dispose() {
    _durationTimer?.cancel();
    _agentWaitTimer?.cancel();
    _thinkingTimer?.cancel();
    _roomListener?.dispose();
    _disconnect();
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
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
          defaultAudioPublishOptions: AudioPublishOptions(dtx: true),
        ),
      );

      _attachRoomListener(room);

      await room.connect(
        AppConfig.resolveLiveKitUrl(token.url),
        token.token,
        connectOptions: const ConnectOptions(autoSubscribe: true),
      );

      await room.localParticipant?.setMicrophoneEnabled(true);

      setState(() {
        _room = room;
        _callToken = token;
        _status = CallStatus.waitingAgent;
      });

      _startDurationTimer();
      _startAgentWaitTimer();
      _refreshCallState();
    } catch (e) {
      setState(() {
        _status = CallStatus.error;
        _error = '连接失败：$e';
      });
    }
  }

  void _attachRoomListener(Room room) {
    _roomListener?.dispose();
    _roomListener = room.createListener()
      ..on<RoomConnectedEvent>((_) => _refreshCallState())
      ..on<ParticipantConnectedEvent>((_) => _refreshCallState())
      ..on<ParticipantDisconnectedEvent>((_) => _refreshCallState())
      ..on<TrackSubscribedEvent>((_) => _refreshCallState())
      ..on<ActiveSpeakersChangedEvent>((_) => _refreshCallState());
  }

  void _startDurationTimer() {
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _duration += const Duration(seconds: 1));
    });
  }

  void _startAgentWaitTimer() {
    _agentWaitTimer?.cancel();
    _agentWaitTimer = Timer(_agentJoinTimeout, () {
      if (!mounted || _status == CallStatus.error) return;
      if (_hasAgentParticipant()) return;

      setState(() {
        _status = CallStatus.error;
        _error = 'AI 助手未能加入，请确认 Agent 已启动（python agent.py dev）';
      });
    });
  }

  bool _hasAgentParticipant() {
    final room = _room;
    if (room == null) return false;
    return room.remoteParticipants.isNotEmpty;
  }

  void _refreshCallState() {
    final room = _room;
    if (room == null || !mounted) return;
    if (_status == CallStatus.error || _status == CallStatus.connecting) {
      return;
    }

    if (!_hasAgentParticipant()) {
      setState(() {
        _status = CallStatus.waitingAgent;
        _agentName = null;
      });
      return;
    }

    _agentWaitTimer?.cancel();

    final agent = room.remoteParticipants.values.first;
    final local = room.localParticipant;
    final localSpeaking = local?.isSpeaking ?? false;
    var remoteSpeaking = false;

    for (final participant in room.remoteParticipants.values) {
      if (participant.isSpeaking) {
        remoteSpeaking = true;
        break;
      }
    }

    if (localSpeaking) {
      _pendingThinking = false;
      _thinkingTimer?.cancel();
    } else if (_wasLocalSpeaking && !remoteSpeaking) {
      _pendingThinking = true;
      _thinkingTimer?.cancel();
      _thinkingTimer = Timer(_thinkingHold, () {
        if (!mounted) return;
        setState(() => _pendingThinking = false);
        _refreshCallState();
      });
    }
    _wasLocalSpeaking = localSpeaking;

    CallStatus next;
    if (remoteSpeaking) {
      _pendingThinking = false;
      _thinkingTimer?.cancel();
      next = CallStatus.speaking;
    } else if (_pendingThinking) {
      next = CallStatus.thinking;
    } else if (localSpeaking) {
      next = CallStatus.listening;
    } else {
      next = CallStatus.listening;
    }

    setState(() {
      _status = next;
      _agentName = agent.name.isNotEmpty ? agent.name : 'AI 助手';
    });
  }

  Future<void> _toggleMic() async {
    final room = _room;
    if (room == null || _ending) return;

    final next = !_micEnabled;
    await room.localParticipant?.setMicrophoneEnabled(next);
    if (!mounted) return;
    setState(() => _micEnabled = next);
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

  Future<void> _leaveOnError() async {
    if (_ending) return;
    setState(() => _ending = true);
    await _disconnect();
    if (mounted) {
      Navigator.of(context).pop(false);
    }
  }

  Future<void> _disconnect() async {
    _durationTimer?.cancel();
    _agentWaitTimer?.cancel();
    _thinkingTimer?.cancel();
    _roomListener?.dispose();
    _roomListener = null;

    final room = _room;
    _room = null;
    if (room != null) {
      await room.disconnect();
      await room.dispose();
    }
  }

  AgentAvatarMode get _avatarMode {
    return switch (_status) {
      CallStatus.connecting || CallStatus.waitingAgent => AgentAvatarMode.connecting,
      CallStatus.listening => AgentAvatarMode.listening,
      CallStatus.thinking => AgentAvatarMode.thinking,
      CallStatus.speaking => AgentAvatarMode.speaking,
      CallStatus.error => AgentAvatarMode.error,
    };
  }

  String get _statusText {
    return switch (_status) {
      CallStatus.connecting => '连接中...',
      CallStatus.waitingAgent => '正在连接 AI 助手...',
      CallStatus.listening => '正在聆听...',
      CallStatus.thinking => '思考中...',
      CallStatus.speaking => '正在说话...',
      CallStatus.error => '连接失败',
    };
  }

  String get _hintText {
    return switch (_status) {
      CallStatus.connecting => '正在建立通话',
      CallStatus.waitingAgent => '请稍候，Agent 即将加入房间',
      CallStatus.listening => '你可以开始说话',
      CallStatus.thinking => 'AI 正在组织回复',
      CallStatus.speaking => '请听 AI 回答',
      CallStatus.error => _error ?? '请检查后重试',
    };
  }

  Color get _waveColor {
    return switch (_status) {
      CallStatus.speaking => const Color(0xFF34D399),
      CallStatus.thinking => const Color(0xFFFBBF24),
      CallStatus.error => Colors.red.shade300,
      _ => Colors.white,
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
    final showControls = !isError && _status != CallStatus.connecting;

    return Scaffold(
      backgroundColor: const Color(0xFF0B1220),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF111827), Color(0xFF0B1220)],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    onPressed: _ending
                        ? null
                        : (isError ? _leaveOnError : _hangUp),
                    icon: Icon(
                      isError ? Icons.arrow_back : Icons.close,
                      color: Colors.white70,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppConfig.appTitle,
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 13,
                    letterSpacing: 0.4,
                  ),
                ),
                const Spacer(),
                AgentCallAvatar(mode: _avatarMode),
                const SizedBox(height: 28),
                Text(
                  _agentName ?? 'AI 助手',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _statusText,
                  style: TextStyle(
                    color: isError ? Colors.red.shade300 : Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _hintText,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white54, fontSize: 14),
                ),
                const SizedBox(height: 28),
                WaveAnimation(
                  active: !isError && _status != CallStatus.connecting,
                  color: _waveColor,
                  barCount: _status == CallStatus.speaking ? 7 : 5,
                ),
                const SizedBox(height: 18),
                Text(
                  _formatDuration(_duration),
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 18,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const Spacer(),
                if (isError) ...[
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _ending ? null : _leaveOnError,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF374151),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: const Text('返回对话'),
                    ),
                  ),
                  const SizedBox(height: 24),
                ] else ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _RoundControlButton(
                        icon: _micEnabled ? Icons.mic : Icons.mic_off,
                        label: _micEnabled ? '麦克风' : '已静音',
                        background: _micEnabled
                            ? const Color(0xFF1F2937)
                            : const Color(0xFF374151),
                        onTap: showControls && !_ending ? _toggleMic : null,
                      ),
                      const SizedBox(width: 48),
                      _RoundControlButton(
                        icon: Icons.call_end,
                        label: '挂断',
                        background: const Color(0xFFE53935),
                        iconColor: Colors.white,
                        onTap: _ending ? null : _hangUp,
                        size: 76,
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundControlButton extends StatelessWidget {
  const _RoundControlButton({
    required this.icon,
    required this.label,
    required this.background,
    this.iconColor = Colors.white70,
    this.onTap,
    this.size = 60,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color iconColor;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Material(
          color: background,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(icon, color: iconColor, size: size * 0.42),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(
            color: onTap == null ? Colors.white30 : Colors.white70,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}
