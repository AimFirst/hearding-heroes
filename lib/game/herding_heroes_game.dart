import 'dart:async';
import 'dart:math' as math;

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/painting.dart';

import '../domain/domain.dart' as dom;
import '../state/town_view_model.dart';
import 'asset_registry.dart';
import 'audio_service.dart';
import 'diorama_world.dart';

/// Top-level Flame game managing the unified world, camera rig,
/// touch/mouse pan & zoom, simulation ticking, and entity selection.
class HerdingHeroesGame extends FlameGame
    with DragCallbacks, ScaleCallbacks, TapCallbacks {
  /// Creates the Flame game bound to [engine] and [viewModel].
  HerdingHeroesGame({
    required this.engine,
    required this.viewModel,
    GameAudioService? audioService,
    GameAssetRegistry? assetRegistry,
  })  : audioService = audioService ?? FlameGameAudioService(),
        assetRegistry = assetRegistry ?? GameAssetRegistry();

  /// Pure-Dart domain simulation engine.
  final dom.SimulationEngine engine;

  /// Reactive UI state bridge.
  final TownViewModel viewModel;

  /// Tactile SFX and town music service.
  final GameAudioService audioService;

  /// Preloaded sprites and compiled GLSL shaders.
  final GameAssetRegistry assetRegistry;

  static const double _initialZoom = 0.65;
  static const double _scrollZoomDivisor = 360.0;
  static const double _minScrollStepFactor = 0.7;
  static const double _maxScrollStepFactor = 1.45;

  double _scaleGestureStartZoom = _initialZoom;
  int _lastResetSeq = 0;
  int _lastFocusSeq = 0;
  bool _lastBgmMuted = false;
  bool _lastSfxMuted = false;

  @override
  Color backgroundColor() => const Color(0xFF11141B);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    await assetRegistry.loadAll();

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
    audioService.setBgmMuted(_lastBgmMuted);
    audioService.setSfxMuted(_lastSfxMuted);
    // Do not block world creation on audio initialization (on Web, AudioContext
    // resume can stall until a user gesture occurs).
    unawaited(audioService.init());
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
        final double offsetY =
            viewModel.followedHeroId != null ? _heroSheetCameraOffsetY() : 0.0;
        camera.viewfinder.position = _clampCameraPos(
          Vector2(target.x, target.y + offsetY),
          engine.config.world,
        );
      }
    } else {
      final String? followId = viewModel.followedHeroId;
      if (followId != null) {
        final Vector2? worldPos = _resolveFollowedHeroWorldPos(followId);
        if (worldPos != null) {
          final Vector2 desired = _clampCameraPos(
            Vector2(worldPos.x, worldPos.y + _heroSheetCameraOffsetY()),
            engine.config.world,
          );
          final double alpha = 1.0 - math.exp(-10.0 * dt.clamp(0.0, 0.1));
          camera.viewfinder.position = Vector2(
            camera.viewfinder.position.x +
                (desired.x - camera.viewfinder.position.x) * alpha,
            camera.viewfinder.position.y +
                (desired.y - camera.viewfinder.position.y) * alpha,
          );
        }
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
      final dom.TownPlot? plot = engine.findOpenPlotAtWorldPoint(
        dom.Vector2(worldPos.x, worldPos.y),
        blueprintId: placing ? viewModel.pendingBuildBlueprintId : null,
        movingBuildingId: moving ? viewModel.movingBuildingId : null,
      );
      if (plot != null) {
        if (placing) {
          viewModel.constructPendingAtPlot(plot.id);
        } else {
          viewModel.moveSelectedBuildingToPlot(plot.id);
        }
        return;
      }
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
    if (event.localDelta.length2 > 0.01) {
      viewModel.stopFollowingHero();
    }
    final dom.WorldConfig w = engine.config.world;
    final double currentZoom = camera.viewfinder.zoom;
    final Vector2 nextPos =
        camera.viewfinder.position - (event.localDelta / currentZoom);
    camera.viewfinder.position = _clampCameraPos(nextPos, w);
  }

  Vector2? _resolveFollowedHeroWorldPos(String heroId) {
    dom.HeroEntity? hero;
    for (final dom.HeroEntity h in engine.heroes) {
      if (h.id == heroId) {
        hero = h;
        break;
      }
    }
    if (hero == null) {
      viewModel.stopFollowingHero();
      return null;
    }
    // Inside Set-Piece Dungeons, hero.position is chamber-local ([0..360] x [0..240]);
    // follow the portal's world coordinates instead of jumping to the origin.
    if (hero.state == dom.HeroState.dungeonCombat &&
        hero.activeDungeonId != null) {
      for (final dom.DungeonPortalState portal in engine.dungeonPortals) {
        if (portal.config.id == hero.activeDungeonId) {
          return Vector2(portal.position.x, portal.position.y);
        }
      }
    }
    return Vector2(hero.position.x, hero.position.y);
  }

  double _heroSheetCameraOffsetY() {
    if (!hasLayout) {
      return 0.0;
    }
    final double zoom = camera.viewfinder.zoom;
    if (!zoom.isFinite || zoom <= 0.0) {
      return 0.0;
    }
    return (camera.viewport.size.y * 0.16) / zoom;
  }

  @override
  void onScaleStart(ScaleStartEvent event) {
    super.onScaleStart(event);
    _scaleGestureStartZoom = camera.viewfinder.zoom;
  }

  @override
  void onScaleUpdate(ScaleUpdateEvent event) {
    // Pinch-to-zoom when multi-touch scale changes.
    if (event.pointerCount >= 2 && (event.scale - 1.0).abs() > 0.001) {
      zoomTo(
        _scaleGestureStartZoom * event.scale,
        focalCanvasPosition: event.canvasStartPosition,
      );
    }
  }

  /// Zooms the map camera smoothly from a vertical scroll delta (`deltaY`).
  ///
  /// Negative values (scrolling up) zoom in; positive values (scrolling down)
  /// zoom out. When [focalCanvasPosition] is provided, the world point under
  /// that canvas position stays anchored while zooming.
  void zoomByScrollDelta(double deltaY, {Vector2? focalCanvasPosition}) {
    if (!deltaY.isFinite || deltaY.abs() < 1e-5) {
      return;
    }
    final double factor = math
        .exp(-deltaY / _scrollZoomDivisor)
        .clamp(_minScrollStepFactor, _maxScrollStepFactor);
    zoomByFactor(factor, focalCanvasPosition: focalCanvasPosition);
  }

  /// Multiplies the current camera zoom by [factor], clamping to world limits.
  ///
  /// When [focalCanvasPosition] is provided, the world point under that canvas
  /// position stays anchored while zooming.
  void zoomByFactor(double factor, {Vector2? focalCanvasPosition}) {
    if (!factor.isFinite || factor <= 0) {
      return;
    }
    zoomTo(
      camera.viewfinder.zoom * factor,
      focalCanvasPosition: focalCanvasPosition,
    );
  }

  /// Sets the camera zoom to [targetZoom], clamped to configured world bounds.
  ///
  /// When [focalCanvasPosition] is provided and the game has layout, the world
  /// point under that canvas position stays anchored while zooming.
  void zoomTo(double targetZoom, {Vector2? focalCanvasPosition}) {
    if (!targetZoom.isFinite || targetZoom <= 0) {
      return;
    }
    final dom.WorldConfig w = engine.config.world;
    final double nextZoom = targetZoom.clamp(w.minZoom, w.maxZoom);
    if ((nextZoom - camera.viewfinder.zoom).abs() < 1e-6) {
      return;
    }
    if (focalCanvasPosition != null && hasLayout) {
      final Vector2 worldBefore = camera.globalToLocal(focalCanvasPosition);
      camera.viewfinder.zoom = nextZoom;
      final Vector2 worldAfter = camera.globalToLocal(focalCanvasPosition);
      camera.viewfinder.position = _clampCameraPos(
        camera.viewfinder.position + (worldBefore - worldAfter),
        w,
      );
    } else {
      camera.viewfinder.zoom = nextZoom;
      camera.viewfinder.position =
          _clampCameraPos(camera.viewfinder.position, w);
    }
  }

  Vector2 _clampCameraPos(Vector2 pos, dom.WorldConfig w) {
    return Vector2(
      pos.x.clamp(80.0, w.width - 80.0),
      pos.y.clamp(80.0, w.height - 80.0),
    );
  }
}
