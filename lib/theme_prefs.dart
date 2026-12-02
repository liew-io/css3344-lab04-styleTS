import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract final class ThemePrefs {
  static const _key = 'app_theme_mode';
  static const _storage = FlutterSecureStorage();

  static Future<bool> loadThemeMode() async =>
      (await _storage.read(key: _key)) != 'light';

  static Future<void> saveThemeMode(bool isDarkMode) =>
      _storage.write(key: _key, value: isDarkMode ? 'dark' : 'light');
}
