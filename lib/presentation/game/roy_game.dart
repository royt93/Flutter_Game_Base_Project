import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'package:flame/cache.dart';
import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flame_tiled/flame_tiled.dart';
import 'package:flutter/material.dart'
    show Canvas, Color, Colors, Offset, Paint;

import '../../core/game_event_bus.dart';
import '../../core/neon_theme.dart';
import '../../core/utils/object_pool.dart';
import '../widgets/common/game_joystick.dart';
import 'pooled_component.dart';
import 'tiled_terrain_collision.dart';

/// Minimal Flame starter template (FEAT-14): proves `FlameGame`/`Component`/
/// `GameWidget` actually wire up end-to-end in this package — the `flame`
/// dependency existed but nothing used the game-loop engine before this.
/// Deliberately not a real game: one background color + one tappable
/// [TappableCircle]. A consumer app building a real game should extend this
/// rather than reading it as a template to copy-paste from scratch.
class RoyGame extends FlameGame with HasCollisionDetection {
  RoyGame({
    this.eventBus,
    this.enablePlayableCharacter = false,
    this.showClassicDemo = true,
    this.arenaMapFileName,
    this.spriteLoader,
    List<TerrainCollider> terrainColliders = const [],
  }) : terrainColliders = List.of(terrainColliders) {
    images = Images();
  }

  final bool enablePlayableCharacter;
  final bool showClassicDemo;
  final String? arenaMapFileName;
  final Future<Sprite> Function(String assetName)? spriteLoader;
  PlayableCharacter? player;
  TiledComponent? arena;
  final List<TerrainCollider> terrainColliders;
  Future<void>? arenaLoad;
  Future<void>? playerLoad;

  late final TappableCircle circle;

  // IDEA-65: the collision-detection counterpart to ENH-81's pooling demo
  // above — proves `HasCollisionDetection`/`CollisionCallbacks`/hitboxes
  // actually wire up through a real `GameWidget`, since neither existed
  // anywhere in this package with more than unit-test coverage before.
  late final BouncingOrb orb;

  // FEAT-88: optional — a game that never passes one behaves exactly as
  // before (TappableCircle's null-check below is a no-op). Lets a consumer
  // bridge gameplay events (tap, defeat, combo, ...) to business-logic
  // services (EconomyWallet, AchievementService, AnalyticsProvider, ...)
  // without RoyGame itself knowing about any of them.
  final GameEventBus? eventBus;

  // ENH-81: proves ObjectPool (`core/utils/object_pool.dart`)/PooledComponent
  // (`pooled_component.dart`) actually wired into a REAL Flame component
  // lifecycle — both existed in the package with only unit-test coverage,
  // no usage a consumer could copy. Reused for every tap-triggered sparkle
  // burst instead of creating+disposing N components per tap. `maxCapacity`
  // covers several overlapping bursts (rapid taps) without unbounded growth
  // — see ObjectPool's own doc comment for the overflow policy (acquire()
  // always succeeds; release() disposes the excess instead of retaining
  // it).
  final ObjectPool<SparkleParticle> sparklePool = ObjectPool<SparkleParticle>(
    create: SparkleParticle.new,
    maxCapacity: 24,
  );

  @override
  Color backgroundColor() => NeonTheme.bgMid;

  @override
  Future<void> onLoad() async {
    // Flame's auto-created CameraComponent defaults to Anchor.center — world
    // (0,0) maps to the viewport's CENTER, not its top-left corner. This
    // template (and anything positioning components via traditional
    // top-left world coordinates, e.g. `circle.position = size / 2` below)
    // assumes world space maps 1:1 to screen pixels instead — without this,
    // `camera.localToGlobal(...)` (used by FlameTrackedOverlay, IDEA-07)
    // silently doubles any position that happens to equal size / 2.
    camera.viewfinder.anchor = Anchor.topLeft;
    if (showClassicDemo) {
      circle = TappableCircle()..position = size / 2;
      add(circle);

      orb = BouncingOrb()..position = Vector2(size.x * 0.2, size.y * 0.2);
      add(orb);
    }

    if (arenaMapFileName != null) {
      arenaLoad = _loadArena(arenaMapFileName!);
    }

    if (enablePlayableCharacter) {
      player = PlayableCharacter()
        ..position = Vector2(size.x * 0.45, size.y * 0.4);
      world.add(player!);
      playerLoad = _loadPlayerSprites();
    }
  }

