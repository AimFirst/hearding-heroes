import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../domain/domain.dart';
import '../persistence/persistence.dart';
import '../state/state.dart';
import 'ui_theme.dart';
import 'ui_widgets.dart';

/// Fixed top status bar showing read-only resources (Gold + passive rate, Boss
/// Shards, Crown Seals), an interactive Heroes Roster button, speed controls
/// (`II`, `1x`, `2x`), a Settings popover (`Music`, `SFX`, `Rearrange`,
/// `Recenter`), and a flush dark top scrim preventing world UI bleed-through.
class TopHudBar extends StatelessWidget {
  /// Creates the top HUD bar.
  const TopHudBar({
    this.buildInfo,
    super.key,
  });

  /// Optional compile-time build metadata override (defaults to [AppBuildInfo.current]).
  final AppBuildInfo? buildInfo;

  @override
  Widget build(BuildContext context) {
    final AppBuildInfo info = buildInfo ?? AppBuildInfo.current;
    return Consumer<TownViewModel>(
      builder: (BuildContext context, TownViewModel vm, Widget? child) {
        final OfflineCatchUpReport? report = vm.pendingOfflineReport;
        return DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Color(0xE8130E0A),
                Color(0xB8130E0A),
                Color(0x00130E0A),
              ],
              stops: <double>[0.0, 0.7, 1.0],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  margin: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        Color(0xF52A211A),
                        Color(0xF51D1712),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border:
                        Border.all(color: AppColors.brassBorder, width: 1.5),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x77000000),
                        blurRadius: 8,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) {
                      final Widget resources = _ResourceCluster(
                        gold: vm.treasuryGold,
                        passivePerMin: vm.totalPassiveGoldPerMin,
                        bossShards: vm.bossShards,
                        crownSeals: vm.crownSeals,
                      );
                      final Widget heroesBtn = _HeroesRosterButton(
                        activeCount: vm.activeHeroCount,
                        restingCount: vm.restingHeroCount,
                        popCap: vm.populationCap,
                        active: vm.selectionType == SelectionType.heroRoster,
                        recruitDotRarity: vm.hudRecruitmentDotRarity,
                        onTap: vm.openHeroRoster,
                      );
                      final Widget rightControls = Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          _SpeedControls(
                            timeScale: vm.timeScale,
                            onSelect: vm.setTimeScale,
                          ),
                          const SizedBox(width: 4),
                          _SettingsGearButton(
                            isOpen: vm.isSettingsOpen,
                            isRearrangeActive: vm.isRearrangeMode,
                            onTap: vm.toggleSettings,
                          ),
                        ],
                      );

                      // Always use a spacious 2-line inner layout inside the top
                      // oak frame so currencies NEVER clip at any phone width.
                      final bool veryNarrow = constraints.maxWidth < 310;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(child: resources),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Flexible(
                                child: heroesBtn,
                              ),
                              SizedBox(width: veryNarrow ? 4 : 6),
                              rightControls,
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
                // Non-interactive status ribbon (clearly read-only tags).
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 5, 10, 0),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      _StatusTag(
                        text:
                            'FR ${vm.frontierRank} • ${vm.currentBiome.displayName}',
                        borderColor: Color(vm.currentBiome.ambientAccentHex)
                            .withValues(alpha: 0.55),
                        textColor: AppColors.textPrimary,
                      ),
                      _StatusTag(
                        key: const Key('hud_build_badge'),
                        text: info.shortBadge,
                        borderColor: AppColors.wellBorder,
                        textColor: AppColors.textSecondary,
                      ),
                      _HudActionPill(
                        key: const Key('hud_relics_button'),
                        text:
                            'Relics ${vm.activeRelicCount}/${vm.relicPedestalCapacity}',
                        borderColor: AppColors.brassBorder,
                        textColor: AppColors.textPrimary,
                        onTap: vm.openRelicVault,
                      ),
                      _HudActionPill(
                        key: const Key('hud_deeds_button'),
                        text: vm.hasClaimableDeedMilestone
                            ? '★ Deeds ${vm.totalDeedPoints}/${RoyalDeedCatalog.maxDeedPoints}'
                            : 'Deeds ${vm.totalDeedPoints}/${RoyalDeedCatalog.maxDeedPoints}',
                        borderColor: vm.hasClaimableDeedMilestone
                            ? AppColors.goldHighlight
                            : AppColors.brassBorder,
                        textColor: vm.hasClaimableDeedMilestone
                            ? AppColors.goldHighlight
                            : AppColors.textPrimary,
                        onTap: vm.openRoyalDeeds,
                      ),
                      if (vm.isCurioWagonVisiting)
                        _CurioWagonPill(
                          secondsRemaining:
                              vm.curioWagonSnapshot.secondsRemaining,
                          onTap: vm.openCurioWagon,
                        ),
                      if (vm.starlightPolish > 0)
                        _StatusTag(
                          key: const Key('hud_starlight_polish_tag'),
                          text: '✦ ${vm.starlightPolish} Polish',
                          borderColor: const Color(0xAAFFD54F),
                          textColor: AppColors.goldHighlight,
                        ),
                      if (vm.activeGoldenSighting != null)
                        _GoldenSightingPill(
                          sighting: vm.activeGoldenSighting!,
                          onTap: vm.focusGoldenSighting,
                        ),
                      if (vm.siegeSnapshot.phase == SiegePhase.warning ||
                          vm.siegeSnapshot.phase == SiegePhase.active)
                        _SiegeStatusPill(
                          siege: vm.siegeSnapshot,
                          onTap: vm.focusSiegeBoss,
                        ),
                      if (vm.siegeSnapshot.isTownRattled)
                        _StatusTag(
                          key: const Key('hud_town_rattled_tag'),
                          text:
                              'Rattled (-15% inc) ${vm.siegeSnapshot.townRattledRemainingSec}s',
                          borderColor: const Color(0xAAEF5350),
                          textColor: const Color(0xFFFFCDD2),
                        ),
                      if (vm.wellRestedRemainingSec > 0)
                        _WellRestedBadge(seconds: vm.wellRestedRemainingSec),
                    ],
                  ),
                ),
                if (vm.isSettingsOpen)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                    child: _SettingsPopover(
                      isBgmMuted: vm.isBgmMuted,
                      isSfxMuted: vm.isSfxMuted,
                      canRearrange: vm.canRearrangeLayout,
                      isRearrangeMode: vm.isRearrangeMode,
                      onToggleBgm: vm.toggleBgmMute,
                      onToggleSfx: vm.toggleSfxMute,
                      onToggleRearrange: () {
                        vm.toggleRearrangeMode();
                        vm.closeSettings();
                      },
                      onRecenter: () {
                        vm.requestCameraRecenter();
                        vm.closeSettings();
                      },
                      onClose: vm.closeSettings,
                      buildInfo: info,
                      syncCoordinator: _maybeSyncCoordinator(context),
                    ),
                  ),
                if (report != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                    child: _OfflineReportBanner(
                      report: report,
                      onDismiss: vm.dismissOfflineReport,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ResourceCluster extends StatelessWidget {
  const _ResourceCluster({
    required this.gold,
    required this.passivePerMin,
    required this.bossShards,
    required this.crownSeals,
  });

  final int gold;
  final int passivePerMin;
  final int bossShards;
  final int crownSeals;

  @override
  Widget build(BuildContext context) {
    final String goldText = AppFormatters.compactGold(gold);
    final String rateText = '+${AppFormatters.compactInt(passivePerMin)}/m';
    final String shardText = '${AppFormatters.compactInt(bossShards)}◆';
    final String sealText = '${AppFormatters.compactInt(crownSeals)}♛';

    return Row(
      children: <Widget>[
        Expanded(
          flex: 5,
          child: StatWell(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            borderColor: const Color(0xFF7D6230),
            child: Row(
              children: <Widget>[
                Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFD54F),
                    shape: BoxShape.circle,
                    border:
                        Border.all(color: const Color(0xFFB26A00), width: 1.2),
                  ),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    goldText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.goldHighlight,
                      fontWeight: FontWeight.w900,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                if (passivePerMin > 0) ...<Widget>[
                  const SizedBox(width: 5),
                  Text(
                    rateText,
                    maxLines: 1,
                    style: const TextStyle(
                      color: AppColors.emeraldText,
                      fontWeight: FontWeight.w800,
                      fontSize: 9.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: 5),
        StatWell(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          borderColor: const Color(0xFF66518A),
          child: Text(
            shardText,
            style: const TextStyle(
              color: Color(0xFFE1BEE7),
              fontWeight: FontWeight.w800,
              fontSize: 11.5,
            ),
          ),
        ),
        const SizedBox(width: 5),
        StatWell(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          borderColor: const Color(0xFF8C5F96),
          child: Text(
            sealText,
            style: const TextStyle(
              color: Color(0xFFF3E5F5),
              fontWeight: FontWeight.w800,
              fontSize: 11.5,
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroesRosterButton extends StatelessWidget {
  const _HeroesRosterButton({
    required this.activeCount,
    required this.restingCount,
    required this.popCap,
    required this.active,
    required this.onTap,
    this.recruitDotRarity,
  });

  final int activeCount;
  final int restingCount;
  final int popCap;
  final bool active;
  final HeroRarity? recruitDotRarity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final HeroRarity? dotRarity = recruitDotRarity;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: const Key('hud_heroes_button'),
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Container(
              constraints: const BoxConstraints(minHeight: 34),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: active ? const Color(0xFF4F3B12) : const Color(0xFF33281E),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: active ? AppColors.goldHighlight : AppColors.brassBorder,
                  width: active ? 1.5 : 1.1,
                ),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x44000000),
                    blurRadius: 3,
                    offset: Offset(0, 1.5),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CustomPaint(
                      painter: HudIconPainter(
                        emblem: HudEmblem.heroes,
                        color: AppColors.goldHighlight,
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      '$activeCount/$popCap • $restingCount Rest',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (dotRarity != null)
              Positioned(
                top: -2,
                right: -2,
                child: Container(
                  key: const Key('hud_heroes_recruit_dot'),
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: AppColors.rarityColor(dotRarity),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.panelBg, width: 1.2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SpeedControls extends StatelessWidget {
  const _SpeedControls({
    required this.timeScale,
    required this.onSelect,
  });

  final double timeScale;
  final void Function(double scale) onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.wellBg,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.wellBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _SpeedButton(
            label: 'II',
            selected: timeScale == 0.0,
            onTap: () => onSelect(0.0),
          ),
          const SizedBox(width: 2),
          _SpeedButton(
            label: '1x',
            selected: timeScale == 1.0,
            onTap: () => onSelect(1.0),
          ),
          const SizedBox(width: 2),
          _SpeedButton(
            label: '2x',
            selected: timeScale == 2.0,
            onTap: () => onSelect(2.0),
          ),
        ],
      ),
    );
  }
}

class _SpeedButton extends StatelessWidget {
  const _SpeedButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 30, minHeight: 28),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.amberFill : const Color(0xFF33281E),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color:
                  selected ? AppColors.goldHighlight : const Color(0xFF544333),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? AppColors.amberText : AppColors.textPrimary,
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsGearButton extends StatelessWidget {
  const _SettingsGearButton({
    required this.isOpen,
    required this.isRearrangeActive,
    required this.onTap,
  });

  final bool isOpen;
  final bool isRearrangeActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: const Key('hud_settings_button'),
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isOpen ? AppColors.amberFill : const Color(0xFF33281E),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: isOpen || isRearrangeActive
                      ? AppColors.goldHighlight
                      : AppColors.brassBorder,
                  width: isOpen ? 1.4 : 1.1,
                ),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x55000000),
                    blurRadius: 3,
                    offset: Offset(0, 1.5),
                  ),
                ],
              ),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CustomPaint(
                  painter: HudIconPainter(
                    emblem: HudEmblem.settings,
                    color: isOpen
                        ? AppColors.amberText
                        : AppColors.goldHighlight,
                  ),
                ),
              ),
            ),
            if (isRearrangeActive)
              Positioned(
                top: -2,
                right: -2,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: AppColors.emerald,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.panelBg, width: 1.2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SettingsPopover extends StatelessWidget {
  const _SettingsPopover({
    required this.isBgmMuted,
    required this.isSfxMuted,
    required this.canRearrange,
    required this.isRearrangeMode,
    required this.onToggleBgm,
    required this.onToggleSfx,
    required this.onToggleRearrange,
    required this.onRecenter,
    required this.onClose,
    required this.buildInfo,
    this.syncCoordinator,
  });

  final bool isBgmMuted;
  final bool isSfxMuted;
  final bool canRearrange;
  final bool isRearrangeMode;
  final VoidCallback onToggleBgm;
  final VoidCallback onToggleSfx;
  final VoidCallback onToggleRearrange;
  final VoidCallback onRecenter;
  final VoidCallback onClose;
  final AppBuildInfo buildInfo;
  final SyncCoordinator? syncCoordinator;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.panelBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.brassBorder, width: 1.5),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0xAA000000),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Town Controls & Audio',
                  style: TextStyle(
                    color: AppColors.goldHighlight,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: onClose,
                  child: Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFF352A21),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      '×',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        height: 1.0,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: _PopoverTile(
                  emblem: HudEmblem.music,
                  label: isBgmMuted ? 'Music: Off' : 'Music: On',
                  active: !isBgmMuted,
                  enabled: true,
                  onTap: onToggleBgm,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _PopoverTile(
                  emblem: HudEmblem.sfx,
                  label: isSfxMuted ? 'SFX: Off' : 'SFX: On',
                  active: !isSfxMuted,
                  enabled: true,
                  onTap: onToggleSfx,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: _PopoverTile(
                  emblem: HudEmblem.rearrange,
                  label: canRearrange
                      ? (isRearrangeMode ? 'Done Moving' : 'Rearrange')
                      : 'Rearrange (2★)',
                  active: isRearrangeMode,
                  enabled: canRearrange,
                  onTap: onToggleRearrange,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _PopoverTile(
                  emblem: HudEmblem.home,
                  label: 'Recenter',
                  active: false,
                  enabled: true,
                  onTap: onRecenter,
                ),
              ),
            ],
          ),
          if (syncCoordinator != null) ...<Widget>[
            const SizedBox(height: 6),
            ListenableBuilder(
              listenable: syncCoordinator!,
              builder: (BuildContext context, Widget? child) {
                final SyncCoordinator sc = syncCoordinator!;
                return _PopoverTile(
                  emblem: HudEmblem.prestige,
                  label: 'Cloud Save • ${sc.shortStatusLabel}',
                  active: sc.isSignedIn && sc.status == CloudSyncStatus.synced,
                  enabled: true,
                  onTap: () {
                    onClose();
                    sc.openCloudModal();
                  },
                );
              },
            ),
          ],
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.wellBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.wellBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                const Text(
                  'Build',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    buildInfo.fullLabel,
                    key: const Key('settings_build_version'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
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

class _PopoverTile extends StatelessWidget {
  const _PopoverTile({
    required this.emblem,
    required this.label,
    required this.active,
    required this.enabled,
    required this.onTap,
  });

  final HudEmblem emblem;
  final String label;
  final bool active;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color fg = active
        ? AppColors.amberText
        : (enabled ? AppColors.textPrimary : AppColors.textMuted);
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 42),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: active
                ? AppColors.amberFill
                : (enabled ? AppColors.cardBg : AppColors.disabledBg),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active
                  ? AppColors.goldHighlight
                  : (enabled
                      ? AppColors.brassBorder
                      : AppColors.disabledBorder),
            ),
          ),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 17,
                height: 17,
                child: CustomPaint(
                  painter: HudIconPainter(
                    emblem: emblem,
                    color: active
                        ? AppColors.amberText
                        : (enabled
                            ? AppColors.goldHighlight
                            : AppColors.textMuted),
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({
    required this.text,
    required this.borderColor,
    required this.textColor,
    super.key,
  });

  final String text;
  final Color borderColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xCC18120F),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: borderColor, width: 0.9),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: textColor,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _WellRestedBadge extends StatelessWidget {
  const _WellRestedBadge({required this.seconds});

  final double seconds;

  @override
  Widget build(BuildContext context) {
    final int mins = (seconds / 60.0).floor();
    final int secs = (seconds % 60.0).floor();
    final String secStr = secs.toString().padLeft(2, '0');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xDD173527),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFF69F0AE), width: 0.9),
      ),
      child: Text(
        'Well-Rested +25% ($mins:$secStr)',
        style: const TextStyle(
          color: Color(0xFFB9F6CA),
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _HudActionPill extends StatelessWidget {
  const _HudActionPill({
    required this.text,
    required this.borderColor,
    required this.textColor,
    required this.onTap,
    super.key,
  });

  final String text;
  final Color borderColor;
  final Color textColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(0xCC241C16),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor, width: 1.0),
          ),
          child: Text(
            text,
            style: TextStyle(
              color: textColor,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _CurioWagonPill extends StatelessWidget {
  const _CurioWagonPill({
    required this.secondsRemaining,
    required this.onTap,
  });

  final int secondsRemaining;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: const Key('hud_curio_wagon_pill'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: <Color>[Color(0xE6341C47), Color(0xE65E2D6D)],
            ),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFCE93D8), width: 1.2),
          ),
          child: Text(
            '✦ Curio Wagon • ${secondsRemaining}s',
            style: const TextStyle(
              color: Color(0xFFF3E5F5),
              fontSize: 9.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}

class _SiegeStatusPill extends StatelessWidget {
  const _SiegeStatusPill({
    required this.siege,
    required this.onTap,
  });

  final SiegeSnapshot siege;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool isActive = siege.phase == SiegePhase.active;
    final int hpPct = (siege.bossHpFraction * 100).round();
    final String label = isActive
        ? '⚔ Siege R${siege.siegeRank} • $hpPct% HP'
        : '⚠ Siege R${siege.siegeRank} ${siege.targetGateLabel} • ${siege.timerSec}s';
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: const Key('hud_siege_status_pill'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isActive
                  ? const <Color>[Color(0xE65C1212), Color(0xE68E1B1B)]
                  : const <Color>[Color(0xE64F2E08), Color(0xE678440E)],
            ),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isActive
                  ? const Color(0xFFFF5252)
                  : const Color(0xFFFFB74D),
              width: 1.3,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: isActive
                    ? const Color(0x66FF5252)
                    : const Color(0x55FFB74D),
                blurRadius: 6,
              ),
            ],
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isActive
                  ? const Color(0xFFFFEBEE)
                  : const Color(0xFFFFF3E0),
              fontSize: 9.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}

class _GoldenSightingPill extends StatelessWidget {
  const _GoldenSightingPill({
    required this.sighting,
    required this.onTap,
  });

  final GoldenSightingBannerSnapshot sighting;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: const Key('hud_golden_sighting_pill'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: <Color>[Color(0xE64F3708), Color(0xE6784B0E)],
            ),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFFFD54F), width: 1.3),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x66FFD54F),
                blurRadius: 6,
              ),
            ],
          ),
          child: Text(
            '✦ ${sighting.name} (${sighting.directionLabel}) • ${sighting.secondsRemaining}s',
            style: const TextStyle(
              color: Color(0xFFFFF3C4),
              fontSize: 9.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}

class _OfflineReportBanner extends StatelessWidget {
  const _OfflineReportBanner({
    required this.report,
    required this.onDismiss,
  });

  final OfflineCatchUpReport report;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final int mins = (report.cappedSeconds / 60.0).round();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xF0251E18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFFD54F), width: 1.4),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text(
                  'Welcome Back, Mayor!',
                  style: TextStyle(
                    color: AppColors.goldHighlight,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  '${mins}m away • +${report.housingTributeGold}g housing tribute'
                  '${report.wellRestedActivated ? ' • Well-Rested +25% XP/Gold!' : ''}',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GameActionButton(
            label: 'OK',
            compact: true,
            enabled: true,
            activeColor: AppColors.amberFill,
            activeTextColor: AppColors.amberText,
            onTap: onDismiss,
          ),
        ],
      ),
    );
  }
}
