import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'domain/domain.dart';
import 'game/game.dart';
import 'state/state.dart';
import 'ui/ui.dart';

/// Application entry point loading `v01_config.json`, wiring the pure-Dart
/// simulation engine, view-model, and Flame diorama inside a `9:16` frame.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock portrait orientation on mobile devices without constraining desktop.
  if (defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.android) {
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
    ]);
  }

  final GameConfig config = await _loadConfig();
  final SimulationEngine engine = SimulationEngine.fromConfig(config);
  final TownViewModel viewModel = TownViewModel(engine);
  final HerdingHeroesGame game = HerdingHeroesGame(
    engine: engine,
    viewModel: viewModel,
  );

  runApp(
    ChangeNotifierProvider<TownViewModel>.value(
      value: viewModel,
      child: HerdingHeroesApp(game: game),
    ),
  );
}

Future<GameConfig> _loadConfig() async {
  try {
    final String raw =
        await rootBundle.loadString('assets/data/v03_config.json');
    return GameConfig.fromJsonString(raw);
  } catch (error) {
    if (kDebugMode) {
      debugPrint('Failed to load v03_config.json, using defaultV03: $error');
    }
    return GameConfig.defaultV03();
  }
}

/// Root WidgetsApp hosting the framed portrait prototype.
class HerdingHeroesApp extends StatelessWidget {
  /// Creates the root application widget.
  const HerdingHeroesApp({
    required this.game,
    super.key,
  });

  /// Active Flame game instance.
  final HerdingHeroesGame game;

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      title: 'Herding Heroes',
      color: const Color(0xFF11141B),
      debugShowCheckedModeBanner: false,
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
    );
  }
}
