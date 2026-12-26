import 'dart:math' as math;

/// Objective types rolled on rotating Bounty Hall Wanted Contracts.
enum ContractObjectiveKind {
  slayMonsters,
  slayRing2Plus,
  slayElitesOrBosses,
  earnSalesTaxGold,
  clearDungeons,
  defeatSiege,
}

/// Active Wanted Contract posted on the Bounty Hall board.
class WantedContract {
  /// Creates a Wanted Contract record.
  WantedContract({
    required this.id,
    required this.title,
    required this.description,
    required this.kind,
    required this.targetCount,
    required this.rewardGold,
    required this.rewardBossShards,
    required this.rewardStarlightPolish,
    required this.charterStarTier,
    this.rewardHeroStipend = 0,
    this.progress = 0,
  });

  final String id;
  final String title;
  final String description;
  final ContractObjectiveKind kind;
  final int targetCount;
  final int rewardGold;
  final int rewardBossShards;
  final int rewardStarlightPolish;
  final int rewardHeroStipend;
  final int charterStarTier;
  int progress;

  /// Whether the contract objective is satisfied and ready to claim.
  bool get isComplete => progress >= targetCount;

  /// Clamped normalized progress fraction in `[0.0, 1.0]`.
  double get progressFraction =>
      targetCount > 0 ? (progress / targetCount).clamp(0.0, 1.0) : 1.0;

  /// Increments progress up to [targetCount]; returns `true` when newly completed.
  bool addProgress(int amount) {
    if (amount <= 0 || isComplete) {
      return false;
    }
    progress = math.min(targetCount, progress + amount);
    return isComplete;
  }
}

/// Payout granted when claiming a completed Wanted Contract.
class ContractClaimReward {
  /// Creates a claimed contract reward record.
  const ContractClaimReward({
    required this.contract,
    required this.gold,
    required this.bossShards,
    required this.starlightPolish,
    this.heroStipend = 0,
  });

  final WantedContract contract;
  final int gold;
  final int bossShards;
  final int starlightPolish;
  final int heroStipend;
}

/// Pure-Dart orchestrator for rotating Charter 3★–5★ Bounty Hall Wanted Contracts.
///
/// Gives mid-game towns an active goal loop rewarding Boss Shards, Starlight
/// Polish, and Treasury Gold alongside dungeon raids.
class BountyBoardSystem {
  /// Creates a Bounty Hall contract system seeded with [random].
  BountyBoardSystem({required math.Random random}) : _random = random;

  final math.Random _random;

  /// Number of concurrent contract slots posted on the Bounty Hall board.
  static const int slotCount = 3;

  /// Active contracts on the board (`0..slotCount`).
  final List<WantedContract> contracts = <WantedContract>[];

  /// Lifetime contracts claimed in the current Charter run.
  int completedCount = 0;

  int _nextSeq = 1;

  /// Treasury gold cost to reroll all incomplete contracts at [charterStarRank].
  int rerollCostForCharter(int charterStarRank) {
    final int clamped = charterStarRank.clamp(1, 5);
    return 200 * clamped;
  }

  /// Number of contracts currently ready to claim.
  int get claimableCount =>
      contracts.where((WantedContract c) => c.isComplete).length;

  /// Populates empty board slots up to [slotCount] without overwriting active entries.
  void ensurePopulated(int charterStarRank) {
    while (contracts.length < slotCount) {
      contracts.add(_rollContract(charterStarRank));
    }
  }

  /// Resets the board for a new Charter run (Prestige).
  void reset() {
    contracts.clear();
    completedCount = 0;
  }

  /// Records a wild or boss monster kill and returns any newly completed contracts.
  List<WantedContract> recordMonsterSlain({
    required int ring,
    required bool isEliteOrBoss,
  }) {
    final List<WantedContract> completed = <WantedContract>[];
    for (final WantedContract c in contracts) {
      final bool matched = switch (c.kind) {
        ContractObjectiveKind.slayMonsters => true,
        ContractObjectiveKind.slayRing2Plus => ring >= 2,
        ContractObjectiveKind.slayElitesOrBosses => isEliteOrBoss,
        _ => false,
      };
      if (matched && c.addProgress(1)) {
        completed.add(c);
      }
    }
    return completed;
  }

