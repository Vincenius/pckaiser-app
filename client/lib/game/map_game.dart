import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show ValueNotifier, visibleForTesting;
import 'package:flutter/painting.dart'
    show
        Canvas,
        Color,
        FontWeight,
        Offset,
        Paint,
        PaintingStyle,
        Path,
        RRect,
        Radius,
        Rect,
        Shadow,
        StrokeCap,
        StrokeJoin,
        TextPainter,
        TextSpan,
        TextStyle;
import 'package:game_core/game_core.dart' as gc;

import '../l10n/labels.dart';
import '../theme/pk_theme.dart' show PkColors;
import 'realm_arms.dart';
import 'realm_palette.dart';
import 'war_annex.dart';
import 'war_replay.dart';

/// World-space size of one map tile (the source sprites are 32×32 px).
const double tileSize = 32.0;

/// The Flame map: renders the 80×44 tile world from a [gc.GameState],
/// supports pinch-zoom + pan, and reports tile taps.
///
/// The whole map is rasterized into one [ui.Picture] whenever the state
/// changes; per-frame rendering is a single drawPicture — comfortably 60
/// fps even on low-end devices.
class MapGame extends FlameGame with ScaleDetector {
  MapGame({
    required gc.GameState initial,
    this.onTileTap,
    this.focusSlot,
    this.initialZoom,
  }) : _state = initial;

  /// Called with tile coordinates when the player taps the map.
  void Function(int x, int y)? onTileTap;

  /// Realm to center on once the camera is ready; defaults to whoever is
  /// currently at the turn ([gc.GameState.currentPlayer]). The read-only
  /// map viewer passes the watching seat's own realm here.
  final int? focusSlot;

  /// Zoom for that first focus (the seat's remembered zoom); null = the
  /// readable default.
  final double? initialZoom;

  /// Tile of the currently selected war unit (pulsing ring); null = none.
  (int, int)? selectedTile;

  /// The enemy army the selected unit would attack (design 2026-12-04,
  /// M04): drawn with a vermilion dashed frame until the second tap
  /// attacks or the preview is dropped. Read every frame.
  (int, int)? Function()? attackTargetTile;

  /// Box select (field cultivation / post-war annexation): a LONG-PRESS on
  /// an eligible tile anchors the box ([onLongPressTile] decides and sets
  /// [boxAnchor]); while an anchor is set, a one-finger drag moves the
  /// opposite corner ([boxCorner], via [onBoxDrag]) instead of panning —
  /// two-finger pinch still zooms/pans. The screen recomputes which tiles
  /// inside the box are eligible and keeps them in [dragSelection].
  (int, int)? boxAnchor;

  /// Opposite corner of the selection box, dragged by the finger; null
  /// while the box is just the anchor tile.
  (int, int)? boxCorner;

  /// Long-press on tile ([x],[y]): the screen returns true when it anchors
  /// a selection box there (the layer then swallows the tap-up of the same
  /// press so no tile sheet opens on release).
  bool Function(int x, int y)? onLongPressTile;

  /// Called with the tile under the finger (clamped to the map) while a
  /// box drag is in progress — the screen resizes the box and reselects.
  void Function(int x, int y)? onBoxDrag;

  /// Fired when the finger lifts off a box gesture — after sizing the box,
  /// or right after the anchoring long-press with no drag. The screen
  /// opens the batch-build sheet on it (field mode).
  void Function()? onBoxDragEnd;

  /// True while the CURRENT scale gesture resizes the box — so a pinch
  /// (zoom/pan) ending mid-selection does not count as a box drag end.
  bool _boxDragging = false;

  /// Tile indices (`y * width + x`) currently box-selected — owned by the
  /// screen (or controller), rendered here as a translucent highlight.
  Set<int> dragSelection = <int>{};

  /// Tile indices highlighted with a pulsing gold ring — set by the screen
  /// for map-based picks like seat relocation.
  Set<int> highlightTiles = <int>{};

  /// Tile indices (`y * width + x`) rendered with a dashed white-on-dark
  /// contour around their union — used by the "Felder übertragen"
  /// multi-select, which marks its picked tiles with the same dashed border
  /// style as the box frame instead of a translucent fill.
  Set<int> outlineSelection = <int>{};

  /// Base ARGB color of the selected-tile fill (green for fields, amber
  /// for annexation). The dashed box frame is always white-on-dark so it
  /// stays visible on same-hued terrain.
  int dragSelectColor = 0xFF4CAF50;

  /// Drops the selection box (mode exit / phase change).
  void clearBox() {
    boxAnchor = null;
    boxCorner = null;
  }

  final WarReplay _replay = WarReplay();

  /// The march shown last; its path and a ring stay on the map.
  WarMarchReplay? _lastMarch;

  /// Tile of the latest battle and the seconds its flash still lasts.
  (int, int)? _battleTile;
  double _battleFlash = 0;

  Completer<void>? _replayDone;

  /// End tile of the latest shown march while it lies outside the view.
  final ValueNotifier<(int, int)?> unseenMarch = ValueNotifier(null);

  bool get replaying => _replay.playing;

  /// Completes once all queued marches have been shown.
  Future<void> get replayDone {
    if (!_replay.playing) return Future.value();
    return (_replayDone ??= Completer<void>()).future;
  }

  /// Shows [steps] one after the other; call it before [updateState] puts
  /// the units on their end tiles. [fast] is the computer's quick replay;
  /// without [animate] only the last path and ring appear.
  void showWarSteps(
    List<gc.WarStep> steps, {
    bool fast = false,
    bool animate = true,
  }) {
    if (steps.isEmpty) return;
    final marches = groupWarSteps(steps);
    if (animate && isLoaded) {
      _replay.add(marches, fast: fast);
    } else {
      _finishMarch(marches.last);
    }
  }

