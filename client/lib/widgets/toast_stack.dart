import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme/pk_theme.dart';

/// In-game notices bottom-left above the dock. Replaces the full-width
/// SnackBar, which covered the bottom menu while it was shown (user report
/// 2026-12-04). One notice at a time (design review "Toast"): further
/// notices wait in a short queue instead of piling up over the map.
class ToastStack extends StatefulWidget {
  const ToastStack({super.key});

  /// Notices waiting behind the visible one; older ones are dropped.
  static const maxQueued = 3;
  static const duration = Duration(seconds: 3);

  @override
  State<ToastStack> createState() => ToastStackState();
}

class ToastStackState extends State<ToastStack> {
  /// Most recently mounted stack. Menus run in modal routes, which are not
  /// descendants of the game screen, so they can't look it up via context.
  static ToastStackState? _active;

  _Toast? _visible;
  final List<String> _queue = [];
  int _nextId = 0;

  @override
  void initState() {
    super.initState();
    _active = this;
  }

  @override
  void dispose() {
    if (identical(_active, this)) _active = null;
    _visible?.timer.cancel();
    super.dispose();
  }

  void show(String message) {
    setState(() {
      // Repeated taps on the same rejected action restart its timer instead
      // of queueing identical notices.
      final visible = _visible;
      if (visible != null && visible.message == message) {
        visible.timer.cancel();
        _visible = _make(message);
        return;
      }
      if (_queue.contains(message)) return;
      if (visible == null) {
        _visible = _make(message);
        return;
      }
      _queue.add(message);
      while (_queue.length > ToastStack.maxQueued) {
        _queue.removeAt(0);
      }
    });
  }

  _Toast _make(String message) {
    final id = _nextId++;
    return _Toast(id, message, Timer(ToastStack.duration, () => _dismiss(id)));
  }

  void _clear() {
    if (_visible == null && _queue.isEmpty) return;
    setState(() {
      _visible?.timer.cancel();
      _visible = null;
      _queue.clear();
    });
  }

  void _dismiss(int id) {
    if (!mounted || _visible?.id != id) return;
    setState(() {
      _visible!.timer.cancel();
      _visible = _queue.isEmpty ? null : _make(_queue.removeAt(0));
    });
  }

  @override
  Widget build(BuildContext context) {
    final pk = context.pk;
    final theme = Theme.of(context);
    final t = _visible;
    if (t == null) return const SizedBox.shrink();
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Padding(
        key: ValueKey(t.id),
        padding: const EdgeInsets.only(top: 6),
        child: Semantics(
          liveRegion: true,
          child: Material(
            color: pk.pergament,
            elevation: 3,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _dismiss(t.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Text(
                  t.message,
                  style: theme.textTheme.bodyMedium?.copyWith(color: pk.tinte),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Toast {
  _Toast(this.id, this.message, this.timer);
  final int id;
  final String message;
  final Timer timer;
}

/// Shows [message] in the game screen's toast stack, or as a SnackBar where
/// no stack is mounted.
void showGameToast(BuildContext context, String message) {
  final stack = ToastStackState._active;
  if (stack != null && stack.mounted) {
    stack.show(message);
    return;
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Drops every notice still on screen. Hot-seat calls it when the device is
/// handed over: a toast like "Steuersatz 30 %" is the previous player's
/// hidden information and outlived a quick "your turn" tap.
void clearGameToasts() {
  final stack = ToastStackState._active;
  if (stack != null && stack.mounted) stack._clear();
}
