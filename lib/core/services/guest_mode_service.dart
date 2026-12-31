import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists whether the user opted to bypass Supabase login and run in
/// local-only Guest Mode (AI Hub, SQLite tools, Cactus/GGUF edge runtime).
class GuestModeService extends ChangeNotifier {
  static const String _prefKey = 'locallm_guest_mode';

  bool _isGuest = false;
  bool _initialized = false;

  bool get isGuest => _isGuest;
  bool get initialized => _initialized;

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_prefKey) ?? false;
      if (_isGuest != saved) {
        _isGuest = saved;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[LocaLLM/GuestMode] Failed loading preference: $e');
    } finally {
      _initialized = true;
    }
  }

  Future<void> enableGuestMode() async {
    if (_isGuest) return;
    _isGuest = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, true);
    } catch (e) {
      debugPrint('[LocaLLM/GuestMode] Failed saving preference: $e');
    }
  }

  Future<void> disableGuestMode() async {
    if (!_isGuest) return;
    _isGuest = false;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, false);
    } catch (e) {
      debugPrint('[LocaLLM/GuestMode] Failed clearing preference: $e');
    }
  }
}
