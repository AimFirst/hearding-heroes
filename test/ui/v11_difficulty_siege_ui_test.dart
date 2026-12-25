import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';
import 'package:herding_heroes/state/state.dart';
import 'package:herding_heroes/ui/ui.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets(
      'Siege HUD pill, Siege Boss Rally button, Hero recovery tip & 4-quadrant Skill Tree render cleanly',
      (WidgetTester tester) async {
    final AccountMetaState meta = AccountMetaState(crownSeals: 200);
    final SimulationEngine engine =
        SimulationEngine.createDefaultV04(accountMeta: meta);
    final MonsterEntity boss = engine.frontierSiege.spawnSiegeNow(
      enemyStatMultiplier: 1.0,
      enemyRewardMultiplier: 1.0,
      world: engine.config.world,
      activeTownGridSize: engine.activeTownGridSize,
      monsters: engine.monsters,
      events: <SimulationEvent>[],
      gate: CardinalGate.south,
    );
    engine.frontierSiege.townRattledRemainingSec = 30.0;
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

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('hud_siege_status_pill')), findsOneWidget);
    expect(find.byKey(const Key('hud_town_rattled_tag')), findsOneWidget);

    // Tap Siege pill -> selects Siege Boss & shows auto-rally status (no manual button).
    await tester.tap(find.byKey(const Key('hud_siege_status_pill')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('monster_siege_boss_badge')), findsOneWidget);
    expect(find.byKey(const Key('siege_auto_rally_status')), findsOneWidget);
    expect(find.byKey(const Key('siege_rally_button')), findsNothing);

    // Heroes automatically rally on simulation tick without pressing any button.
    engine.tick(0.1);
    expect(
      engine.heroes.every((HeroEntity h) => h.targetMonsterId == boss.id),
      isTrue,
    );

    // Knocked-out hero sheet shows recovery tip.
    final HeroEntity squire = engine.heroes.first;
    squire.applyDamage(99999);
    vm.selectHero(squire.id);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hero_recovery_tip')), findsOneWidget);

    // Redesigned 4-quadrant Radial Skill Tree renders cleanly without exceptions.
    vm.clearSelection();
    vm.openSkillTree();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Royal Guild Skill Tree'), findsOneWidget);
    expect(find.textContaining('47 Constellation Nodes'), findsOneWidget);
  });
}
