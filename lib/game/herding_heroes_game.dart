import 'package:flame/events.dart';
import 'package:flame/game.dart';

import '../domain/domain.dart' as dom;
import '../state/town_view_model.dart';
import 'asset_registry.dart';
import 'audio_service.dart';
import 'diorama_world.dart';

/// Top-level Flame game managing the unified world, camera rig,
/// touch/mouse pan & zoom, simulation ticking, and entity selection.
class HerdingHeroesGame extends FlameGame
    with DragCallbacks, ScaleCallbacks, ScrollCallbacks, TapCallbacks {
  /// Creates the Flame game bound to [engine] and [viewModel].
  HerdingHeroesGame({
    required this.engine,
    required this.viewModel,
    GameAudioService? audioService,
  }) : audioService = audioService ?? FlameGameAudioService();

  /// Pure-Dart domain simulation engine.
  final dom.SimulationEngine engine;

  /// Reactive UI state bridge.
  final TownViewModel viewModel;

  /// Tactile SFX and town music service.
  final GameAudioService audioService;

  /// Preloaded sprites and compiled GLSL shaders.
  final GameAssetRegistry assetRegistry = GameAssetRegistry();

  static const double _initialZoom = 0.65;

  double _scaleGestureStartZoom = _initialZoom;
  int _lastResetSeq = 0;
  int _lastFocusSeq = 0;
  bool _lastBgmMuted = false;
  bool _lastSfxMuted = false;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    await assetRegistry.loadAll();
    await audioService.init();

    world = DioramaWorld(
      engine: engine,
      viewModel: viewModel,
      assets: assetRegistry,
      audioService: audioService,
    );

    final dom.WorldConfig w = engine.config.world;
    camera.viewfinder.position = Vector2(w.cameraStart.x, w.cameraStart.y);
    camera.viewfinder.zoom = _initialZoom.clamp(w.minZoom, w.maxZoom);
    _lastResetSeq = viewModel.cameraResetSeq;
    _lastFocusSeq = viewModel.cameraFocusSeq;
    _lastBgmMuted = viewModel.isBgmMuted;
    _lastSfxMuted = viewModel.isSfxMuted;
  }

  @override
  void onRemove() {
    audioService.dispose();
    super.onRemove();
  }

  @override
  void update(double dt) {
    super.update(dt);
    engine.stepWithTimeScale(dt);
    viewModel.onSimulationTick(dt);

    if (viewModel.cameraResetSeq != _lastResetSeq) {
      _lastResetSeq = viewModel.cameraResetSeq;
      final dom.WorldConfig w = engine.config.world;
      camera.viewfinder.position = Vector2(w.cameraStart.x, w.cameraStart.y);
      camera.viewfinder.zoom = _initialZoom.clamp(w.minZoom, w.maxZoom);
    }
    if (viewModel.cameraFocusSeq != _lastFocusSeq) {
      _lastFocusSeq = viewModel.cameraFocusSeq;
      final dom.Vector2? target = viewModel.cameraFocusTarget;
      if (target != null) {
        camera.viewfinder.position =
            _clampCameraPos(Vector2(target.x, target.y), engine.config.world);
      }
    }
    if (viewModel.isBgmMuted != _lastBgmMuted) {
      _lastBgmMuted = viewModel.isBgmMuted;
      audioService.setBgmMuted(_lastBgmMuted);
    }
    if (viewModel.isSfxMuted != _lastSfxMuted) {
      _lastSfxMuted = viewModel.isSfxMuted;
      audioService.setSfxMuted(_lastSfxMuted);
    }
  }

  @override
  void onTapUp(TapUpEvent event) {
    super.onTapUp(event);
    if (event.handled) {
      return;
    }

    final bool placing = viewModel.pendingBuildBlueprintId != null;
    final bool moving =
        viewModel.isRearrangeMode && viewModel.movingBuildingId != null;
    if (placing || moving) {
      final Vector2 worldPos = camera.globalToLocal(event.localPosition);
      final dom.WorldConfig w = engine.config.world;
      final int gridSize = engine.activeTownGridSize;
      final double minX = w.minXForGrid(gridSize);
      final double minY = w.minYForGrid(gridSize);
      final int gx = ((worldPos.x - minX) / w.tileSize).floor();
      final int gy = ((worldPos.y - minY) / w.tileSize).floor();
      if (placing) {
        viewModel.constructPendingAtTile(gx, gy);
      } else {
        viewModel.moveSelectedBuildingToTile(gx, gy);
      }
      return;
    }

    viewModel.clearSelection();
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    super.onDragUpdate(event);
    final dom.WorldConfig w = engine.config.world;
    final double currentZoom = camera.viewfinder.zoom;
    final Vector2 nextPos =
        camera.viewfinder.position - (event.localDelta / currentZoom);
    camera.viewfinder.position = _clampCameraPos(nextPos, w);
  }

  @override
  void onScaleStart(ScaleStartEvent event) {
    super.onScaleStart(event);
    _scaleGestureStartZoom = camera.viewfinder.zoom;
  }

  @override
  void onScaleUpdate(ScaleUpdateEvent event) {
    final dom.WorldConfig w = engine.config.world;
    // Pinch-to-zoom when multi-touch scale changes.
    if (event.pointerCount >= 2 && (event.scale - 1.0).abs() > 0.001) {
      camera.viewfinder.zoom =
          (_scaleGestureStartZoom * event.scale).clamp(w.minZoom, w.maxZoom);
      camera.viewfinder.position = _clampCameraPos(camera.viewfinder.position, w);
    }
  }

  @override
  void onScroll(ScrollEvent event) {
    final dom.WorldConfig w = engine.config.world;
    // Scroll up (negative dy) zooms in; scroll down (positive dy) zooms out.
    final double zoomDelta = -event.scrollDelta.y * 0.0015;
    if (zoomDelta.abs() < 1e-5) {
      return;
    }
    camera.viewfinder.zoom =
        (camera.viewfinder.zoom + zoomDelta).clamp(w.minZoom, w.maxZoom);
    camera.viewfinder.position = _clampCameraPos(camera.viewfinder.position, w);
  }

  Vector2 _clampCameraPos(Vector2 pos, dom.WorldConfig w) {
    return Vector2(
      pos.x.clamp(80.0, w.width - 80.0),
      pos.y.clamp(80.0, w.height - 80.0),
    );
  }
}
