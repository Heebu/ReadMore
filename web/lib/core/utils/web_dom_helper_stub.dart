typedef KeyDownCallback = void Function(String key, bool isInputFocused);

void focusElementById(String elementId) {}

void setInputValueById(String elementId, String value) {}

Object? addWindowKeyDownListener(KeyDownCallback onKeyDown) => null;

void removeWindowKeyDownListener(Object? subscription) {}

Object? addWindowResizeListener(void Function() onResize) => null;

void removeWindowResizeListener(Object? subscription) {}

String? extractInputValue(dynamic event, {String? elementId}) => null;

String? extractKeyboardEventKey(dynamic event) => null;

void stopEventPropagation(dynamic event) {}

/// Saved light/dark choice, else the device setting. Null off the web.
bool? readThemePreference() => null;

void writeThemePreference(bool isDark) {}

/// Pointer tracking for draggable widgets. Returns a handle for
/// [removePointerTracking]. No-op off the web.
Object? trackPointer({
  required String handleId,
  required void Function(double x, double y) onDragStart,
  required void Function(double x, double y) onDragMove,
  required void Function(double x, double y) onDragEnd,
  void Function(double x, double y)? onHover,
}) =>
    null;

void removePointerTracking(Object? handle) {}

void setStylesById(String elementId, Map<String, String> styles) {}

(double, double) viewportSize() => (1280, 800);

String? readLocal(String key) => null;

void writeLocal(String key, String value) {}

void scrollToBottomById(String elementId) {}
