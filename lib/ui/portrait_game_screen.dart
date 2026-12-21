import 'package:flame/game.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../game/herding_heroes_game.dart';
import '../persistence/persistence.dart';
import '../state/town_view_model.dart';
import 'bottom_action_dock.dart';
import 'cloud_save_modal.dart';
import 'contextual_drawer.dart';
import 'skill_tree_overlay.dart';
import 'top_hud_bar.dart';
import 'ui_theme.dart';

/// Root portrait (`9:16`) viewport framing the Flame diorama, Top HUD Bar,
/// camera recenter control, offline lifecycle observer, and bottom Contextual Drawer.
///
/// On desktop and wide landscape displays, centers a `9:16` framed viewport
/// over a dark letterbox backdrop so playtesting mirrors mobile proportions.
class PortraitGameScreen extends StatefulWidget {
  /// Creates the portrait game screen hosting [game].
  const PortraitGameScreen({
    required this.game,
    this.onPersistRequested,
    this.onLifecycleBackgrounded,
    this.onLifecycleResumed,
    super.key,
  });

  /// Flame game instance rendered inside the portrait frame.
  final HerdingHeroesGame game;

  /// Optional persistence hook invoked on lifecycle suspend/exit and resume catch-up.
  final Future<void> Function()? onPersistRequested;

  /// Optional cloud push hook invoked when the app moves to background.
  final Future<void> Function()? onLifecycleBackgrounded;

  /// Optional cloud sync check hook invoked when the app returns to foreground.
  final Future<void> Function()? onLifecycleResumed;

  @override
  State<PortraitGameScreen> createState() => _PortraitGameScreenState();
}

