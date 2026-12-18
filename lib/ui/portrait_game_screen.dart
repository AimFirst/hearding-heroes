import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../game/herding_heroes_game.dart';
import '../state/town_view_model.dart';
import 'bottom_action_dock.dart';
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
    super.key,
  });

  /// Flame game instance rendered inside the portrait frame.
  final HerdingHeroesGame game;

  @override
  State<PortraitGameScreen> createState() => _PortraitGameScreenState();
}

class _PortraitGameScreenState extends State<PortraitGameScreen>
    with WidgetsBindingObserver {
  DateTime? _pausedAt;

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
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _pausedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed && _pausedAt != null) {
      final Duration elapsed = DateTime.now().difference(_pausedAt!);
      _pausedAt = null;
      if (elapsed.inSeconds >= 30) {
        widget.game.viewModel.applyOfflineAbsence(elapsed);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget gameStack = Stack(
      children: <Widget>[
        Positioned.fill(
          child: GameWidget<HerdingHeroesGame>(game: widget.game),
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
      ],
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
