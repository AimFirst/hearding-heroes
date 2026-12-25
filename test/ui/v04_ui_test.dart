import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';
import 'package:herding_heroes/state/state.dart';
import 'package:herding_heroes/ui/ui.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets(
      'TopHudBar Crown Seals, RadialSkillTreeOverlay unlock, and Prestige Caravan flow work',
      (WidgetTester tester) async {
    final AccountMetaState meta = AccountMetaState(crownSeals: 80);
    final SimulationEngine engine =
        SimulationEngine.createDefaultV04(accountMeta: meta);
    engine.charterStarRank = 5;
    engine.activeTownGridSize = 24;
    engine.apexSovereignDefeated = true;
    final TownViewModel vm = TownViewModel(engine);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ChangeNotifierProvider<TownViewModel>.value(
          value: vm,
          child: SizedBox(
            width: 420,
            height: 760,
            child: Stack(
              children: <Widget>[
                const Positioned(top: 0, left: 0, right: 0, child: TopHudBar()),
                const Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: BottomActionDock(),
                ),
                const Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: ContextualDrawer(),
                ),
                Positioned.fill(
                  child: Consumer<TownViewModel>(
                    builder: (
                      BuildContext context,
                      TownViewModel model,
                      Widget? child,
                    ) {
                      if (!model.isSkillTreeOpen) {
                        return const SizedBox.shrink();
                      }
                      return const RadialSkillTreeOverlay();
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Verify Split HUD shows Crown Seals, Frontier/Biome badge, Skills & Prestige.
    expect(find.text('80♛'), findsOneWidget);
    expect(find.text('FR 1 • Sunlit Meadow'), findsOneWidget);
    expect(find.text('Skills'), findsOneWidget);
    expect(find.text('Prestige'), findsOneWidget);

    // Open Radial Skill Tree overlay & verify detail card + CustomPaint render.
    await tester.tap(find.text('Skills'));
    await tester.pumpAndSettle();
    expect(find.text('Royal Guild Skill Tree'), findsOneWidget);
    expect(find.text('Kingdom Standard'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(RadialSkillTreeOverlay),
        matching: find.byType(CustomPaint),
      ),
      findsOneWidget,
    );

    // Unlock C1_SEED_CAPITAL via ViewModel while overlay is open & verify live HUD/card update.
    expect(vm.unlockSkillNode('C1_SEED_CAPITAL'), isTrue);
    await tester.pump();
    expect(find.text('72♛'), findsWidgets);

    // Close Skill Tree overlay.
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Royal Guild Skill Tree'), findsNothing);

    // Open Prestige sheet, verify Pioneer Caravan & execute Found a New Charter.
    await tester.tap(find.text('Prestige'));
    await tester.pumpAndSettle();
    expect(find.text('Found a New Charter'), findsOneWidget);
    expect(
      find.textContaining('Sunlit Meadow → Autumn Highlands (FR 2)'),
      findsOneWidget,
    );

    final PrestigeSnapshot snap = vm.prestigeSnapshot;
    final String expectedBtn =
        'Found New Charter (+${snap.preview.totalProjectedSeals}♛)';
    await tester.tap(find.text(expectedBtn));
    await tester.pumpAndSettle();

    expect(engine.frontierRank, equals(2));
    expect(find.text('FR 2 • Autumn Highlands'), findsOneWidget);

    // Inspect migrated Pioneer hero and verify Pioneer Star is shown.
    vm.selectHero(engine.heroes.first.id);
    await tester.pumpAndSettle();
    expect(find.textContaining('★'), findsWidgets);
  });

  testWidgets('Split HUD renders cleanly without overflow on narrow 300px devices',
      (WidgetTester tester) async {
    final AccountMetaState meta = AccountMetaState(
      frontierRank: 2,
      crownSeals: 999,
    );
    final SimulationEngine engine =
        SimulationEngine.createDefaultV04(accountMeta: meta);
    engine.treasuryGold = 150000;
    engine.bossShards = 25;
    final TownViewModel vm = TownViewModel(engine);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ChangeNotifierProvider<TownViewModel>.value(
          value: vm,
          child: const SizedBox(
            width: 300,
            height: 600,
            child: Stack(
              children: <Widget>[
                Positioned(top: 0, left: 0, right: 0, child: TopHudBar()),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: BottomActionDock(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('1★'), findsOneWidget);
    expect(find.text('150k'), findsOneWidget);
    expect(find.text('25◆'), findsOneWidget);
    expect(find.text('999♛'), findsOneWidget);
    expect(find.text('2/4 • 0 Rest'), findsOneWidget);
    expect(find.text('FR 2 • Autumn Highlands'), findsOneWidget);
    expect(find.byKey(const Key('hud_build_badge')), findsNothing);
    expect(find.text('Build'), findsOneWidget);
    expect(find.text('Dungeons'), findsOneWidget);
    expect(find.text('Charter'), findsOneWidget);
    expect(find.text('Relics'), findsOneWidget);
    expect(find.text('Deeds'), findsOneWidget);
    expect(find.text('Skills'), findsOneWidget);
    expect(find.text('Prestige'), findsOneWidget);
  });

  testWidgets(
      'TopHudBar hides build badge and displays version footer inside Settings',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final TownViewModel vm = TownViewModel(engine);
    const AppBuildInfo buildInfo = AppBuildInfo(
      version: '0.5.0',
      buildNumber: '142',
    );

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ChangeNotifierProvider<TownViewModel>.value(
          value: vm,
          child: const SizedBox(
            width: 360,
            height: 640,
            child: Stack(
              children: <Widget>[
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: TopHudBar(buildInfo: buildInfo),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('hud_build_badge')), findsNothing);
    expect(find.text('v0.5.0+142'), findsNothing);

    await tester.tap(find.byKey(const Key('hud_settings_button')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('settings_build_version')), findsOneWidget);
    expect(find.text('Version 0.5.0 (Build 142)'), findsOneWidget);
  });

  testWidgets(
    'TopHudBar and BottomActionDock suppress default desktop RawScrollbar on macOS',
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    (WidgetTester tester) async {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      final TownViewModel vm = TownViewModel(engine);

      await tester.pumpWidget(
        ScrollConfiguration(
          behavior: const AppScrollBehavior(),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ChangeNotifierProvider<TownViewModel>.value(
              value: vm,
              child: const SizedBox(
                width: 360,
                height: 760,
                child: Stack(
                  children: <Widget>[
                    Positioned(top: 0, left: 0, right: 0, child: TopHudBar()),
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: BottomActionDock(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(RawScrollbar), findsNothing);
      expect(find.text('Charter'), findsOneWidget);
    },
  );
}
