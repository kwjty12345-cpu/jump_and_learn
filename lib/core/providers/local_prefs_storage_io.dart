import 'dart:convert';
import 'dart:io';

class LocalPrefsStorage {
  static final Map<String, String> _cache = <String, String>{};
  static bool _loaded = false;
  static File? _file;

  static File? _resolveFile() {
    if (_file != null) return _file;
    try {
      _file = File('${Directory.systemTemp.path}/jump_and_learn_prefs.json');
      return _file;
    } catch (_) {
      return null;
    }
  }

  static void _ensureLoaded() {
    if (_loaded) return;
    _loaded = true;
    try {
      final file = _resolveFile();
      if (file != null && file.existsSync()) {
        final decoded = jsonDecode(file.readAsStringSync());
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            _cache['${entry.key}'] = '${entry.value}';
          }
        }
      }
    } catch (_) {}
  }

  static String? read(String key) {
    _ensureLoaded();
    return _cache[key];
  }

  static void write(String key, String value) {
    _ensureLoaded();
    _cache[key] = value;
    try {
      _resolveFile()?.writeAsStringSync(jsonEncode(_cache));
    } catch (_) {}
  }
}