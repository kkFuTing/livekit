class MessageItem {
  const MessageItem({
    required this.id,
    required this.role,
    required this.type,
    this.contentText,
    this.contentAudioUrl,
    this.durationMs,
    required this.createdAt,
  });

  final String id;
  final String role;
  final String type;
  final String? contentText;
  final String? contentAudioUrl;
  final int? durationMs;
  final String createdAt;

  bool get isUser => role == 'user';
  bool get isAgent => role == 'agent';
  bool get isText => type == 'text';
  bool get isVoice => type == 'voice';

  factory MessageItem.fromJson(Map<String, dynamic> json) {
    return MessageItem(
      id: json['id'] as String? ?? '',
      role: json['role'] as String? ?? 'user',
      type: json['type'] as String? ?? 'text',
      contentText: json['contentText'] as String?,
      contentAudioUrl: json['contentAudioUrl'] as String?,
      durationMs: json['durationMs'] as int?,
      createdAt: json['createdAt'] as String? ?? '',
    );
  }

  MessageItem copyWith({
    String? contentText,
  }) {
    return MessageItem(
      id: id,
      role: role,
      type: type,
      contentText: contentText ?? this.contentText,
      contentAudioUrl: contentAudioUrl,
      durationMs: durationMs,
      createdAt: createdAt,
    );
  }
}
