import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/painting.dart' show HSLColor;
import 'package:game_core/game_core.dart' show GameState, World;

/// Map color per realm slot (1–30). Color is never the only channel: the
/// map adds country border strokes and name captions (PROJECT_REQUIREMENTS
/// accessibility).
class RealmPalette {
  /// The swatches offered by the setup color picker (`Realm.colorArgb`
  /// values), hand-picked to read clearly on the green terrain and well
  /// apart from each other. Realms without a picked color get theirs from
  /// [colorFor], which keeps clear of these picks.
  static const List<Color> setupChoices = [
    Color(0xFFD32F2F), // red
    Color(0xFFF57C00), // orange
    Color(0xFFFBC02D), // amber
    Color(0xFF795548), // brown
    Color(0xFFE91E63), // pink
    Color(0xFF8E24AA), // purple
    Color(0xFF5E35B1), // deep purple
    Color(0xFF3949AB), // indigo
    Color(0xFF1E88E5), // blue
    Color(0xFF00ACC1), // cyan
    Color(0xFF455A64), // slate
    Color(0xFF880E4F), // wine
  ];

  /// Name of each [setupChoices] entry (same order), as the l10n key suffix
  /// `game.color.<name>`. Screen readers announce the swatches by it.
  static const List<String> setupChoiceNames = [
    'red',
    'orange',
    'amber',
    'brown',
    'pink',
    'purple',
    'deepPurple',
    'indigo',
    'blue',
    'cyan',
    'slate',
    'wine',
  ];

  /// A realm's map color: the player-chosen [GameState] color when one was
  /// picked at setup, otherwise one assigned to keep the largest possible
  /// distance to every color already in play (see [_assign]).
  static Color colorFor(int slot, {GameState? state}) {
    final colors = _colorsFor(state);
    if (slot >= 1 && slot <= colors.length) return colors[slot - 1];
    return _candidates.first;
  }

  static GameState? _cachedState;
  static String? _cachedKey;
  static List<Color> _cachedColors = const [];

  /// All realm colors of [state], cached: [colorFor] runs for every map
  /// tile on every repaint, the assignment only changes with the picks.
  static List<Color> _colorsFor(GameState? state) {
    if (state != null && identical(state, _cachedState)) return _cachedColors;
    final picked = state == null
        ? List<int?>.filled(World.realmCount, null)
        : [for (final realm in state.realms) realm.colorArgb];
    // Home positions never move, so a realm keeps its color all game long.
    final homes = state == null
        ? null
        : [for (final realm in state.realms) (realm.homeX, realm.homeY)];
    final key = '${picked.join(',')}|${homes?.join(',')}';
    if (key != _cachedKey) {
      _cachedKey = key;
      _cachedColors = _assign(picked, homes);
    }
    _cachedState = state;
    return _cachedColors;
  }

  /// Rough average of the grass tiles: auto colors keep away from it too.
  static const Color _terrainGreen = Color(0xFF4C8C2B);

  /// The pool for unpicked realms: 26 hues from 170° to 420° (skipping the
  /// 70°–170° green band of the terrain) in five lightness steps. The very
  /// dark and very light steps give neighbors room to differ.
  static final List<Color> _candidates = [
    for (final lightness in const [0.52, 0.38, 0.66, 0.28, 0.78])
      for (var hue = 170; hue < 430; hue += 10)
        HSLColor.fromAHSL(1.0, hue % 360.0, 0.85, lightness).toColor(),
  ];

  /// How much one tile of distance between two home positions counts as
  /// color difference (ΔE). Neighbors a few tiles apart must differ
  /// clearly; realms across the map may look alike, nobody compares them.
  static const double _deltaEPerTile = 0.75;

  /// Every pair of realms, however far apart, keeps at least this color
  /// difference when the pool allows it, so no two realms look identical.
  static const double _minDeltaE = 3;

  /// Players find their realm by the color they picked, so no computer
  /// realm anywhere comes closer to a picked color than this.
  static const double _minDeltaEToPicked = 8;

  /// Homes closer than this count as neighbors when deciding which realm
  /// picks its color first.
  static const double _crowdingTiles = 12;