class _PortraitGameScreenState extends State<PortraitGameScreen>
    with WidgetsBindingObserver {
  DateTime? _pausedAt;
  double _lastTrackpadScale = 1.0;
  bool _trackpadPinchActive = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      if (state == AppLifecycleState.paused ||
          state == AppLifecycleState.hidden) {
        _pausedAt ??= DateTime.now();
        widget.onLifecycleBackgrounded?.call();
      }
      widget.onPersistRequested?.call();
    } else if (state == AppLifecycleState.resumed) {
      if (_pausedAt != null) {
        final Duration elapsed = DateTime.now().difference(_pausedAt!);
        _pausedAt = null;
        if (elapsed.inSeconds >= 30) {
          widget.game.viewModel.applyOfflineAbsence(elapsed);
          widget.onPersistRequested?.call();
        }
      }
      widget.onLifecycleResumed?.call();
    }
  }

  void _handleMapPointerSignal(PointerSignalEvent event) {
    final Offset localPos = event.localPosition;
    if (event is PointerScrollEvent) {
      if (event.scrollDelta.dy.abs() < 1e-5) {
        return;
      }
      GestureBinding.instance.pointerSignalResolver.register(
        event,
        (PointerSignalEvent resolved) {
          if (resolved is PointerScrollEvent) {
            widget.game.zoomByScrollDelta(
              resolved.scrollDelta.dy,
              focalCanvasPosition: Vector2(localPos.dx, localPos.dy),
            );
          }
        },
      );
    } else if (event is PointerScaleEvent) {
      if (!event.scale.isFinite ||
          event.scale <= 0 ||
          (event.scale - 1.0).abs() < 1e-5) {
        return;
      }
      GestureBinding.instance.pointerSignalResolver.register(
        event,
        (PointerSignalEvent resolved) {
          if (resolved is PointerScaleEvent) {
            widget.game.zoomByFactor(
              resolved.scale,
              focalCanvasPosition: Vector2(localPos.dx, localPos.dy),
            );
          }
        },
      );
    }
  }

  void _handleMapPanZoomStart(PointerPanZoomStartEvent event) {
    _lastTrackpadScale = 1.0;
    _trackpadPinchActive = false;
  }

  void _handleMapPanZoomUpdate(PointerPanZoomUpdateEvent event) {
    final Vector2 focal =
        Vector2(event.localPosition.dx, event.localPosition.dy);
    if (event.scale.isFinite &&
        event.scale > 0 &&
        (_trackpadPinchActive || (event.scale - 1.0).abs() > 1e-3)) {
      _trackpadPinchActive = true;
      final double factor = event.scale / _lastTrackpadScale;
      _lastTrackpadScale = event.scale;
      if ((factor - 1.0).abs() > 1e-5) {
        widget.game.zoomByFactor(factor, focalCanvasPosition: focal);
      }
      return;
    }
    final double dy = event.localPanDelta.dy;
    if (dy.abs() >= 1e-5) {
      widget.game.zoomByScrollDelta(dy, focalCanvasPosition: focal);
    }
  }

  void _handleMapPanZoomEnd(PointerPanZoomEndEvent event) {
    _lastTrackpadScale = 1.0;
    _trackpadPinchActive = false;
  }

  @override
  Widget build(BuildContext context) {
    final Widget gameStack = Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => widget.game.audioService.unlockOnUserInteraction(),
      child: Stack(
      children: <Widget>[
        Positioned.fill(
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerSignal: _handleMapPointerSignal,
            onPointerPanZoomStart: _handleMapPanZoomStart,
            onPointerPanZoomUpdate: _handleMapPanZoomUpdate,
            onPointerPanZoomEnd: _handleMapPanZoomEnd,
            child: GameWidget<HerdingHeroesGame>(game: widget.game),
          ),
        ),
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: TopHudBar(),
        ),
        const Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: BottomActionDock(),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ContextualDrawer(
            sprites: widget.game.assetRegistry.sprites,
          ),
        ),
        Positioned.fill(
          child: Consumer<TownViewModel>(
            builder: (BuildContext context, TownViewModel vm, Widget? child) {
              if (!vm.isSkillTreeOpen) {
                return const SizedBox.shrink();
              }
              return const RadialSkillTreeOverlay();
            },
          ),
        ),
        Positioned.fill(
          child: Builder(
            builder: (BuildContext context) {
              final SyncCoordinator? sc = _maybeSyncCoordinator(context);
              if (sc == null) {
                return const SizedBox.shrink();
              }
              return ListenableBuilder(
                listenable: sc,
                builder: (BuildContext context, Widget? child) {
                  final CloudConflictState? conflict = sc.activeConflict;
                  if (conflict != null) {
                    return CloudConflictModal(
                      coordinator: sc,
                      conflict: conflict,
                    );
                  }
                  if (sc.isCloudModalOpen) {
                    return CloudSaveModal(coordinator: sc);
                  }
                  return const SizedBox.shrink();
                },
              );
            },
          ),
        ),
      ],
      ),
    );

    return ScrollConfiguration(
      behavior: const AppScrollBehavior(),
      child: ColoredBox(
        color: const Color(0xFF11141B),
        child: DefaultTextStyle(
          style: const TextStyle(
            color: Color(0xFFF5EFE6),
            decoration: TextDecoration.none,
            fontSize: 12,
          ),
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double aspect = constraints.maxWidth /
                  (constraints.maxHeight > 0 ? constraints.maxHeight : 1.0);
              // Mobile portrait fills screen; wider screens center a 9:16 frame.
              if (aspect <= 0.62) {
                return gameStack;
              }
              return Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: AspectRatio(
                    aspectRatio: 9.0 / 16.0,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFF393E4A),
                          width: 2.5,
                        ),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(
                            color: Color(0xAA000000),
                            blurRadius: 24,
                            spreadRadius: 4,
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: gameStack,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

SyncCoordinator? _maybeSyncCoordinator(BuildContext context) {
  try {
    return Provider.of<SyncCoordinator>(context, listen: false);
  } on ProviderNotFoundException {
    return null;
  }
}