  /// Records Treasury sales tax earned and returns any newly completed contracts.
  List<WantedContract> recordSalesTaxEarned(int taxGold) {
    if (taxGold <= 0) {
      return const <WantedContract>[];
    }
    final List<WantedContract> completed = <WantedContract>[];
    for (final WantedContract c in contracts) {
      if (c.kind == ContractObjectiveKind.earnSalesTaxGold &&
          c.addProgress(taxGold)) {
        completed.add(c);
      }
    }
    return completed;
  }

  /// Records a dungeon clear and returns any newly completed contracts.
  List<WantedContract> recordDungeonCleared() {
    final List<WantedContract> completed = <WantedContract>[];
    for (final WantedContract c in contracts) {
      if (c.kind == ContractObjectiveKind.clearDungeons && c.addProgress(1)) {
        completed.add(c);
      }
    }
    return completed;
  }

  /// Records a Frontier Siege victory and returns any newly completed contracts.
  List<WantedContract> recordSiegeDefeated() {
    final List<WantedContract> completed = <WantedContract>[];
    for (final WantedContract c in contracts) {
      if (c.kind == ContractObjectiveKind.defeatSiege && c.addProgress(1)) {
        completed.add(c);
      }
    }
    return completed;
  }

  /// Claims a completed contract by [contractId], replacing its slot with a fresh contract.
  ContractClaimReward? claimContract(
    String contractId, {
    required int charterStarRank,
    required double ledgerBonus,
  }) {
    final int idx =
        contracts.indexWhere((WantedContract c) => c.id == contractId);
    if (idx < 0) {
      return null;
    }
    final WantedContract target = contracts[idx];
    if (!target.isComplete) {
      return null;
    }
    final int payoutGold =
        (target.rewardGold * (1.0 + math.max(0.0, ledgerBonus))).round();
    completedCount += 1;
    final WantedContract replacement = _rollContract(
      charterStarRank,
      excludeId: target.id,
      excludeKind: target.kind,
    );
    contracts[idx] = replacement;
    return ContractClaimReward(
      contract: target,
      gold: payoutGold,
      bossShards: target.rewardBossShards,
      starlightPolish: target.rewardStarlightPolish,
      heroStipend: target.rewardHeroStipend,
    );
  }

  /// Replaces every incomplete contract slot while preserving completed ones.
  int rerollIncompleteContracts({required int charterStarRank}) {
    int replaced = 0;
    final Set<ContractObjectiveKind> keptKinds = <ContractObjectiveKind>{
      for (final WantedContract c in contracts)
        if (c.isComplete) c.kind,
    };
    for (int i = 0; i < contracts.length; i++) {
      final WantedContract existing = contracts[i];
      if (existing.isComplete) {
        continue;
      }
      final WantedContract next = _rollContract(
        charterStarRank,
        excludeKinds: keptKinds,
        excludeKind: existing.kind,
      );
      contracts[i] = next;
      keptKinds.add(next.kind);
      replaced += 1;
    }
    ensurePopulated(charterStarRank);
    return replaced;
  }

  /// Restores persisted state safely from a save snapshot.
  void restoreState({
    required List<WantedContract> savedContracts,
    required int savedCompletedCount,
    int? nextSeq,
  }) {
    contracts
      ..clear()
      ..addAll(savedContracts.take(slotCount));
    completedCount = math.max(0, savedCompletedCount);
    if (nextSeq != null && nextSeq > _nextSeq) {
      _nextSeq = nextSeq;
    }
  }