  Future<void> _loadArena(String mapFileName) async {
    final loaded = await TiledComponent.load(
      mapFileName,
      Vector2.all(48),
      prefix: 'assets/tiles/',
      images: images,
      priority: -10,
    );
    arena = loaded;
    world.add(loaded);
    final colliders = readTiledTerrainColliders(
      loaded.tileMap.map,
      destinationTileSize: loaded.tileMap.destTileSize,
    );
    terrainColliders.addAll(colliders);
    for (final collider in colliders) {
      world.add(collider.toComponent());
    }
  }

  Future<void> _loadPlayerSprites() async {
    final loader = spriteLoader;
    if (loader == null) return;
    final idle = await loader('survivor1_gun.png');
    final attack = await loader('survivor1_machine.png');
    player?.setSprites(idle: idle, attack: attack);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (isLoaded && showClassicDemo) circle.position = size / 2;
  }

  /// Disposes every image this game cached, for a game that will not be shown
  /// again. Not done automatically: Flame allows the same game to be attached
  /// to a new `GameWidget`, and its components still draw those images.
  /// Also clears `flame_tiled`'s process-wide atlas cache, which keeps handles
  /// to them.
  void releaseImages() {
    images.clearCache();
    TiledAtlas.clearCache();
  }

  /// Acquires [count] [SparkleParticle]s from [sparklePool], fans them out
  /// radially from [at], and adds them to the component tree. Each one
  /// returns itself to the pool automatically (via [PooledComponent])
  /// once its own lifetime ends and Flame removes it — no manual release
  /// bookkeeping needed at the call site.
  void spawnSparkleBurst(Vector2 at, {int count = 8}) {
    for (var i = 0; i < count; i++) {
      final particle = sparklePool.acquire();
      final angle = (i / count) * 2 * math.pi;
      particle
        ..reset(
          position: at,
          direction: Vector2(math.cos(angle), math.sin(angle)),
          color: NeonTheme.gemColors[i % NeonTheme.gemColors.length],
        )
        ..attachToPool(() => sparklePool.release(particle));
      (showClassicDemo ? this : world).add(particle);
    }
  }
}

/// One decaying particle in a tap-triggered burst (ENH-81) — shrinks and
/// fades over [_lifetimeSeconds], then removes itself; [PooledComponent]
/// then returns it to [RoyGame.sparklePool] automatically. [reset] (not the
/// constructor) sets per-spawn state, since a pooled instance is reused
/// across many bursts instead of being constructed fresh each time.
class SparkleParticle extends CircleComponent with PooledComponent {
  SparkleParticle() : super(radius: 6, anchor: Anchor.center);

  static const _lifetimeSeconds = 0.6;
  static const _speed = 120.0;

  Vector2 _direction = Vector2.zero();
  double _age = 0;

  void reset({
    required Vector2 position,
    required Vector2 direction,
    required Color color,
  }) {
    this.position = position.clone();
    _direction = direction;
    _age = 0;
    scale = Vector2.all(1);
    paint = Paint()..color = color;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    position += _direction * _speed * dt;
    final t = (_age / _lifetimeSeconds).clamp(0.0, 1.0);
    paint.color = paint.color.withValues(alpha: 1 - t);
    scale = Vector2.all(1 - t * 0.6);
    if (_age >= _lifetimeSeconds) removeFromParent();
  }
}

