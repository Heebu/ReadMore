import 'dart:async';
import 'dart:math' as math;

import 'package:flartdart/flartdart.dart';
import 'package:news_models/news_models.dart';

import '../../../viewmodels/news_app_viewmodel.dart';
import '../../theme/app_theme.dart';
import '../../theme/motion_widgets.dart';
import '../../utils/web_dom_helper.dart';
import '../app_text_field.dart';
import 'assistant_actions.dart';
import 'assistant_brain.dart';

/// Scoop: a floating, draggable news assistant with a personality.
///
/// * Tap: open the chat panel. Double-tap: jump. Triple-tap: it giggles.
/// * Drag it anywhere; the spot is remembered. Fling it and it slides.
/// * Shake it hard and it passes out for a few seconds.
/// * Drag it around too much and it complains, gets grumpy, then runs off.
/// * Its eyes follow the pointer; it blinks, bobs, and falls asleep when idle.
///
/// FlartDart widgets draw everything. Pointer coordinates (which FlartDart's
/// pan callbacks don't provide) come from `trackPointer`, and looping
/// keyframe animations from CSS classes in web/index.html.
class AssistantBuddy extends StatefulWidget {
  const AssistantBuddy({required this.vm, required this.isMobile, super.key});

  final NewsAppViewModel vm;
  final bool isMobile;

  @override
  State<AssistantBuddy> createState() => _AssistantBuddyState();
}

enum _Mood { idle, happy, surprised, grumpy, dizzy, sleeping, tickled }

class _ChatMessage {
  _ChatMessage(this.fromUser, this.text, {this.stories = const []});
  final bool fromUser;
  final String text;
  final List<Article> stories;
}

class _AssistantBuddyState extends State<AssistantBuddy> {
  static const _posKey = 'readmore_buddy_pos';
  static const _brain = AssistantBrain();
  final _rand = math.Random();

  double get _size => widget.isMobile ? 56 : 64;

  // Position (top-left, viewport px).
  double _x = 0, _y = 0;
  bool _placed = false;

  // Drag state.
  bool _dragging = false;
  double _grabDx = 0, _grabDy = 0;
  double _startX = 0, _startY = 0;
  DateTime _downAt = DateTime.now();
  double _dragDistance = 0;
  double _lastPx = 0, _lastPy = 0;
  int _lastSignX = 0, _lastSignY = 0;
  final _reversals = <DateTime>[];
  final _samples = <(DateTime, double, double)>[];
  bool _complainedThisDrag = false;

  // Personality.
  _Mood _mood = _Mood.idle;
  double _annoyance = 0;
  int _annoyLevel = 0;
  String? _bubble;
  int _bubbleId = 0;
  String _oneShot = ''; // squash / jump / giggle / wobble
  int _oneShotId = 0;
  double _turns = 0;
  DateTime _lastActivity = DateTime.now();
  DateTime _lastHoverPerk = DateTime.fromMillisecondsSinceEpoch(0);
  bool _hovering = false;
  bool? _lastDark;

  // Taps (single = chat, double = jump, triple = tickle).
  int _taps = 0;
  Timer? _tapTimer;

  // Chat.
  bool _open = false;
  bool _thinking = false;
  String _draft = '';
  final _messages = <_ChatMessage>[];

  Object? _pointer;
  Object? _resize;
  Timer? _bubbleTimer, _moodTimer, _tick, _greetTimer, _breakingTimer;

  // ---------------------------------------------------------------- lifecycle

  @override
  void initState() {
    super.initState();
    _restorePosition();
    _pointer = trackPointer(
      handleId: 'rm-buddy-body',
      onDragStart: _onDragStart,
      onDragMove: _onDragMove,
      onDragEnd: _onDragEnd,
      onHover: _onHover,
    );
    _resize = addWindowResizeListener(() {
      if (!mounted) return;
      _clampAndSave();
      setState(() {});
    });
    // Every 2s: cool off annoyance, doze off when nobody has been around.
    _tick = Timer.periodic(const Duration(seconds: 2), (_) => _onTick());
    _greetTimer = Timer(const Duration(milliseconds: 1400), () {
      final h = DateTime.now().hour;
      final hello = h < 12 ? 'Good morning!' : (h < 17 ? 'Good afternoon!' : 'Good evening!');
      _say('$hello I\'m Scoop. Tap me for help, or drag me anywhere.', mood: _Mood.happy, seconds: 5);
    });
    _breakingTimer = Timer(const Duration(seconds: 9), () {
      if (widget.vm.breakingArticles.isNotEmpty && !_open && _mood == _Mood.idle) {
        _say('Psst… there\'s breaking news. Tap me.', mood: _Mood.surprised);
      }
    });
  }

