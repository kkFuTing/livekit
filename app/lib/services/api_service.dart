import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:livekit_app/config/app_config.dart';
import 'package:livekit_app/models/call_token.dart';
import 'package:livekit_app/models/message_item.dart';

class ApiException implements Exception {
  ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ApiService {
  ApiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = AppConfig.apiBaseUrl.replaceAll(RegExp(r'/+$'), '');
    final normalized = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$base$normalized').replace(queryParameters: query);
  }

  Future<T> _decode<T>(
    http.Response response,
    T Function(Map<String, dynamic> data) parser,
  ) async {
    Map<String, dynamic> body;
    try {
      body = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException('响应解析失败 (${response.statusCode})');
    }

    final code = body['code'] as int? ?? -1;
    final message = body['message'] as String? ?? '请求失败';
    if (code != 0) {
      throw ApiException(message);
    }

    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw ApiException('响应数据格式错误');
    }
    return parser(data);
  }

  Future<List<MessageItem>> fetchMessages() async {
    final response = await _client.get(
      _uri('/api/messages', {'sessionId': AppConfig.sessionId}),
    );
    final result = await _decode(response, (data) => data);
    final messages = result['messages'] as List<dynamic>? ?? [];
    return messages
        .map((e) => MessageItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<({MessageItem user, MessageItem agent})> sendText(String content) async {
    final response = await _client.post(
      _uri('/api/messages/text'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'sessionId': AppConfig.sessionId,
        'content': content,
      }),
    );
    final data = await _decode(response, (d) => d);
    return (
      user: MessageItem.fromJson(data['userMessage'] as Map<String, dynamic>),
      agent: MessageItem.fromJson(data['agentMessage'] as Map<String, dynamic>),
    );
  }

  Future<({MessageItem user, MessageItem agent})> sendVoice({
    required File file,
    required int durationMs,
  }) async {
    final request = http.MultipartRequest('POST', _uri('/api/messages/voice'));
    request.fields['sessionId'] = AppConfig.sessionId;
    request.fields['durationMs'] = durationMs.toString();
    request.files.add(await http.MultipartFile.fromPath('file', file.path));

    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    final data = await _decode(response, (d) => d);
    return (
      user: MessageItem.fromJson(data['userMessage'] as Map<String, dynamic>),
      agent: MessageItem.fromJson(data['agentMessage'] as Map<String, dynamic>),
    );
  }

  Future<CallToken> requestCallToken() async {
    final response = await _client.post(
      _uri('/api/call/token'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'sessionId': AppConfig.sessionId}),
    );
    final data = await _decode(response, (d) => d);
    return CallToken.fromJson(data);
  }

  Future<void> endCall(String roomId) async {
    final response = await _client.post(
      _uri('/api/call/end'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'roomId': roomId}),
    );
    await _decode(response, (d) => d);
  }
}
