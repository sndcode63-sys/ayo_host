import 'package:ayo_host/core/config/api_config.dart';
import 'package:ayo_host/data/services/api_client.dart';
import 'package:ayo_host/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('App boots into the red splash screen',
      (WidgetTester tester) async {
    await ApiClient.initialize();
    await tester.pumpWidget(const AyoHostApp());

    expect(find.text('AYO'), findsOneWidget);

    // Let the splash auto-navigation timer complete (600ms animation).
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 300));
  });
}