  @override
  void dispose() {
    removePointerTracking(_pointer);
    removeWindowResizeListener(_resize);
    for (final t in [_bubbleTimer, _moodTimer, _tick, _greetTimer, _breakingTimer, _tapTimer]) {
      t?.cancel();
    }
    super.dispose();
  }

  // ----------------------------------------------------------------- position

  void _restorePosition() {
    final (vw, vh) = viewportSize();
    final saved = readLocal(_posKey)?.split(',');
    final sx = saved != null && saved.length == 2 ? double.tryParse(saved[0]) : null;
    final sy = saved != null && saved.length == 2 ? double.tryParse(saved[1]) : null;
    _x = sx ?? vw - _size - 24;
    _y = sy ?? vh - _size - 130; // clear of the audio player
    _placed = true;
    _clamp();
  }

  void _clamp() {
    final (vw, vh) = viewportSize();
    _x = _x.clamp(8, math.max(8, vw - _size - 8)).toDouble();
    // Keep clear of the docked audio player at the bottom.
    _y = _y.clamp(8, math.max(8, vh - _size - 96)).toDouble();
  }

  void _clampAndSave() {
    _clamp();
    writeLocal(_posKey, '${_x.round()},${_y.round()}');
  }

  bool get _onRightSide => _x + _size / 2 > viewportSize().$1 / 2;
  bool get _inLowerHalf => _y + _size / 2 > viewportSize().$2 / 2;

  // --------------------------------------------------------------------- drag

  void _onDragStart(double px, double py) {
    if (!mounted) return;
    _lastActivity = DateTime.now();
    _dragging = true;
    _grabDx = px - _x;
    _grabDy = py - _y;
    _startX = px;
    _startY = py;
    _lastPx = px;
    _lastPy = py;
    _downAt = DateTime.now();
    _dragDistance = 0;
    _lastSignX = 0;
    _lastSignY = 0;
    _reversals.clear();
    _samples
      ..clear()
      ..add((DateTime.now(), px, py));
    _complainedThisDrag = false;
  }

  void _onDragMove(double px, double py) {
    if (!_dragging || !mounted) return;
    final now = DateTime.now();
    final dx = px - _lastPx, dy = py - _lastPy;
    _dragDistance += math.sqrt(dx * dx + dy * dy);
    _lastPx = px;
    _lastPy = py;
    _samples.add((now, px, py));
    _samples.removeWhere((s) => now.difference(s.$1).inMilliseconds > 100);

    final moved = (px - _startX).abs() + (py - _startY).abs();
    if (moved < 6) return; // still a tap

    if (_mood == _Mood.dizzy) return; // out cold: can't be dragged

    // First real movement: grabbed!
    if (_mood != _Mood.surprised && _mood != _Mood.grumpy) {
      _setMood(_Mood.surprised);
    }

    _x = px - _grabDx;
    _y = py - _grabDy;
    _clamp();
    // Move the element directly for smooth 60fps dragging; state catches up
    // on the next rebuild.
    final lookX = (dx * 0.6).clamp(-4, 4), lookY = (dy * 0.6).clamp(-4, 4);
    setStylesById('rm-buddy', {
      'left': '${_x}px',
      'top': '${_y}px',
      'transition': 'none',
      '--px': '${lookX}px',
      '--py': '${lookY}px',
    });

    // Shake detection: rapid direction reversals.
    void reversal(double d, int last, void Function(int) set) {
      if (d.abs() < 3) return;
      final sign = d > 0 ? 1 : -1;
      if (last != 0 && sign != last) _reversals.add(now);
      set(sign);
    }

    reversal(dx, _lastSignX, (s) => _lastSignX = s);
    reversal(dy, _lastSignY, (s) => _lastSignY = s);
    _reversals.removeWhere((t) => now.difference(t).inMilliseconds > 1400);
    if (_reversals.length >= 7) {
      _faint();
      return;
    }

    // Long drags get commentary.
    if (!_complainedThisDrag && now.difference(_downAt).inMilliseconds > 4500) {
      _complainedThisDrag = true;
      _say(_pick(['Are we there yet?', 'Where are we going?', 'I get carsick, you know.']), mood: _Mood.surprised);
    }
  }

