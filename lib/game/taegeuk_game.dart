import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/extensions.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult, ValueNotifier;

import '../audio/audio_service.dart';
import '../core/constants.dart';
import '../models/belt_and_meta.dart';
import '../models/boon.dart';
import '../models/constellation_catalog.dart';
import '../models/hero_build.dart';
import '../models/run_state.dart';
import '../services/storage_service.dart';
import '../simulation/arena_geometry.dart';
import '../simulation/combat_engine.dart';
import '../simulation/enemy_ai.dart';
import '../simulation/movement_controller.dart';
import '../simulation/room_director.dart';
import '../ui/boon_artwork.dart';
import 'components/arena_renderer.dart';
import 'components/enemy_component.dart';
import 'components/fighter_component.dart';
import 'components/hero_visual_composer.dart';
import 'components/vfx_components.dart';

/// Top-level overlay state pushed to the Flutter HUD/modal layer.
enum GameOverlayState {
  title,
  playing,
  boonPicker,
  scrollUpgrade,
  altar,
  records,
  merchant,
  pause,
  runSummary,
}

/// Interactive hubs, stations, and exit gates within the Dojang and run rooms.
enum DojangZone { dummy, altar, records, portal, merchant, sanctuary, gate }

/// Nearby contextual interaction prompt surfaced both in-world and in the HUD.
class InteractPrompt {
  const InteractPrompt({
    required this.zone,
    required this.label,
    required this.worldPosition,
    this.doorId,
  });

  final DojangZone zone;
  final String label;
  final Vector2 worldPosition;
  final int? doorId;
}

/// Immutable post-run summary displayed on victory or defeat.
class RunSummaryData {
  RunSummaryData({
    required this.victory,
    required this.roomsCleared,
    required this.totalRooms,
    required this.enemiesDefeated,
    required this.elapsedSeconds,
    required this.insigniasEarned,
    required this.wonCollected,
    required this.newBestRoom,
    required this.newBestTime,
    required this.beltRank,
    List<EquippedBoon> boons = const [],
  }) : boons = List.unmodifiable(boons);

  final bool victory;
  final int roomsCleared;
  final int totalRooms;
  final int enemiesDefeated;
  final double elapsedSeconds;
  final int insigniasEarned;
  final int wonCollected;
  final bool newBestRoom;
  final bool newBestTime;
  final BeltRank beltRank;
  final List<EquippedBoon> boons;
}

/// Immutable UI state snapshot pushed from [TaegeukGame] to Flutter overlays.
class HudSnapshot {
  HudSnapshot({
    required this.inDojang,
    required this.hasSavedRun,
    this.savedRunRoomIndex,
    required this.hp,
    required this.maxHp,
    required this.shield,
    required this.revivesLeft,
    required this.dashCharges,
    required this.maxDashCharges,
    required this.dashRechargeProgress,
    required this.kiCharges,
    required this.maxKiCharges,
    required this.kiRechargeProgress,
    required this.specialCooldown,
    required this.specialCooldownDuration,
    required this.furyGauge,
    required this.isCounterReady,
    required this.roomIndex,
    required this.totalRooms,
    required this.actNumber,
    required this.biome,
    required this.roomType,
    required this.roomCleared,
    required this.won,
    required this.pendingInsignias,
    required this.totalInsignias,
    required this.beltRank,
    required this.totalUpgradeRanks,
    this.loadout = const HeroLoadout(),
    this.unlockedNodeCount = 0,
    this.boonCelebration,
    List<EquippedBoon> boons = const [],
    this.bossName,
    this.bossHp = 0,
    this.bossMaxHp = 0,
    this.bossPhase = 1,
    this.dummyCombo = 0,
    this.dummyDps = 0.0,
    this.interactPrompt,
    this.interactZone,
    List<BoonOffer> pendingBoonOffers = const [],
    this.pendingBoonTrigram,
    List<ShopItem> shopItems = const [],
    required this.meta,
    this.lastRunSummary,
    required this.elapsedSeconds,
    required this.enemiesRemaining,
    required this.isPaused,
    required this.sfxEnabled,
    required this.musicEnabled,
    required this.hapticsEnabled,
    this.toastMessage,
  }) : boons = List.unmodifiable(boons),
       pendingBoonOffers = List.unmodifiable(pendingBoonOffers),
       shopItems = List.unmodifiable(shopItems);

  factory HudSnapshot.initial(MetaProgress meta) {
    final stats = ConstellationStatsResolver.resolve(meta);
    final baseHp = CombatEngine.computeMaxHp(
      meta: meta,
      boons: const [],
      buildStats: stats,
    );
    return HudSnapshot(
      inDojang: true,
      hasSavedRun: false,
      hp: baseHp,
      maxHp: baseHp,
      shield: 0,
      revivesLeft: stats.revivesPerRun,
      dashCharges: stats.baseDashCharges,
      maxDashCharges: stats.baseDashCharges,
      dashRechargeProgress: 0.0,
      kiCharges: stats.maxKiCharges,
      maxKiCharges: stats.maxKiCharges,
      kiRechargeProgress: 0.0,
      specialCooldown: 0.0,
      specialCooldownDuration:
          GameConstants.specialCooldown * stats.specialCooldownMultiplier,
      furyGauge: 0.0,
      isCounterReady: false,
      roomIndex: 0,
      totalRooms: GameConstants.totalRooms,
      actNumber: 0,
      biome: Biome.dojang,
      roomType: RoomType.dojang,
      roomCleared: true,
      won: 0,
      pendingInsignias: 0,
      totalInsignias: meta.insignias,
      beltRank: meta.beltRank,
      totalUpgradeRanks: meta.totalUnlockedNodes,
      loadout: meta.loadout,
      unlockedNodeCount: meta.totalUnlockedNodes,
      meta: meta,
      elapsedSeconds: 0.0,
      enemiesRemaining: 0,
      isPaused: false,
      sfxEnabled: meta.sfxEnabled,
      musicEnabled: meta.musicEnabled,
      hapticsEnabled: meta.hapticsEnabled,
    );
  }

  final bool inDojang;
  final bool hasSavedRun;
  final int? savedRunRoomIndex;
  final int hp;
  final int maxHp;
  final int shield;
  final int revivesLeft;
  final int dashCharges;
  final int maxDashCharges;
  final double dashRechargeProgress;
  final int kiCharges;
  final int maxKiCharges;
  final double kiRechargeProgress;
  final double specialCooldown;
  final double specialCooldownDuration;
  final double furyGauge;
  final bool isCounterReady;
  final int roomIndex;
  final int totalRooms;
  final int actNumber;
  final Biome biome;
  final RoomType roomType;
  final bool roomCleared;
  final int won;
  final int pendingInsignias;
  final int totalInsignias;
  final BeltRank beltRank;
  final int totalUpgradeRanks;
  final HeroLoadout loadout;
  final int unlockedNodeCount;
  final BoonCelebrationData? boonCelebration;
  final List<EquippedBoon> boons;
  final String? bossName;
  final int bossHp;
  final int bossMaxHp;
  final int bossPhase;
  final int dummyCombo;
  final double dummyDps;
  final String? interactPrompt;
  final DojangZone? interactZone;
  final List<BoonOffer> pendingBoonOffers;
  final Trigram? pendingBoonTrigram;
  final List<ShopItem> shopItems;
  final MetaProgress meta;
  final RunSummaryData? lastRunSummary;
  final double elapsedSeconds;
  final int enemiesRemaining;
  final bool isPaused;
  final bool sfxEnabled;
  final bool musicEnabled;
  final bool hapticsEnabled;
  final String? toastMessage;
}

/// Core Flame 2.5D engine driving **Taegeuk Strike**.
///
/// Wires pure-Dart movement, combat, enemy AI, room progression, and offline
/// persistence into a crisp Y-sorted pixel-art world with full-bleed `270px`
/// ultrawide camera scaling, hitstop, Perfect Dodge slow-mo, micro-shake,
/// Korean biome ambient particles, bundled WAV audio, and Android haptics.
class TaegeukGame extends FlameGame with KeyboardEvents {
  TaegeukGame({
    required StorageService storage,
    AudioService? audio,
    this.testMode = false,
    int? seed,
  }) : _storage = storage,
       _meta = storage.loadMeta(),
       _rng = Random(seed) {
    this.audio = audio ?? AudioService(meta: _meta, testMode: testMode);
    _movement = MovementController(meta: _meta);
    hudNotifier = ValueNotifier<HudSnapshot>(HudSnapshot.initial(_meta));
    overlayNotifier = ValueNotifier<GameOverlayState>(GameOverlayState.title);
  }

  /// Computes the full-bleed visible world size anchored to `270px` logical
  /// height, guarded against non-positive viewports and clamped within the
  /// minimum `680x420` outer arena artwork so ultrawide 21:9 shows zero void.
  static Vector2 computeVisibleWorldSize(Vector2 viewportSize) {
    if (!viewportSize.x.isFinite ||
        !viewportSize.y.isFinite ||
        viewportSize.x <= 0.0 ||
        viewportSize.y <= 0.0) {
      return Vector2(480.0, GameConstants.logicalHeight);
    }
    final aspect = viewportSize.x / viewportSize.y;
    final width = (GameConstants.logicalHeight * aspect).clamp(
      1.0,
      GameConstants.minArenaWidth,
    );
    return Vector2(width, GameConstants.logicalHeight);
  }

  static const int _maxParticles = 160;
  static const double _kiProjectileSpeed = 300.0;
  static const double _interactRadius = 46.0;
  static const double _floorSpikeCycle = 4.0;
  static const double _hudSyncInterval = 0.06;

  final StorageService _storage;
  final bool testMode;
  final Random _rng;

  late final AudioService audio;
  late final ValueNotifier<HudSnapshot> hudNotifier;
  late final ValueNotifier<GameOverlayState> overlayNotifier;

  final CombatEngine _combat = CombatEngine();
  final EnemyAIController _enemyAi = EnemyAIController();
  late final MovementController _movement;

  PixelAtlas? _atlas;
  MetaProgress _meta;
  RunState? _activeRun;
  RunState? _roomEntryRunSnapshot;
  RunSummaryData? _lastRunSummary;
  ArenaBounds _currentArena = ArenaLayouts.forBiome(Biome.dojang);

  bool _inDojang = true;
  bool _isPaused = false;
  bool _loaded = false;
  bool _sanctuaryHealed = false;
  bool _pendingScrollFromRoom = false;
  bool _hasSavedRunCache = false;
  int? _savedRunRoomCache;

  // Player combat stats mirrored cleanly for Dojang & active run.
  int _dojangHp = GameConstants.baseMaxHp;
  int _dojangShield = 0;

  // Live world entities and VFX pools.
  final List<Component> _roomComponents = [];
  final List<EnemyInstance> _enemies = [];
  final Map<String, EnemyComponent> _enemyComponents = {};
  final Set<String> _knownDeadIds = {};
  final List<YSorterPropComponent> _gateProps = [];
  final List<({DojangZone zone, String label, YSorterPropComponent prop})>
  _stationProps = [];
  FighterComponent? _fighterComponent;

  final List<KiProjectile> _kiProjectiles = [];
  final List<EnemyProjectile> _enemyProjectiles = [];
  final List<HazardZone> _hazards = [];
  final List<FloatingDamageText> _floatingTexts = [];
  final List<BurstParticle> _particles = [];
  final List<SlashArcVfx> _slashes = [];
  final List<ExpandingRingVfx> _rings = [];
  final List<LightningBoltVfx> _bolts = [];

  List<BoonOffer> _pendingBoonOffers = const [];
  InteractPrompt? _currentPrompt;

  // Touch & keyboard input queues.
  Vector2 _touchStick = Vector2.zero();
  bool _touchKickHeld = false;
  bool _queuedKick = false;
  bool _queuedDash = false;
  bool _queuedSpecial = false;
  bool _queuedKi = false;
  bool _queuedFury = false;
  final Set<LogicalKeyboardKey> _pressedKeys = {};

  // Camera & juice timers.
  Vector2 _cameraFocus = Vector2.zero();
  double _shakeTimer = 0.0;
  double _shakeMagnitude = 0.0;
  Vector2 _shakeDir = Vector2.zero();
  double _spikeClock = 0.0;
  double _ambientParticleTimer = 0.0;
  double _hudSyncTimer = 0.0;
  double _toastTimer = 0.0;
  String? _toastMessage;
  BoonCelebrationData? _boonCelebration;
  double _boonCelebrationTimer = 0.0;
  bool _hitFloorSpikeThisCycle = false;
  int _previousOverlayIndex = GameOverlayState.playing.index;

