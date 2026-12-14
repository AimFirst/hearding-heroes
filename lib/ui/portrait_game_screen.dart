import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../game/herding_heroes_game.dart';
import '../state/town_view_model.dart';
import 'contextual_drawer.dart';
import 'top_hud_bar.dart';

/// Root portrait (`9:16`) viewport framing the Flame diorama, Top HUD Bar,
/// camera recenter control, and bottom Contextual Drawer.
///
/// On desktop and wide landscape displays, centers a `9:16` framed viewport
/// over a dark letterbox backdrop so playtesting mirrors mobile proportions.
class PortraitGameScreen extends StatelessWidget {
  /// Creates the portrait game screen hosting [game].
  const PortraitGameScreen({
    required this.game,
    super.key,
  });

  /// Flame game instance rendered inside the portrait frame.
  final HerdingHeroesGame game;

  @override
  Widget build(BuildContext context) {
    final Widget gameStack = Stack(
      children: <Widget>[
        Positioned.fill(
          child: GameWidget<HerdingHeroesGame>(game: game),
        ),
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: TopHudBar(),
        ),
        Positioned(
          right: 10,
          top: 64,
          child: SafeArea(
            child: _RecenterButton(
              onPressed: context.read<TownViewModel>().requestCameraRecenter,
            ),
          ),
        ),
        const Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ContextualDrawer(),
        ),
      ],
    );

    return ColoredBox(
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
    );
  }
}

class _RecenterButton extends StatelessWidget {
  const _RecenterButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onPressed,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xCC231C16),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF7D6242)),
          ),
          child: const Text(
            'Gate',
            style: TextStyle(
              color: Color(0xFFFFE082),
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}
