import 'package:flame/game.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart' as dom;
import 'package:herding_heroes/game/asset_registry.dart';
import 'package:herding_heroes/game/audio_service.dart';
import 'package:herding_heroes/game/herding_heroes_game.dart';
import 'package:herding_heroes/state/state.dart';
import 'package:herding_heroes/ui/ui.dart';
import 'package:provider/provider.dart';

void main() {
  Future<(HerdingHeroesGame, TownViewModel, dom.SimulationEngine)>
      mountGameScreen(WidgetTester tester) async {
    final dom.SimulationEngine engine = dom.SimulationEngine.createDefaultV04();
    final TownViewModel vm = TownViewModel(engine);
    final HerdingHeroesGame game = HerdingHeroesGame(
      engine: engine,
      viewModel: vm,
      audioService: NoopGameAudioService(),
      assetRegistry: NoopGameAssetRegistry(),
    );

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ChangeNotifierProvider<TownViewModel>.value(
          value: vm,
          child: SizedBox(
            width: 450,
            height: 800,
            child: PortraitGameScreen(game: game),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(game.isMounted, isTrue);
    game.pauseEngine();
    return (game, vm, engine);
  }

  Future<void> unmountGameScreen(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  Future<void> sendScroll(
    WidgetTester tester,
    Offset position,
    Offset scrollDelta,
  ) async {
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: position,
        scrollDelta: scrollDelta,
        kind: PointerDeviceKind.mouse,
      ),
    );
    await tester.pump();
  }

  Future<void> sendScaleSignal(
    WidgetTester tester,
    Offset position,
    double scale,
  ) async {
    await tester.sendEventToBinding(
      PointerScaleEvent(
        position: position,
        scale: scale,
        kind: PointerDeviceKind.trackpad,
      ),
    );
    await tester.pump();
  }

  testWidgets('mouse wheel scroll zooms in, out, and ignores horizontal scroll',
      (WidgetTester tester) async {
    final (HerdingHeroesGame game, _, _) = await mountGameScreen(tester);
    final Offset center = tester.getCenter(find.byType(GameWidget<HerdingHeroesGame>));
    final double startZoom = game.camera.viewfinder.zoom;

    await sendScroll(tester, center, const Offset(0, -120));
    final double zoomedIn = game.camera.viewfinder.zoom;
    expect(zoomedIn, greaterThan(startZoom));

    await sendScroll(tester, center, const Offset(120, 0));
    expect(game.camera.viewfinder.zoom, closeTo(zoomedIn, 1e-6));

    await sendScroll(tester, center, const Offset(0, 120));
    expect(game.camera.viewfinder.zoom, lessThan(zoomedIn));
    expect(game.camera.viewfinder.zoom, closeTo(startZoom, 1e-4));

    await unmountGameScreen(tester);
  });

  testWidgets('cursor-anchored scroll zoom keeps world point under pointer',
      (WidgetTester tester) async {
    final (HerdingHeroesGame game, _, _) = await mountGameScreen(tester);
    final Rect gameRect =
        tester.getRect(find.byType(GameWidget<HerdingHeroesGame>));
    final Offset globalPoint = gameRect.center + const Offset(80, -60);
    final Offset localOffset = globalPoint - gameRect.topLeft;
    final Vector2 localVec = Vector2(localOffset.dx, localOffset.dy);

    final Vector2 worldBefore = game.camera.globalToLocal(localVec);
    await sendScroll(tester, globalPoint, const Offset(0, -120));
    final Vector2 worldAfter = game.camera.globalToLocal(localVec);

    expect((worldAfter - worldBefore).length, lessThan(0.5));

    await unmountGameScreen(tester);
  });

  testWidgets('scroll zoom clamps to minZoom, maxZoom, and camera bounds',
      (WidgetTester tester) async {
    final (HerdingHeroesGame game, _, dom.SimulationEngine engine) =
        await mountGameScreen(tester);
    final dom.WorldConfig w = engine.config.world;
    final Offset center =
        tester.getCenter(find.byType(GameWidget<HerdingHeroesGame>));

    for (int i = 0; i < 20; i++) {
      await sendScroll(tester, center, const Offset(0, -300));
    }
    expect(game.camera.viewfinder.zoom, closeTo(w.maxZoom, 1e-6));
    expect(game.camera.viewfinder.position.x, inInclusiveRange(80.0, w.width - 80.0));
    expect(game.camera.viewfinder.position.y, inInclusiveRange(80.0, w.height - 80.0));

    for (int i = 0; i < 30; i++) {
      await sendScroll(tester, center, const Offset(0, 300));
    }
    expect(game.camera.viewfinder.zoom, closeTo(w.minZoom, 1e-6));
    expect(game.camera.viewfinder.position.x, inInclusiveRange(80.0, w.width - 80.0));
    expect(game.camera.viewfinder.position.y, inInclusiveRange(80.0, w.height - 80.0));

    await unmountGameScreen(tester);
  });

  testWidgets('trackpad two-finger scroll zooms in and out',
      (WidgetTester tester) async {
    final (HerdingHeroesGame game, _, _) = await mountGameScreen(tester);
    final Offset center =
        tester.getCenter(find.byType(GameWidget<HerdingHeroesGame>));
    final double startZoom = game.camera.viewfinder.zoom;

    await tester.sendEventToBinding(
      PointerPanZoomStartEvent(pointer: 10, position: center),
    );
    await tester.sendEventToBinding(
      PointerPanZoomUpdateEvent(
        pointer: 10,
        position: center,
        pan: const Offset(0, -100),
        panDelta: const Offset(0, -100),
      ),
    );
    await tester.pump();
    final double zoomedIn = game.camera.viewfinder.zoom;
    expect(zoomedIn, greaterThan(startZoom));

    await tester.sendEventToBinding(
      PointerPanZoomUpdateEvent(
        pointer: 10,
        position: center,
        pan: Offset.zero,
        panDelta: const Offset(0, 100),
      ),
    );
    await tester.sendEventToBinding(
      PointerPanZoomEndEvent(pointer: 10, position: center),
    );
    await tester.pump();
    expect(game.camera.viewfinder.zoom, lessThan(zoomedIn));
    expect(game.camera.viewfinder.zoom, closeTo(startZoom, 1e-4));

    await unmountGameScreen(tester);
  });

  testWidgets('trackpad pinch applies cumulative scale proportionally',
      (WidgetTester tester) async {
    final (HerdingHeroesGame game, _, _) = await mountGameScreen(tester);
    final Offset center =
        tester.getCenter(find.byType(GameWidget<HerdingHeroesGame>));
    final double startZoom = game.camera.viewfinder.zoom;

    await tester.sendEventToBinding(
      PointerPanZoomStartEvent(pointer: 20, position: center),
    );
    await tester.sendEventToBinding(
      PointerPanZoomUpdateEvent(
        pointer: 20,
        position: center,
        scale: 1.2,
      ),
    );
    await tester.sendEventToBinding(
      PointerPanZoomUpdateEvent(
        pointer: 20,
        position: center,
        scale: 1.44,
      ),
    );
    await tester.sendEventToBinding(
      PointerPanZoomEndEvent(pointer: 20, position: center),
    );
    await tester.pump();
    expect(game.camera.viewfinder.zoom, closeTo(startZoom * 1.44, 1e-4));

    final double afterPinchOut = game.camera.viewfinder.zoom;
    await tester.sendEventToBinding(
      PointerPanZoomStartEvent(pointer: 21, position: center),
    );
    await tester.sendEventToBinding(
      PointerPanZoomUpdateEvent(
        pointer: 21,
        position: center,
        scale: 0.8,
      ),
    );
    await tester.sendEventToBinding(
      PointerPanZoomEndEvent(pointer: 21, position: center),
    );
    await tester.pump();
    expect(game.camera.viewfinder.zoom, closeTo(afterPinchOut * 0.8, 1e-4));

    await unmountGameScreen(tester);
  });

  testWidgets('PointerScaleEvent zooms map in and out',
      (WidgetTester tester) async {
    final (HerdingHeroesGame game, _, _) = await mountGameScreen(tester);
    final Offset center =
        tester.getCenter(find.byType(GameWidget<HerdingHeroesGame>));
    final double startZoom = game.camera.viewfinder.zoom;

    await sendScaleSignal(tester, center, 1.25);
    expect(game.camera.viewfinder.zoom, closeTo(startZoom * 1.25, 1e-4));

    await sendScaleSignal(tester, center, 0.8);
    expect(game.camera.viewfinder.zoom, closeTo(startZoom, 1e-4));

    await unmountGameScreen(tester);
  });

  testWidgets('scrolling over open overlays does not zoom the map',
      (WidgetTester tester) async {
    final (HerdingHeroesGame game, TownViewModel vm, _) =
        await mountGameScreen(tester);
    final double startZoom = game.camera.viewfinder.zoom;

    vm.openBuildCatalog();
    await tester.pump();
    final Offset drawerCenter = tester.getCenter(find.byType(ContextualDrawer));
    await sendScroll(tester, drawerCenter, const Offset(0, -120));
    expect(game.camera.viewfinder.zoom, closeTo(startZoom, 1e-6));

    vm.clearSelection();
    vm.openSkillTree();
    await tester.pump();
    final Offset treeCenter =
        tester.getCenter(find.byType(RadialSkillTreeOverlay));
    await sendScroll(tester, treeCenter, const Offset(0, -120));
    expect(game.camera.viewfinder.zoom, closeTo(startZoom, 1e-6));

    await unmountGameScreen(tester);
  });

  testWidgets('invalid zoom inputs are safe no-ops',
      (WidgetTester tester) async {
    final (HerdingHeroesGame game, _, _) = await mountGameScreen(tester);
    final double startZoom = game.camera.viewfinder.zoom;

    game.zoomByScrollDelta(double.nan);
    game.zoomByScrollDelta(double.infinity);
    game.zoomByFactor(-1.0);
    game.zoomByFactor(0.0);
    game.zoomByFactor(double.nan);
    game.zoomTo(0.0);
    game.zoomTo(-0.5);
    game.zoomTo(double.infinity);

    expect(game.camera.viewfinder.zoom, closeTo(startZoom, 1e-6));

    await unmountGameScreen(tester);
  });
}
