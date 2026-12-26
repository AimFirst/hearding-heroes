import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../domain/domain.dart';
import '../state/town_view_model.dart';
import 'dungeon_side_scroller.dart';
import 'shop_tracks_section.dart';
import 'skill_tomes_section.dart';
import 'tavern_visitors_section.dart';
import 'ui_theme.dart';
import 'ui_widgets.dart';

/// Bottom contextual inspection sheet displaying details and actions for the
/// currently tapped Building, Hero, Monster, or active Set-Piece Dungeon.
class ContextualDrawer extends StatelessWidget {
  /// Creates the bottom contextual inspection drawer.
  const ContextualDrawer({
    this.sprites,
    super.key,
  });

  /// Optional preloaded sprite map forwarded to the 2D dungeon side-scroller.
  final Map<String, ui.Image>? sprites;

  @override
  Widget build(BuildContext context) {
    return Consumer<TownViewModel>(
      builder: (BuildContext context, TownViewModel vm, Widget? child) {
        final Widget? content = switch (vm.selectionType) {
          SelectionType.building when vm.selectedBuilding != null =>
            _DrawerCard(
              child: _BuildingSheet(
                building: vm.selectedBuilding!,
                onUpgradeBatch: vm.upgradeSelectedBuildingWithBatch,
                onSelectBatchMode: vm.setUpgradeBatchMode,
                onUpgradeManor: vm.upgradeSelectedCottageToManor,
                onUpgradeGrandmasterWing: vm.upgradeSelectedBuildingGrandmasterWing,
                onUnlockItem: vm.unlockItem,
                onResearch: vm.researchSkill,
                onHireVisitor: vm.hireTavernVisitor,
                onTogglePinVisitor: vm.togglePinTavernVisitor,
                onRefreshVisitors: vm.refreshTavernVisitors,
                onClaimContract: vm.claimBountyContract,
                onRerollContracts: vm.rerollBountyContracts,
                onStartFestival: vm.startTownFestival,
                onSelectHero: vm.selectHero,
                onClose: vm.clearSelection,
              ),
            ),
          SelectionType.hero when vm.selectedHero != null => _HeroSheet(
              hero: vm.selectedHero!,
              starlightPolish: vm.starlightPolish,
              isFollowingCamera: vm.isFollowingSelectedHero,
              onToggleFollowCamera: () => vm.isFollowingSelectedHero
                  ? vm.stopFollowingHero()
                  : vm.resumeFollowingSelectedHero(),
              onSetCareerGoal: (HeroClassId target) =>
                  vm.setHeroCareerGoal(vm.selectedHero!.id, target),
              onUpgradeMastery: (MasterySlot slot) =>
                  vm.upgradeHeroMastery(vm.selectedHero!.id, slot),
              onRetireHero: () => vm.retireHero(vm.selectedHero!.id),
              onSetParty: (int? partyId) =>
                  vm.setHeroParty(vm.selectedHero!.id, partyId),
              onClose: vm.clearSelection,
            ),
          SelectionType.heroRoster => _DrawerCard(
              child: _HeroRosterSheet(
                heroes: vm.rosterHeroes,
                popCap: vm.populationCap,
                openSlots: vm.openHeroSlots,
                onRecruitTap: vm.openTavernRecruitment,
                onSelectHero: (String heroId) =>
                    vm.selectHero(heroId, focusCamera: true),
                onSetHeroParty: vm.setHeroParty,
                onCycleHeroParty: vm.cycleHeroParty,
                onClose: vm.clearSelection,
              ),
            ),
          SelectionType.monster when vm.selectedMonster != null =>
            _MonsterSheet(
              monster: vm.selectedMonster!,
              onPlaceBounty: vm.placeBountyOnSelectedMonster,
              onClose: vm.clearSelection,
            ),
          SelectionType.charter => _DrawerCard(
              child: _CharterSheet(
                charter: vm.charterSnapshot,
                treasuryGold: vm.treasuryGold,
                onPromote: vm.promoteCharter,
                onOpenDungeons: vm.openDungeonList,
                onOpenPrestige: vm.openPrestigeSheet,
                onClose: vm.clearSelection,
              ),
            ),
          SelectionType.buildCatalog => _DrawerCard(
              child: _BuildCatalogSheet(
                blueprints: vm.buildableBlueprints,
                charterStarRank: vm.charterStarRank,
                onPlace: vm.startPlacingBlueprint,
                onAutoBuild: vm.autoConstructBlueprint,
                onOpenSkillTree: vm.openSkillTree,
                onClose: vm.clearSelection,
              ),
            ),
          SelectionType.prestige => _DrawerCard(
              child: _PrestigeSheet(
                snapshot: vm.prestigeSnapshot,
                onTogglePioneer: vm.togglePioneerSelection,
                onFoundNewCharter: vm.executeFoundNewCharter,
                onOpenSkillTree: vm.openSkillTree,
                onOpenDungeons: vm.openDungeonList,
                onClose: vm.clearSelection,
              ),
            ),
          SelectionType.relicVault => _DrawerCard(
              child: _RelicVaultSheet(
                vault: vm.relicVaultSnapshot,
                onToggleEquip: vm.toggleEquipRelic,
                onOpenCurioWagon: vm.openCurioWagon,
                onOpenSkillTree: vm.openSkillTree,
                onClose: vm.clearSelection,
              ),
            ),
          SelectionType.curioWagon => _DrawerCard(
              child: _CurioWagonSheet(
                wagon: vm.curioWagonSnapshot,
                onBuy: vm.buyCurioOffer,
                onTogglePin: vm.togglePinCurioOffer,
                onSummonOrRefresh: vm.summonOrRefreshCurioWagon,
                onOpenVault: vm.openRelicVault,
                onClose: vm.clearSelection,
              ),
            ),
          SelectionType.royalDeeds => _DrawerCard(
              child: _RoyalDeedsSheet(
                snapshot: vm.royalDeedsSnapshot,
                onClaimMilestone: vm.claimDeedMilestone,
                onClose: vm.clearSelection,
              ),
            ),
          SelectionType.dungeonList => _DrawerCard(
              child: _DungeonListSheet(
                dungeons: vm.dungeonPortals,
                charterStarRank: vm.charterStarRank,
                totalCleared: vm.totalDungeonsCleared,
                onSelectDungeon: (String id) =>
                    vm.selectDungeon(id, focusCamera: true),
                onClose: vm.clearSelection,
              ),
            ),
          SelectionType.dungeon when vm.selectedDungeon != null =>
            vm.selectedDungeon!.status == DungeonStatus.inProgress
                ? DungeonSideScrollerView(
                    dungeon: vm.selectedDungeon!,
                    liveSnapshotProvider: () => vm.selectedDungeon,
                    frameListenable: vm.dungeonFrameListenable,
                    sprites: sprites,
                    onSelectHero: vm.selectHero,
                    onOpenList: vm.openDungeonList,
                    onClose: vm.dismissActiveDungeonView,
                  )
                : _DrawerCard(
                    child: _DungeonSheet(
                      dungeon: vm.selectedDungeon!,
                      treasuryGold: vm.treasuryGold,
                      onSoundHorn: (int bonusGold) => vm.soundExpeditionHorn(
                        vm.selectedDungeon!.id,
                        bonusIncentiveGold: bonusGold,
                      ),
                      onCancelMuster: () =>
                          vm.cancelDungeonMuster(vm.selectedDungeon!.id),
                      onSelectHero: vm.selectHero,
                      onOpenList: vm.openDungeonList,
                      onClose: vm.clearSelection,
                    ),
                  ),
          _ when vm.isRearrangeMode || vm.pendingBuildBlueprintId != null =>
            _DrawerCard(
              child: _PlacementModeSheet(
                isRearrangeMode: vm.isRearrangeMode,
                movingBuildingId: vm.movingBuildingId,
                pendingBlueprintId: vm.pendingBuildBlueprintId,
                onCancel: vm.cancelPlacementMode,
              ),
            ),
          _
              when vm.shouldShowDockedDungeonScroller &&
                  vm.activeInProgressDungeon != null =>
            DungeonSideScrollerView(
              dungeon: vm.activeInProgressDungeon!,
              liveSnapshotProvider: () => vm.activeInProgressDungeon,
              frameListenable: vm.dungeonFrameListenable,
              sprites: sprites,
              isDocked: true,
              onSelectHero: vm.selectHero,
              onOpenList: vm.openDungeonList,
              onClose: vm.dismissActiveDungeonView,
            ),
          _ => null,
        };

        final bool dungeonLive = vm.selectionType == SelectionType.dungeon &&
            vm.selectedDungeon?.status == DungeonStatus.inProgress;
        final bool docked = vm.shouldShowDockedDungeonScroller;

        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: content == null
              ? const SizedBox.shrink()
              : SafeArea(
                  top: false,
                  child: Padding(
                    key: ValueKey<String>(
                      '${vm.selectionType.name}_${vm.selectedId}_${dungeonLive}_${docked}_${vm.isRearrangeMode}_${vm.pendingBuildBlueprintId}',
                    ),
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    child: content,
                  ),
                ),
        );
      },
    );
  }
}