  /// Jumps to the end of the running replay.
  void finishReplay() {
    if (!_replay.playing) return;
    _finishMarch(_replay.pending.last);
    _replay.clear();
    _endReplay();
  }

  void clearWarSteps() {
    _replay.clear();
    _lastMarch = null;
    _battleTile = null;
    unseenMarch.value = null;
    _replayDone?.complete();
    _replayDone = null;
  }

  void _finishMarch(WarMarchReplay march) {
    _lastMarch = march;
    final (x, y) = march.end;
    unseenMarch.value = isTileVisible(x, y) ? null : (x, y);
  }

  void _endReplay() {
    _rebuild();
    _replayDone?.complete();
    _replayDone = null;
  }

  void _updateReplay(double dt) {
    if (_battleFlash > 0) _battleFlash -= dt;
    final unseen = unseenMarch.value;
    if (unseen != null && isTileVisible(unseen.$1, unseen.$2)) {
      unseenMarch.value = null;
    }
    if (!_replay.playing) return;
    var rebuild = false;
    _replay.update(
      dt,
      onStep: (s) {
        if (!s.battle) return;
        _battleTile = (s.toX, s.toY);
        _battleFlash = 1.2;
      },
      onMarch: (m) {
        _finishMarch(m);
        rebuild = true;
      },
    );
    if (!_replay.playing) {
      _endReplay();
    } else if (rebuild) {
      _rebuild();
    }
  }

  bool isTileVisible(int x, int y) {
    if (!isMounted) return false;
    final view = camera.visibleWorldRect;
    return Rect.fromLTRB(
      view.left,
      view.top + _topInset / zoom,
      view.right,
      view.bottom,
    ).contains(Offset((x + 0.5) * tileSize, (y + 0.5) * tileSize));
  }

  /// Screen angle from the center of the view to tile [x],[y].
  double directionTo(int x, int y) {
    final at = camera.viewfinder.position;
    return math.atan2((y + 0.5) * tileSize - at.y, (x + 0.5) * tileSize - at.x);
  }

