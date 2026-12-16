import 'dart:js_interop';

@JS('window.localStorage')
external _WebStorage? get _localStorage;

extension type _WebStorage._(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
}

class LocalPrefsStorage {
  static String? read(String key) {
    try {
      return _localStorage?.getItem(key);
    } catch (_) {
      return null;
    }
  }

  static void write(String key, String value) {
    try {
      _localStorage?.setItem(key, value);
    } catch (_) {}
  }
}