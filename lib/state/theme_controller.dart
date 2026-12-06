import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../brand.dart';

/// Light, dark or follow the phone, remembered between launches.
class ThemeController extends ChangeNotifier {
  static const _key = '${AppBrand.storagePrefix}.themeMode';

  ThemeMode mode = ThemeMode.system;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      mode = ThemeMode.values.firstWhere(
        (m) => m.name == prefs.getString(_key),
        orElse: () => ThemeMode.system,
      );
      notifyListeners();
    } catch (_) {
      // Keep following the phone.
    }
  }

  Future<void> setMode(ThemeMode m) async {
    mode = m;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, m.name);
    } catch (_) {
      // Applies for this session only.
    }
  }
}
