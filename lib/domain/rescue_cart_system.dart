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

  /// Computes knockout recovery nap duration in seconds using Cozy Beds scaling:
  /// `(HeroLevel * baseNapSecondsPerLevel) / (1.0 + CozyBedsLevel * bonusPerLevel)`.
  double computeNapDurationSeconds({
    required int heroLevel,
    required BuildingState? innBuilding,
  }) {
    final int safeLevel = math.max(1, heroLevel);
    final double cozyBedsBonus = innBuilding?.totalBonus ?? 0.0;
    final double divisor = 1.0 + cozyBedsBonus;
    return (safeLevel * rules.baseNapSecondsPerLevel) / divisor;
  }

  /// Enqueues [heroId] for rescue if not already queued or carried.
  void enqueueHero(RescueCartEntity cart, String heroId) {
    if (cart.targetHeroId == heroId || cart.queue.contains(heroId)) {
      return;
    }
    cart.queue.add(heroId);
  }

  /// Advances the Rescue Cart movement, pickups, and Inn drop-offs.
  void tick({
    required RescueCartEntity cart,
    required List<HeroEntity> heroes,
    required BuildingState innBuilding,
    required double dt,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    required List<SimulationEvent> events,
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
      final bool arrivedAtInn = cart.position.moveToward(
        innBuilding.position,
        cart.speed * dt,
      );
      if (targetHero != null && targetHero.isCarriedByCart) {
        targetHero.position = cart.position.clone();
      }
      if (arrivedAtInn) {
        if (targetHero != null) {
          _dropOffAtInn(
            hero: targetHero,
            innBuilding: innBuilding,
            getTreasury: getTreasury,
            setTreasury: setTreasury,
            events: events,
          );
        }
        cart.targetHeroId = null;
        cart.state = RescueCartState.idleAtInn;
      }
    }
  }

  void _dropOffAtInn({
    required HeroEntity hero,
    required BuildingState innBuilding,
    required int Function() getTreasury,
    required void Function(int newTreasury) setTreasury,
    required List<SimulationEvent> events,
  }) {
    hero.isCarriedByCart = false;
    hero.position = innBuilding.position.clone();
    hero.velocity = Vector2.zero();
    hero.state = HeroState.restAtInn;
    hero.insideBuildingId = innBuilding.id;
    hero.buildingVisitRemaining = 0.0;
    hero.targetMonsterId = null;
    hero.targetCampId = null;
    hero.cozyBedsBonus = innBuilding.totalBonus;

    final double napSec = computeNapDurationSeconds(
      heroLevel: hero.level,
      innBuilding: innBuilding,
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
        ? 'Recovering with Hot Cocoa (-${fee}g)'
        : 'Recovering on the house (0g)';

    events.add(
      SimulationEvent(
        type: SimulationEventType.heroRecovered,
        position: innBuilding.position.clone(),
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