  // Dojang training dummy live combo & DPS meter.
  int _dummyCombo = 0;
  double _dummyResetTimer = 0.0;
  final List<({double time, int damage})> _dummyHits = [];
  double _simClock = 0.0;

  MetaProgress get meta => _meta;
  PixelAtlas? get atlas => _atlas;
  RunState? get activeRun => _activeRun;
  ArenaBounds get currentArena => _currentArena;
  bool get inDojang => _inDojang;
  Vector2 get playerPosition => _movement.position;
  List<EnemyInstance> get enemies => List.unmodifiable(_enemies);
  List<BoonOffer> get pendingBoonOffers =>
      List.unmodifiable(_pendingBoonOffers);

  @visibleForTesting
  void killEnemyForTesting(EnemyInstance enemy) => _handleEnemyKilled(enemy);

  @override
  Color backgroundColor() => GameConstants.inkBlack;

  @override
  Future<void> onLoad() async {
    if (_loaded) return;
    _loaded = true;
    await super.onLoad();

    if (hasLayout) {
      camera.viewfinder.anchor = Anchor.center;
      camera.viewfinder.visibleGameSize = computeVisibleWorldSize(size);
    }

    _meta = _storage.loadMeta();
    _refreshSavedRunCache();
    audio.updateMeta(_meta);
    _movement.applyLoadout(meta: _meta, boons: const []);
    _dojangHp = CombatEngine.computeMaxHp(meta: _meta, boons: const []);

    if (!testMode) {
      await audio.init();
      await _loadAtlasAssets();
      audio.startBgm();
    }

    _loadDojangWorld();
    overlayNotifier.value = GameOverlayState.title;
    _emitHudSnapshot();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (hasLayout) {
      camera.viewfinder.anchor = Anchor.center;
      camera.viewfinder.visibleGameSize = computeVisibleWorldSize(size);
      _snapCameraToFocus();
    }
  }

  @override
  void onRemove() {
    audio.dispose();
    super.onRemove();
  }

  Future<void> _loadAtlasAssets() async {
    try {
      final manifestJson = await rootBundle.loadString(
        'assets/images/atlas_manifest.json',
      );
      final heroImage = await images.load('hero_sheet.png');
      final beltImage = await images.load('hero_belt_overlay.png');
      final enemiesImage = await images.load('enemies_sheet.png');
      final tilesImage = await images.load('tiles_and_props.png');
      _atlas = PixelAtlas.parse(
        heroImage: heroImage,
        beltOverlayImage: beltImage,
        enemiesImage: enemiesImage,
        tilesAndPropsImage: tilesImage,
        manifestJson: manifestJson,
      );
    } catch (_) {
      _atlas = null;
    }
  }

  // ---------------------------------------------------------------------------
  // Public input bridge (called by ControlsOverlay & keyboard handler)
  // ---------------------------------------------------------------------------

  void setMoveVector(Vector2 stick) {
    if (!stick.x.isFinite || !stick.y.isFinite) {
      _touchStick = Vector2.zero();
      return;
    }
    _touchStick = stick.length > 1.0 ? stick.normalized() : stick.clone();
  }

  void setKickHeld(bool held) {
    _touchKickHeld = held;
  }

  void pressKick() {
    _queuedKick = true;
  }

  void pressDash() {
    _queuedDash = true;
  }

  void pressSpecial() {
    _queuedSpecial = true;
  }

  void pressKi() {
    _queuedKi = true;
  }

  void pressFury() {
    _queuedFury = true;
  }

  void pressInteract() {
    if (overlayNotifier.value != GameOverlayState.playing) return;
    final prompt = _currentPrompt;
    if (prompt == null) return;

    audio.triggerHaptic(HapticKind.selection);
    switch (prompt.zone) {
      case DojangZone.altar:
        openOverlay(GameOverlayState.altar);
      case DojangZone.records:
        openOverlay(GameOverlayState.records);
      case DojangZone.portal:
        startNewRun();
      case DojangZone.merchant:
        openOverlay(GameOverlayState.merchant);
      case DojangZone.sanctuary:
        _claimSanctuaryHeal();
      case DojangZone.gate:
        if (prompt.doorId != null) {
          _enterGate(prompt.doorId!);
        }
      case DojangZone.dummy:
        break;
    }
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    _pressedKeys
      ..clear()
      ..addAll(keysPressed);

    if (event is KeyDownEvent) {
      final key = event.logicalKey;
      if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.keyP) {
        if (overlayNotifier.value == GameOverlayState.playing ||
            overlayNotifier.value == GameOverlayState.pause) {
          togglePause();
          return KeyEventResult.handled;
        }
        if (overlayNotifier.value == GameOverlayState.altar ||
            overlayNotifier.value == GameOverlayState.records ||
            overlayNotifier.value == GameOverlayState.merchant) {
          closeOverlay();
          return KeyEventResult.handled;
        }
      }

      if (overlayNotifier.value != GameOverlayState.playing) {
        return KeyEventResult.ignored;
      }

      if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.keyL) {
        pressDash();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyJ || key == LogicalKeyboardKey.keyZ) {
        pressKick();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyK || key == LogicalKeyboardKey.keyX) {
        pressSpecial();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyU || key == LogicalKeyboardKey.keyC) {
        pressKi();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyI || key == LogicalKeyboardKey.keyV) {
        pressFury();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyE || key == LogicalKeyboardKey.enter) {
        pressInteract();
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }

  // ---------------------------------------------------------------------------
  // Public flow API (called by Flutter overlays & lifecycle hooks)
  // ---------------------------------------------------------------------------

  /// Enters the interactive Dojang hub without erasing any saved run checkpoint.
  void enterDojang() {
    _isPaused = false;
    _activeRun = null;
    _roomEntryRunSnapshot = null;
    _lastRunSummary = null;
    _pendingBoonOffers = const [];
    _pendingScrollFromRoom = false;
    _loadDojangWorld();
    overlayNotifier.value = GameOverlayState.playing;
    audio.resumeBgm();
    _emitHudSnapshot();
  }

  /// Starts a fresh 9-room roguelite run at Room 1 (Pátio Hanok) and writes the
  /// initial room-boundary checkpoint immediately.
  void startNewRun({int? seed}) {
    final runSeed = seed ?? _rng.nextInt(1 << 30);
    _isPaused = false;
    _lastRunSummary = null;
    _pendingBoonOffers = const [];
    _pendingScrollFromRoom = false;
    final stats = ConstellationStatsResolver.resolve(_meta);
    final maxHp = CombatEngine.computeMaxHp(
      meta: _meta,
      boons: const [],
      buildStats: stats,
    );
    final initialRun = RunState(
      roomIndex: 1,
      biome: RoomDirector.biomeForRoom(1),
      roomType: RoomDirector.roomTypeForRoom(1),
      hp: maxHp,
      maxHp: maxHp,
      ginsengBonusHp: 0,
      shield: stats.startingShield,
      revivesLeft: stats.revivesPerRun,
      furyGauge: 0.0,
      won: 0,
      pendingInsignias: 0,
      seed: runSeed,
    );
    _activeRun = initialRun;
    _inDojang = false;
    _enterRoom(initialRun, spawnEnemies: true);
    _commitRoomBoundaryCheckpoint(initialRun);
    overlayNotifier.value = GameOverlayState.playing;
    audio.resumeBgm();
    _showToast('Ato I · Pátio Hanok');
    _emitHudSnapshot();
  }

  /// Restores the saved room-boundary checkpoint from [StorageService],
  /// safely reconciling HP, revives, and shield against the active build.
  bool continueSavedRun() {
    final rawSaved = _storage.loadActiveRun();
    if (rawSaved == null) return false;

    final stats = ConstellationStatsResolver.resolve(_meta);
    final reconciledMaxHp = CombatEngine.computeMaxHp(
      meta: _meta,
      boons: rawSaved.boons,
      ginsengBonusHp: rawSaved.ginsengBonusHp,
      buildStats: stats,
    );
    final saved = rawSaved.copyWith(
      maxHp: reconciledMaxHp,
      hp: rawSaved.hp.clamp(1, reconciledMaxHp),
      revivesLeft: rawSaved.revivesLeft.clamp(0, stats.revivesPerRun),
      shield: rawSaved.shield.clamp(0, GameConstants.maxTotalShieldCap),
    );

    _isPaused = false;
    _lastRunSummary = null;
    _activeRun = saved;
    _roomEntryRunSnapshot = saved;
    _hasSavedRunCache = true;
    _savedRunRoomCache = saved.roomIndex;
    _inDojang = false;
    _pendingScrollFromRoom =
        !saved.roomCleared &&
        saved.pendingScrollUpgrade &&
        saved.roomType != RoomType.merchant &&
        saved.roomType != RoomType.sanctuary;

    final shouldSpawnEnemies =
        !saved.roomCleared &&
        saved.roomType != RoomType.merchant &&
        saved.roomType != RoomType.sanctuary;
    _enterRoom(saved, spawnEnemies: shouldSpawnEnemies);

    if (saved.pendingBoonTrigram != null) {
      _openBoonPicker(saved.pendingBoonTrigram!);
    } else if (saved.pendingScrollUpgrade) {
      if (saved.boons.any((b) => b.level < GameConstants.maxBoonLevel)) {
        _clearPendingInputs();
        _isPaused = true;
        overlayNotifier.value = GameOverlayState.scrollUpgrade;
      } else {
        _pendingScrollFromRoom = false;
        _activeRun = saved.copyWith(pendingScrollUpgrade: false);
        _commitRoomBoundaryCheckpoint(_activeRun!);
        overlayNotifier.value = GameOverlayState.playing;
      }
    } else {
      overlayNotifier.value = GameOverlayState.playing;
    }
    audio.resumeBgm();
    _emitHudSnapshot();
    return true;
  }

  /// Deletes the saved run checkpoint from disk and refreshes the HUD snapshot.
  Future<void> abandonSavedRun() async {
    await _storage.clearActiveRun();
    _roomEntryRunSnapshot = null;
    _hasSavedRunCache = false;
    _savedRunRoomCache = null;
    if (!_inDojang) {
      enterDojang();
      return;
    }
    _emitHudSnapshot();
  }

  /// Applies the selected Trigram [BoonOffer], computes Max HP using explicit
  /// [RunState.ginsengBonusHp], fires the `1.6s` celebration banner + dual
  /// elemental shockwaves, and saves a room-boundary checkpoint.
  void selectBoonOffer(BoonOffer offer) {
    final run = _activeRun;
    if (run == null) return;

    final applied = BoonPoolService.applyOffer(run.boons, offer);
    final nextMaxHp = CombatEngine.computeMaxHp(
      meta: _meta,
      boons: applied.boons,
      ginsengBonusHp: run.ginsengBonusHp,
    );
    final maxHpGain = max(0, nextMaxHp - run.maxHp);
    final nextHp = (run.hp + maxHpGain).clamp(0, nextMaxHp);

    final updated = run.copyWith(
      boons: applied.boons,
      maxHp: nextMaxHp,
      hp: nextHp,
      won: run.won + applied.bonusWon,
      rewardClaimed: true,
      clearPendingBoonTrigram: true,
      furyGauge: _movement.furyGauge,
    );
    _activeRun = updated;
    _pendingBoonOffers = const [];
    _movement.applyLoadout(meta: _meta, boons: updated.boons);
    _commitRoomBoundaryCheckpoint(updated);

    audio.playSfx(GameSfx.boonPick);
    audio.triggerHaptic(HapticKind.medium);
    final isGold = offer.kind == BoonOfferKind.goldFallback;
    final def = offer.definition;
    final accent = isGold
        ? GameConstants.imperialGold
        : (def?.trigram.color ?? GameConstants.imperialGold);
    final subtitle = isGold
        ? '+${offer.bonusWon} WON'
        : '${offer.kind == BoonOfferKind.replaceSlot ? 'TROCADO' : 'ADQUIRIDO'} · NV.${offer.level} · ${(offer.rarity ?? BoonRarity.common).displayName.toUpperCase()}';
    _triggerBoonCelebration(
      BoonCelebrationData(
        boonId: offer.boonId,
        isGold: isGold,
        title: isGold ? '+${offer.bonusWon} Won!' : (def?.name ?? 'Bênção'),
        subtitle: subtitle,
        accentColor: accent,
        rarity: offer.rarity,
        level: offer.level,
      ),
    );
    _clearPendingInputs();
    overlayNotifier.value = GameOverlayState.playing;
    _isPaused = false;
    _emitHudSnapshot();
  }

