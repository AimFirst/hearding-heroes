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

  testWidgets('Relics HUD pill opens Relic Vault and hot-swaps equipped relic',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    engine.accountMeta.relicVault.addRelicCopy('relic_boar_tusk');
    final TownViewModel vm = TownViewModel(engine);

    await tester.pumpWidget(buildHarness(vm));
    await tester.pump();

    expect(find.byKey(const Key('hud_relics_button')), findsOneWidget);
    expect(find.text('Relics'), findsOneWidget);
    expect(find.text('0/2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('hud_relics_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('relic_vault_sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('relic_toggle_relic_boar_tusk')));
    await tester.pump();

    expect(engine.accountMeta.relicVault.isEquipped('relic_boar_tusk'), isTrue);
    expect(find.byKey(const Key('relic_toggle_relic_boar_tusk')), findsOneWidget);
    await tester.tap(find.byKey(const Key('drawer_close_button')));
    await tester.pumpAndSettle();
    expect(find.text('1/2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Curio Wagon HUD pill opens offers with Pin, Refresh, and Buy',
      (WidgetTester tester) async {
    final SimulationEngine engine = SimulationEngine.createDefaultV04();
    engine.treasuryGold = 5000;
    expect(engine.summonOrRefreshCurioWagon(), isTrue);
    final TownViewModel vm = TownViewModel(engine);

    await tester.pumpWidget(buildHarness(vm));
    await tester.pump();

    expect(find.byKey(const Key('hud_curio_wagon_pill')), findsOneWidget);
    await tester.tap(find.byKey(const Key('hud_curio_wagon_pill')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('curio_wagon_sheet')), findsOneWidget);
    final CurioOffer first = engine.curioWagon.offers.first;

    await tester.tap(find.byKey(Key('curio_pin_${first.id}')));
    await tester.pump();
    expect(find.text('Pinned ★'), findsOneWidget);

    await tester.tap(find.byKey(Key('curio_buy_${first.id}')));
    await tester.pump();
    expect(engine.accountMeta.relicVault.ownsRelic(first.relicId), isTrue);
    expect(find.text('Sold'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
