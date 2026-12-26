import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/domain.dart';
import 'package:herding_heroes/state/state.dart';
import 'package:herding_heroes/ui/ui.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('Roster All/Parties tabs, crest cycle, and Hero squad selector work',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    final TownViewModel vm = TownViewModel(engine);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ChangeNotifierProvider<TownViewModel>.value(
          value: vm,
          child: const SizedBox(
            width: 420,
            height: 760,
            child: Stack(
              children: <Widget>[
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: ContextualDrawer(),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    vm.openHeroRoster();
    await tester.pump();

    final String h0 = engine.heroes[0].id;
    final String h1 = engine.heroes[1].id;

    // Cycle hero 0 party from Solo -> P1 via inline crest pill.
    await tester.tap(find.byKey(ValueKey<String>('roster_party_btn_$h0')));
    await tester.pump();
    expect(engine.heroes[0].partyId, equals(1));
    expect(find.text('P1'), findsWidgets);

    // Switch to Parties tab and add hero 1 to Party 1.
    await tester.tap(find.byKey(const Key('roster_tab_parties')));
    await tester.pump();
    expect(find.byKey(const Key('party_card_1')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey<String>('party_1_add_$h1')));
    await tester.pump();
    expect(engine.heroes[1].partyId, equals(1));

    // Remove hero 1 back to Solo.
    await tester.tap(find.byKey(ValueKey<String>('party_remove_$h1')));
    await tester.pump();
    expect(engine.heroes[1].partyId, isNull);

    // Hero inspection drawer inline Squad selector sets hero 1 to Party 3.
    vm.selectHero(h1);
    await tester.pump();
    expect(find.byKey(const Key('hero_party_selector')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('hero_party_opt_3')));
    await tester.pump();
    expect(engine.heroes[1].partyId, equals(3));
  });
}