class _DrawerCard extends StatelessWidget {
  const _DrawerCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xF8271F18),
            AppColors.panelBg,
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.brassBorder,
          width: 1.6,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0xAA000000),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _BuildingSheet extends StatelessWidget {
  const _BuildingSheet({
    required this.building,
    required this.onUpgradeBatch,
    required this.onSelectBatchMode,
    required this.onUpgradeManor,
    required this.onUpgradeGrandmasterWing,
    required this.onUnlockItem,
    required this.onResearch,
    required this.onHireVisitor,
    required this.onTogglePinVisitor,
    required this.onRefreshVisitors,
    required this.onClaimContract,
    required this.onRerollContracts,
    required this.onStartFestival,
    required this.onSelectHero,
    required this.onClose,
  });

  final BuildingSnapshot building;
  final VoidCallback onUpgradeBatch;
  final void Function(UpgradeBatchMode mode) onSelectBatchMode;
  final VoidCallback onUpgradeManor;
  final VoidCallback onUpgradeGrandmasterWing;
  final bool Function(String itemId) onUnlockItem;
  final bool Function(String skillId) onResearch;
  final bool Function(String visitorId) onHireVisitor;
  final bool Function(String visitorId) onTogglePinVisitor;
  final bool Function() onRefreshVisitors;
  final bool Function(String contractId) onClaimContract;
  final bool Function() onRerollContracts;
  final bool Function(TownFestivalKind kind) onStartFestival;
  final void Function(String heroId) onSelectHero;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final String subtitle = building.kind == BuildingKind.residentialLot
        ? (building.housingTier == HousingTier.emptyLot
            ? 'Available 1×1 Housing Plot (Heroes claim for 200g → +72g/m)'
            : 'Homeowner: ${building.ownerHeroName ?? 'Resident'} • '
                '+${building.housingRecoveryBonusPercent}% Recovery • '
                '+${building.passiveGoldPerMin}g/m')
        : (building.isSpecializationHall
            ? '${building.tier2ClassName ?? 'T2'} → ${building.tier3ClassName ?? 'T3'} '
                '${building.hasGrandmasterWing ? '• Grandmaster Wing ★' : ''} '
                '• +${building.passiveGoldPerMin}g/m'
            : '${building.upgradeName} • Lv.${building.upgradeLevel}'
                '${building.passiveGoldPerMin > 0 ? ' • +${building.passiveGoldPerMin}g/m' : ''}');

    final int unlockedItemCount = building.items
        .where((BuildingItemUnlockSnapshot item) => item.isUnlocked)
        .length;

    final int levelsToShow =
        building.batchUpgradeLevels > 0 ? building.batchUpgradeLevels : 1;
    final String upgradeLabel = levelsToShow > 1
        ? 'Upgrade +$levelsToShow (${AppFormatters.goldLabel(building.batchUpgradeCost)})'
        : 'Upgrade (${AppFormatters.goldLabel(building.batchUpgradeCost)})';

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 400),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DrawerHeaderBar(
            avatar: EntityAvatar.building(
              buildingId: building.id,
              kind: building.kind,
              housingTier: building.housingTier,
            ),
            title: building.name,
            subtitle: subtitle,
            onClose: onClose,
          ),
          const SizedBox(height: 8),
          Flexible(
            child: ScrollableSheetBody(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (building.tavernBoard != null) ...<Widget>[
                    TavernVisitorsSection(
                      board: building.tavernBoard!,
                      onHire: onHireVisitor,
                      onTogglePin: onTogglePinVisitor,
                      onRefresh: onRefreshVisitors,
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (building.bountyBoard != null) ...<Widget>[
                    _BountyBoardSection(
                      board: building.bountyBoard!,
                      onClaim: onClaimContract,
                      onReroll: onRerollContracts,
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (building.festivalBoard != null) ...<Widget>[
                    _TownFestivalsSection(
                      board: building.festivalBoard!,
                      onStart: onStartFestival,
                    ),
                    const SizedBox(height: 8),
                  ],
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: AppColors.cardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.wellBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          building.upgradeDescription,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'Bonus: +${building.currentBonusPercent.toStringAsFixed(1)}% '
                                    '→ +${building.batchNextBonusPercent.toStringAsFixed(1)}%',
                                    style: const TextStyle(
                                      color: AppColors.emeraldText,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  if (building.batchNextPassiveGoldPerMin > 0)
                                    Text(
                                      'Income: +${AppFormatters.goldLabel(building.passiveGoldPerMin)}/m '
                                      '→ +${AppFormatters.goldLabel(building.batchNextPassiveGoldPerMin)}/m',
                                      style: const TextStyle(
                                        color: Color(0xFFFFD54F),
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            _BatchModeToggle(
                              selected: building.batchMode,
                              onSelect: onSelectBatchMode,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        GameActionButton(
                          label: upgradeLabel,
                          enabled: building.canAffordBatchUpgrade,
                          activeColor: AppColors.amberFill,
                          activeTextColor: AppColors.amberText,
                          onTap: onUpgradeBatch,
                        ),
                      ],
                    ),
                  ),
                  if (building.canUpgradeManor ||
                      (building.isSpecializationHall &&
                          !building.hasGrandmasterWing)) ...<Widget>[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      alignment: WrapAlignment.end,
                      children: <Widget>[
                        if (building.canUpgradeManor)
                          GameActionButton(
                            label: 'Manor (${EconomySystem.manorUpgradeCost}g)',
                            compact: true,
                            enabled: true,
                            activeColor: const Color(0xFF42A5F5),
                            activeTextColor: const Color(0xFFFFFFFF),
                            onTap: onUpgradeManor,
                          ),
                        if (building.isSpecializationHall &&
                            !building.hasGrandmasterWing)
                          GameActionButton(
                            label: building.isWingSkillTreeUnlocked
                                ? 'GM Wing (4★ • ${building.grandmasterWingCost}g)'
                                : 'GM Wing (${building.requiredWingSkillNodeName ?? 'Skill Tree'})',
                            compact: true,
                            enabled: building.canUpgradeGrandmasterWing,
                            activeColor: const Color(0xFF7E57C2),
                            activeTextColor: const Color(0xFFFFFFFF),
                            onTap: onUpgradeGrandmasterWing,
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 8),
                  _HeroesInsideStrip(
                    occupants: building.occupants,
                    onSelectHero: onSelectHero,
                  ),
                  if (building.itemTracks.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 10),
                    ShopUpgradeTracksSection(
                      tracks: building.itemTracks,
                      unlockedCount: unlockedItemCount,
                      totalCount: building.items.length,
                      onUnlockItem: onUnlockItem,
                    ),
                  ],
                  if (building.skills.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 10),
                    GuildSkillTomesSection(
                      skills: building.skills,
                      onResearch: onResearch,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroesInsideStrip extends StatelessWidget {
  const _HeroesInsideStrip({
    required this.occupants,
    required this.onSelectHero,
  });

  final List<BuildingOccupantSnapshot> occupants;
  final void Function(String heroId) onSelectHero;

  @override
  Widget build(BuildContext context) {
    final String label = occupants.isEmpty
        ? 'Heroes Inside'
        : 'Heroes Inside (${occupants.length})';
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: AppColors.wellBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.wellBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              color: AppColors.goldHighlight,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: occupants.isEmpty
                ? const Text(
                    'None right now',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 10.5,
                    ),
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        for (int i = 0; i < occupants.length; i++) ...<Widget>[
                          if (i > 0) const SizedBox(width: 6),
                          _OccupantMiniPill(
                            occupant: occupants[i],
                            onTap: () => onSelectHero(occupants[i].heroId),
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _OccupantMiniPill extends StatelessWidget {
  const _OccupantMiniPill({
    required this.occupant,
    required this.onTap,
  });

  final BuildingOccupantSnapshot occupant;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String firstName = occupant.name.split(' ').first;
    final Color roleColor = switch (occupant.role) {
      HeroRole.squire => const Color(0xFF64B5F6),
      HeroRole.apprentice => const Color(0xFFCE93D8),
      HeroRole.scout => const Color(0xFF81C784),
      HeroRole.acolyte => const Color(0xFFFFD54F),
    };
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 30,
          padding: const EdgeInsets.fromLTRB(3, 2, 7, 2),
          decoration: BoxDecoration(
            color: AppColors.cardBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: roleColor.withValues(alpha: 0.7),
              width: 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              EntityAvatar.hero(role: occupant.role, size: 22),
              const SizedBox(width: 5),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    firstName,
                    maxLines: 1,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Container(
                    width: 34,
                    height: 2.5,
                    decoration: BoxDecoration(
                      color: AppColors.wellBg,
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: occupant.hpFraction.clamp(0.0, 1.0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.emerald,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BatchModeToggle extends StatelessWidget {
  const _BatchModeToggle({
    required this.selected,
    required this.onSelect,
  });

  final UpgradeBatchMode selected;
  final void Function(UpgradeBatchMode mode) onSelect;

  @override
  Widget build(BuildContext context) {
    Widget chip(UpgradeBatchMode mode, String label) {
      final bool active = mode == selected;
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => onSelect(mode),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            decoration: BoxDecoration(
              color: active ? AppColors.amberFill : const Color(0x00000000),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: active ? AppColors.amberText : AppColors.textSecondary,
                fontSize: 10,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.wellBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.wellBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          chip(UpgradeBatchMode.x1, '+1'),
          chip(UpgradeBatchMode.x5, '+5'),
          chip(UpgradeBatchMode.max, 'Max'),
        ],
      ),
    );
  }
}

class _HeroRosterSheet extends StatefulWidget {
  const _HeroRosterSheet({
    required this.heroes,
    required this.popCap,
    required this.openSlots,
    required this.onRecruitTap,
    required this.onSelectHero,
    required this.onSetHeroParty,
    required this.onCycleHeroParty,
    required this.onClose,
  });

  final List<HeroSnapshot> heroes;
  final int popCap;
  final int openSlots;
  final VoidCallback onRecruitTap;
  final void Function(String heroId) onSelectHero;
  final bool Function(String heroId, int? partyId) onSetHeroParty;
  final void Function(String heroId) onCycleHeroParty;
  final VoidCallback onClose;

  @override
  State<_HeroRosterSheet> createState() => _HeroRosterSheetState();
}

class _HeroRosterSheetState extends State<_HeroRosterSheet> {
  bool _showPartiesTab = false;

  @override
  Widget build(BuildContext context) {
    final List<HeroSnapshot> heroes = widget.heroes;
    final int popCap = widget.popCap;
    final int openSlots = widget.openSlots;
    final String recruitLabel =
        openSlots > 0 ? 'Recruit ($openSlots Open)' : 'Tavern Board';
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 390),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DrawerHeaderBar(
            avatar: const EntityAvatar.emblem(
              kind: HudEmblem.heroRoster,
              accentColor: AppColors.goldHighlight,
            ),
            title: 'Town Heroes',
            subtitle: '${heroes.length}/$popCap Roster • Group squads or tap to inspect',
            onClose: widget.onClose,
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: GameActionButton(
                  key: const Key('roster_recruit_button'),
                  label: recruitLabel,
                  compact: true,
                  enabled: true,
                  activeColor:
                      openSlots > 0 ? AppColors.amberFill : AppColors.sapphire,
                  activeTextColor: openSlots > 0
                      ? AppColors.amberText
                      : const Color(0xFFFFFFFF),
                  onTap: widget.onRecruitTap,
                ),
              ),
              const SizedBox(width: 6),
              _RosterTabPill(
                key: const Key('roster_tab_all'),
                label: 'All Heroes',
                selected: !_showPartiesTab,
                onTap: () => setState(() => _showPartiesTab = false),
              ),
              const SizedBox(width: 4),
              _RosterTabPill(
                key: const Key('roster_tab_parties'),
                label: 'Parties',
                selected: _showPartiesTab,
                onTap: () => setState(() => _showPartiesTab = true),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Flexible(
            child: ScrollableSheetBody(
              child: _showPartiesTab
                  ? _buildPartiesList(heroes)
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        for (final HeroSnapshot hero in heroes)
                          _buildHeroRow(hero),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroRow(HeroSnapshot hero) {
    final AdventuringPartyDefinition? partyDef =
        AdventuringPartyCatalog.byId(hero.partyId);
    final Color partyColor = partyDef != null
        ? Color(partyDef.colorHex)
        : AppColors.textMuted;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: ValueKey<String>('roster_hero_${hero.id}'),
        onTap: () => widget.onSelectHero(hero.id),
        child: Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.rarityBgColor(hero.rarity),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: hero.state == HeroState.knockedOut
                  ? AppColors.crimson.withValues(alpha: 0.8)
                  : (hero.rarity == HeroRarity.common
                      ? AppColors.wellBorder
                      : AppColors.rarityColor(hero.rarity)),
              width: hero.rarity == HeroRarity.common ? 1.0 : 1.4,
            ),
          ),
          child: Row(
            children: <Widget>[
              EntityAvatar.hero(
                role: hero.role,
                rarity: hero.rarity,
                size: 38,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            hero.pioneerStars > 0
                                ? '${hero.name} ${'★' * hero.pioneerStars}'
                                : hero.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (hero.rarity != HeroRarity.common) ...<Widget>[
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.rarityColor(hero.rarity)
                                  .withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: AppColors.rarityColor(hero.rarity),
                                width: 0.9,
                              ),
                            ),
                            child: Text(
                              hero.rarityLabel,
                              style: TextStyle(
                                color: AppColors.rarityColor(hero.rarity),
                                fontSize: 8,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      'Lv.${hero.level} ${hero.classDisplayName} • ${hero.pocketGold}g',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.goldHighlight,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Container(
                            height: 4.5,
                            decoration: BoxDecoration(
                              color: AppColors.wellBg,
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: hero.maxHp > 0
                                    ? (hero.currentHp / hero.maxHp)
                                        .clamp(0.0, 1.0)
                                    : 0.0,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: hero.state == HeroState.knockedOut
                                        ? AppColors.crimson
                                        : AppColors.emerald,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            hero.statusText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 9.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                key: ValueKey<String>('roster_party_btn_${hero.id}'),
                onTap: () => widget.onCycleHeroParty(hero.id),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: partyDef != null
                        ? partyColor.withValues(alpha: 0.22)
                        : AppColors.wellBg,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color: partyDef != null
                          ? partyColor
                          : AppColors.wellBorder,
                    ),
                  ),
                  child: Text(
                    partyDef != null ? 'P${partyDef.id}' : 'Solo',
                    style: TextStyle(
                      color: partyDef != null
                          ? partyColor
                          : AppColors.textMuted,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.wellBg,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: AppColors.brassBorder),
                ),
                child: const Text(
                  'Locate',
                  style: TextStyle(
                    color: AppColors.goldHighlight,
                    fontSize: 10,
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

  Widget _buildPartiesList(List<HeroSnapshot> heroes) {
    final List<HeroSnapshot> soloHeroes =
        heroes.where((HeroSnapshot h) => h.partyId == null).toList(growable: false);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final AdventuringPartyDefinition party
            in AdventuringPartyCatalog.all) ...<Widget>[
          _buildPartyCard(
            party,
            heroes
                .where((HeroSnapshot h) => h.partyId == party.id)
                .toList(growable: false),
            soloHeroes,
          ),
          const SizedBox(height: 6),
        ],
      ],
    );
  }

  Widget _buildPartyCard(
    AdventuringPartyDefinition party,
    List<HeroSnapshot> members,
    List<HeroSnapshot> soloHeroes,
  ) {
    final Color color = Color(party.colorHex);
    return Container(
      key: ValueKey<String>('party_card_${party.id}'),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'P${party.id} • ${party.name}',
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '${members.length}/${AdventuringPartyCatalog.maxPartySize}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          if (members.isEmpty)
            const Text(
              'No members yet — tap a Solo hero below to assign.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 9.5),
            )
          else
            Wrap(
              spacing: 5,
              runSpacing: 4,
              children: <Widget>[
                for (final HeroSnapshot m in members)
                  GestureDetector(
                    key: ValueKey<String>('party_remove_${m.id}'),
                    onTap: () => widget.onSetHeroParty(m.id, null),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: color, width: 0.9),
                      ),
                      child: Text(
                        '${m.name} ×',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          if (members.length < AdventuringPartyCatalog.maxPartySize &&
              soloHeroes.isNotEmpty) ...<Widget>[
            const SizedBox(height: 5),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: <Widget>[
                for (final HeroSnapshot s in soloHeroes)
                  GestureDetector(
                    key: ValueKey<String>('party_${party.id}_add_${s.id}'),
                    onTap: () => widget.onSetHeroParty(s.id, party.id),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.wellBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.wellBorder),
                      ),
                      child: Text(
                        '+ ${s.name.split(' ').first}',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 9.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _RosterTabPill extends StatelessWidget {
  const _RosterTabPill({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.amberFill : AppColors.wellBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? AppColors.goldHighlight : AppColors.wellBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.amberText : AppColors.textSecondary,
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _HeroSheet extends StatefulWidget {
  const _HeroSheet({
    required this.hero,
    required this.starlightPolish,
    required this.isFollowingCamera,
    required this.onToggleFollowCamera,
    required this.onSetCareerGoal,
    required this.onUpgradeMastery,
    required this.onRetireHero,
    required this.onSetParty,
    required this.onClose,
  });

  final HeroSnapshot hero;
  final int starlightPolish;
  final bool isFollowingCamera;
  final VoidCallback onToggleFollowCamera;
  final void Function(HeroClassId targetClassId) onSetCareerGoal;
  final bool Function(MasterySlot slot) onUpgradeMastery;
  final VoidCallback onRetireHero;
  final bool Function(int? partyId) onSetParty;
  final VoidCallback onClose;

  @override
  State<_HeroSheet> createState() => _HeroSheetState();
}

class _HeroSheetState extends State<_HeroSheet> {
  String? _selectedInfoKey;
  _DetailCardData? _cachedDetail;
  bool _confirmingRetire = false;

  @override
  void didUpdateWidget(covariant _HeroSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hero.id != oldWidget.hero.id) {
      _selectedInfoKey = null;
      _cachedDetail = null;
      _confirmingRetire = false;
      return;
    }
    if (!widget.hero.canRetire && _confirmingRetire) {
      _confirmingRetire = false;
    }
    _cachedDetail = _resolveSelectedDetail();
  }

  void _toggleInfo(String key) {
    setState(() {
      if (_selectedInfoKey == key) {
        _selectedInfoKey = null;
        _cachedDetail = null;
      } else {
        _selectedInfoKey = key;
        _cachedDetail = _resolveSelectedDetail();
      }
    });
  }

  void _clearInfo() {
    setState(() {
      _selectedInfoKey = null;
      _cachedDetail = null;
    });
  }

  _DetailCardData? _resolveSelectedDetail() {
    final String? key = _selectedInfoKey;
    if (key == null) {
      return null;
    }
    if (key.startsWith('status:')) {
      final String id = key.substring(7);
      for (final HeroStatusEffectSnapshot eff in widget.hero.statusEffects) {
        if (eff.id == id) {
          final String badge = eff.remainingSec != null
              ? 'Active: ${eff.remainingSec!.toStringAsFixed(1)}s'
              : (eff.isBuff ? 'Buff' : 'Status');
          return _DetailCardData(
            title: eff.name,
            badgeText: badge,
            badgeColor: eff.isBuff
                ? const Color(0xFF4DD0E1)
                : const Color(0xFFEF9A9A),
            description: eff.description,
          );
        }
      }
      // Keep the info card open with an Expired badge if the effect ended
      // while the user was still reading it.
      if (_cachedDetail != null) {
        return _DetailCardData(
          title: _cachedDetail!.title,
          badgeText: 'Expired',
          badgeColor: const Color(0xFF9E9E9E),
          description: _cachedDetail!.description,
        );
      }
    } else if (key.startsWith('skill:')) {
      final String id = key.substring(6);
      for (final HeroSkillSnapshot skill in widget.hero.skills) {
        if (skill.id == id) {
          final String badge = skill.isOnCooldown
              ? 'Cooldown: ${skill.cooldownRemainingSec.toStringAsFixed(1)}s / '
                  '${skill.cooldownTotalSec.toStringAsFixed(0)}s'
              : 'Ready';
          return _DetailCardData(
            title: skill.name,
            badgeText: badge,
            badgeColor: skill.isOnCooldown
                ? const Color(0xFFFFB74D)
                : const Color(0xFF81C784),
            description: skill.description,
          );
        }
      }
    } else if (key.startsWith('item:')) {
      final String slotId = key.substring(5);
      final HeroItemSlotSnapshot? slot = switch (slotId) {
        'weapon' => widget.hero.weaponSlot,
        'armor' => widget.hero.armorSlot,
        'potion' => widget.hero.potionSlot,
        'charm' => widget.hero.charmSlot,
        _ => null,
      };
      if (slot != null) {
        final Color badgeColor = slot.slotId == 'potion'
            ? (slot.isPopulated
                ? const Color(0xFF69F0AE)
                : const Color(0xFFEF9A9A))
            : (slot.isPopulated
                ? const Color(0xFFFFCA28)
                : const Color(0xFF9E9E9E));
        return _DetailCardData(
          title: slot.name,
          badgeText: slot.badgeText,
          badgeColor: badgeColor,
          description: slot.description,
        );
      }
    }
    return _cachedDetail;
  }

  @override
  Widget build(BuildContext context) {
    final HeroSnapshot hero = widget.hero;
    final double hpFrac =
        hero.maxHp > 0 ? (hero.currentHp / hero.maxHp).clamp(0.0, 1.0) : 0.0;
    final double xpFrac = hero.xpToNextLevel > 0
        ? (hero.xp / hero.xpToNextLevel).clamp(0.0, 1.0)
        : 0.0;
    final _DetailCardData? detail = _resolveSelectedDetail();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (detail != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _InlineInfoCard(
              detail: detail,
              onClose: _clearInfo,
            ),
          ),
        Flexible(
          child: _DrawerCard(
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
              DrawerHeaderBar(
                avatar: EntityAvatar.hero(
                  role: hero.role,
                  rarity: hero.rarity,
                  size: 38,
                ),
                title: hero.pioneerStars > 0
                    ? '${hero.name} ${'★' * hero.pioneerStars}'
                    : hero.name,
                subtitle: '${hero.rarityLabel} • Lv.${hero.level} ${hero.classDisplayName}'
                    '${hero.classTier > 1 ? ' (T${hero.classTier})' : ''}'
                    ' • ${hero.traitLabel}'
                    '${hero.homeName != null ? ' • ${hero.homeName}' : ''}',
                onClose: widget.onClose,
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.cardBg,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: AppColors.wellBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Status: ${hero.statusText}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.goldHighlight,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            key: const Key('hero_follow_camera_button'),
                            onTap: widget.onToggleFollowCamera,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: widget.isFollowingCamera
                                    ? const Color(0xFF4F3B12)
                                    : AppColors.wellBg,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: widget.isFollowingCamera
                                      ? AppColors.goldHighlight
                                      : AppColors.wellBorder,
                                  width: 1.0,
                                ),
                              ),
                              child: Text(
                                widget.isFollowingCamera
                                    ? 'Following'
                                    : 'Follow',
                                style: TextStyle(
                                  color: widget.isFollowingCamera
                                      ? AppColors.goldHighlight
                                      : AppColors.textSecondary,
                                  fontSize: 9.2,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (hero.state == HeroState.knockedOut ||
                        hero.statusEffects.any(
                          (StatusEffectSnapshot e) => e.id == 'recovery_nap',
                        )) ...<Widget>[
                      const SizedBox(height: 5),
                      Container(
                        key: const Key('hero_recovery_tip'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF332018),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xAAFFAB91),
                            width: 1.0,
                          ),
                        ),
                        child: const Text(
                          "Tip: Upgrade Smithy armor, stock Apothecary vials, or build Acolyte's Chapel to reduce knockouts.",
                          style: TextStyle(
                            color: Color(0xFFFFCCBC),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 3),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _StatBar(
                            label: 'HP ${hero.currentHp}/${hero.maxHp}',
                            fraction: hpFrac,
                            color: AppColors.emerald,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _StatBar(
                            label: 'XP ${hero.xp}/${hero.xpToNextLevel}',
                            fraction: xpFrac,
                            color: const Color(0xFFFFCA28),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Bag: ${hero.pocketGold}g • ATK ${hero.atk} • DEF ${hero.def}'
                      '${hero.pioneerStars > 0 ? ' • ${hero.lifetimeKills} Kills' : ''}'
                      '${hero.heirloomAtkBonus > 0 ? ' • +${hero.heirloomAtkBonus} Heirloom' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (hero.heroicQuirkName != null) ...<Widget>[
                      const SizedBox(height: 6),
                      Container(
                        key: const Key('hero_sheet_quirk_card'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4.5,
                        ),
                        decoration: BoxDecoration(
                          color: hero.isMythic
                              ? const Color(0xFF3A1638)
                              : const Color(0xFF342812),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppColors.rarityColor(hero.rarity),
                            width: hero.isMythic ? 1.3 : 1.0,
                          ),
                        ),
                        child: Text(
                          '${hero.isMythic ? '✦ Signature Quirk' : '★ Heroic Quirk'}: '
                          '${hero.heroicQuirkName} — ${hero.heroicQuirkSummary ?? ''}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: hero.isMythic
                                ? const Color(0xFFFFD6F1)
                                : AppColors.goldHighlight,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 2),
                    Row(
                      key: const Key('hero_party_selector'),
                      children: <Widget>[
                        const Text(
                          'Squad:',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 5),
                        for (final int? pid in <int?>[null, 1, 2, 3, 4]) ...<Widget>[
                          if (pid != null) const SizedBox(width: 3),
                          GestureDetector(
                            key: ValueKey<String>(
                                'hero_party_opt_${pid ?? 'solo'}'),
                            onTap: () => widget.onSetParty(pid),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: hero.partyId == pid
                                    ? (pid == null
                                        ? AppColors.amberFill
                                        : Color(AdventuringPartyCatalog.byId(
                                                    pid)!
                                                .colorHex)
                                            .withValues(alpha: 0.28))
                                    : AppColors.wellBg,
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: hero.partyId == pid
                                      ? (pid == null
                                          ? AppColors.goldHighlight
                                          : Color(AdventuringPartyCatalog.byId(
                                                  pid)!
                                              .colorHex))
                                      : AppColors.wellBorder,
                                ),
                              ),
                              child: Text(
                                pid == null ? 'Solo' : 'P$pid',
                                style: TextStyle(
                                  color: hero.partyId == pid
                                      ? (pid == null
                                          ? AppColors.amberText
                                          : Color(AdventuringPartyCatalog.byId(
                                                  pid)!
                                              .colorHex))
                                      : AppColors.textMuted,
                                  fontSize: 8.8,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (hero.hasPartySynergy) ...<Widget>[
                          const Spacer(),
                          const Text(
                            '+5% DEF/XP',
                            style: TextStyle(
                              color: AppColors.emeraldText,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              SizedBox(
                height: 42,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    const SizedBox(
                      width: 46,
                      child: Text(
                        'Gear:',
                        style: TextStyle(
                          color: Color(0xFFBCAAA4),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: <Widget>[
                            _ItemSlotTile(
                              slot: hero.weaponSlot,
                              role: hero.role,
                              selected: _selectedInfoKey == 'item:weapon',
                              onTap: () => _toggleInfo('item:weapon'),
                            ),
                            const SizedBox(width: 8),
                            _ItemSlotTile(
                              slot: hero.armorSlot,
                              role: hero.role,
                              selected: _selectedInfoKey == 'item:armor',
                              onTap: () => _toggleInfo('item:armor'),
                            ),
                            const SizedBox(width: 8),
                            _ItemSlotTile(
                              slot: hero.potionSlot,
                              role: hero.role,
                              selected: _selectedInfoKey == 'item:potion',
                              onTap: () => _toggleInfo('item:potion'),
                            ),
                            const SizedBox(width: 8),
                            _ItemSlotTile(
                              slot: hero.charmSlot,
                              role: hero.role,
                              selected: _selectedInfoKey == 'item:charm',
                              onTap: () => _toggleInfo('item:charm'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              Container(
                key: const Key('hero_mastery_section'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.cardBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.brassBorder.withValues(alpha: 0.7),
                    width: 1.0,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Expanded(
                          child: Text(
                            'Gear Mastery (Persists on Pioneer)',
                            style: TextStyle(
                              color: AppColors.goldHighlight,
                              fontSize: 9.8,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        Text(
                          '✦ ${widget.starlightPolish} Polish',
                          style: const TextStyle(
                            color: Color(0xFFFFE082),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    _MasteryRow(
                      label: 'Weapon',
                      rank: hero.weaponMasteryRank,
                      title: hero.weaponMasteryTitle,
                      bonusPercent: hero.weaponMasteryBonusPercent,
                      cost: hero.weaponMasteryCost,
                      enabled: hero.canUpgradeWeaponMastery,
                      buttonKey: const Key('hero_upgrade_weapon_mastery'),
                      onUpgrade: () =>
                          widget.onUpgradeMastery(MasterySlot.weapon),
                    ),
                    const SizedBox(height: 4),
                    _MasteryRow(
                      label: 'Armor',
                      rank: hero.armorMasteryRank,
                      title: hero.armorMasteryTitle,
                      bonusPercent: hero.armorMasteryBonusPercent,
                      cost: hero.armorMasteryCost,
                      enabled: hero.canUpgradeArmorMastery,
                      buttonKey: const Key('hero_upgrade_armor_mastery'),
                      onUpgrade: () =>
                          widget.onUpgradeMastery(MasterySlot.armor),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 32,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    const SizedBox(
                      width: 46,
                      child: Text(
                        'Effects:',
                        style: TextStyle(
                          color: Color(0xFFBCAAA4),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      child: hero.statusEffects.isEmpty
                          ? const Text(
                              'None',
                              style: TextStyle(
                                color: Color(0xFF8D7D70),
                                fontSize: 11,
                              ),
                            )
                          : SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: <Widget>[
                                  for (int i = 0;
                                      i < hero.statusEffects.length;
                                      i++) ...<Widget>[
                                    if (i > 0) const SizedBox(width: 6),
                                    _StatusEffectTile(
                                      effect: hero.statusEffects[i],
                                      selected: _selectedInfoKey ==
                                          'status:${hero.statusEffects[i].id}',
                                      onTap: () => _toggleInfo(
                                        'status:${hero.statusEffects[i].id}',
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 44,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    const SizedBox(
                      width: 46,
                      child: Text(
                        'Skills:',
                        style: TextStyle(
                          color: Color(0xFFBCAAA4),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      child: hero.skills.isEmpty
                          ? const Text(
                              'None learned yet',
                              style: TextStyle(
                                color: Color(0xFF8D7D70),
                                fontSize: 11,
                              ),
                            )
                          : SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: <Widget>[
                                  for (int i = 0;
                                      i < hero.skills.length;
                                      i++) ...<Widget>[
                                    if (i > 0) const SizedBox(width: 8),
                                    _SkillCooldownTile(
                                      skill: hero.skills[i],
                                      selected: _selectedInfoKey ==
                                          'skill:${hero.skills[i].id}',
                                      onTap: () => _toggleInfo(
                                        'skill:${hero.skills[i].id}',
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              if (hero.careerOptions.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                SizedBox(
                  height: 36,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      const SizedBox(
                        width: 46,
                        child: Text(
                          'Path:',
                          style: TextStyle(
                            color: Color(0xFFBCAAA4),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: <Widget>[
                              for (int i = 0;
                                  i < hero.careerOptions.length;
                                  i++) ...<Widget>[
                                if (i > 0) const SizedBox(width: 6),
                                _CareerOptionChip(
                                  option: hero.careerOptions[i],
                                  pocketGold: hero.pocketGold,
                                  onTap: () => widget.onSetCareerGoal(
                                    hero.careerOptions[i].classId,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 4),
              if (_confirmingRetire)
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'Retire hero? Frees slot & vacates cottage.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GameActionButton(
                      key: const Key('hero_retire_cancel_button'),
                      label: 'Cancel',
                      compact: true,
                      enabled: true,
                      activeColor: AppColors.cardBg,
                      activeTextColor: AppColors.textPrimary,
                      onTap: () => setState(() => _confirmingRetire = false),
                    ),
                    const SizedBox(width: 6),
                    GameActionButton(
                      key: const Key('hero_retire_confirm_button'),
                      label: 'Confirm Retire',
                      compact: true,
                      enabled: hero.canRetire,
                      activeColor: AppColors.crimson,
                      activeTextColor: const Color(0xFFFFFFFF),
                      onTap: () {
                        setState(() => _confirmingRetire = false);
                        widget.onRetireHero();
                      },
                    ),
                  ],
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    GameActionButton(
                      key: const Key('hero_retire_button'),
                      label: hero.canRetire
                          ? 'Retire to Countryside'
                          : 'Retire (${hero.retireBlockedReason ?? 'Unavailable'})',
                      compact: true,
                      enabled: hero.canRetire,
                      activeColor: const Color(0xFF5D3A34),
                      activeTextColor: const Color(0xFFFFE0B2),
                      onTap: () => setState(() => _confirmingRetire = true),
                    ),
                  ],
                ),
            ],
          ),
        ),
        ),
        ),
      ],
    );
  }
}

class _DetailCardData {
  const _DetailCardData({
    required this.title,
    required this.badgeText,
    required this.badgeColor,
    required this.description,
  });

  final String title;
  final String badgeText;
  final Color badgeColor;
  final String description;
}

class _InlineInfoCard extends StatelessWidget {
  const _InlineInfoCard({
    required this.detail,
    required this.onClose,
  });

  final _DetailCardData detail;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xF519130F),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: detail.badgeColor.withValues(alpha: 0.75),
          width: 1.3,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x88000000),
            blurRadius: 10,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  detail.title,
                  style: const TextStyle(
                    color: Color(0xFFFFF8E1),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: detail.badgeColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: detail.badgeColor.withValues(alpha: 0.8),
                  ),
                ),
                child: Text(
                  detail.badgeText,
                  style: TextStyle(
                    color: detail.badgeColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  key: const Key('inline_info_close'),
                  onTap: onClose,
                  child: Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFF352A21),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      '×',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        height: 1.0,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            detail.description,
            style: const TextStyle(
              color: Color(0xFFD7CCC8),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusEffectTile extends StatelessWidget {
  const _StatusEffectTile({
    required this.effect,
    required this.selected,
    required this.onTap,
  });

  final HeroStatusEffectSnapshot effect;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color accent = effect.isBuff
        ? const Color(0xFF4DD0E1)
        : const Color(0xFFEF9A9A);
    final Color borderColor = selected
        ? const Color(0xFFFFE082)
        : accent.withValues(alpha: 0.75);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: const Color(0xFF2D241C),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor, width: selected ? 2.0 : 1.3),
          ),
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: CustomPaint(
                  painter: _StatusIconPainter(effectId: effect.id),
                ),
              ),
              if (effect.remainingSec != null)
                Positioned(
                  right: 1,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xCC120E0B),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '${effect.remainingSec!.ceil()}s',
                      style: const TextStyle(
                        color: Color(0xFFFFF8E1),
                        fontSize: 8,
                        fontWeight: FontWeight.w900,
                      ),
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

class _SkillCooldownTile extends StatelessWidget {
  const _SkillCooldownTile({
    required this.skill,
    required this.selected,
    required this.onTap,
  });

  final HeroSkillSnapshot skill;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool onCd = skill.isOnCooldown;
    final Color bgColor = switch (skill.id) {
      'aegis_aura' => const Color(0xFF13485E),
      'fireball' => const Color(0xFF6B2A14),
      'frost_nova' => const Color(0xFF174A6E),
      'piercing_volley' || 'evasive_roll' || 'marked_target' =>
        const Color(0xFF1B4D2B),
      'sunbeam_heal' || 'blessing_of_haste' || 'sanctuary_ward' =>
        const Color(0xFF5A4512),
      _ => const Color(0xFF3E304F),
    };
    final Color borderColor = selected
        ? const Color(0xFFFFE082)
        : (onCd ? const Color(0xFF6E6257) : const Color(0xFF80DEEA));

    final String cdLabel = skill.cooldownRemainingSec >= 1.0
        ? '${skill.cooldownRemainingSec.ceil()}'
        : skill.cooldownRemainingSec.toStringAsFixed(1);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor, width: selected ? 2.0 : 1.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: CustomPaint(
                  painter: SkillVectorPainter(skillId: skill.id),
                ),
              ),
              if (onCd) ...<Widget>[
                Positioned.fill(
                  child: CustomPaint(
                    painter: _RadialCooldownPainter(
                      fraction: skill.cooldownFraction,
                    ),
                  ),
                ),
                Center(
                  child: Text(
                    cdLabel,
                    style: const TextStyle(
                      color: Color(0xFFFFFFFF),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      shadows: <Shadow>[
                        Shadow(
                          color: Color(0xFF000000),
                          blurRadius: 4,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RadialCooldownPainter extends CustomPainter {
  const _RadialCooldownPainter({required this.fraction});

  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final double clamped = fraction.clamp(0.0, 1.0);
    if (clamped <= 0.0) {
      return;
    }

    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = math.sqrt(
          size.width * size.width + size.height * size.height,
        ) /
        2.0;
    final Rect circleRect = Rect.fromCircle(center: center, radius: radius);

    // Sweep clockwise from 12 o'clock (-pi/2); shrinks toward 0 as skill readies.
    const double startAngle = -math.pi / 2.0;
    final double sweepAngle = math.pi * 2.0 * clamped;

    final Paint shadowPaint = Paint()
      ..color = const Color(0xBA000000)
      ..style = PaintingStyle.fill;
    canvas.drawArc(circleRect, startAngle, sweepAngle, true, shadowPaint);

    // Crisp clock hand edge indicating remaining progress.
    if (clamped < 0.995) {
      final double edgeAngle = startAngle + sweepAngle;
      final Paint handPaint = Paint()
        ..color = const Color(0x99FFFFFF)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        center,
        center + Offset(math.cos(edgeAngle) * radius, math.sin(edgeAngle) * radius),
        handPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RadialCooldownPainter oldDelegate) {
    return (oldDelegate.fraction - fraction).abs() > 0.005;
  }
}

class _StatusIconPainter extends CustomPainter {
  const _StatusIconPainter({required this.effectId});

  final String effectId;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height / 2);
    final Paint fill = Paint()..style = PaintingStyle.fill;
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.6;

    switch (effectId) {
      case 'aegis_aura':
        final Path p = Path()
          ..moveTo(c.dx, c.dy - 7)
          ..lineTo(c.dx + 6, c.dy - 4)
          ..lineTo(c.dx + 4.5, c.dy + 3)
          ..lineTo(c.dx, c.dy + 7)
          ..lineTo(c.dx - 4.5, c.dy + 3)
          ..lineTo(c.dx - 6, c.dy - 4)
          ..close();
        fill.color = const Color(0xFF26C6DA);
        stroke.color = const Color(0xFFE0F7FA);
        canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);
      case 'cozy_beds':
        // Warm pillow / bed star icon.
        fill.color = const Color(0xFFFFD54F);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c + const Offset(0, 2), width: 14, height: 7),
            const Radius.circular(2),
          ),
          fill,
        );
        fill.color = const Color(0xFFFFF8E1);
        canvas.drawCircle(c + const Offset(-3.5, -3.5), 2.5, fill);
      case 'inn_rest':
        // Emerald healing cross.
        fill.color = const Color(0xFF69F0AE);
        canvas.drawRect(Rect.fromCenter(center: c, width: 12, height: 4), fill);
        canvas.drawRect(Rect.fromCenter(center: c, width: 4, height: 12), fill);
      case 'recovery_nap':
        // Amber crescent moon.
        fill.color = const Color(0xFFFFCA28);
        canvas.drawCircle(c, 6.5, fill);
        fill.color = const Color(0xFF2D241C);
        canvas.drawCircle(c + const Offset(3.0, -2.0), 5.2, fill);
      case 'rescue_transit':
        // White cart cross + wheels.
        fill.color = const Color(0xFF8D6E63);
        canvas.drawRect(
          Rect.fromCenter(center: c, width: 14, height: 7),
          fill,
        );
        fill.color = const Color(0xFFFFFFFF);
        canvas.drawCircle(c + const Offset(-4, 5), 2.0, fill);
        canvas.drawCircle(c + const Offset(4, 5), 2.0, fill);
      case 'knocked_out':
        // Dizzy coral X / swirl.
        stroke.color = const Color(0xFFEF5350);
        stroke.strokeWidth = 2.2;
        canvas.drawLine(c + const Offset(-5, -5), c + const Offset(5, 5), stroke);
        canvas.drawLine(c + const Offset(5, -5), c + const Offset(-5, 5), stroke);
      case 'level_up_glow':
        // Gold upward chevron.
        stroke.color = const Color(0xFFFFEA00);
        stroke.strokeWidth = 2.2;
        canvas.drawLine(c + const Offset(-6, 3), c + const Offset(0, -4), stroke);
        canvas.drawLine(c + const Offset(0, -4), c + const Offset(6, 3), stroke);
      case 'frost_slow':
        // Icy cyan 6-point snowflake.
        stroke.color = const Color(0xFF80D8FF);
        stroke.strokeWidth = 1.8;
        for (int i = 0; i < 3; i++) {
          final double a = (i / 3.0) * math.pi;
          final Offset d = Offset(math.cos(a) * 7.5, math.sin(a) * 7.5);
          canvas.drawLine(c - d, c + d, stroke);
        }
        fill.color = const Color(0xFFE1F5FE);
        canvas.drawCircle(c, 2.2, fill);
      case 'bounty_marked':
        // Orange/gold waving bounty pennant flag.
        fill.color = const Color(0xFF8D6E63);
        canvas.drawRect(
          Rect.fromLTWH(c.dx - 5, c.dy - 7, 1.8, 14),
          fill,
        );
        final Path flag = Path()
          ..moveTo(c.dx - 3.2, c.dy - 7)
          ..lineTo(c.dx + 7, c.dy - 3.5)
          ..lineTo(c.dx - 3.2, c.dy + 0.5)
          ..close();
        fill.color = const Color(0xFFFF9800);
        stroke.color = const Color(0xFFFFE082);
        stroke.strokeWidth = 1.1;
        canvas.drawPath(flag, fill);
        canvas.drawPath(flag, stroke);
      case 'engaged':
        // Crossed combat blades.
        stroke.color = const Color(0xFFEF9A9A);
        stroke.strokeWidth = 2.0;
        canvas.drawLine(c + const Offset(-6, 6), c + const Offset(6, -6), stroke);
        canvas.drawLine(c + const Offset(6, 6), c + const Offset(-6, -6), stroke);
        fill.color = const Color(0xFFFFCA28);
        canvas.drawCircle(c, 2.0, fill);
      case 'well_rested':
      case 'pastry_haste':
      case 'blessing_of_haste':
        fill.color = const Color(0xFFFFD54F);
        canvas.drawCircle(c, 6.0, fill);
      case 'sanctuary_ward':
      case 'housing_bonus':
        fill.color = const Color(0xFF81C784);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: 12, height: 10),
            const Radius.circular(3),
          ),
          fill,
        );
      case 'marked_target':
      case 'thorny_bulwark':
        stroke.color = effectId == 'marked_target'
            ? const Color(0xFFEF5350)
            : const Color(0xFF66BB6A);
        stroke.strokeWidth = 2.0;
        canvas.drawCircle(c, 6.5, stroke);
      default:
        fill.color = const Color(0xFF80DEEA);
        canvas.drawCircle(c, 5.0, fill);
    }
  }

  @override
  bool shouldRepaint(covariant _StatusIconPainter oldDelegate) {
    return oldDelegate.effectId != effectId;
  }
}

class _MasteryRow extends StatelessWidget {
  const _MasteryRow({
    required this.label,
    required this.rank,
    required this.title,
    required this.bonusPercent,
    required this.cost,
    required this.enabled,
    required this.buttonKey,
    required this.onUpgrade,
  });

  final String label;
  final int rank;
  final String title;
  final int bonusPercent;
  final int? cost;
  final bool enabled;
  final Key buttonKey;
  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    final Color tint = rank > 0
        ? Color(GearMasteryCatalog.byRank(rank).tintColorHex)
        : AppColors.textSecondary;
    final String btnLabel = cost == null ? 'MAX' : '+1 (${cost}p)';
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            '$label: R$rank $title (+$bonusPercent%)',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: tint,
              fontSize: 10.0,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 6),
        GameActionButton(
          key: buttonKey,
          label: btnLabel,
          compact: true,
          enabled: enabled && cost != null,
          activeColor: AppColors.amberFill,
          activeTextColor: AppColors.amberText,
          onTap: onUpgrade,
        ),
      ],
    );
  }
}

class _MonsterSheet extends StatefulWidget {
  const _MonsterSheet({
    required this.monster,
    required this.onPlaceBounty,
    required this.onClose,
  });

  final MonsterSnapshot monster;
  final VoidCallback onPlaceBounty;
  final VoidCallback onClose;

  @override
  State<_MonsterSheet> createState() => _MonsterSheetState();
}

class _MonsterSheetState extends State<_MonsterSheet> {
  String? _selectedEffectId;
  _DetailCardData? _cachedDetail;

  @override
  void didUpdateWidget(covariant _MonsterSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.monster.id != oldWidget.monster.id) {
      _selectedEffectId = null;
      _cachedDetail = null;
      return;
    }
    _cachedDetail = _resolveSelectedDetail();
  }

  void _toggleEffect(String id) {
    setState(() {
      if (_selectedEffectId == id) {
        _selectedEffectId = null;
        _cachedDetail = null;
      } else {
        _selectedEffectId = id;
        _cachedDetail = _resolveSelectedDetail();
      }
    });
  }

  void _clearInfo() {
    setState(() {
      _selectedEffectId = null;
      _cachedDetail = null;
    });
  }

  _DetailCardData? _resolveSelectedDetail() {
    final String? id = _selectedEffectId;
    if (id == null) {
      return null;
    }
    for (final StatusEffectSnapshot eff in widget.monster.statusEffects) {
      if (eff.id == id) {
        final String badge = eff.remainingSec != null
            ? 'Active: ${eff.remainingSec!.toStringAsFixed(1)}s'
            : 'Active';
        return _DetailCardData(
          title: eff.name,
          badgeText: badge,
          badgeColor: eff.id == 'frost_slow'
              ? const Color(0xFF4DD0E1)
              : (eff.id == 'bounty_marked'
                  ? const Color(0xFFFFB74D)
                  : const Color(0xFFEF9A9A)),
          description: eff.description,
        );
      }
    }
    if (_cachedDetail != null) {
      return _DetailCardData(
        title: _cachedDetail!.title,
        badgeText: 'Expired',
        badgeColor: const Color(0xFF9E9E9E),
        description: _cachedDetail!.description,
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final MonsterSnapshot monster = widget.monster;
    final double hpFrac = monster.maxHp > 0
        ? (monster.currentHp / monster.maxHp).clamp(0.0, 1.0)
        : 0.0;
    final _DetailCardData? detail = _resolveSelectedDetail();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (detail != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _InlineInfoCard(
              detail: detail,
              onClose: _clearInfo,
            ),
          ),
        _DrawerCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              DrawerHeaderBar(
                avatar: EntityAvatar.monster(
                  archetypeId: monster.archetypeId,
                  isElite: monster.isElite,
                ),
                title: monster.isElite ? '${monster.name} (Elite)' : monster.name,
                subtitle:
                    'Lv.${monster.level} • Ring ${monster.ring} • ATK ${monster.atk} • DEF ${monster.def}',
                onClose: widget.onClose,
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.cardBg,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: AppColors.wellBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _StatBar(
                      label: 'HP ${monster.currentHp}/${monster.maxHp}'
                          '${monster.isSlowed ? ' (Chilled)' : ''}',
                      fraction: hpFrac,
                      color: AppColors.crimson,
                    ),
                    if (monster.isSiegeBoss) ...<Widget>[
                      const SizedBox(height: 6),
                      Container(
                        key: const Key('monster_siege_boss_badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF431515),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFFFF5252),
                            width: 1.2,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              '⚔ Siege Rank ${monster.siegeRank} Boss • '
                              'Victory: +${monster.siegeShardReward}◆ Boss Shards & +${monster.siegeTreasuryReward}g Treasury',
                              style: const TextStyle(
                                color: Color(0xFFFFCDD2),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Town defenders are rallying automatically!',
                              key: Key('siege_auto_rally_status'),
                              style: TextStyle(
                                color: Color(0xFFFFE082),
                                fontSize: 9.2,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (monster.isGoldenSighting) ...<Widget>[
                      const SizedBox(height: 6),
                      Container(
                        key: const Key('monster_golden_sighting_badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF3E2D0A),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFFFFD54F),
                            width: 1.1,
                          ),
                        ),
                        child: Text(
                          '✦ Flees in ${monster.escapeTimerRemaining.ceil().clamp(0, 600)}s • '
                          'Reward: +${monster.starlightPolishReward} Starlight Polish & Gilded Fortune!',
                          style: const TextStyle(
                            color: Color(0xFFFFF3C4),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 32,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: <Widget>[
                          const SizedBox(
                            width: 46,
                            child: Text(
                              'Effects:',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Expanded(
                            child: monster.statusEffects.isEmpty
                                ? const Text(
                                    'None',
                                    style: TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 11,
                                    ),
                                  )
                                : SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: <Widget>[
                                        for (int i = 0;
                                            i < monster.statusEffects.length;
                                            i++) ...<Widget>[
                                          if (i > 0) const SizedBox(width: 6),
                                          _StatusEffectTile(
                                            effect: monster.statusEffects[i],
                                            selected: _selectedEffectId ==
                                                monster.statusEffects[i].id,
                                            onTap: () => _toggleEffect(
                                              monster.statusEffects[i].id,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.wellBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.wellBorder),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Reward: ${monster.xpReward} XP • ${monster.goldDrop}g',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (monster.hasBountyFlag)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF5D3A1A),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFFB74D)),
                        ),
                        child: Text(
                          'Bounty Active (+${monster.bountyBonus}g)',
                          style: const TextStyle(
                            color: Color(0xFFFFCC80),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      )
                    else
                      GameActionButton(
                        label: 'Place Bounty Flag (${monster.bountyCost}g)',
                        compact: true,
                        enabled: monster.canAffordBounty,
                        activeColor: const Color(0xFFE68A2E),
                        activeTextColor: AppColors.amberText,
                        onTap: widget.onPlaceBounty,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatBar extends StatelessWidget {
  const _StatBar({
    required this.label,
    required this.fraction,
    required this.color,
  });

  final String label;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFFF5EFE6),
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        Container(
          height: 7,
          decoration: BoxDecoration(
            color: const Color(0xFF3E342C),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: fraction,
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ItemSlotTile extends StatelessWidget {
  const _ItemSlotTile({
    required this.slot,
    required this.role,
    required this.selected,
    required this.onTap,
  });

  final HeroItemSlotSnapshot slot;
  final HeroRole role;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color bgColor = slot.isPopulated
        ? (slot.slotId == 'potion'
            ? const Color(0xFF1A3A2B)
            : const Color(0xFF34271B))
        : const Color(0xFF211C18);
    final Color borderColor = selected
        ? const Color(0xFFFFE082)
        : (slot.isPopulated
            ? (slot.slotId == 'potion'
                ? const Color(0xFF69F0AE)
                : (slot.slotId == 'charm'
                    ? const Color(0xFFCE93D8)
                    : const Color(0xFFD4A037)))
            : const Color(0xFF4F443A));

    final ItemType itemType = switch (slot.slotId) {
      'weapon' => ItemType.weapon,
      'armor' => ItemType.armor,
      'charm' => ItemType.charm,
      _ => ItemType.consumable,
    };

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor, width: selected ? 2.0 : 1.5),
          ),
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: slot.isPopulated
                      ? Image.asset(
                          resolveItemSpritePath(
                            itemId: slot.itemId,
                            type: itemType,
                            role: role,
                          ),
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                          errorBuilder: (
                            BuildContext context,
                            Object error,
                            StackTrace? stackTrace,
                          ) {
                            return CustomPaint(
                              painter: _ItemIconPainter(
                                slotId: slot.slotId,
                                itemId: slot.itemId,
                                isPopulated: slot.isPopulated,
                                role: role,
                              ),
                            );
                          },
                        )
                      : CustomPaint(
                          painter: _ItemIconPainter(
                            slotId: slot.slotId,
                            itemId: slot.itemId,
                            isPopulated: slot.isPopulated,
                            role: role,
                          ),
                        ),
                ),
              ),
              if (slot.count != null && slot.maxCount != null)
                Positioned(
                  right: 2,
                  bottom: 1,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 3, vertical: 0.5),
                    decoration: BoxDecoration(
                      color: const Color(0xD9120E0B),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      '${slot.count}/${slot.maxCount}',
                      style: TextStyle(
                        color: slot.isPopulated
                            ? const Color(0xFFB9F6CA)
                            : const Color(0xFF9E8D7B),
                        fontSize: 8.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                )
              else if (slot.isPopulated)
                Positioned(
                  right: 3,
                  top: 3,
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: _tierDotColor(slot.itemId),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF1A1410),
                        width: 0.8,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Color _tierDotColor(String? itemId) {
    if (itemId == 'wpn_reinf_blade' || itemId == 'wpn_runed_wand') {
      return const Color(0xFF40C4FF);
    }
    return const Color(0xFFFFD54F);
  }
}

class _ItemIconPainter extends CustomPainter {
  const _ItemIconPainter({
    required this.slotId,
    required this.itemId,
    required this.isPopulated,
    required this.role,
  });

  final String slotId;
  final String? itemId;
  final bool isPopulated;
  final HeroRole role;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height / 2);
    final Paint fill = Paint()..style = PaintingStyle.fill;
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.6;

    if (slotId == 'weapon') {
      _paintWeapon(canvas, c, fill, stroke);
    } else if (slotId == 'armor') {
      _paintArmor(canvas, c, fill, stroke);
    } else if (slotId == 'charm') {
      final Path gem = Path()
        ..moveTo(c.dx, c.dy - 10)
        ..lineTo(c.dx + 8, c.dy)
        ..lineTo(c.dx, c.dy + 10)
        ..lineTo(c.dx - 8, c.dy)
        ..close();
      fill.color =
          isPopulated ? const Color(0xFFBA68C8) : const Color(0xFF5D534B);
      stroke.color =
          isPopulated ? const Color(0xFFE1BEE7) : const Color(0xFF8C7E71);
      canvas.drawPath(gem, fill);
      canvas.drawPath(gem, stroke);
      if (isPopulated) {
        fill.color = const Color(0xFFFFF176);
        canvas.drawCircle(c + const Offset(-2, -3), 2.2, fill);
      }
    } else {
      _paintPotion(canvas, c, fill, stroke);
    }
  }

  void _paintWeapon(Canvas canvas, Offset c, Paint fill, Paint stroke) {
    if (role == HeroRole.squire) {
      // Diagonal sword.
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(math.pi / 4.0);
      final Color bladeColor = switch (itemId) {
        'wpn_bronze_sword' => const Color(0xFFE09F5A),
        'wpn_reinf_blade' => const Color(0xFFE3F2FD),
        _ => const Color(0xFF6B5E53),
      };
      final Color guardColor = isPopulated
          ? const Color(0xFFFFCA28)
          : const Color(0xFF5A4E44);
      final Path blade = Path()
        ..moveTo(0, -14)
        ..lineTo(3.2, -9)
        ..lineTo(3.2, 5)
        ..lineTo(-3.2, 5)
        ..lineTo(-3.2, -9)
        ..close();
      fill.color = bladeColor;
      stroke.color = isPopulated
          ? const Color(0xFF2B1D12)
          : const Color(0xFF433930);
      canvas.drawPath(blade, fill);
      canvas.drawPath(blade, stroke);
      // Crossguard & hilt
      fill.color = guardColor;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-6.5, 4, 13, 3.2),
          const Radius.circular(1.5),
        ),
        fill,
      );
      fill.color = const Color(0xFF6D4C41);
      canvas.drawRect(const Rect.fromLTWH(-1.6, 7.2, 3.2, 5.5), fill);
      canvas.restore();
      return;
    }

    // Diagonal mage staff / wand.
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(math.pi / 4.0);
    fill.color = switch (itemId) {
      'wpn_oak_staff' => const Color(0xFF8D6E63),
      'wpn_runed_wand' => const Color(0xFF7E57C2),
      _ => const Color(0xFF5A4E44),
    };
    stroke.color = isPopulated
        ? const Color(0xFF2B1D12)
        : const Color(0xFF433930);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-2.0, -7, 4.0, 20),
        const Radius.circular(1.5),
      ),
      fill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-2.0, -7, 4.0, 20),
        const Radius.circular(1.5),
      ),
      stroke,
    );
    if (isPopulated) {
      final Color orbColor = itemId == 'wpn_runed_wand'
          ? const Color(0xFF40C4FF)
          : const Color(0xFF26C6DA);
      fill.color = orbColor.withValues(alpha: 0.35);
      canvas.drawCircle(const Offset(0, -10), 6.5, fill);
      fill.color = orbColor;
      canvas.drawCircle(const Offset(0, -10), 4.2, fill);
      canvas.drawCircle(const Offset(0, -10), 4.2, stroke);
    } else {
      fill.color = const Color(0xFF6D5F53);
      canvas.drawCircle(const Offset(0, -9.5), 3.0, fill);
    }
    canvas.restore();
  }

  void _paintArmor(Canvas canvas, Offset c, Paint fill, Paint stroke) {
    if (itemId == 'arm_bronze_buckler') {
      // Cast bronze buckler with central boss and rivets.
      fill.color = const Color(0xFFD98A3C);
      stroke.color = const Color(0xFF3E2723);
      canvas.drawCircle(c, 12.0, fill);
      canvas.drawCircle(c, 12.0, stroke);
      stroke.color = const Color(0xFFFFE082);
      canvas.drawCircle(c, 8.8, stroke);
      fill.color = const Color(0xFFFFCA28);
      canvas.drawCircle(c, 4.0, fill);
      return;
    }

    if (itemId == 'arm_apprentice_robe') {
      // Mystic purple robe with gold trim.
      final Path robe = Path()
        ..moveTo(c.dx - 5, c.dy - 10)
        ..lineTo(c.dx + 5, c.dy - 10)
        ..lineTo(c.dx + 12, c.dy - 3)
        ..lineTo(c.dx + 9, c.dy + 1)
        ..lineTo(c.dx + 7, c.dy - 1)
        ..lineTo(c.dx + 9, c.dy + 11)
        ..lineTo(c.dx - 9, c.dy + 11)
        ..lineTo(c.dx - 7, c.dy - 1)
        ..lineTo(c.dx - 9, c.dy + 1)
        ..lineTo(c.dx - 12, c.dy - 3)
        ..close();
      fill.color = const Color(0xFF7B42BC);
      stroke.color = const Color(0xFFFFD54F);
      canvas.drawPath(robe, fill);
      canvas.drawPath(robe, stroke);
      fill.color = const Color(0xFF40C4FF);
      canvas.drawCircle(c + const Offset(0, -4), 2.5, fill);
      return;
    }

    // Muted starter cloth tunic silhouette.
    final Path tunic = Path()
      ..moveTo(c.dx - 5, c.dy - 9)
      ..lineTo(c.dx + 5, c.dy - 9)
      ..lineTo(c.dx + 11, c.dy - 3)
      ..lineTo(c.dx + 8, c.dy + 1)
      ..lineTo(c.dx + 6, c.dy - 1)
      ..lineTo(c.dx + 6.5, c.dy + 10)
      ..lineTo(c.dx - 6.5, c.dy + 10)
      ..lineTo(c.dx - 6, c.dy - 1)
      ..lineTo(c.dx - 8, c.dy + 1)
      ..lineTo(c.dx - 11, c.dy - 3)
      ..close();
    fill.color = const Color(0xFF5A4E44);
    stroke.color = const Color(0xFF3B322B);
    canvas.drawPath(tunic, fill);
    canvas.drawPath(tunic, stroke);
  }

  void _paintPotion(Canvas canvas, Offset c, Paint fill, Paint stroke) {
    // Cork stopper
    fill.color = isPopulated
        ? const Color(0xFFC59B6D)
        : const Color(0xFF5A4E44);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: c + const Offset(0, -11), width: 6.5, height: 4),
        const Radius.circular(1),
      ),
      fill,
    );

    // Bottle neck
    fill.color = isPopulated
        ? const Color(0x55B2EBF2)
        : const Color(0x336D5F53);
    stroke.color = isPopulated
        ? const Color(0xFFB2EBF2)
        : const Color(0xFF6B5E53);
    canvas.drawRect(
      Rect.fromCenter(center: c + const Offset(0, -7), width: 6.5, height: 5),
      fill,
    );

    // Round flask body
    final Offset bulbCenter = c + const Offset(0, 3);
    canvas.drawCircle(bulbCenter, 10.0, fill);
    if (isPopulated) {
      // Glowing crimson healing draught inside the lower flask.
      fill.color = const Color(0xFFE53935);
      canvas.drawArc(
        Rect.fromCircle(center: bulbCenter, radius: 8.4),
        0.15,
        math.pi - 0.3,
        false,
        fill,
      );
      fill.color = const Color(0xFFFF8A80);
      canvas.drawOval(
        Rect.fromCenter(
          center: bulbCenter + const Offset(-2.5, 1.5),
          width: 4.5,
          height: 3.0,
        ),
        fill,
      );
    }
    canvas.drawCircle(bulbCenter, 10.0, stroke);
    // Glass glint
    stroke.color = isPopulated
        ? const Color(0xBBFFFFFF)
        : const Color(0x55FFFFFF);
    stroke.strokeWidth = 1.4;
    canvas.drawArc(
      Rect.fromCircle(center: bulbCenter, radius: 7.0),
      -2.5,
      0.9,
      false,
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _ItemIconPainter oldDelegate) {
    return oldDelegate.slotId != slotId ||
        oldDelegate.itemId != itemId ||
        oldDelegate.isPopulated != isPopulated ||
        oldDelegate.role != role;
  }
}

class _CharterSheet extends StatelessWidget {
  const _CharterSheet({
    required this.charter,
    required this.treasuryGold,
    required this.onPromote,
    required this.onOpenDungeons,
    required this.onOpenPrestige,
    required this.onClose,
  });

  final CharterSnapshot charter;
  final int treasuryGold;
  final VoidCallback onPromote;
  final VoidCallback onOpenDungeons;
  final VoidCallback onOpenPrestige;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final bool isMax = charter.nextStarRank == null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DrawerHeaderBar(
          avatar: const EntityAvatar.emblem(
            kind: HudEmblem.charter,
            accentColor: Color(0xFFFFD54F),
          ),
          title: '${charter.currentStarRank}-Star: ${charter.currentTitle}',
          subtitle:
              'Grid ${charter.gridSize}×${charter.gridSize} • Pop ${charter.heroCount}/${charter.populationCap} • ${charter.bossShards} Boss Shards',
          onClose: onClose,
        ),
        const SizedBox(height: 8),
        if (isMax) ...<Widget>[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.cardBg,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: AppColors.emerald.withValues(alpha: 0.6),
              ),
            ),
            child: const Text(
              'Royal Charter attained! Vanquish the Regional Apex Sovereign to Found a New Charter with your Pioneer Caravan.',
              style: TextStyle(color: AppColors.emeraldText, fontSize: 11.5),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: GameActionButton(
              label: 'Prestige & Caravan',
              enabled: true,
              activeColor: AppColors.amethystFill,
              activeTextColor: const Color(0xFFFFFFFF),
              onTap: onOpenPrestige,
            ),
          ),
        ] else ...<Widget>[
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: AppColors.cardBg,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: AppColors.wellBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Next Promotion: ${charter.nextStarRank}-Star ${charter.nextTitle} '
                  '(${charter.nextGridSize}x${charter.nextGridSize}, Pop ${charter.nextPopulationCap})',
                  style: const TextStyle(
                    color: AppColors.goldHighlight,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  charter.nextUnlocksSummary ?? '',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10.5,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 3),
                  decoration: BoxDecoration(
                    color: AppColors.wellBg,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: AppColors.wellBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      RequirementProgressRow(
                        label:
                            'Treasury Gold: ${AppFormatters.commaInt(treasuryGold)}g / ${AppFormatters.commaInt(charter.nextGoldCost ?? 0)}g',
                        met: charter.goldReady,
                        progress: (charter.nextGoldCost ?? 0) > 0
                            ? treasuryGold / charter.nextGoldCost!
                            : 1.0,
                      ),
                      RequirementProgressRow(
                        label:
                            'Boss Shards: ${charter.bossShards} / ${charter.nextBossShardCost}',
                        met: charter.shardsReady,
                        progress: (charter.nextBossShardCost ?? 0) > 0
                            ? charter.bossShards / charter.nextBossShardCost!
                            : 1.0,
                      ),
                      if ((charter.requiredHeroCount ?? 0) > 0)
                        RequirementProgressRow(
                          label:
                              'Heroes Lv.${charter.requiredHeroLevel}+: ${charter.qualifyingHeroCount}/${charter.requiredHeroCount}',
                          met: charter.heroesReady,
                          progress: (charter.qualifyingHeroCount ?? 0) /
                              charter.requiredHeroCount!,
                        ),
                      if ((charter.requiredCottages ?? 0) > 0)
                        RequirementProgressRow(
                          label:
                              'Hero Cottages: ${charter.builtCottages}/${charter.requiredCottages}',
                          met: charter.cottagesReady,
                          progress: charter.builtCottages /
                              charter.requiredCottages!,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (!charter.shardsReady) ...<Widget>[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF281F2E),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.amethyst.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      "Earn Boss Shards by clearing Set-Piece Dungeons (e.g. Boar's Hollow).",
                      style: TextStyle(
                        color: AppColors.amethyst,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GameActionButton(
                    label: 'Dungeons',
                    compact: true,
                    enabled: true,
                    activeColor: AppColors.amethystFill,
                    activeTextColor: const Color(0xFFFFFFFF),
                    onTap: onOpenDungeons,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: GameActionButton(
              label: 'Promote to ${charter.nextStarRank}★ Charter',
              enabled: charter.canPromote,
              activeColor: AppColors.amberFill,
              activeTextColor: AppColors.amberText,
              onTap: onPromote,
            ),
          ),
        ],
      ],
    );
  }
}

class _BuildCatalogSheet extends StatelessWidget {
  const _BuildCatalogSheet({
    required this.blueprints,
    required this.charterStarRank,
    required this.onPlace,
    required this.onAutoBuild,
    required this.onOpenSkillTree,
    required this.onClose,
  });

  final List<BuildableBlueprintSnapshot> blueprints;
  final int charterStarRank;
  final void Function(String blueprintId) onPlace;
  final void Function(String blueprintId) onAutoBuild;
  final VoidCallback onOpenSkillTree;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 360),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DrawerHeaderBar(
            avatar: const EntityAvatar.emblem(
              kind: HudEmblem.build,
              accentColor: Color(0xFF81C784),
            ),
            title: 'Town Construction Catalog',
            subtitle: 'Current Rank: $charterStarRank-Star Charter',
            onClose: onClose,
          ),
          const SizedBox(height: 8),
          Flexible(
            child: ScrollableSheetBody(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (final BuildableBlueprintSnapshot bp in blueprints)
                    Container(
                      margin: const EdgeInsets.only(bottom: 7),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.cardBg,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: bp.canBuild
                              ? AppColors.emerald
                              : AppColors.wellBorder,
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          EntityAvatar.building(
                            buildingId: bp.id,
                            kind: bp.kind,
                            size: 40,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  '${bp.name} (${bp.widthTiles}x${bp.heightTiles})'
                                  '${bp.maxCount > 1 ? ' [${bp.builtCount}/${bp.maxCount}]' : ''}',
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  !bp.isSkillTreeUnlocked
                                      ? 'Unlock in Skill Tree: ${bp.requiredSkillNodeName}'
                                      : (bp.isUnlocked
                                          ? bp.description
                                          : 'Unlocks at ${bp.requiredCharterStar}-Star Charter'),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: !bp.isSkillTreeUnlocked
                                        ? AppColors.amethyst
                                        : AppColors.textSecondary,
                                    fontSize: 10,
                                  ),
                                ),
                                if (bp.basePassiveGoldPerMin > 0)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      '+${bp.basePassiveGoldPerMin}g/m passive income',
                                      style: const TextStyle(
                                        color: Color(0xFFFFD54F),
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (bp.builtCount >= bp.maxCount)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.emeraldBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppColors.emerald),
                              ),
                              child: const Text(
                                'Built ✓',
                                style: TextStyle(
                                  color: Color(0xFFC8E6C9),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            )
                          else if (!bp.isSkillTreeUnlocked)
                            GameActionButton(
                              label: 'Skill Tree',
                              compact: true,
                              enabled: true,
                              activeColor: AppColors.amethystFill,
                              activeTextColor: const Color(0xFFFFFFFF),
                              onTap: onOpenSkillTree,
                            )
                          else ...<Widget>[
                            GameActionButton(
                              label: 'Place (${bp.buildCost}g)',
                              compact: true,
                              enabled: bp.canBuild,
                              activeColor: AppColors.sapphire,
                              activeTextColor: const Color(0xFFFFFFFF),
                              onTap: () => onPlace(bp.id),
                            ),
                            const SizedBox(width: 4),
                            GameActionButton(
                              label: 'Auto',
                              compact: true,
                              enabled: bp.canBuild,
                              activeColor: AppColors.amberFill,
                              activeTextColor: AppColors.amberText,
                              onTap: () => onAutoBuild(bp.id),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlacementModeSheet extends StatelessWidget {
  const _PlacementModeSheet({
    required this.isRearrangeMode,
    required this.movingBuildingId,
    required this.pendingBlueprintId,
    required this.onCancel,
  });

  final bool isRearrangeMode;
  final String? movingBuildingId;
  final String? pendingBlueprintId;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final String title = isRearrangeMode
        ? 'Layout Rearrange Mode'
        : 'Construct Building';
    final String hint = isRearrangeMode
        ? (movingBuildingId == null
            ? 'Tap any town building to pick it up.'
            : 'Tap any highlighted open plot inside town walls to relocate it.')
        : 'Tap any highlighted open plot inside town walls to build.';

    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFFFFE082),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                hint,
                style: const TextStyle(color: Color(0xFFF5EFE6), fontSize: 11),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        GameActionButton(
          label: 'Cancel',
          compact: true,
          enabled: true,
          activeColor: const Color(0xFF6D4C41),
          activeTextColor: AppColors.textPrimary,
          onTap: onCancel,
        ),
      ],
    );
  }
}

class _CareerOptionChip extends StatelessWidget {
  const _CareerOptionChip({
    required this.option,
    required this.pocketGold,
    required this.onTap,
  });

  final CareerOptionSnapshot option;
  final int pocketGold;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool enabled = option.isBuildingMet && option.isWingMet;
    final String sub = option.isSelected
        ? (option.isUnlocked
            ? 'Goal $pocketGold/${option.crestCost}g'
            : (option.lockReason ?? 'Locked'))
        : (option.lockReason ?? '${option.crestCost}g Crest');

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: option.isSelected
                ? const Color(0xFF4A3712)
                : (enabled
                    ? const Color(0xFF2D241C)
                    : const Color(0xFF201A14)),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: option.isSelected
                  ? const Color(0xFFFFD54F)
                  : (enabled
                      ? const Color(0xFF7D6242)
                      : const Color(0xFF453B31)),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'T${option.tier} ${option.displayName}',
                style: TextStyle(
                  color: enabled
                      ? const Color(0xFFFFF8E1)
                      : const Color(0xFF8C7B6B),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                sub,
                style: TextStyle(
                  color: option.isSelected
                      ? const Color(0xFFFFE082)
                      : const Color(0xFFBCAAA4),
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DungeonListSheet extends StatelessWidget {
  const _DungeonListSheet({
    required this.dungeons,
    required this.charterStarRank,
    required this.totalCleared,
    required this.onSelectDungeon,
    required this.onClose,
  });

  final List<DungeonPortalSnapshot> dungeons;
  final int charterStarRank;
  final int totalCleared;
  final void Function(String dungeonId) onSelectDungeon;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 350),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DrawerHeaderBar(
            avatar: const EntityAvatar.emblem(
              kind: HudEmblem.dungeons,
              accentColor: Color(0xFFCE93D8),
            ),
            title: 'Set-Piece Dungeons',
            subtitle: '$charterStarRank★ Charter • $totalCleared Clears',
            onClose: onClose,
          ),
          const SizedBox(height: 8),
          Flexible(
            child: ScrollableSheetBody(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (final DungeonPortalSnapshot d in dungeons)
                    Container(
                      margin: const EdgeInsets.only(bottom: 7),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.cardBg,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: d.isUnlocked
                              ? Color(d.accentColorHex).withValues(alpha: 0.75)
                              : AppColors.wellBorder,
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          EntityAvatar.monster(
                            archetypeId: d.bossId,
                            isElite: true,
                            size: 40,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  '${d.name} (Lv.${d.recommendedLevel}+)',
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  d.isUnlocked
                                      ? (d.tier == DungeonTier.abyssalEndgame
                                          ? '${d.bossName} • +${d.crownSealReward}♛ • ${d.partyGoldReward}g split'
                                          : (d.tier == DungeonTier.apexSovereign
                                              ? '${d.bossName} • Unlocks Prestige • ${d.partyGoldReward}g'
                                              : '${d.bossName} • +${d.bossShardReward}◆ • ${d.partyGoldReward}g split'))
                                      : (d.requiresApexDefeated && !d.apexDefeated
                                          ? 'Defeat Regional Apex Sovereign first (${d.requiredCharterStar}★)'
                                          : 'Unlocks at ${d.requiredCharterStar}-Star Charter'),
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          GameActionButton(
                            label: d.status == DungeonStatus.inProgress
                                ? 'Live'
                                : (d.isUnlocked ? 'Inspect' : '${d.requiredCharterStar}★'),
                            compact: true,
                            enabled: true,
                            activeColor: Color(d.accentColorHex),
                            activeTextColor: AppColors.amberText,
                            onTap: () => onSelectDungeon(d.id),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DungeonSheet extends StatefulWidget {
  const _DungeonSheet({
    required this.dungeon,
    required this.treasuryGold,
    required this.onSoundHorn,
    required this.onCancelMuster,
    required this.onSelectHero,
    required this.onOpenList,
    required this.onClose,
  });

  final DungeonPortalSnapshot dungeon;
  final int treasuryGold;
  final void Function(int bonusGold) onSoundHorn;
  final VoidCallback onCancelMuster;
  final void Function(String heroId) onSelectHero;
  final VoidCallback onOpenList;
  final VoidCallback onClose;

  @override
  State<_DungeonSheet> createState() => _DungeonSheetState();
}

class _DungeonSheetState extends State<_DungeonSheet> {
  int _selectedIncentive = 0;
  static const List<int> _incentives = <int>[0, 50, 150, 300];

  @override
  Widget build(BuildContext context) {
    final DungeonPortalSnapshot d = widget.dungeon;
    final bool canAffordIncentive = widget.treasuryGold >= _selectedIncentive;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DrawerHeaderBar(
          avatar: EntityAvatar.monster(
            archetypeId: d.bossId,
            isElite: true,
            size: 44,
          ),
          title: d.name,
          subtitle: d.tier == DungeonTier.abyssalEndgame
              ? 'Boss: ${d.bossName} (Lv.${d.recommendedLevel}) • +${d.crownSealReward}♛ • ${d.clearCount} Clears'
              : (d.tier == DungeonTier.apexSovereign
                  ? 'Boss: ${d.bossName} (Lv.${d.recommendedLevel}) • Prestige Gate • ${d.clearCount} Clears'
                  : 'Boss: ${d.bossName} (Lv.${d.recommendedLevel}) • +${d.bossShardReward}◆ • ${d.clearCount} Clears'),
          onClose: widget.onClose,
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: AppColors.cardBg,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: AppColors.wellBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Mechanic: ${d.bossMechanicSummary} • ${d.totalRooms} Rooms (No fleeing; Cleric revives 25% HP between rooms)',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10.5,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                d.statusSummary,
                style: const TextStyle(
                  color: AppColors.goldHighlight,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (d.status == DungeonStatus.inProgress &&
                  d.roomEnemies.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                for (final DungeonEnemySnapshot e in d.roomEnemies.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: _StatBar(
                      label:
                          '${e.isBoss ? 'BOSS ' : ''}${e.name} ${e.currentHp}/${e.maxHp}',
                      fraction: e.maxHp > 0
                          ? (e.currentHp / e.maxHp).clamp(0.0, 1.0)
                          : 0.0,
                      color: e.isBoss
                          ? const Color(0xFFFF7043)
                          : AppColors.crimson,
                    ),
                  ),
              ],
            ],
          ),
        ),
        if (d.party.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                for (int i = 0; i < d.party.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: 6),
                  _DungeonHeroChip(
                    member: d.party[i],
                    onTap: () => widget.onSelectHero(d.party[i].heroId),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        if (!d.isUnlocked)
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  d.requiresApexDefeated && !d.apexDefeated
                      ? 'Requires ${d.requiredCharterStar}-Star Charter and defeating the Regional Apex Sovereign.'
                      : 'Requires ${d.requiredCharterStar}-Star Town Charter to enter.',
                  style: const TextStyle(color: Color(0xFFBCAAA4), fontSize: 11),
                ),
              ),
              GameActionButton(
                label: 'All Dungeons',
                compact: true,
                enabled: true,
                activeColor: const Color(0xFF6D4C41),
                activeTextColor: AppColors.textPrimary,
                onTap: widget.onOpenList,
              ),
            ],
          )
        else if (d.status == DungeonStatus.idle)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.wellBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.wellBorder),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: <Widget>[
                      for (final int amt in _incentives)
                        MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedIncentive = amt),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _selectedIncentive == amt
                                    ? AppColors.amethystFill
                                    : AppColors.cardBg,
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(
                                  color: _selectedIncentive == amt
                                      ? const Color(0xFFE1BEE7)
                                      : AppColors.wellBorder,
                                ),
                              ),
                              child: Text(
                                amt == 0 ? 'No Bonus' : '+${amt}g',
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                GameActionButton(
                  label: 'Sound Horn',
                  compact: true,
                  enabled: d.canSoundHorn && canAffordIncentive,
                  activeColor: AppColors.amberFill,
                  activeTextColor: AppColors.amberText,
                  onTap: () => widget.onSoundHorn(_selectedIncentive),
                ),
              ],
            ),
          )
        else if (d.status == DungeonStatus.mustering)
          Align(
            alignment: Alignment.centerRight,
            child: GameActionButton(
              label: 'Cancel Muster (Refund)',
              compact: true,
              enabled: true,
              activeColor: const Color(0xFF8D4030),
              activeTextColor: AppColors.textPrimary,
              onTap: widget.onCancelMuster,
            ),
          )
        else
          Align(
            alignment: Alignment.centerRight,
            child: GameActionButton(
              label: 'All Dungeons',
              compact: true,
              enabled: true,
              activeColor: const Color(0xFF4E4034),
              activeTextColor: AppColors.textPrimary,
              onTap: widget.onOpenList,
            ),
          ),
      ],
    );
  }
}

class _DungeonHeroChip extends StatelessWidget {
  const _DungeonHeroChip({
    required this.member,
    required this.onTap,
  });

  final DungeonPartyMemberSnapshot member;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: member.isDowned
                ? const Color(0xFF3E2222)
                : const Color(0xFF2D241C),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: member.isDowned
                  ? const Color(0xFFEF5350)
                  : const Color(0xFF66BB6A),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              EntityAvatar.hero(role: member.role, size: 24),
              const SizedBox(width: 6),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    '${member.name.split(' ').first} (Lv.${member.level})',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    member.isDowned
                        ? 'Downed'
                        : '${(member.hpFraction * 100).round()}% HP',
                    style: TextStyle(
                      color: member.isDowned
                          ? const Color(0xFFEF9A9A)
                          : AppColors.emeraldText,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrestigeSheet extends StatelessWidget {
  const _PrestigeSheet({
    required this.snapshot,
    required this.onTogglePioneer,
    required this.onFoundNewCharter,
    required this.onOpenSkillTree,
    required this.onOpenDungeons,
    required this.onClose,
  });

  final PrestigeSnapshot snapshot;
  final void Function(String heroId) onTogglePioneer;
  final VoidCallback onFoundNewCharter;
  final VoidCallback onOpenSkillTree;
  final VoidCallback onOpenDungeons;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final PrestigePreview p = snapshot.preview;
    final int selectedCount = snapshot.selectedPioneerIds.length;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 380),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DrawerHeaderBar(
            avatar: const EntityAvatar.emblem(
              kind: HudEmblem.prestige,
              accentColor: AppColors.amethyst,
            ),
            title: 'Found a New Charter',
            subtitle:
                '${p.currentBiome.displayName} → ${p.nextBiome.displayName} (FR ${p.nextFrontierRank})',
            onClose: onClose,
          ),
          const SizedBox(height: 6),
          Flexible(
            child: ScrollableSheetBody(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
            Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 3),
              decoration: BoxDecoration(
                color: AppColors.wellBg,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: AppColors.wellBorder),
              ),
              child: Column(
                children: <Widget>[
                  RequirementProgressRow(
                    label: '5-Star Royal Charter Reached',
                    met: p.isCharter5Star,
                  ),
                  RequirementProgressRow(
                    label: 'Regional Apex Sovereign Vanquished',
                    met: p.isApexDefeated,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF2B2233),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF7E57C2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Projected Payout: +${p.totalProjectedSeals}♛ Crown Seals',
                    style: const TextStyle(
                      color: Color(0xFFF3E5F5),
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Base ${p.baseSeals} + Cottages ${p.cottageSeals} (${p.builtCottages}x5) '
                    '+ Valuation ${p.valuationSeals} (${p.townValuation}g) '
                    '+ Abyssal ${p.abyssalSeals} (${p.abyssalClearsThisRun}x15)',
                    style: const TextStyle(
                      color: Color(0xFFD1C4E9),
                      fontSize: 10,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Next Frontier Scaling: Enemies ${(p.nextEnemyStatMultiplier * 100).round()}% Stats • ${(p.nextEnemyRewardMultiplier * 100).round()}% Loot/XP',
                    style: const TextStyle(
                      color: Color(0xFFFFE082),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (snapshot.preservedLandmarks.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      'Preserved Landmarks: ${snapshot.preservedLandmarks.length} (+${snapshot.landmarkTributePerMin}g/m tribute)',
                      style: const TextStyle(
                        color: Color(0xFFA5D6A7),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Pioneer Caravan ($selectedCount/${p.caravanCapacity} Slots • Keep Class & Skills, Lv.1, +1★ max 5★)',
              style: const TextStyle(
                color: Color(0xFFFFE082),
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 5),
            SizedBox(
              height: 54,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    for (int i = 0;
                        i < snapshot.candidateHeroes.length;
                        i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: 6),
                      _PioneerCandidateChip(
                        hero: snapshot.candidateHeroes[i],
                        selected: snapshot.selectedPioneerIds
                            .contains(snapshot.candidateHeroes[i].id),
                        onTap: () =>
                            onTogglePioneer(snapshot.candidateHeroes[i].id),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                GameActionButton(
                  label: 'Skill Tree',
                  compact: true,
                  enabled: true,
                  activeColor: AppColors.sapphire,
                  activeTextColor: const Color(0xFFFFFFFF),
                  onTap: onOpenSkillTree,
                ),
                const SizedBox(width: 6),
                if (!p.isApexDefeated) ...<Widget>[
                  GameActionButton(
                    label: 'Dungeons',
                    compact: true,
                    enabled: true,
                    activeColor: AppColors.amethystFill,
                    activeTextColor: const Color(0xFFFFFFFF),
                    onTap: onOpenDungeons,
                  ),
                  const SizedBox(width: 6),
                ],
                GameActionButton(
                  label: 'Found New Charter (+${p.totalProjectedSeals}♛)',
                  compact: true,
                  enabled: p.canFoundNewCharter,
                  activeColor: AppColors.amberFill,
                  activeTextColor: AppColors.amberText,
                  onTap: onFoundNewCharter,
                ),
              ],
            ),
          ],
        ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PioneerCandidateChip extends StatelessWidget {
  const _PioneerCandidateChip({
    required this.hero,
    required this.selected,
    required this.onTap,
  });

  final HeroSnapshot hero;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String stars =
        hero.pioneerStars > 0 ? ' ${'★' * hero.pioneerStars}' : '';
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: selected
                ? const Color(0xFF4A3712)
                : AppColors.rarityBgColor(hero.rarity),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected
                  ? const Color(0xFFFFD54F)
                  : (hero.rarity == HeroRarity.common
                      ? const Color(0xFF6B5947)
                      : AppColors.rarityColor(hero.rarity)),
              width: selected || hero.rarity != HeroRarity.common ? 1.6 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              EntityAvatar.hero(
                role: hero.role,
                rarity: hero.rarity,
                size: 26,
              ),
              const SizedBox(width: 6),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    '${hero.name.split(' ').first}$stars'
                    '${hero.rarity != HeroRarity.common ? ' · ${hero.rarityLabel}' : ''}',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'Lv.${hero.level} ${hero.classDisplayName} • ${hero.skills.length} Skills',
                    style: TextStyle(
                      color: selected
                          ? AppColors.goldHighlight
                          : AppColors.textSecondary,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RelicVaultSheet extends StatelessWidget {
  const _RelicVaultSheet({
    required this.vault,
    required this.onToggleEquip,
    required this.onOpenCurioWagon,
    required this.onOpenSkillTree,
    required this.onClose,
  });

  final RelicVaultSnapshot vault;
  final bool Function(String relicId) onToggleEquip;
  final VoidCallback onOpenCurioWagon;
  final VoidCallback onOpenSkillTree;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('relic_vault_sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DrawerHeaderBar(
          avatar: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFF3E2D12),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.goldHighlight, width: 1.5),
            ),
            child: const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CustomPaint(
                  painter: HudIconPainter(
                    emblem: HudEmblem.charter,
                    color: AppColors.goldHighlight,
                  ),
                ),
              ),
            ),
          ),
          title: 'Royal Relic Vault',
          subtitle:
              'Pedestals: ${vault.activeCount}/${vault.maxSlots} Active • '
              '${vault.ownedCount}/${vault.totalCount} Discovered',
          onClose: onClose,
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: GameActionButton(
                key: const Key('relic_open_curio_button'),
                label: vault.isCurioVisiting
                    ? '✦ Curio Wagon Here!'
                    : 'Curio Wagon',
                compact: true,
                enabled: true,
                activeColor: vault.isCurioVisiting
                    ? const Color(0xFF7B1FA2)
                    : AppColors.sapphire,
                activeTextColor: const Color(0xFFFFFFFF),
                onTap: onOpenCurioWagon,
              ),
            ),
            if (vault.maxSlots < 5) ...<Widget>[
              const SizedBox(width: 6),
              GameActionButton(
                label: 'More Slots (Skills)',
                compact: true,
                enabled: true,
                activeColor: AppColors.wellBg,
                activeTextColor: AppColors.goldHighlight,
                onTap: onOpenSkillTree,
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 280),
          child: ScrollableSheetBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < vault.relics.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 6),
                  _RelicCard(
                    relic: vault.relics[i],
                    onToggleEquip: () => onToggleEquip(vault.relics[i].id),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _RelicCard extends StatelessWidget {
  const _RelicCard({
    required this.relic,
    required this.onToggleEquip,
  });

  final RelicItemSnapshot relic;
  final VoidCallback onToggleEquip;

  @override
  Widget build(BuildContext context) {
    final Color accent = Color(relic.accentColorHex);
    final String starText =
        relic.isOwned ? '★' * relic.starRank : 'Undiscovered';
    final String copyText = relic.nextStarCopies != null
        ? '${relic.copies}/${relic.nextStarCopies}'
        : 'MAX';
    final String sourceLabel =
        relic.source == RelicSource.dungeonBoss ? 'Boss Drop' : 'Curio Wagon';

    return Container(
      key: Key('relic_card_${relic.id}'),
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: relic.isEquipped
            ? const Color(0xFF332714)
            : (relic.isOwned ? AppColors.cardBg : AppColors.wellBg),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: relic.isEquipped
              ? AppColors.goldHighlight
              : (relic.isOwned ? accent.withValues(alpha: 0.7) : AppColors.wellBorder),
          width: relic.isEquipped ? 1.5 : 1.0,
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '${relic.name} ($starText)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: relic.isOwned ? accent : AppColors.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  relic.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: relic.isOwned
                        ? AppColors.textSecondary
                        : AppColors.textMuted,
                    fontSize: 9.2,
                  ),
                ),
                Text(
                  relic.isOwned
                      ? 'Power: ${(relic.effectMultiplier * 100).round()}% • Copies: $copyText • $sourceLabel'
                      : 'Source: $sourceLabel',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 8.8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          GameActionButton(
            key: Key('relic_toggle_${relic.id}'),
            label: !relic.isOwned
                ? 'Locked'
                : (relic.isEquipped ? 'Unequip' : 'Equip'),
            compact: true,
            enabled: relic.canEquip,
            activeColor: relic.isEquipped
                ? const Color(0xFF5D4037)
                : AppColors.amberFill,
            activeTextColor:
                relic.isEquipped ? AppColors.textPrimary : AppColors.amberText,
            onTap: onToggleEquip,
          ),
        ],
      ),
    );
  }
}

class _CurioWagonSheet extends StatelessWidget {
  const _CurioWagonSheet({
    required this.wagon,
    required this.onBuy,
    required this.onTogglePin,
    required this.onSummonOrRefresh,
    required this.onOpenVault,
    required this.onClose,
  });

  final CurioWagonSnapshot wagon;
  final bool Function(String offerId) onBuy;
  final bool Function(String offerId) onTogglePin;
  final bool Function() onSummonOrRefresh;
  final VoidCallback onOpenVault;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final String status = wagon.isVisiting
        ? 'Departing in ${wagon.secondsRemaining}s'
        : 'Next visit in ${wagon.secondsRemaining}s';
    final String actionLabel = wagon.isVisiting
        ? 'Refresh (${AppFormatters.goldLabel(wagon.summonOrRefreshCost)})'
        : 'Summon (${AppFormatters.goldLabel(wagon.summonOrRefreshCost)})';

    return Column(
      key: const Key('curio_wagon_sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DrawerHeaderBar(
          avatar: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFF341C47),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.amethyst, width: 1.5),
            ),
            child: const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CustomPaint(
                  painter: HudIconPainter(
                    emblem: HudEmblem.prestige,
                    color: Color(0xFFE1BEE7),
                  ),
                ),
              ),
            ),
          ),
          title: 'Traveling Curio Wagon',
          subtitle: status,
          onClose: onClose,
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: GameActionButton(
                key: const Key('curio_refresh_button'),
                label: actionLabel,
                compact: true,
                enabled: wagon.canAffordSummonOrRefresh,
                activeColor: const Color(0xFF7B1FA2),
                activeTextColor: const Color(0xFFFFFFFF),
                onTap: onSummonOrRefresh,
              ),
            ),
            const SizedBox(width: 6),
            GameActionButton(
              label: 'Relic Vault',
              compact: true,
              enabled: true,
              activeColor: AppColors.wellBg,
              activeTextColor: AppColors.goldHighlight,
              onTap: onOpenVault,
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (wagon.offers.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Text(
              'The Curio Wagon is on the road! Summon it early or check back soon.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted, fontSize: 10.5),
            ),
          )
        else
          for (int i = 0; i < wagon.offers.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 6),
            _CurioOfferCard(
              offer: wagon.offers[i],
              onBuy: () => onBuy(wagon.offers[i].id),
              onTogglePin: () => onTogglePin(wagon.offers[i].id),
            ),
          ],
      ],
    );
  }
}

class _CurioOfferCard extends StatelessWidget {
  const _CurioOfferCard({
    required this.offer,
    required this.onBuy,
    required this.onTogglePin,
  });

  final CurioOfferSnapshot offer;
  final VoidCallback onBuy;
  final VoidCallback onTogglePin;

  @override
  Widget build(BuildContext context) {
    final Color accent = Color(offer.accentColorHex);
    return Container(
      key: Key('curio_offer_${offer.id}'),
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: offer.isPinned ? AppColors.goldHighlight : accent.withValues(alpha: 0.75),
          width: offer.isPinned ? 1.5 : 1.0,
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  offer.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  offer.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 9.2,
                  ),
                ),
                Text(
                  offer.ownedCopies > 0
                      ? 'Owned: ★${offer.currentStar} (${offer.ownedCopies}/12 copies)'
                      : 'New Discovery!',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 8.8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              GameActionButton(
                key: Key('curio_buy_${offer.id}'),
                label: offer.isPurchased
                    ? 'Sold'
                    : 'Buy (${AppFormatters.goldLabel(offer.price)})',
                compact: true,
                enabled: offer.canAfford,
                activeColor: AppColors.amberFill,
                activeTextColor: AppColors.amberText,
                onTap: onBuy,
              ),
              if (!offer.isPurchased) ...<Widget>[
                const SizedBox(height: 4),
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    key: Key('curio_pin_${offer.id}'),
                    onTap: onTogglePin,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: offer.isPinned
                            ? const Color(0xFF4F3B12)
                            : AppColors.wellBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: offer.isPinned
                              ? AppColors.goldHighlight
                              : AppColors.wellBorder,
                        ),
                      ),
                      child: Text(
                        offer.isPinned ? 'Pinned ★' : 'Pin',
                        style: TextStyle(
                          color: offer.isPinned
                              ? AppColors.goldHighlight
                              : AppColors.textSecondary,
                          fontSize: 8.8,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _RoyalDeedsSheet extends StatefulWidget {
  const _RoyalDeedsSheet({
    required this.snapshot,
    required this.onClaimMilestone,
    required this.onClose,
  });

  final RoyalDeedsSnapshot snapshot;
  final int Function(String milestoneId) onClaimMilestone;
  final VoidCallback onClose;

  @override
  State<_RoyalDeedsSheet> createState() => _RoyalDeedsSheetState();
}

class _RoyalDeedsSheetState extends State<_RoyalDeedsSheet> {
  DeedCategory _selectedCategory = DeedCategory.classMastery;

  String _categoryLabel(DeedCategory cat) => switch (cat) {
        DeedCategory.classMastery => 'Classes',
        DeedCategory.monsterHunter => 'Hunter',
        DeedCategory.townCommerce => 'Town',
        DeedCategory.tavernLegends => 'Tavern',
      };

  @override
  Widget build(BuildContext context) {
    final RoyalDeedsSnapshot snap = widget.snapshot;
    final List<DeedItemSnapshot> filtered = snap.deeds
        .where((DeedItemSnapshot d) => d.category == _selectedCategory)
        .toList(growable: false);

    DeedMilestoneSnapshot? featuredMs;
    for (final DeedMilestoneSnapshot ms in snap.milestones) {
      if (ms.canClaim) {
        featuredMs = ms;
        break;
      }
    }
    featuredMs ??= snap.milestones
        .where((DeedMilestoneSnapshot ms) => !ms.isClaimed)
        .firstOrNull;

    return Column(
      key: const Key('royal_deeds_sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DrawerHeaderBar(
          avatar: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFF3A2914),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.goldHighlight, width: 1.5),
            ),
            child: const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CustomPaint(
                  painter: HudIconPainter(
                    emblem: HudEmblem.charter,
                    color: AppColors.goldHighlight,
                  ),
                ),
              ),
            ),
          ),
          title: 'Royal Deeds',
          subtitle: 'Permanent Progress • ${snap.totalPoints}/${snap.maxPoints} Points',
          onClose: widget.onClose,
        ),
        if (featuredMs != null) ...<Widget>[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: featuredMs.canClaim
                  ? const Color(0xFF42300E)
                  : AppColors.wellBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: featuredMs.canClaim
                    ? AppColors.goldHighlight
                    : AppColors.wellBorder,
                width: featuredMs.canClaim ? 1.4 : 1.0,
              ),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        '${featuredMs.title} (${snap.totalPoints}/${featuredMs.requiredPoints} pts)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: featuredMs.canClaim
                              ? AppColors.goldHighlight
                              : AppColors.textPrimary,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        'Milestone Reward: +${featuredMs.crownSealReward} Crown Seals',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                GameActionButton(
                  key: Key('deed_claim_${featuredMs.id}'),
                  label: featuredMs.canClaim
                      ? 'Claim +${featuredMs.crownSealReward}'
                      : '${featuredMs.requiredPoints} pts',
                  compact: true,
                  enabled: featuredMs.canClaim,
                  activeColor: AppColors.amberFill,
                  activeTextColor: AppColors.amberText,
                  onTap: () => widget.onClaimMilestone(featuredMs!.id),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            for (int i = 0; i < DeedCategory.values.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    key: Key('deeds_tab_${DeedCategory.values[i].name}'),
                    onTap: () {
                      setState(() {
                        _selectedCategory = DeedCategory.values[i];
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _selectedCategory == DeedCategory.values[i]
                            ? const Color(0xFF4B3716)
                            : AppColors.wellBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _selectedCategory == DeedCategory.values[i]
                              ? AppColors.goldHighlight
                              : AppColors.wellBorder,
                        ),
                      ),
                      child: Text(
                        _categoryLabel(DeedCategory.values[i]),
                        maxLines: 1,
                        style: TextStyle(
                          color: _selectedCategory == DeedCategory.values[i]
                              ? AppColors.goldHighlight
                              : AppColors.textSecondary,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 245),
          child: ScrollableSheetBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < filtered.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 6),
                  _DeedCard(deed: filtered[i]),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DeedCard extends StatelessWidget {
  const _DeedCard({
    required this.deed,
  });

  final DeedItemSnapshot deed;

  @override
  Widget build(BuildContext context) {
    final Color tierColor = Color(deed.tierColorHex);
    final int? next = deed.nextThreshold;
    final double frac = next != null && next > 0
        ? (deed.currentCount / next).clamp(0.0, 1.0)
        : 1.0;
    final String progressText =
        next != null ? '${deed.currentCount}/$next' : 'MAX (${deed.currentCount})';
    final String bonusText =
        '+${deed.currentBonusPercent.toStringAsFixed(1)}% / +${deed.maxBonusPercent.toStringAsFixed(1)}%';

    return Container(
      key: Key('deed_card_${deed.id}'),
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: deed.tier > 0 ? tierColor.withValues(alpha: 0.75) : AppColors.wellBorder,
          width: deed.tier > 0 ? 1.2 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  deed.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: tierColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: tierColor, width: 0.8),
                ),
                child: Text(
                  '${deed.tierLabel} (${deed.tier}/5)',
                  style: TextStyle(
                    color: tierColor,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            deed.description,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 9.2,
            ),
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Container(
              height: 5,
              color: const Color(0xFF1A1410),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: frac,
                child: Container(color: tierColor),
              ),
            ),
          ),
          const SizedBox(height: 3),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  progressText,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 8.8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                bonusText,
                style: TextStyle(
                  color: deed.tier > 0 ? tierColor : AppColors.textMuted,
                  fontSize: 8.8,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BountyBoardSection extends StatelessWidget {
  const _BountyBoardSection({
    required this.board,
    required this.onClaim,
    required this.onReroll,
  });

  final BountyBoardSnapshot board;
  final bool Function(String contractId) onClaim;
  final bool Function() onReroll;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('bounty_board_section'),
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.wellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Wanted Contracts',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                'Done: ${board.completedCount}',
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 6),
              GameActionButton(
                label: 'Reroll (${AppFormatters.goldLabel(board.rerollCost)})',
                compact: true,
                enabled: board.canAffordReroll,
                activeColor: AppColors.wellBg,
                activeTextColor: AppColors.textPrimary,
                onTap: onReroll,
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (int i = 0; i < board.contracts.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 6),
            _WantedContractRow(
              contract: board.contracts[i],
              onClaim: () => onClaim(board.contracts[i].id),
            ),
          ],
        ],
      ),
    );
  }
}

class _WantedContractRow extends StatelessWidget {
  const _WantedContractRow({
    required this.contract,
    required this.onClaim,
  });

  final WantedContractSnapshot contract;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final List<String> rewards = <String>[
      '+${AppFormatters.goldLabel(contract.rewardGold)}',
      if (contract.rewardHeroStipend > 0)
        '+${AppFormatters.goldLabel(contract.rewardHeroStipend)}/hero',
      if (contract.rewardBossShards > 0) '+${contract.rewardBossShards}◆',
      if (contract.rewardStarlightPolish > 0)
        '+${contract.rewardStarlightPolish}✦',
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.wellBg,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: contract.isComplete ? AppColors.emerald : AppColors.wellBorder,
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  contract.title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  contract.description,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 9.2,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2B221B),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: contract.progressFraction.clamp(0.0, 1.0),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: contract.isComplete
                            ? AppColors.emerald
                            : const Color(0xFFFFB74D),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${contract.progress}/${contract.targetCount} • ${rewards.join(' • ')}',
                  style: const TextStyle(
                    color: AppColors.goldHighlight,
                    fontSize: 9.0,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (contract.isComplete)
            GameActionButton(
              label: 'Claim',
              compact: true,
              enabled: true,
              activeColor: AppColors.emerald,
              activeTextColor: const Color(0xFF102418),
              onTap: onClaim,
            )
          else
            Text(
              '${(contract.progressFraction * 100).round()}%',
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
              ),
            ),
        ],
      ),
    );
  }
}

class _TownFestivalsSection extends StatelessWidget {
  const _TownFestivalsSection({
    required this.board,
    required this.onStart,
  });

  final TownFestivalBoardSnapshot board;
  final bool Function(TownFestivalKind kind) onStart;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('town_festivals_section'),
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.wellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            'Town Festivals',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 11.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          if (board.activeFestivalName != null) ...<Widget>[
            const SizedBox(height: 5),
            Text(
              'Active: ${board.activeFestivalName} (${board.activeRemainingSec}s left)',
              style: const TextStyle(
                color: AppColors.goldHighlight,
                fontSize: 10.0,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 3),
            Container(
              height: 5,
              decoration: BoxDecoration(
                color: const Color(0xFF2B221B),
                borderRadius: BorderRadius.circular(4),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: board.activeFraction.clamp(0.0, 1.0),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFD54F),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 6),
          for (int i = 0; i < board.options.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 6),
            _TownFestivalRow(
              option: board.options[i],
              onStart: () => onStart(board.options[i].kind),
            ),
          ],
        ],
      ),
    );
  }
}

class _TownFestivalRow extends StatelessWidget {
  const _TownFestivalRow({
    required this.option,
    required this.onStart,
  });

  final TownFestivalOptionSnapshot option;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final int cd = option.cooldownRemainingSec;
    final String cdLabel = cd >= 3600
        ? '${cd ~/ 3600}h ${(cd % 3600) ~/ 60}m CD'
        : (cd >= 60 ? '${cd ~/ 60}m ${cd % 60}s CD' : '${cd}s CD');
    final String costLabel =
        '${AppFormatters.goldLabel(option.goldCost)}${option.bossShardCost > 0 ? ' + ${option.bossShardCost}◆' : ''}';
    final String buttonLabel = option.isActive
        ? 'Active'
        : (cd > 0 ? cdLabel : 'Host ($costLabel)');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.wellBg,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color:
              option.isActive ? AppColors.goldHighlight : AppColors.wellBorder,
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${option.name} (${option.durationSec}s)',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  option.description,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 9.2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GameActionButton(
            label: buttonLabel,
            compact: true,
            enabled: option.canStart,
            activeColor: AppColors.amberFill,
            activeTextColor: AppColors.amberText,
            onTap: onStart,
          ),
        ],
      ),
    );
  }
}
