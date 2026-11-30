import 'package:flutter/foundation.dart';

/// Prevents asynchronous HTTP/timer callbacks from calling [notifyListeners]
/// after a [ChangeNotifier] ViewModel has been disposed.
mixin SafeChangeNotifier on ChangeNotifier {
  bool _isDisposed = false;

  bool get isDisposed => _isDisposed;

  @override
  void notifyListeners() {
    if (!_isDisposed) {
      super.notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