  void _onDragEnd(double px, double py) {
    if (!_dragging || !mounted) return;
    _dragging = false;
    final moved = (px - _startX).abs() + (py - _startY).abs();
    final held = DateTime.now().difference(_downAt).inMilliseconds;

    if (moved < 6 && held < 450) {
      _onTap();
      return;
    }
    if (_mood == _Mood.dizzy) return;

    // Fling: keep sliding in the throw direction.
    var flung = false;
    if (_samples.length >= 2) {
      final a = _samples.first, b = _samples.last;
      final dt = math.max(1, b.$1.difference(a.$1).inMilliseconds);
      final vx = (b.$2 - a.$2) / dt, vy = (b.$3 - a.$3) / dt;
      final speed = math.sqrt(vx * vx + vy * vy);
      if (speed > 1.4) {
        flung = true;
        _x += vx * 140;
        _y += vy * 140;
        _turns += vx >= 0 ? 1 : -1;
      }
    }
    _clampAndSave();

    _annoyance += _dragDistance / 900 + 0.6;
    final level = _annoyance > 7 ? 3 : (_annoyance > 4.5 ? 2 : (_annoyance > 2.5 ? 1 : 0));
    _oneShot = 'squash';
    _oneShotId++;

    if (level > _annoyLevel) {
      _annoyLevel = level;
      if (level == 1) {
        _say(_pick(['Hey, easy!', 'I\'m not a hockey puck.', 'Personal space, please.']), mood: _Mood.surprised);
      } else if (level == 2) {
        _oneShot = 'wobble';
        _say(_pick(['Okay, that\'s enough moving me.', 'Stop! I\'m getting dizzy.', 'Do I look like a mouse cursor?']), mood: _Mood.grumpy, seconds: 4);
      } else {
        _runAway();
        return;
      }
    } else if (flung) {
      _say(_pick(['Wheee!', 'Weeeeee!', 'Again! …no, wait.']), mood: _Mood.happy, seconds: 2);
    } else {
      _setMood(_annoyLevel >= 2 ? _Mood.grumpy : _Mood.idle);
    }
    setState(() {});
  }

  void _runAway() {
    final (vw, vh) = viewportSize();
    _x = _onRightSide ? 16 : vw - _size - 16;
    _y = _inLowerHalf ? 90 : vh - _size - 130;
    _clampAndSave();
    _annoyance = 2.6;
    _annoyLevel = 1;
    _oneShot = 'jump';
    _oneShotId++;
    _say('That\'s it, I\'m moving over here!', mood: _Mood.grumpy, seconds: 4);
  }

  void _faint() {
    _dragging = false;
    _reversals.clear();
    _annoyance = 0;
    _annoyLevel = 0;
    _clampAndSave();
    _turns += 0.25; // keel over
    _setMood(_Mood.dizzy, holdSeconds: 6, then: () {
      _turns -= 0.25;
      _oneShot = 'jump';
      _oneShotId++;
      _say(_pick(['Whoa… who turned off gravity?', 'Did anyone get the number of that cursor?', 'I saw stars. Literal stars.']), mood: _Mood.surprised, seconds: 4);
    });
    _say('x_x', seconds: 6, keepMood: true);
  }

  // --------------------------------------------------------------------- taps

  void _onTap() {
    _lastActivity = DateTime.now();
    if (_mood == _Mood.dizzy) {
      _say('Five more minutes…', keepMood: true);
      return;
    }
    if (_mood == _Mood.sleeping) {
      _oneShot = 'jump';
      _oneShotId++;
      _say('Huh? I\'m awake! I\'m awake!', mood: _Mood.surprised);
      return;
    }
    _taps++;
    _tapTimer?.cancel();
    if (_taps >= 3) {
      _taps = 0;
      _oneShot = 'giggle';
      _oneShotId++;
      _open = false;
      _say(_pick(['Hehe, that tickles!', 'Stop it! Hahaha!', 'I\'m ticklish there!']), mood: _Mood.tickled, seconds: 3);
      return;
    }
    _tapTimer = Timer(const Duration(milliseconds: 260), () {
      if (!mounted) return;
      final taps = _taps;
      _taps = 0;
      if (taps == 2) {
        _oneShot = 'jump';
        _oneShotId++;
        _say('Boing!', mood: _Mood.happy, seconds: 2);
      } else {
        _toggleChat();
      }
    });
  }

  void _toggleChat() {
    setState(() {
      _open = !_open;
      _bubble = null;
      if (_open && _messages.isEmpty) {
        _messages.add(_ChatMessage(
          false,
          'Hi! I\'m Scoop. I can find stories, open sections, check prices and the weather, '
          'or switch the theme. What do you need?',
        ));
      }
      _mood = _open ? _Mood.happy : _Mood.idle;
    });
    if (_open) scrollToBottomById('rm-chat-log');
  }

