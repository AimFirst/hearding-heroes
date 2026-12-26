import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart' as dom;
import 'package:herding_heroes/game/game.dart';
import 'package:herding_heroes/state/town_view_model.dart';
import 'package:herding_heroes/ui/ui.dart';
import 'package:provider/provider.dart';

class _HangingAudioService implements GameAudioService {
  final Completer<void> _neverCompletes = Completer<void>();
  int initCalls = 0;
  int unlockCalls = 0;

  @override
  Future<void> init() {
    initCalls += 1;
    return _neverCompletes.future;
  }

  @override
  void unlockOnUserInteraction() {
    unlockCalls += 1;
  }

  @override
  void playEvent(dom.SimulationEvent event) {}

  @override
  void playUiClick() {}

  @override
  bool get isBgmMuted => false;

  @override
  bool get isSfxMuted => false;

  @override
  void setBgmMuted(bool muted) {}

  @override
  void setSfxMuted(bool muted) {}

  @override
  void dispose() {}
}

void main() {
  testWidgets(
    'HerdingHeroesGame mounts DioramaWorld even when audio init hangs and unlocks audio on tap',
    (WidgetTester tester) async {
      final dom.SimulationEngine engine =
          dom.SimulationEngine.createDefaultV04();
      final TownViewModel vm = TownViewModel(engine);
      final _HangingAudioService audio = _HangingAudioService();
      final HerdingHeroesGame game = HerdingHeroesGame(
        engine: engine,
        viewModel: vm,
        audioService: audio,
        assetRegistry: NoopGameAssetRegistry(),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<TownViewModel>.value(
          value: vm,
          child: WidgetsApp(
            color: const Color(0xFF11141B),
            home: PortraitGameScreen(game: game),
            pageRouteBuilder: <T>(
              RouteSettings settings,
              WidgetBuilder builder,
            ) {
              return PageRouteBuilder<T>(
                settings: settings,
                pageBuilder: (
                  BuildContext context,
                  Animation<double> animation,
                  Animation<double> secondaryAnimation,
                ) {
                  return builder(context);
                },
              );
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(audio.initCalls, 1);
      expect(game.world, isA<DioramaWorld>());
      expect(game.backgroundColor(), const Color(0xFF11141B));

      await tester.tapAt(tester.getCenter(find.byType(PortraitGameScreen)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(audio.unlockCalls, greaterThanOrEqualTo(1));
    },
  );

  testWidgets(
    'VfxFactory caps concurrent VFX including confetti and text VFX render/dispose cleanly',
    (WidgetTester tester) async {
      final World capWorld = World();
      final VfxFactory factory = VfxFactory(capWorld);

      // Emit a large batch of confetti-producing promotion events.
      final List<dom.SimulationEvent> events = <dom.SimulationEvent>[
        for (int i = 0; i < 60; i++)
          dom.SimulationEvent(
            type: dom.SimulationEventType.heroPromoted,
            position: dom.Vector2(50.0, 50.0),
            text: 'Promo $i',
          ),
      ];
      factory.emitForEvents(events);
      capWorld.update(0.0);
      final int cappedCount = capWorld.children.length;
      // Atomic single-event emission allows at most the final event's 3 VFX over 80.
      expect(cappedCount, inInclusiveRange(80, 82));

      // Subsequent batches while at cap add zero additional VFX components.
      factory.emitForEvents(events);
      capWorld.update(0.0);
      expect(capWorld.children.length, cappedCount);

      // Verify bounded saveLayer text VFX render across full lifetime, remove,
      // and execute onRemove() (disposing cached TextPainters).
      final World vfxWorld = World();
      final FlameGame hostGame = FlameGame(world: vfxWorld);
      await tester.pumpWidget(GameWidget<FlameGame>(game: hostGame));
      await tester.pump();

      final FloatingNumberComponent dmg = FloatingNumberComponent(
        position: Vector2.zero(),
        text: '42',
        color: const Color(0xFFFFFFFF),
      );
      final FloatingBarkComponent bark = FloatingBarkComponent(
        position: Vector2.zero(),
        text: 'Hello town!',
      );
      final LevelUpPillarComponent pillar = LevelUpPillarComponent(
        position: Vector2.zero(),
        level: 5,
      );

      await vfxWorld.addAll(<Component>[dmg, bark, pillar]);
      hostGame.update(0.0);
      hostGame.update(0.0);

      for (final double stepDt in <double>[0.05, 0.3, 0.5, 0.8, 0.6]) {
        final ui.PictureRecorder recorder = ui.PictureRecorder();
        final Canvas canvas = Canvas(recorder);
        if (dmg.isMounted) {
          dmg.render(canvas);
        }
        if (bark.isMounted) {
          bark.render(canvas);
        }
        if (pillar.isMounted) {
          pillar.render(canvas);
        }
        recorder.endRecording().dispose();
        hostGame.update(stepDt);
      }
      // Flush pending removal queue.
      hostGame.update(0.0);

      expect(vfxWorld.children, isEmpty);
      expect(dmg.isMounted, isFalse);
      expect(bark.isMounted, isFalse);
      expect(pillar.isMounted, isFalse);
    },
  );

  testWidgets(
    'Selected hero defaults to camera follow, cancels on pan, and follows portal in dungeons',
    (WidgetTester tester) async {
      final dom.SimulationEngine engine =
          dom.SimulationEngine.createDefaultV04();
      final TownViewModel vm = TownViewModel(engine);
      final HerdingHeroesGame game = HerdingHeroesGame(
        engine: engine,
        viewModel: vm,
        audioService: _HangingAudioService(),
        assetRegistry: NoopGameAssetRegistry(),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<TownViewModel>.value(
          value: vm,
          child: WidgetsApp(
            color: const Color(0xFF11141B),
            home: PortraitGameScreen(game: game),
            pageRouteBuilder: <T>(
              RouteSettings settings,
              WidgetBuilder builder,
            ) {
              return PageRouteBuilder<T>(
                settings: settings,
                pageBuilder: (
                  BuildContext context,
                  Animation<double> animation,
                  Animation<double> secondaryAnimation,
                ) {
                  return builder(context);
                },
              );
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final dom.HeroEntity hero = engine.heroes.first;
      engine.setTimeScale(0.0);
      hero.position = dom.Vector2(1700.0, 1500.0);
      vm.selectHero(hero.id);
      expect(vm.isFollowingSelectedHero, isTrue);

      for (int i = 0; i < 20; i++) {
        game.update(0.05);
      }
      final double trackedX1 = game.camera.viewfinder.position.x;
      expect(trackedX1, closeTo(1700.0, 5.0));

      // Moving the hero pulls the camera along automatically.
      hero.position = dom.Vector2(1950.0, 1500.0);
      for (int i = 0; i < 20; i++) {
        game.update(0.05);
      }
      expect(game.camera.viewfinder.position.x, closeTo(1950.0, 5.0));

      // Zooming keeps follow active.
      game.zoomByFactor(1.2);
      expect(vm.isFollowingSelectedHero, isTrue);

      // Inside dungeonCombat, camera tracks the dungeon portal world coordinates
      // rather than chamber-local coordinates.
      final dom.DungeonPortalState portal = engine.dungeonPortals.first;
      hero.state = dom.HeroState.dungeonCombat;
      hero.activeDungeonId = portal.config.id;
      hero.position = dom.Vector2(60.0, 120.0);
      for (int i = 0; i < 25; i++) {
        game.update(0.05);
      }
      expect(game.camera.viewfinder.position.x, closeTo(portal.position.x, 5.0));

      // Manual drag immediately cancels hero follow.
      final Offset dragStart = Offset(
        tester.getCenter(find.byType(PortraitGameScreen)).dx,
        tester.getTopLeft(find.byType(PortraitGameScreen)).dy + 220.0,
      );
      await tester.dragFrom(dragStart, const Offset(80, 0));
      await tester.pump(const Duration(milliseconds: 100));
      expect(vm.isFollowingSelectedHero, isFalse);
    },
  );

  test('Every registered monster sprite key exists on disk', () {
    final Iterable<String> monsterKeys = GameAssetRegistry.spriteKeys
        .where((String k) => k.startsWith('monsters/'));
    expect(monsterKeys.length, greaterThanOrEqualTo(11));
    for (final String key in monsterKeys) {
      expect(
        File('assets/sprites/$key').existsSync(),
        isTrue,
        reason: 'Missing monster sprite asset: assets/sprites/$key',
      );
    }
  });

  test('Every registered town building sprite key exists on disk', () {
    final Iterable<String> buildingKeys = GameAssetRegistry.spriteKeys.where(
      (String k) =>
          k.startsWith('buildings/') && k != 'buildings/rescue_cart.png',
    );
    expect(buildingKeys.length, greaterThanOrEqualTo(24));
    for (final String key in buildingKeys) {
      expect(
        File('assets/sprites/$key').existsSync(),
        isTrue,
        reason: 'Missing building sprite asset: assets/sprites/$key',
      );
    }
  });
}
