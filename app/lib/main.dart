import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:livekit_app/pages/chat_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const LiveKitApp());
}

class LiveKitApp extends StatelessWidget {
  const LiveKitApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI 语音助手',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4C6FFF)),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF8F9FC),
      ),
      home: const ChatPage(),
    );
  }
}
