import 'models.dart';

/// Cardinal gate openings piercing the four town enclosure walls.
enum CardinalGate {
  north,
  south,
  east,
  west,
}

/// Curated plot footprint tier matched to building footprints.
enum PlotSize {
  cottage,
  medium,
  large,
  grand,
}

/// Convenience tile-span helpers for [PlotSize].
extension PlotSizeX on PlotSize {
  /// Square tile span associated with this curated plot tier (`1..4`).
  int get tileSpan => switch (this) {
        PlotSize.cottage => 1,
        PlotSize.medium => 2,
        PlotSize.large => 3,
        PlotSize.grand => 4,
      };
}

/// Curated scenic building parcel within the walled town districts.
class TownPlot {
  /// Creates an immutable town building plot relative to `townCenter`.
  const TownPlot({
    required this.id,
    required this.districtName,
    required this.size,
    required this.requiredCharterStar,
    required this.offsetFromCenter,
    required this.padWidth,
    required this.padHeight,
    required this.laneAnchorOffset,
    this.starterBuildingId,
    this.doorPadding = 8.0,
  });

  /// Unique plot identifier.
  final String id;

  /// Human-readable district label shown in placement overlays.
  final String districtName;

  /// Building size tier accepted by this plot.
  final PlotSize size;

  /// Minimum Town Charter star rank (`1..5`) required to unlock this plot.
  final int requiredCharterStar;

  /// Plot center offset relative to `townCenter` in logical world units.
  final Vector2 offsetFromCenter;

  /// Paved courtyard pad width in logical units.
  final double padWidth;

  /// Paved courtyard pad height in logical units.
  final double padHeight;

  /// Offset from `townCenter` to the nearest street-network junction node.
  final Vector2 laneAnchorOffset;

  /// Starter building ID pre-bound to this plot, if any.
  final String? starterBuildingId;

  /// Distance south of the pad bottom edge for the front doorway stoop.
  final double doorPadding;

  /// Offset of the doorway stoop relative to `townCenter`.
  Vector2 get doorwayOffsetFromCenter => Vector2(
        offsetFromCenter.x,
        offsetFromCenter.y + padHeight / 2.0 + doorPadding,
      );

  /// World-space center of this plot.
  Vector2 worldPosition(double townCenterX, double townCenterY) =>
      Vector2(townCenterX + offsetFromCenter.x, townCenterY + offsetFromCenter.y);

  /// World-space front doorway stoop position for heroes entering/exiting.
  Vector2 doorwayPosition(double townCenterX, double townCenterY) => Vector2(
        townCenterX + offsetFromCenter.x,
        townCenterY + offsetFromCenter.y + padHeight / 2.0 + doorPadding,
      );

  /// World-space anchor point on the adjacent cobblestone street/avenue.
  Vector2 laneAnchorPosition(double townCenterX, double townCenterY) => Vector2(
        townCenterX + laneAnchorOffset.x,
        townCenterY + laneAnchorOffset.y,
      );

  /// Left edge offset relative to `townCenter`.
  double get leftOffset => offsetFromCenter.x - padWidth / 2.0;

  /// Right edge offset relative to `townCenter`.
  double get rightOffset => offsetFromCenter.x + padWidth / 2.0;

  /// Top edge offset relative to `townCenter`.
  double get topOffset => offsetFromCenter.y - padHeight / 2.0;

  /// Bottom edge offset relative to `townCenter`.
  double get bottomOffset => offsetFromCenter.y + padHeight / 2.0;

  /// Deterministic grid origin `(gx, gy)` compatible with tile-based APIs.
  (int, int) gridOrigin({
    required double townCenterX,
    required double townCenterY,
    required int gridSize,
    required double tileSize,
  }) {
    final double halfExtent = (gridSize * tileSize) / 2.0;
    final double minX = townCenterX - halfExtent;
    final double minY = townCenterY - halfExtent;
    final double left = townCenterX + leftOffset;
    final double top = townCenterY + topOffset;
    final int maxOrigin = gridSize - size.tileSpan;
    final int gx = ((left - minX) / tileSize).round().clamp(0, maxOrigin);
    final int gy = ((top - minY) / tileSize).round().clamp(0, maxOrigin);
    return (gx, gy);
  }