  /// Colors per slot for the realms' [picked] colors (null = none picked)
  /// and their [homes] (start positions; null = unknown, all treated as
  /// neighbors).
  ///
  /// Picked colors are fixed. Every other slot, most crowded neighborhood
  /// first, takes the pool color that stays farthest from the colors of
  /// the realms around it and from the terrain: a placed color counts with
  /// its color difference plus [_deltaEPerTile] per tile between the two
  /// homes, and it never comes closer than [_minDeltaE] to any placed
  /// color ([_minDeltaEToPicked] to a player's pick) while the pool has
  /// another choice. Color difference is the smallest one under normal vision,
  /// protanopia and deuteranopia, so neighbors stay apart for red-green
  /// color-blind players too. Deterministic: every device shows the same
  /// colors for the same game.
  static List<Color> _assign(List<int?> picked, List<(int, int)>? homes) {
    double tiles(int a, int b) {
      if (homes == null) return 0;
      final dx = homes[a].$1 - homes[b].$1;
      final dy = homes[a].$2 - homes[b].$2;
      return math.sqrt(dx * dx + dy * dy);
    }

    final terrain = _Lab3.of(_terrainGreen);
    final placed = <(int, _Lab3)>[
      for (var i = 0; i < picked.length; i++)
        if (picked[i] != null) (i, _Lab3.of(Color(picked[i]!))),
    ];
    final result = <Color?>[
      for (final argb in picked) argb == null ? null : Color(argb),
    ];
    int crowding(int i) {
      var n = 0;
      for (var j = 0; j < picked.length; j++) {
        if (j != i && tiles(i, j) < _crowdingTiles) n++;
      }
      return n;
    }

    // Crowded realms choose first, while the pool still has room.
    final open =
        [
          for (var i = 0; i < picked.length; i++)
            if (picked[i] == null) i,
        ]..sort((a, b) {
          final c = crowding(b).compareTo(crowding(a));
          return c != 0 ? c : a.compareTo(b);
        });
    final pool = [for (final c in _candidates) (c, _Lab3.of(c))];
    for (final i in open) {
      var best = 0;
      var bestScore = -1.0;
      for (var k = 0; k < pool.length; k++) {
        final lab = pool[k].$2;
        var score = lab.distanceTo(terrain);
        var shortfall = 0.0;
        for (final (j, other) in placed) {
          final d = lab.distanceTo(other);
          final floor = picked[j] != null ? _minDeltaEToPicked : _minDeltaE;
          shortfall = math.max(shortfall, floor - d);
          score = math.min(score, d + _deltaEPerTile * tiles(i, j));
        }
        // Below a floor a color only wins when every color is below one.
        if (shortfall > 0) score = -1000 - shortfall;
        if (score > bestScore) {
          best = k;
          bestScore = score;
        }
      }
      final (color, lab) = pool.removeAt(best);
      result[i] = color;
      placed.add((i, lab));
    }
    return [for (final c in result) c!];
  }

  /// Smallest color difference between two realms whose homes are at most
  /// [maxTiles] apart.
  @visibleForTesting
  static double closestNeighborDistance(GameState state, double maxTiles) {
    final colors = _colorsFor(state);
    var closest = double.infinity;
    for (var a = 0; a < state.realms.length; a++) {
      for (var b = a + 1; b < state.realms.length; b++) {
        final ra = state.realms[a], rb = state.realms[b];
        final dx = ra.homeX - rb.homeX, dy = ra.homeY - rb.homeY;
        if (math.sqrt(dx * dx + dy * dy) > maxTiles) continue;
        closest = math.min(closest, distance(colors[a], colors[b]));
      }
    }
    return closest;
  }

  /// Below this color difference two picked colors are hard to tell apart
  /// on the map (e.g. purple and indigo); the setup warns but allows it.
  static const double similarPickDeltaE = 10;

  /// Whether [a] and [b] are closer than [similarPickDeltaE].
  static bool looksSimilar(Color a, Color b) =>
      distance(a, b) < similarPickDeltaE;

