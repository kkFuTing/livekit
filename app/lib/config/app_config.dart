import 'dart:io';

class AppConfig {
  AppConfig._();

  static const sessionId = 'default-session';
  static const appTitle = 'AI 语音助手';

  /// 真机调试时改为电脑局域网 IP，例如 http://192.168.1.100:8000
  static String get apiBaseUrl {
    const override = String.fromEnvironment('API_BASE_URL');
    if (override.isNotEmpty) return override;

    if (Platform.isAndroid) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://127.0.0.1:8000';
  }

  static String resolveUrl(String path) {
    if (path.startsWith('http')) return path;
    final base = apiBaseUrl.replaceAll(RegExp(r'/+$'), '');
    final normalized = path.startsWith('/') ? path : '/$path';
    return '$base$normalized';
  }

  static String resolveLiveKitUrl(String url) {
    const override = String.fromEnvironment('LIVEKIT_URL');
    if (override.isNotEmpty) return override;

    if (Platform.isAndroid && url.contains('127.0.0.1')) {
      return url.replaceFirst('127.0.0.1', '10.0.2.2');
    }
    return url;
  }
}