/// A circle that flips between two `NeonTheme` accents on tap — the single
/// piece of interactive state this starter template proves works through a
/// real `GameWidget` (see `neon_dialog.dart`'s overlay pattern doc comment,
/// which this template's demo screen also exercises).
class TappableCircle extends CircleComponent
    with TapCallbacks, HasGameReference<RoyGame>, CollisionCallbacks {
  TappableCircle()
    : super(
        radius: 40,
        anchor: Anchor.center,
        paint: Paint()..color = NeonTheme.cyan,
      );

  bool tapped = false;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    // IDEA-65: a hitbox is required for `HasCollisionDetection` to ever
    // consider this component — without one, `BouncingOrb` would just
    // pass straight through it. `radius:` passed explicitly — the
    // no-args `CircleHitbox()` does NOT auto-infer it from this
    // component's own `radius`, it defaults to a zero-size hitbox that
    // never collides with anything. Awaited so the hitbox is guaranteed
    // mounted (in `children`) by the time `onLoad` itself completes,
    // rather than merely queued.
    await add(CircleHitbox(radius: radius));
  }

  @override
  void onTapDown(TapDownEvent event) {
    tapped = !tapped;
    paint.color = tapped ? NeonTheme.magenta : NeonTheme.cyan;
    // ENH-81: tap trigger for the pooled sparkle burst demo.
    game.spawnSparkleBurst(position);
    // FEAT-88: bridges this Flame-world tap to any business-logic
    // subscriber (EconomyWallet, AchievementService, ...) wired up through
    // the optional GameEventBus — see GameDemoScreen for a live example.
    game.eventBus?.emit(const CircleTappedEvent());
  }

  /// IDEA-65: called by [BouncingOrb] on collision — a visible reaction on
  /// BOTH sides of a hit, not just the orb, so the demo reads as "these 2
  /// things touched" rather than "the orb noticed something". Overwritten
  /// by the next tap's own color flip either way — no dedicated
  /// "un-flash" timer needed for a starter template.
  void flashFromCollision() {
    paint.color = NeonTheme.gold;
  }
}

/// Bounces around the viewport and reverses off its edges — the
/// collision-detection counterpart (IDEA-65) to [SparkleParticle]'s
/// pooling demo: on touching [TappableCircle], both components flash
/// [NeonTheme.gold], proving Flame's `CollisionCallbacks`/hitbox wiring
/// actually fires through a real `GameWidget`, not just a unit test
/// constructing `CircleHitbox` in isolation.
class BouncingOrb extends CircleComponent
    with HasGameReference<RoyGame>, CollisionCallbacks {
  BouncingOrb()
    : super(
        radius: 16,
        anchor: Anchor.center,
        paint: Paint()..color = NeonTheme.lime,
      );

  /// Logical pixels/second — public so a test can drive deterministic
  /// bounce math without waiting on real elapsed time.
  Vector2 velocity = Vector2(90, 70);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    // See TappableCircle.onLoad's own comment for why `radius:` must be
    // explicit here.
    await add(CircleHitbox(radius: radius));
  }

  @override
  void update(double dt) {
    super.update(dt);
    position += velocity * dt;

    final bounds = game.size;
    if (position.x - radius <= 0 || position.x + radius >= bounds.x) {
      velocity.x = -velocity.x;
      position.x = _clampToBounds(position.x, radius, bounds.x);
    }
    if (position.y - radius <= 0 || position.y + radius >= bounds.y) {
      velocity.y = -velocity.y;
      position.y = _clampToBounds(position.y, radius, bounds.y);
    }
  }

  /// `value.clamp(radius, extent - radius)` throws `ArgumentError` (BUG-97)
  /// once a tiny viewport makes `extent - radius < radius` (lower bound >
  /// upper bound) — e.g. a 20px-wide viewport with this 16px-radius orb.
  /// Falls back to the viewport's center in that case instead of crashing.
  double _clampToBounds(double value, double radius, double extent) {
    final upper = extent - radius;
    if (upper < radius) return extent / 2;
    return value.clamp(radius, upper);
  }

  @override
  void onCollisionStart(
    Set<Vector2> intersectionPoints,
    PositionComponent other,
  ) {
    super.onCollisionStart(intersectionPoints, other);
    if (other is TappableCircle) {
      paint.color = NeonTheme.gold;
      other.flashFromCollision();
    }
  }
}

/// Fires whenever [TappableCircle] is tapped — the one demo [GameEvent]
/// this starter template ships, so `GameDemoScreen` has something concrete
/// to subscribe to (FEAT-88). A real game defines its own event types
/// (`EntityDefeated`, `LevelCompleted`, ...) the same way, outside this
/// package.
class CircleTappedEvent extends GameEvent {
  const CircleTappedEvent();
}

