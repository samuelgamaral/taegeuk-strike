# Taegeuk Strike Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build **Taegeuk Strike**, a complete offline Android 2.5D top-down 360° Taekwondo action roguelite in Flutter + Flame with responsive Hades-style movement and combat, vibrant Dan The Man-style pixel art in South Korean biomes, 16 Trigram Boons, Dojang Belt meta-progression, retro audio, automated tests, and an installable `.apk`.

**Architecture:** Clean split between pure Dart simulation/domain modules (`lib/models/`, `lib/services/`, `lib/simulation/`) that run deterministically under `flutter test`, a Flame 2.5D Y-sorted rendering/audio layer (`lib/game/`, `lib/audio/`) with full-bleed `270px`-height nearest-neighbor scaling, and Flutter screen-space overlays (`lib/ui/`) implementing pointer-isolated multi-touch controls and PT-BR modals. Build-time Python asset generation (`tools/generate_assets.py`) produces crisp pixel-art PNG spritesheets (with a dynamic belt color overlay layer) and retro WAV SFX/BGM bundled offline.

**Tech Stack:** Flutter `3.50.0`, Dart `3.14.0`, Flame `^1.38.2`, `flame_audio: ^2.12.2`, `shared_preferences: ^2.5.6`, Python 3.12 + Pillow 13 (`tools/generate_assets.py`), Android SDK `34–36` / Gradle / OpenJDK 21.

