import 'package:flutter_test/flutter_test.dart';
import 'package:wasl_mobile/core/config/env.dart';
import 'package:wasl_mobile/core/theme/app_colors.dart';
import 'package:wasl_mobile/core/theme/app_theme.dart';

void main() {
  test('brand colors match the spec', () {
    expect(AppColors.violet.toARGB32(), 0xFF6D28D9);
    expect(AppColors.cyan.toARGB32(), 0xFF00C2FF);
    expect(AppColors.pink.toARGB32(), 0xFFF02DB5);
    expect(AppColors.navy.toARGB32(), 0xFF101225);
  });

  test('themes use Material 3 and brand primary in light mode', () {
    expect(AppTheme.light().useMaterial3, isTrue);
    expect(AppTheme.light().colorScheme.primary, AppColors.violet);
  });

  test('Env is unconfigured without dart-defines', () {
    expect(Env.isConfigured, isFalse);
  });
}
