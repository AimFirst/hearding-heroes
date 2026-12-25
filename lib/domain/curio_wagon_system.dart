import 'dart:math' as math;

import 'models.dart';

/// Single relic offer displayed by the Traveling Curio Wagon at the Plaza.
class CurioOffer {
  /// Creates a Curio Wagon offer.
  CurioOffer({
    required this.id,
    required this.relicId,
    required this.price,
    this.isPinned = false,
    this.isPurchased = false,
  });

  final String id;
  final String relicId;
  final int price;
  bool isPinned;
  bool isPurchased;
}

/// Periodic Traveling Curio Wagon visiting the Town Plaza every 5–8 minutes
/// of active time (staying 90s) with 3 rotating Town/Economy Relics and a
/// 1-slot Pin lock (GDD §8.6).
class CurioWagonSystem {
  /// Creates a Curio Wagon controller seeded by [random].
  CurioWagonSystem({
    required math.Random random,
  }) : _random = random {
    timerSec = _rollVisitInterval();
  }

  final math.Random _random;

  /// Minimum active simulation interval between wagon arrivals (`5 minutes`).
  static const double visitIntervalMinSec = 300.0;

  /// Maximum active simulation interval between wagon arrivals (`8 minutes`).
  static const double visitIntervalMaxSec = 480.0;

  /// Active simulation stay duration once parked at the Plaza (`90s`).
  static const double stayDurationSec = 90.0;

  /// Concurrent relic offers shown per visit.
  static const int offerSlots = 3;

  /// Maximum offers the player may pin across rotations/departures.
  static const int maxPinnedOffers = 1;

  /// Escalating cost multiplier for manual early summons/refreshes.
  static const double refreshCostMultiplier = 1.5;

  /// Hard cap on manual summon/refresh cost.
  static const int maxSummonCost = 500000;

  /// Charter-scaled base Treasury gold cost to summon or refresh the wagon.
  static const Map<int, int> charterBaseSummonCosts = <int, int>{
    1: 150,
    2: 300,
    3: 600,
    4: 1200,
    5: 2500,
  };

  /// Whether the wagon is currently parked at the Town Plaza.
  bool isVisiting = false;

  /// Seconds remaining until arrival (if away) or departure (if visiting).
  double timerSec = 360.0;

  /// Consecutive manual summon/refresh actions in the current cycle.
  int manualSummonCount = 0;

  /// Monotonic offer ID counter.
  int nextOfferSeq = 1;

  /// Active offer slots for the current or pinned visit.
  final List<CurioOffer> offers = <CurioOffer>[];

  /// Current Treasury gold cost to summon the wagon early or refresh offers.
  int nextSummonOrRefreshCost(int charterStarRank) {
    final int star = charterStarRank.clamp(1, 5);
    final int base = charterBaseSummonCosts[star] ?? 150;
    final int exp = manualSummonCount.clamp(0, 12);
    final num raw = base * math.pow(refreshCostMultiplier, exp);
    return raw.round().clamp(0, maxSummonCost);
  }

  /// Advances visit/departure timers and emits arrival/departure events.
  bool tick({
    required double dt,
    required int charterStarRank,
    required Vector2 plazaPos,
    required List<SimulationEvent> events,
  }) {
    if (dt <= 0.0) {
      return false;
    }
    timerSec -= dt;
    if (timerSec > 0.0) {
      return false;
    }
    if (!isVisiting) {
      isVisiting = true;
      timerSec = stayDurationSec;
      manualSummonCount = 0;
      _rollOffers(charterStarRank);
      events.add(
        SimulationEvent(
          type: SimulationEventType.curioWagonArrived,
          position: plazaPos.clone(),
          text: 'Curio Wagon arrived!',
        ),
      );
      return true;
    }
    isVisiting = false;
    timerSec = _rollVisitInterval();
    offers.removeWhere((CurioOffer o) => !o.isPinned || o.isPurchased);
    events.add(
      SimulationEvent(
        type: SimulationEventType.curioWagonDeparted,
        position: plazaPos.clone(),
        text: 'Curio Wagon departed',
      ),
    );
    return true;
  }

  /// Manually summons the wagon (if away) or refreshes unpinned offers (if here).
  void summonOrRefresh({
    required int charterStarRank,
    required Vector2 plazaPos,
    required List<SimulationEvent> events,
  }) {
    manualSummonCount += 1;
    final bool wasAway = !isVisiting;
    isVisiting = true;
    timerSec = stayDurationSec;
    offers.removeWhere((CurioOffer o) => !o.isPinned || o.isPurchased);
    _rollOffers(charterStarRank);
    events.add(
      SimulationEvent(
        type: SimulationEventType.curioWagonArrived,
        position: plazaPos.clone(),
        text: wasAway ? 'Curio Wagon summoned!' : 'Curio stock refreshed!',
      ),
    );
  }

