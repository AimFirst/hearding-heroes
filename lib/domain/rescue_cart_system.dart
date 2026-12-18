import 'dart:math' as math;

import 'config.dart';
import 'economy_system.dart';
import 'models.dart';

/// Invulnerable Inn Rescue Cart dispatcher and knockout recovery handler.
class RescueCartSystem {
  /// Creates the rescue cart system.
  RescueCartSystem({
    required this.rules,
    required this.economy,
  });

  /// Economic and nap tuning rules.
  final SimulationRulesConfig rules;

  /// Economy helper used for Hot Cocoa recovery fee processing.
  final EconomySystem economy;

  /// Computes knockout recovery nap duration in seconds using Cozy Beds,
  /// Devout Vows (`A2_DEVOUT_VOWS`), and residential housing scaling:
  /// `min(300, HeroLevel * baseNapSecondsPerLevel) / (1.0 + CozyBeds + Housing + DevoutVows)`.
  double computeNapDurationSeconds({
    required int heroLevel,
    required BuildingState? innBuilding,
    double housingBonus = 0.0,
    double skillTreeRecoveryBonus = 0.0,
  }) {
    final int safeLevel = math.max(1, heroLevel);
    final double baseSec =
        math.min(300.0, safeLevel * rules.baseNapSecondsPerLevel);
    final double cozyBedsBonus = innBuilding?.totalBonus ?? 0.0;
    final double divisor =
        1.0 + cozyBedsBonus + housingBonus + skillTreeRecoveryBonus;
    return baseSec / divisor;
  }

  /// Enqueues [heroId] for rescue if not already queued or carried.
  void enqueueHero(RescueCartEntity cart, String heroId) {
    if (cart.targetHeroId == heroId || cart.queue.contains(heroId)) {
      return;
    }
    cart.queue.add(heroId);
  }

  /// Advances the Rescue Cart movement, pickups, and Inn / Cottage drop-offs.
  void tick({
    required RescueCartEntity cart,
    required List<HeroEntity> heroes,
    required BuildingState innBuilding,
    required double dt,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    required List<SimulationEvent> events,
    Map<String, BuildingState>? buildings,
    double skillTreeRecoveryBonus = 0.0,
  }) {
    // Ensure any knocked-out hero not yet tracked gets queued.
    for (final HeroEntity hero in heroes) {
      if (hero.isKnockedOut && !hero.isCarriedByCart) {
        enqueueHero(cart, hero.id);
      }
    }

    if (cart.state == RescueCartState.idleAtInn) {
      if (cart.queue.isEmpty) {
        cart.position = innBuilding.position.clone();
        return;
      }
      cart.targetHeroId = cart.queue.removeAt(0);
      cart.state = RescueCartState.dispatchedToHero;
    }

    final HeroEntity? targetHero = _findHero(heroes, cart.targetHeroId);
    if (targetHero == null || !targetHero.isKnockedOut) {
      cart.targetHeroId = null;
      cart.state = RescueCartState.returningToInn;
    }

    if (cart.state == RescueCartState.dispatchedToHero && targetHero != null) {
      final bool reached = cart.position.moveToward(
        targetHero.position,
        cart.speed * dt,
      );
      if (reached) {
        targetHero.isCarriedByCart = true;
        targetHero.statusText = 'Carried in Inn Rescue Cart';
        cart.state = RescueCartState.returningToInn;
      }
      return;
    }

    if (cart.state == RescueCartState.returningToInn) {
      final BuildingState dropOff = _resolveDropOffBuilding(
        hero: targetHero,
        innBuilding: innBuilding,
        buildings: buildings,
      );
      final bool arrivedAtDest = cart.position.moveToward(
        dropOff.position,
        cart.speed * dt,
      );
      if (targetHero != null && targetHero.isCarriedByCart) {
        targetHero.position = cart.position.clone();
      }
      if (arrivedAtDest) {
        if (targetHero != null) {
          _dropOffAtLodging(
            hero: targetHero,
            innBuilding: innBuilding,
            lodging: dropOff,
            getTreasury: getTreasury,
            setTreasury: setTreasury,
            events: events,
            skillTreeRecoveryBonus: skillTreeRecoveryBonus,
          );
        }
        cart.targetHeroId = null;
        cart.state = RescueCartState.idleAtInn;
      }
    }
  }

  BuildingState _resolveDropOffBuilding({
    required HeroEntity? hero,
    required BuildingState innBuilding,
    required Map<String, BuildingState>? buildings,
  }) {
    if (hero != null &&
        hero.homeBuildingId != null &&
        buildings != null) {
      final BuildingState? home = buildings[hero.homeBuildingId];
      if (home != null && home.housingTier != HousingTier.emptyLot) {
        return home;
      }
    }
    return innBuilding;
  }

  void _dropOffAtLodging({
    required HeroEntity hero,
    required BuildingState innBuilding,
    required BuildingState lodging,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    required List<SimulationEvent> events,
    double skillTreeRecoveryBonus = 0.0,
  }) {
    hero.isCarriedByCart = false;
    hero.position = lodging.position.clone();
    hero.velocity = Vector2.zero();
    hero.state = HeroState.restAtInn;
    hero.insideBuildingId = lodging.id;
    hero.buildingVisitRemaining = 0.0;
    hero.targetMonsterId = null;
    hero.targetCampId = null;
    hero.cozyBedsBonus = innBuilding.totalBonus;
    final double houseBonus = lodging.housingRecoveryBonus;
    hero.housingRecoveryBonus = math.max(hero.housingRecoveryBonus, houseBonus);

    final double napSec = computeNapDurationSeconds(
      heroLevel: hero.level,
      innBuilding: innBuilding,
      housingBonus: hero.housingRecoveryBonus,
      skillTreeRecoveryBonus: skillTreeRecoveryBonus,
    );
    hero.recoveryNapTotal = napSec;
    hero.recoveryNapRemaining = napSec;
    // Bandaged upon admission so HP > 0 immediately on entering RestAtInn.
    hero.currentHp = math.max(1.0, hero.maxHp * 0.15);

    final int fee = economy.chargeHotCocoaFee(
      hero: hero,
      getTreasury: getTreasury,
      setTreasury: setTreasury,
    );
    hero.needsHotCocoaFee = false;
    hero.statusText = fee > 0
        ? 'Recovering at ${lodging.name} (-${fee}g)'
        : 'Recovering at ${lodging.name} (0g)';

    events.add(
      SimulationEvent(
        type: SimulationEventType.heroRecovered,
        position: lodging.position.clone(),
        value: fee,
        text: fee > 0 ? 'Cocoa -${fee}g' : 'Fee Waived!',
        entityId: hero.id,
      ),
    );
  }

  HeroEntity? _findHero(List<HeroEntity> heroes, String? id) {
    if (id == null) {
      return null;
    }
    for (final HeroEntity h in heroes) {
      if (h.id == id) {
        return h;
      }
    }
    return null;
  }
}