/// A playable character moving in 8 directions with attack action.
class PlayableCharacter extends PositionComponent
    with HasGameReference<RoyGame>, CollisionCallbacks {
  PlayableCharacter({
    this.speed = 120.0,
    Sprite? idleSprite,
    Sprite? attackSprite,
    this.onAttack,
  }) : _idleSprite = idleSprite,
       _attackSprite = attackSprite,
       super(size: Vector2(51, 43), anchor: Anchor.center) {
    if (!speed.isFinite || speed <= 0) {
      throw ArgumentError.value(speed, 'speed', 'must be finite and positive');
    }
  }

  final double speed;
  void Function()? onAttack;
  Sprite? _idleSprite;
  Sprite? _attackSprite;

  Vector2 _velocity = Vector2.zero();
  GameJoystickDirection _direction = GameJoystickDirection.idle;
  double _attackTimer = 0.0;
  static const double _attackDuration = 0.2;

  bool get isAttacking => _attackTimer > 0;
  bool get hasSprites => _idleSprite != null && _attackSprite != null;
  GameJoystickDirection get direction => _direction;

  void setSprites({required Sprite idle, required Sprite attack}) {
    _idleSprite = idle;
    _attackSprite = attack;
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    await add(CircleHitbox(radius: size.x / 2 - 2));
  }

  void setMoveInput(GameJoystickDirection direction, Offset unitVector) {
    _direction = direction;
    if (unitVector == Offset.zero || direction == GameJoystickDirection.idle) {
      _velocity = Vector2.zero();
      return;
    }
    final len = unitVector.distance;
    final normalized = len > 0 ? unitVector / len : Offset.zero;
    _velocity = Vector2(normalized.dx * speed, normalized.dy * speed);
    angle = math.atan2(normalized.dy, normalized.dx);
  }

  void attack() {
    _attackTimer = _attackDuration;
    final callback = onAttack;
    if (callback != null) {
      callback();
    } else {
      game.spawnSparkleBurst(
        position + Vector2(math.cos(angle) * 20, math.sin(angle) * 20),
        count: 4,
      );
    }
    game.eventBus?.emit(const PlayerAttackedEvent());
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_attackTimer > 0) {
      _attackTimer = math.max(0, _attackTimer - dt);
    }
    final delta = _velocity * dt;
    final steps = (delta.length / (size.x / 4)).ceil().clamp(1, 4096);
    final step = delta / steps.toDouble();
    for (var i = 0; i < steps; i++) {
      final candidateX = Vector2(position.x + step.x, position.y);
      if (!_blockedAt(candidateX)) position.x = candidateX.x;
      final candidateY = Vector2(position.x, position.y + step.y);
      if (!_blockedAt(candidateY)) position.y = candidateY.y;
    }
    if (game.arena == null) {
      final bounds = game.size;
      position.x = position.x.clamp(size.x / 2, bounds.x - size.x / 2);
      position.y = position.y.clamp(size.y / 2, bounds.y - size.y / 2);
    }
  }

  bool _blockedAt(Vector2 center) {
    final playerRect = Rect.fromCenter(
      center: Offset(center.x, center.y),
      width: size.x * 0.5,
      height: size.y * 0.5,
    );
    return game.terrainColliders.any(
      (collider) => terrainColliderOverlapsRect(collider, playerRect),
    );
  }

  @override
  void render(Canvas canvas) {
    final sprite = isAttacking ? (_attackSprite ?? _idleSprite) : _idleSprite;
    if (sprite != null) {
      sprite.render(canvas, size: size);
    } else {
      final paint = Paint()
        ..color = isAttacking ? NeonTheme.gold : NeonTheme.cyan;
      canvas.drawCircle(Offset.zero, size.x / 2, paint);
      final headingPaint = Paint()..color = Colors.white;
      canvas.drawCircle(Offset(size.x * 0.35, 0), 4, headingPaint);
    }
  }
}

/// Emitted on [RoyGame.eventBus] (when one is set) each time the player
/// character performs its attack action. Carries no data.
class PlayerAttackedEvent extends GameEvent {
  const PlayerAttackedEvent();
}
