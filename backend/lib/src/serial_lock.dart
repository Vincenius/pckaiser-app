import 'dart:async';

/// Runs operations on the same key one after the other, so two requests
/// cannot overwrite each other's saved document.
class SerialLock {
  final Map<String, Future<void>> _tails = {};

  Future<T> run<T>(String key, Future<T> Function() body) async {
    final previous = _tails[key];
    final gate = Completer<void>();
    _tails[key] = gate.future;
    try {
      await previous;
      return await body();
    } finally {
      gate.complete();
      if (identical(_tails[key], gate.future)) _tails.remove(key);
    }
  }
}