  /// Upgrades an owned Boon by +1 level (up to [GameConstants.maxBoonLevel]).
  void upgradeBoonById(BoonId boonId) {
    final run = _activeRun;
    if (run == null) return;

    var upgraded = false;
    var nextLevel = 1;
    var rarity = BoonRarity.common;
    final nextBoons = <EquippedBoon>[];
    for (final boon in run.boons) {
      if (!upgraded &&
          boon.id == boonId &&
          boon.level < GameConstants.maxBoonLevel) {
        upgraded = true;
        nextLevel = boon.level + 1;
        rarity = boon.rarity;
        nextBoons.add(boon.copyWith(level: nextLevel));
      } else {
        nextBoons.add(boon);
      }
    }
    if (!upgraded) return;

    final updated = run.copyWith(
      boons: nextBoons,
      rewardClaimed: _pendingScrollFromRoom ? true : run.rewardClaimed,
      pendingScrollUpgrade: false,
      furyGauge: _movement.furyGauge,
    );
    _activeRun = updated;
    _pendingScrollFromRoom = false;
    _movement.applyLoadout(meta: _meta, boons: updated.boons);
    _commitRoomBoundaryCheckpoint(updated);

    audio.playSfx(GameSfx.boonPick);
    audio.triggerHaptic(HapticKind.medium);
    final def = BoonCatalog.byId(boonId);
    _triggerBoonCelebration(
      BoonCelebrationData(
        boonId: boonId,
        title: def.name,
        subtitle: 'EVOLUÍDO · NV.$nextLevel',
        accentColor: def.trigram.color,
        rarity: rarity,
        level: nextLevel,
      ),
    );
    _clearPendingInputs();
    overlayNotifier.value = GameOverlayState.playing;
    _isPaused = false;
    _emitHudSnapshot();
  }

  void _triggerBoonCelebration(BoonCelebrationData data) {
    _boonCelebration = data;
    _boonCelebrationTimer = 1.6;
    _spawnExpandingRing(
      _movement.position,
      8.0,
      58.0,
      data.accentColor,
      strokeWidth: 3.0,
    );
    _spawnExpandingRing(
      _movement.position,
      4.0,
      38.0,
      GameConstants.imperialGold,
      strokeWidth: 2.0,
    );
    _spawnBurst(
      _movement.position + Vector2(0, -10),
      count: 16,
      color: data.accentColor,
      speed: 110.0,
      life: 0.45,
    );
  }

  /// Purchases a Tea House or Sanctuary merchant item priced in *Won*.
  /// Synchronizes Insignia payouts with [RoomDirector.generateShopStock]
  /// (`+40` for rooms `>= 7`, `+25` for earlier rooms).
  bool buyShopItem(ShopItem item) {
    final run = _activeRun;
    if (run == null) return false;
    final idx = run.shopItems.indexWhere((s) => s.id == item.id);
    if (idx < 0) return false;
    final current = run.shopItems[idx];
    if (current.purchased || run.won < current.priceWon) return false;

    if (current.kind == ShopItemKind.scrollUpgrade &&
        !run.boons.any((b) => b.level < GameConstants.maxBoonLevel)) {
      return false;
    }

    final nextShop = List<ShopItem>.from(run.shopItems);
    nextShop[idx] = current.copyWith(purchased: true);

    var nextWon = run.won - current.priceWon;
    var nextHp = run.hp;
    var nextMaxHp = run.maxHp;
    var nextGinsengBonusHp = run.ginsengBonusHp;
    Trigram? openTrigram;
    var openScroll = false;

    switch (current.kind) {
      case ShopItemKind.healTea:
        final heal = max(1, (nextMaxHp * 0.40).round());
        nextHp = (nextHp + heal).clamp(0, nextMaxHp);
        _showToast('Chá de Cura: +$heal Vida');
      case ShopItemKind.ginsengTea:
        nextGinsengBonusHp += 25;
        nextMaxHp += 25;
        nextHp = (nextHp + 25).clamp(0, nextMaxHp);
        _showToast('Chá de Ginseng: +25 Vida Máx.');
      case ShopItemKind.scrollUpgrade:
        openScroll = true;
      case ShopItemKind.trigramBoon:
        openTrigram = current.trigram ?? Trigram.geon;
      case ShopItemKind.insignia:
        // Must match RoomDirector.generateShopStock description exactly.
        final insigniaGain = run.roomIndex >= 7 ? 40 : 25;
        _meta = _meta.copyWith(insignias: _meta.insignias + insigniaGain);
        _storage.saveMeta(_meta);
        _showToast('+$insigniaGain Insígnias permanentes!');
    }

    final updated = run.copyWith(
      won: nextWon,
      hp: nextHp,
      maxHp: nextMaxHp,
      ginsengBonusHp: nextGinsengBonusHp,
      shopItems: nextShop,
      pendingBoonTrigram: openTrigram,
      pendingScrollUpgrade: openScroll,
      furyGauge: _movement.furyGauge,
    );
    _activeRun = updated;
    _commitRoomBoundaryCheckpoint(updated);
    audio.playSfx(GameSfx.boonPick);
    audio.triggerHaptic(HapticKind.medium);

    if (openTrigram != null) {
      _openBoonPicker(openTrigram);
    } else if (openScroll) {
      _pendingScrollFromRoom = false;
      _clearPendingInputs();
      _isPaused = true;
      overlayNotifier.value = GameOverlayState.scrollUpgrade;
    }

    _emitHudSnapshot();
    return true;
  }

  /// Unlocks a single adjacent node inside the 1,000-node Constellation tree.
  bool unlockConstellationNode(int nodeId) {
    final prevBelt = _meta.beltRank;
    final next = _meta.unlockNode(nodeId);
    if (next.unlockedNodeIds.length == _meta.unlockedNodeIds.length) {
      return false;
    }
    _applyMetaAndPersist(next, prevBelt: prevBelt);
    return true;
  }

  /// Unlocks the shortest BFS path to [targetNodeId] in one atomic transaction.
  bool unlockConstellationPath(int targetNodeId) {
    final prevBelt = _meta.beltRank;
    final next = _meta.unlockPath(targetNodeId);
    if (next.unlockedNodeIds.length == _meta.unlockedNodeIds.length) {
      return false;
    }
    _applyMetaAndPersist(next, prevBelt: prevBelt);
    return true;
  }

  /// Refunds 100% of spent Insignias and resets the loadout to Aprendiz do Dojang.
  void respecConstellation() {
    final prevBelt = _meta.beltRank;
    final next = _meta.respecTree();
    _applyMetaAndPersist(next, prevBelt: prevBelt);
    _showToast('Constelação resetada! 100% reembolsado.');
  }

  /// Equips an unlocked martial class onto the hero's layered loadout.
  void equipHeroClass(HeroClassId classId) {
    final next = _meta.equipClass(classId);
    if (next.loadout.activeClassId == _meta.loadout.activeClassId) return;
    _applyMetaAndPersist(next);
  }

  /// Equips or unequips (`null`) an unlocked visual/equipment relic on [slot].
  void equipHeroRelic(GearSlot slot, String? relicId) {
    final next = _meta.equipRelic(slot, relicId);
    _applyMetaAndPersist(next);
  }

  void _applyMetaAndPersist(MetaProgress next, {BeltRank? prevBelt}) {
    _meta = next;
    _storage.saveMeta(_meta);
    final boons = _activeRun?.boons ?? const <EquippedBoon>[];
    _movement.applyLoadout(meta: _meta, boons: boons);
    _dojangHp = CombatEngine.computeMaxHp(meta: _meta, boons: const []);
    audio.playSfx(GameSfx.boonPick);
    audio.triggerHaptic(HapticKind.medium);
    if (prevBelt != null && _meta.beltRank != prevBelt) {
      _showToast('Promoção! ${_meta.beltRank.displayName}');
      _spawnExpandingRing(
        _movement.position,
        8.0,
        56.0,
        _meta.beltRank.beltColor,
      );
    }
    _emitHudSnapshot();
  }

  /// Legacy v1 Altar shim kept only during transition.
  bool buyAltarUpgrade(AltarUpgradeId id) {
    if (!_meta.canBuy(id)) return false;
    final prevBelt = _meta.beltRank;
    _applyMetaAndPersist(_meta.buyUpgrade(id), prevBelt: prevBelt);
    return true;
  }

  void openOverlay(GameOverlayState overlay) {
    _previousOverlayIndex = overlayNotifier.value.index;
    _clearPendingInputs();
    overlayNotifier.value = overlay;
    _isPaused = overlay != GameOverlayState.playing;
    _emitHudSnapshot();
  }

  void closeOverlay() {
    _clearPendingInputs();
    final current = overlayNotifier.value;
    var target = GameOverlayState.values[_previousOverlayIndex];
    if (target == current || target == GameOverlayState.pause) {
      target = GameOverlayState.playing;
    }
    overlayNotifier.value = target;
    _isPaused = target != GameOverlayState.playing;
    _emitHudSnapshot();
  }

  void togglePause() {
    if (overlayNotifier.value == GameOverlayState.pause) {
      resumeFromPause();
      return;
    }
    if (overlayNotifier.value == GameOverlayState.playing) {
      _previousOverlayIndex = GameOverlayState.playing.index;
      _clearPendingInputs();
      overlayNotifier.value = GameOverlayState.pause;
      _isPaused = true;
      audio.pauseBgm();
      _emitHudSnapshot();
    }
  }

  void resumeFromPause() {
    _clearPendingInputs();
    overlayNotifier.value =
        _previousOverlayIndex == GameOverlayState.pause.index
        ? GameOverlayState.playing
        : GameOverlayState.values[_previousOverlayIndex];
    _isPaused = overlayNotifier.value != GameOverlayState.playing;
    audio.resumeBgm();
    _emitHudSnapshot();
  }

  void returnToTitle() {
    _clearPendingInputs();
    _saveActiveRunCheckpoint();
    _isPaused = true;
    overlayNotifier.value = GameOverlayState.title;
    _emitHudSnapshot();
  }

  /// Updates persistent audio/haptic preferences and applies them live.
  void updateSettings({bool? sfx, bool? music, bool? haptics}) {
    _meta = _meta.copyWith(
      sfxEnabled: sfx ?? _meta.sfxEnabled,
      musicEnabled: music ?? _meta.musicEnabled,
      hapticsEnabled: haptics ?? _meta.hapticsEnabled,
    );
    _storage.saveMeta(_meta);
    audio.updateMeta(_meta);
    _emitHudSnapshot();
  }

  /// Flushes the room-boundary [RunState] checkpoint and pauses BGM whenever
  /// Android backgrounds or suspends the app.
  void onAppPaused() {
    _clearPendingInputs();
    _saveActiveRunCheckpoint();
    audio.pauseBgm();
    if (overlayNotifier.value == GameOverlayState.playing) {
      _isPaused = true;
      overlayNotifier.value = GameOverlayState.pause;
    }
    _emitHudSnapshot();
  }

  void onAppResumed() {
    if (!_isPaused) {
      audio.resumeBgm();
    }
  }

  // ---------------------------------------------------------------------------
  // Fixed-rate simulation & camera loop
  // ---------------------------------------------------------------------------

