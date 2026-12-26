import 'dart:math' as math;

import 'config.dart';
import 'models.dart';

/// Closed-loop town economy, shop sales tax, micro-upgrade, and bounty rules.
class EconomySystem {
  /// Creates an economy system bound to [rules].
  EconomySystem(this.rules);

  /// Simulation economic tuning rules.
  final SimulationRulesConfig rules;

  /// Effective shop sales tax rate accounting for Smithy's Master Anvil,
  /// Royal Tax Office (`Creative Accounting`), and `C2_MARKET_SAVVY`.
  double effectiveSalesTaxCut(
    BuildingState? smithy, {
    BuildingState? royalTaxOffice,
    double skillTreeTaxBonus = 0.0,
  }) {
    final double smithyBonus = smithy?.totalBonus ?? 0.0;
    final double officeBonus = royalTaxOffice?.totalBonus ?? 0.0;
    return (rules.baseSalesTaxCut + smithyBonus + officeBonus + skillTreeTaxBonus)
        .clamp(0.0, 0.85);
  }

  /// Computes the Treasury tax gold yielded from a shop transaction of [price].
  int computeSalesTax(
    int price,
    BuildingState? smithy, {
    BuildingState? royalTaxOffice,
    double skillTreeTaxBonus = 0.0,
    double heroTaxMultiplier = 1.0,
  }) {
    if (price <= 0) {
      return 0;
    }
    final double cut = effectiveSalesTaxCut(
      smithy,
      royalTaxOffice: royalTaxOffice,
      skillTreeTaxBonus: skillTreeTaxBonus,
    );
    return (price * cut * math.max(0.0, heroTaxMultiplier)).floor();
  }

  /// Returns `true` if [hero] wants to buy Minor Health Vials at the Apothecary.
  bool needsPotions(HeroEntity hero, ItemDefinition potionItem) {
    return hero.potions < hero.maxPotions && hero.pocketGold >= potionItem.price;
  }

  /// Purchases up to capacity of [potionItem] for [hero] and deposits sales tax.
  /// Returns the number of vials purchased.
  int buyPotions({
    required HeroEntity hero,
    required ItemDefinition potionItem,
    required Set<String> unlockedItemIds,
    required BuildingState? smithy,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    BuildingState? royalTaxOffice,
    double skillTreeTaxBonus = 0.0,
  }) {
    if (!unlockedItemIds.contains(potionItem.id)) {
      return 0;
    }
    int bought = 0;
    while (hero.potions < hero.maxPotions && hero.pocketGold >= potionItem.price) {
      hero.pocketGold -= potionItem.price;
      hero.potions += 1;
      bought += 1;
      final int tax = computeSalesTax(
        potionItem.price,
        smithy,
        royalTaxOffice: royalTaxOffice,
        skillTreeTaxBonus: skillTreeTaxBonus,
        heroTaxMultiplier: 1.0 + hero.quirkSalesTaxBonusMult,
      );
      setTreasury(getTreasury() + tax);
    }
    return bought;
  }

  /// Finds the strongest unlocked potion available for [hero] at [charterStarRank],
  /// regardless of pocket gold (used when drinking carried vials and for UI).
  ItemDefinition? findBestUnlockedPotion(
    HeroEntity hero,
    List<ItemDefinition> catalog, {
    required Set<String> unlockedItemIds,
    int charterStarRank = 1,
  }) {
    ItemDefinition? best;
    for (final ItemDefinition item in catalog) {
      if (item.type != ItemType.consumable) {
        continue;
      }
      if (!unlockedItemIds.contains(item.id)) {
        continue;
      }
      if (item.minCharterStar > charterStarRank || hero.level < item.minLevel) {
        continue;
      }
      if (best == null || item.healAmount > best.healAmount) {
        best = item;
      }
    }
    return best;
  }

  /// Finds the strongest unlocked potion available for [hero] at [charterStarRank].
  ItemDefinition? findBestAffordablePotion(
    HeroEntity hero,
    List<ItemDefinition> catalog, {
    required Set<String> unlockedItemIds,
    int charterStarRank = 1,
  }) {
    ItemDefinition? best;
    for (final ItemDefinition item in catalog) {
      if (item.type != ItemType.consumable) {
        continue;
      }
      if (!unlockedItemIds.contains(item.id)) {
        continue;
      }
      if (item.minCharterStar > charterStarRank || hero.level < item.minLevel) {
        continue;
      }
      if (hero.pocketGold < item.price) {
        continue;
      }
      if (best == null || item.healAmount > best.healAmount) {
        best = item;
      }
    }
    return best;
  }