  /// Smallest color difference (CIEDE2000 ΔE, also under simulated red-green
  /// color blindness) between two colors.
  @visibleForTesting
  static double distance(Color a, Color b) =>
      _Lab3.of(a).distanceTo(_Lab3.of(b));

  /// Marks a realm's capital: a flag pole with a pennant in the realm
  /// color (no suitable sprite exists in the original tile set).
  static void paintCapital(
    Canvas canvas,
    Rect cell,
    int slot, {
    GameState? state,
  }) {
    final s = cell.width;
    final pole = Paint()
      ..color = const Color(0xFF222222)
      ..strokeWidth = s / 12;
    canvas.drawLine(
      Offset(cell.left + s * 0.35, cell.top + s * 0.15),
      Offset(cell.left + s * 0.35, cell.top + s * 0.85),
      pole,
    );
    final pennant = Path()
      ..moveTo(cell.left + s * 0.38, cell.top + s * 0.15)
      ..lineTo(cell.left + s * 0.85, cell.top + s * 0.28)
      ..lineTo(cell.left + s * 0.38, cell.top + s * 0.45)
      ..close();
    canvas.drawPath(pennant, Paint()..color = colorFor(slot, state: state));
    canvas.drawPath(
      pennant,
      Paint()
        ..color = const Color(0xFF222222)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s / 24,
    );
  }

  /// Paints the ownership overlay for one tile cell: a subtle tint that
  /// keeps the terrain art readable, plus solid country-border strokes
  /// along every edge whose neighbor belongs to someone else. Together
  /// with the country-name captions, the borders keep color from being
  /// the only ownership channel (accessibility).
  static void paintOwnership(
    Canvas canvas,
    Rect cell,
    int slot, {
    GameState? state,
    required bool left,
    required bool top,
    required bool right,
    required bool bottom,
  }) {
    final color = colorFor(slot, state: state);
    canvas.drawRect(cell, Paint()..color = color.withValues(alpha: 0.16));

    if (!(left || top || right || bottom)) return;
    final border = Paint()
      ..color = color.withValues(alpha: 0.95)
      ..strokeWidth = cell.width / 8
      ..strokeCap = StrokeCap.square;
    // Inset by half the stroke width so the line stays inside the tile
    // and meets the neighbor's stroke into one continuous border.
    final inner = cell.deflate(cell.width / 16);
    if (left) canvas.drawLine(inner.topLeft, inner.bottomLeft, border);
    if (top) canvas.drawLine(inner.topLeft, inner.topRight, border);
    if (right) canvas.drawLine(inner.topRight, inner.bottomRight, border);
    if (bottom) {
      canvas.drawLine(inner.bottomLeft, inner.bottomRight, border);
    }
  }
}

/// A color in CIELAB as seen with normal vision, protanopia and
/// deuteranopia: the basis of [RealmPalette]'s color distance.
class _Lab3 {
  _Lab3(this.views);

  factory _Lab3.of(Color color) {
    final linear = [color.r, color.g, color.b].map(_toLinear).toList();
    return _Lab3([
      _lab(linear),
      _lab(_apply(_protan, linear)),
      _lab(_apply(_deutan, linear)),
    ]);
  }

  final List<List<double>> views;

  /// Smallest CIEDE2000 ΔE over the three views. CIE76 (plain Lab
  /// distance) overrated differences between blues: two shades that both
  /// read as "blue" scored ΔE 47 (UX test 2026-12).
  double distanceTo(_Lab3 other) {
    var result = double.infinity;
    for (var v = 0; v < views.length; v++) {
      result = math.min(result, _deltaE2000(views[v], other.views[v]));
    }
    return result;
  }