  @override
  void update(double dt) {
    final clampedDt = dt.isFinite ? dt.clamp(0.0, GameConstants.maxDt) : 0.0;
    super.update(clampedDt);

    if (!_loaded) return;
    _updateToastAndParticles(clampedDt);

    if (overlayNotifier.value != GameOverlayState.playing || _isPaused) {
      _updateCamera(clampedDt);
      return;
    }

    _simClock += clampedDt;
    if (_activeRun != null) {
      _activeRun = _activeRun!.copyWith(
        elapsedSeconds: _activeRun!.elapsedSeconds + clampedDt,
        furyGauge: _movement.furyGauge,
      );
    }

    // Read combined touch/keyboard movement input.
    final stick = _resolveCombinedStick();
    final kickHeld =
        _touchKickHeld ||
        _pressedKeys.contains(LogicalKeyboardKey.keyJ) ||
        _pressedKeys.contains(LogicalKeyboardKey.keyZ);
    final input = MovementInput(
      stick: stick,
      kickHeld: kickHeld,
      kickPressed: _consumeFlag(_queuedKick, () => _queuedKick = false),
      dashPressed: _consumeFlag(_queuedDash, () => _queuedDash = false),
      specialPressed: _consumeFlag(
        _queuedSpecial,
        () => _queuedSpecial = false,
      ),
      kiPressed: _consumeFlag(_queuedKi, () => _queuedKi = false),
      furyPressed: _consumeFlag(_queuedFury, () => _queuedFury = false),
    );

    final livingEnemyPositions = _enemies
        .where((e) => !e.isDead)
        .map((e) => e.position)
        .toList(growable: false);
    final step = _movement.update(
      clampedDt,
      input,
      _currentArena,
      nearbyEnemyPositions: livingEnemyPositions,
    );

    if (step.emittedTurnDust) {
      _spawnBurst(
        _movement.position,
        count: 4,
        color: const Color(0xFFD6CBB8),
        speed: 36.0,
        life: 0.25,
      );
    }

    final boons = _activeRun?.boons ?? const <EquippedBoon>[];
    if (step.startedDash) {
      _handleDashStart(boons);
    }
    if (step.triggeredFury) {
      audio.playSfx(GameSfx.bossPhase);
      audio.triggerHaptic(HapticKind.heavy);
      _triggerShake(5.5, 0.24, Vector2(0, 1));
      _spawnExpandingRing(
        _movement.position,
        12.0,
        88.0,
        GameConstants.imperialGold,
        strokeWidth: 3.5,
      );
      _spawnExpandingRing(
        _movement.position,
        6.0,
        64.0,
        GameConstants.taegeukCrimson,
        strokeWidth: 2.5,
      );
    }
    if (step.attackSwing != null) {
      _handleAttackSwing(step.attackSwing!, boons);
    }
    if (step.secondaryWindSwing != null) {
      _handleAttackSwing(step.secondaryWindSwing!, boons, isSecondaryWind: true);
    }
    if (step.kiCast != null) {
      _handleKiCast(step.kiCast!);
    }

    // Freeze simulation during hitstop while keeping VFX & shake readable.
    final simDt = _movement.hitstopTimer > 0.0
        ? 0.0
        : clampedDt * _movement.effectiveTimeScale;

    if (simDt > 0.0) {
      _updateHazardsAndStatuses(simDt, boons);
      _updateKiProjectiles(simDt, boons);
      _updateEnemies(simDt, boons);
      _updateEnemyProjectiles(simDt, boons);
      _updateFloorSpikes(simDt, boons);
      _checkRoomClear();
    }

    _updateDummyMeter(clampedDt);
    _updateNearbyPrompt();
    _updateCamera(clampedDt);

    // Clean up dead enemy components after death fade-out.
    _enemyComponents.removeWhere((id, comp) {
      if (comp.readyToRemove) {
        comp.removeFromParent();
        return true;
      }
      return false;
    });

    _hudSyncTimer += clampedDt;
    if (_hudSyncTimer >= _hudSyncInterval) {
      _hudSyncTimer = 0.0;
      _emitHudSnapshot();
    }
  }

  void _handleDashStart(List<EquippedBoon> boons) {
    audio.playSfx(GameSfx.dash);
    audio.triggerHaptic(HapticKind.light);

    final dashRes = _combat.onDashStart(
      origin: _movement.position,
      allTargets: List<CombatTarget>.from(_enemies),
      boons: boons,
      currentShield: _currentShield,
      meta: _meta,
    );
    _setCurrentShield(dashRes.newShield);
    _hazards.addAll(dashRes.spawnedHazards);

    if (dashRes.shieldGranted > 0) {
      _spawnFloatingText(
        '+${dashRes.shieldGranted} ESCUDO',
        _movement.position + Vector2(0, -24),
        GameConstants.dancheongJade,
        scale: 0.9,
      );
    }

    for (final hit in dashRes.lightningHits) {
      final target = _findEnemyById(hit.targetId);
      if (target == null) continue;
      _bolts.add(
        LightningBoltVfx(
          from: _movement.position,
          to: target.position + Vector2(0, -10),
        ),
      );
      _spawnFloatingText(
        '${hit.damage}',
        target.position + Vector2(0, -20),
        GameConstants.imperialGold,
      );
      if (hit.killed) {
        _handleEnemyKilled(target);
      }
    }

    if (dashRes.triggeredEffects.contains('passoDoTrovao')) {
      _spawnExpandingRing(
        _movement.position,
        8.0,
        CombatEngine.passoDoTrovaoRadius,
        GameConstants.imperialGold,
      );
    }
  }

  void _handleAttackSwing(
    AttackSwingEvent swing,
    List<EquippedBoon> boons, {
    bool isSecondaryWind = false,
  }) {
    final isSpecial = swing.action == FighterAction.special;
    final isHeavy =
        !isSecondaryWind &&
        (swing.action == FighterAction.kick3 ||
            swing.action == FighterAction.dashKick ||
            isSpecial ||
            swing.action == FighterAction.fury);

    if (!isSecondaryWind) {
      if (isSpecial) {
        audio.playSfx(GameSfx.specialTornado);
      } else if (swing.action != FighterAction.fury) {
        audio.playSfx(isHeavy ? GameSfx.kickHeavy : GameSfx.kickLight);
      }
    }

    final weaponStyle = HeroVisualComposer.slashStyleFor(_meta.loadout);
    final hasElementalKick =
        boons.any((b) => b.id == BoonId.chamaDoDragao) ||
        boons.any((b) => b.id == BoonId.mareGelida) ||
        boons.any((b) => b.id == BoonId.chuteRelampago);
    final slashColor = isSecondaryWind
        ? const Color(0xFFFFD8A8)
        : switch (swing.action) {
            FighterAction.special =>
              boons.any((b) => b.id == BoonId.tornadoSolar)
                  ? const Color(0xFFFF6B1A)
                  : weaponStyle.primaryColor,
            FighterAction.fury =>
              (CombatEngine.dominantTrigram(boons)?.color ??
                  GameConstants.imperialGold),
            _ =>
              hasElementalKick
                  ? (boons.any((b) => b.id == BoonId.chamaDoDragao)
                        ? const Color(0xFFFF6B1A)
                        : boons.any((b) => b.id == BoonId.mareGelida)
                        ? const Color(0xFF6CD4FF)
                        : GameConstants.imperialGold)
                  : weaponStyle.primaryColor,
          };

    final effectiveRange = CombatEngine.effectiveSwingRange(
      swing: swing,
      boons: boons,
    );
    _slashes.add(
      SlashArcVfx(
        origin: swing.origin,
        angle: atan2(swing.direction.y, swing.direction.x),
        arcRadians: swing.arcRadians,
        radius: effectiveRange * (isSecondaryWind ? 0.96 : 0.88),
        color: slashColor,
        secondaryColor: isSecondaryWind
            ? GameConstants.dobokWhite
            : weaponStyle.secondaryColor,
        strokeWidth: isSecondaryWind ? 2.0 : weaponStyle.strokeWidth,
        isCrescent: isSecondaryWind || weaponStyle.isCrescent,
        maxLife: isSpecial ? 0.24 : (isSecondaryWind ? 0.19 : 0.15),
      ),
    );
    if (swing.action == FighterAction.fury) {
      _spawnExpandingRing(
        swing.origin,
        10.0,
        effectiveRange,
        CombatEngine.dominantTrigram(boons)?.color ??
            GameConstants.imperialGold,
        strokeWidth: 3.0,
      );
    }
    if (isSpecial && boons.any((b) => b.id == BoonId.terremotoNaeryo)) {
      _spawnExpandingRing(
        swing.origin,
        10.0,
        effectiveRange,
        GameConstants.dancheongJade,
      );
    }
    if (isSpecial && boons.any((b) => b.id == BoonId.tornadoSolar)) {
      _spawnExpandingRing(
        swing.origin,
        10.0,
        max(effectiveRange, CombatEngine.tornadoSolarMinRadius),
        const Color(0xFFFF6B1A),
      );
    }

    // When resolving a multi-target Special swing, pass `triggerSpecialAoE: isFirstHit`
    // while keeping full `allTargets` so `tornadoSolar` fires once and `espiritoArdente`
    // still triggers on kills 2..N.
    final allTargets = List<CombatTarget>.from(_enemies);
    var isFirstSpecialHit = true;
    var connectedAny = false;
    var killedAny = false;
    var wallSlammedAny = false;

    for (final enemy in List<EnemyInstance>.from(_enemies)) {
      if (enemy.isDead) continue;
      if (!CombatEngine.isTargetInSwingArc(
        swing: swing,
        target: enemy,
        boons: boons,
      )) {
        continue;
      }

      connectedAny = true;
      final triggerSpecialAoE = isSpecial && isFirstSpecialHit;
      if (isSpecial) {
        isFirstSpecialHit = false;
      }

      final result = _combat.resolveMeleeHit(
        swing: swing,
        target: enemy,
        allTargets: allTargets,
        meta: _meta,
        boons: boons,
        rng: _rng,
        triggerSpecialAoE: triggerSpecialAoE,
      );
      enemy.hitFlashTimer = 0.12;
      if (enemy.isDummy) {
        _recordDummyHit(result.damage);
        _enemyComponents[enemy.id]?.notifyDummyHit(
          fromRight: swing.origin.x > enemy.position.x,
        );
      }

      final pushDir = (enemy.position - swing.origin).length2 > 1e-4
          ? (enemy.position - swing.origin).normalized()
          : swing.direction.normalized();
      final pushMag = swing.knockback * (enemy.isBoss ? 0.04 : 0.10);
      final slam = _combat.applyKnockbackAndWallSlam(
        target: enemy,
        pushDelta: enemy.isDummy ? Vector2.zero() : pushDir * pushMag,
        arena: _currentArena,
        boons: boons,
      );

      final textColor = result.isCrit
          ? GameConstants.imperialGold
          : (result.guardBlocked
                ? const Color(0xFFAAB4C8)
                : GameConstants.dobokWhite);
      _spawnFloatingText(
        result.isCrit ? '${result.damage}!' : '${result.damage}',
        enemy.position + Vector2((_rng.nextDouble() - 0.5) * 10, -24),
        textColor,
        scale: result.isCrit ? 1.25 : 1.0,
      );

      if (result.guardBroken) {
        _spawnFloatingText(
          'GUARDA QUEBRADA!',
          enemy.position + Vector2(0, -34),
          GameConstants.imperialGold,
          scale: 0.9,
        );
      }
      if (slam.wallSlammed) {
        wallSlammedAny = true;
        _spawnFloatingText(
          'PAREDE +${slam.wallSlamDamage}!',
          enemy.position + Vector2(0, -36),
          GameConstants.taegeukCrimson,
          scale: 1.05,
        );
        _spawnBurst(
          enemy.position,
          count: 8,
          color: GameConstants.imperialGold,
          speed: 95.0,
          life: 0.30,
        );
      }

      _spawnBurst(
        enemy.position + Vector2(0, -10),
        count: result.isCrit ? 10 : 6,
        color: result.isCrit ? GameConstants.imperialGold : slashColor,
        speed: result.isCrit ? 105.0 : 75.0,
        life: 0.25,
      );

      if (!isSecondaryWind && swing.action != FighterAction.fury) {
        _movement.addFury(isHeavy ? 8.0 : 4.5);
      }

      for (final chain in result.chainHits) {
        final other = _findEnemyById(chain.targetId);
        if (other == null) continue;
        if (result.triggeredEffects.contains('chuteRelampago') ||
            result.triggeredEffects.contains('lutadorTrovaoArc') ||
            result.triggeredEffects.contains('fury_geon')) {
          _bolts.add(
            LightningBoltVfx(
              from: enemy.position + Vector2(0, -10),
              to: other.position + Vector2(0, -10),
            ),
          );
        }
        _spawnFloatingText(
          '${chain.damage}',
          other.position + Vector2(0, -22),
          GameConstants.imperialGold,
          scale: 0.9,
        );
        if (other.isDead) {
          killedAny = true;
          _handleEnemyKilled(other);
        }
      }

      if (enemy.isDead) {
        killedAny = true;
        _handleEnemyKilled(enemy);
      }
    }

    if (connectedAny && !isSecondaryWind) {
      if (wallSlammedAny) {
        audio.playSfx(GameSfx.wallSlam);
      }
      if (killedAny || swing.action == FighterAction.fury) {
        _movement.triggerHitstop(GameConstants.hitstopKillOrBoss);
        _triggerShake(4.2, 0.16, swing.direction);
        audio.triggerHaptic(HapticKind.heavy);
      } else if (isHeavy || wallSlammedAny) {
        _movement.triggerHitstop(GameConstants.hitstopHeavy);
        _triggerShake(2.8, 0.12, swing.direction);
        audio.triggerHaptic(HapticKind.medium);
      } else {
        _movement.triggerHitstop(GameConstants.hitstopLight);
        _triggerShake(1.4, 0.08, swing.direction);
        audio.triggerHaptic(HapticKind.light);
      }
    }
  }

