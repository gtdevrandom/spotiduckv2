import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spoti_duck/app.dart';
import 'package:spoti_duck/audio_handler.dart';

class _TestAudioHandler extends BaseAudioHandler {}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    audioHandler = _TestAudioHandler();
  });

  testWidgets('search filters the demo catalog', (tester) async {
    await tester.pumpWidget(const SpotiDuckApp());
    await tester.tap(find.text('Recherche'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Luna');
    await tester.pump();

    expect(find.text('Midnight Drive'), findsOneWidget);
    expect(find.text('Afterglow'), findsNothing);
  });
}