  /// Whether a building of `[widthTiles] x [heightTiles]` fits this plot tier.
  bool acceptsBuildingSize(
    int widthTiles,
    int heightTiles, {
    BuildingKind? kind,
  }) {
    if (kind == BuildingKind.residentialLot ||
        (widthTiles == 1 && heightTiles == 1)) {
      return size == PlotSize.cottage;
    }
    if (widthTiles == 2 && heightTiles == 2) {
      return size == PlotSize.medium;
    }
    if (widthTiles == 3 && heightTiles == 3) {
      return size == PlotSize.large;
    }
    if (widthTiles == 4 && heightTiles == 4) {
      return size == PlotSize.grand;
    }
    return false;
  }

  /// Returns `true` if [point] falls inside this plot's padded world rect.
  bool containsWorldPoint(
    double townCenterX,
    double townCenterY,
    Vector2 point, {
    double padding = 8.0,
  }) {
    final double cx = townCenterX + offsetFromCenter.x;
    final double cy = townCenterY + offsetFromCenter.y;
    return point.x >= cx - padWidth / 2.0 - padding &&
        point.x <= cx + padWidth / 2.0 + padding &&
        point.y >= cy - padHeight / 2.0 - padding &&
        point.y <= cy + padHeight / 2.0 + padding;
  }

  /// Whether this plot lies strictly inside the wall clear bounds for [gridSize].
  bool fitsInsideGrid(int gridSize, {double tileSize = 64.0, double wallClearance = 14.0}) {
    final double maxExtent = (gridSize * tileSize) / 2.0 - wallClearance;
    return leftOffset >= -maxExtent &&
        rightOffset <= maxExtent &&
        topOffset >= -maxExtent &&
        bottomOffset <= maxExtent;
  }
}

/// Straight cobblestone avenue, side lane, or doorway stoop segment.
class TownStreetSegment {
  /// Creates a town street segment in world coordinates.
  const TownStreetSegment({
    required this.start,
    required this.end,
    required this.width,
    this.isMainAvenue = false,
    this.isStoop = false,
  });

  /// Segment start point in world space.
  final Vector2 start;

  /// Segment end point in world space.
  final Vector2 end;

  /// Paved walkway width in logical units.
  final double width;

  /// Whether this segment is one of the four primary gate avenues.
  final bool isMainAvenue;

  /// Whether this segment is a narrow doorway stoop connector.
  final bool isStoop;
}

/// Handcrafted district plots and street corridors spanning `1★`–`5★` towns.
class TownLayoutCatalog {
  TownLayoutCatalog._();

  /// Radius of the reserved central cobblestone Plaza Well apron.
  static const double plazaRadius = 54.0;

  /// Width of the four cardinal avenues connecting the Plaza to each gate.
  static const double mainAvenueWidth = 44.0;

  /// Width of district side lanes between plot rows.
  static const double sideLaneWidth = 28.0;

  /// Width of short doorway stoop walkways joining plots to side lanes.
  static const double stoopWidth = 18.0;