  void _handleKiCast(KiCastEvent cast) {
    audio.playSfx(GameSfx.kiCast);
    audio.triggerHaptic(HapticKind.light);
    final stats = ConstellationStatsResolver.resolve(_meta);
    _kiProjectiles.add(
      KiProjectile(
        position: cast.origin,
        velocity: cast.direction * _kiProjectileSpeed,
        remainingPierces: stats.hasKiPierce ? 1 : 0,
      ),
    );
  }

  void _updateHazardsAndStatuses(double simDt, List<EquippedBoon> boons) {
    final targets = List<CombatTarget>.from(_enemies);
    _combat.tickHazardZones(simDt, _hazards, targets);
    final ticks = _combat.tickStatusEffects(simDt, targets, boons);
    for (final tick in ticks) {
      final enemy = _findEnemyById(tick.targetId);
      if (enemy == null) continue;
      _spawnFloatingText(
        '${tick.damage}',
        enemy.position + Vector2(0, -18),
        tick.burnExplosion
            ? GameConstants.taegeukCrimson
            : const Color(0xFFFF8C3A),
        scale: 0.85,
      );
      if (tick.burnExplosion) {
        _spawnExpandingRing(
          enemy.position,
          8.0,
          CombatEngine.burnExplosionRadius,
          const Color(0xFFFF5A1F),
        );
      }
      if (tick.killed) {
        _handleEnemyKilled(enemy);
      }
    }
  }

  void _updateKiProjectiles(double simDt, List<EquippedBoon> boons) {
    final targets = List<CombatTarget>.from(_enemies);
    for (var i = _kiProjectiles.length - 1; i >= 0; i--) {
      final proj = _kiProjectiles[i];
      proj.life -= simDt;
      proj.position += proj.velocity * simDt;

      final outOfBounds =
          !_currentArena.playableRect.contains(
            Offset(proj.position.x, proj.position.y),
          ) ||
          _currentArena.obstacles.any(
            (obs) => obs.contains(Offset(proj.position.x, proj.position.y)),
          );
      if (proj.life <= 0.0 || outOfBounds) {
        _kiProjectiles.removeAt(i);
        continue;
      }

      var consumed = false;
      for (final enemy in List<EnemyInstance>.from(_enemies)) {
        if (enemy.isDead || proj.hitIds.contains(enemy.id)) continue;
        final combined = proj.radius + enemy.radius;
        if (proj.position.distanceToSquared(enemy.position) >
            combined * combined) {
          continue;
        }
        proj.hitIds.add(enemy.id);
        final isFirstHit = proj.hitIds.length == 1;
        final hit = _combat.resolveKiHit(
          target: enemy,
          allTargets: targets,
          meta: _meta,
          boons: boons,
          rng: _rng,
          triggerBoonAoE: isFirstHit,
        );
        enemy.hitFlashTimer = 0.12;
        if (enemy.isDummy) {
          _recordDummyHit(hit.damage);
          _enemyComponents[enemy.id]?.notifyDummyHit(
            fromRight: proj.position.x > enemy.position.x,
          );
        }
        _spawnFloatingText(
          '${hit.damage}',
          enemy.position + Vector2(0, -24),
          const Color(0xFF6CD4FF),
        );
        if (hit.triggeredEffects.contains('ondaDeLotus')) {
          _spawnExpandingRing(
            enemy.position,
            8.0,
            CombatEngine.ondaDeLotusRadius,
            const Color(0xFF6CD4FF),
          );
        }
        for (final chain in hit.chainHits) {
          final chained = _findEnemyById(chain.targetId);
          if (chained == null) continue;
          _bolts.add(
            LightningBoltVfx(
              from: enemy.position + Vector2(0, -8),
              to: chained.position + Vector2(0, -8),
              color: const Color(0xFF6CD4FF),
            ),
          );
          if (chained.isDead) {
            _handleEnemyKilled(chained);
          }
        }
        if (enemy.isDead) {
          _handleEnemyKilled(enemy);
        }
        if (proj.remainingPierces > 0) {
          proj.remainingPierces--;
        } else {
          consumed = true;
          break;
        }
      }
      if (consumed) {
        _kiProjectiles.removeAt(i);
      }
    }
  }

  void _updateEnemies(double simDt, List<EquippedBoon> boons) {
    final newlySummoned = <EnemyInstance>[];

    for (final enemy in List<EnemyInstance>.from(_enemies)) {
      if (_isPaused || (!_inDojang && _activeRun == null)) break;
      if (enemy.isDead) continue;
      final out = _enemyAi.updateEnemy(
        enemy,
        simDt,
        _movement.position,
        _currentArena,
      );

      if (out.triggeredPhase2) {
        audio.playSfx(GameSfx.bossPhase);
        audio.triggerHaptic(HapticKind.heavy);
        _triggerShake(5.0, 0.25, Vector2(0, 1));
        _spawnExpandingRing(
          enemy.position,
          14.0,
          120.0,
          GameConstants.taegeukCrimson,
          strokeWidth: 3.0,
        );
        _showToast('FASE II · FÚRIA DE BAEKHO!');
      }

      if (out.summonedEnemies.isNotEmpty) {
        newlySummoned.addAll(out.summonedEnemies);
      }

      for (final spec in out.projectiles) {
        _enemyProjectiles.add(
          EnemyProjectile(
            position: spec.origin,
            velocity: spec.velocity,
            radius: spec.radius,
            damage: spec.damage,
            color: spec.color,
          ),
        );
      }

      final hitbox = out.meleeHitbox;
      if (hitbox != null &&
          hitbox.containsCircle(_movement.position, _movement.radius)) {
        if (_movement.checkPerfectDodge(hitbox.origin, hitbox.range)) {
          _handlePerfectDodge(enemy, boons);
        } else if (!_movement.isInvulnerable) {
          _damagePlayer(hitbox.damage, sourcePos: hitbox.origin, boons: boons);
          if (_isPaused || (!_inDojang && _activeRun == null)) break;
        }
      }
    }

    if (_isPaused || (!_inDojang && _activeRun == null)) return;

    if (newlySummoned.isNotEmpty) {
      for (final spawned in newlySummoned) {
        _enemies.add(spawned);
        _attachEnemyComponent(spawned);
      }
    }

    EnemyAIController.applySeparation(_enemies, _currentArena, simDt);
  }

  void _updateEnemyProjectiles(double simDt, List<EquippedBoon> boons) {
    for (var i = _enemyProjectiles.length - 1; i >= 0; i--) {
      final proj = _enemyProjectiles[i];
      proj.life -= simDt;
      proj.position += proj.velocity * simDt;

      final outOfBounds =
          !_currentArena.playableRect.contains(
            Offset(proj.position.x, proj.position.y),
          ) ||
          _currentArena.obstacles.any(
            (obs) => obs.contains(Offset(proj.position.x, proj.position.y)),
          );
      if (proj.life <= 0.0 || outOfBounds) {
        _enemyProjectiles.removeAt(i);
        continue;
      }

      if (_movement.checkPerfectDodge(proj.position, proj.radius + 10.0)) {
        _handlePerfectDodge(null, boons);
        continue;
      }

      final combined = proj.radius + _movement.radius;
      if (!_movement.isInvulnerable &&
          proj.position.distanceToSquared(_movement.position) <=
              combined * combined) {
        _damagePlayer(proj.damage, sourcePos: proj.position, boons: boons);
        _enemyProjectiles.removeAt(i);
      }
    }
  }

  void _updateFloorSpikes(double simDt, List<EquippedBoon> boons) {
    final prevCycle = (_spikeClock / _floorSpikeCycle).floor();
    _spikeClock += simDt;
    final nextCycle = (_spikeClock / _floorSpikeCycle).floor();
    if (nextCycle != prevCycle) {
      _hitFloorSpikeThisCycle = false;
    }

    if (!_isFloorSpikeActive() || _hitFloorSpikeThisCycle) return;
    if (_movement.isInvulnerable) return;

    final p = _movement.position;
    for (final rect in _currentArena.floorHazards) {
      if (rect.contains(Offset(p.x, p.y))) {
        _hitFloorSpikeThisCycle = true;
        _damagePlayer(
          10,
          sourcePos: Vector2(rect.center.dx, rect.center.dy),
          boons: boons,
        );
        break;
      }
    }
  }

  void _handlePerfectDodge(EnemyInstance? attacker, List<EquippedBoon> boons) {
    audio.playSfx(GameSfx.perfectDodge);
    audio.triggerHaptic(HapticKind.medium);
    _spawnExpandingRing(
      _movement.position,
      8.0,
      44.0,
      GameConstants.imperialGold,
    );
    _spawnFloatingText(
      'ESQUIVA PERFEITA!',
      _movement.position + Vector2(0, -28),
      GameConstants.imperialGold,
      scale: 0.95,
    );
    final res = _combat.onPerfectDodge(attacker: attacker, boons: boons);
    if (res.healedHp > 0) {
      _healPlayer(res.healedHp);
    }
  }

  void _damagePlayer(
    int rawDamage, {
    required Vector2 sourcePos,
    required List<EquippedBoon> boons,
  }) {
    if (_inDojang) {
      // Dojang dummy teaches dodging with light knockback & flash, never kills!
      _fighterComponent?.triggerHitFlash();
      final away = (_movement.position - sourcePos).length2 > 1e-4
          ? (_movement.position - sourcePos).normalized()
          : Vector2(-1, 0);
      _movement.triggerHurt(knockbackVelocity: away * 90.0);
      audio.playSfx(GameSfx.hitPlayer);
      audio.triggerHaptic(HapticKind.light);
      return;
    }

    final run = _activeRun;
    if (run == null) return;

    final taken = _combat.computePlayerDamageTaken(
      rawDamage: rawDamage,
      currentShield: run.shield,
      boons: boons,
      meta: _meta,
    );
    final nextShield = max(0, run.shield - taken.shieldAbsorbed);
    final nextHp = max(0, run.hp - taken.hpDamage);

    _activeRun = run.copyWith(hp: nextHp, shield: nextShield);
    _fighterComponent?.triggerHitFlash();
    final away = (_movement.position - sourcePos).length2 > 1e-4
        ? (_movement.position - sourcePos).normalized()
        : Vector2(-1, 0);
    _movement.triggerHurt(knockbackVelocity: away * 120.0);
    audio.playSfx(GameSfx.hitPlayer);
    audio.triggerHaptic(HapticKind.heavy);
    _triggerShake(4.0, 0.16, away);

    _spawnFloatingText(
      taken.hpDamage > 0 ? '-${taken.hpDamage}' : 'BLOQUEADO',
      _movement.position + Vector2(0, -24),
      taken.hpDamage > 0
          ? GameConstants.taegeukCrimson
          : GameConstants.dancheongJade,
    );

    if (nextHp <= 0) {
      if (_activeRun!.revivesLeft > 0) {
        final revivedHp = max(
          1,
          (_activeRun!.maxHp * GameConstants.reviveHpFraction).round(),
        );
        _activeRun = _activeRun!.copyWith(
          hp: revivedHp,
          revivesLeft: _activeRun!.revivesLeft - 1,
        );
        _movement.triggerHurt(duration: 0.25, iFrameDuration: 1.4);
        audio.playSfx(GameSfx.bossPhase);
        _spawnExpandingRing(
          _movement.position,
          8.0,
          72.0,
          GameConstants.imperialGold,
          strokeWidth: 3.0,
        );
        _showToast('Espírito Indomável! +40% Vida');
        _saveActiveRunCheckpoint();
      } else {
        _finishRun(victory: false);
      }
    }

    _emitHudSnapshot();
  }

