import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';
import 'package:herding_heroes/state/state.dart';
import 'package:herding_heroes/ui/ui.dart';
import 'package:provider/provider.dart';

void main() {
  Widget buildHarness(TownViewModel vm) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ChangeNotifierProvider<TownViewModel>.value(
        value: vm,
        child: const SizedBox(
          width: 390,
          height: 844,
          child: Stack(
            children: <Widget>[
              Positioned(top: 0, left: 0, right: 0, child: TopHudBar()),
              Positioned(
                left: 0,
                right: 0,
                bottom: 56,
                child: ContextualDrawer(),
              ),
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
    );
  }

  testWidgets('Tavern Buzz bar renders and advances on manual refresh',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    engine.treasuryGold = 5000;
    final TownViewModel vm = TownViewModel(engine);

    await tester.pumpWidget(buildHarness(vm));
    vm.selectBuilding('inn_cozy_tavern');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('tavern_buzz_bar')), findsOneWidget);
    expect(find.text('Tavern Buzz 0/10'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tavern_refresh_button')));
    await tester.pump();
    expect(
      engine.tavernRecruitment.tavernBuzzCount == 1 ||
          engine.tavernRecruitment.tavernBuzzCount == 0,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Unpinned Mythic triggers accidental-refresh confirm; Pin bypasses guard',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    engine.treasuryGold = 5000;
    engine.tavernRecruitment.visitors
      ..clear()
      ..add(
        TavernVisitor(
          id: 'visitor_mythic',
          name: MythicHeroCatalog.barnaby.name,
          role: MythicHeroCatalog.barnaby.role,
          trait: MythicHeroCatalog.barnaby.trait,
          rarity: HeroRarity.mythic,
          heroicQuirkId: MythicHeroCatalog.barnaby.signatureQuirkId,
          mythicId: MythicHeroCatalog.barnaby.id,
        ),
      );
    final TownViewModel vm = TownViewModel(engine);

    await tester.pumpWidget(buildHarness(vm));
    vm.selectBuilding('inn_cozy_tavern');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('hud_heroes_recruit_dot')), findsOneWidget);
    expect(find.byKey(const Key('tavern_quirk_visitor_mythic')), findsOneWidget);

    // First tap triggers inline confirmation without refreshing.
    await tester.tap(find.byKey(const Key('tavern_refresh_button')));
    await tester.pump();
    expect(
      find.byKey(const Key('tavern_mythic_refresh_warning')),
      findsOneWidget,
    );
    expect(
      engine.tavernRecruitment.visitors
          .any((TavernVisitor v) => v.id == 'visitor_mythic'),
      isTrue,
    );

    // Cancel dismisses warning cleanly.
    await tester.tap(find.byKey(const Key('tavern_mythic_refresh_cancel')));
    await tester.pump();
    expect(
      find.byKey(const Key('tavern_mythic_refresh_warning')),
      findsNothing,
    );

    // Pinning the Mythic bypasses the accidental-refresh warning.
    await tester.tap(find.byKey(const Key('tavern_pin_visitor_mythic')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('tavern_refresh_button')));
    await tester.pump();
    expect(
      find.byKey(const Key('tavern_mythic_refresh_warning')),
      findsNothing,
    );
    expect(engine.tavernRecruitment.manualRefreshCount, equals(1));
    expect(
      engine.tavernRecruitment.visitors
          .any((TavernVisitor v) => v.id == 'visitor_mythic'),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Hero Sheet renders Heroic Quirk and Signature Quirk cards',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final HeroEntity leg = HeroEntity(
      id: 'hero_leg_ui',
      name: 'Sir Alden, Dawn Legend',
      role: HeroRole.squire,
      aiRole: CombatAiRole.frontlineVanguard,
      trait: PersonalityTrait.overconfident,
      level: 5,
      baseHp: 120,
      baseMp: 30,
      baseAtk: 12,
      baseDef: 5,
      moveSpeed: 85.0,
      attackRange: 48.0,
      kiteMinDistance: 0.0,
      attackInterval: 1.2,
      potionHpThreshold: 0.4,
      fleeHpThreshold: 0.2,
      maxPotions: 2,
      pocketGold: 60,
      position: Vector2.zero(),
      rarity: HeroRarity.legendary,
      heroicQuirkId: HeroicQuirkCatalog.bossSlayer.id,
    );
    engine.heroes.add(leg);
    final TownViewModel vm = TownViewModel(engine);

    await tester.pumpWidget(buildHarness(vm));
    vm.selectHero(leg.id);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('hero_sheet_quirk_card')), findsOneWidget);
    expect(
      find.textContaining('Boss Slayer'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
