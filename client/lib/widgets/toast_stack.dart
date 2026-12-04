import 'dart:async';

import 'package:flutter/material.dart';

/// In-game notices stacked bottom-left above the menu bar. Replaces the
/// full-width SnackBar, which covered the bottom menu while it was shown
/// (user report 2026-12-04).
class ToastStack extends StatefulWidget {
  const ToastStack({super.key});

  static const maxVisible = 4;
  static const duration = Duration(seconds: 4);

  @override
  State<ToastStack> createState() => ToastStackState();
}

class ToastStackState extends State<ToastStack> {
  /// Most recently mounted stack. Menus run in modal routes, which are not
  /// descendants of the game screen, so they can't look it up via context.
  static ToastStackState? _active;

  final List<_Toast> _toasts = [];
  int _nextId = 0;

  @override
  void initState() {
    super.initState();
    _active = this;
  }

  @override
  void dispose() {
    if (identical(_active, this)) _active = null;
    for (final t in _toasts) {
      t.timer.cancel();
    }
    super.dispose();
  }

  void show(String message) {
    setState(() {
      // Repeated taps on the same rejected action restart its timer instead
      // of piling up identical notices.
      _toasts.removeWhere((t) {
        if (t.message != message) return false;
        t.timer.cancel();
        return true;
      });
      final id = _nextId++;
      _toasts.add(
        _Toast(id, message, Timer(ToastStack.duration, () => _dismiss(id))),
      );
      while (_toasts.length > ToastStack.maxVisible) {
        _toasts.removeAt(0).timer.cancel();
      }
    });
  }

  void _clear() {
    if (_toasts.isEmpty) return;
    setState(() {
      for (final t in _toasts) {
        t.timer.cancel();
      }
      _toasts.clear();
    });
  }

  void _dismiss(int id) {
    if (!mounted) return;
    setState(() {
      _toasts.removeWhere((t) {
        if (t.id != id) return false;
        t.timer.cancel();
        return true;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final t in _toasts)
            Padding(
              key: ValueKey(t.id),
              padding: const EdgeInsets.only(top: 6),
              child: Semantics(
                liveRegion: true,
                child: Material(
                  color: theme.colorScheme.inverseSurface,
                  elevation: 3,
                  borderRadius: BorderRadius.circular(4),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(4),
                    onTap: () => _dismiss(t.id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Text(
                        t.message,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onInverseSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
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