  /// Finds the strongest affordable equipment upgrade for [hero] unlocked by
  /// [unlockedItemIds] and [charterStarRank].
  ItemDefinition? findBestAffordableEquipment(
    HeroEntity hero,
    List<ItemDefinition> catalog, {
    required Set<String> unlockedItemIds,
    int charterStarRank = 1,
  }) {
    ItemDefinition? bestChoice;
    int bestGain = 0;

    for (final ItemDefinition item in catalog) {
      if (item.type == ItemType.consumable ||
          item.type == ItemType.pastry ||
          item.type == ItemType.charm) {
        continue;
      }
      if (!unlockedItemIds.contains(item.id)) {
        continue;
      }
      if (item.classReq != null && item.classReq != hero.role) {
        continue;
      }
      if (item.minCharterStar > charterStarRank ||
          hero.level < item.minLevel ||
          hero.pocketGold < item.price) {
        continue;
      }
      final int currentScore = item.type == ItemType.weapon
          ? (hero.equippedWeapon?.powerScore ?? 0)
          : (hero.equippedArmor?.powerScore ?? 0);
      final int gain = item.powerScore - currentScore;
      if (gain > bestGain) {
        bestGain = gain;
        bestChoice = item;
      }
    }
    return bestChoice;
  }

  /// Finds the strongest affordable Charm stocked at the Enchanter's Workshop.
  ItemDefinition? findBestAffordableCharm(
    HeroEntity hero,
    List<ItemDefinition> catalog, {
    required Set<String> unlockedItemIds,
    int charterStarRank = 1,
  }) {
    final int currentScore = hero.equippedCharm?.powerScore ?? 0;
    ItemDefinition? best;
    int bestGain = 0;
    for (final ItemDefinition item in catalog) {
      if (item.type != ItemType.charm) {
        continue;
      }
      if (!unlockedItemIds.contains(item.id)) {
        continue;
      }
      if (item.minCharterStar > charterStarRank ||
          hero.level < item.minLevel ||
          hero.pocketGold < item.price) {
        continue;
      }
      final int gain = item.powerScore - currentScore;
      if (gain > bestGain) {
        bestGain = gain;
        best = item;
      }
    }
    return best;
  }

  /// Purchases and equips [charm] from the Enchanter's Workshop, depositing sales tax.
  bool buyCharm({
    required HeroEntity hero,
    required ItemDefinition charm,
    required Set<String> unlockedItemIds,
    required BuildingState? smithy,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    BuildingState? royalTaxOffice,
    double skillTreeTaxBonus = 0.0,
  }) {
    if (!unlockedItemIds.contains(charm.id) ||
        charm.type != ItemType.charm ||
        hero.pocketGold < charm.price) {
      return false;
    }
    hero.pocketGold -= charm.price;
    hero.equippedCharm = charm;
    final int tax = computeSalesTax(
      charm.price,
      smithy,
      royalTaxOffice: royalTaxOffice,
      skillTreeTaxBonus: skillTreeTaxBonus,
      heroTaxMultiplier: 1.0 + hero.quirkSalesTaxBonusMult,
    );
    setTreasury(getTreasury() + tax);
    return true;
  }

  /// Finds the strongest affordable Cozy Bakery pastry for [hero] unlocked by
  /// [unlockedItemIds] and [charterStarRank].
  ItemDefinition? findBestAffordablePastry(
    HeroEntity hero,
    List<ItemDefinition> catalog, {
    required Set<String> unlockedItemIds,
    int charterStarRank = 1,
  }) {
    if (hero.hasPastryBuff) {
      return null;
    }
    ItemDefinition? best;
    for (final ItemDefinition item in catalog) {
      if (item.type != ItemType.pastry) {
        continue;
      }
      if (!unlockedItemIds.contains(item.id)) {
        continue;
      }
      if (item.minCharterStar > charterStarRank || hero.level < item.minLevel) {
        continue;
      }
      if (hero.pocketGold < item.price) {
        continue;
      }
      if (best == null || item.hasteBonus > best.hasteBonus) {
        best = item;
      }
    }
    return best;
  }