  void _handleEnemyKilled(EnemyInstance enemy) {
    if (enemy.isDummy || !_knownDeadIds.add(enemy.id)) return;
    audio.playSfx(GameSfx.enemyDie);
    _spawnBurst(
      enemy.position + Vector2(0, -10),
      count: enemy.isBoss ? 24 : 12,
      color: enemy.isBoss
          ? GameConstants.imperialGold
          : GameConstants.taegeukCrimson,
      speed: enemy.isBoss ? 140.0 : 95.0,
      life: 0.45,
    );
    _movement.addFury(enemy.isBoss ? 35.0 : 12.0);

    final run = _activeRun;
    if (run != null) {
      final wonDrop = enemy.isBoss ? 45 : (enemy.isSummon ? 4 : 10);
      final insigniaDrop = enemy.isBoss
          ? (run.roomType == RoomType.finalBoss ? 45 : 20)
          : (enemy.isElite ? 5 : (enemy.isSummon ? 0 : 2));
      _activeRun = run.copyWith(
        won: run.won + wonDrop,
        pendingInsignias: run.pendingInsignias + insigniaDrop,
        enemiesDefeated: run.enemiesDefeated + 1,
      );
    }
  }

  void _checkRoomClear() {
    final run = _activeRun;
    if (_inDojang || run == null || run.roomCleared) return;

    // Pending reinforcements remain true only while a boss above 50% HP is
    // still alive and has not yet triggered its reinforcement threshold.
    final pendingReinforcements = _enemies.any(
      (e) =>
          !e.isDead &&
          ((e.type == EnemyType.guardaRealLanca && !e.summonedReinforcements) ||
              (e.type == EnemyType.graoMestreBaekho && e.bossPhase == 1)),
    );
    if (!RoomDirector.isRoomCleared(_enemies, pendingReinforcements)) return;

    // Also resolve any enemies killed indirectly before completing the room.
    final clearRes = _combat.onRoomClear(boons: run.boons);
    final healedHp = (run.hp + clearRes.healedHp).clamp(0, run.maxHp);
    if (run.roomType == RoomType.finalBoss) {
      _activeRun = run.copyWith(hp: healedHp, roomCleared: true);
      _finishRun(victory: true);
      return;
    }

    final doors = RoomDirector.generateNextDoors(run.roomIndex, run, _rng);
    final cleared = run.copyWith(
      hp: healedHp,
      roomCleared: true,
      nextDoors: doors,
      won: run.won + 18,
      furyGauge: _movement.furyGauge,
    );
    _activeRun = cleared;
    audio.playSfx(GameSfx.roomClear);
    audio.triggerHaptic(HapticKind.medium);
    _spawnExpandingRing(
      _movement.position,
      10.0,
      96.0,
      GameConstants.imperialGold,
    );
    if (clearRes.healedHp > 0) {
      _showToast('Fonte da Montanha: +${clearRes.healedHp} Vida');
    } else {
      _showToast('Sala limpa! Escolha o próximo portão.');
    }

    _spawnGatesForDoors(doors, isOpen: true);
    _commitRoomBoundaryCheckpoint(cleared);
    _emitHudSnapshot();
  }

  void _enterGate(int doorId) {
    final run = _activeRun;
    if (run == null || !run.roomCleared) return;
    final door = run.nextDoors.where((d) => d.id == doorId).firstOrNull;
    if (door == null) return;

    final nextRoomIndex = (run.roomIndex + 1).clamp(
      1,
      GameConstants.totalRooms,
    );
    final nextBiome = RoomDirector.biomeForRoom(nextRoomIndex);
    final nextType = door.nextRoomType;
    final nextShop =
        (nextType == RoomType.merchant || nextType == RoomType.sanctuary)
        ? RoomDirector.generateShopStock(nextRoomIndex, _rng)
        : const <ShopItem>[];

    var nextHp = run.hp;
    var nextMaxHp = run.maxHp;
    var nextGinsengBonusHp = run.ginsengBonusHp;
    var nextWon = run.won;
    var nextInsignias = run.pendingInsignias;
    Trigram? pendingTrigram;
    var openScroll = false;

    switch (door.rewardType) {
      case DoorRewardType.trigramBoon:
        pendingTrigram = door.trigram ?? Trigram.geon;
      case DoorRewardType.ginsengTea:
        final ginsengGain = door.bonusAmount > 0 ? door.bonusAmount : 25;
        nextGinsengBonusHp += ginsengGain;
        nextMaxHp += ginsengGain;
        nextHp = (nextHp + ginsengGain).clamp(0, nextMaxHp);
        _showToast('Chá de Ginseng: +$ginsengGain Vida Máx.');
      case DoorRewardType.won:
        final wonGain = door.bonusAmount > 0 ? door.bonusAmount : 60;
        nextWon += wonGain;
        _showToast('+$wonGain Won!');
      case DoorRewardType.insignias:
        final insGain = door.bonusAmount > 0 ? door.bonusAmount : 12;
        nextInsignias += insGain;
        _showToast('+$insGain Insígnias!');
      case DoorRewardType.scrollUpgrade:
        openScroll = run.boons.any((b) => b.level < GameConstants.maxBoonLevel);
        if (!openScroll) {
          nextWon += GameConstants.goldFallbackWon;
          _showToast('+${GameConstants.goldFallbackWon} Won!');
        }
      case DoorRewardType.merchant:
        _showToast('Botequim de Chá');
      case DoorRewardType.finalBoss:
        _showToast('Grão-Mestre Baekho!');
    }

    final isPeaceful =
        nextType == RoomType.merchant || nextType == RoomType.sanctuary;
    final nextDoors = isPeaceful
        ? RoomDirector.generateNextDoors(nextRoomIndex, run, _rng)
        : const <DoorOption>[];

    final nextRun = run.copyWith(
      roomIndex: nextRoomIndex,
      biome: nextBiome,
      roomType: nextType,
      hp: nextHp,
      maxHp: nextMaxHp,
      ginsengBonusHp: nextGinsengBonusHp,
      shield: isPeaceful
          ? 0
          : ConstellationStatsResolver.resolve(_meta).startingShield,
      won: nextWon,
      pendingInsignias: nextInsignias,
      nextDoors: nextDoors,
      shopItems: nextShop,
      roomCleared: isPeaceful,
      rewardClaimed: false,
      pendingBoonTrigram: pendingTrigram,
      clearPendingBoonTrigram: pendingTrigram == null,
      sanctuaryHealed: false,
      pendingScrollUpgrade: openScroll,
      furyGauge: _movement.furyGauge,
    );

    _activeRun = nextRun;
    _enterRoom(nextRun, spawnEnemies: !isPeaceful);
    _commitRoomBoundaryCheckpoint(nextRun);

    if (pendingTrigram != null) {
      _openBoonPicker(pendingTrigram);
    } else if (openScroll) {
      _pendingScrollFromRoom = true;
      _clearPendingInputs();
      _isPaused = true;
      overlayNotifier.value = GameOverlayState.scrollUpgrade;
    } else {
      overlayNotifier.value = GameOverlayState.playing;
    }
    _emitHudSnapshot();
  }

  void _openBoonPicker(Trigram trigram) {
    final run = _activeRun;
    if (run == null) return;
    _clearPendingInputs();
    _pendingBoonOffers = BoonPoolService.rollOffers(
      trigram: trigram,
      owned: run.boons,
      rng: _rng,
    );
    _isPaused = true;
    overlayNotifier.value = GameOverlayState.boonPicker;
  }

  void _claimSanctuaryHeal() {
    final run = _activeRun;
    if (run == null || _sanctuaryHealed) return;
    _sanctuaryHealed = true;
    final heal = max(1, (run.maxHp * 0.30).round());
    final updated = run.copyWith(
      hp: (run.hp + heal).clamp(0, run.maxHp),
      sanctuaryHealed: true,
      furyGauge: _movement.furyGauge,
    );
    _activeRun = updated;
    _spawnFloatingText(
      '+$heal HP',
      _movement.position + Vector2(0, -24),
      GameConstants.dancheongJade,
    );
    audio.playSfx(GameSfx.boonPick);
    audio.triggerHaptic(HapticKind.medium);
    _spawnExpandingRing(
      _movement.position,
      8.0,
      54.0,
      GameConstants.dancheongJade,
    );
    _showToast('Santuário: +$heal Vida');
    _commitRoomBoundaryCheckpoint(updated);
    _emitHudSnapshot();
  }

  void _finishRun({required bool victory}) {
    final run = _activeRun;
    if (run == null) return;

    final roomsCleared = victory
        ? GameConstants.totalRooms
        : max(0, run.roomIndex - 1);
    final rawInsignias =
        run.pendingInsignias + (victory ? 100 : 0) + roomsCleared * 6;
    final earned =
        (rawInsignias * (1.0 + ConstellationStatsResolver.resolve(_meta).insigniaBonus))
            .round();

    final newBestRoom = run.roomIndex > _meta.bestRoom;
    final newBestTime =
        victory &&
        (_meta.bestClearSeconds == null ||
            run.elapsedSeconds < _meta.bestClearSeconds!);

    _meta = _meta.copyWith(
      insignias: _meta.insignias + earned,
      totalRuns: _meta.totalRuns + 1,
      totalWins: _meta.totalWins + (victory ? 1 : 0),
      bestRoom: max(_meta.bestRoom, run.roomIndex),
      bestClearSeconds: newBestTime
          ? run.elapsedSeconds
          : _meta.bestClearSeconds,
    );
    _storage.saveMeta(_meta);
    _storage.clearActiveRun();
    _roomEntryRunSnapshot = null;
    _hasSavedRunCache = false;
    _savedRunRoomCache = null;

    _lastRunSummary = RunSummaryData(
      victory: victory,
      roomsCleared: roomsCleared,
      totalRooms: GameConstants.totalRooms,
      enemiesDefeated: run.enemiesDefeated,
      elapsedSeconds: run.elapsedSeconds,
      insigniasEarned: earned,
      wonCollected: run.won,
      newBestRoom: newBestRoom,
      newBestTime: newBestTime,
      beltRank: _meta.beltRank,
      boons: run.boons,
    );

    _activeRun = null;
    _clearPendingInputs();
    _isPaused = true;
    audio.playSfx(victory ? GameSfx.roomClear : GameSfx.hitPlayer);
    overlayNotifier.value = GameOverlayState.runSummary;
    _emitHudSnapshot();
  }

  // ---------------------------------------------------------------------------
  // World building & entity lifecycle
  // ---------------------------------------------------------------------------

  void _clearWorld() {
    _clearPendingInputs();
    for (final comp in _roomComponents) {
      comp.removeFromParent();
    }
    _roomComponents.clear();
    _enemyComponents.clear();
    _enemies.clear();
    _knownDeadIds.clear();
    _gateProps.clear();
    _stationProps.clear();
    _kiProjectiles.clear();
    _enemyProjectiles.clear();
    _hazards.clear();
    _floatingTexts.clear();
    _particles.clear();
    _slashes.clear();
    _rings.clear();
    _bolts.clear();
    _currentPrompt = null;
    _fighterComponent = null;
  }