  // -------------------------------------------------------------------- hover

  void _onHover(double px, double py) {
    if (!mounted || !_placed) return;
    final cx = _x + _size / 2, cy = _y + _size * 0.42;
    final dx = px - cx, dy = py - cy;
    final dist = math.sqrt(dx * dx + dy * dy);
    final now = DateTime.now();

    // Eyes follow the pointer (direct style write: no rebuild per move).
    if (_mood != _Mood.dizzy && _mood != _Mood.sleeping && dist > 0) {
      final k = math.min(1.0, dist / 120) * 3.6;
      setStylesById('rm-buddy', {'--px': '${(dx / dist * k).toStringAsFixed(2)}px', '--py': '${(dy / dist * k).toStringAsFixed(2)}px'});
    }

    if (_mood == _Mood.sleeping && dist < 170) {
      _lastActivity = now;
      _oneShot = 'jump';
      _oneShotId++;
      _say(_pick(['Huh? Oh, hi!', 'I wasn\'t sleeping. I was resting my eyes.']), mood: _Mood.surprised);
      return;
    }
    if (dist < 400) _lastActivity = now;

    final over = dist < _size * 0.6;
    if (over && !_hovering && _mood == _Mood.idle && now.difference(_lastHoverPerk).inSeconds > 8) {
      _lastHoverPerk = now;
      _setMood(_Mood.happy, holdSeconds: 2);
    }
    _hovering = over;
  }

  // ------------------------------------------------------------------ timing

  void _onTick() {
    if (!mounted) return;
    if (_annoyance > 0) {
      _annoyance = math.max(0, _annoyance - 0.35);
      final level = _annoyance > 7 ? 3 : (_annoyance > 4.5 ? 2 : (_annoyance > 2.5 ? 1 : 0));
      if (level < _annoyLevel) {
        _annoyLevel = level;
        if (_mood == _Mood.grumpy && level < 2) _setMood(_Mood.idle);
      }
    }
    final idle = DateTime.now().difference(_lastActivity).inSeconds;
    if (idle > 40 && !_open && !_dragging && _mood == _Mood.idle) {
      _setMood(_Mood.sleeping);
    }
  }

  void _setMood(_Mood m, {int? holdSeconds, void Function()? then}) {
    _moodTimer?.cancel();
    setState(() => _mood = m);
    if (holdSeconds != null) {
      _moodTimer = Timer(Duration(seconds: holdSeconds), () {
        if (!mounted) return;
        setState(() => _mood = _open ? _Mood.happy : (_annoyLevel >= 2 ? _Mood.grumpy : _Mood.idle));
        then?.call();
      });
    }
  }

  void _say(String text, {_Mood? mood, int seconds = 3, bool keepMood = false}) {
    if (!mounted) return;
    // Out cold: nothing to say until it comes round.
    if (_mood == _Mood.dizzy && !keepMood) return;
    _bubbleTimer?.cancel();
    setState(() {
      _bubble = text;
      _bubbleId++;
    });
    if (!keepMood) _setMood(mood ?? _Mood.happy, holdSeconds: seconds);
    _bubbleTimer = Timer(Duration(seconds: seconds), () {
      if (mounted) setState(() => _bubble = null);
    });
  }

  String _pick(List<String> options) => options[_rand.nextInt(options.length)];

  // --------------------------------------------------------------------- chat

