import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../brand.dart';

/// Whether the first-launch walkthrough has been seen, remembered between launches.
class OnboardingController extends ChangeNotifier {
  static const _key = '${AppBrand.storagePrefix}.onboarded';

  bool loaded = false;
  bool seen = false;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      seen = prefs.getBool(_key) ?? false;
    } catch (_) {
      // Show the walkthrough.
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> finish() async {
    seen = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, true);
    } catch (_) {
      // Shows again next launch.
    }
  }
}