  /// All curated plots from `1★` Inner Square out to `5★` Royal Capital.
  static final List<TownPlot> allPlots = <TownPlot>[
    // ── 1★ Inner Town Square (wall clear bounds ±242) ──────────────────────
    TownPlot(
      id: 'plot_1_inn',
      districtName: 'Hearth Square',
      size: PlotSize.large,
      requiredCharterStar: 1,
      offsetFromCenter: Vector2(-136.0, -134.0),
      padWidth: 164.0,
      padHeight: 152.0,
      laneAnchorOffset: Vector2(-136.0, 0.0),
      starterBuildingId: 'inn_cozy_tavern',
    ),
    TownPlot(
      id: 'plot_1_ne_w',
      districtName: 'Arcane Corner',
      size: PlotSize.medium,
      requiredCharterStar: 1,
      offsetFromCenter: Vector2(82.0, -142.0),
      padWidth: 96.0,
      padHeight: 96.0,
      laneAnchorOffset: Vector2(82.0, 0.0),
      starterBuildingId: 'mages_tower',
    ),
    TownPlot(
      id: 'plot_1_ne_e',
      districtName: 'Apothecary Terrace',
      size: PlotSize.medium,
      requiredCharterStar: 1,
      offsetFromCenter: Vector2(188.0, -142.0),
      padWidth: 96.0,
      padHeight: 96.0,
      laneAnchorOffset: Vector2(188.0, 0.0),
      starterBuildingId: 'apothecary',
    ),
    TownPlot(
      id: 'plot_1_sw_w',
      districtName: 'Anvil Row',
      size: PlotSize.medium,
      requiredCharterStar: 1,
      offsetFromCenter: Vector2(-188.0, 122.0),
      padWidth: 96.0,
      padHeight: 96.0,
      laneAnchorOffset: Vector2(-188.0, 202.0),
      starterBuildingId: 'weapon_smithy',
    ),
    TownPlot(
      id: 'plot_1_sw_e',
      districtName: 'Merchant Commons',
      size: PlotSize.medium,
      requiredCharterStar: 1,
      offsetFromCenter: Vector2(-82.0, 122.0),
      padWidth: 96.0,
      padHeight: 96.0,
      laneAnchorOffset: Vector2(-82.0, 202.0),
    ),
    TownPlot(
      id: 'plot_1_se_w',
      districtName: 'Shrine Walk',
      size: PlotSize.medium,
      requiredCharterStar: 1,
      offsetFromCenter: Vector2(82.0, 122.0),
      padWidth: 96.0,
      padHeight: 96.0,
      laneAnchorOffset: Vector2(82.0, 202.0),
    ),
    TownPlot(
      id: 'plot_1_se_e',
      districtName: 'Garrison Yard',
      size: PlotSize.medium,
      requiredCharterStar: 1,
      offsetFromCenter: Vector2(188.0, 122.0),
      padWidth: 96.0,
      padHeight: 96.0,
      laneAnchorOffset: Vector2(188.0, 202.0),
      starterBuildingId: 'warriors_hall',
    ),

    // ── 2★ Settled Village Ring (wall clear bounds ±370) ───────────────────
    TownPlot(
      id: 'plot_2_nw_large',
      districtName: 'North Guild Row',
      size: PlotSize.large,
      requiredCharterStar: 2,
      offsetFromCenter: Vector2(-156.0, -298.0),
      padWidth: 144.0,
      padHeight: 120.0,
      laneAnchorOffset: Vector2(-156.0, -226.0),
    ),
    TownPlot(
      id: 'plot_2_ne_large',
      districtName: 'North Guild Row',
      size: PlotSize.large,
      requiredCharterStar: 2,
      offsetFromCenter: Vector2(156.0, -298.0),
      padWidth: 144.0,
      padHeight: 120.0,
      laneAnchorOffset: Vector2(156.0, -226.0),
    ),
    TownPlot(
      id: 'plot_2_w_med',
      districtName: 'West Gate Market',
      size: PlotSize.medium,
      requiredCharterStar: 2,
      offsetFromCenter: Vector2(-310.0, -104.0),
      padWidth: 100.0,
      padHeight: 100.0,
      laneAnchorOffset: Vector2(-310.0, 0.0),
    ),
    TownPlot(
      id: 'plot_2_e_med',
      districtName: 'East Gate Market',
      size: PlotSize.medium,
      requiredCharterStar: 2,
      offsetFromCenter: Vector2(310.0, -104.0),
      padWidth: 100.0,
      padHeight: 100.0,
      laneAnchorOffset: Vector2(310.0, 0.0),
    ),
    // South Cottage Lane (8 cottages) + West/East avenue flanks (4 cottages) = 12 at 2★.
    TownPlot(
      id: 'plot_2_cot_sw1',
      districtName: 'Cottage Lane',
      size: PlotSize.cottage,
      requiredCharterStar: 2,
      offsetFromCenter: Vector2(-304.0, 294.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(-304.0, 344.0),
    ),
    TownPlot(
      id: 'plot_2_cot_sw2',
      districtName: 'Cottage Lane',
      size: PlotSize.cottage,
      requiredCharterStar: 2,
      offsetFromCenter: Vector2(-228.0, 294.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(-228.0, 344.0),
    ),
    TownPlot(
      id: 'plot_2_cot_sw3',
      districtName: 'Cottage Lane',
      size: PlotSize.cottage,
      requiredCharterStar: 2,
      offsetFromCenter: Vector2(-152.0, 294.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(-152.0, 344.0),
    ),
    TownPlot(
      id: 'plot_2_cot_sw4',
      districtName: 'Cottage Lane',
      size: PlotSize.cottage,
      requiredCharterStar: 2,
      offsetFromCenter: Vector2(-76.0, 294.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(-76.0, 344.0),
    ),
    TownPlot(
      id: 'plot_2_cot_se1',
      districtName: 'Cottage Lane',
      size: PlotSize.cottage,
      requiredCharterStar: 2,
      offsetFromCenter: Vector2(76.0, 294.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(76.0, 344.0),
    ),
    TownPlot(
      id: 'plot_2_cot_se2',
      districtName: 'Cottage Lane',
      size: PlotSize.cottage,
      requiredCharterStar: 2,
      offsetFromCenter: Vector2(152.0, 294.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(152.0, 344.0),
    ),
    TownPlot(
      id: 'plot_2_cot_se3',
      districtName: 'Cottage Lane',
      size: PlotSize.cottage,
      requiredCharterStar: 2,
      offsetFromCenter: Vector2(228.0, 294.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(228.0, 344.0),
    ),
    TownPlot(
      id: 'plot_2_cot_se4',
      districtName: 'Cottage Lane',
      size: PlotSize.cottage,
      requiredCharterStar: 2,
      offsetFromCenter: Vector2(304.0, 294.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(304.0, 344.0),
    ),
    TownPlot(
      id: 'plot_2_cot_w1',
      districtName: 'Briar Row',
      size: PlotSize.cottage,
      requiredCharterStar: 2,
      offsetFromCenter: Vector2(-318.0, 108.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(-260.0, 108.0),
    ),
    TownPlot(
      id: 'plot_2_cot_w2',
      districtName: 'Briar Row',
      size: PlotSize.cottage,
      requiredCharterStar: 2,
      offsetFromCenter: Vector2(-318.0, 194.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(-260.0, 194.0),
    ),
    TownPlot(
      id: 'plot_2_cot_e1',
      districtName: 'Willow Row',
      size: PlotSize.cottage,
      requiredCharterStar: 2,
      offsetFromCenter: Vector2(318.0, 108.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(260.0, 108.0),
    ),
    TownPlot(
      id: 'plot_2_cot_e2',
      districtName: 'Willow Row',
      size: PlotSize.cottage,
      requiredCharterStar: 2,
      offsetFromCenter: Vector2(318.0, 194.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(260.0, 194.0),
    ),

    // ── 3★ Bustling Town Ring (wall clear bounds ±498) ───────────────────
    TownPlot(
      id: 'plot_3_grand_market',
      districtName: 'Grand Bazaar',
      size: PlotSize.grand,
      requiredCharterStar: 3,
      offsetFromCenter: Vector2(384.0, -372.0),
      padWidth: 200.0,
      padHeight: 184.0,
      laneAnchorOffset: Vector2(384.0, -226.0),
    ),
    TownPlot(
      id: 'plot_3_nw_corner',
      districtName: 'High Bastion',
      size: PlotSize.large,
      requiredCharterStar: 3,
      offsetFromCenter: Vector2(-384.0, -372.0),
      padWidth: 132.0,
      padHeight: 112.0,
      laneAnchorOffset: Vector2(-384.0, -226.0),
    ),
    TownPlot(
      id: 'plot_3_n_west',
      districtName: 'Grand Promenade',
      size: PlotSize.large,
      requiredCharterStar: 3,
      offsetFromCenter: Vector2(-156.0, -434.0),
      padWidth: 132.0,
      padHeight: 108.0,
      laneAnchorOffset: Vector2(-156.0, -370.0),
    ),
    TownPlot(
      id: 'plot_3_n_east',
      districtName: 'Grand Promenade',
      size: PlotSize.large,
      requiredCharterStar: 3,
      offsetFromCenter: Vector2(156.0, -434.0),
      padWidth: 132.0,
      padHeight: 108.0,
      laneAnchorOffset: Vector2(156.0, -370.0),
    ),
    TownPlot(
      id: 'plot_3_s_west',
      districtName: 'South Hall Row',
      size: PlotSize.large,
      requiredCharterStar: 3,
      offsetFromCenter: Vector2(-156.0, 434.0),
      padWidth: 132.0,
      padHeight: 108.0,
      laneAnchorOffset: Vector2(-156.0, 344.0),
    ),
    TownPlot(
      id: 'plot_3_s_east',
      districtName: 'South Hall Row',
      size: PlotSize.large,
      requiredCharterStar: 3,
      offsetFromCenter: Vector2(156.0, 434.0),
      padWidth: 132.0,
      padHeight: 108.0,
      laneAnchorOffset: Vector2(156.0, 344.0),
    ),
    TownPlot(
      id: 'plot_3_sw_corner',
      districtName: 'West Bastion',
      size: PlotSize.large,
      requiredCharterStar: 3,
      offsetFromCenter: Vector2(-416.0, 424.0),
      padWidth: 132.0,
      padHeight: 112.0,
      laneAnchorOffset: Vector2(-416.0, 344.0),
    ),
    TownPlot(
      id: 'plot_3_se_corner',
      districtName: 'East Bastion',
      size: PlotSize.large,
      requiredCharterStar: 3,
      offsetFromCenter: Vector2(416.0, 424.0),
      padWidth: 132.0,
      padHeight: 112.0,
      laneAnchorOffset: Vector2(416.0, 344.0),
    ),
    TownPlot(
      id: 'plot_3_w_med',
      districtName: 'West Quarter',
      size: PlotSize.medium,
      requiredCharterStar: 3,
      offsetFromCenter: Vector2(-434.0, -104.0),
      padWidth: 100.0,
      padHeight: 100.0,
      laneAnchorOffset: Vector2(-434.0, 0.0),
    ),
    TownPlot(
      id: 'plot_3_e_med',
      districtName: 'East Quarter',
      size: PlotSize.medium,
      requiredCharterStar: 3,
      offsetFromCenter: Vector2(434.0, -104.0),
      padWidth: 100.0,
      padHeight: 100.0,
      laneAnchorOffset: Vector2(434.0, 0.0),
    ),
    TownPlot(
      id: 'plot_3_cot_w1',
      districtName: 'West Garden',
      size: PlotSize.cottage,
      requiredCharterStar: 3,
      offsetFromCenter: Vector2(-434.0, 108.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(-434.0, 0.0),
    ),
    TownPlot(
      id: 'plot_3_cot_e1',
      districtName: 'East Garden',
      size: PlotSize.cottage,
      requiredCharterStar: 3,
      offsetFromCenter: Vector2(434.0, 108.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(434.0, 0.0),
    ),

    // ── 4★ Trade Hub Ring (wall clear bounds ±626) ─────────────────────────
    TownPlot(
      id: 'plot_4_nw_large',
      districtName: 'Royal Terrace',
      size: PlotSize.large,
      requiredCharterStar: 4,
      offsetFromCenter: Vector2(-200.0, -564.0),
      padWidth: 132.0,
      padHeight: 108.0,
      laneAnchorOffset: Vector2(-200.0, -504.0),
    ),
    TownPlot(
      id: 'plot_4_ne_large',
      districtName: 'Royal Terrace',
      size: PlotSize.large,
      requiredCharterStar: 4,
      offsetFromCenter: Vector2(200.0, -564.0),
      padWidth: 132.0,
      padHeight: 108.0,
      laneAnchorOffset: Vector2(200.0, -504.0),
    ),
    TownPlot(
      id: 'plot_4_sw_large',
      districtName: 'Trade Court',
      size: PlotSize.large,
      requiredCharterStar: 4,
      offsetFromCenter: Vector2(-200.0, 564.0),
      padWidth: 132.0,
      padHeight: 108.0,
      laneAnchorOffset: Vector2(-200.0, 504.0),
    ),
    TownPlot(
      id: 'plot_4_se_large',
      districtName: 'Trade Court',
      size: PlotSize.large,
      requiredCharterStar: 4,
      offsetFromCenter: Vector2(200.0, 564.0),
      padWidth: 132.0,
      padHeight: 108.0,
      laneAnchorOffset: Vector2(200.0, 504.0),
    ),
    TownPlot(
      id: 'plot_4_w_med',
      districtName: 'West Arcade',
      size: PlotSize.medium,
      requiredCharterStar: 4,
      offsetFromCenter: Vector2(-564.0, -104.0),
      padWidth: 100.0,
      padHeight: 100.0,
      laneAnchorOffset: Vector2(-564.0, 0.0),
    ),
    TownPlot(
      id: 'plot_4_e_med',
      districtName: 'East Arcade',
      size: PlotSize.medium,
      requiredCharterStar: 4,
      offsetFromCenter: Vector2(564.0, -104.0),
      padWidth: 100.0,
      padHeight: 100.0,
      laneAnchorOffset: Vector2(564.0, 0.0),
    ),
    TownPlot(
      id: 'plot_4_cot_w1',
      districtName: 'Manor Row',
      size: PlotSize.cottage,
      requiredCharterStar: 4,
      offsetFromCenter: Vector2(-564.0, 108.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(-564.0, 0.0),
    ),
    TownPlot(
      id: 'plot_4_cot_e1',
      districtName: 'Manor Row',
      size: PlotSize.cottage,
      requiredCharterStar: 4,
      offsetFromCenter: Vector2(564.0, 108.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(564.0, 0.0),
    ),
    TownPlot(
      id: 'plot_4_cot_w2',
      districtName: 'Manor Row',
      size: PlotSize.cottage,
      requiredCharterStar: 4,
      offsetFromCenter: Vector2(-564.0, 198.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(-504.0, 198.0),
    ),
    TownPlot(
      id: 'plot_4_cot_e2',
      districtName: 'Manor Row',
      size: PlotSize.cottage,
      requiredCharterStar: 4,
      offsetFromCenter: Vector2(564.0, 198.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(504.0, 198.0),
    ),

    // ── 5★ Royal Capital Ring (wall clear bounds ±754) ─────────────────────
    TownPlot(
      id: 'plot_5_nw_large',
      districtName: 'Crown Quarter',
      size: PlotSize.large,
      requiredCharterStar: 5,
      offsetFromCenter: Vector2(-200.0, -692.0),
      padWidth: 132.0,
      padHeight: 108.0,
      laneAnchorOffset: Vector2(-200.0, -630.0),
    ),
    TownPlot(
      id: 'plot_5_ne_large',
      districtName: 'Crown Quarter',
      size: PlotSize.large,
      requiredCharterStar: 5,
      offsetFromCenter: Vector2(200.0, -692.0),
      padWidth: 132.0,
      padHeight: 108.0,
      laneAnchorOffset: Vector2(200.0, -630.0),
    ),
    TownPlot(
      id: 'plot_5_sw_large',
      districtName: 'Royal Gardens',
      size: PlotSize.large,
      requiredCharterStar: 5,
      offsetFromCenter: Vector2(-200.0, 692.0),
      padWidth: 132.0,
      padHeight: 108.0,
      laneAnchorOffset: Vector2(-200.0, 630.0),
    ),
    TownPlot(
      id: 'plot_5_se_large',
      districtName: 'Royal Gardens',
      size: PlotSize.large,
      requiredCharterStar: 5,
      offsetFromCenter: Vector2(200.0, 692.0),
      padWidth: 132.0,
      padHeight: 108.0,
      laneAnchorOffset: Vector2(200.0, 630.0),
    ),
    TownPlot(
      id: 'plot_5_w_med',
      districtName: 'West Citadel',
      size: PlotSize.medium,
      requiredCharterStar: 5,
      offsetFromCenter: Vector2(-692.0, -104.0),
      padWidth: 100.0,
      padHeight: 100.0,
      laneAnchorOffset: Vector2(-692.0, 0.0),
    ),
    TownPlot(
      id: 'plot_5_e_med',
      districtName: 'East Citadel',
      size: PlotSize.medium,
      requiredCharterStar: 5,
      offsetFromCenter: Vector2(692.0, -104.0),
      padWidth: 100.0,
      padHeight: 100.0,
      laneAnchorOffset: Vector2(692.0, 0.0),
    ),
    TownPlot(
      id: 'plot_5_nw_grand',
      districtName: 'Imperial Forum',
      size: PlotSize.grand,
      requiredCharterStar: 5,
      offsetFromCenter: Vector2(-610.0, -610.0),
      padWidth: 200.0,
      padHeight: 184.0,
      laneAnchorOffset: Vector2(-504.0, -504.0),
    ),
    TownPlot(
      id: 'plot_5_cot_w1',
      districtName: 'Citadel Row',
      size: PlotSize.cottage,
      requiredCharterStar: 5,
      offsetFromCenter: Vector2(-692.0, 108.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(-692.0, 0.0),
    ),
    TownPlot(
      id: 'plot_5_cot_e1',
      districtName: 'Citadel Row',
      size: PlotSize.cottage,
      requiredCharterStar: 5,
      offsetFromCenter: Vector2(692.0, 108.0),
      padWidth: 60.0,
      padHeight: 60.0,
      laneAnchorOffset: Vector2(692.0, 0.0),
    ),
  ];

  /// Returns the plot with [plotId], or `null` if unknown.
  static TownPlot? byId(String plotId) {
    for (final TownPlot p in allPlots) {
      if (p.id == plotId) {
        return p;
      }
    }
    return null;
  }

  /// Returns the curated starter plot reserved for [buildingId], if any.
  static TownPlot? starterPlotFor(String buildingId) {
    for (final TownPlot p in allPlots) {
      if (p.starterBuildingId == buildingId) {
        return p;
      }
    }
    return null;
  }

  /// Returns all plots unlocked at [charterStarRank] and fitting inside [gridSize].
  static List<TownPlot> unlockedPlots({
    required int charterStarRank,
    required int gridSize,
    double tileSize = 64.0,
  }) {
    return allPlots
        .where(
          (TownPlot p) =>
              p.requiredCharterStar <= charterStarRank &&
              p.fitsInsideGrid(gridSize, tileSize: tileSize),
        )
        .toList(growable: false);
  }

  /// Builds the cobblestone street network (4 cardinal avenues, unlocked side
  /// lanes, and plot doorway stoops) in world coordinates.
  static List<TownStreetSegment> streetsForGrid({
    required double townCenterX,
    required double townCenterY,
    required int gridSize,
    int charterStarRank = 1,
    double tileSize = 64.0,
  }) {
    final double half = (gridSize * tileSize) / 2.0;
    final Vector2 c = Vector2(townCenterX, townCenterY);
    final List<TownStreetSegment> segments = <TownStreetSegment>[
      // 4 Primary Cardinal Gate Avenues extending right into each gate arch.
      TownStreetSegment(
        start: Vector2(c.x, c.y - plazaRadius + 10.0),
        end: Vector2(c.x, c.y - half),
        width: mainAvenueWidth,
        isMainAvenue: true,
      ),
      TownStreetSegment(
        start: Vector2(c.x, c.y + plazaRadius - 10.0),
        end: Vector2(c.x, c.y + half),
        width: mainAvenueWidth,
        isMainAvenue: true,
      ),
      TownStreetSegment(
        start: Vector2(c.x - plazaRadius + 10.0, c.y),
        end: Vector2(c.x - half, c.y),
        width: mainAvenueWidth,
        isMainAvenue: true,
      ),
      TownStreetSegment(
        start: Vector2(c.x + plazaRadius - 10.0, c.y),
        end: Vector2(c.x + half, c.y),
        width: mainAvenueWidth,
        isMainAvenue: true,
      ),
    ];

    // 1★ South service lane linking Smithy, Commons, Shrine Walk & Warrior's Hall.
    segments.add(
      TownStreetSegment(
        start: Vector2(c.x - 196.0, c.y + 202.0),
        end: Vector2(c.x + 196.0, c.y + 202.0),
        width: sideLaneWidth,
      ),
    );

    if (gridSize >= 12) {
      // 2★ North Guild Lane & South Cottage Lane + West/East flank lanes.
      segments.addAll(<TownStreetSegment>[
        TownStreetSegment(
          start: Vector2(c.x - 260.0, c.y - 226.0),
          end: Vector2(c.x + 260.0, c.y - 226.0),
          width: sideLaneWidth,
        ),
        TownStreetSegment(
          start: Vector2(c.x - 318.0, c.y + 344.0),
          end: Vector2(c.x + 318.0, c.y + 344.0),
          width: sideLaneWidth,
        ),
        TownStreetSegment(
          start: Vector2(c.x - 260.0, c.y),
          end: Vector2(c.x - 260.0, c.y + 210.0),
          width: sideLaneWidth,
        ),
        TownStreetSegment(
          start: Vector2(c.x + 260.0, c.y),
          end: Vector2(c.x + 260.0, c.y + 210.0),
          width: sideLaneWidth,
        ),
      ]);
    }

    if (gridSize >= 16) {
      // 3★ outer connectors to Grand Bazaar, Promenade & Bastions.
      segments.addAll(<TownStreetSegment>[
        TownStreetSegment(
          start: Vector2(c.x - 416.0, c.y - 226.0),
          end: Vector2(c.x + 416.0, c.y - 226.0),
          width: sideLaneWidth,
        ),
        TownStreetSegment(
          start: Vector2(c.x - 196.0, c.y - 370.0),
          end: Vector2(c.x + 196.0, c.y - 370.0),
          width: sideLaneWidth,
        ),
        TownStreetSegment(
          start: Vector2(c.x - 420.0, c.y + 344.0),
          end: Vector2(c.x + 420.0, c.y + 344.0),
          width: sideLaneWidth,
        ),
      ]);
    }

    if (gridSize >= 20) {
      // 4★ Royal Terrace, Trade Court & Manor Row connectors.
      segments.addAll(<TownStreetSegment>[
        TownStreetSegment(
          start: Vector2(c.x - 240.0, c.y - 504.0),
          end: Vector2(c.x + 240.0, c.y - 504.0),
          width: sideLaneWidth,
        ),
        TownStreetSegment(
          start: Vector2(c.x - 240.0, c.y + 504.0),
          end: Vector2(c.x + 240.0, c.y + 504.0),
          width: sideLaneWidth,
        ),
        TownStreetSegment(
          start: Vector2(c.x - 504.0, c.y),
          end: Vector2(c.x - 504.0, c.y + 210.0),
          width: sideLaneWidth,
        ),
        TownStreetSegment(
          start: Vector2(c.x + 504.0, c.y),
          end: Vector2(c.x + 504.0, c.y + 210.0),
          width: sideLaneWidth,
        ),
      ]);
    }

    if (gridSize >= 24) {
      // 5★ Crown Quarter, Royal Gardens & Imperial Forum connectors.
      segments.addAll(<TownStreetSegment>[
        TownStreetSegment(
          start: Vector2(c.x - 520.0, c.y - 630.0),
          end: Vector2(c.x + 240.0, c.y - 630.0),
          width: sideLaneWidth,
        ),
        TownStreetSegment(
          start: Vector2(c.x - 240.0, c.y + 630.0),
          end: Vector2(c.x + 240.0, c.y + 630.0),
          width: sideLaneWidth,
        ),
      ]);
    }

    // Add clean L-shaped doorway stoops from every unlocked plot to its laneAnchor.
    final int effectiveRank = charterStarRank < 1 ? 1 : charterStarRank;
    for (final TownPlot plot in unlockedPlots(
      charterStarRank: effectiveRank,
      gridSize: gridSize,
      tileSize: tileSize,
    )) {
      final Vector2 door = plot.doorwayPosition(c.x, c.y);
      final Vector2 anchor = plot.laneAnchorPosition(c.x, c.y);
      if ((door.x - anchor.x).abs() < 1.0 || (door.y - anchor.y).abs() < 1.0) {
        segments.add(
          TownStreetSegment(
            start: door,
            end: anchor,
            width: stoopWidth,
            isStoop: true,
          ),
        );
      } else {
        // Horizontal-then-vertical stoop bend avoids clipping adjacent pads.
        final Vector2 elbow = Vector2(anchor.x, door.y);
        segments.add(
          TownStreetSegment(
            start: door,
            end: elbow,
            width: stoopWidth,
            isStoop: true,
          ),
        );
        segments.add(
          TownStreetSegment(
            start: elbow,
            end: anchor,
            width: stoopWidth,
            isStoop: true,
          ),
        );
      }
    }

    return segments;
  }

  /// Checks whether [point] (offset relative to `townCenter`) overlaps any
  /// main avenue, central plaza, or unlocked side lane.
  static bool isOnReservedStreet({
    required Vector2 offsetFromCenter,
    required int gridSize,
    double extraClearance = 0.0,
  }) {
    if (offsetFromCenter.length < plazaRadius + extraClearance) {
      return true;
    }
    final double halfAve = mainAvenueWidth / 2.0 + extraClearance;
    if (offsetFromCenter.x.abs() < halfAve ||
        offsetFromCenter.y.abs() < halfAve) {
      return true;
    }
    return false;
  }
}
