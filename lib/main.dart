import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/constants.dart';
import 'game/taegeuk_game.dart';
import 'services/storage_service.dart';
import 'ui/boon_modal.dart';
import 'ui/controls_overlay.dart';
import 'ui/dojang_modals.dart';
import 'ui/hud_overlay.dart';
import 'ui/title_overlay.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  final prefs = await SharedPreferences.getInstance();
  final storage = StorageService(prefs);
  runApp(TaegeukStrikeApp(storage: storage));
}

class TaegeukStrikeApp extends StatelessWidget {
  const TaegeukStrikeApp({
    super.key,
    required this.storage,
  });

  final StorageService storage;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Taegeuk Strike',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: GameConstants.inkBlack,
        colorScheme: ColorScheme.fromSeed(
          seedColor: GameConstants.taegeukCrimson,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: GameShell(storage: storage),
    );
  }
}

class GameShell extends StatefulWidget {
  const GameShell({
    super.key,
    required this.storage,
  });

  final StorageService storage;

  @override
  State<GameShell> createState() => _GameShellState();
}

class _GameShellState extends State<GameShell> with WidgetsBindingObserver {
  late final TaegeukGame _game;
  bool _recordsOpenedFromTitle = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _game = TaegeukGame(storage: widget.storage);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        _game.onAppPaused();
      case AppLifecycleState.resumed:
        _game.onAppResumed();
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GameConstants.inkBlack,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GameWidget<TaegeukGame>(game: _game),
          ValueListenableBuilder<GameOverlayState>(
            valueListenable: _game.overlayNotifier,
            builder: (context, overlay, _) {
              return ValueListenableBuilder<HudSnapshot>(
                valueListenable: _game.hudNotifier,
                builder: (context, hud, _) {
                  switch (overlay) {
                    case GameOverlayState.title:
                      return TitleOverlay(
                        hasSavedRun: hud.hasSavedRun,
                        savedRunRoomIndex: hud.savedRunRoomIndex,
                        totalRooms: hud.totalRooms,
                        sfxEnabled: hud.sfxEnabled,
                        onEnterDojang: () {
                          _recordsOpenedFromTitle = false;
                          _game.enterDojang();
                        },
                        onContinueRun: () {
                          _recordsOpenedFromTitle = false;
                          _game.continueSavedRun();
                        },
                        onAbandonRun: () {
                          _game.abandonSavedRun();
                        },
                        onOpenRecords: () {
                          _recordsOpenedFromTitle = true;
                          _game.openOverlay(GameOverlayState.records);
                        },
                        onToggleAudio: () {
                          final next = !hud.sfxEnabled;
                          _game.updateSettings(sfx: next, music: next);
                        },
                      );

                    case GameOverlayState.playing:
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          ControlsOverlay(game: _game, hud: hud),
                          HudOverlay(hud: hud, onPause: _game.togglePause),
                        ],
                      );

                    case GameOverlayState.boonPicker:
                      return BoonModal(
                        trigram: hud.pendingBoonTrigram,
                        offers: hud.pendingBoonOffers,
                        onSelect: _game.selectBoonOffer,
                      );

                    case GameOverlayState.scrollUpgrade:
                      return ScrollUpgradeModal(
                        ownedBoons: hud.boons,
                        onSelectBoon: _game.upgradeBoonById,
                        onClose: _game.closeOverlay,
                      );

                    case GameOverlayState.altar:
                      return AltarModal(
                        meta: hud.meta,
                        onBuyUpgrade: _game.buyAltarUpgrade,
                        onClose: _game.closeOverlay,
                      );

                    case GameOverlayState.records:
                      return RecordsModal(
                        meta: hud.meta,
                        onClose: () {
                          if (_recordsOpenedFromTitle) {
                            _recordsOpenedFromTitle = false;
                            _game.returnToTitle();
                          } else {
                            _game.closeOverlay();
                          }
                        },
                      );

                    case GameOverlayState.merchant:
                      return MerchantModal(
                        items: hud.shopItems,
                        won: hud.won,
                        boons: hud.boons,
                        onBuyItem: _game.buyShopItem,
                        onClose: _game.closeOverlay,
                      );

                    case GameOverlayState.pause:
                      return PauseModal(
                        hud: hud,
                        onResume: _game.resumeFromPause,
                        onRestartRun: () => _game.startNewRun(),
                        onReturnToDojang: _game.enterDojang,
                        onUpdateSettings: _game.updateSettings,
                      );

                    case GameOverlayState.runSummary:
                      final summary = hud.lastRunSummary;
                      if (summary == null) {
                        return const SizedBox.shrink();
                      }
                      return RunSummaryModal(
                        summary: summary,
                        onReturnToDojang: _game.enterDojang,
                        onNewRun: () => _game.startNewRun(),
                      );
                  }
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
