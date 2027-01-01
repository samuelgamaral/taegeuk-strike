import 'package:flame/extensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:taegeuk_strike/game/taegeuk_game.dart';
import 'package:taegeuk_strike/models/belt_and_meta.dart';
import 'package:taegeuk_strike/services/storage_service.dart';
import 'package:taegeuk_strike/ui/controls_overlay.dart';

class _SpyTaegeukGame extends TaegeukGame {
  _SpyTaegeukGame({required super.storage}) : super(testMode: true, seed: 1);

  final List<Vector2> moveHistory = [];
  Vector2 lastStick = Vector2.zero();
  final List<bool> kickHeldHistory = [];
  int kickPressedCount = 0;
  int dashPressedCount = 0;
  int specialPressedCount = 0;
  int kiPressedCount = 0;
  int furyPressedCount = 0;
  int interactPressedCount = 0;

  @override
  void setMoveVector(Vector2 stick) {
    final copy = stick.clone();
    lastStick = copy;
    moveHistory.add(copy);
  }

  @override
  void setKickHeld(bool held) {
    kickHeldHistory.add(held);
  }

  @override
  void pressKick() {
    kickPressedCount++;
  }

  @override
  void pressDash() {
    dashPressedCount++;
  }

  @override
  void pressSpecial() {
    specialPressedCount++;
  }

  @override
  void pressKi() {
    kiPressedCount++;
  }

  @override
  void pressFury() {
    furyPressedCount++;
  }

  @override
  void pressInteract() {
    interactPressedCount++;
  }
}

Future<_SpyTaegeukGame> _createSpyGame() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return _SpyTaegeukGame(storage: StorageService(prefs));
}