  WantedContract _rollContract(
    int charterStarRank, {
    String? excludeId,
    ContractObjectiveKind? excludeKind,
    Set<ContractObjectiveKind> excludeKinds = const <ContractObjectiveKind>{},
  }) {
    final int tier = charterStarRank.clamp(3, 5);
    final Set<ContractObjectiveKind> activeKinds = <ContractObjectiveKind>{
      ...excludeKinds,
      for (final WantedContract c in contracts)
        if (c.id != excludeId) c.kind,
    };
    if (excludeKind != null) {
      activeKinds.add(excludeKind);
    }

    final List<ContractObjectiveKind> pool = ContractObjectiveKind.values
        .where((ContractObjectiveKind k) => !activeKinds.contains(k))
        .toList(growable: false);
    final ContractObjectiveKind chosen = pool.isNotEmpty
        ? pool[_random.nextInt(pool.length)]
        : ContractObjectiveKind
            .values[_random.nextInt(ContractObjectiveKind.values.length)];

    final String id = 'contract_${_nextSeq++}';
    final int scale = tier - 2; // 1 (3★), 2 (4★), 3 (5★)

    return switch (chosen) {
      ContractObjectiveKind.slayMonsters => WantedContract(
          id: id,
          title: 'Perimeter Sweep',
          description: 'Defeat ${10 * scale} wild monsters.',
          kind: chosen,
          targetCount: 10 * scale,
          rewardGold: 800 * scale + (tier >= 4 ? 450 : 0),
          rewardBossShards: 1 + (tier >= 4 ? 1 : 0),
          rewardStarlightPolish: 0,
          rewardHeroStipend: 60 * scale,
          charterStarTier: tier,
        ),
      ContractObjectiveKind.slayRing2Plus => WantedContract(
          id: id,
          title: 'Wilds Trail Clearing',
          description: 'Defeat ${6 * scale} Ring 2+ monsters.',
          kind: chosen,
          targetCount: 6 * scale,
          rewardGold: 1100 * scale + (tier >= 4 ? 600 : 0),
          rewardBossShards: tier - 1,
          rewardStarlightPolish: 0,
          rewardHeroStipend: 85 * scale,
          charterStarTier: tier,
        ),
      ContractObjectiveKind.slayElitesOrBosses => WantedContract(
          id: id,
          title: 'Elite Hunter Warrant',
          description: 'Slay ${1 + (scale >= 2 ? 1 : 0)} elite or boss foe.',
          kind: chosen,
          targetCount: 1 + (scale >= 2 ? 1 : 0),
          rewardGold: 1500 * scale + (tier >= 4 ? 800 : 0),
          rewardBossShards: tier,
          rewardStarlightPolish: 0,
          rewardHeroStipend: 120 * scale,
          charterStarTier: tier,
        ),
      ContractObjectiveKind.earnSalesTaxGold => WantedContract(
          id: id,
          title: 'Trade Guild Quota',
          description: 'Collect ${600 * scale}g in shop sales tax.',
          kind: chosen,
          targetCount: 600 * scale,
          rewardGold: 1150 * scale + (tier >= 4 ? 550 : 0),
          rewardBossShards: 1 + (tier >= 5 ? 2 : (tier >= 4 ? 1 : 0)),
          rewardStarlightPolish: 0,
          rewardHeroStipend: 90 * scale,
          charterStarTier: tier,
        ),
      ContractObjectiveKind.clearDungeons => WantedContract(
          id: id,
          title: 'Delver Charter',
          description: 'Clear 1 Set-Piece Dungeon expedition.',
          kind: chosen,
          targetCount: 1,
          rewardGold: 1750 * scale + (tier >= 4 ? 750 : 0),
          rewardBossShards: tier + 1,
          rewardStarlightPolish: 0,
          rewardHeroStipend: 140 * scale,
          charterStarTier: tier,
        ),
      ContractObjectiveKind.defeatSiege => WantedContract(
          id: id,
          title: 'Rampart Defense Order',
          description: 'Repel 1 Frontier Siege boss at the gates.',
          kind: chosen,
          targetCount: 1,
          rewardGold: 1900 * scale + (tier >= 4 ? 850 : 0),
          rewardBossShards: tier + 1,
          rewardStarlightPolish: 0,
          rewardHeroStipend: 150 * scale,
          charterStarTier: tier,
        ),
    };
  }
}