  void _loadDojangWorld() {
    _clearWorld();
    _inDojang = true;
    _dummyCombo = 0;
    _dummyResetTimer = 0.0;
    _dummyHits.clear();
    _combat.resetRoomState();
    _currentArena = ArenaLayouts.forBiome(Biome.dojang);
    _dojangHp = CombatEngine.computeMaxHp(meta: _meta, boons: const []);
    _dojangShield = 0;

    final spawn = _currentArena.center;
    _movement.applyLoadout(meta: _meta, boons: const []);
    _movement.resetForRoom(spawn, furyGauge: 0.0);
    _cameraFocus = spawn.clone();
    _attachBaseWorldComponents(Biome.dojang);

    // Dojang interactive stations flanking the central Taegeuk mat.
    final center = _currentArena.center;
    _attachStation(
      zone: DojangZone.altar,
      label: 'Abrir Árvore',
      prop: YSorterPropComponent(
        kind: ArenaPropKind.altarBelts,
        position: center + Vector2(-128, -28),
        atlas: _atlas,
        microLabel: 'Árvore',
      ),
    );
    _attachProp(
      YSorterPropComponent(
        kind: ArenaPropKind.beltRack,
        position: center + Vector2(-164, -36),
        atlas: _atlas,
      ),
    );
    _attachStation(
      zone: DojangZone.records,
      label: 'Quadro de Recordes',
      prop: YSorterPropComponent(
        kind: ArenaPropKind.recordsBoard,
        position: center + Vector2(-118, 66),
        atlas: _atlas,
        microLabel: 'Recordes',
      ),
    );
    _attachStation(
      zone: DojangZone.portal,
      label: 'Portal Taegeuk',
      prop: YSorterPropComponent(
        kind: ArenaPropKind.portalTaegeuk,
        position: Vector2(center.x, _currentArena.playableRect.top + 32),
        atlas: _atlas,
        microLabel: 'Portal',
      ),
    );

    // Decorative lanterns flanking the Dojang portal.
    _attachProp(
      YSorterPropComponent(
        kind: ArenaPropKind.lanternRed,
        position: Vector2(center.x - 52, _currentArena.playableRect.top + 28),
        atlas: _atlas,
        variant: 0,
      ),
    );
    _attachProp(
      YSorterPropComponent(
        kind: ArenaPropKind.lanternBlue,
        position: Vector2(center.x + 52, _currentArena.playableRect.top + 28),
        atlas: _atlas,
        variant: 1,
      ),
    );

    // Interactive Boneco de Treino (training dummy).
    final dummies = RoomDirector.spawnEnemiesForRoom(
      0,
      RoomType.dojang,
      _currentArena,
      _rng,
    );
    for (final dummy in dummies) {
      _enemies.add(dummy);
      _attachEnemyComponent(dummy);
    }

    _snapCameraToFocus();
  }

  void _enterRoom(RunState run, {required bool spawnEnemies}) {
    _clearWorld();
    _combat.resetRoomState();
    _sanctuaryHealed = run.sanctuaryHealed;
    _spikeClock = 0.0;
    _hitFloorSpikeThisCycle = false;

    final isBossRoom =
        run.roomType == RoomType.miniBoss || run.roomType == RoomType.finalBoss;
    _currentArena = ArenaLayouts.forBiome(run.biome, isBossRoom: isBossRoom);

    final spawn = Vector2(
      _currentArena.center.x,
      _currentArena.playableRect.bottom - 38.0,
    );
    _movement.applyLoadout(meta: _meta, boons: run.boons);
    _movement.resetForRoom(spawn, furyGauge: run.furyGauge);
    _cameraFocus = _currentArena.center.clone();
    _attachBaseWorldComponents(run.biome);

    // Place Y-sorted architectural props aligned directly to obstacle rects.
    for (var i = 0; i < _currentArena.obstacles.length; i++) {
      final obs = _currentArena.obstacles[i];
      final kind = switch (run.biome) {
        Biome.hanokCourtyard => ArenaPropKind.pillar,
        Biome.bambooForest =>
          i.isEven ? ArenaPropKind.bambooCluster : ArenaPropKind.jangseung,
        Biome.mountainTemple => ArenaPropKind.brazier,
        Biome.dojang => ArenaPropKind.pillar,
      };
      _attachProp(
        YSorterPropComponent(
          kind: kind,
          position: Vector2(obs.center.dx, obs.bottom),
          atlas: _atlas,
          variant: i,
          showSolidShadow: true,
        ),
      );
    }

    // Flank north doorway area with biome lanterns or braziers.
    final play = _currentArena.playableRect;
    _attachProp(
      YSorterPropComponent(
        kind: run.biome == Biome.mountainTemple
            ? ArenaPropKind.brazier
            : ArenaPropKind.lanternRed,
        position: Vector2(play.left + 32, play.top + 16),
        atlas: _atlas,
        variant: 0,
      ),
    );
    _attachProp(
      YSorterPropComponent(
        kind: run.biome == Biome.mountainTemple
            ? ArenaPropKind.brazier
            : ArenaPropKind.lanternBlue,
        position: Vector2(play.right - 32, play.top + 16),
        atlas: _atlas,
        variant: 1,
      ),
    );

    // Peaceful Tea House / Sanctuary interactables.
    if (run.roomType == RoomType.merchant ||
        run.roomType == RoomType.sanctuary) {
      _attachStation(
        zone: DojangZone.merchant,
        label: 'Botequim de Chá',
        prop: YSorterPropComponent(
          kind: ArenaPropKind.teaStall,
          position: _currentArena.center + Vector2(-78, -16),
          atlas: _atlas,
        ),
      );
    }
    if (run.roomType == RoomType.sanctuary) {
      _attachStation(
        zone: DojangZone.sanctuary,
        label: 'Santuário de Cura',
        prop: YSorterPropComponent(
          kind: ArenaPropKind.shrineStone,
          position: _currentArena.center + Vector2(78, -16),
          atlas: _atlas,
        ),
      );
    }

    if (spawnEnemies) {
      final spawned = RoomDirector.spawnEnemiesForRoom(
        run.roomIndex,
        run.roomType,
        _currentArena,
        _rng,
      );
      for (final enemy in spawned) {
        _enemies.add(enemy);
        _attachEnemyComponent(enemy);
      }
    }

    if (run.roomCleared && run.nextDoors.isNotEmpty) {
      _spawnGatesForDoors(run.nextDoors, isOpen: true);
    }

    _snapCameraToFocus();
  }

  void _attachBaseWorldComponents(Biome biome) {
    final floor = ArenaFloorRenderer(
      biome: biome,
      bounds: _currentArena,
      atlas: _atlas,
      isFloorSpikeActive: _isFloorSpikeActive,
      isFloorSpikeWarning: _isFloorSpikeWarning,
    );
    final hazards = GroundHazardsRenderer(getHazards: () => _hazards);
    final telegraphs = TelegraphRenderer(getEnemies: () => _enemies);
    final fighter = FighterComponent(
      controller: _movement,
      atlas: _atlas,
      getBeltRank: () => _meta.beltRank,
      getShield: () => _currentShield,
      getLoadout: () => _meta.loadout,
    );
    final vfx = VfxAndProjectileRenderer(
      atlas: _atlas,
      getKiProjectiles: () => _kiProjectiles,
      getEnemyProjectiles: () => _enemyProjectiles,
      getFloatingTexts: () => _floatingTexts,
      getParticles: () => _particles,
      getSlashes: () => _slashes,
      getRings: () => _rings,
      getBolts: () => _bolts,
    );
    final prompts = WorldPromptRenderer(
      getPrompt: () => _currentPrompt == null
          ? null
          : (
              label: _currentPrompt!.label,
              position: _currentPrompt!.worldPosition,
            ),
    );

    _fighterComponent = fighter;
    for (final comp in [floor, hazards, telegraphs, fighter, vfx, prompts]) {
      _roomComponents.add(comp);
      world.add(comp);
    }
  }

  void _attachProp(YSorterPropComponent prop) {
    _roomComponents.add(prop);
    world.add(prop);
  }

  void _attachStation({
    required DojangZone zone,
    required String label,
    required YSorterPropComponent prop,
  }) {
    _stationProps.add((zone: zone, label: label, prop: prop));
    _attachProp(prop);
  }

  void _attachEnemyComponent(EnemyInstance enemy) {
    final comp = EnemyComponent(
      enemy: enemy,
      atlas: _atlas,
      getDummyCombo: () => _dummyCombo,
      getDummyDps: _computeDummyDps,
    );
    _enemyComponents[enemy.id] = comp;
    _roomComponents.add(comp);
    world.add(comp);
  }

