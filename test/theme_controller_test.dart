import 'package:ajerni_app/src/core/theme/theme_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('closing a scope while restoring saved appearance is safe', () async {
    SharedPreferences.setMockInitialValues({'ajerni_theme_mode': 'light'});
    await SharedPreferences.getInstance();
    final container = ProviderContainer();
    container.read(themeControllerProvider);
    container.dispose();
    await Future<void>.delayed(Duration.zero);
  });

  test(
    'an explicit appearance choice wins over pending startup restore',
    () async {
      SharedPreferences.setMockInitialValues({'ajerni_theme_mode': 'light'});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final seen = <ThemeMode>[];
      container.listen(themeControllerProvider, (_, mode) => seen.add(mode));
      final controller = container.read(themeControllerProvider.notifier);
      await controller.setThemeMode(ThemeMode.dark);
      expect(seen, [ThemeMode.dark]);
      expect(container.read(themeControllerProvider), ThemeMode.dark);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('ajerni_theme_mode'), 'dark');
    },
  );
}
