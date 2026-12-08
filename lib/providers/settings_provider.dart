import 'package:flutter/material.dart';

import '../services/preferences_service.dart';

class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._preferences) {
    ready = _load();
  }

  final PreferencesService _preferences;
  late final Future<void> ready;
  ThemeMode _themeMode = ThemeMode.system;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _disposed = false;
  Object? _error;

  ThemeMode get themeMode => _themeMode;
  bool get isBusy => _isLoading || _isSaving;
  Object? get error => _error;

  Future<void> _load() async {
    try {
      _themeMode = await _preferences.readThemeMode();
    } catch (error) {
      _error = error;
    } finally {
      _isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Serializes writes and only changes the UI after persistence succeeds.
  Future<bool> setThemeMode(ThemeMode mode) async {
    if (_disposed || isBusy) return false;
    _isSaving = true;
    _error = null;
    notifyListeners();
    try {
      await _preferences.writeThemeMode(mode);
      _themeMode = mode;
      return true;
    } catch (error) {
      _error = error;
      return false;
    } finally {
      _isSaving = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
