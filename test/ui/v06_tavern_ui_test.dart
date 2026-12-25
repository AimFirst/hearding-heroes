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

  testWidgets('TopHudBar shows 2/4 and recruitment readiness dot when affordable',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    engine.treasuryGold = 500;
    final TownViewModel vm = TownViewModel(engine);

    await tester.pumpWidget(buildHarness(vm));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('2/4 • 0 Rest'), findsOneWidget);
    expect(find.byKey(const Key('hud_heroes_recruit_dot')), findsOneWidget);

    // Hide dot when treasury cannot afford any visitor.
    engine.treasuryGold = 0;
    vm.toggleSettings();
    vm.closeSettings();
    await tester.pump();
    expect(find.byKey(const Key('hud_heroes_recruit_dot')), findsNothing);
  });

  testWidgets('Hero Roster Recruit button opens Inn Tavern Board with Pin, Refresh, Hire',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    engine.treasuryGold = 500;
    final TownViewModel vm = TownViewModel(engine);

    await tester.pumpWidget(buildHarness(vm));
    await tester.pump();

    vm.openHeroRoster();
    await tester.pumpAndSettle();

    expect(find.text('Recruit (2 Open)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('roster_recruit_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('tavern_visitors_section')), findsOneWidget);
    expect(find.text('Tavern Visitors'), findsOneWidget);

    final TavernVisitor first = engine.tavernRecruitment.visitors.first;
    await tester.tap(find.byKey(Key('tavern_pin_${first.id}')));
    await tester.pump();
    expect(find.text('Pinned ★'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tavern_refresh_button')));
    await tester.pump();
    expect(engine.tavernRecruitment.manualRefreshCount, equals(1));
    expect(find.text('Refresh (38g)'), findsOneWidget);

    await tester.tap(find.byKey(Key('tavern_hire_${first.id}')));
    await tester.pumpAndSettle();
    expect(engine.heroes.length, equals(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Hero Sheet enforces two-tap inline confirmation for Cozy Retirement',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final TownViewModel vm = TownViewModel(engine);

    await tester.pumpWidget(buildHarness(vm));
    await tester.pump();

    final String heroId = engine.heroes.last.id;
    vm.selectHero(heroId);
    await tester.pumpAndSettle();

    // First tap shows Cancel / Confirm Retire without retiring yet.
    expect(find.text('Retire to Countryside'), findsOneWidget);
    await tester.tap(find.byKey(const Key('hero_retire_button')));
    await tester.pump();
    expect(engine.heroes.length, equals(2));
    expect(find.byKey(const Key('hero_retire_cancel_button')), findsOneWidget);
    expect(find.byKey(const Key('hero_retire_confirm_button')), findsOneWidget);

    // Cancel aborts cleanly.
    await tester.tap(find.byKey(const Key('hero_retire_cancel_button')));
    await tester.pump();
    expect(engine.heroes.length, equals(2));
    expect(find.byKey(const Key('hero_retire_button')), findsOneWidget);

    // Second tap + Confirm Retire removes hero and returns to roster.
    await tester.tap(find.byKey(const Key('hero_retire_button')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('hero_retire_confirm_button')));
    await tester.pumpAndSettle();
    expect(engine.heroes.length, equals(1));
    expect(vm.selectionType, equals(SelectionType.heroRoster));

    // Remaining hero cannot retire.
    vm.selectHero(engine.heroes.first.id);
    await tester.pumpAndSettle();
    expect(find.text('Retire (Last hero in town)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Hero avatars render a single rounded-square rarity border',
      (WidgetTester tester) async {
    bool hasCircularBorderAncestor(Finder avatarFinder) {
      final Iterable<Container> ancestors = tester.widgetList<Container>(
        find.ancestor(of: avatarFinder, matching: find.byType(Container)),
      );
      return ancestors.any((Container container) {
        final Decoration? decoration = container.decoration;
        return decoration is BoxDecoration &&
            decoration.shape == BoxShape.circle &&
            decoration.border != null;
      });
    }

    void expectSingleRarityBorder(Finder avatarFinder, HeroRarity rarity) {
      expect(avatarFinder, findsOneWidget);
      expect(hasCircularBorderAncestor(avatarFinder), isFalse);
      final Container avatarContainer = tester.widget<Container>(
        find
            .descendant(of: avatarFinder, matching: find.byType(Container))
            .first,
      );
      final BoxDecoration decoration =
          avatarContainer.decoration! as BoxDecoration;
      expect(decoration.shape, equals(BoxShape.rectangle));
      expect(decoration.borderRadius, isNotNull);
      final Border border = decoration.border! as Border;
      expect(
        border.top.color,
        equals(AppColors.rarityColor(rarity).withValues(alpha: 0.85)),
      );
    }

    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    engine.treasuryGold = 500;
    final TownViewModel vm = TownViewModel(engine);

    await tester.pumpWidget(buildHarness(vm));
    await tester.pump();

    // 1. Tavern Visitors section
    vm.openHeroRoster();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('roster_recruit_button')));
    await tester.pumpAndSettle();
    final TavernVisitor visitor = engine.tavernRecruitment.visitors.first;
    final Finder visitorAvatar = find.descendant(
      of: find.byKey(Key('tavern_visitor_${visitor.id}')),
      matching: find.byType(EntityAvatar),
    );
    expectSingleRarityBorder(visitorAvatar, visitor.rarity);

    // 2. Hero Roster rows
    vm.openHeroRoster();
    await tester.pumpAndSettle();
    final Finder rosterAvatars = find.descendant(
      of: find.byType(ContextualDrawer),
      matching: find.byType(EntityAvatar),
    );
    expect(rosterAvatars, findsNWidgets(engine.heroes.length + 1));
    for (int i = 0; i < engine.heroes.length; i++) {
      final HeroEntity hero = engine.heroes[i];
      final Finder heroAvatar = rosterAvatars.at(i + 1);
      expect(hasCircularBorderAncestor(heroAvatar), isFalse);
      final Container avatarContainer = tester.widget<Container>(
        find
            .descendant(of: heroAvatar, matching: find.byType(Container))
            .first,
      );
      final BoxDecoration decoration =
          avatarContainer.decoration! as BoxDecoration;
      expect(decoration.shape, equals(BoxShape.rectangle));
      expect(decoration.borderRadius, isNotNull);
      final Border border = decoration.border! as Border;
      expect(
        border.top.color,
        equals(AppColors.rarityColor(hero.rarity).withValues(alpha: 0.85)),
      );
    }

    // 3. Hero Inspector header
    final HeroEntity inspectedHero = engine.heroes.first;
    vm.selectHero(inspectedHero.id);
    await tester.pumpAndSettle();
    final Finder inspectorAvatar = find
        .descendant(
          of: find.byType(DrawerHeaderBar),
          matching: find.byType(EntityAvatar),
        )
        .first;
    expectSingleRarityBorder(inspectorAvatar, inspectedHero.rarity);
    expect(tester.takeException(), isNull);
  });
}
