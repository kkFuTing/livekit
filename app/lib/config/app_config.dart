import 'dart:io';

class AppConfig {
  AppConfig._();

  static const sessionId = 'default-session';
  static const appTitle = 'AI 语音助手';

  /// 真机调试时改为电脑局域网 IP，例如 http://192.168.1.100:8000
  static String get apiBaseUrl {
    const override = String.fromEnvironment('API_BASE_URL');
    if (override.isNotEmpty) return override;

    return 'http://192.168.3.150:8000'; //真机器
    //   if (Platform.isAndroid) {
    //     return 'http://10.0.2.2:8000';//仅 Android 模拟器，表示宿主机 127.0.0.1
    //   }
    //   return 'http://127.0.0.1:8000';//仅 iOS 模拟器 / 本机
    // }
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

    if (!url.contains('127.0.0.1') && !url.contains('localhost')) {
      return url;
    }

    final apiHost = Uri.tryParse(apiBaseUrl)?.host ?? '';
    if (apiHost.isNotEmpty &&
        apiHost != '127.0.0.1' &&
        apiHost != 'localhost') {
      return url
          .replaceFirst('127.0.0.1', apiHost)
          .replaceFirst('localhost', apiHost);
    }

    if (Platform.isAndroid) {
      return url.replaceFirst('127.0.0.1', '10.0.2.2');
    }
    return url;
  }
}
