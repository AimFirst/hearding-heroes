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

  testWidgets('Deeds HUD pill opens Royal Deeds sheet, switches tabs & claims milestone',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    engine.accountMeta.royalDeeds.setMax('deed_dungeons_cleared', 150);
    final TownViewModel vm = TownViewModel(engine);

    await tester.pumpWidget(buildHarness(vm));
    await tester.pump();

    expect(find.byKey(const Key('hud_deeds_button')), findsOneWidget);
    expect(find.text('★ Deeds 5/80'), findsOneWidget);

    await tester.tap(find.byKey(const Key('hud_deeds_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('royal_deeds_sheet')), findsOneWidget);
    expect(find.byKey(const Key('deed_claim_deed_ms_5')), findsOneWidget);

    // Switch through all 4 category tabs.
    await tester.tap(find.byKey(const Key('deeds_tab_monsterHunter')));
    await tester.pump();
    expect(find.byKey(const Key('deed_card_deed_dungeons_cleared')), findsOneWidget);

    await tester.tap(find.byKey(const Key('deeds_tab_townCommerce')));
    await tester.pump();
    expect(find.byKey(const Key('deed_card_deed_tax_gold')), findsOneWidget);

    await tester.tap(find.byKey(const Key('deeds_tab_tavernLegends')));
    await tester.pump();
    expect(find.byKey(const Key('deed_card_deed_heroes_hired')), findsOneWidget);

    // Claim the 5-point milestone (+10 Crown Seals).
    await tester.tap(find.byKey(const Key('deed_claim_deed_ms_5')));
    await tester.pump();
    expect(engine.crownSeals, equals(10));
    expect(find.text('Deeds 5/80'), findsOneWidget);
    expect(find.byKey(const Key('deed_claim_deed_ms_12')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