  /// Purchases and consumes [pastry] at the Cozy Bakery, applying Warm Ovens
  /// haste & duration bonuses and depositing sales tax into Treasury.
  bool buyPastry({
    required HeroEntity hero,
    required ItemDefinition pastry,
    required Set<String> unlockedItemIds,
    required BuildingState? bakery,
    required BuildingState? smithy,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    BuildingState? royalTaxOffice,
    double skillTreeTaxBonus = 0.0,
  }) {
    if (!unlockedItemIds.contains(pastry.id) ||
        pastry.type != ItemType.pastry ||
        hero.pocketGold < pastry.price) {
      return false;
    }
    final double ovenBonus = bakery?.totalBonus ?? 0.0;
    final double pastryMult = 1.0 + ovenBonus + hero.quirkPastryPotencyBonus;
    hero.pocketGold -= pastry.price;
    hero.pastryHasteBonus = pastry.hasteBonus * pastryMult;
    hero.pastryBuffRemaining = pastry.buffDurationSec * pastryMult;
    final int tax = computeSalesTax(
      pastry.price,
      smithy,
      royalTaxOffice: royalTaxOffice,
      skillTreeTaxBonus: skillTreeTaxBonus,
      heroTaxMultiplier: 1.0 + hero.quirkSalesTaxBonusMult,
    );
    setTreasury(getTreasury() + tax);
    return true;
  }

  /// Hero residential cottage construction cost in pocket gold.
  static const int cottageBuildCost = 200;

  /// Two-Story Manor upgrade cost in pocket gold at 4-Star Lv.15+.
  static const int manorUpgradeCost = 600;

  /// Claims an empty [lot] for [hero] to build a personal Cottage (`+15%`
  /// recovery speed and periodic rent tribute). Returns `true` on success.
  bool claimResidentialLot({
    required HeroEntity hero,
    required BuildingState lot,
    required BuildingState? smithy,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
  }) {
    if (lot.kind != BuildingKind.residentialLot ||
        lot.housingTier != HousingTier.emptyLot ||
        hero.homeBuildingId != null ||
        hero.pocketGold < cottageBuildCost) {
      return false;
    }
    hero.pocketGold -= cottageBuildCost;
    hero.homeBuildingId = lot.id;
    hero.housingRecoveryBonus = 0.15;
    lot.housingTier = HousingTier.cottage;
    lot.ownerHeroId = hero.id;
    lot.name = "${hero.name.split(' ').first}'s Cottage";
    lot.rentTimerSec = 60.0;
    final int tax = computeSalesTax(
      cottageBuildCost,
      smithy,
      heroTaxMultiplier: 1.0 + hero.quirkSalesTaxBonusMult,
    );
    setTreasury(getTreasury() + tax);
    return true;
  }

  /// Upgrades an owned Cottage to a `Two-Story Manor` (`+30%` recovery speed
  /// & 2x rent) when [charterStarRank] >= 4 and owner is Level 15+.
  bool upgradeCottageToManor({
    required HeroEntity hero,
    required BuildingState lot,
    required int charterStarRank,
    required BuildingState? smithy,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
  }) {
    if (charterStarRank < 4 ||
        hero.level < 15 ||
        lot.kind != BuildingKind.residentialLot ||
        lot.housingTier != HousingTier.cottage ||
        lot.ownerHeroId != hero.id ||
        hero.pocketGold < manorUpgradeCost) {
      return false;
    }
    hero.pocketGold -= manorUpgradeCost;
    hero.housingRecoveryBonus = 0.30;
    lot.housingTier = HousingTier.manor;
    lot.name = "${hero.name.split(' ').first}'s Manor";
    final int tax = computeSalesTax(
      manorUpgradeCost,
      smithy,
      heroTaxMultiplier: 1.0 + hero.quirkSalesTaxBonusMult,
    );
    setTreasury(getTreasury() + tax);
    return true;
  }

