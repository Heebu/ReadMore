import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'package:web/web.dart' as web;

typedef KeyDownCallback = void Function(String key, bool isInputFocused);

void focusElementById(String elementId) {
  try {
    Future.microtask(() {
      final el = web.document.getElementById(elementId);
      if (el != null && el.isA<web.HTMLElement>()) {
        (el as web.HTMLElement).focus();
      }
    });
  } catch (_) {}
}

void setInputValueById(String elementId, String value) {
  try {
    final el = web.document.getElementById(elementId);
    if (el == null) return;
    if (el.isA<web.HTMLInputElement>()) {
      final input = el as web.HTMLInputElement;
      if (input.value != value) {
        input.value = value;
      }
    } else if (el.isA<web.HTMLTextAreaElement>()) {
      final textarea = el as web.HTMLTextAreaElement;
      if (textarea.value != value) {
        textarea.value = value;
      }
    }
  } catch (_) {}
}

Object? addWindowKeyDownListener(KeyDownCallback onKeyDown) {
  try {
    return web.EventStreamProviders.keyDownEvent.forTarget(web.window).listen((web.KeyboardEvent event) {
      final activeTag = web.document.activeElement?.tagName.toUpperCase() ?? '';
      final isInputFocused =
          activeTag == 'INPUT' || activeTag == 'TEXTAREA' || activeTag == 'SELECT';
      onKeyDown(event.key, isInputFocused);
    });
  } catch (_) {
    return null;
  }
}

void removeWindowKeyDownListener(Object? subscription) {
  try {
    if (subscription is StreamSubscription) {
      subscription.cancel();
    }
  } catch (_) {}
}

Object? addWindowResizeListener(void Function() onResize) {
  try {
    return web.EventStreamProviders.resizeEvent.forTarget(web.window).listen((_) {
      onResize();
    });
  } catch (_) {
    return null;
  }
}

void removeWindowResizeListener(Object? subscription) {
  try {
    if (subscription is StreamSubscription) {
      subscription.cancel();
    }
  } catch (_) {}
}

String? extractInputValue(dynamic event, {String? elementId}) {
  try {
    if (elementId != null) {
      final el = web.document.getElementById(elementId);
      if (el != null) {
        if (el.isA<web.HTMLInputElement>()) {
          return (el as web.HTMLInputElement).value;
        }
        if (el.isA<web.HTMLTextAreaElement>()) {
          return (el as web.HTMLTextAreaElement).value;
        }
      }
    }
    if (event != null) {
      final ev = event as web.Event;
      final target = ev.target;
      if (target != null) {
        if (target.isA<web.HTMLInputElement>()) {
          return (target as web.HTMLInputElement).value;
        }
        if (target.isA<web.HTMLTextAreaElement>()) {
          return (target as web.HTMLTextAreaElement).value;
        }
      }
    }
    return null;
  } catch (_) {
    return null;
  }
}

String? extractKeyboardEventKey(dynamic event) {
  try {
    if (event == null) return null;
    final kb = event as web.KeyboardEvent;
    return kb.key;
  } catch (_) {
    return null;
  }
}

void stopEventPropagation(dynamic event) {
  try {
    if (event != null) {
      (event as web.Event).stopPropagation();
    }
  } catch (_) {}
}

const _themeKey = 'readmore_theme';

/// The reader's saved light/dark choice, else the device's
/// `prefers-color-scheme` setting.
bool? readThemePreference() {
  try {
    final saved = web.window.localStorage.getItem(_themeKey);
    if (saved == 'dark') return true;
    if (saved == 'light') return false;
    return web.window.matchMedia('(prefers-color-scheme: dark)').matches;
  } catch (_) {
    return null;
  }
}

void writeThemePreference(bool isDark) {
  try {
    web.window.localStorage.setItem(_themeKey, isDark ? 'dark' : 'light');
    web.document.documentElement?.setAttribute('data-theme', isDark ? 'dark' : 'light');
  } catch (_) {}
}

/// Pointer tracking for draggable widgets (FlartDart's pan callbacks carry no
/// coordinates). A drag starts on pointerdown inside `#handleId`; moves and
/// release are followed on the window so fast drags never lose the pointer.
Object? trackPointer({
  required String handleId,
  required void Function(double x, double y) onDragStart,
  required void Function(double x, double y) onDragMove,
  required void Function(double x, double y) onDragEnd,
  void Function(double x, double y)? onHover,
}) {
  try {
    var dragging = false;
    final subs = <StreamSubscription>[
      _pointer('pointerdown').forTarget(web.window).listen((e) {
        final target = e.target;
        if (target == null || !target.isA<web.Element>()) return;
        if ((target as web.Element).closest('#$handleId') == null) return;
        if (e.button != 0) return;
        e.preventDefault(); // no text selection or page scroll while dragging
        dragging = true;
        onDragStart(_cx(e), _cy(e));
      }),
      _pointer('pointermove').forTarget(web.window).listen((e) {
        final x = _cx(e), y = _cy(e);
        if (dragging) {
          onDragMove(x, y);
        } else {
          onHover?.call(x, y);
        }
      }),
      _pointer('pointerup').forTarget(web.window).listen((e) {
        if (!dragging) return;
        dragging = false;
        onDragEnd(_cx(e), _cy(e));
      }),
      _pointer('pointercancel').forTarget(web.window).listen((e) {
        if (!dragging) return;
        dragging = false;
        onDragEnd(_cx(e), _cy(e));
      }),
    ];
    return subs;
  } catch (_) {
    return null;
  }
}

void removePointerTracking(Object? handle) {
  if (handle is List<StreamSubscription>) {
    for (final s in handle) {
      s.cancel();
    }
  }
}

/// Sets inline styles directly (used for 60fps drag moves between rebuilds).
void setStylesById(String elementId, Map<String, String> styles) {
  try {
    final el = web.document.getElementById(elementId);
    if (el == null || !el.isA<web.HTMLElement>()) return;
    final style = (el as web.HTMLElement).style;
    styles.forEach((k, v) => style.setProperty(k, v));
  } catch (_) {}
}

(double, double) viewportSize() {
  try {
    return (web.window.innerWidth.toDouble(), web.window.innerHeight.toDouble());
  } catch (_) {
    return (1280, 800);
  }
}

String? readLocal(String key) {
  try {
    return web.window.localStorage.getItem(key);
  } catch (_) {
    return null;
  }
}

void writeLocal(String key, String value) {
  try {
    web.window.localStorage.setItem(key, value);
  } catch (_) {}
}

// Pointer coordinates can be fractional (zoom, high-DPI), but package:web
// types clientX/clientY as int, which throws on a fractional value. Read the
// raw JS number instead.
double _cx(web.PointerEvent e) => ((e as JSObject).getProperty('clientX'.toJS) as JSNumber).toDartDouble;
double _cy(web.PointerEvent e) => ((e as JSObject).getProperty('clientY'.toJS) as JSNumber).toDartDouble;

web.EventStreamProvider<web.PointerEvent> _pointer(String type) =>
    web.EventStreamProvider<web.PointerEvent>(type);

/// Scrolls a container to its end after the next paint (chat transcripts).
void scrollToBottomById(String elementId) {
  Future.delayed(const Duration(milliseconds: 30), () {
    try {
      final el = web.document.getElementById(elementId);
      if (el != null) el.scrollTop = el.scrollHeight.toDouble();
    } catch (_) {}
  });
}
