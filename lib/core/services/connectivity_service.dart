import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/ai_gateway_config.dart';

/// Tracks network reachability and user-selected [InferenceMode] across LocaLLM.
class ConnectivityService extends ChangeNotifier {
  static const String _modePrefKey = 'locallm_inference_mode';

  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  bool _hasNetwork = true;
  InferenceMode _mode = InferenceMode.auto;

  bool get hasNetwork => _hasNetwork;
  InferenceMode get mode => _mode;

  /// Effective decision whether cloud calls should be attempted right now.
  bool get shouldAttemptCloud {
    switch (_mode) {
      case InferenceMode.offlineLocal:
        return false;
      case InferenceMode.cloudOnly:
        return true;
      case InferenceMode.auto:
        return _hasNetwork;
    }
  }

  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedMode = prefs.getString(_modePrefKey);
      if (savedMode != null) {
        _mode = InferenceMode.values.firstWhere(
          (m) => m.name == savedMode,
          orElse: () => InferenceMode.auto,
        );
      }
    } catch (e) {
      debugPrint('[LocaLLM/Connectivity] Failed reading mode preference: $e');
    }

    try {
      final results = await _connectivity.checkConnectivity();
      _updateFromResults(results);
      _subscription ??= _connectivity.onConnectivityChanged.listen(_updateFromResults);
    } catch (e) {
      debugPrint('[LocaLLM/Connectivity] Connectivity check unavailable: $e');
    }
  }

  Future<bool> checkOnlineNow() async {
    try {
      final results = await _connectivity.checkConnectivity();
      _updateFromResults(results);
    } catch (_) {}
    return _hasNetwork;
  }

  Future<void> setInferenceMode(InferenceMode newMode) async {
    if (_mode == newMode) return;
    _mode = newMode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_modePrefKey, newMode.name);
    } catch (e) {
      debugPrint('[LocaLLM/Connectivity] Failed persisting mode: $e');
    }
  }

  void _updateFromResults(List<ConnectivityResult> results) {
    final online = results.any((r) => r != ConnectivityResult.none);
    if (online != _hasNetwork) {
      _hasNetwork = online;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
