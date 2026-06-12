import 'package:flutter/material.dart';
import 'package:livekit_app/config/app_config.dart';
import 'package:livekit_app/models/message_item.dart';
import 'package:livekit_app/pages/voice_call_page.dart';
import 'package:livekit_app/services/api_service.dart';
import 'package:livekit_app/services/audio_service.dart';
import 'package:livekit_app/widgets/chat_input_bar.dart';
import 'package:livekit_app/widgets/message_bubble.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _api = ApiService();
  final _audio = AudioService();
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  final List<MessageItem> _messages = [];
  final Map<String, String> _typingTexts = {};

  bool _loading = true;
  bool _sending = false;
  bool _recording = false;
  bool _voiceCancelled = false;
  String? _playingMessageId;

  @override
  void initState() {
    super.initState();
    _loadMessages();
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    _audio.dispose();
    super.dispose();
  }

  Future<void> _loadMessages() async {
    setState(() => _loading = true);
    try {
      final messages = await _api.fetchMessages();
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(messages);
        _loading = false;
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showError('加载消息失败：$e');
    }
  }

  Future<void> _sendText() async {
    final text = _inputController.text.trim();
    if (text.isEmpty || _sending) return;

    setState(() => _sending = true);
    _inputController.clear();

    try {
      final result = await _api.sendText(text);
      if (!mounted) return;
      setState(() {
        _messages.add(result.user);
        _messages.add(result.agent.copyWith(contentText: ''));
        _sending = false;
      });
      _scrollToBottom();
      await _animateAgentText(result.agent);
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      _showError('发送失败：$e');
    }
  }

  Future<void> _animateAgentText(MessageItem agentMessage) async {
    final fullText = agentMessage.contentText ?? '';
    _typingTexts[agentMessage.id] = '';

    for (var i = 0; i <= fullText.length; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 18));
      if (!mounted) return;
      setState(() {
        _typingTexts[agentMessage.id] = fullText.substring(0, i);
        final index = _messages.indexWhere((m) => m.id == agentMessage.id);
        if (index >= 0) {
          _messages[index] = agentMessage.copyWith(
            contentText: fullText.substring(0, i),
          );
        }
      });
      _scrollToBottom();
    }
    _typingTexts.remove(agentMessage.id);
  }

  Future<void> _onVoiceDown() async {
    if (_sending || _recording) return;

    final granted = await _audio.ensureMicPermission();
    if (!granted) {
      _showError('需要麦克风权限才能录音');
      return;
    }

    try {
      await _audio.startRecording();
      setState(() {
        _recording = true;
        _voiceCancelled = false;
      });
    } catch (e) {
      _showError('无法开始录音：$e');
    }
  }

  Future<void> _onVoiceUp() async {
    if (!_recording || _voiceCancelled) {
      setState(() => _recording = false);
      return;
    }

    setState(() {
      _recording = false;
      _sending = true;
    });

    try {
      final recorded = await _audio.stopRecording();
      if (recorded == null) {
        throw ApiException('录音失败');
      }

      final result = await _api.sendVoice(
        file: recorded.file,
        durationMs: recorded.durationMs,
      );

      if (!mounted) return;
      setState(() {
        _messages.add(result.user);
        _messages.add(result.agent);
        _sending = false;
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      _showError('语音发送失败：$e');
    }
  }

  Future<void> _onVoiceCancel() async {
    if (!_recording) return;
    _voiceCancelled = true;
    await _audio.cancelRecording();
    setState(() => _recording = false);
  }

  Future<void> _openCall() async {
    final refreshed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const VoiceCallPage()),
    );
    if (refreshed == true) {
      await _loadMessages();
    }
  }

  Future<void> _playVoice(MessageItem message) async {
    final url = message.contentAudioUrl;
    if (url == null) return;

    if (_playingMessageId == message.id) {
      await _audio.stopPlayback();
      setState(() => _playingMessageId = null);
      return;
    }

    setState(() => _playingMessageId = message.id);
    await _audio.playUrl(AppConfig.resolveUrl(url));
    if (mounted) {
      setState(() => _playingMessageId = null);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FC),
      appBar: AppBar(
        title: const Text(AppConfig.appTitle),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF111827),
        elevation: 0,
        actions: [
          IconButton(
            onPressed: _loading ? null : _loadMessages,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? _emptyView()
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final message = _messages[index];
                          return MessageBubble(
                            message: message,
                            isPlaying: _playingMessageId == message.id,
                            onPlayVoice: message.isVoice
                                ? () => _playVoice(message)
                                : null,
                          );
                        },
                      ),
          ),
          ChatInputBar(
            controller: _inputController,
            sending: _sending,
            recording: _recording,
            onSend: _sendText,
            onVoiceDown: _onVoiceDown,
            onVoiceUp: _onVoiceUp,
            onVoiceCancel: _onVoiceCancel,
            onCall: _openCall,
          ),
        ],
      ),
    );
  }

  Widget _emptyView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: const Color(0xFFE8EDFF),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Icon(
              Icons.smart_toy_outlined,
              size: 40,
              color: Color(0xFF4C6FFF),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            '你好，我是 AI 助手',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            '可以打字、发语音，或点击语音通话',
            style: TextStyle(color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }
}
