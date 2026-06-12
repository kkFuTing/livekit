import 'package:flutter/material.dart';

class ChatInputBar extends StatelessWidget {
  const ChatInputBar({
    super.key,
    required this.controller,
    required this.sending,
    required this.recording,
    required this.onSend,
    required this.onVoiceDown,
    required this.onVoiceUp,
    required this.onVoiceCancel,
    required this.onCall,
  });

  final TextEditingController controller;
  final bool sending;
  final bool recording;
  final VoidCallback onSend;
  final VoidCallback onVoiceDown;
  final VoidCallback onVoiceUp;
  final VoidCallback onVoiceCancel;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        12,
        8,
        12,
        8 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (recording)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1F0),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                '松开发送，上滑取消',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFFE53935)),
              ),
            ),
          TextField(
            controller: controller,
            minLines: 1,
            maxLines: 4,
            enabled: !sending && !recording,
            decoration: InputDecoration(
              hintText: '输入文字...',
              filled: true,
              fillColor: const Color(0xFFF5F6FA),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide.none,
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _VoiceHoldButton(
                recording: recording,
                enabled: !sending,
                onDown: onVoiceDown,
                onUp: onVoiceUp,
                onCancel: onVoiceCancel,
              ),
              const SizedBox(width: 12),
              _ActionButton(
                icon: Icons.phone_in_talk,
                label: '语音通话',
                color: const Color(0xFF10B981),
                onTap: sending || recording ? null : onCall,
              ),
              const Spacer(),
              FilledButton(
                onPressed: sending || recording ? null : onSend,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF4C6FFF),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                ),
                child: sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('发送'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VoiceHoldButton extends StatelessWidget {
  const _VoiceHoldButton({
    required this.recording,
    required this.enabled,
    required this.onDown,
    required this.onUp,
    required this.onCancel,
  });

  final bool recording;
  final bool enabled;
  final VoidCallback onDown;
  final VoidCallback onUp;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPressStart: enabled ? (_) => onDown() : null,
      onLongPressEnd: enabled ? (_) => onUp() : null,
      onLongPressMoveUpdate: enabled
          ? (details) {
              if (details.localOffsetFromOrigin.dy < -40) {
                onCancel();
              }
            }
          : null,
      child: _ActionButton(
        icon: recording ? Icons.mic : Icons.mic_none,
        label: recording ? '录音中' : '按住说话',
        color: recording ? const Color(0xFFE53935) : const Color(0xFF6B7280),
        onTap: null,
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          children: [
            Icon(icon, color: onTap == null ? Colors.grey : color),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: onTap == null ? Colors.grey : color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