**Spec:** [docs/superpowers/specs/2026-12-31-taekwondo-roguelite-design.md](file:///home/antigravity/taekwondo_roguelite/docs/superpowers/specs/2026-12-31-taekwondo-roguelite-design.md)

## Global Constraints

- Platform: Android `minSdk = 24` (Android 7.0+), `targetSdk = 35`, landscape-only (`landscapeLeft`/`landscapeRight`, `sensorLandscape`), immersive sticky fullscreen with HUD anchored to `MediaQuery.padding` safe areas.
- Rendering: Fixed logical camera height `270px`, full-bleed horizontal expansion for ultrawide screens (up to 21:9), `FilterQuality.none` nearest-neighbor pixel rendering, minimum arena + perimeter artwork size `680x420` logical px.
- Simulation: Target 60fps; clamped `dt <= 0.05s` to prevent tunneling; 100% offline with zero runtime network requests.
- Copy & Palette: All in-game UI in Brazilian Portuguese (`pt-BR`) with authentic romanized Taekwondo/Korean technique names; Korean *Taegeuk* & *Obangsaek* palette (`#F7F5EE`, `#CD2E3A`, `#0047A0`, `#141824`, `#F2B705`, `#1E8A6E`).
- Resource Caps & Multipliers: Max Dash charges = `3` (`1` base + `1` Passo Duplo + `1` Vento Celeste); Max Ki charges = `3` (`2` base + `1` Fluxo de Ki I); Max Revives = `2` (40% HP); Critical multiplier = `1.5x`.
- Deliverable: Complete Flutter codebase at `/home/antigravity/taekwondo_roguelite`, passing `flutter analyze` and `flutter test`, plus compiled installable Android `.apk`.

## Review Focus

1. **Multi-touch pointer isolation & drag-recentering:** Pressing/releasing right-hand Kick/Dash while steering with the left thumb, or dragging past `52dp` and reversing 180°, must never drop, freeze, or steal the left joystick pointer (pinned in Task 7 `test/ui/controls_overlay_test.dart`).
2. **Frame-spike & diagonal corner-snagging safety:** A large frame delta (`dt = 0.25s`, clamped to `0.05s`) or diagonal dash into a wall/pillar corner must slide cleanly without tunneling out of arena bounds or snagging (pinned in Task 3 `test/simulation/arena_geometry_test.dart` and `test/simulation/movement_controller_test.dart`).
3. **Boon pool exhaustion & prerequisite deadlocks:** Rolling a Ri gate before owning any Burn source must never offer *Espírito Ardente*; rolling repeated gates of the same Trigram after owning 2–4 of its Boons must always yield 3 valid cards (upgrades or `+60 Won` fallback) with zero exceptions (pinned in Task 2 `test/models/boon_test.dart`).
4. **Corrupt local storage & Android lifecycle resume safety:** Malformed JSON in `SharedPreferences` must fall back safely to clean defaults without crashing, and room-boundary `RunState` checkpoints must preserve exact HP, Boons, Belt, and room index cleanly (pinned in Task 2 `test/services/storage_service_test.dart`).
5. **Ultrawide 21:9 framing & boss/summon room-clear anti-soft-lock:** A `21:9` logical viewport (`~630x270`) must remain within the `680x420` arena artwork bounds with zero void exposure, and rooms with summoned reinforcements (Mini-Boss / Final Boss Phase 2) must only unlock gates once every original and summoned enemy is defeated (pinned in Task 5 `test/simulation/room_director_test.dart` and Task 6 `test/game/taegeuk_game_test.dart`).

---

## File Structure Map

| File | Responsibility |
| --- | --- |
| `pubspec.yaml`, `android/...` | Flutter dependencies, asset registry, Android `minSdk 24`/`targetSdk 35`/landscape config |
| `tools/generate_assets.py` | Deterministic Pillow pixel-art spritesheet + launcher icon + retro WAV SFX/BGM generator |
| `lib/core/constants.dart` | Palette colors, camera/arena dimensions, movement/dash/combat timing constants |
| `lib/models/belt_and_meta.dart` | 6 Belt ranks, 5 Altar tracks (11 levels), `MetaProgress` & derived caps/passives |
| `lib/models/boon.dart` | 4 Trigrams, 16 Boons, slot/swap/upgrade rules, `BoonPoolService.rollOffers` |
| `lib/models/run_state.dart` | `Biome`, `RoomType`, `DoorOption`, `ShopItem`, serializable room-boundary `RunState` |
| `lib/services/storage_service.dart` | `SharedPreferences` persistence for `MetaProgress` and `RunState` with corruption fallback |
| `lib/simulation/arena_geometry.dart` | `680x420` biome layouts, wall-sliding collision resolver, Wall-Slam detection |
| `lib/simulation/movement_controller.dart` | Complete 360° movement, multi-charge Dash, i-frames, dash-cancel, dash-kick, input buffer, soft aim assist, Perfect Dodge, 3-hit combo, Special, Ki, Fury |
| `lib/simulation/combat_engine.dart` | Damage pipeline, status effects (Burn/Chill/Freeze/Stun/Ki Mark), all 16 Boon combat hooks |
| `lib/simulation/enemy_ai.dart` | Telegraph→attack→recover AI for 4 enemies, Mini-Boss, 2-phase Final Boss, Training Dummy |
| `lib/simulation/room_director.dart` | 9-room Act 1–3 progression, wave spawns, door rewards, merchant stock, anti-soft-lock clear |
| `lib/audio/audio_service.dart` | Offline `flame_audio` SFX & looping Korean pentatonic BGM + haptic triggers with toggles |
| `lib/game/components/arena_renderer.dart` | Pixel-art biome floors, walls, lanterns, bamboo, mountain mist, gates, ambient particles |
| `lib/game/components/fighter_component.dart` | Hero sprite + dynamic Belt overlay, dash afterimages, squash/stretch, charge pips, kick arcs |
| `lib/game/components/enemy_component.dart` | Enemy/boss/dummy sprites, hit flash, telegraphs (laser/circles/exclamation), status icons |
| `lib/game/components/vfx_components.dart` | Projectiles, embers/frost zones, chain lightning arcs, dust puffs, floating damage numbers |
| `lib/game/taegeuk_game.dart` | `FlameGame`, `270px` full-bleed camera, look-ahead/shake, hitstop/slow-mo, Dojang & Run loop |
| `lib/ui/controls_overlay.dart` | Pointer-isolated floating thumbstick (`52dp` recenter) + ergonomic thumb-arc action buttons |
| `lib/ui/hud_overlay.dart` | Safe-area HP/Shield/Belt/Fury HUD, room counter, boss bar, Dojang dummy DPS toast |
| `lib/ui/title_overlay.dart` | PT-BR title screen with "Continuar Run" vs "Entrar no Dojang" |
| `lib/ui/boon_modal.dart` | 3-card Trigram Boon picker (new/swap/upgrade/fallback) & Pergaminho upgrade modal |
| `lib/ui/dojang_modals.dart` | Altar de Faixas, Quadro de Recordes, Mercador de Chá, Pause/Build, Resumo da Run |
| `lib/main.dart` | Orientation lock, immersive sticky mode, Android lifecycle auto-save, `GameWidget` shell |

---

### Task 1: Project Scaffold, Android Landscape Config & Pixel-Art / Retro Audio Asset Pipeline

**Files:**
- Create: `pubspec.yaml`, `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `tools/generate_assets.py`
- Generated: `assets/images/*.png`, `assets/audio/*.wav`, `android/app/src/main/res/mipmap-*/ic_launcher.png`
- Test: `test/assets_integrity_test.dart`

**Interfaces:**
- Produces:
  - Flutter project root `/home/antigravity/taekwondo_roguelite` with `flame: ^1.38.2`, `flame_audio: ^2.12.2`, `shared_preferences: ^2.5.6`.
  - Bundled pixel-art PNG assets (crisp 1px ink-black `#141824` outlines, vibrant *Dan The Man* proportions, Korean palette):
    - `assets/images/hero_sheet.png` (32x32 frames: idle, run1-4, dash, kick1, kick2, kick3, dash_kick, special, ki, fury, hurt)
    - `assets/images/hero_belt_overlay.png` (32x32 matching white mask tinted dynamically to active `BeltRank` color at runtime!)
    - `assets/images/enemies_sheet.png` (32x32 frames for Recruta, Arqueiro, Monge, Assassino, Dummy; 48x48 frames for Guarda Real Mini-Boss & Grão-Mestre Baekho Phase 1 & 2)
    - `assets/images/tiles_and_props.png` (16x16 tiles for Dojang wood, Hanok terracotta, Bamboo mossy stone, Mountain slate; props: crimson pillars, *dancheong* roof border, red/blue *cheongsachorong* lanterns, bamboo stalk clusters, *jangseung* totems, shrine braziers, Korean gates, Trigram crests, *Taegeuk* medallion)
  - Bundled retro WAV audio (`assets/audio/`): `kick_light.wav`, `kick_heavy.wav`, `special_tornado.wav`, `ki_cast.wav`, `dash.wav`, `perfect_dodge.wav`, `wall_slam.wav`, `hit_player.wav`, `enemy_die.wav`, `room_clear.wav`, `boon_pick.wav`, `boss_phase.wav`, `bgm_korea.wav` (loopable Korean pentatonic chiptune).

- [ ] **Step 1: Initialize Flutter project and Git repo in `/home/antigravity/taekwondo_roguelite`**

Run:
```bash
flutter create --org com.taegeukstrike --project-name taegeuk_strike --platforms=android,web /home/antigravity/taekwondo_roguelite
git -C /home/antigravity/taekwondo_roguelite init
```
Note: Preserve `docs/superpowers/` already inside `/home/antigravity/taekwondo_roguelite`. Update `pubspec.yaml` to add `flame: ^1.38.2`, `flame_audio: ^2.12.2`, `shared_preferences: ^2.5.6`, and register `assets/images/` and `assets/audio/`. Update `android/app/build.gradle.kts` (`minSdk = 24`, `targetSdk = 35`, `applicationId = "com.taegeukstrike.game"`) and `android/app/src/main/AndroidManifest.xml` (`android:label="Taegeuk Strike"`, `android:screenOrientation="sensorLandscape"`).

- [ ] **Step 2: Write the failing asset integrity test**

Create `test/assets_integrity_test.dart`:
```dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all required pixel-art spritesheets and retro WAV assets exist and are non-empty', () {
    const requiredFiles = [
      'assets/images/hero_sheet.png',
      'assets/images/hero_belt_overlay.png',
      'assets/images/enemies_sheet.png',
      'assets/images/tiles_and_props.png',
      'assets/audio/kick_light.wav',
      'assets/audio/kick_heavy.wav',
      'assets/audio/special_tornado.wav',
      'assets/audio/ki_cast.wav',
      'assets/audio/dash.wav',
      'assets/audio/perfect_dodge.wav',
      'assets/audio/wall_slam.wav',
      'assets/audio/hit_player.wav',
      'assets/audio/enemy_die.wav',
      'assets/audio/room_clear.wav',
      'assets/audio/boon_pick.wav',
      'assets/audio/boss_phase.wav',
      'assets/audio/bgm_korea.wav',
    ];
    for (final path in requiredFiles) {
      final f = File(path);
      expect(f.existsSync(), isTrue, reason: 'Missing $path');
      expect(f.lengthSync(), greaterThan(100), reason: 'Empty $path');
    }
  });
}
```

- [ ] **Step 3: Run test to verify it fails**

Run: `flutter test test/assets_integrity_test.dart`
Expected: FAIL (`Missing assets/images/hero_sheet.png`).

- [ ] **Step 4: Write `tools/generate_assets.py` and generate all pixel-art PNGs, Android icons, and retro WAVs**

Write `tools/generate_assets.py` using Python 3.12 + Pillow (`PIL.Image`) + `wave`/`struct`/`math`:
- Draw crisp nearest-neighbor pixel-art spritesheets with 1px ink-black `#141824` outlines, expressive chunky *Dan The Man*-style silhouettes (spiky hair + red/blue headband, bright `#F7F5EE` *dobok*, expressive dynamic kicking poses with extended legs/motion lines, separate white belt mask in `hero_belt_overlay.png`), all 6 enemy/boss types + Training Dummy, and all Korean tiles/props (*Taegeuk* medallion, *cheongsachorong* lanterns, *dancheong* jade eaves, bamboo, *jangseung* totems, crimson braziers, Korean gates, Trigram crests).
- Generate themed *Taegeuk* Android launcher icons into `android/app/src/main/res/mipmap-*/ic_launcher.png`.
- Synthesize crisp 16-bit 22050Hz mono WAV SFX (punchy filtered noise + pitch-drop kicks, crisp swoosh, crystal pentatonic chime for Perfect Dodge, deep gong + pentatonic motif for room clear, loopable Korean *Pyeongjo* pentatonic chiptune BGM).

Run: `python3 tools/generate_assets.py`

- [ ] **Step 5: Run tests and `flutter pub get` + `flutter analyze` to verify pass**

Run: `flutter pub get && flutter test test/assets_integrity_test.dart && flutter analyze`
Expected: PASS (0 analyzer errors, asset integrity test green).

- [ ] **Step 6: Commit**

```bash
git add .
git commit -m "chore: scaffold Flutter+Flame Android project and generate pixel-art/audio assets"
```

---

### Task 2: Core Constants, Belt/Altar Meta-Progression, 16-Boon Trigram Catalog & Offline Storage

**Files:**
- Create: `lib/core/constants.dart`
- Create: `lib/models/belt_and_meta.dart`
- Create: `lib/models/boon.dart`
- Create: `lib/models/run_state.dart`
- Create: `lib/services/storage_service.dart`
- Test: `test/models/belt_and_meta_test.dart`
- Test: `test/models/boon_test.dart`
- Test: `test/services/storage_service_test.dart`

**Interfaces:**
- Produces:
  - `GameConstants` (all spec palette `Color`s, `logicalHeight = 270.0`, `minArenaWidth = 680.0`, `minArenaHeight = 420.0`, `maxDt = 0.05`, movement/dash/combat constants).
  - `BeltRank` (`white`, `yellow`, `green`, `blue`, `red`, `black` with `displayName`, `beltColor`, `minTotalRanks`, `moveSpeedBonus`, `insigniaBonus`, `furyGainBonus`, `critChance`, `hasGoldenDashAura`).
  - `AltarUpgradeId` (`passoDuplo`, `vitalidade`, `potenciaDoChute`, `fluxoDeKi`, `espiritoIndomavel` with `maxLevel`, `costs`, `title`, `description`).
  - `MetaProgress`: `Map<AltarUpgradeId, int> upgrades`, `int insignias`, `int totalRuns`, `int totalWins`, `int bestRoom`, `double? bestClearSeconds`, `bool sfxEnabled`, `bool musicEnabled`, `bool hapticsEnabled`; getters `totalUpgradeRanks`, `beltRank`, `baseDashCharges` (1–2), `bonusMaxHp` (0/15/30/45), `damageMultiplier` (1.0–1.3), `maxKiCharges` (2–3), `kiCooldownMultiplier` (1.0 or 0.8), `revivesPerRun` (0–2); `bool canBuy(AltarUpgradeId)`, `MetaProgress buyUpgrade(AltarUpgradeId)`; `toJson()` / `MetaProgress.fromJson(Map<String, dynamic>)`.
  - `Trigram` (`geon`, `ri`, `gam`, `gon`), `BoonSlot` (`kick`, `dash`, `special`, `ki`, `passive`), `BoonRarity` (`common`, `rare`, `epic`), `BoonId` (all 16 IDs), `BoonDefinition`, `EquippedBoon(id, rarity, level)`, `BoonOffer` (kinds: `newBoon`, `replaceSlot`, `upgradeOwned`, `goldFallback`).
  - `BoonCatalog.all` (all 16 spec Boons), `BoonCatalog.byTrigram(Trigram)`, `BoonPoolService.rollOffers({required Trigram trigram, required List<EquippedBoon> owned, required Random rng}) -> List<BoonOffer>` (always returns 3 valid offers; enforces *Espírito Ardente* burn prerequisite; falls back to upgrades then `+60 Won`), `BoonPoolService.applyOffer(List<EquippedBoon> owned, BoonOffer offer) -> ({List<EquippedBoon> boons, int bonusWon})` (slot replacement preserves Pergaminho level and bumps rarity `+1` up to `epic`).
  - `Biome`, `RoomType`, `DoorRewardType`, `DoorOption`, `ShopItem`, `RunState` with full `toJson()` / `RunState.fromJson(Map<String, dynamic>)`.
  - `StorageService(SharedPreferences prefs)`: `MetaProgress loadMeta()`, `Future<void> saveMeta(MetaProgress)`, `RunState? loadActiveRun()`, `Future<void> saveActiveRun(RunState)`, `Future<void> clearActiveRun()`.

- [ ] **Step 1: Write failing tests for Belt/Meta, 16 Boons & Storage (including Review Focus #3 and #4)**

Create:
- `test/models/belt_and_meta_test.dart`: asserts all 6 belt thresholds (`0/1/3/5/8/11`), distinct non-overlapping mastery passives (Yellow `+5%` speed, Green `+10%` insignias, Blue `+10%` fury, Red `+10%` crit, Black `+20%` crit + golden aura), Altar track caps (`baseDashCharges <= 2`, `maxKiCharges <= 3`, `revivesPerRun <= 2`), purchasing deducts insignias & promotes belt, JSON round-trip.
- `test/models/boon_test.dart`: asserts exactly 16 Boons (4 per Trigram; 1 kick, 1 dash, 1 special/ki, 1 passive each), **Review Focus #3** (`rollOffers(trigram: Trigram.ri, owned: [])` NEVER includes `espiritoArdente`; once `chamaDoDragao` or `rastroIncandescente` or `tornadoSolar` is owned, `espiritoArdente` becomes eligible; owning 2, 3, or all 4 Boons of one Trigram still always returns exactly 3 valid offers via `upgradeOwned` and `goldFallback` `+60 Won`), and slot replacement preserves Pergaminho `level` and bumps `rarity` (`common -> rare -> epic`, capped at `epic`).
- `test/services/storage_service_test.dart`: asserts `MetaProgress` & `RunState` save/load round-trip using `SharedPreferences.setMockInitialValues({})`, AND **Review Focus #4** (malformed JSON strings `"{{{bad"` in both meta and active-run keys never throw: `loadMeta()` returns clean default `MetaProgress` and `loadActiveRun()` returns `null`).

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/models/ test/services/`
Expected: FAIL (files/types not found).

- [ ] **Step 3: Implement `constants.dart`, `belt_and_meta.dart`, `boon.dart`, `run_state.dart`, and `storage_service.dart`**

Implement exact spec values, all 16 Boons with crisp PT-BR names and descriptions from §5.5, exact 5 Altar tracks & 6 Belt milestones from §5.7, and try/catch resilient JSON decoding in `StorageService`.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/models/ test/services/`
Expected: PASS (all unit tests green).

- [ ] **Step 5: Commit**

```bash
git add lib/core/ lib/models/ lib/services/ test/models/ test/services/
git commit -m "feat: add belt progression, 16-boon trigram catalog, run state, and resilient storage"
```

---

### Task 3: Arena Geometry, Wall-Sliding Physics & Complete Taekwondo Movement Controller

**Files:**
- Create: `lib/simulation/arena_geometry.dart`
- Create: `lib/simulation/movement_controller.dart`
- Test: `test/simulation/arena_geometry_test.dart`
- Test: `test/simulation/movement_controller_test.dart`

**Interfaces:**
- Consumes: `GameConstants`, `MetaProgress`, `EquippedBoon` (specifically `ventoCeleste` for `+1` dash up to max 3 & `+15%` speed).
- Produces:
  - `ArenaBounds(double outerWidth, double outerHeight, Rect playableRect, List<Rect> obstacles, List<Rect> floorHazards)` — every layout satisfies `outerWidth >= 680` and `outerHeight >= 420`.
  - `ArenaLayouts.forBiome(Biome biome, {bool isBossRoom = false}) -> ArenaBounds`.
  - `MoveResolution(Vector2 position, bool hitWall, Vector2 wallNormal)`
  - `ArenaGeometry.resolveCircleMove({required Vector2 from, required Vector2 delta, required double radius, required ArenaBounds bounds}) -> MoveResolution` (sub-stepped circle-vs-bounds & circle-vs-AABB wall sliding; never snags corners; never exits `playableRect`).
  - `enum FighterAction { idle, move, dash, kick1, kick2, kick3, dashKick, special, kiCast, fury, hurt }`
  - `enum BufferedAction { kick, special, ki, dash, fury }`
  - `class MovementInput { Vector2 stick; bool kickHeld; bool kickPressed; bool dashPressed; bool specialPressed; bool kiPressed; bool furyPressed; }`
  - `class AttackSwingEvent { FighterAction action; Vector2 origin; Vector2 direction; double range; double arcRadians; double damageScale; double knockback; bool breaksGuard; bool isDashKick; bool isCounterEmpowered; }`
  - `class KiCastEvent { Vector2 origin; Vector2 direction; }`
  - `class DashGhost { Vector2 position; Vector2 facing; double age; bool golden; }`
  - `class MovementController`:
    - Fields/getters: `Vector2 position`, `Vector2 velocity`, `Vector2 facing`, `FighterAction action`, `int dashCharges`, `int maxDashCharges` (capped ≤ 3), `double dashRechargeProgress`, `int kiCharges`, `int maxKiCharges` (capped ≤ 3), `double specialCooldown`, `double furyGauge` (`0..100`), `bool isInvulnerable`, `bool isPerfectDodgeCounterReady`, `double hitstopTimer`, `double slowMoTimer`, `double effectiveTimeScale`, `List<DashGhost> ghosts`.
    - `MovementStepResult update(double rawDt, MovementInput input, ArenaBounds arena, {List<Vector2> nearbyEnemyPositions = const []})` (clamps `dt <= 0.05`, returns emitted `AttackSwingEvent?`, `KiCastEvent?`, `bool triggeredFury`, `bool startedDash`, `bool emittedTurnDust`).
    - `bool checkPerfectDodge(Vector2 threatCenter, double threatRadius)` (if overlapping during Dash i-frames, triggers `0.08s` slow-mo at `0.25x`, `+20` Fury, `1.2s` `+50%` Counter-Attack buff; debounced per dash so one threat doesn't trigger twice).

- [ ] **Step 1: Write failing tests for Arena Geometry & Complete Movement Feel (including Review Focus #2)**

Create:
- `test/simulation/arena_geometry_test.dart`: asserts every biome layout (`dojang`, `hanokCourtyard`, `bambooForest`, `mountainTemple`, boss room) has `outerWidth >= 680` and `outerHeight >= 420`; asserts **Review Focus #2** (moving/dashing diagonally into a wall or pillar corner slides smoothly along the free axis with `hitWall == true` and valid `wallNormal`, and never places the circle outside `playableRect` or inside an obstacle).
- `test/simulation/movement_controller_test.dart`: asserts:
  1. Deadzone (`|stick| < 0.12` produces zero movement), proportional analog speed up to `165 px/s` (+ belt & Geon modifiers), crisp acceleration/deceleration.
  2. **Review Focus #2:** passing `rawDt = 0.25` is clamped to `0.05` and cannot tunnel past walls.
  3. Multi-charge dash: starts at 1 (2 with `passoDuplo`, 3 with `ventoCeleste`, never > 3), travels `~76px` in `0.15s` with `isInvulnerable == true` during dash + `0.04s` grace tail, recharges in `0.55s`, emits 4 ghosts.
  4. **Dash-Cancel:** pressing Dash during `kick1`/`kick2`/`kick3`/`special` recovery immediately cancels into `FighterAction.dash`.
  5. **Dash-Kick (*Twio Yop Chagi*):** pressing Kick during 2nd half of dash or within `0.12s` post-dash emits `AttackSwingEvent` with `action == FighterAction.dashKick`, `isDashKick == true`, `damageScale >= 1.25`.
  6. **Input Buffering (`0.14s`):** tapping Kick `0.10s` before `kick1` finishes queues `kick2` and fires it automatically on the first legal frame.
  7. **Soft Aim Assist:** nudges kick vector toward enemy within `110px` and `±35°`, while explicit opposite stick input overrides aim assist.
  8. **Perfect Dodge (*Pihagi*):** `checkPerfectDodge` during i-frames activates `slowMoTimer == 0.08`, `effectiveTimeScale == 0.25`, `+20` Fury (modified by Blue Belt), and empowers next kick within `1.2s` (`isCounterEmpowered == true`).
  9. 3-hit combo (`Ap Chagi` → `Dollyo Chagi` → `Dwi Chagi` with lunge step & higher knockback on hit 3), `Momdollyo` Special (`2.2s` CD, `breaksGuard == true`), `Kihap` Ki (2–3 charges, `2.8s` CD), and `Fúria Taegeuk` at 100%.

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/simulation/arena_geometry_test.dart test/simulation/movement_controller_test.dart`
Expected: FAIL (classes not defined).

- [ ] **Step 3: Implement `lib/simulation/arena_geometry.dart` and `lib/simulation/movement_controller.dart`**

Implement smooth sub-stepped circle-vs-AABB/bounds sliding (separate X/Y push-out + circle-corner normal resolution), turn-dust trigger when velocity reverses > 120°, and the full movement/action state machine honoring every timing constant from §5.3 and §5.4.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/simulation/arena_geometry_test.dart test/simulation/movement_controller_test.dart`
Expected: PASS (all movement & collision tests green).

- [ ] **Step 5: Commit**

```bash
git add lib/simulation/arena_geometry.dart lib/simulation/movement_controller.dart test/simulation/
git commit -m "feat: implement wall-sliding arena physics and responsive Taekwondo movement controller"
```

---

### Task 4: Combat Resolution Engine, Status Effects & All 16 Boon Mechanics

**Files:**
- Create: `lib/simulation/combat_engine.dart`
- Test: `test/simulation/combat_engine_test.dart`

**Interfaces:**
- Consumes: `MetaProgress`, `EquippedBoon`, `BoonId`, `BoonRarity`, `AttackSwingEvent`, `ArenaGeometry`, `ArenaBounds`, `GameConstants`.
- Produces:
  - `class StatusEffects { double burnTimer; double burnDps; double chillTimer; double freezeTimer; double stunTimer; double kiMarkTimer; }` (`bool get isBurning`, `isChilled`, `isFrozen`, `isStunned`, `isMarked`, `double get speedMultiplier` -> `0.0` if frozen/stunned, `0.7` if chilled, `1.0` otherwise).
  - `class CombatTarget` (lightweight simulation struct/interface for enemies & dummy: `id`, `position`, `velocity`, `radius`, `hp`, `maxHp`, `facing`, `hasFrontalShield`, `shieldBrokenTimer`, `StatusEffects status`, `bool isBoss`, `bool isDummy`).
  - `class HitResult { int damage; bool isCrit; bool isWallSlam; bool guardBlocked; bool guardBroken; bool killed; List<String> triggeredEffects; List<({String targetId, int damage})> chainHits; }`
  - `class CombatEngine`:
    - `HitResult resolveMeleeHit({required AttackSwingEvent swing, required CombatTarget target, required List<CombatTarget> allTargets, required MetaProgress meta, required List<EquippedBoon> boons, required Random rng})`
    - `HitResult resolveKiHit({required CombatTarget target, required List<CombatTarget> allTargets, required MetaProgress meta, required List<EquippedBoon> boons, required Random rng})`
    - `({bool wallSlammed, int wallSlamDamage}) applyKnockbackAndWallSlam({required CombatTarget target, required Vector2 pushDelta, required ArenaBounds arena, required List<EquippedBoon> boons})`
    - `List<({String targetId, int damage, bool killed, bool burnExplosion})> tickStatusEffects(double dt, List<CombatTarget> targets, List<EquippedBoon> boons)`
    - `int computePlayerDamageTaken({required int rawDamage, required int currentShield, required List<EquippedBoon> boons}) -> ({int shieldAbsorbed, int hpDamage})`
    - Helper hooks for Dash Boons (`onDashStart` -> Geon lightning bolt / Ri ember zone / Gam frost wake / Gon Jade shield up to max 20), Perfect Dodge (`onPerfectDodge` -> Gam heal 8 HP & freeze attacker), and Room Clear (`onRoomClear` -> Gam heal 12 HP, Gon reset room shield allowance).

- [ ] **Step 1: Write failing tests covering the full combat pipeline and all 16 Boon effects**

Create `test/simulation/combat_engine_test.dart`:
- Asserts Ki Mark applies `+25%` melee damage for `4.0s`; Counter-Attack adds `+50%`; Critical Hit applies `1.5x`; Monge frontal shield halves frontal light kicks while flanking behind or hitting with `breaksGuard == true` (*Momdollyo* Special) deals full damage and breaks guard.
- Asserts Wall-Slam adds `+15` base bonus damage (`+45` with Gon *Força da Rocha*).
- Asserts EVERY ONE of the 16 Boons has a dedicated test assertion:
  - Geon: `chuteRelampago` chains to nearby enemy; `passoDoTrovao` damages enemies near dash origin; `kihapTempestuoso` bounces to +2 targets; `ventoCeleste` handled in Task 3.
  - Ri: `chamaDoDragao` inflicts Burn DoT; `rastroIncandescente` spawns burning ember hazard; `tornadoSolar` triggers AoE burn blast on Special; `espiritoArdente` triggers AoE explosion when a burning enemy dies.
  - Gam: `mareGelida` slows target by 30%; `fluxoSereno` heals 8 HP & freezes attacker on Perfect Dodge; `ondaDeLotus` chills AoE around Ki hit; `fonteDaMontanha` heals 12 HP on room clear & boosts max HP +15%.
  - Gon: `forcaDaRocha` boosts knockback +35% & Wall-Slam +30; `muralhaDeJade` grants 15-HP shield (capped 20) on dash; `terremotoNaeryo` stuns 1.0s + widens Special radius; `posturaInabalavel` deals +30% vs marked/stunned/chilled targets & reduces incoming damage by 15%.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/simulation/combat_engine_test.dart`
Expected: FAIL (`CombatEngine` not defined).

- [ ] **Step 3: Implement `lib/simulation/combat_engine.dart`**

Implement clean, deterministic formulas with rarity scaling (`common = 1.0x`, `rare = 1.25x`, `epic = 1.5x`) and Pergaminho level scaling (`+15%` per level above 1).

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/simulation/combat_engine_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/simulation/combat_engine.dart test/simulation/combat_engine_test.dart
git commit -m "feat: add combat damage engine, status effects, and all 16 Trigram Boon mechanics"
```

---

### Task 5: Enemy & Boss AI State Machines + 9-Room Roguelite Director

**Files:**
- Create: `lib/simulation/enemy_ai.dart`
- Create: `lib/simulation/room_director.dart`
- Test: `test/simulation/enemy_ai_test.dart`
- Test: `test/simulation/room_director_test.dart`

**Interfaces:**
- Consumes: `ArenaBounds`, `ArenaGeometry`, `ArenaLayouts`, `Biome`, `RoomType`, `DoorRewardType`, `DoorOption`, `ShopItem`, `RunState`, `CombatTarget`, `StatusEffects`, `BoonPoolService`.
- Produces:
  - `enum EnemyType { recrutaSombrio, arqueiroEspiritual, mongeEscudo, assassinoBambu, guardaRealLanca, graoMestreBaekho, baekhoClone, bonecoTreino }`
  - `enum EnemyAIState { idle, chase, telegraph, attack, recover, dead }`
  - `class EnemyTelegraph { TelegraphShape shape; Vector2 origin; Vector2 target; double radius; double progress; }` (`TelegraphShape`: `flash`, `laserLine`, `circleAoe`, `coneSweep`, `crossWave`)
  - `class EnemyProjectileSpec { Vector2 origin; Vector2 velocity; double radius; int damage; Color color; }`
  - `class EnemyInstance implements CombatTarget`: full AI state, `bossPhase` (`1` or `2`), `bool summonedReinforcements`, `EnemyTelegraph? activeTelegraph`, `double hitFlashTimer`.
  - `class EnemyAIController`: `EnemyStepOutput updateEnemy(EnemyInstance enemy, double dt, Vector2 playerPos, ArenaBounds arena)` -> returns melee threat hitbox (if active), spawned projectiles, and any summoned enemies (Mini-Boss at 50% HP, Baekho Phase 2 clones at 50% HP). Keeps every enemy clamped strictly inside `arena.playableRect`.
  - `class RoomDirector`:
    - `static Biome biomeForRoom(int roomIndex)` (`1-3` Hanok, `4-6` Bamboo, `7-9` Mountain Temple).
    - `static RoomType roomTypeForRoom(int roomIndex)` (Room 3 = `miniBoss`, Room 5 = `merchant` or `combat`, Room 6 = `elite`, Room 8 = `sanctuary`, Room 9 = `finalBoss`).
    - `static List<EnemyInstance> spawnEnemiesForRoom(int roomIndex, RoomType type, ArenaBounds arena, Random rng)` (all spawns strictly inside safe interior of `playableRect`).
    - `static List<DoorOption> generateNextDoors(int currentRoomIndex, RunState state, Random rng)` (returns 2 gates for rooms 1–8; Room 4 offers Room 5 choice between `merchant` and high-value combat; Room 8 leads to Room 9 Final Boss gate; Trigram gates specify exact Trigram).
    - `static List<ShopItem> generateShopStock(int roomIndex, Random rng)` (Chá de Cura, Pergaminho de Técnica, Bênção de Trigrama, Insígnia de Faixa priced in *Won*).
    - `static bool isRoomCleared(List<EnemyInstance> enemies, bool pendingReinforcements)` (true ONLY when every non-dummy enemy, including any Mini-Boss/Boss summons, has `hp <= 0`).

- [ ] **Step 1: Write failing tests for Enemy/Boss AI and 9-Room Director (including Review Focus #5)**

Create:
- `test/simulation/enemy_ai_test.dart`: asserts every enemy enters `EnemyAIState.telegraph` with exact spec durations (`recrutaSombrio`: `0.40s`, `arqueiroEspiritual`: `0.65s` with `laserLine`, `mongeEscudo` has `hasFrontalShield == true`, `assassinoBambu` shimmers before blink-dash), Mini-Boss summons reinforcements once at ≤50% HP, Final Boss *Grão-Mestre Baekho* transitions to `bossPhase == 2` at ≤50% HP spawning 2 `baekhoClone`s and firing 4-way Trigram `crossWave`s, and `bonecoTreino` never dies and periodically swings with a clear telegraph for Perfect Dodge practice.
- `test/simulation/room_director_test.dart`: asserts Rooms 1–9 map to Acts 1–3 (`hanokCourtyard` 1–3, `bambooForest` 4–6, `mountainTemple` 7–9), Room 3 spawns `guardaRealLanca`, Room 9 spawns `graoMestreBaekho`, every spawned enemy is strictly inside `arena.playableRect`, doors always generate 2 valid options (and 1 Boss gate after Room 8), AND **Review Focus #5** (`isRoomCleared` remains `false` while Mini-Boss/Boss summons are alive and becomes `true` once all original and summoned enemies are dead).

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/simulation/enemy_ai_test.dart test/simulation/room_director_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement `lib/simulation/enemy_ai.dart` and `lib/simulation/room_director.dart`**

Implement clear, fun, fair enemy patterns with unmistakable telegraphs, smooth separation between nearby enemies so they don't stack on a single pixel, and clean 9-room progression.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/simulation/enemy_ai_test.dart test/simulation/room_director_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/simulation/enemy_ai.dart lib/simulation/room_director.dart test/simulation/
git commit -m "feat: implement enemy/boss telegraph AI and 9-room Korean roguelite director"
```

---

### Task 6: Flame 2.5D Engine, Y-Sorted Pixel-Art Renderers & Offline Audio Service

**Files:**
- Create: `lib/audio/audio_service.dart`
- Create: `lib/game/components/arena_renderer.dart`
- Create: `lib/game/components/fighter_component.dart`
- Create: `lib/game/components/enemy_component.dart`
- Create: `lib/game/components/vfx_components.dart`
- Create: `lib/game/taegeuk_game.dart`
- Test: `test/game/taegeuk_game_test.dart`

**Interfaces:**
- Consumes: All models (`MetaProgress`, `RunState`, `BoonOffer`, `DoorOption`), `StorageService`, `ArenaBounds`, `MovementController`, `CombatEngine`, `EnemyAIController`, `RoomDirector`, bundled `assets/images/*.png` and `assets/audio/*.wav`.
- Produces:
  - `AudioService`: `playSfx(GameSfx sfx)`, `startBgm()`, `stopBgm()`, `triggerHaptic(HapticKind kind)` — obeys `MetaProgress` toggles and safely no-ops in headless widget tests (`testMode: true`).
  - `TaegeukGame extends FlameGame with KeyboardEvents`:
    - `ValueNotifier<HudSnapshot> hudNotifier` (reactive state pushed to Flutter HUD/modals without rebuilding the canvas every frame unnecessarily).
    - `ValueNotifier<GameOverlayState> overlayNotifier` (`title`, `playing`, `boonPicker`, `scrollUpgrade`, `altar`, `records`, `merchant`, `pause`, `runSummary`).
    - Input bridge methods called by `ControlsOverlay`: `setMoveVector(Vector2 stick)`, `setKickHeld(bool held)`, `pressKick()`, `pressDash()`, `pressSpecial()`, `pressKi()`, `pressFury()`, `pressInteract()`.
    - Flow methods called by UI modals: `enterDojang()`, `startNewRun()`, `continueSavedRun()`, `abandonSavedRun()`, `selectBoonOffer(BoonOffer)`, `upgradeBoonById(BoonId)`, `buyShopItem(ShopItem)`, `buyAltarUpgrade(AltarUpgradeId)`, `togglePause()`, `updateSettings({bool? sfx, bool? music, bool? haptics})`, `onAppPaused()` (flushes room-boundary `RunState` checkpoint!).
    - Camera math helper `static Vector2 computeVisibleWorldSize(Vector2 viewportSize)` -> always returns `y = 270.0`, `x = 270.0 * (viewportSize.x / viewportSize.y)` clamped cleanly inside the `680x420` arena artwork!

- [ ] **Step 1: Write failing tests for ultrawide camera math & `TaegeukGame` loop (including Review Focus #5)**

Create `test/game/taegeuk_game_test.dart`:
- **Review Focus #5:** asserts `TaegeukGame.computeVisibleWorldSize(Vector2(1920, 1080))` == `Vector2(480, 270)` (16:9), `computeVisibleWorldSize(Vector2(2400, 1080))` == `Vector2(600, 270)` (20:9), and `computeVisibleWorldSize(Vector2(2520, 1080))` == `Vector2(630, 270)` (21:9) — and verifies every biome's `ArenaBounds.outerWidth >= 680` and `outerHeight >= 420` covers the full 21:9 camera with zero void!
- Asserts `TaegeukGame` initializes cleanly in `testMode`, starts in Dojang, transitions into Room 1 on `startNewRun()`, saves a valid room-boundary checkpoint via `StorageService`, and restores it cleanly on `continueSavedRun()`.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/game/taegeuk_game_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement `audio_service.dart`, all 4 Flame visual components, and `taegeuk_game.dart`**

Key implementation details pinned by spec:
- Render every sprite/tile with `Paint()..filterQuality = FilterQuality.none..isAntiAlias = false`.
- Use Flame component `priority = position.y.round()` for crisp 2.5D Y-sorting of fighter, enemies, pillars, lanterns, totems, and training dummy.
- Render dynamic Belt color overlay (`hero_belt_overlay.png` tinted with `meta.beltRank.beltColor` via `BlendMode.modulate`) on top of `hero_sheet.png` so upgrading belts visually updates the fighter immediately!
- Render Dojang interactive zones (*Boneco de Treino* with live combo/DPS readout, *Altar de Faixas*, *Quadro de Recordes*, *Portal Taegeuk*) with contextual floating PT-BR prompt (`[INTERAGIR] Altar de Faixas`) when nearby.
- Implement hitstop (`30ms`/`55ms`/`75ms`), Perfect Dodge slow-mo (`0.08s` at `0.25x`), directional micro-shake, smooth look-ahead camera clamped strictly within outer `680x420` artwork bounds, and ambient Korean biome particles (cherry petals in Hanok, drifting bamboo leaves/mist in Bamboo, glowing embers in Mountain Temple).

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/game/taegeuk_game_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/audio/ lib/game/ test/game/
git commit -m "feat: implement Flame 2.5D Y-sorted game world, Korean biome renderers, and audio service"
```

---

### Task 7: Pointer-Isolated Multi-Touch Controls, Safe-Area HUD, PT-BR Modals & `main.dart`

**Files:**
- Create: `lib/ui/controls_overlay.dart`
- Create: `lib/ui/hud_overlay.dart`
- Create: `lib/ui/title_overlay.dart`
- Create: `lib/ui/boon_modal.dart`
- Create: `lib/ui/dojang_modals.dart`
- Modify: `lib/main.dart`
- Test: `test/ui/controls_overlay_test.dart`
- Test: `test/ui/modals_flow_test.dart`

**Interfaces:**
- Consumes: `TaegeukGame`, `HudSnapshot`, `GameOverlayState`, `BoonOffer`, `MetaProgress`, `RunState`, `GameConstants`.
- Produces:
  - `ControlsOverlay`: `Listener`-driven multi-touch widget:
    - Left ~48% area tracks one active `int? _stickPointerId`; anchors origin where thumb touches (clamped to safe area), **drag-recenters** origin smoothly whenever finger moves beyond `52.0` logical px (`52dp`) so 180° reversals are instantaneous, outputs normalized `Vector2` to `game.setMoveVector`.
    - Right thumb-arc buttons (`Chute` large primary with hold-to-chain, `Dash` with charge pips, `Especial` with radial cooldown sweep, `Ki` with charge dots, pulsing `Fúria Taegeuk` at 100%, contextual `Interagir` button in Dojang/Shop) each handle their own `Listener` pointer IDs completely independent of `_stickPointerId`.
  - `HudOverlay`: Top-left HP + Shield bar + Belt badge (colored strip + PT-BR name) + Fury bar + Revive icons; Top-right Room counter (`Sala X/9 · Pátio Hanok` or `Dojang`), *Won*, *Insígnias*, Pause icon; Boss HP banner (`Guarda Real de Lança` / `Grão-Mestre Baekho`); Dojang live Training Dummy DPS/Combo counter; safe-area padded.
  - `TitleOverlay`: Korean-styled title banner **TAEGEUK STRIKE**, **"Continuar Run (Sala X/9)"** + **"Abandonar Run"** when a saved run exists, and **"Entrar no Dojang"**.
  - `BoonModal`: 3-card Hades-style Boon picker (Trigram symbol/color, rarity border, slot badge or *"Substituir [Atual]"* / *"Aprimorar (+1 Nível)"*, PT-BR description) and *Pergaminho de Técnica* 3-card upgrade view.
  - `DojangModals`: **Altar de Faixas** (5 upgrade tracks, costs, belt rank meter, live color preview), **Quadro de Recordes**, **Botequim de Chá (Mercador)**, **Menu de Pausa** (active Boon build list + SFX/Music/Haptics toggles + Continuar / Reiniciar Run / Voltar ao Dojang), and **Resumo da Run** (Vitória/Derrota stats + Insígnias ganhas).
  - `main.dart`: Locks `DeviceOrientation.landscapeLeft` / `landscapeRight`, enables `SystemUiMode.immersiveSticky`, registers `WidgetsBindingObserver` calling `game.onAppPaused()` on `AppLifecycleState.paused`/`inactive`, mounts `GameWidget` with all overlays.

- [ ] **Step 1: Write failing widget tests for Multi-Touch Isolation & Modal Flows (including Review Focus #1)**

Create:
- `test/ui/controls_overlay_test.dart`:
  - **Review Focus #1:** uses `tester.startGesture` with two independent pointers simultaneously — pointer 1 touches left half and drags right (`stick.x > 0.8`), then pointer 2 presses & releases `Chute` and `Dash` buttons on right side while pointer 1 stays held; asserts `kickPressed` and `dashPressed` fire while `stick.x` NEVER drops to `0` or resets!
  - Also asserts **drag-recentering**: dragging pointer 1 `120dp` right (past `52dp` max radius) and then pulling `40dp` back left reverses `stick.x` to negative (`< -0.5`) immediately instead of staying positive!
- `test/ui/modals_flow_test.dart`:
  - Asserts `BoonModal` renders 3 PT-BR cards (showing Trigram symbol, slot badge, rarity) and invoking tap triggers `onSelect`.
  - Asserts `AltarModal` buys *Passo Duplo*, deducts *Insígnias*, and visually updates Belt label from `Faixa Branca` to `Faixa Amarela`.
  - Asserts `TitleOverlay` displays `"Continuar Run (Sala 4/9)"` when `hasSavedRun == true` and hides it when `false`.

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/ui/`
Expected: FAIL.

- [ ] **Step 3: Implement `controls_overlay.dart`, `hud_overlay.dart`, `title_overlay.dart`, `boon_modal.dart`, `dojang_modals.dart`, and `lib/main.dart`**

Style all overlays cohesively with the Korean *Taegeuk* & *Obangsaek* theme (ink-black translucent lacquer cards `#E6141824`, crisp gold/crimson/royal-blue pixel-inspired borders, bold legible typography, zero clutter during combat).

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/ui/`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/ui/ lib/main.dart test/ui/
git commit -m "feat: add multi-touch floating controls, safe-area HUD, PT-BR modals, and app shell"
```

---

### Task 8: Full Verification, Visual Playtest Check & Android APK Build

**Files:**
- Verify: entire `/home/antigravity/taekwondo_roguelite` repository
- Build Output: `build/app/outputs/flutter-apk/app-release.apk` (and debug APK if needed)

**Interfaces:**
- Consumes: All previous tasks.
- Produces: Verified passing test suite, zero `flutter analyze` issues, visual inspection of live rendered game (via Flutter web build + browser screenshot check), and a verified installable Android `.apk` with confirmed manifest settings and bundled assets.

- [ ] **Step 1: Run full static analysis and complete test suite**

Run:
```bash
flutter analyze
flutter test
```
Expected: `No issues found!` and 100% of tests PASS across `test/assets_integrity_test.dart`, `test/models/`, `test/services/`, `test/simulation/`, `test/game/`, and `test/ui/`.

- [ ] **Step 2: Build Android release APK and verify APK integrity**

Run:
```bash
flutter build apk --release
ls -lh build/app/outputs/flutter-apk/app-release.apk
unzip -l build/app/outputs/flutter-apk/app-release.apk | grep -E "assets/images/|assets/audio/|AndroidManifest.xml"
```
Expected: `✓ Built build/app/outputs/flutter-apk/app-release.apk`, non-zero APK size, and all pixel-art spritesheets + retro WAV audio files verified inside the packaged APK.

- [ ] **Step 3: Visual smoke verification via Flutter Web build**

Build `flutter build web --release`, briefly serve `build/web` locally (with `IsDaemon: true`), use the `browser` subagent to open the live rendered app in landscape (`900x450`), verify the Title screen, enter the Dojang, verify sharp pixel-art rendering, HUD layout, and movement/kick controls with zero console errors, then stop the local server cleanly.

- [ ] **Step 4: Final clean commit & delivery summary**

Ensure `git status` is clean (commit any fixes discovered during verification), report exact test counts, APK file path and size, and ask the user if they'd like the project + APK pushed to a GitHub repository/release so they can download it straight onto their Android phone!