  /// Purchases and equips [item] for [hero], depositing sales tax into Treasury.
  bool buyAndEquipItem({
    required HeroEntity hero,
    required ItemDefinition item,
    required Set<String> unlockedItemIds,
    required BuildingState? smithy,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    BuildingState? royalTaxOffice,
    double skillTreeTaxBonus = 0.0,
  }) {
    if (!unlockedItemIds.contains(item.id) ||
        hero.level < item.minLevel ||
        hero.pocketGold < item.price) {
      return false;
    }
    if (item.classReq != null && item.classReq != hero.role) {
      return false;
    }
    if (item.type == ItemType.weapon) {
      final int current = hero.equippedWeapon?.powerScore ?? 0;
      if (item.powerScore <= current) {
        return false;
      }
      hero.equippedWeapon = item;
      hero.highestWeaponAtkThisRun =
          math.max(hero.highestWeaponAtkThisRun, item.atkBonus);
    } else if (item.type == ItemType.armor) {
      final int current = hero.equippedArmor?.powerScore ?? 0;
      if (item.powerScore <= current) {
        return false;
      }
      hero.equippedArmor = item;
    } else {
      return false;
    }

    hero.pocketGold -= item.price;
    final int tax = computeSalesTax(
      item.price,
      smithy,
      royalTaxOffice: royalTaxOffice,
      skillTreeTaxBonus: skillTreeTaxBonus,
      heroTaxMultiplier: 1.0 + hero.quirkSalesTaxBonusMult,
    );
    setTreasury(getTreasury() + tax);
    return true;
  }

  /// Returns `true` when [hero]'s assigned [hero.careerGoalClassId] has its
  /// level, Specialization Hall, and Grandmaster Wing prerequisites satisfied.
  bool isCareerGoalEligible(
    HeroEntity hero,
    Map<String, BuildingState> buildings,
  ) {
    final HeroClassId? goalId = hero.careerGoalClassId;
    if (goalId == null) {
      return false;
    }
    final ClassEvolutionDefinition def = ClassEvolutionCatalog.byId(goalId);
    if (def.parentClassId != hero.classId || hero.level < def.minLevel) {
      return false;
    }
    final String? reqHallId = def.requiredBuildingId;
    if (reqHallId == null) {
      return true;
    }
    final BuildingState? hall = buildings[reqHallId];
    if (hall == null) {
      return false;
    }
    if (def.requiresGrandmasterWing && !hall.hasGrandmasterWing) {
      return false;
    }
    return true;
  }

  /// Returns `true` when [hero] can currently afford and complete their assigned
  /// Career Goal Promotion Crest at its Specialization Hall.
  bool canPurchaseCareerGoal(
    HeroEntity hero,
    Map<String, BuildingState> buildings,
  ) {
    if (!isCareerGoalEligible(hero, buildings)) {
      return false;
    }
    final ClassEvolutionDefinition def =
        ClassEvolutionCatalog.byId(hero.careerGoalClassId!);
    return hero.pocketGold >= def.crestCost;
  }

  /// Purchases the Promotion Crest for [hero]'s assigned [hero.careerGoalClassId],
  /// advances `classId` + `aiRole`, deposits sales tax, restores full HP/MP,
  /// and triggers the golden promotion pulse. Returns `true` on success.
  bool buyPromotionCrest({
    required HeroEntity hero,
    required Map<String, BuildingState> buildings,
    required BuildingState? smithy,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    BuildingState? royalTaxOffice,
    double skillTreeTaxBonus = 0.0,
  }) {
    if (!canPurchaseCareerGoal(hero, buildings)) {
      return false;
    }
    final ClassEvolutionDefinition def =
        ClassEvolutionCatalog.byId(hero.careerGoalClassId!);
    hero.pocketGold -= def.crestCost;
    hero.classId = def.id;
    hero.aiRole = def.aiRole;
    hero.careerGoalClassId = null;
    hero.currentHp = hero.maxHp.toDouble();
    hero.currentMp = hero.maxMp.toDouble();
    hero.promotionPulseRemaining = 2.2;
    hero.statusText = 'Promoted to ${def.displayName}!';

    final int tax = computeSalesTax(
      def.crestCost,
      smithy,
      royalTaxOffice: royalTaxOffice,
      skillTreeTaxBonus: skillTreeTaxBonus,
      heroTaxMultiplier: 1.0 + hero.quirkSalesTaxBonusMult,
    );
    setTreasury(getTreasury() + tax);
    return true;
  }

  /// Finds the next affordable researched Guild Hall or Specialization skill for [hero].
  SkillDefinition? findBestAffordableSkill(
    HeroEntity hero,
    List<SkillDefinition> catalog,
    Set<String> researchedSkillIds, {
    Map<String, BuildingState> buildings = const <String, BuildingState>{},
  }) {
    for (final SkillDefinition skill in catalog) {
      if (skill.classReq != hero.role) {
        continue;
      }
      if (skill.requiredClassId != null &&
          !ClassEvolutionCatalog.matchesOrDescendsFrom(
            hero.classId,
            skill.requiredClassId!,
          )) {
        continue;
      }
      if (skill.requiresGrandmasterWing &&
          !(buildings[skill.buildingId]?.hasGrandmasterWing ?? false)) {
        continue;
      }
      if (!researchedSkillIds.contains(skill.id)) {
        continue;
      }
      if (hero.hasSkill(skill.id)) {
        continue;
      }
      if (hero.level < skill.minLevel || hero.pocketGold < skill.heroBuyCost) {
        continue;
      }
      return skill;
    }
    return null;
  }