  /// Troop owner per tile as shown right now: units whose march is still
  /// queued stand on their start tile, the running one is drawn on top.
  Map<int, (int owner, Set<int> classes)> _shownTroops() {
    final map = _state.map;
    final shown = <int, (int, Set<int>)>{};
    void put(int owner, int x, int y, int? troopClass) {
      final entry = shown.putIfAbsent(map.index(x, y), () => (owner, {}));
      if (entry.$1 == owner && troopClass != null) entry.$2.add(troopClass);
    }

    final running = _replay.current;
    final start = <int, (int, int)>{};
    for (final m in _replay.pending) {
      // Id 0 is an unnumbered unit of an old save: it cannot be told apart.
      if (m.unitId != 0) start.putIfAbsent(m.unitId, () => m.path.first);
    }
    final moved = <int>{};
    for (final slot in {for (final m in _replay.pending) m.slot}) {
      for (final t in _state.realm(slot).troops) {
        final from = start[t.id];
        if (from == null) continue;
        moved.add(t.id);
        if (running!.unitId != t.id) put(slot, from.$1, from.$2, t.troopClass);
      }
    }
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        final owner = map.troopMarker[map.index(x, y)];
        if (owner == 0) continue;
        final here = [
          for (final t in _state.realm(owner).troops)
            if (t.x == x && t.y == y) t,
        ];
        final still = [
          for (final t in here)
            if (!moved.contains(t.id)) t,
        ];
        // A marker without a visible unit list stays as it is.
        if (here.isNotEmpty && still.isEmpty) continue;
        put(owner, x, y, null);
        for (final t in still) {
          put(owner, x, y, t.troopClass);
        }
      }
    }
    return shown;
  }

  gc.GameState _state;
  ui.Picture? _picture;
  final Map<int, ui.Image> _tiles = {};
  late double _startZoom;

  /// Tile sprite index per terrain value: the extracted sprites 00–17 map
  /// 1:1 onto terrain values — 0 Ebene, 1 Berg, 2 open water, 3–17 the
  /// shoreline variants in land-neighbor-mask order (verified against the
  /// art: 03 land below, 04 land above, 06 land left, 10 land right).
  static const List<int> _terrainSprite = [
    0,
    1,
    2,
    3,
    4,
    5,
    6,
    7,
    8,
    9,
    10,
    11,
    12,
    13,
    14,
    15,
    16,
    17,
  ];

  /// Building sprite index per building type. The extracted set is offset
  /// by one against the §24 table: 18 Kornfeld, 19 Weide, 20 Dorf,
  /// 21 Markt, 22 Stadt, 23 Burg, 24 Palast, 25 Hafen (verified visually).
  static const List<int> _buildingSprite = [-1, 18, 19, 20, 21, 22, 23, 24, 25];

  static const int _troopSprite = 35; // sword: attacking / idle own troops
  static const int _shieldSprite = 36; // shield: the war's defending side
  static const int _shipSprite = 37; // colony ship at sea

  @override
  Future<void> onLoad() async {
    images.prefix = 'assets/';
    for (var i = 0; i < 38; i++) {
      final n = i.toString().padLeft(2, '0');
      _tiles[i] = await images.load('tiles/large/$n.png');
    }
    camera.viewfinder.anchor = Anchor.center;
    camera.viewfinder.position = Vector2(
      _state.map.width * tileSize / 2,
      _state.map.height * tileSize / 2,
    );
    camera.viewfinder.zoom = 0.5;
    world.add(_MapLayer(this));
    _rebuild();
    focusOnRealm(focusSlot ?? _state.currentPlayer, zoom: initialZoom);
  }

  /// Swap in a new game state and re-rasterize.
  void updateState(gc.GameState state) {
    _state = state;
    if (_tiles.isNotEmpty) _rebuild();
  }

  /// Zoom at which one tile is [readableTilePx] logical px wide: the
  /// default when a seat's turn starts and no zoom is remembered for it.
  /// Fitting the whole realm instead shrank tiles of big realms to 16–26 px,
  /// too small to hit with a finger (UX test 2026-12).
  static const double readableTilePx = 48;
  static double get readableZoom => readableTilePx / tileSize;

  static const double _maxZoom = 6.0;

  /// Closest pinch-out: the zoom at which the map still covers the whole
  /// view (design review 2026-12-04): fitting the whole map left large
  /// black bands above and below it on a phone held upright.
  double get _minZoom => math.min(_maxZoom, _coverZoom);

  double get _coverZoom => math.max(
    size.x / (_state.map.width * tileSize),
    size.y / (_state.map.height * tileSize),
  );

  /// Behind the map (visible only while the view is resized): the app's
  /// darkest wood instead of black.
  @override
  Color backgroundColor() => PkColors.standard.nachtholz;

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    // A larger view (rotation, split screen) raises the cover zoom.
    if (size.x <= 0 || size.y <= 0) return;
    if (camera.viewfinder.zoom < _minZoom) {
      camera.viewfinder.zoom = _minZoom;
    }
    _clampCamera();
  }

  /// Height (logical px) of the bar covering the view's top edge. The map
  /// starts below it: the camera may scroll past the map's top by this much
  /// and centers on the free part (user report 2026-12-29: the top rows
  /// could not be reached). Not done by shrinking the game widget, so a bar
  /// that grows or shrinks never moves the map under the finger.
  double get topInset => _topInset;
  double _topInset = 0;
  set topInset(double value) {
    if (value == _topInset) return;
    _topInset = value;
    if (size.x <= 0 || size.y <= 0) return;
    final tile = _centeredTile;
    // Centered before the bar's height was known: keep the tile free of it.
    if (tile != null && !isTileVisible(tile.$1, tile.$2)) {
      centerOnTile(tile.$1, tile.$2);
    } else {
      _clampCamera();
    }
  }

  /// The tile the camera was last centered on, until the player pans.
  (int, int)? _centeredTile;

  /// Current camera zoom — the screen remembers it per seat across turns.
  double get zoom => camera.viewfinder.zoom;

  /// Realm the camera was last focused on with [focusOnRealm] (the seat
  /// whose zoom the screen stores when the next turn starts).
  int? focusedSlot;

  /// The seat looking at the map (own men badges, brass plaque rim). Set
  /// by the game screen: the focused realm is not always the own one —
  /// online the camera follows the opponent's turn (online test
  /// 2026-12-04). Unset, the focused realm stands in.
  int Function()? viewerSlot;

  int get _ownSlot => viewerSlot?.call() ?? focusedSlot ?? _state.currentPlayer;

  /// Centers the camera on [slot]'s royal seat — called at the start of
  /// every player turn. [zoom] restores the seat's remembered scale; null
  /// uses [readableZoom]. The view no longer refits the realm every turn,
  /// which made the map jump and change scale between turns.
  void focusOnRealm(int slot, {double? zoom}) {
    final realm = _state.realm(slot);
    camera.viewfinder.zoom = (zoom ?? readableZoom).clamp(_minZoom, _maxZoom);
    focusedSlot = slot;
    centerOnTile(realm.capitalX, realm.capitalY);
  }

  /// Centers the camera on tile [x],[y] at the current zoom.
  void centerOnTile(int x, int y) {
    // No isMounted guard: the first call comes from onLoad, before the game
    // is mounted, and must still place the camera on the royal seat.
    _centeredTile = (x, y);
    camera.viewfinder.position = Vector2(
      (x + 0.5) * tileSize,
      (y + 0.5) * tileSize - _topInset / (2 * zoom),
    );
    if (size.x > 0 && size.y > 0) _clampCamera();
  }

  /// Centers the camera on tile [x],[y] — used when a war unit is picked
  /// from the war panel's LIST (user request 2026-08-08): the army may be
  /// anywhere on the map, and hunting for the pulsing ring by hand made
  /// the list useless for anything but the units already on screen. Zooms
  /// IN to [minZoom] when the view is further out than that, and never
  /// zooms out — a player who deliberately zoomed in keeps their scale.
  void focusOnTile(int x, int y, {double minZoom = 1.2}) {
    if (!isMounted) return;
    if (camera.viewfinder.zoom < minZoom) {
      camera.viewfinder.zoom = minZoom;
    }
    centerOnTile(x, y);
  }

  void _rebuild() {
    final troops = _shownTroops();
    final ownSlot = _ownSlot;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final map = _state.map;
    final paint = Paint();

    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        final cell = Rect.fromLTWH(
          x * tileSize,
          y * tileSize,
          tileSize,
          tileSize,
        );
        _drawSprite(canvas, _terrainSprite[map.terrainAt(x, y)], cell, paint);

        final building = map.buildingAt(x, y);
        if (building != gc.Building.none) {
          _drawSprite(canvas, _buildingSprite[building], cell, paint);
          // A war-plundered field lies fallow (engine rule 2026-07-19):
          // darken it so the lost yield is readable off the map.
          if (map.isDevastatedAt(x, y, _state.year)) {
            canvas.drawRect(cell, Paint()..color = const Color(0x77201008));
          }
        }

        final owner = map.ownerAt(x, y);
        if (owner != gc.World.niemand) {
          bool foreign(int nx, int ny) =>
              !map.inBounds(nx, ny) || map.ownerAt(nx, ny) != owner;
          RealmPalette.paintOwnership(
            canvas,
            cell,
            owner,
            state: _state,
            left: foreign(x - 1, y),
            top: foreign(x, y - 1),
            right: foreign(x + 1, y),
            bottom: foreign(x, y + 1),
          );
          final realm = _state.realm(owner);
          if (realm.capitalX == x && realm.capitalY == y) {
            RealmPalette.paintCapital(canvas, cell, owner, state: _state);
          }
        }
        // The visible state encodes the troop owner in the marker: the
        // war's defending side gets the shield, everyone else the sword —
        // on a realm-colored badge so armies are attributable at a glance.
        final troop = troops[map.index(x, y)];
        if (troop != null) {
          _drawTroop(canvas, cell, paint, troop.$1, troop.$2);
          final men = menBadgeCount(_state, ownSlot, troop.$1, x, y);
          if (men != null) _drawMenBadge(canvas, cell, men);
        }
      }
    }
    _drawShips(canvas, paint);
    _drawSpiedTroops(canvas, paint);
    _labelSpots = _realmLabelSpots();
    // Release the previous rasterization's native memory right away —
    // _rebuild runs on every state notification.
    _picture?.dispose();
    _picture = recorder.endRecording();
  }

  /// An army badge on [cell].
  void _drawTroop(
    Canvas canvas,
    Rect cell,
    Paint paint,
    int troopOwner,
    Set<int> classes,
  ) {
    final war = _state.activeWar;
    final sprite = war != null && troopOwner == war.defenderSlot
        ? _shieldSprite
        : _troopSprite;
    canvas.drawCircle(
      cell.center,
      tileSize * 0.42,
      Paint()
        ..color = RealmPalette.colorFor(
          troopOwner,
          state: _state,
        ).withValues(alpha: 0.8),
    );
    canvas.drawCircle(
      cell.center,
      tileSize * 0.42,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xEEFFFFFF),
    );
    _drawSprite(canvas, sprite, cell.deflate(tileSize / 5), paint);
    _drawTroopClassGlyph(canvas, cell, classes);
  }

  /// The men shown on the army badge of [owner] at [x],[y] for the viewer
  /// [ownSlot]: the summed men of the viewer's own troops there, null for
  /// a foreign army (its strength is hidden information, espionage only)
  /// or an empty field. Every realm the viewer's player holds counts as
  /// own (control follows the ruler).
  @visibleForTesting
  static int? menBadgeCount(
    gc.GameState state,
    int ownSlot,
    int owner,
    int x,
    int y,
  ) {
    if (!gc.humanControlledSlots(state, ownSlot).contains(owner)) return null;
    var men = 0;
    for (final t in state.realm(owner).troops) {
      if (t.x == x && t.y == y) men += t.men;
    }
    return men > 0 ? men : null;
  }

  /// Head count of the viewer's own army on [cell]: a dark tab at the
  /// badge's top right (design 2026-12-04, user decision).
  void _drawMenBadge(Canvas canvas, Rect cell, int men) {
    final pk = PkColors.standard;
    final painter = TextPainter(
      text: TextSpan(
        text: '$men',
        style: TextStyle(
          color: pk.leinen,
          fontFamily: 'SourceSans3',
          fontSize: tileSize * 0.28,
          fontWeight: FontWeight.w700,
          height: 1.1,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    final w = painter.width + tileSize * 0.16;
    final h = painter.height + tileSize * 0.04;
    final tab = Rect.fromLTWH(cell.right - w + 2, cell.top - 2, w, h);
    final rrect = RRect.fromRectAndRadius(tab, const Radius.circular(3));
    canvas.drawRRect(rrect, Paint()..color = pk.nachtholz.withAlpha(0xE6));
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = pk.messingDunkel,
    );
    painter.paint(
      canvas,
      Offset(
        tab.center.dx - painter.width / 2,
        tab.center.dy - painter.height / 2,
      ),
    );
  }

  /// Class letters (e.g. I/K/A, localized) on a troop badge's lower edge — the Gattung is
  /// battlefield-observable (user rule 2026-07-19: the Schere-Stein-Papier
  /// counters need visible classes to play against). Drawn for every army
  /// whose unit list the visible state carries: the viewer's own troops
  /// and, at war, the enemy's ([gc.visibleStateFor] keeps both sides'
  /// lists). Distinct classes of a stack are joined ("IK"); men and
  /// quality stay hidden as before.
  void _drawTroopClassGlyph(Canvas canvas, Rect cell, Set<int> classes) {
    if (classes.isEmpty) return;
    final text = [
      for (final c in classes.toList()..sort()) troopClassInitial(c),
    ].join();
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: Color(0xFFFFFFFF),
          fontSize: tileSize * 0.3,
          fontWeight: FontWeight.w800,
          shadows: [
            Shadow(blurRadius: 3, color: Color(0xDD000000)),
            Shadow(blurRadius: 1, color: Color(0xDD000000)),
          ],
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(
        cell.center.dx - painter.width / 2,
        cell.bottom - painter.height + 2,
      ),
    );
  }

  /// Faded ghost badges for enemy units known from the newest military
  /// intel report per target (positions as of the spy year). The state is
  /// the seated player's visible copy, so only their own realm carries
  /// intel reports. Tiles with a live (visible) troop marker are skipped —
  /// real knowledge beats stale intel.
  void _drawSpiedTroops(Canvas canvas, Paint paint) {
    final map = _state.map;
    final ghostPaint = Paint()..color = const Color(0x77FFFFFF);
    for (final realm in _state.realms) {
      final newestByTarget = <int, gc.IntelReport>{};
      for (final report in realm.intelReports) {
        if (report.values.containsKey('unitCount')) {
          newestByTarget[report.targetSlot] = report; // list is in order
        }
      }
      for (final report in newestByTarget.values) {
        final units = report.values['unitCount'] ?? 0;
        for (var i = 0; i < units; i++) {
          final x = report.values['unit${i}X'];
          final y = report.values['unit${i}Y'];
          // Defensive: a report without positions is skipped.
          if (x == null || y == null || !map.inBounds(x, y)) continue;
          if (map.troopMarker[map.index(x, y)] != 0) continue;
          final cell = Rect.fromLTWH(
            x * tileSize,
            y * tileSize,
            tileSize,
            tileSize,
          );
          canvas.drawCircle(
            cell.center,
            tileSize * 0.42,
            Paint()
              ..color = RealmPalette.colorFor(
                report.targetSlot,
                state: _state,
              ).withValues(alpha: 0.35),
          );
          canvas.drawCircle(
            cell.center,
            tileSize * 0.42,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5
              ..color = const Color(0x88FFFFFF),
          );
          _drawSprite(
            canvas,
            _troopSprite,
            cell.deflate(tileSize / 5),
            ghostPaint,
          );
        }
      }
    }
  }

  /// Colony ships at sea. The state is the seated player's visible copy:
  /// foreign realms carry no ships (hidden information), so everything
  /// here may be drawn.
  void _drawShips(Canvas canvas, Paint paint) {
    for (final realm in _state.realms) {
      for (final ship in realm.ships) {
        final cell = Rect.fromLTWH(
          ship.x * tileSize,
          ship.y * tileSize,
          tileSize,
          tileSize,
        );
        canvas.drawCircle(
          cell.center,
          tileSize * 0.42,
          Paint()
            ..color = RealmPalette.colorFor(
              realm.slot,
              state: _state,
            ).withValues(alpha: 0.8),
        );
        canvas.drawCircle(
          cell.center,
          tileSize * 0.42,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = const Color(0xEEFFFFFF),
        );
        _drawSprite(canvas, _shipSprite, cell.deflate(tileSize / 6), paint);
      }
    }
  }

  /// Below this zoom the realm name plaques are hidden (see
  /// [_paintRealmLabels]).
  static const double _plaqueMinZoom = 0.5;

  /// Where each realm's plaque goes, refreshed with the map picture.
  List<(int slot, int x, int y)> _labelSpots = const [];

  /// The plaques are painted every frame, NOT into the cached map
  /// picture: their size follows the current zoom, and a picture recorded
  /// at another zoom blew them up (online test 2026-12-04).
  void _paintRealmLabels(Canvas canvas) {
    // Far out the plaques would cover the map and shrink below a readable
    // size: hide them instead of scaling them down.
    if (zoom < _plaqueMinZoom) return;
    final unit = 1 / zoom;
    final ownSlot = _ownSlot;
    for (final (slot, x, y) in _labelSpots) {
      _drawPlaque(canvas, slot, x, y, unit, own: slot == ownSlot);
    }
  }

  /// Country-name plaque spot per realm: under the capital flag while
  /// the realm still owns that tile, otherwise on the owned tile nearest
  /// its territory's centroid. Realms without any land get no label — a
  /// conquered (or overrun) realm must not haunt the map at its old seat.
  List<(int, int, int)> _realmLabelSpots() {
    final spots = <(int, int, int)>[];
    final map = _state.map;
    final owned = <int, List<(int, int)>>{};
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        final owner = map.ownerAt(x, y);
        if (owner != gc.World.niemand) {
          owned.putIfAbsent(owner, () => []).add((x, y));
        }
      }
    }
    for (final realm in _state.realms) {
      if (realm.isVacant) continue;
      final tiles = owned[realm.slot];
      if (tiles == null || tiles.isEmpty) continue;
      int labelX;
      int labelY;
      if (map.ownerAt(realm.capitalX, realm.capitalY) == realm.slot) {
        labelX = realm.capitalX;
        labelY = realm.capitalY;
      } else {
        var cx = 0.0;
        var cy = 0.0;
        for (final (x, y) in tiles) {
          cx += x;
          cy += y;
        }
        cx /= tiles.length;
        cy /= tiles.length;
        var best = tiles.first;
        var bestDist = double.infinity;
        for (final (x, y) in tiles) {
          final dist = (x - cx) * (x - cx) + (y - cy) * (y - cy);
          if (dist < bestDist) {
            bestDist = dist;
            best = (x, y);
          }
        }
        (labelX, labelY) = best;
      }
      spots.add((realm.slot, labelX, labelY));
    }
    return spots;
  }

  /// Name plaque under a realm's label tile (design 2026-12-04): shield in
  /// the realm color + name in the title face on a dark translucent plate,
  /// a brass rim for the viewer's own realm. [unit] is one screen pixel in
  /// world units, so the plaque keeps its on-screen size at every zoom.
  void _drawPlaque(
    Canvas canvas,
    int slot,
    int tileX,
    int tileY,
    double unit, {
    required bool own,
  }) {
    final pk = PkColors.standard;
    final painter = TextPainter(
      text: TextSpan(
        text: realmName(slot),
        style: TextStyle(
          color: pk.leinen,
          fontFamily: 'GrenzeGotisch',
          fontSize: 15 * unit,
          fontWeight: FontWeight.w600,
          height: 1.15,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    final shieldW = 13 * unit;
    final shieldH = shieldW * 1.2;
    final padL = 5 * unit, padR = 8 * unit, gap = 5 * unit, padV = 2 * unit;
    final width = padL + shieldW + gap + painter.width + padR;
    final height = math.max(painter.height, shieldH) + 2 * padV;
    final plate = Rect.fromLTWH(
      (tileX + 0.5) * tileSize - width / 2,
      (tileY + 1) * tileSize + 2 * unit,
      width,
      height,
    );
    final rrect = RRect.fromRectAndRadius(plate, Radius.circular(3 * unit));
    canvas.drawRRect(rrect, Paint()..color = pk.nachtholz.withAlpha(0xE6));
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = unit
        ..color = own ? pk.messingDunkel : pk.fuge,
    );
    paintArms(
      canvas,
      Rect.fromLTWH(
        plate.left + padL,
        plate.center.dy - shieldH / 2,
        shieldW,
        shieldH,
      ),
      RealmArms.of(slot, state: _state),
    );
    painter.paint(
      canvas,
      Offset(
        plate.left + padL + shieldW + gap,
        plate.center.dy - painter.height / 2,
      ),
    );
  }

  void _drawSprite(Canvas canvas, int index, Rect dest, Paint paint) {
    final image = _tiles[index];
    if (image == null) return;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      dest,
      paint,
    );
  }

  // --- Land claim overlay -------------------------------------------

  AnnexView? _annexCache;
  Object? _annexKey;

  /// The winner's claim view for the current selection, or null when this
  /// screen does not show a claim (no settlement, or not the winner's).
  /// In annex mode [dragSelection] IS the claim selection.
  AnnexView? _annexView() {
    final war = _state.activeWar;
    if (war == null ||
        war.phase != gc.WarPhase.settlement ||
        war.winnerSlot == null ||
        war.winnerSlot != _ownSlot) {
      return null;
    }
    final key = (
      _state,
      dragSelection.length,
      Object.hashAllUnordered(dragSelection),
    );
    if (key != _annexKey || _annexCache == null) {
      _annexKey = key;
      _annexCache = AnnexView.of(_state, dragSelection);
    }
    return _annexCache;
  }

  // --- Gestures -------------------------------------------------------

  @override
  void onScaleStart(ScaleStartInfo info) {
    _startZoom = camera.viewfinder.zoom;
  }

  @override
  void onScaleEnd(ScaleEndInfo info) {
    if (_boxDragging) {
      _boxDragging = false;
      onBoxDragEnd?.call();
    }
  }

  @override
  void onScaleUpdate(ScaleUpdateInfo info) {
    // Box select: while an anchor is set, a one-finger drag moves the box
    // corner under the finger instead of panning. Two-finger gestures
    // still zoom/pan below so the player can navigate meanwhile.
    if (boxAnchor != null && info.pointerCount < 2) {
      _boxDragging = true;
      _dragBoxAt(info.eventPosition.widget);
      return;
    }
    if (info.pointerCount >= 2) {
      // raw.scale is direction-independent (pointer distance), unlike
      // scale.global.y which ignores horizontal pinches (e.g. two thumbs).
      camera.viewfinder.zoom = (_startZoom * info.raw.scale).clamp(
        _minZoom,
        _maxZoom,
      );
    }
    final delta = info.delta.global;
    _centeredTile = null;
    camera.viewfinder.position -=
        Vector2(delta.x, delta.y) / camera.viewfinder.zoom;
    _clampCamera();
  }

  /// Reports the map tile under a screen point (widget-relative) to
  /// [onBoxDrag] during a box drag. Mirrors `_MapLayer.onTapUp`:
  /// `camera.globalToLocal` maps the widget point into world space, then a
  /// floor by [tileSize] gives the tile — clamped to the map so dragging
  /// past the edge sizes the box up to the border instead of freezing it.
  void _dragBoxAt(Vector2 widgetPoint) {
    final world = camera.globalToLocal(widgetPoint);
    final map = _state.map;
    final x = (world.x / tileSize).floor().clamp(0, map.width - 1);
    final y = (world.y / tileSize).floor().clamp(0, map.height - 1);
    onBoxDrag?.call(x, y);
  }

  /// Keeps the visible area inside the map: the camera center may not get
  /// closer to an edge than half the viewport (in world units). When the
  /// whole map fits on one axis, that axis is centered instead. The top
  /// edge ends below the bar ([topInset]), not behind it.
  void _clampCamera() {
    final zoom = camera.viewfinder.zoom;
    final halfW = size.x / (2 * zoom);
    final halfH = size.y / (2 * zoom);
    final mapW = _state.map.width * tileSize;
    final mapH = _state.map.height * tileSize;
    double axis(double value, double half, double max, [double inset = 0]) =>
        2 * half - inset >= max
        ? (max - inset) / 2
        : value.clamp(half - inset, max - half);
    final p = camera.viewfinder.position;
    camera.viewfinder.position = Vector2(
      axis(p.x, halfW, mapW),
      axis(p.y, halfH, mapH, _topInset / zoom),
    );
  }
}

