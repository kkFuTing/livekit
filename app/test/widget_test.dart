import 'package:flutter_test/flutter_test.dart';
import 'package:livekit_app/main.dart';

void main() {
  testWidgets('App launches chat page', (tester) async {
    await tester.pumpWidget(const LiveKitApp());
    expect(find.text('AI 语音助手'), findsOneWidget);
  });
}