  void _spawnGatesForDoors(List<DoorOption> doors, {required bool isOpen}) {
    for (final old in _gateProps) {
      old.removeFromParent();
      _roomComponents.remove(old);
    }
    _gateProps.clear();

    final play = _currentArena.playableRect;
    final gateY = play.top + 18.0;
    for (var i = 0; i < doors.length; i++) {
      final frac = doors.length == 1 ? 0.5 : (i == 0 ? 0.30 : 0.70);
      final gateX = play.left + play.width * frac;
      final prop = YSorterPropComponent(
        kind: ArenaPropKind.gate,
        position: Vector2(gateX, gateY),
        atlas: _atlas,
        variant: i,
        doorOption: doors[i],
        isOpen: isOpen,
      );
      _gateProps.add(prop);
      _attachProp(prop);
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers (camera, prompts, particles, checkpoints, HUD snapshot)
  // ---------------------------------------------------------------------------

  void _updateNearbyPrompt() {
    InteractPrompt? best;
    var bestDistSq = _interactRadius * _interactRadius;
    final playerPos = _movement.position;

    for (final station in _stationProps) {
      station.prop.isHighlighted = false;
      if (station.zone == DojangZone.sanctuary && _sanctuaryHealed) continue;
      final dSq = playerPos.distanceToSquared(station.prop.position);
      if (dSq < bestDistSq) {
        bestDistSq = dSq;
        best = InteractPrompt(
          zone: station.zone,
          label: station.label,
          worldPosition: station.prop.position.clone(),
        );
      }
    }

    for (final gate in _gateProps) {
      gate.isHighlighted = false;
      final door = gate.doorOption;
      if (!gate.isOpen || door == null) continue;
      final dSq = playerPos.distanceToSquared(gate.position);
      if (dSq < bestDistSq) {
        bestDistSq = dSq;
        best = InteractPrompt(
          zone: DojangZone.gate,
          label: door.label,
          worldPosition: gate.position.clone(),
          doorId: door.id,
        );
      }
    }

    if (best != null) {
      for (final station in _stationProps) {
        if (station.zone == best.zone) {
          station.prop.isHighlighted = true;
        }
      }
      for (final gate in _gateProps) {
        if (gate.doorOption?.id == best.doorId &&
            best.zone == DojangZone.gate) {
          gate.isHighlighted = true;
        }
      }
    }

    _currentPrompt = best;
  }

  void _updateCamera(double dt) {
    final lookAhead = _movement.facing * 20.0;
    final target = _movement.position + lookAhead;
    final lerpFactor = (dt * 7.5).clamp(0.0, 1.0);
    _cameraFocus = _cameraFocus + (target - _cameraFocus) * lerpFactor;
    if (_shakeTimer > 0.0) {
      _shakeTimer = max(0.0, _shakeTimer - dt);
      if (_shakeTimer == 0.0) {
        _shakeMagnitude = 0.0;
      }
    }
    _snapCameraToFocus();
  }

  void _snapCameraToFocus() {
    if (!hasLayout) return;
    final visible = computeVisibleWorldSize(size);
    final halfW = visible.x * 0.5;
    final halfH = visible.y * 0.5;
    final maxW = max(halfW, _currentArena.outerWidth - halfW);
    final maxH = max(halfH, _currentArena.outerHeight - halfH);

    var shakeX = 0.0;
    var shakeY = 0.0;
    if (_shakeTimer > 0.0 && _shakeMagnitude > 0.0) {
      final wobble = sin(_simClock * 95.0);
      shakeX =
          (_shakeDir.x * 0.6 + (_rng.nextDouble() - 0.5) * 0.8) *
          _shakeMagnitude *
          wobble;
      shakeY =
          (_shakeDir.y * 0.6 + (_rng.nextDouble() - 0.5) * 0.8) *
          _shakeMagnitude;
    }

    final clampedX = halfW >= _currentArena.outerWidth * 0.5
        ? _currentArena.outerWidth * 0.5
        : (_cameraFocus.x + shakeX).clamp(halfW, maxW);
    final clampedY = halfH >= _currentArena.outerHeight * 0.5
        ? _currentArena.outerHeight * 0.5
        : (_cameraFocus.y + shakeY).clamp(halfH, maxH);

    camera.viewfinder.position = Vector2(clampedX, clampedY);
  }

  void _triggerShake(double magnitude, double duration, Vector2 direction) {
    _shakeMagnitude = max(_shakeMagnitude, magnitude);
    _shakeTimer = max(_shakeTimer, duration);
    _shakeDir = direction.length2 > 1e-4
        ? direction.normalized()
        : Vector2(1, 0);
  }

  void _updateToastAndParticles(double dt) {
    if (_toastTimer > 0.0) {
      _toastTimer = max(0.0, _toastTimer - dt);
      if (_toastTimer == 0.0) _toastMessage = null;
    }
    if (_boonCelebrationTimer > 0.0) {
      _boonCelebrationTimer = max(0.0, _boonCelebrationTimer - dt);
      if (_boonCelebrationTimer == 0.0) {
        _boonCelebration = null;
        _emitHudSnapshot();
      }
    }

    for (var i = _floatingTexts.length - 1; i >= 0; i--) {
      final t = _floatingTexts[i];
      t.age += dt;
      t.position.y -= 26.0 * dt;
      if (t.isExpired) _floatingTexts.removeAt(i);
    }

    for (var i = _slashes.length - 1; i >= 0; i--) {
      _slashes[i].age += dt;
      if (_slashes[i].isExpired) _slashes.removeAt(i);
    }

    for (var i = _rings.length - 1; i >= 0; i--) {
      _rings[i].age += dt;
      if (_rings[i].isExpired) _rings.removeAt(i);
    }

    for (var i = _bolts.length - 1; i >= 0; i--) {
      _bolts[i].age += dt;
      if (_bolts[i].isExpired) _bolts.removeAt(i);
    }

    for (var i = _particles.length - 1; i >= 0; i--) {
      final pt = _particles[i];
      pt.age += dt;
      pt.position += pt.velocity * dt;
      pt.velocity.y += pt.gravity * dt;
      if (pt.isExpired) _particles.removeAt(i);
    }

    // Spawn ambient Korean biome particles (petals, bamboo leaves, embers).
    _ambientParticleTimer += dt;
    if (_ambientParticleTimer >= 0.22 && _particles.length < _maxParticles) {
      _ambientParticleTimer = 0.0;
      final play = _currentArena.playableRect;
      final biome = _inDojang
          ? Biome.dojang
          : (_activeRun?.biome ?? Biome.hanokCourtyard);
      final spawnX = play.left + _rng.nextDouble() * play.width;
      switch (biome) {
        case Biome.dojang:
        case Biome.hanokCourtyard:
          _particles.add(
            BurstParticle(
              position: Vector2(spawnX, play.top + _rng.nextDouble() * 40),
              velocity: Vector2(
                12 + _rng.nextDouble() * 14,
                14 + _rng.nextDouble() * 10,
              ),
              color: const Color(0xFFFFB7C5),
              size: 2.0,
              maxLife: 2.8,
            ),
          );
        case Biome.bambooForest:
          _particles.add(
            BurstParticle(
              position: Vector2(spawnX, play.top + _rng.nextDouble() * 35),
              velocity: Vector2(
                -10 - _rng.nextDouble() * 16,
                18 + _rng.nextDouble() * 12,
              ),
              color: GameConstants.dancheongJade,
              size: 2.0,
              maxLife: 2.5,
            ),
          );
        case Biome.mountainTemple:
          _particles.add(
            BurstParticle(
              position: Vector2(spawnX, play.bottom - _rng.nextDouble() * 35),
              velocity: Vector2(
                (_rng.nextDouble() - 0.5) * 14,
                -22 - _rng.nextDouble() * 18,
              ),
              color: _rng.nextBool()
                  ? GameConstants.imperialGold
                  : const Color(0xFFFF6B1A),
              size: 2.0,
              maxLife: 2.2,
            ),
          );
      }
    }
  }

  void _spawnFloatingText(
    String text,
    Vector2 position,
    Color color, {
    double scale = 1.0,
  }) {
    _floatingTexts.add(
      FloatingDamageText(
        text: text,
        position: position,
        color: color,
        scale: scale,
      ),
    );
  }

  void _spawnBurst(
    Vector2 origin, {
    required int count,
    required Color color,
    required double speed,
    required double life,
  }) {
    for (var i = 0; i < count && _particles.length < _maxParticles; i++) {
      final angle = _rng.nextDouble() * 2.0 * pi;
      final mag = speed * (0.35 + _rng.nextDouble() * 0.65);
      _particles.add(
        BurstParticle(
          position: origin,
          velocity: Vector2(cos(angle) * mag, sin(angle) * mag),
          color: color,
          size: _rng.nextBool() ? 2.0 : 3.0,
          maxLife: life * (0.65 + _rng.nextDouble() * 0.5),
        ),
      );
    }
  }

  void _spawnExpandingRing(
    Vector2 origin,
    double startRadius,
    double endRadius,
    Color color, {
    double strokeWidth = 2.2,
  }) {
    _rings.add(
      ExpandingRingVfx(
        origin: origin,
        startRadius: startRadius,
        endRadius: endRadius,
        color: color,
        strokeWidth: strokeWidth,
      ),
    );
  }

  void _recordDummyHit(int damage) {
    _dummyCombo += 1;
    _dummyResetTimer = 3.0;
    _dummyHits.add((time: _simClock, damage: damage));
  }

  void _updateDummyMeter(double dt) {
    if (_dummyResetTimer > 0.0) {
      _dummyResetTimer = max(0.0, _dummyResetTimer - dt);
      if (_dummyResetTimer == 0.0) {
        _dummyCombo = 0;
      }
    }
    _dummyHits.removeWhere((h) => _simClock - h.time > 3.0);
  }

  double _computeDummyDps() {
    if (_dummyHits.isEmpty) return 0.0;
    final total = _dummyHits.fold<int>(0, (a, h) => a + h.damage);
    return total / 3.0;
  }

  bool _isFloorSpikeActive() {
    final phase = _spikeClock % _floorSpikeCycle;
    return phase >= 2.8;
  }

  bool _isFloorSpikeWarning() {
    final phase = _spikeClock % _floorSpikeCycle;
    return phase >= 2.2 && phase < 2.8;
  }

  int get _currentShield => _activeRun?.shield ?? _dojangShield;

  void _setCurrentShield(int value) {
    if (_activeRun != null) {
      _activeRun = _activeRun!.copyWith(shield: value);
    } else {
      _dojangShield = value;
    }
  }

  void _healPlayer(int amount) {
    if (amount <= 0) return;
    if (_activeRun != null) {
      final run = _activeRun!;
      _activeRun = run.copyWith(hp: (run.hp + amount).clamp(0, run.maxHp));
    } else {
      final maxHp = CombatEngine.computeMaxHp(meta: _meta, boons: const []);
      _dojangHp = (_dojangHp + amount).clamp(0, maxHp);
    }
    _spawnFloatingText(
      '+$amount HP',
      _movement.position + Vector2(0, -24),
      GameConstants.dancheongJade,
    );
  }

  EnemyInstance? _findEnemyById(String id) {
    for (final enemy in _enemies) {
      if (enemy.id == id) return enemy;
    }
    return null;
  }

  Vector2 _resolveCombinedStick() {
    if (_touchStick.length2 > 1e-4) return _touchStick;
    var x = 0.0;
    var y = 0.0;
    if (_pressedKeys.contains(LogicalKeyboardKey.keyA) ||
        _pressedKeys.contains(LogicalKeyboardKey.arrowLeft)) {
      x -= 1.0;
    }
    if (_pressedKeys.contains(LogicalKeyboardKey.keyD) ||
        _pressedKeys.contains(LogicalKeyboardKey.arrowRight)) {
      x += 1.0;
    }
    if (_pressedKeys.contains(LogicalKeyboardKey.keyW) ||
        _pressedKeys.contains(LogicalKeyboardKey.arrowUp)) {
      y -= 1.0;
    }
    if (_pressedKeys.contains(LogicalKeyboardKey.keyS) ||
        _pressedKeys.contains(LogicalKeyboardKey.arrowDown)) {
      y += 1.0;
    }
    final vec = Vector2(x, y);
    return vec.length2 > 1.0 ? vec.normalized() : vec;
  }

  bool _consumeFlag(bool value, void Function() clear) {
    if (!value) return false;
    clear();
    return true;
  }

  void _showToast(String message) {
    _toastMessage = message;
    _toastTimer = 2.6;
  }

  void _clearPendingInputs() {
    _queuedKick = false;
    _queuedDash = false;
    _queuedSpecial = false;
    _queuedKi = false;
    _queuedFury = false;
    _touchStick = Vector2.zero();
    _touchKickHeld = false;
    _pressedKeys.clear();
  }

  void _refreshSavedRunCache() {
    final saved = _storage.loadActiveRun();
    _hasSavedRunCache = saved != null;
    _savedRunRoomCache = saved?.roomIndex;
  }

  void _commitRoomBoundaryCheckpoint(RunState state) {
    _roomEntryRunSnapshot = state;
    _hasSavedRunCache = true;
    _savedRunRoomCache = state.roomIndex;
    _storage.saveActiveRun(state);
  }

  void _saveActiveRunCheckpoint() {
    final snapshot = _activeRun?.roomCleared == true
        ? _activeRun
        : _roomEntryRunSnapshot;
    if (_activeRun == null || snapshot == null) return;
    _hasSavedRunCache = true;
    _savedRunRoomCache = snapshot.roomIndex;
    _storage.saveActiveRun(snapshot);
  }

  void _emitHudSnapshot() {
    final run = _activeRun;
    EnemyInstance? boss;
    for (final enemy in _enemies) {
      if (enemy.isBoss && !enemy.isDead) {
        boss = enemy;
        break;
      }
    }

    final buildStats = ConstellationStatsResolver.resolve(_meta);
    final enemiesRemaining = _enemies
        .where((e) => !e.isDummy && !e.isDead)
        .length;

    hudNotifier.value = HudSnapshot(
      inDojang: _inDojang,
      hasSavedRun: _hasSavedRunCache,
      savedRunRoomIndex: _savedRunRoomCache,
      hp: run?.hp ?? _dojangHp,
      maxHp:
          run?.maxHp ?? CombatEngine.computeMaxHp(meta: _meta, boons: const []),
      shield: run?.shield ?? _dojangShield,
      revivesLeft: run?.revivesLeft ?? buildStats.revivesPerRun,
      dashCharges: _movement.dashCharges,
      maxDashCharges: _movement.maxDashCharges,
      dashRechargeProgress: _movement.dashRechargeProgress,
      kiCharges: _movement.kiCharges,
      maxKiCharges: _movement.maxKiCharges,
      kiRechargeProgress: _movement.kiRechargeProgress,
      specialCooldown: _movement.specialCooldown,
      specialCooldownDuration:
          GameConstants.specialCooldown * buildStats.specialCooldownMultiplier,
      furyGauge: _movement.furyGauge,
      isCounterReady: _movement.isPerfectDodgeCounterReady,
      roomIndex: run?.roomIndex ?? 0,
      totalRooms: GameConstants.totalRooms,
      actNumber: run?.actNumber ?? 0,
      biome: run?.biome ?? Biome.dojang,
      roomType: run?.roomType ?? RoomType.dojang,
      roomCleared: run?.roomCleared ?? true,
      won: run?.won ?? 0,
      pendingInsignias: run?.pendingInsignias ?? 0,
      totalInsignias: _meta.insignias,
      beltRank: _meta.beltRank,
      totalUpgradeRanks: _meta.totalUnlockedNodes,
      loadout: _meta.loadout,
      unlockedNodeCount: _meta.totalUnlockedNodes,
      boonCelebration: _boonCelebration,
      boons: run?.boons ?? const [],
      bossName: boss?.type.displayName,
      bossHp: boss?.hp ?? 0,
      bossMaxHp: boss?.maxHp ?? 0,
      bossPhase: boss?.bossPhase ?? 1,
      dummyCombo: _dummyCombo,
      dummyDps: _computeDummyDps(),
      interactPrompt: _currentPrompt?.label,
      interactZone: _currentPrompt?.zone,
      pendingBoonOffers: _pendingBoonOffers,
      pendingBoonTrigram: run?.pendingBoonTrigram,
      shopItems: run?.shopItems ?? const [],
      meta: _meta,
      lastRunSummary: _lastRunSummary,
      elapsedSeconds: run?.elapsedSeconds ?? 0.0,
      enemiesRemaining: enemiesRemaining,
      isPaused: _isPaused,
      sfxEnabled: _meta.sfxEnabled,
      musicEnabled: _meta.musicEnabled,
      hapticsEnabled: _meta.hapticsEnabled,
      toastMessage: _toastMessage,
    );
  }
}
