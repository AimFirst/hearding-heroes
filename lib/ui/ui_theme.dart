import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../domain/domain.dart';

/// Shared color palette for Herding Heroes cozy dark-oak & warm-brass UI.
class AppColors {
  AppColors._();

  /// Deep dark oak surface for primary panels and drawers.
  static const Color panelBg = Color(0xF5211A14);

  /// Slightly lighter warm oak surface for inner cards and tracks.
  static const Color cardBg = Color(0xFF2D231B);

  /// Recessed dark well surface for strictly read-only status readouts.
  static const Color wellBg = Color(0xE0140F0B);

  /// Subtle rim border for read-only wells.
  static const Color wellBorder = Color(0xFF3E3328);

  /// Standard warm brass frame border.
  static const Color brassBorder = Color(0xFF8C6E4B);

  /// Bright highlighted gold rim for active, selected, or ready states.
  static const Color goldHighlight = Color(0xFFFFE082);

  /// Primary warm amber action button fill.
  static const Color amberFill = Color(0xFFD99335);

  /// Dark ink text rendered on bright amber/gold buttons.
  static const Color amberText = Color(0xFF1F160D);

  /// Primary readable cream text.
  static const Color textPrimary = Color(0xFFFFF8E1);

  /// Secondary warm parchment text.
  static const Color textSecondary = Color(0xFFD7CCC8);

  /// Muted tertiary / hint text.
  static const Color textMuted = Color(0xFF9E8D7B);

  /// Emerald accent for unlocked, ready, and HP indicators.
  static const Color emerald = Color(0xFF66BB6A);

  /// Soft emerald text accent for positive rates and buffs.
  static const Color emeraldText = Color(0xFFA5D6A7);

  /// Emerald dark fill for completed badges.
  static const Color emeraldBg = Color(0xFF234A31);

  /// Sapphire blue fill for research / unlock actions.
  static const Color sapphire = Color(0xFF3E78B8);

  /// Amethyst purple accent for Boss Shards, Crown Seals, and Prestige.
  static const Color amethyst = Color(0xFFCE93D8);

  /// Amethyst button fill.
  static const Color amethystFill = Color(0xFF6A4C93);

  /// Crimson danger / HP monster accent.
  static const Color crimson = Color(0xFFEF5350);

  /// Warm disabled control fill.
  static const Color disabledBg = Color(0xFF382F26);

  /// Subtle disabled control border.
  static const Color disabledBorder = Color(0xFF4F4236);

  /// Returns a cohesive border accent for item tier `1..5`.
  static Color itemTierColor(int tierIndex) {
    return switch (tierIndex) {
      1 => const Color(0xFFCD8A4B),
      2 => const Color(0xFF90CAF9),
      3 => const Color(0xFFB0BEC5),
      4 => const Color(0xFFFFD54F),
      _ => const Color(0xFF40C4FF),
    };
  }

  /// Returns Roman numeral label for tier index `1..5`.
  static String romanTier(int tierIndex) {
    return switch (tierIndex) {
      1 => 'I',
      2 => 'II',
      3 => 'III',
      4 => 'IV',
      5 => 'V',
      _ => '$tierIndex',
    };
  }

  /// Returns canonical border/badge color for a [HeroRarity] tier.
  static Color rarityColor(HeroRarity rarity) {
    return Color(HeroRarityCatalog.byRarity(rarity).accentColorHex);
  }

  /// Returns soft tinted surface fill for a [HeroRarity] card or pill.
  static Color rarityBgColor(HeroRarity rarity) {
    return switch (rarity) {
      HeroRarity.common => const Color(0xFF2D231B),
      HeroRarity.rare => const Color(0xFF1A2938),
      HeroRarity.epic => const Color(0xFF2C1D35),
      HeroRarity.legendary => const Color(0xFF3A2D14),
      HeroRarity.mythic => const Color(0xFF361938),
    };
  }

  /// Returns display label for a [HeroRarity] tier.
  static String rarityLabel(HeroRarity rarity) {
    return HeroRarityCatalog.byRarity(rarity).displayName;
  }
}

/// Number formatting helpers keeping dense HUD pills and drawers readable.
class AppFormatters {
  AppFormatters._();

  /// Formats [value] compactly (`56507` -> `'56.5k'`, `150000` -> `'150k'`).
  static String compactInt(int value) {
    final bool neg = value < 0;
    final int abs = value.abs();
    final String sign = neg ? '-' : '';
    if (abs < 1000) {
      return '$sign$abs';
    }
    if (abs < 1000000) {
      final double k = abs / 1000.0;
      final String raw = k >= 100 ? k.toStringAsFixed(0) : k.toStringAsFixed(1);
      final String trimmed =
          raw.endsWith('.0') ? raw.substring(0, raw.length - 2) : raw;
      return '$sign${trimmed}k';
    }
    final double m = abs / 1000000.0;
    final String raw = m >= 100 ? m.toStringAsFixed(0) : m.toStringAsFixed(1);
    final String trimmed =
        raw.endsWith('.0') ? raw.substring(0, raw.length - 2) : raw;
    return '$sign${trimmed}M';
  }

  /// Formats gold compactly for the coin-icon HUD well without producing `"150kg"`.
  /// Values under `1,000` include `g` (e.g. `450g`); larger values use `56.5k` / `150k`.
  static String compactGold(int value) {
    if (value.abs() < 1000) {
      return '${value}g';
    }
    return compactInt(value);
  }

  /// Formats gold for text-only buttons and rate labels (`482g`, `2,795g`, `150k g`).
  static String goldLabel(int value) {
    if (value.abs() < 100000) {
      return '${commaInt(value)}g';
    }
    return '${compactInt(value)} g';
  }

  /// Formats [value] with thousands commas (`56507` -> `'56,507'`).
  static String commaInt(int value) {
    final bool neg = value < 0;
    final String digits = value.abs().toString();
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        out.write(',');
      }
      out.write(digits[i]);
    }
    return neg ? '-$out' : out.toString();
  }
}

/// Application scroll behavior enabling mouse click-drag, touch, stylus, and
/// trackpad scrolling everywhere while suppressing default OS scrollbars in
/// favor of our custom brass scroll indicator inside drawers.
class AppScrollBehavior extends ScrollBehavior {
  /// Creates the application scroll behavior.
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const <PointerDeviceKind>{
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
        PointerDeviceKind.trackpad,
      };

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
