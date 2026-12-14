import 'dart:math' as math;

import 'config.dart';
import 'models.dart';

/// Closed-loop town economy, shop sales tax, micro-upgrade, and bounty rules.
class EconomySystem {
  /// Creates an economy system bound to [rules].
  EconomySystem(this.rules);

  /// Simulation economic tuning rules.
  final SimulationRulesConfig rules;

  /// Effective shop sales tax rate accounting for Smithy's Master Anvil.
  double effectiveSalesTaxCut(BuildingState? smithy) {
    final double bonus = smithy?.totalBonus ?? 0.0;
    return (rules.baseSalesTaxCut + bonus).clamp(0.0, 0.85);
  }

  /// Computes the Treasury tax gold yielded from a shop transaction of [price].
  int computeSalesTax(int price, BuildingState? smithy) {
    if (price <= 0) {
      return 0;
    }
    return (price * effectiveSalesTaxCut(smithy)).floor();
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
    required BuildingState? smithy,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
  }) {
    int bought = 0;
    while (hero.potions < hero.maxPotions && hero.pocketGold >= potionItem.price) {
      hero.pocketGold -= potionItem.price;
      hero.potions += 1;
      bought += 1;
      final int tax = computeSalesTax(potionItem.price, smithy);
      setTreasury(getTreasury() + tax);
    }
    return bought;
  }

  /// Finds the strongest affordable weapon or armor upgrade for [hero].
  ItemDefinition? findBestAffordableEquipment(
    HeroEntity hero,
    List<ItemDefinition> catalog,
  ) {
    ItemDefinition? bestChoice;
    int bestGain = 0;

    for (final ItemDefinition item in catalog) {
      if (item.type == ItemType.consumable) {
        continue;
      }
      if (item.classReq != null && item.classReq != hero.role) {
        continue;
      }
      if (hero.level < item.minLevel || hero.pocketGold < item.price) {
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

  /// Purchases and equips [item] for [hero], depositing sales tax into Treasury.
  bool buyAndEquipItem({
    required HeroEntity hero,
    required ItemDefinition item,
    required BuildingState? smithy,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
  }) {
    if (hero.level < item.minLevel || hero.pocketGold < item.price) {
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
    final int tax = computeSalesTax(item.price, smithy);
    setTreasury(getTreasury() + tax);
    return true;
  }

  /// Finds the next affordable researched Guild Hall skill for [hero].
  SkillDefinition? findBestAffordableSkill(
    HeroEntity hero,
    List<SkillDefinition> catalog,
    Set<String> researchedSkillIds,
  ) {
    for (final SkillDefinition skill in catalog) {
      if (skill.classReq != hero.role) {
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
  }) {
    if (!researchedSkillIds.contains(skill.id) ||
        hero.hasSkill(skill.id) ||
        skill.classReq != hero.role ||
        hero.level < skill.minLevel ||
        hero.pocketGold < skill.heroBuyCost) {
      return false;
    }
    hero.pocketGold -= skill.heroBuyCost;
    hero.learnSkill(skill);
    final int tax = computeSalesTax(skill.heroBuyCost, smithy);
    setTreasury(getTreasury() + tax);
    return true;
  }

  /// Returns `true` if [hero] currently wants and can afford any town purchase.
  bool hasAnyAffordableTownPurchase({
    required HeroEntity hero,
    required List<ItemDefinition> items,
    required List<SkillDefinition> skills,
    required Set<String> researchedSkillIds,
  }) {
    for (final ItemDefinition item in items) {
      if (item.type == ItemType.consumable && needsPotions(hero, item)) {
        return true;
      }
    }
    if (findBestAffordableEquipment(hero, items) != null) {
      return true;
    }
    if (findBestAffordableSkill(hero, skills, researchedSkillIds) != null) {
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
