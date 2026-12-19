import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spoti_duck/theme/theme.dart';
import 'package:spoti_duck/widgets/shelf_card.dart';
import 'package:spoti_duck/widgets/shortcut_tile.dart';

void main() {
  testWidgets('shortcut tile exposes its title and artwork', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: ShortcutTile(
            title: 'Midnight Drive',
            artwork: const ColoredBox(
              color: AppColors.surface,
              child: Icon(Icons.music_note),
            ),
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.text('Midnight Drive'), findsOneWidget);
    expect(find.byIcon(Icons.music_note), findsOneWidget);
  });

  testWidgets('shelf card renders title and subtitle', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: ShelfCard(
            title: 'Afterglow',
            subtitle: 'Demo Artist',
            artwork: const ColoredBox(
              color: AppColors.surface,
              child: Icon(Icons.album),
            ),
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.text('Afterglow'), findsOneWidget);
    expect(find.text('Demo Artist'), findsOneWidget);
  });
}
