import 'package:flutter/foundation.dart';

class AppDiagnostics {
  AppDiagnostics._();

  static final List<String> errors = [];
  static final DateTime boot = DateTime.now();

  static String get lastError =>
      errors.isEmpty ? 'sin errores' : errors.last;

  static void install() {
    FlutterError.onError = (details) {
      _record('FlutterError: ${details.exceptionAsString()}\n'
          '${_stack(details.stack)}');
      FlutterError.presentError(details);
    };
    PlatformDispatcher.instance.onError = (e, st) {
      _record('async: $e\n${_stack(st)}');
      return true;
    };
  }

  static String _stack(dynamic stack) {
    final s = stack?.toString() ?? '';
    final lines = s.split('\n').where((l) => l.trim().isNotEmpty).take(4);
    return lines.join('\n');
  }

  static void _record(String msg) {
    errors.add('[${DateTime.now().difference(boot).inSeconds}s] $msg');
    if (errors.length > 20) errors.removeAt(0);
  }
}
