import 'dart:math' as math;

import 'models.dart';

/// Immutable summary produced when processing offline absence catch-up.
class OfflineCatchUpReport {
  /// Creates an offline catch-up report.
  const OfflineCatchUpReport({
    required this.elapsedSeconds,
    required this.cappedSeconds,
    required this.housingTributeGold,
    required this.wellRestedActivated,
    required this.wellRestedDurationSec,
    required this.napsCompleted,
  });

  /// Total real-world elapsed absence in seconds.
  final double elapsedSeconds;

  /// Effective simulated absence capped at the 8-hour overnight ceiling.
  final double cappedSeconds;

  /// Overnight housing & tavern tribute added to the Town Treasury.
  final int housingTributeGold;

  /// Whether the 10-minute `+25% XP/Gold` Well-Rested aura was activated.
  final bool wellRestedActivated;

  /// Duration of the active Well-Rested aura in seconds (`600s` when enabled).
  final double wellRestedDurationSec;

  /// Number of knocked-out / napping heroes who completed recovery while away.
  final int napsCompleted;
}

/// Pure-Dart offline catch-up calculator honoring GDD §3.2 rules:
/// - Overnight housing tribute capped at 8 hours (`28,800s`).
/// - Returns after `>= 30 minutes` grant 10 minutes (`600s`) of `Well-Rested`
///   (`+25%` XP and `+25%` Gold drops).
class OfflineCatchUpSystem {
  /// Const constructor for offline catch-up calculations.
  const OfflineCatchUpSystem();

  /// Maximum overnight reward window (8 hours).
  static const double maxOfflineSeconds = 8.0 * 3600.0;

  /// Minimum absence required to trigger the `Well-Rested` return aura (30 min).
  static const double minWellRestedAbsenceSec = 30.0 * 60.0;

  /// Active duration of the `Well-Rested` aura (10 minutes).
  static const double wellRestedDurationSec = 10.0 * 60.0;

  /// Fractional bonus applied to XP & Gold while `Well-Rested` is active (+25%).
  static const double wellRestedBonusMultiplier = 0.25;

  /// Applies [elapsed] offline time to [buildings] and [heroes] and returns a
  /// structured [OfflineCatchUpReport] with Treasury tribute & buff updates.
  OfflineCatchUpReport calculateAndApply({
    required Duration elapsed,
    required Map<String, BuildingState> buildings,
    required List<HeroEntity> heroes,
  }) {
    final double rawSec = math.max(0.0, elapsed.inMilliseconds / 1000.0);
    final double cappedSec = math.min(rawSec, maxOfflineSeconds);
    if (cappedSec <= 0.0) {
      return const OfflineCatchUpReport(
        elapsedSeconds: 0.0,
        cappedSeconds: 0.0,
        housingTributeGold: 0,
        wellRestedActivated: false,
        wellRestedDurationSec: 0.0,
        napsCompleted: 0,
      );
    }

    final double hours = cappedSec / 3600.0;
    final BuildingState? inn = buildings['inn_cozy_tavern'];
    final double innHourlyRate = 20.0 + (inn?.upgradeLevel ?? 0) * 2.0;

    double hourlyTribute = inn != null ? innHourlyRate : 0.0;
    final Map<String, HeroEntity> heroesById = <String, HeroEntity>{
      for (final HeroEntity h in heroes) h.id: h,
    };
    for (final BuildingState b in buildings.values) {
      if (b.kind == BuildingKind.residentialLot &&
          b.housingTier != HousingTier.emptyLot) {
        final double tierHourly =
            b.housingTier == HousingTier.manor ? 80.0 : 40.0;
        final HeroEntity? owner =
            b.ownerHeroId != null ? heroesById[b.ownerHeroId!] : null;
        final double ownerRentMult = 1.0 + (owner?.effectiveRentBonus ?? 0.0);
        hourlyTribute += tierHourly * (1.0 + b.totalBonus) * ownerRentMult;
      }
    }
    final int tributeGold = (hourlyTribute * hours).floor();

    int napsCompleted = 0;
    for (final HeroEntity hero in heroes) {
      if (hero.recoveryNapRemaining > 0.0) {
        hero.recoveryNapRemaining =
            math.max(0.0, hero.recoveryNapRemaining - cappedSec);
        if (hero.recoveryNapRemaining <= 0.0) {
          hero.currentHp = hero.maxHp.toDouble();
          hero.currentMp = hero.maxMp.toDouble();
          napsCompleted++;
        }
      }
    }

    final bool grantWellRested = rawSec >= minWellRestedAbsenceSec;
    return OfflineCatchUpReport(
      elapsedSeconds: rawSec,
      cappedSeconds: cappedSec,
      housingTributeGold: tributeGold,
      wellRestedActivated: grantWellRested,
      wellRestedDurationSec: grantWellRested ? wellRestedDurationSec : 0.0,
      napsCompleted: napsCompleted,
    );
  }
}