  /// Teaches a researched [skill] to [hero] and deposits sales tax into Treasury.
  bool buySkill({
    required HeroEntity hero,
    required SkillDefinition skill,
    required Set<String> researchedSkillIds,
    required BuildingState? smithy,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    Map<String, BuildingState> buildings = const <String, BuildingState>{},
    BuildingState? royalTaxOffice,
    double skillTreeTaxBonus = 0.0,
  }) {
    final bool classAllowed = skill.requiredClassId == null ||
        ClassEvolutionCatalog.matchesOrDescendsFrom(
          hero.classId,
          skill.requiredClassId!,
        );
    final bool wingAllowed = !skill.requiresGrandmasterWing ||
        (buildings[skill.buildingId]?.hasGrandmasterWing ?? false);
    if (!researchedSkillIds.contains(skill.id) ||
        hero.hasSkill(skill.id) ||
        skill.classReq != hero.role ||
        !classAllowed ||
        !wingAllowed ||
        hero.level < skill.minLevel ||
        hero.pocketGold < skill.heroBuyCost) {
      return false;
    }
    hero.pocketGold -= skill.heroBuyCost;
    hero.learnSkill(skill);
    final int tax = computeSalesTax(
      skill.heroBuyCost,
      smithy,
      royalTaxOffice: royalTaxOffice,
      skillTreeTaxBonus: skillTreeTaxBonus,
      heroTaxMultiplier: 1.0 + hero.quirkSalesTaxBonusMult,
    );
    setTreasury(getTreasury() + tax);
    return true;
  }

  /// Returns `true` if [hero] currently wants and can afford any town purchase.
  bool hasAnyAffordableTownPurchase({
    required HeroEntity hero,
    required List<ItemDefinition> items,
    required List<SkillDefinition> skills,
    required Set<String> unlockedItemIds,
    required Set<String> researchedSkillIds,
    Map<String, BuildingState> buildings = const <String, BuildingState>{},
    int charterStarRank = 1,
    bool hasBakery = false,
    bool hasEnchanter = false,
  }) {
    if (canPurchaseCareerGoal(hero, buildings)) {
      return true;
    }
    final ItemDefinition? potion = findBestAffordablePotion(
      hero,
      items,
      unlockedItemIds: unlockedItemIds,
      charterStarRank: charterStarRank,
    );
    if (potion != null && needsPotions(hero, potion)) {
      return true;
    }
    final bool savingForCrest = isCareerGoalEligible(hero, buildings);
    if (!savingForCrest) {
      if (findBestAffordableEquipment(
            hero,
            items,
            unlockedItemIds: unlockedItemIds,
            charterStarRank: charterStarRank,
          ) !=
          null) {
        return true;
      }
      if (hasBakery &&
          findBestAffordablePastry(
                hero,
                items,
                unlockedItemIds: unlockedItemIds,
                charterStarRank: charterStarRank,
              ) !=
              null) {
        return true;
      }
      if (hasEnchanter &&
          findBestAffordableCharm(
                hero,
                items,
                unlockedItemIds: unlockedItemIds,
                charterStarRank: charterStarRank,
              ) !=
              null) {
        return true;
      }
    }
    if (findBestAffordableSkill(
          hero,
          skills,
          researchedSkillIds,
          buildings: buildings,
        ) !=
        null) {
      return true;
    }
    return false;
  }

  /// Charges the Hot Cocoa recovery fee, waiving it if the hero holds `0g` so
  /// pocket gold never becomes negative. Returns the actual gold collected.
  int chargeHotCocoaFee({
    required HeroEntity hero,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
  }) {
    if (hero.pocketGold <= 0 || rules.hotCocoaRecoveryFee <= 0) {
      return 0;
    }
    final int fee = math.min(hero.pocketGold, rules.hotCocoaRecoveryFee);
    hero.pocketGold -= fee;
    setTreasury(getTreasury() + fee);
    return fee;
  }
}
