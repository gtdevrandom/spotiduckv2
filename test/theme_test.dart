import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spoti_duck/theme/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('SpotiDuck dark theme exposes the design tokens', () {
    final theme = AppTheme.dark;

    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, AppColors.background);
    expect(theme.colorScheme.primary, AppColors.accent);
    expect(theme.colorScheme.surface, AppColors.surface);
    expect(theme.appBarTheme.backgroundColor, Colors.transparent);
    expect(theme.navigationBarTheme.indicatorColor, Colors.transparent);
  });

  test('Text styles use the Spotify-like sizing scale', () {
    expect(AppTextStyles.screenTitle.fontSize, 24);
    expect(AppTextStyles.sectionTitle.fontSize, 22);
    expect(AppTextStyles.trackTitle.fontSize, 16);
    expect(AppTextStyles.subtitle.fontSize, 14);
    expect(AppTextStyles.caption.fontSize, 12);
  });
}