  /// Toggles the 1-slot Pin lock on [offerId].
  bool togglePin(String offerId) {
    CurioOffer? target;
    for (final CurioOffer o in offers) {
      if (o.id == offerId && !o.isPurchased) {
        target = o;
        break;
      }
    }
    if (target == null) {
      return false;
    }
    if (target.isPinned) {
      target.isPinned = false;
      return true;
    }
    for (final CurioOffer o in offers) {
      o.isPinned = false;
    }
    target.isPinned = true;
    return true;
  }

  /// Returns the unpurchased offer matching [offerId], or `null`.
  CurioOffer? findOffer(String offerId) {
    for (final CurioOffer o in offers) {
      if (o.id == offerId && !o.isPurchased) {
        return o;
      }
    }
    return null;
  }

  /// Marks [offerId] purchased and clears its pin lock.
  CurioOffer? markPurchased(String offerId) {
    final CurioOffer? offer = findOffer(offerId);
    if (offer == null) {
      return null;
    }
    offer
      ..isPurchased = true
      ..isPinned = false;
    return offer;
  }

  /// Restores persisted Curio Wagon state safely from a save snapshot.
  void restoreState({
    required bool savedIsVisiting,
    required double savedTimerSec,
    required int savedManualSummonCount,
    required int savedNextOfferSeq,
    required List<CurioOffer> savedOffers,
  }) {
    isVisiting = savedIsVisiting;
    timerSec = savedTimerSec.clamp(
      0.0,
      savedIsVisiting ? stayDurationSec : visitIntervalMaxSec,
    );
    manualSummonCount = math.max(0, savedManualSummonCount);
    nextOfferSeq = math.max(1, savedNextOfferSeq);
    offers.clear();

    int pinnedCount = 0;
    final Set<String> seenIds = <String>{};
    for (final CurioOffer o in savedOffers) {
      if (offers.length >= offerSlots) {
        break;
      }
      if (TownRelicCatalog.byId(o.relicId) == null || !seenIds.add(o.id)) {
        continue;
      }
      final bool allowPin =
          o.isPinned && !o.isPurchased && pinnedCount < maxPinnedOffers;
      if (allowPin) {
        pinnedCount += 1;
      }
      offers.add(
        CurioOffer(
          id: o.id,
          relicId: o.relicId,
          price: math.max(0, o.price),
          isPinned: allowPin,
          isPurchased: o.isPurchased,
        ),
      );
      final int idx = o.id.lastIndexOf('_');
      if (idx >= 0 && idx + 1 < o.id.length) {
        final int? parsed = int.tryParse(o.id.substring(idx + 1));
        if (parsed != null && parsed >= nextOfferSeq) {
          nextOfferSeq = parsed + 1;
        }
      }
    }
    if (timerSec <= 0.0) {
      timerSec = isVisiting ? stayDurationSec : _rollVisitInterval();
    }
  }

  /// Resets timer state cleanly when Founding a New Charter.
  void resetForNewCharter() {
    isVisiting = false;
    timerSec = _rollVisitInterval();
    manualSummonCount = 0;
    offers.removeWhere((CurioOffer o) => !o.isPinned || o.isPurchased);
  }

  void _rollOffers(int charterStarRank) {
    final Set<String> usedRelicIds = <String>{
      for (final CurioOffer o in offers) o.relicId,
    };
    final int star = charterStarRank.clamp(1, 5);
    final double priceScale = 1.0 + (star - 1) * 0.45;

    while (offers.length < offerSlots) {
      final List<TownRelicDefinition> available = TownRelicCatalog.curioPool
          .where((TownRelicDefinition r) => !usedRelicIds.contains(r.id))
          .toList(growable: false);
      final List<TownRelicDefinition> pool =
          available.isNotEmpty ? available : TownRelicCatalog.curioPool;
      final TownRelicDefinition picked = pool[_random.nextInt(pool.length)];
      usedRelicIds.add(picked.id);
      final int price = math.max(50, (picked.curioBasePrice * priceScale).round());
      final int seq = nextOfferSeq++;
      offers.add(
        CurioOffer(
          id: 'curio_$seq',
          relicId: picked.id,
          price: price,
        ),
      );
    }
  }

  double _rollVisitInterval() {
    return visitIntervalMinSec +
        _random.nextDouble() * (visitIntervalMaxSec - visitIntervalMinSec);
  }
}
