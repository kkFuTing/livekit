class CallToken {
  const CallToken({
    required this.token,
    required this.roomId,
    required this.url,
    required this.identity,
    required this.sessionId,
  });

  final String token;
  final String roomId;
  final String url;
  final String identity;
  final String sessionId;

  factory CallToken.fromJson(Map<String, dynamic> json) {
    return CallToken(
      token: json['token'] as String? ?? '',
      roomId: json['roomId'] as String? ?? '',
      url: json['url'] as String? ?? '',
      identity: json['identity'] as String? ?? '',
      sessionId: json['sessionId'] as String? ?? '',
    );
  }
}
