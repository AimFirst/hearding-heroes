import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'domain/domain.dart';
import 'game/game.dart';
import 'persistence/persistence.dart';
import 'state/state.dart';
import 'ui/ui.dart';

/// Application entry point loading `v04_config.json`, restoring any local save
/// snapshot with cross-launch offline catch-up, optionally initializing
/// Supabase Cloud Sync, and wiring the Flame diorama inside a `9:16` frame.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock portrait orientation on mobile devices without constraining desktop or web.
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android)) {
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
    ]);
  }

  final GameConfig config = await _loadConfig();
  final LocalSaveStore saveStore = createLocalSaveStore();
  final String deviceId = await saveStore.loadOrCreateDeviceId();
  final SaveLoadResult loadResult = await saveStore.load();
  final SaveSnapshot? restored = loadResult.snapshot;

  if (kDebugMode && loadResult.errorMessage != null) {
    debugPrint('Save load note: ${loadResult.errorMessage}');
  }

  final SimulationEngine engine;
  final TownViewModel viewModel;
  int initialRevision = 0;
  bool initialPendingCloudSync = false;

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
    initialPendingCloudSync = restored.pendingCloudSync;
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

  final CloudSaveStore cloudStore = await _initCloudStore();
  final SyncCoordinator syncCoordinator = SyncCoordinator(
    engine: engine,
    viewModel: viewModel,
    localStore: saveStore,
    localSaveController: saveController,
    cloudStore: cloudStore,
    deviceId: deviceId,
    initialPendingCloudSync: initialPendingCloudSync,
  )..start();

  final HerdingHeroesGame game = HerdingHeroesGame(
    engine: engine,
    viewModel: viewModel,
  );

  runApp(
    MultiProvider(
      providers: <SingleChildWidget>[
        ChangeNotifierProvider<TownViewModel>.value(value: viewModel),
        ChangeNotifierProvider<SyncCoordinator>.value(value: syncCoordinator),
      ],
      child: HerdingHeroesApp(
        game: game,
        onPersistRequested: saveController.saveNow,
        onLifecycleBackgrounded: syncCoordinator.onAppBackgrounded,
        onLifecycleResumed: syncCoordinator.syncNow,
      ),
    ),
  );
}

Future<CloudSaveStore> _initCloudStore() async {
  final SupabaseConfig cfg = SupabaseConfig.fromEnvironment();
  if (!cfg.isConfigured) {
    return const NoopCloudSaveStore();
  }
  try {
    await Supabase.initialize(
      url: cfg.url,
      publishableKey: cfg.publishableKey,
      httpClient: createPlatformHttpClient(),
      debug: kDebugMode,
    );
    return SupabaseSaveStore(
      Supabase.instance.client,
      hcaptchaSiteKey:
          cfg.hasHcaptchaSiteKey ? cfg.hcaptchaSiteKey.trim() : null,
    );
  } catch (error) {
    if (kDebugMode) {
      debugPrint('Supabase initialization failed, staying local-only: $error');
    }
    return const NoopCloudSaveStore();
  }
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
    this.onLifecycleBackgrounded,
    this.onLifecycleResumed,
    super.key,
  });

  /// Active Flame game instance.
  final HerdingHeroesGame game;

  /// Optional persistence hook invoked on lifecycle transitions.
  final Future<void> Function()? onPersistRequested;

  /// Optional cloud push hook invoked when the app moves to background.
  final Future<void> Function()? onLifecycleBackgrounded;

  /// Optional cloud sync check hook invoked when the app returns to foreground.
  final Future<void> Function()? onLifecycleResumed;

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      title: 'Herding Heroes',
      color: const Color(0xFF11141B),
      debugShowCheckedModeBanner: false,
      home: PortraitGameScreen(
        game: game,
        onPersistRequested: onPersistRequested,
        onLifecycleBackgrounded: onLifecycleBackgrounded,
        onLifecycleResumed: onLifecycleResumed,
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
