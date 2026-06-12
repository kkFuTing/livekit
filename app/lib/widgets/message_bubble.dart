import 'package:flutter/material.dart';
import 'package:livekit_app/config/app_config.dart';
import 'package:livekit_app/models/message_item.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    this.onPlayVoice,
    this.isPlaying = false,
  });

  final MessageItem message;
  final VoidCallback? onPlayVoice;
  final bool isPlaying;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final bubbleColor = isUser
        ? const Color(0xFF4C6FFF)
        : const Color(0xFFF3F4F8);
    final textColor = isUser ? Colors.white : const Color(0xFF1F2937);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) _avatar(isAgent: true),
          if (!isUser) const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment:
                  isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: bubbleColor,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(16),
                      topRight: const Radius.circular(16),
                      bottomLeft: Radius.circular(isUser ? 16 : 4),
                      bottomRight: Radius.circular(isUser ? 4 : 16),
                    ),
                  ),
                  child: message.isVoice
                      ? _voiceContent(textColor)
                      : Text(
                          message.contentText ?? '',
                          style: TextStyle(
                            color: textColor,
                            fontSize: 16,
                            height: 1.4,
                          ),
                        ),
                ),
              ],
            ),
          ),
          if (isUser) const SizedBox(width: 8),
          if (isUser) _avatar(isAgent: false),
        ],
      ),
    );
  }

  Widget _voiceContent(Color textColor) {
    final seconds = ((message.durationMs ?? 0) / 1000).ceil();
    final audioUrl = message.contentAudioUrl == null
        ? null
        : AppConfig.resolveUrl(message.contentAudioUrl!);

    return InkWell(
      onTap: audioUrl == null ? null : onPlayVoice,
      borderRadius: BorderRadius.circular(8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill,
            color: textColor,
            size: 28,
          ),
          const SizedBox(width: 8),
          Text(
            '${seconds}s',
            style: TextStyle(color: textColor, fontSize: 16),
          ),
          if (message.contentText != null && message.contentText!.isNotEmpty) ...[
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                message.contentText!,
                style: TextStyle(
                  color: textColor.withValues(alpha: 0.85),
                  fontSize: 14,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _avatar({required bool isAgent}) {
    return CircleAvatar(
      radius: 18,
      backgroundColor:
          isAgent ? const Color(0xFFE8EDFF) : const Color(0xFF4C6FFF),
      child: Icon(
        isAgent ? Icons.smart_toy_outlined : Icons.person,
        size: 20,
        color: isAgent ? const Color(0xFF4C6FFF) : Colors.white,
      ),
    );
  }
}