Widget _wrapControls({required TaegeukGame game, required HudSnapshot hud}) {
  return MaterialApp(
    home: Scaffold(
      body: SizedBox.expand(
        child: ControlsOverlay(game: game, hud: hud),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ControlsOverlay multi-touch isolation & drag-recentering', () {
    testWidgets(
      'Review Focus #1: Chute & Dash taps never interrupt held left joystick',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 360));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final game = await _createSpyGame();
        final hud = HudSnapshot.initial(MetaProgress.initial());

        await tester.pumpWidget(_wrapControls(game: game, hud: hud));
        await tester.pump();

        // Pointer 1 holds left joystick and drags right past > 0.8 deflection.
        final stickGesture = await tester.startGesture(
          const Offset(120, 220),
          pointer: 1,
        );
        await tester.pump();
        await stickGesture.moveBy(const Offset(50, 0));
        await tester.pump();

        expect(game.lastStick.x, greaterThan(0.8));
        game.moveHistory.clear();

        // Pointer 2 taps & releases Chute while pointer 1 stays held.
        final kickCenter = tester.getCenter(find.byKey(const Key('btn_kick')));
        final kickGesture = await tester.startGesture(kickCenter, pointer: 2);
        await tester.pump();
        expect(game.kickPressedCount, 1);
        expect(game.kickHeldHistory.last, isTrue);
        await kickGesture.up();
        await tester.pump();
        expect(game.kickHeldHistory.last, isFalse);

        // Pointer 3 taps & releases Dash while pointer 1 stays held.
        final dashCenter = tester.getCenter(find.byKey(const Key('btn_dash')));
        final dashGesture = await tester.startGesture(dashCenter, pointer: 3);
        await tester.pump();
        expect(game.dashPressedCount, 1);
        await dashGesture.up();
        await tester.pump();

        // Stick must NEVER drop to zero or reset while pointer 1 is held.
        expect(game.lastStick.x, greaterThan(0.8));
        for (final sample in game.moveHistory) {
          expect(sample.x, greaterThan(0.8));
        }

        // Releasing pointer 1 zeroes stick cleanly.
        await stickGesture.up();
        await tester.pump();
        expect(game.lastStick.x, closeTo(0.0, 0.001));
        expect(game.lastStick.y, closeTo(0.0, 0.001));
      },
    );

    testWidgets(
      'drag-recentering flips stick.x < -0.5 immediately on 40dp pullback after 120dp drag',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 360));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final game = await _createSpyGame();
        final hud = HudSnapshot.initial(MetaProgress.initial());

        await tester.pumpWidget(_wrapControls(game: game, hud: hud));
        await tester.pump();

        final stickGesture = await tester.startGesture(
          const Offset(100, 220),
          pointer: 10,
        );
        await tester.pump();

        // Drag 120dp right (far past 52dp radius).
        await stickGesture.moveBy(const Offset(120, 0));
        await tester.pump();
        expect(game.lastStick.x, greaterThan(0.9));

        // Pull 40dp back left -> immediate negative reversal (< -0.5).
        await stickGesture.moveBy(const Offset(-40, 0));
        await tester.pump();
        expect(game.lastStick.x, lessThan(-0.5));

        await stickGesture.up();
        await tester.pump();
      },
    );

    testWidgets(
      'drag-recentering also reverses smoothly across small incremental steps',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 360));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final game = await _createSpyGame();
        final hud = HudSnapshot.initial(MetaProgress.initial());

        await tester.pumpWidget(_wrapControls(game: game, hud: hud));
        await tester.pump();

        final stickGesture = await tester.startGesture(
          const Offset(100, 220),
          pointer: 11,
        );
        await tester.pump();

        for (var i = 0; i < 12; i++) {
          await stickGesture.moveBy(const Offset(10, 0));
        }
        await tester.pump();
        expect(game.lastStick.x, greaterThan(0.9));

        for (var i = 0; i < 4; i++) {
          await stickGesture.moveBy(const Offset(-10, 0));
        }
        await tester.pump();
        expect(game.lastStick.x, lessThan(-0.5));

        await stickGesture.up();
        await tester.pump();
      },
    );

    testWidgets(
      'contextual Interagir & pulsing Fúria buttons trigger independently and dispose resets inputs',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 360));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final game = await _createSpyGame();
        final baseMeta = MetaProgress.initial();

        // Without fury 100 or interact prompt, those buttons are absent.
        await tester.pumpWidget(
          _wrapControls(game: game, hud: HudSnapshot.initial(baseMeta)),
        );
        await tester.pump();
        expect(find.byKey(const Key('btn_interact')), findsNothing);
        expect(find.byKey(const Key('btn_fury')), findsNothing);

        final activeHud = HudSnapshot(
          inDojang: true,
          hasSavedRun: false,
          hp: 100,
          maxHp: 100,
          shield: 0,
          revivesLeft: 0,
          dashCharges: 1,
          maxDashCharges: 2,
          dashRechargeProgress: 0.4,
          kiCharges: 2,
          maxKiCharges: 2,
          kiRechargeProgress: 0.0,
          specialCooldown: 0.0,
          specialCooldownDuration: 2.2,
          furyGauge: 100.0,
          isCounterReady: true,
          roomIndex: 0,
          totalRooms: 9,
          actNumber: 0,
          biome: HudSnapshot.initial(baseMeta).biome,
          roomType: HudSnapshot.initial(baseMeta).roomType,
          roomCleared: true,
          won: 0,
          pendingInsignias: 0,
          totalInsignias: 0,
          beltRank: BeltRank.white,
          totalUpgradeRanks: 0,
          interactPrompt: 'Abrir Altar',
          interactZone: DojangZone.altar,
          meta: baseMeta,
          elapsedSeconds: 0.0,
          enemiesRemaining: 0,
          isPaused: false,
          sfxEnabled: true,
          musicEnabled: true,
          hapticsEnabled: true,
        );

        await tester.pumpWidget(_wrapControls(game: game, hud: activeHud));
        await tester.pump();

        expect(find.byKey(const Key('btn_interact')), findsOneWidget);
        expect(find.byKey(const Key('btn_fury')), findsOneWidget);

        final stick = await tester.startGesture(
          const Offset(110, 220),
          pointer: 20,
        );
        await stick.moveBy(const Offset(48, 0));
        final kick = await tester.startGesture(
          tester.getCenter(find.byKey(const Key('btn_kick'))),
          pointer: 21,
        );
        await tester.pump();

        final interact = await tester.startGesture(
          tester.getCenter(find.byKey(const Key('btn_interact'))),
          pointer: 22,
        );
        await interact.up();
        final fury = await tester.startGesture(
          tester.getCenter(find.byKey(const Key('btn_fury'))),
          pointer: 23,
        );
        await fury.up();
        final special = await tester.startGesture(
          tester.getCenter(find.byKey(const Key('btn_special'))),
          pointer: 24,
        );
        await special.up();
        final ki = await tester.startGesture(
          tester.getCenter(find.byKey(const Key('btn_ki'))),
          pointer: 25,
        );
        await ki.up();
        await tester.pump();

        expect(game.interactPressedCount, 1);
        expect(game.furyPressedCount, 1);
        expect(game.specialPressedCount, 1);
        expect(game.kiPressedCount, 1);
        expect(game.lastStick.x, greaterThan(0.8));

        // Unmounting mid-hold must zero stick and release kickHeld.
        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        expect(game.lastStick.x, closeTo(0.0, 0.001));
        expect(game.lastStick.y, closeTo(0.0, 0.001));
        expect(game.kickHeldHistory.last, isFalse);

        // Clean up active test pointers cleanly.
        await kick.up();
        await stick.up();
      },
    );

    testWidgets(
      'conditional Fúria and Interagir clear stuck pointer IDs if unmounted while pressed',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 360));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final game = await _createSpyGame();
        final baseMeta = MetaProgress.initial();

        HudSnapshot makeHud({
          required double furyGauge,
          required String? interactPrompt,
        }) {
          return HudSnapshot(
            inDojang: true,
            hasSavedRun: false,
            hp: 100,
            maxHp: 100,
            shield: 0,
            revivesLeft: 0,
            dashCharges: 1,
            maxDashCharges: 1,
            dashRechargeProgress: 0.0,
            kiCharges: 2,
            maxKiCharges: 2,
            kiRechargeProgress: 0.0,
            specialCooldown: 0.0,
            specialCooldownDuration: 2.2,
            furyGauge: furyGauge,
            isCounterReady: false,
            roomIndex: 0,
            totalRooms: 9,
            actNumber: 0,
            biome: HudSnapshot.initial(baseMeta).biome,
            roomType: HudSnapshot.initial(baseMeta).roomType,
            roomCleared: true,
            won: 0,
            pendingInsignias: 0,
            totalInsignias: 0,
            beltRank: BeltRank.white,
            totalUpgradeRanks: 0,
            interactPrompt: interactPrompt,
            interactZone: interactPrompt != null ? DojangZone.altar : null,
            meta: baseMeta,
            elapsedSeconds: 0.0,
            enemiesRemaining: 0,
            isPaused: false,
            sfxEnabled: true,
            musicEnabled: true,
            hapticsEnabled: true,
          );
        }

        // Mount with both buttons visible.
        await tester.pumpWidget(
          _wrapControls(
            game: game,
            hud: makeHud(furyGauge: 100.0, interactPrompt: 'Abrir Altar'),
          ),
        );
        await tester.pump();

        // Press both without sending pointer up (simulating instant unmount on press).
        final furyA = await tester.startGesture(
          tester.getCenter(find.byKey(const Key('btn_fury'))),
          pointer: 30,
        );
        final interactA = await tester.startGesture(
          tester.getCenter(find.byKey(const Key('btn_interact'))),
          pointer: 31,
        );
        await tester.pump();
        expect(game.furyPressedCount, 1);
        expect(game.interactPressedCount, 1);

        // Drop furyGauge to 0 and clear interactPrompt -> unmounts both widgets.
        await tester.pumpWidget(
          _wrapControls(
            game: game,
            hud: makeHud(furyGauge: 0.0, interactPrompt: null),
          ),
        );
        await tester.pump();
        expect(find.byKey(const Key('btn_fury')), findsNothing);
        expect(find.byKey(const Key('btn_interact')), findsNothing);

        // Re-enable both buttons and tap with fresh pointers B.
        await tester.pumpWidget(
          _wrapControls(
            game: game,
            hud: makeHud(furyGauge: 100.0, interactPrompt: 'Abrir Altar'),
          ),
        );
        await tester.pump();

        final furyB = await tester.startGesture(
          tester.getCenter(find.byKey(const Key('btn_fury'))),
          pointer: 32,
        );
        await furyB.up();
        final interactB = await tester.startGesture(
          tester.getCenter(find.byKey(const Key('btn_interact'))),
          pointer: 33,
        );
        await interactB.up();
        await tester.pump();

        expect(game.furyPressedCount, 2);
        expect(game.interactPressedCount, 2);

        // Release stale pointers cleanly.
        await furyA.up();
        await interactA.up();
      },
    );

    testWidgets(
      'fast same-frame down+up and down+cancel never lock Chute or other action buttons',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 360));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final game = await _createSpyGame();
        final hud = HudSnapshot.initial(MetaProgress.initial());

        await tester.pumpWidget(_wrapControls(game: game, hud: hud));
        await tester.pump();

        // Same-frame fast tap on btn_kick (no pump between down and up).
        final kickCenter = tester.getCenter(find.byKey(const Key('btn_kick')));
        final kick1 = await tester.startGesture(kickCenter, pointer: 40);
        await kick1.up();
        expect(game.kickPressedCount, 1);
        expect(game.kickHeldHistory.last, isFalse);

        await tester.pump();
        final kick2 = await tester.startGesture(kickCenter, pointer: 41);
        await kick2.up();
        expect(game.kickPressedCount, 2);
        expect(game.kickHeldHistory.last, isFalse);

        // Same-frame cancel on btn_kick.
        final kick3 = await tester.startGesture(kickCenter, pointer: 42);
        await kick3.cancel();
        expect(game.kickPressedCount, 3);
        expect(game.kickHeldHistory.last, isFalse);

        await tester.pump();
        final kick4 = await tester.startGesture(kickCenter, pointer: 43);
        await kick4.up();
        expect(game.kickPressedCount, 4);
        expect(game.kickHeldHistory.last, isFalse);

        // Same-frame fast taps on btn_dash, btn_special, btn_ki.
        final dashCenter = tester.getCenter(find.byKey(const Key('btn_dash')));
        final dash1 = await tester.startGesture(dashCenter, pointer: 44);
        await dash1.up();
        await tester.pump();
        final dash2 = await tester.startGesture(dashCenter, pointer: 45);
        await dash2.up();
        expect(game.dashPressedCount, 2);

        final specialCenter = tester.getCenter(
          find.byKey(const Key('btn_special')),
        );
        final special1 = await tester.startGesture(specialCenter, pointer: 46);
        await special1.up();
        await tester.pump();
        final special2 = await tester.startGesture(specialCenter, pointer: 47);
        await special2.up();
        expect(game.specialPressedCount, 2);

        final kiCenter = tester.getCenter(find.byKey(const Key('btn_ki')));
        final ki1 = await tester.startGesture(kiCenter, pointer: 48);
        await ki1.up();
        await tester.pump();
        final ki2 = await tester.startGesture(kiCenter, pointer: 49);
        await ki2.up();
        expect(game.kiPressedCount, 2);
      },
    );
  });
}