  /// CIEDE2000 colour difference (Sharma, Wu & Dalal 2005), kL = kC = kH = 1.
  static double _deltaE2000(List<double> lab1, List<double> lab2) {
    const rad = math.pi / 180;
    final l1 = lab1[0], a1 = lab1[1], b1 = lab1[2];
    final l2 = lab2[0], a2 = lab2[1], b2 = lab2[2];
    final c1 = math.sqrt(a1 * a1 + b1 * b1);
    final c2 = math.sqrt(a2 * a2 + b2 * b2);
    final cMean = (c1 + c2) / 2;
    final cMean7 = math.pow(cMean, 7).toDouble();
    final g = 0.5 * (1 - math.sqrt(cMean7 / (cMean7 + 6103515625.0)));
    final a1p = (1 + g) * a1, a2p = (1 + g) * a2;
    final c1p = math.sqrt(a1p * a1p + b1 * b1);
    final c2p = math.sqrt(a2p * a2p + b2 * b2);
    double hue(double b, double a) {
      if (a == 0 && b == 0) return 0;
      final h = math.atan2(b, a) / rad;
      return h < 0 ? h + 360 : h;
    }

    final h1p = hue(b1, a1p), h2p = hue(b2, a2p);
    final dLp = l2 - l1;
    final dCp = c2p - c1p;
    var dhp = 0.0;
    if (c1p * c2p != 0) {
      dhp = h2p - h1p;
      if (dhp > 180) dhp -= 360;
      if (dhp < -180) dhp += 360;
    }
    final dHp = 2 * math.sqrt(c1p * c2p) * math.sin(dhp * rad / 2);
    final lMean = (l1 + l2) / 2;
    final cMeanP = (c1p + c2p) / 2;
    var hMeanP = h1p + h2p;
    if (c1p * c2p != 0) {
      if ((h1p - h2p).abs() > 180) {
        hMeanP = h1p + h2p < 360 ? (hMeanP + 360) / 2 : (hMeanP - 360) / 2;
      } else {
        hMeanP = hMeanP / 2;
      }
    }
    final t = 1 -
        0.17 * math.cos((hMeanP - 30) * rad) +
        0.24 * math.cos(2 * hMeanP * rad) +
        0.32 * math.cos((3 * hMeanP + 6) * rad) -
        0.20 * math.cos((4 * hMeanP - 63) * rad);
    final dTheta = 30 * math.exp(-math.pow((hMeanP - 275) / 25, 2));
    final cMeanP7 = math.pow(cMeanP, 7).toDouble();
    final rc = 2 * math.sqrt(cMeanP7 / (cMeanP7 + 6103515625.0));
    final lm50 = (lMean - 50) * (lMean - 50);
    final sl = 1 + 0.015 * lm50 / math.sqrt(20 + lm50);
    final sc = 1 + 0.045 * cMeanP;
    final sh = 1 + 0.015 * cMeanP * t;
    final rt = -math.sin(2 * dTheta * rad) * rc;
    final fl = dLp / sl, fc = dCp / sc, fh = dHp / sh;
    return math.sqrt(fl * fl + fc * fc + fh * fh + rt * fc * fh);
  }

  // Full-severity simulation matrices on linear RGB (Machado et al. 2009).
  static const _protan = [
    [0.152286, 1.052583, -0.204868],
    [0.114503, 0.786281, 0.099216],
    [-0.003882, -0.048116, 1.051998],
  ];
  static const _deutan = [
    [0.367322, 0.860646, -0.227968],
    [0.280085, 0.672501, 0.047413],
    [-0.011820, 0.042940, 0.968881],
  ];

  static double _toLinear(double c) =>
      c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

  static List<double> _apply(List<List<double>> m, List<double> rgb) => [
    for (final row in m)
      (row[0] * rgb[0] + row[1] * rgb[1] + row[2] * rgb[2]).clamp(0.0, 1.0),
  ];

  /// Linear sRGB to CIELAB (D65 white).
  static List<double> _lab(List<double> rgb) {
    final x = (0.4124 * rgb[0] + 0.3576 * rgb[1] + 0.1805 * rgb[2]) / 0.95047;
    final y = 0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2];
    final z = (0.0193 * rgb[0] + 0.1192 * rgb[1] + 0.9505 * rgb[2]) / 1.08883;
    double f(double t) =>
        t > 0.008856 ? math.pow(t, 1 / 3).toDouble() : 7.787 * t + 16 / 116;
    final fx = f(x), fy = f(y), fz = f(z);
    return [116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)];
  }
}
