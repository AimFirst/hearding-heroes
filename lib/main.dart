import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'domain/domain.dart';
import 'game/game.dart';
import 'persistence/persistence.dart';
import 'state/state.dart';
import 'ui/ui.dart';

/// Application entry point loading `v04_config.json`, restoring any local save
/// snapshot with cross-launch offline catch-up, and wiring the Flame diorama
/// inside a `9:16` frame.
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
  final FileSaveStore saveStore = FileSaveStore();
  final String deviceId = await saveStore.loadOrCreateDeviceId();
  final SaveLoadResult loadResult = await saveStore.load();
  final SaveSnapshot? restored = loadResult.snapshot;

  if (kDebugMode && loadResult.errorMessage != null) {
    debugPrint('Save load note: ${loadResult.errorMessage}');
  }

  final SimulationEngine engine;
  final TownViewModel viewModel;
  int initialRevision = 0;

  if (restored != null) {
    engine = SimulationEngine.fromSnapshot(config, restored);
    final Duration elapsed = LocalSaveController.computeOfflineElapsed(
      savedAtUtc: restored.savedAtUtc,
      nowUtc: DateTime.now().toUtc(),
    );
    if (elapsed.inSeconds >= 30) {
      engine.applyOfflineAbsence(elapsed);
    }
    viewModel = TownViewModel(
      engine,
      initialBgmMuted: restored.preferences.isBgmMuted,
      initialSfxMuted: restored.preferences.isSfxMuted,
    );
    initialRevision = restored.saveRevision;
  } else {
    engine = SimulationEngine.fromConfig(config);
    viewModel = TownViewModel(engine);
  }

  final LocalSaveController saveController = LocalSaveController(
    engine: engine,
    viewModel: viewModel,
    store: saveStore,
    deviceId: deviceId,
    initialRevision: initialRevision,
  )..start();

  final HerdingHeroesGame game = HerdingHeroesGame(
    engine: engine,
    viewModel: viewModel,
  );

  runApp(
    ChangeNotifierProvider<TownViewModel>.value(
      value: viewModel,
      child: HerdingHeroesApp(
        game: game,
        onPersistRequested: saveController.saveNow,
      ),
    ),
  );
}

Future<GameConfig> _loadConfig() async {
  try {
    final String raw =
        await rootBundle.loadString('assets/data/v04_config.json');
    return GameConfig.fromJsonString(raw);
  } catch (error) {
    if (kDebugMode) {
      debugPrint('Failed to load v04_config.json, using defaultV04: $error');
    }
    return GameConfig.defaultV04();
  }
}

/// Root WidgetsApp hosting the framed portrait prototype.
class HerdingHeroesApp extends StatelessWidget {
  /// Creates the root application widget.
  const HerdingHeroesApp({
    required this.game,
    this.onPersistRequested,
    super.key,
  });

  /// Active Flame game instance.
  final HerdingHeroesGame game;

  /// Optional persistence hook invoked on lifecycle transitions.
  final Future<void> Function()? onPersistRequested;

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      title: 'Herding Heroes',
      color: const Color(0xFF11141B),
      debugShowCheckedModeBanner: false,
      home: PortraitGameScreen(
        game: game,
        onPersistRequested: onPersistRequested,
      ),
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
