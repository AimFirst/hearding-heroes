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
                const Column(
                  children: <Widget>[
                    TopHudBar(),
                    Spacer(),
                    ContextualDrawer(),
                  ],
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

    // Verify HUD shows Crown Seals, Frontier/Biome badge, Skill Tree & Prestige ★.
    expect(find.text('80♛'), findsOneWidget);
    expect(find.text('FR 1 • Sunlit Meadow'), findsOneWidget);
    expect(find.text('Skill Tree'), findsOneWidget);
    expect(find.text('Prestige ★'), findsOneWidget);

    // Open Radial Skill Tree overlay & verify detail card + CustomPaint render.
    await tester.tap(find.text('Skill Tree'));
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
    await tester.tap(find.text('Prestige ★'));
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

  testWidgets('TopHudBar renders cleanly without overflow on narrow 300px devices',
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
            child: Column(
              children: <Widget>[
                TopHudBar(),
                Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('1★'), findsOneWidget);
    expect(find.text('150000g'), findsOneWidget);
    expect(find.text('25◆'), findsOneWidget);
    expect(find.text('999♛'), findsOneWidget);
    expect(find.text('4/4 • 0 Rest'), findsOneWidget);
    expect(find.text('FR 2 • Autumn Highlands'), findsOneWidget);
    expect(find.text('Skill Tree'), findsOneWidget);
    expect(find.text('Prestige'), findsOneWidget);
  });

  testWidgets(
    'TopHudBar suppresses default desktop RawScrollbar on macOS',
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    (WidgetTester tester) async {
      final SimulationEngine engine = SimulationEngine.createDefaultV04();
      final TownViewModel vm = TownViewModel(engine);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ChangeNotifierProvider<TownViewModel>.value(
            value: vm,
            child: const SizedBox(
              width: 360,
              height: 760,
              child: Column(
                children: <Widget>[
                  TopHudBar(),
                  Spacer(),
                ],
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
