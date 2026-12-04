import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart' show immutable, visibleForTesting;
import 'package:game_core/game_core.dart' show GameState, World;

import 'realm_palette.dart';

/// Heraldic ordinaries a realm's shield can carry (design handover
/// 2026-12-04). The pattern is a second channel next to the realm color:
/// two realms of similar color still differ in their arms.
enum ArmsPattern {
  rauten,
  gespalten,
  balken,
  pfahl,
  geviert,
  schraegbalken,
  sparren,
  kreuz,
  bord,
  bestreut,
  geteilt,
  spitze,
  geschacht,
  ring,
  wellen,
  schraeglinks,
}

/// A realm's generated coat of arms: its map color as the field and an
/// [ArmsPattern] in silver (on dark fields) or near-black (on light ones).
@immutable
class RealmArms {
  const RealmArms(this.field, this.pattern);

  final Color field;
  final ArmsPattern pattern;

  static const Color silver = Color(0xFFF4EEDF);
  static const Color sable = Color(0xFF1B140F);
  static const Color outline = Color(0xFF120C08);

  /// Pattern tincture: whichever of silver/sable contrasts more with the
  /// field.
  Color get metal => field.computeLuminance() > 0.3 ? sable : silver;

  /// The arms of realm [slot]: its [RealmPalette] color plus a generated
  /// pattern (see [patternFor]).
  static RealmArms of(int slot, {GameState? state}) => RealmArms(
    RealmPalette.colorFor(slot, state: state),
    patternFor(slot, state: state),
  );

  /// The generated pattern of realm [slot]. Deterministic per game (every
  /// device draws the same arms) and fixed for the whole game, since home
  /// positions never move. Without a [state] the slot picks one directly.
  static ArmsPattern patternFor(int slot, {GameState? state}) {
    final patterns = _patternsFor(state);
    if (slot >= 1 && slot <= patterns.length) return patterns[slot - 1];
    return ArmsPattern.values[(slot - 1) % ArmsPattern.values.length];
  }

  static String? _cachedKey;
  static List<ArmsPattern> _cached = const [];

  static List<ArmsPattern> _patternsFor(GameState? state) {
    if (state == null) {
      return [
        for (var i = 0; i < World.realmCount; i++)
          ArmsPattern.values[i % ArmsPattern.values.length],
      ];
    }
    final homes = [for (final r in state.realms) (r.homeX, r.homeY)];
    final key = homes.join(',');
    if (key != _cachedKey) {
      _cachedKey = key;
      _cached = assign(homes);
    }
    return _cached;
  }

  /// Patterns for realms at [homes]: each realm, in slot order, takes the
  /// pattern whose nearest earlier user is farthest away (unused patterns
  /// first), so neighbors never share one while 16 patterns serve up to 30
  /// realms. Ties fall to a per-game shuffle seeded by the home positions,
  /// so the same realm wears different arms in different games.
  @visibleForTesting
  static List<ArmsPattern> assign(List<(int, int)> homes) {
    var seed = 17;
    for (final (x, y) in homes) {
      seed = (seed * 31 + x * 97 + y) & 0x7fffffff;
    }
    final order = [...ArmsPattern.values]..shuffle(math.Random(seed));
    final result = <ArmsPattern>[];
    for (var i = 0; i < homes.length; i++) {
      ArmsPattern? best;
      var bestDist = -1.0;
      for (final p in order) {
        var nearest = double.infinity;
        for (var j = 0; j < i; j++) {
          if (result[j] != p) continue;
          final dx = homes[i].$1 - homes[j].$1;
          final dy = homes[i].$2 - homes[j].$2;
          nearest = math.min(nearest, math.sqrt(dx * dx + dy * dy));
        }
        if (nearest > bestDist) {
          best = p;
          bestDist = nearest;
        }
      }
      result.add(best!);
    }
    return result;
  }

  @override
  bool operator ==(Object other) =>
      other is RealmArms && other.field == field && other.pattern == pattern;

  @override
  int get hashCode => Object.hash(field, pattern);
}

/// The shield outline in the 40 × 48 design box.
Path _shield() => Path()
  ..moveTo(4, 4)
  ..lineTo(36, 4)
  ..lineTo(36, 22)
  ..cubicTo(36, 34, 28, 41, 20, 44)
  ..cubicTo(12, 41, 4, 34, 4, 22)
  ..close();

