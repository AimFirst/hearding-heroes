import 'dart:async';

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
}