  void _send(String text) {
    final msg = text.trim();
    if (msg.isEmpty || _thinking) return;
    setState(() {
      _messages.add(_ChatMessage(true, msg));
      _draft = '';
      _thinking = true;
      _mood = _Mood.happy;
    });
    scrollToBottomById('rm-chat-log');
    Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      final reply = _brain.reply(msg, VmAssistantActions(widget.vm), seed: _rand.nextInt(1000));
      setState(() {
        _thinking = false;
        _messages.add(_ChatMessage(false, reply.text, stories: reply.stories));
        if (reply.mood == AssistantMood.confused) {
          _oneShot = 'wobble';
          _oneShotId++;
        }
      });
      scrollToBottomById('rm-chat-log');
    });
  }

  // -------------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    if (!_placed) _restorePosition();
    final p = AppPalette.of(widget.vm.isDarkMode);

    // React to the reader flipping the theme.
    final dark = widget.vm.isDarkMode;
    if (_lastDark != null && _lastDark != dark) {
      Timer.run(() => _say(dark ? 'Ooh, moody. I like it.' : 'Rise and shine!'));
    }
    _lastDark = dark;

    return FDContainer(
      cssStyle: const {'position': 'fixed', 'inset': '0', 'pointer-events': 'none', 'z-index': '900'},
      child: FDStack(
        fit: StackFit.expand,
        children: [
          if (_open) _panel(p),
          _character(p),
        ],
      ),
    );
  }

  Widget _character(AppPalette p) {
    final s = _size;
    final bubbleOnLeft = _onRightSide;
    return FDElement(
      tag: 'div',
      id: 'rm-buddy',
      attributes: {'class': _dragging ? 'is-dragging' : '', 'aria-label': 'Scoop, the ReadMore assistant'},
      styles: {
        'position': 'absolute',
        'left': '${_x}px',
        'top': '${_y}px',
        'width': '${s}px',
        'height': '${s}px',
        'pointer-events': 'auto',
        'transition': 'left .5s cubic-bezier(.2,.8,.3,1.15), top .5s cubic-bezier(.2,.8,.3,1.15)',
      },
      children: [
        // Ground shadow.
        FDElement(
          tag: 'div',
          attributes: {'class': _mood == _Mood.idle ? 'rm-bob-shadow' : ''},
          styles: {
            'position': 'absolute',
            'left': '${s * 0.2}px',
            'bottom': '-10px',
            'width': '${s * 0.6}px',
            'height': '8px',
            'border-radius': '50%',
            'background': 'rgba(0,0,0,.22)',
            'filter': 'blur(2px)',
          },
        ),
        // One-shot animation layer (re-keyed so the animation replays).
        FDElement(
          key: ValueKey('oneshot-$_oneShotId'),
          tag: 'div',
          attributes: {'class': _oneShot.isEmpty ? '' : 'rm-$_oneShot'},
          styles: const {'position': 'absolute', 'inset': '0'},
          children: [
            FDElement(
              tag: 'div',
              attributes: {'class': _mood == _Mood.idle || _mood == _Mood.happy ? 'rm-bob' : ''},
              styles: const {'position': 'absolute', 'inset': '0'},
              children: [
                FDTooltip(
                  message: 'Scoop · tap for help, drag to move',
                  child: AnimatedRotation(
                    turns: _turns,
                    duration: AppMotion.slow,
                    curve: Curves.fastOutSlowIn,
                    child: FDContainer(
                      id: 'rm-buddy-body',
                      width: s,
                      height: s,
                      decoration: BoxDecoration(
                        gradient: p.fireGradient,
                        shape: BoxShape.circle,
                        boxShadow: p.accentGlow,
                        border: Border.all(color: const FlartColor('rgba(255,255,255,.85)'), width: 2),
                      ),
                      cssStyle: const {'position': 'relative'},
                      child: _face(s),
                    ),
                  ),
                ),
                _hat(s),
                if (_mood == _Mood.dizzy) _stars(s),
                if (_mood == _Mood.sleeping) _zzz(s),
              ],
            ),
          ],
        ),
        if (_bubble != null && !_open) _speech(p, bubbleOnLeft),
      ],
    );
  }

  /// Folded-newspaper hat (CSS clip-path: FlartDart has no triangle shape).
  Widget _hat(double s) => FDElement(
        tag: 'div',
        styles: {
          'position': 'absolute',
          'left': '${s * 0.2}px',
          'top': '${-s * 0.3}px',
          'width': '${s * 0.62}px',
          'height': '${s * 0.4}px',
          'clip-path': 'polygon(50% 0, 100% 100%, 0 100%)',
          'background': 'repeating-linear-gradient(0deg, #F4F2EC 0 4px, #CFCBC0 4px 5px)',
          'transform': 'rotate(-12deg)',
          'pointer-events': 'none',
          'filter': 'drop-shadow(0 1px 0 rgba(0,0,0,.25))',
        },
      );

  Widget _stars(double s) => FDElement(
        tag: 'div',
        attributes: const {'class': 'rm-stars'},
        styles: {
          'position': 'absolute',
          'left': '${-s * 0.1}px',
          'top': '${-s * 0.25}px',
          'width': '${s * 1.2}px',
          'height': '${s * 1.2}px',
          'pointer-events': 'none',
        },
        children: [
          for (final (l, t) in [(0.05, 0.4), (0.82, 0.15), (0.45, -0.05)])
            FDElement(
              tag: 'span',
              textContent: '✦',
              styles: {'position': 'absolute', 'left': '${l * s * 1.2}px', 'top': '${t * s * 1.2}px', 'color': '#FFC531', 'font-size': '15px'},
            ),
        ],
      );

  Widget _zzz(double s) => FDElement(
        tag: 'div',
        attributes: const {'class': 'rm-zzz'},
        styles: {
          'position': 'absolute',
          'left': '${s * 0.78}px',
          'top': '${-s * 0.2}px',
          'font': "italic 700 16px 'Times New Roman', Tinos, serif",
          'color': '#8A8A8A',
          'pointer-events': 'none',
        },
        children: const [
          FDElement(tag: 'span', textContent: 'z'),
          FDElement(tag: 'span', textContent: 'Z'),
          FDElement(tag: 'span', textContent: 'z'),
        ],
      );

  Widget _face(double s) {
    const ink = FlartColor('#2A0503');
    final eyeW = s * 0.23, eyeH = s * 0.27;

    Widget eye({bool left = true}) {
      switch (_mood) {
        case _Mood.dizzy:
          return FDText('×', style: TextStyle(fontSize: s * 0.32, fontWeight: FontWeight.w700, color: FlartColors.white, height: 1));
        case _Mood.sleeping:
          return FDContainer(width: eyeW, height: 3, margin: EdgeInsets.only(top: eyeH / 2), decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(2)));
        case _Mood.tickled:
          return FDText(left ? '>' : '<', style: TextStyle(fontSize: s * 0.3, fontWeight: FontWeight.w700, color: FlartColors.white, height: 1));
        default:
          final big = _mood == _Mood.surprised;
          final h = _mood == _Mood.grumpy ? eyeH * 0.6 : (big ? eyeH * 1.15 : eyeH);
          return FDElement(
            tag: 'div',
            attributes: {'class': _mood == _Mood.idle || _mood == _Mood.happy ? 'rm-blink' : ''},
            styles: {
              'width': '${big ? eyeW * 1.15 : eyeW}px',
              'height': '${h}px',
              'background': '#FFFFFF',
              'border-radius': '50%',
              'display': 'flex',
              'align-items': 'center',
              'justify-content': 'center',
              'overflow': 'hidden',
            },
            children: [
              FDElement(
                tag: 'div',
                attributes: const {'class': 'rm-pupil'},
                styles: {
                  'width': '${s * (big ? 0.09 : 0.115)}px',
                  'height': '${s * (big ? 0.09 : 0.115)}px',
                  'border-radius': '50%',
                  'background': '#0B0B0B',
                },
              ),
            ],
          );
      }
    }

    Widget mouth() {
      switch (_mood) {
        case _Mood.happy:
        case _Mood.tickled:
          return FDContainer(width: s * 0.28, height: s * 0.15, decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.only(bottomLeft: s * 0.15, bottomRight: s * 0.15, topLeft: 2, topRight: 2)));
        case _Mood.surprised:
          return FDContainer(width: s * 0.12, height: s * 0.15, decoration: const BoxDecoration(color: ink, shape: BoxShape.circle));
        case _Mood.grumpy:
          return FDContainer(width: s * 0.22, height: 3, decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(2)));
        case _Mood.dizzy:
          return FDText('~', style: TextStyle(fontSize: s * 0.3, fontWeight: FontWeight.w700, color: ink, height: 0.8));
        case _Mood.sleeping:
          return FDContainer(width: s * 0.09, height: s * 0.09, decoration: const BoxDecoration(color: ink, shape: BoxShape.circle));
        case _Mood.idle:
          return FDContainer(
            width: s * 0.24,
            height: s * 0.1,
            decoration: BoxDecoration(
              border: const Border(bottom: BorderSide(color: ink, width: 2.5)),
              borderRadius: BorderRadius.only(bottomLeft: s * 0.12, bottomRight: s * 0.12),
            ),
          );
      }
    }

    final cheek = _mood == _Mood.grumpy ? const FlartColor('rgba(90,0,0,.35)') : const FlartColor('rgba(255,255,255,.28)');
    final showCheeks = _mood == _Mood.happy || _mood == _Mood.tickled || _mood == _Mood.grumpy;

    return FDColumn(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      cssStyle: const {'width': '100%', 'height': '100%', 'pointer-events': 'none'},
      children: [
        if (_mood == _Mood.grumpy)
          FDRow(
            mainAxisSize: MainAxisSize.min,
            spacing: s * 0.12,
            children: [
              FDContainer(width: eyeW, height: 3, color: ink, cssStyle: const {'transform': 'rotate(18deg)'}),
              FDContainer(width: eyeW, height: 3, color: ink, cssStyle: const {'transform': 'rotate(-18deg)'}),
            ],
          ),
        FDContainer(
          height: eyeH * 1.15,
          child: FDRow(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            spacing: s * 0.12,
            children: [eye(), eye(left: false)],
          ),
        ),
        FDSizedBox(height: s * 0.06),
        FDRow(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            FDContainer(width: s * 0.13, height: s * 0.08, margin: EdgeInsets.only(right: s * 0.07), decoration: BoxDecoration(color: showCheeks ? cheek : FlartColors.transparent, shape: BoxShape.circle)),
            mouth(),
            FDContainer(width: s * 0.13, height: s * 0.08, margin: EdgeInsets.only(left: s * 0.07), decoration: BoxDecoration(color: showCheeks ? cheek : FlartColors.transparent, shape: BoxShape.circle)),
          ],
        ),
      ],
    );
  }

  Widget _speech(AppPalette p, bool onLeft) {
    return FDElement(
      key: ValueKey('bubble-$_bubbleId'),
      tag: 'div',
      styles: {
        'position': 'absolute',
        'bottom': '${_size + 18}px',
        if (onLeft) 'right': '0' else 'left': '0',
        'width': 'max-content',
        'max-width': '230px',
        'pointer-events': 'none',
      },
      children: [
        Reveal(
          offsetY: 8,
          scale: 0.85,
          duration: AppMotion.medium,
          child: FDContainer(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: p.inverse,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              boxShadow: p.liftShadow,
            ),
            child: FDText(
              _bubble!,
              style: TextStyle(fontSize: 15, fontFamily: AppFonts.body, color: p.onInverse, height: 1.35),
            ),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------- panel

  Widget _panel(AppPalette p) {
    final mobile = widget.isMobile;
    final right = _onRightSide;
    final vh = viewportSize().$2;
    // Open on whichever side of Scoop has more room, sized to fit it.
    final spaceAbove = _y - 16 - 8;
    final spaceBelow = vh - (_y + _size + 16) - 8;
    final lower = spaceAbove >= spaceBelow;
    final roomy = math.max(spaceAbove, spaceBelow) >= 380;
    final height = roomy ? math.min(520.0, math.max(spaceAbove, spaceBelow)) : math.min(520.0, vh - 32);
    return FDContainer(
      cssStyle: {
        'position': 'absolute',
        'pointer-events': 'auto',
        'display': 'flex',
        'flex-direction': 'column',
        if (mobile) ...{'left': '8px', 'right': '8px', 'bottom': '8px', 'height': '72vh'} else ...{
          if (roomy) ...{
            right ? 'right' : 'left': '24px',
            lower ? 'bottom' : 'top': lower ? '${vh - _y + 16}px' : '${_y + _size + 16}px',
          } else ...{
            // Not enough room above or below: centre it beside Scoop instead.
            right ? 'right' : 'left': '${_size + 40}px',
            'top': '${(vh - height) / 2}px',
          },
          'width': '370px',
          'height': '${height}px',
        },
      },
      // Entrance via the shared spring keyframes (index.html); a FlartDart
      // FDAnimate wrapper would break the 100% height chain the list needs.
      child: FDElement(
        tag: 'div',
        attributes: const {'class': 'modal-spring-enter'},
        styles: const {'height': '100%'},
        children: [FDContainer(
          height: double.infinity,
          decoration: BoxDecoration(
            color: p.elevated,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: p.rule, width: 1),
            boxShadow: p.liftShadow,
          ),
          cssStyle: const {'display': 'flex', 'flex-direction': 'column', 'overflow': 'hidden', 'height': '100%'},
          child: FDColumn(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            cssStyle: const {'height': '100%', 'min-height': '0'},
            children: [
              _panelHeader(p),
              Expanded(child: _log(p)),
              _suggestions(p),
              _composer(p),
            ],
          ),
        )],
      ),
    );
  }

  Widget _panelHeader(AppPalette p) {
    return FDContainer(
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.rule, width: 2))),
      child: FDRow(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          FDContainer(
            width: 30,
            height: 30,
            decoration: BoxDecoration(gradient: p.fireGradient, shape: BoxShape.circle),
            child: const FDCenter(
              child: FDText('S', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, fontFamily: AppFonts.display, color: FlartColors.white)),
            ),
          ),
          const FDSizedBox(width: 10),
          Expanded(
            child: FDColumn(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FDText('Scoop', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, fontFamily: AppFonts.display, color: p.text, height: 1.1)),
                FDText('Your news assistant', style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, fontFamily: AppFonts.body, color: p.textMuted)),
              ],
            ),
          ),
          FDTooltip(
            message: 'Close',
            child: FDInkWell(
              onTap: _toggleChat,
              hoverColor: p.surfaceAlt,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: FDContainer(
                width: 32,
                height: 32,
                child: FDCenter(child: FDIcon(icon: 'close', size: 18, color: p.textMuted)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _log(AppPalette p) {
    return FDContainer(
      id: 'rm-chat-log',
      padding: const EdgeInsets.all(14),
      cssStyle: const {'overflow-y': 'auto', 'height': '100%', 'min-height': '0'},
      child: FDColumn(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          for (final (i, m) in _messages.indexed)
            Reveal(
              key: ValueKey('msg-$i'),
              offsetY: 8,
              offsetX: m.fromUser ? 12 : -12,
              duration: AppMotion.medium,
              child: _messageView(p, m),
            ),
          if (_thinking)
            FDRow(
              children: [
                FDContainer(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(AppRadius.lg)),
                  child: FDElement(
                    tag: 'div',
                    attributes: const {'class': 'rm-typing'},
                    styles: {'font-size': '20px', 'color': p.textMuted.toString(), 'letter-spacing': '2px'},
                    children: const [
                      FDElement(tag: 'span', textContent: '•'),
                      FDElement(tag: 'span', textContent: '•'),
                      FDElement(tag: 'span', textContent: '•'),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _messageView(AppPalette p, _ChatMessage m) {
    final bubble = FDContainer(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: m.fromUser ? p.inverse : p.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      cssStyle: const {'max-width': '85%'},
      child: FDText(
        m.text,
        style: TextStyle(fontSize: 15, fontFamily: AppFonts.body, height: 1.4, color: m.fromUser ? p.onInverse : p.text),
      ),
    );
    return FDColumn(
      crossAxisAlignment: m.fromUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      spacing: 6,
      children: [
        FDRow(
          mainAxisAlignment: m.fromUser ? MainAxisAlignment.end : MainAxisAlignment.start,
          children: [bubble],
        ),
        for (final a in m.stories)
          FDInkWell(
            onTap: () {
              setState(() => _open = false);
              widget.vm.openArticleReader(a);
            },
            hoverColor: p.accentSoft,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: FDContainer(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(border: Border(left: BorderSide(color: p.accent, width: 3))),
              child: FDColumn(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  FDText(a.title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, fontFamily: AppFonts.display, color: p.text, height: 1.3)),
                  FDText(a.source.name, style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, fontFamily: AppFonts.body, color: p.textMuted)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _suggestions(AppPalette p) {
    return FDContainer(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: p.border, width: 1))),
      child: FDSingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: FDRow(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            for (final sug in AssistantBrain.suggestions)
              FDInkWell(
                onTap: () => _send(sug),
                hoverColor: p.accentSoft,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: FDContainer(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(border: Border.all(color: p.borderStrong, width: 1), borderRadius: BorderRadius.circular(AppRadius.sm)),
                  cssStyle: const {'white-space': 'nowrap'},
                  child: FDText(sug, style: TextStyle(fontSize: 13, fontFamily: AppFonts.body, color: p.textSecondary)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _composer(AppPalette p) {
    return FDContainer(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: FDColumn(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          FDRow(
            crossAxisAlignment: CrossAxisAlignment.center,
            spacing: 8,
            children: [
              Expanded(
                child: AppTextField(
                  key: const ValueKey('assistant-input'),
                  value: _draft,
                  placeholder: 'Ask Scoop…',
                  ariaLabel: 'Message Scoop',
                  autofocus: true,
                  backgroundColor: p.surfaceAlt,
                  borderColor: p.border,
                  borderRadius: AppRadius.sm,
                  style: TextStyle(fontSize: 15, fontFamily: AppFonts.body, color: p.text),
                  onChanged: (v) => _draft = v,
                  onSubmitted: _send,
                ),
              ),
              FireButton(label: 'Send', icon: 'send', palette: p, dense: true, onPressed: () => _send(_draft)),
            ],
          ),
          FDText(
            'Scoop follows simple commands for now. Smarter AI answers are on the way.',
            style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, fontFamily: AppFonts.body, color: p.textSubtle),
          ),
        ],
      ),
    );
  }
}