/// Paints [arms] as a shield filling [rect] (drawn at 40 × 48 proportions).
void paintArms(Canvas canvas, Rect rect, RealmArms arms) {
  final shield = _shield();
  canvas.save();
  canvas.translate(rect.left, rect.top);
  canvas.scale(rect.width / 40, rect.height / 48);
  canvas.save();
  canvas.clipPath(shield);
  canvas.drawRect(const Rect.fromLTWH(0, 0, 40, 48), Paint()..color = arms.field);
  final fill = Paint()..color = arms.metal;
  Paint stroke(double w) => Paint()
    ..color = arms.metal
    ..style = PaintingStyle.stroke
    ..strokeWidth = w;
  switch (arms.pattern) {
    case ArmsPattern.rauten:
      for (final (x, y) in const [
        (8.0, 10.0), (20.0, 10.0), (32.0, 10.0), (14.0, 20.0), (26.0, 20.0),
        (8.0, 30.0), (20.0, 30.0), (32.0, 30.0), (14.0, 40.0), (26.0, 40.0),
      ]) {
        canvas.drawPath(
          Path()
            ..moveTo(x, y - 6)
            ..lineTo(x + 5, y)
            ..lineTo(x, y + 6)
            ..lineTo(x - 5, y)
            ..close(),
          fill,
        );
      }
    case ArmsPattern.gespalten:
      canvas.drawRect(const Rect.fromLTWH(20, 0, 20, 48), fill);
    case ArmsPattern.balken:
      canvas.drawRect(const Rect.fromLTWH(0, 19, 40, 10), fill);
    case ArmsPattern.pfahl:
      canvas.drawRect(const Rect.fromLTWH(15, 0, 10, 48), fill);
    case ArmsPattern.geviert:
      canvas.drawRect(const Rect.fromLTWH(0, 0, 20, 22), fill);
      canvas.drawRect(const Rect.fromLTWH(20, 22, 20, 26), fill);
    case ArmsPattern.schraegbalken:
      canvas.drawLine(Offset.zero, const Offset(40, 48), stroke(9));
    case ArmsPattern.sparren:
      canvas.drawPath(
        Path()
          ..moveTo(0, 42)
          ..lineTo(20, 18)
          ..lineTo(40, 42),
        stroke(7),
      );
    case ArmsPattern.kreuz:
      canvas.drawRect(const Rect.fromLTWH(16, 0, 8, 48), fill);
      canvas.drawRect(const Rect.fromLTWH(0, 18, 40, 8), fill);
    case ArmsPattern.bord:
      canvas.drawPath(shield, stroke(8));
    case ArmsPattern.bestreut:
      for (final (x, y) in const [
        (12.0, 11.0), (20.0, 11.0), (28.0, 11.0), (16.0, 19.0), (24.0, 19.0),
        (12.0, 27.0), (20.0, 27.0), (28.0, 27.0), (16.0, 35.0), (24.0, 35.0),
      ]) {
        canvas.drawCircle(Offset(x, y), 2.8, fill);
      }
    case ArmsPattern.geteilt:
      canvas.drawRect(const Rect.fromLTWH(0, 0, 40, 22), fill);
    case ArmsPattern.spitze:
      canvas.drawPath(
        Path()
          ..moveTo(9, 0)
          ..lineTo(31, 0)
          ..lineTo(20, 40)
          ..close(),
        fill,
      );
    case ArmsPattern.geschacht:
      for (var row = 0; row < 5; row++) {
        for (var col = row.isEven ? 0 : 1; col < 4; col += 2) {
          canvas.drawRect(
            Rect.fromLTWH(4 + col * 8.0, 4 + row * 8.0, 8, 8),
            fill,
          );
        }
      }
    case ArmsPattern.ring:
      canvas.drawCircle(const Offset(20, 21), 8, stroke(4));
    case ArmsPattern.wellen:
      for (final y in const [14.0, 24.0, 34.0]) {
        final wave = Path()..moveTo(0, y);
        for (var x = 0.0; x < 40; x += 10) {
          wave.quadraticBezierTo(x + 5, y - 5, x + 10, y);
        }
        canvas.drawPath(wave, stroke(3.5));
      }
    case ArmsPattern.schraeglinks:
      canvas.drawLine(const Offset(40, 0), const Offset(0, 48), stroke(9));
  }
  canvas.restore();
  canvas.drawPath(
    shield,
    Paint()
      ..color = RealmArms.outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5,
  );
  canvas.restore();
}
