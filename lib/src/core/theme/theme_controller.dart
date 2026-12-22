import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _prefsKey = 'ajerni_theme_mode';

/// Persists the customer's chosen appearance (`system`, `light`, or `dark`).
class ThemeController extends StateNotifier<ThemeMode> {
  ThemeController() : super(ThemeMode.system) {
    _restore();
  }

  bool _explicitChoice = false;

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || _explicitChoice) return;
    final saved = prefs.getString(_prefsKey);
    if (saved == null) return;
    state = switch (saved) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _explicitChoice = true;
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, mode.name);
  }
}

final themeControllerProvider =
    StateNotifierProvider<ThemeController, ThemeMode>(
      (ref) => ThemeController(),
    );