/// World-space map layer: draws the cached picture and receives taps in
/// world coordinates (the camera transform is applied by Flame).
class _MapLayer extends PositionComponent with TapCallbacks {
  _MapLayer(this.game)
    : super(
        size: Vector2(
          game._state.map.width * tileSize,
          game._state.map.height * tileSize,
        ),
      );

  final MapGame game;

  /// Clock for the pulsing selection ring.
  double _time = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
    game._updateReplay(dt);
  }

  @override
  void render(Canvas canvas) {
    final picture = game._picture;
    if (picture != null) canvas.drawPicture(picture);
    _renderWarReplay(canvas);
    final annex = game._annexView();
    _renderDragSelection(canvas, fill: annex == null);
    if (annex != null) _renderAnnex(canvas, annex);
    _renderOutlineSelection(canvas);
    _renderSelection(canvas);
    _renderAttackTarget(canvas);
    game._paintRealmLabels(canvas);
  }

  /// Path and ring of the latest march, the marching unit, battle flash.
  void _renderWarReplay(Canvas canvas) {
    Offset center(num x, num y) =>
        Offset((x + 0.5) * tileSize, (y + 0.5) * tileSize);
    final march = game._replay.current ?? game._lastMarch;
    final position = game._replay.position;
    if (march != null) {
      final color = RealmPalette.colorFor(march.slot, state: game._state);
      final line = Path();
      for (final (i, (x, y)) in march.path.indexed) {
        final c = center(x, y);
        i == 0 ? line.moveTo(c.dx, c.dy) : line.lineTo(c.dx, c.dy);
      }
      // Dark outline below: the realm color may match the terrain.
      for (final (width, c) in [(7.0, const Color(0xAA000000)), (4.0, color)]) {
        canvas.drawPath(
          line,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = c,
        );
      }
      final at = position ?? (march.end.$1.toDouble(), march.end.$2.toDouble());
      final pulse = 0.5 + 0.5 * math.sin(_time * 5);
      final classes = {
        for (final t in game._state.realm(march.slot).troops)
          if (position != null
              ? march.unitId != 0 && t.id == march.unitId
              : (t.x, t.y) == march.end)
            t.troopClass,
      };
      // At rest it repeats the badge on top of the line, unless the unit fell.
      if (position != null || classes.isNotEmpty) {
        game._drawTroop(
          canvas,
          Rect.fromCenter(
            center: center(at.$1, at.$2),
            width: tileSize,
            height: tileSize,
          ),
          Paint(),
          march.slot,
          classes,
        );
      }
      canvas.drawCircle(
        center(at.$1, at.$2),
        tileSize * (0.5 + 0.08 * pulse),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFFFFFFFF),
      );
    }
    final battle = game._battleTile;
    if (battle != null && game._battleFlash > 0) {
      final blink = 0.5 + 0.5 * math.sin(_time * 16);
      canvas.drawRect(
        Rect.fromLTWH(
          battle.$1 * tileSize,
          battle.$2 * tileSize,
          tileSize,
          tileSize,
        ),
        Paint()..color = const Color(0xFFFF3B30).withValues(alpha: 0.7 * blink),
      );
    }
  }

  /// Box-selection overlay: a translucent fill on every selected tile
  /// (the eligible ones inside the box) plus a dashed frame around the
  /// whole dragged box. Drawn per-frame (not baked into the picture) so
  /// the selection tracks the finger live.
  void _renderDragSelection(Canvas canvas, {bool fill = true}) {
    final base = Color(game.dragSelectColor);
    if (fill && game.dragSelection.isNotEmpty) {
      final width = game._state.map.width;
      final fill = Paint()..color = base.withValues(alpha: 0.33);
      for (final idx in game.dragSelection) {
        final x = idx % width;
        final y = idx ~/ width;
        canvas.drawRect(
          Rect.fromLTWH(x * tileSize, y * tileSize, tileSize, tileSize),
          fill,
        );
      }
    }
    final anchor = game.boxAnchor;
    if (anchor == null) return;
    final corner = game.boxCorner ?? anchor;
    final left = math.min(anchor.$1, corner.$1) * tileSize;
    final top = math.min(anchor.$2, corner.$2) * tileSize;
    final right = (math.max(anchor.$1, corner.$1) + 1) * tileSize;
    final bottom = (math.max(anchor.$2, corner.$2) + 1) * tileSize;
    final frame = Rect.fromLTRB(left, top, right, bottom).deflate(1);
    // White dashes over a wider dark underlay: readable on green land,
    // bright water and shoreline alike (the mode color alone drowned in
    // same-hued terrain — the green frame was invisible on grass).
    _drawDashedRect(
      canvas,
      frame,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0xB3000000),
    );
    _drawDashedRect(
      canvas,
      frame,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFFFFFFFF),
    );
  }

  /// The winner's land claim (design 2026-12-04, M06) in three states:
  /// chosen tiles the claim really takes in brass (fill + frame), chosen
  /// ones it cannot take with a brass frame only, and tiles a tap may still
  /// add with a dashed moss frame. Everything else stays unmarked — a tap
  /// there explains why.
  void _renderAnnex(Canvas canvas, AnnexView view) {
    final width = game._state.map.width;
    final pk = PkColors.standard;
    Rect cell(int idx) => Rect.fromLTWH(
      (idx % width) * tileSize,
      (idx ~/ width) * tileSize,
      tileSize,
      tileSize,
    );
    final dark = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..color = const Color(0x99000000);
    final moss = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = pk.moos;
    for (final idx in view.selectable) {
      final rect = cell(idx).deflate(3);
      _drawDashedRect(canvas, rect, dark);
      _drawDashedRect(canvas, rect, moss);
    }
    final fill = Paint()..color = pk.messing.withValues(alpha: 0.42);
    final frame = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = pk.messing;
    for (final idx in game.dragSelection) {
      final rect = cell(idx);
      if (view.planned.contains(idx)) canvas.drawRect(rect, fill);
      canvas.drawRect(rect.deflate(1.5), frame);
    }
  }

  /// Vermilion dashed frame on the previewed attack target.
  void _renderAttackTarget(Canvas canvas) {
    final target = game.attackTargetTile?.call();
    if (target == null) return;
    final (x, y) = target;
    final pulse = 0.5 + 0.5 * math.sin(_time * 5);
    final rect = Rect.fromLTWH(
      x * tileSize,
      y * tileSize,
      tileSize,
      tileSize,
    ).inflate(1 + pulse * 2);
    canvas.drawRect(
      rect,
      Paint()..color = PkColors.standard.zinnober.withValues(alpha: 0.22),
    );
    _drawDashedRect(
      canvas,
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = const Color(0xB3000000),
    );
    _drawDashedRect(
      canvas,
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = PkColors.standard.zinnober,
    );
  }

  /// Dashed white-on-dark outline around the OUTER CONTOUR of the tiles in
  /// [MapGame.outlineSelection] — the "Felder übertragen" multi-select marks
  /// its picked tiles with the same dashed border style as the box frame,
  /// so adjacent selected fields share one continuous border (no interior
  /// lines between them). The outline sits on every edge that separates a
  /// selected tile from a non-selected one; collinear edges are merged into
  /// single dashed segments.
  void _renderOutlineSelection(Canvas canvas) {
    final selected = game.outlineSelection;
    if (selected.isEmpty) return;
    final map = game._state.map;
    final width = map.width;
    final height = map.height;
    final dark = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = const Color(0xB3000000);
    final white = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFFFFFFFF);

    // Horizontal boundary edges: between rows (y-1) and y, at column x.
    for (var y = 0; y <= height; y++) {
      final cols = <int>[];
      for (var x = 0; x < width; x++) {
        final above = y > 0 && selected.contains((y - 1) * width + x);
        final below = y < height && selected.contains(y * width + x);
        if (above != below) cols.add(x);
      }
      var start = 0;
      for (var i = 0; i < cols.length; i++) {
        if (i == 0 || cols[i] != cols[i - 1] + 1) start = cols[i];
        final last = i == cols.length - 1 || cols[i + 1] != cols[i] + 1;
        if (last) {
          _drawOutlineSegment(
            canvas,
            Offset(start * tileSize, y * tileSize),
            Offset((cols[i] + 1) * tileSize, y * tileSize),
            dark,
            white,
          );
        }
      }
    }

    // Vertical boundary edges: between columns (x-1) and x, at row y.
    for (var x = 0; x <= width; x++) {
      final rows = <int>[];
      for (var y = 0; y < height; y++) {
        final left = x > 0 && selected.contains(y * width + (x - 1));
        final right = x < width && selected.contains(y * width + x);
        if (left != right) rows.add(y);
      }
      var start = 0;
      for (var i = 0; i < rows.length; i++) {
        if (i == 0 || rows[i] != rows[i - 1] + 1) start = rows[i];
        final last = i == rows.length - 1 || rows[i + 1] != rows[i] + 1;
        if (last) {
          _drawOutlineSegment(
            canvas,
            Offset(x * tileSize, start * tileSize),
            Offset(x * tileSize, (rows[i] + 1) * tileSize),
            dark,
            white,
          );
        }
      }
    }
  }

  /// One dashed outline segment: the dark underlay first, then the white
  /// line over it — the same white-on-dark border style as the box frame.
  void _drawOutlineSegment(
    Canvas canvas,
    Offset from,
    Offset to,
    Paint dark,
    Paint white,
  ) {
    _drawDashedLine(canvas, from, to, dark);
    _drawDashedLine(canvas, from, to, white);
  }

  /// Dashed rectangle outline (Canvas has no dash support of its own).
  void _drawDashedRect(Canvas canvas, Rect rect, Paint paint) {
    _drawDashedLine(canvas, rect.topLeft, rect.topRight, paint);
    _drawDashedLine(canvas, rect.topRight, rect.bottomRight, paint);
    _drawDashedLine(canvas, rect.bottomRight, rect.bottomLeft, paint);
    _drawDashedLine(canvas, rect.bottomLeft, rect.topLeft, paint);
  }

  /// Dashed line from [from] to [to] using the same dash rhythm everywhere.
  void _drawDashedLine(Canvas canvas, Offset from, Offset to, Paint paint) {
    const dash = 6.0;
    const gap = 4.0;
    final total = (to - from).distance;
    if (total == 0) return;
    final dir = (to - from) / total;
    var at = 0.0;
    while (at < total) {
      final end = math.min(at + dash, total);
      canvas.drawLine(from + dir * at, from + dir * end, paint);
      at = end + gap;
    }
  }

  /// Pulsing ring around the selected war unit.
  void _renderSelection(Canvas canvas) {
    final selected = game.selectedTile;
    if (selected == null) {
      _renderHighlightedTiles(canvas);
      return;
    }
    final (x, y) = selected;
    final pulse = 0.5 + 0.5 * math.sin(_time * 5);
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        x * tileSize,
        y * tileSize,
        tileSize,
        tileSize,
      ).inflate(2 + pulse * 2),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFFFFEB3B).withValues(alpha: 0.6 + 0.4 * pulse),
    );
    _renderHighlightedTiles(canvas);
  }

  /// Pulsing gold ring on every tile in [MapGame.highlightTiles] — used
  /// for map-based picks like seat relocation.
  void _renderHighlightedTiles(Canvas canvas) {
    if (game.highlightTiles.isEmpty) return;
    final width = game._state.map.width;
    final pulse = 0.5 + 0.5 * math.sin(_time * 4);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0xFFFFD700).withValues(alpha: 0.5 + 0.5 * pulse);
    for (final idx in game.highlightTiles) {
      final x = idx % width;
      final y = idx ~/ width;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          x * tileSize,
          y * tileSize,
          tileSize,
          tileSize,
        ).inflate(2 + pulse * 2),
        const Radius.circular(6),
      );
      canvas.drawRRect(rect, paint);
    }
  }

  /// True after a long-press anchored a selection box: the tap-up of that
  /// same press must not also fire [MapGame.onTileTap] (which would open a
  /// tile sheet over the fresh selection).
  bool _swallowTap = false;

  @override
  void onLongTapDown(TapDownEvent event) {
    final x = (event.localPosition.x / tileSize).floor();
    final y = (event.localPosition.y / tileSize).floor();
    final map = game._state.map;
    if (x >= 0 && x < map.width && y >= 0 && y < map.height) {
      _swallowTap = game.onLongPressTile?.call(x, y) ?? false;
    }
  }

  @override
  void onTapCancel(TapCancelEvent event) {
    _swallowTap = false;
  }

  @override
  void onTapUp(TapUpEvent event) {
    if (_swallowTap) {
      _swallowTap = false;
      // Lift right after the anchoring long-press (no drag): the box
      // gesture is complete — a single-tile box.
      game.onBoxDragEnd?.call();
      return;
    }
    final x = (event.localPosition.x / tileSize).floor();
    final y = (event.localPosition.y / tileSize).floor();
    final map = game._state.map;
    if (x >= 0 && x < map.width && y >= 0 && y < map.height) {
      game.onTileTap?.call(x, y);
    }
  }
}
