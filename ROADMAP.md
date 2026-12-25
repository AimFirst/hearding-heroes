# Herding Heroes — Development Roadmap & Feature Tracker

This file tracks implemented features against the **v0.1 Prototype Specification** and the full **Game Design Document (GDD)**.

**Status Legend:**
- `[x]` Built & Verified (accompanied by test or config reference)
- `[~]` In Progress
- `[ ]` Planned

---

## Milestone v0.1 — Core Autonomous Loop & Playable Vertical Slice (Active)

### Architecture, Tooling & Multi-Platform Setup
- [x] Strict Dart static analysis (`analysis_options.yaml`) & SOLID layer boundaries (`domain`, `game`, `state`, `ui`) — verified via `dart analyze --fatal-infos`
- [x] Data-driven JSON configuration loader (`assets/data/v01_config.json`) — verified in `lib/domain/config.dart` & `test/domain/economy_test.dart`
- [x] Framed `9:16` portrait viewport with desktop (`macOS` / `Windows` / `Linux`), web, & mobile (`iOS` / `Android`) support — `lib/ui/portrait_game_screen.dart`, `lib/main.dart`, & `web/`
- [x] Web-safe conditional persistence (`KeyValueSaveStore` over `window.localStorage` with backup rotation & in-memory fallback) and platform HTTP client selection — `lib/persistence/key_value_save_store.dart`, `lib/persistence/local_save_store_factory.dart`, `lib/persistence/platform_http_client.dart`, & `test/persistence/key_value_save_store_test.dart`
- [x] GitHub Actions CI/CD workflows (analyze + test + GitHub Pages Web deploy & Google Play Internal Testing deploy on push to `main`; 6-platform release builds + SHA-256 checksums on `v*` tags / manual dispatch) — `.github/workflows/ci.yml` & `.github/workflows/release.yml`
- [x] Auto-incremented cross-platform build numbers (`BUILD_NUMBER_OFFSET + github.run_number` injected via `--build-name`/`--build-number` and `--dart-define=APP_VERSION`/`APP_BUILD_NUMBER` on all 6 targets) displayed in the Top HUD status ribbon and Settings popover footer — `lib/state/app_build_info.dart`, `lib/ui/top_hud_bar.dart`, `.github/workflows/ci.yml`, `.github/workflows/release.yml`, `test/state/app_build_info_test.dart`, & `test/ui/v04_ui_test.dart`
- [x] Android package ID (`com.aimfirststudios.herding_heroes`), launcher label (`Herding Heroes`), and release keystore Gradle signing with debug fallback — `android/app/build.gradle.kts`, `android/app/src/main/kotlin/com/aimfirststudios/herding_heroes/MainActivity.kt`, & `android/key.properties.example`
- [x] Pannable & zoomable `1600 x 1600` unified world camera (touch drag/pinch + desktop mouse drag, cursor-anchored scroll-wheel, & trackpad scroll/pinch zoom) — `lib/game/herding_heroes_game.dart`, `lib/ui/portrait_game_screen.dart`, & `test/ui/map_zoom_test.dart`
- [x] Automated Python background-removal & sprite-trimming script (`tools/asset_pipeline/clean_cutouts.py`)
- [x] Cross-platform storybook app icons & favicons (`assets/icon/app_icon_master.png`, `tools/asset_pipeline/generate_app_icons.rb`) across iOS (opaque `AppIcon.appiconset`), Android (legacy + Adaptive API 26+ XML & Play Store `512x512`), macOS (HIG squircle `AppIcon.appiconset`), Windows (7-frame `app_icon.ico`), Linux (GTK `app_icon.png` + CMake install), and Web/PWA (`favicon.png`, 3-frame `favicon.ico`, maskable & `apple-touch-icon.png`)

### Town & Closed-Loop Economy
- [x] Pre-placed 1-Star starter buildings (`Inn & Cozy Tavern`, `Weapon & Armor Smithy`, `Alchemy Apothecary`, `Warrior's Hall`, `Mage's Tower`) with procedural Canvas fallbacks — `lib/game/building_component.dart` & `assets/data/v01_config.json` (`buildings`)
- [x] Hero pocket gold vs. Town Treasury gold closed-loop transactions (`25%` base sales tax cut) — `lib/domain/economy_system.dart` & `test/domain/economy_test.dart`
- [x] Infinite building micro-upgrades (`Cozy Beds`, `Master Anvil`, `Potent Distilling`, `Shield Drills`, `Mana Condenser`) with `1.12x` exponential cost scaling — `lib/domain/models.dart` & `test/domain/economy_test.dart`
- [x] Guild Hall skill tome research (`Aegis Aura`, `Fireball`, `Frost Nova`) — `lib/domain/simulation_engine.dart` & `test/domain/economy_test.dart`

### Autonomous Heroes, Combat & Rescue Cart
- [x] Starting roster of 4 Level 1 heroes (2 `Squires` as Frontline Vanguards, 2 `Apprentices` as Backline Strikers) — `assets/data/v01_config.json` (`startingHeroes`)
- [x] Deterministic hero daily FSM (`RestAtInn` -> `ShopTown` -> `TrainGuild` -> `PatrolHunt` -> `ReturnTown` -> `KnockedOut`) — `lib/domain/hero_ai_state_machine.dart` & `test/domain/economy_test.dart`
- [x] Level-gated shop purchasing (`Minor Health Vials`, Bronze & Reinforced weapons/armor) — `lib/domain/economy_system.dart` & `assets/data/v01_config.json` (`items`)
- [x] Manual Treasury-gold building shop item unlocks (`Shop Stock` with host-building & Town Charter star rank prerequisite gating) — `lib/domain/simulation_engine.dart` (`unlockItem`), `lib/ui/contextual_drawer.dart` (`_BuildingSheet`), `assets/data/v04_config.json` (`items[].unlockCost`), `test/domain/economy_test.dart`, & `test/ui/contextual_drawer_test.dart`
- [x] Role-based combat AI (melee engagement vs. `72px` backline kiting + cooldown skill rotation) — `lib/domain/combat_system.dart` & `test/domain/combat_test.dart`
- [x] Ring 1 Perimeter Wilds monster camps (`Forest Slime`, `Thorn Goblin`, `Wild Timber Wolf`) with timed respawns — `lib/domain/simulation_engine.dart` & `assets/data/v01_config.json` (`monsterCamps`)
- [x] Priority Bounty Flag placement (`25g` Treasury cost, `+25g` hero kill bonus) — `lib/domain/simulation_engine.dart` & `test/domain/economy_test.dart`
- [x] Invulnerable Inn Rescue Cart dispatch, pickup, and level-scaled recovery nap (`Hero Level x 10s` modified by `Cozy Beds`) + `5g` Hot Cocoa fee (waived at `0g`) — `lib/domain/rescue_cart_system.dart` & `test/domain/rescue_cart_test.dart`

### Visual Effects, Shaders & Portrait UI
- [x] 3-layer modular paper-doll hero rendering (`Body`, `Headgear`, `Weapon`) with procedural walk bounce & attack slash tweens — `lib/game/hero_paper_doll_component.dart`
- [x] Custom GLSL fragment shaders (`glow_aura.frag`, `ice_tint.frag`, `hit_flash.frag`) & particle bursts (Level-Up golden pillar, coin pops, floating damage numbers) — `assets/shaders/*.frag` & `lib/game/vfx_factory.dart`
- [x] Cosmetic personality traits (`Penny-Pincher`, `Drama Queen`, `Overconfident`, `Foodie`) & floating speech-bubble barks — `lib/domain/hero_ai_state_machine.dart` & `lib/game/floating_bark_component.dart`
- [x] Top HUD Bar (Treasury Gold, Active/Resting Hero counts, `Pause` / `1x` / `2x` speed toggle) — `lib/ui/top_hud_bar.dart`
- [x] Bottom Contextual Inspection Drawer (Building upgrades/research, Hero stats/gear/state, Monster Bounty Flag button) — `lib/ui/contextual_drawer.dart`

### Verification & Automated Tests
- [x] `test/domain/economy_test.dart` — 10-minute accelerated simulation run verifying gold flow, leveling & zero deadlocks
- [x] `test/domain/combat_test.dart` — Vanguard vs. Striker positioning, kiting & `Frost Nova` slow debuff
- [x] `test/domain/rescue_cart_test.dart` — Knockout de-aggro, cart retrieval, `Cozy Beds` nap scaling & `0g` fee waiver

---

## Milestone v0.2 — Town Charter Progression & Hero Housing (Completed)
- [x] Manual Town Charter promotion flow (`1-Star` -> `2-Star` -> `3-Star` -> `4-Star` -> `5-Star`) with Treasury Gold + Boss Shard costs — `lib/domain/simulation_engine.dart` (`promoteCharter`), `lib/ui/contextual_drawer.dart` (`_CharterSheet`), & `test/domain/v02_progression_test.dart`
- [x] Expandable town grid boundaries (`8x8` -> `12x12` -> `16x16` -> `20x20` -> `24x24`) & Layout Rearrange Mode — `lib/domain/simulation_engine.dart` (`moveBuilding`, `canPlaceFootprint`), `lib/game/diorama_world.dart` (`_TownGridOverlayComponent`), & `test/domain/v02_progression_test.dart`
- [x] `Cozy Bakery` & `Hero Residential Lots` (personal hero cottages + `4-Star` Two-Story Manor upgrades with `+15%`/`+30%` recovery speed bonuses) — `lib/domain/economy_system.dart` (`claimResidentialLot`, `upgradeCottageToManor`, `buyPastry`), `lib/domain/rescue_cart_system.dart`, & `test/domain/v02_progression_test.dart`
- [x] Remaining starter archetypes (`Scout` & `Acolyte`) and their Guild Halls (`Scout's Lodge` & `Acolyte's Chapel`) — `lib/domain/combat_system.dart` (`BacklineSupportStrategy`), `lib/game/hero_paper_doll_component.dart`, `assets/data/v02_config.json`, & `test/domain/v02_archetypes_test.dart`
- [x] Perimeter Wilds Rings 2 & 3 monster archetypes (`Moss Golem`, `Mire Lurker Shaman`, `Deep Swamp Hydra`, `Briar Dreadknight`, `Glacial Wyrm`) — `lib/domain/combat_system.dart`, `lib/game/monster_component.dart`, `assets/data/v02_config.json`, & `test/domain/v02_archetypes_test.dart`
- [x] Offline catch-up engine (8-hour overnight housing tribute + 10-minute `Well-Rested` `+25%` XP/Gold bonus) — `lib/domain/offline_catchup_system.dart`, `lib/ui/portrait_game_screen.dart`, & `test/domain/offline_catchup_test.dart`

---

## Milestone v0.3 — Class Evolutions & Set-Piece Dungeons (Completed)
- [x] Level 10 Tier-2 Class Evolutions (`Paladin`, `Berserker`, `Sharpshooter`, `Treasure Hunter`, `Archmage`, `Spellblade`, `High Cleric`, `Battle Monk`) — `lib/domain/class_evolution.dart`, `lib/domain/combat_system.dart` (`MeleeBruiserStrategy`), `lib/game/hero_paper_doll_component.dart`, & `test/domain/v03_evolutions_test.dart`
- [x] Level 20 Tier-3 Capstone Evolutions & Grandmaster Wing building upgrades — `lib/domain/simulation_engine.dart` (`upgradeToGrandmasterWing`), `lib/game/building_component.dart`, `assets/data/v03_config.json`, & `test/domain/v03_evolutions_test.dart`
- [x] Player-assigned Career Goal selection UI & hero-funded Promotion Crests — `lib/domain/economy_system.dart` (`buyPromotionCrest`), `lib/domain/hero_ai_state_machine.dart`, `lib/ui/contextual_drawer.dart` (`_CareerOptionChip`), & `test/ui/v03_ui_test.dart`
- [x] Explicitly triggered Set-Piece Dungeon expeditions (`Forest Boar Alpha` at 1★, `Mire Witch Matron` at 2★, `Wyrmfang Lieutenant` at 3★, `Abyssal Gatekeeper` at 4★) with `Boss Shard` payouts & inter-room Cleric revives — `lib/domain/dungeon_system.dart`, `lib/game/dungeon_portal_component.dart`, `lib/ui/contextual_drawer.dart` (`_DungeonSheet`), & `test/domain/v03_dungeons_test.dart`
- [x] Live bottom-docked **2D Side-Scroller Dungeon View** for in-progress expeditions (parallax chamber themes, scrolling flagstones, depth-sorted heroes & bosses, chamber combat VFX, & hero tap-to-inspect) — `lib/ui/dungeon_side_scroller.dart`, `lib/domain/dungeon_system.dart`, `lib/state/town_view_model.dart`, `test/domain/v03_dungeons_test.dart`, & `test/ui/dungeon_side_scroller_test.dart`
- [x] Tactile SFX & background music integration (`flame_audio`) — `lib/game/audio_service.dart`, `assets/audio/*.wav`, `lib/ui/top_hud_bar.dart`, & `test/ui/v03_ui_test.dart`

---

## Milestone v0.4 — Prestige, Pioneer Caravan & Radial Skill Tree (Completed)
- [x] `5-Star` Regional Apex Sovereign encounter & `Found a New Charter` infinite prestige loop (`Frontier Rank 1, 2, 3...`) — `lib/domain/prestige_system.dart` (`PrestigeSystem`, `AccountMetaState`), `lib/domain/simulation_engine.dart` (`foundNewCharter`), `lib/domain/combat_system.dart` (`apex_sovereign_wrath`), & `test/domain/v04_prestige_test.dart`
- [x] Deterministic rotating visual biome themes (`Sunlit Meadow` -> `Autumn Highlands` -> `Whispering Mire` -> `Frostpeak Pass` -> `Cinder Wastes`) — `lib/domain/biome_theme.dart` (`BiomeCatalog`), `lib/game/diorama_world.dart`, & `test/domain/v04_prestige_test.dart`
- [x] Pioneer Caravan hero carryover (`2` to `5` slots, retaining evolved class & learned Guild Hall skills, capped at `5 Pioneer Stars`) — `lib/domain/prestige_system.dart` (`buildPioneerCaravan`), `lib/domain/models.dart` (`HeroEntity.pioneerStars`, `heirloomAtkBonus`), `lib/ui/contextual_drawer.dart` (`_PrestigeSheet`), & `test/domain/v04_prestige_test.dart`
- [x] `Crown Seals` meta-currency & 360-degree pan/zoom `CustomPainter` **Radial Royal Guild Skill Tree** (`38` nodes across root + 4 quadrants, including Civic & Specialization Hall keystones) — `lib/domain/skill_tree.dart` (`SkillTreeCatalog`, `RoyalSkillTreeState`), `lib/ui/skill_tree_overlay.dart` (`RadialSkillTreeOverlay`), `test/domain/v04_skill_tree_test.dart`, & `test/ui/v04_ui_test.dart`
- [x] Post-5-Star `Abyssal Sanctum Warden` endgame raid for repeatable Crown Seal farming — `lib/domain/dungeon_system.dart` (`DungeonTier.abyssalEndgame`), `lib/domain/combat_system.dart` (`abyssal_void_aura`), `assets/data/v04_config.json`, & `test/domain/v04_prestige_test.dart`

### UI/UX Polish & Mobile Usability
- [x] Split HUD architecture: non-clipping Top Status Bar with recessed resource wells, flush dark top scrim, non-interactive status ribbon, Settings gear popover (`Music`/`SFX`/`Rearrange`/`Recenter`), and thumb-friendly 5-button `BottomActionDock` — `lib/ui/top_hud_bar.dart`, `lib/ui/bottom_action_dock.dart`, `lib/ui/portrait_game_screen.dart`, `test/ui/v03_ui_test.dart`, & `test/ui/v04_ui_test.dart`
- [x] Shared UI theme & widget kit (`AppColors`, `AppFormatters`, `GameActionButton`, `StatWell`, `EntityAvatar` PNG medallions with vector fallbacks, `DrawerHeaderBar` with swipe-down handle, `HudIconPainter`) — `lib/ui/ui_theme.dart` & `lib/ui/ui_widgets.dart`
- [x] Global mouse click-drag scrolling (`AppScrollBehavior`) and `ScrollableSheetBody` with custom brass scrollbar, top/bottom overflow fades, and tappable `More ↓` indicator — `lib/ui/ui_theme.dart`, `lib/ui/ui_widgets.dart`, & `test/ui/contextual_drawer_test.dart`
- [x] Majesty-style sequential shop upgrade tracks with 12 transparent generated PNG item icons (`assets/sprites/items/*.png`) and vector fallbacks — `lib/domain/simulation_engine.dart` (`isItemPrerequisiteMet`), `lib/ui/shop_tracks_section.dart`, `test/domain/economy_test.dart`, & `test/ui/contextual_drawer_test.dart`
- [x] Tappable Hero Roster quick-jump drawer with camera focus, Build Catalog building sprite thumbnails, and compact empty `Heroes Inside` well — `lib/state/town_view_model.dart`, `lib/ui/contextual_drawer.dart`, `test/state/town_view_model_test.dart`, & `test/ui/contextual_drawer_test.dart`
- [x] Bulk building micro-upgrade selector (`+1` / `+5` / `Max`) with atomic cost quotes — `lib/domain/simulation_engine.dart` (`quoteBuildingUpgrade`, `upgradeBuildingBulk`), `lib/ui/contextual_drawer.dart`, `test/domain/economy_test.dart`, & `test/state/town_view_model_test.dart`
- [x] Zero-jump fixed-height `Heroes Inside` strip, Guild Hall Skill Tomes artwork cards (`SkillArtworkTile` + `SkillVectorPainter`), and unified card/well/button styling across all drawers (`Charter`, `Build`, `Dungeons`, `Hero`, `Monster`, `Prestige`) — `lib/ui/skill_tomes_section.dart`, `lib/ui/ui_widgets.dart`, `lib/ui/contextual_drawer.dart`, & `test/ui/contextual_drawer_test.dart`
- [x] 4-gate cardinal walls, zero-clipping wall/street navigation (`TownNavigation` with gate-throat crossings, perimeter routing, 8-node Plaza Octagon, street-edge projection & widened junction waypoint advancement), non-blocking keep-right hero separation (with forward-progress protection, Plaza Well clamping & zero-GC scratch buffers), unified doorway arrival radius, curated scenic `1★`–`5★` district plots with ghost sprite previews, obstacle-free wilds trails, and living village interior (manicured lawns, hedges, flowerbeds, benches, streetlamps, chimney smoke puffs & doorway entry/exit animations) — `lib/domain/town_layout.dart`, `lib/domain/town_navigation.dart`, `lib/domain/simulation_engine.dart`, `lib/domain/hero_ai_state_machine.dart`, `lib/game/diorama_world.dart`, `lib/game/building_component.dart`, `lib/game/hero_paper_doll_component.dart`, & `test/domain/town_navigation_test.dart`
- [x] Exterior world polish: Ring 1 camps distributed across all 4 cardinal gates (`v02`–`v04` configs), smooth deterministic winding wilds trails & ancient flagstone dungeon roads (`ScenicTrail`, `buildScenicTrail`, `trailFollowingWaypoint`), biome-themed meandering creek & NE meadow pond with timber footbridges, irregular multi-lobed monster clearings with pill badges, clustered Y-sorted storybook forest groves, cozy wall-base outskirts, and 6 transparent cutout environment sprites (`prop_boulder_mossy`, `prop_bush_berries`, `prop_stump_mushrooms`, `camp_goblin_tent`, `camp_wolf_den`, `camp_slime_pool`) with inked Canvas fallbacks — `lib/domain/town_navigation.dart`, `lib/game/diorama_world.dart`, `lib/game/asset_registry.dart`, `assets/data/v04_config.json`, & `test/domain/town_navigation_test.dart`

---

## Milestone v0.5 — Local Persistence & Supabase Cloud Sync (Planned)

### Phase 1: Local-First Persistence & Cross-Launch Offline Catch-Up
- [x] Pure-Dart versioned `SaveSnapshot` DTO, `toJson()`/`fromJson()`, strict bounds clamping, SHA-256 integrity check, schema migrations, and `SimulationEngine.exportSnapshot()` / `fromSnapshot()` — `lib/domain/save_snapshot.dart`, `lib/domain/simulation_engine.dart`, & `test/domain/save_snapshot_test.dart`
- [x] `LocalSaveStore` contract & atomic two-slot `FileSaveStore` (`save_v1.tmp` -> `save_v1.json` with `save_v1.bak.json` fallback) via `path_provider` across iOS, Android, macOS, Windows, and Linux — `lib/persistence/save_repository.dart`, `lib/persistence/file_save_store.dart`, & `test/persistence/file_save_store_test.dart`
- [x] Local autosave triggers (2s debounced milestone saves, 30s dirty autosave, `inactive`/`paused`/`hidden`/`detached` lifecycle saves) and startup restore wired to `OfflineCatchUpSystem` with negative clock-skew guard — `lib/persistence/local_save_controller.dart`, `lib/state/town_view_model.dart`, `lib/ui/portrait_game_screen.dart`, & `lib/main.dart`
- [x] Headless round-trip, corruption fallback, and atomic-write tests (`test/domain/save_snapshot_test.dart`, `test/persistence/file_save_store_test.dart`) — `docs/GDD.md §12.7`

### Phase 2: Supabase Email Auth & Cloud Sync
- [x] Supabase `public.player_saves` migration (single kingdom slot per `user_id`), owner-only RLS policies, `upsert_player_save` `SECURITY INVOKER` optimistic-concurrency RPC, and `supabase db advisors` verification — `supabase/migrations/20261221000000_create_player_saves.sql`, live project `xfneqaaxpwfrwozvzkjf` (0 security/performance lints, RLS & CAS verified)
- [x] `SupabaseSaveStore` adapter with Email & Password authentication, `--dart-define-from-file=dart_defines.json` configuration (`dart_defines.example.json`), and platform-native PQ-ready HTTP clients (`cupertino_http`, `cronet_http`) — `lib/persistence/supabase_config.dart`, `lib/persistence/platform_http_client.dart`, `lib/persistence/supabase_save_store.dart`, & `lib/main.dart`
- [x] `SyncCoordinator` (launch/resume check, 5s milestone push, 4-min dirty push, best-effort background push with `pendingCloudSync` retry), Settings Account/Sync UI with manual `Sync Now`, and side-by-side Conflict Picker modal — `lib/persistence/sync_coordinator.dart`, `lib/ui/cloud_save_modal.dart`, `lib/ui/top_hud_bar.dart`, & `lib/ui/portrait_game_screen.dart`
- [x] In-app **Delete Cloud Account** flow backed by server-side Supabase Edge Function (`auth.users` deletion cascading to `public.player_saves`) — `supabase/functions/delete-account/index.ts`, `lib/persistence/supabase_save_store.dart`, & `lib/ui/cloud_save_modal.dart`
- [x] Sync state-machine unit tests (`test/persistence/sync_coordinator_test.dart`) and cross-account RLS isolation verification — `docs/GDD.md §12.7`
- [ ] Follow-up mobile auth polish: Sign in with Apple + Google Sign-In alongside Email & Password — `docs/GDD.md §12.5`

---

## Milestone v0.6 — Tavern Recruitment Board & Hero Rarity (Completed)
- [x] Data-driven `HeroRarity` enum/config (`common`, `rare`, `epic`, `legendary`), stat/XP/rent/cost multipliers, Legendary `+1` starting level bonus, and Charter-scaled visitor odds — `assets/data/v04_config.json`, `lib/domain/models.dart`, `lib/domain/config.dart`, & `test/domain/v06_tavern_rarity_test.dart`
- [x] Starting roster update (`2` starter heroes + `2` open `1★` slots) and `TavernRecruitmentSystem` replacing auto-spawning (Tier-1 only, Guild-Hall-gated visitor pool, duplicate-class avoidance at 3+ halls, 45–60s natural refresh, `25g` base `1.5x` escalating manual refresh, 1-slot Pin/Reserve, and Cozy Retirement) — `lib/domain/tavern_recruitment_system.dart`, `lib/domain/simulation_engine.dart`, `lib/domain/dungeon_system.dart`, `lib/domain/offline_catchup_system.dart`, & `test/domain/v06_tavern_rarity_test.dart`
- [x] Pioneer Caravan carryover & Save Snapshot `schemaVersion: 2` (`migrateV1ToV2`) persistence for `HeroRarity` (defaulting legacy heroes to `common`) and pinned Tavern visitors — `lib/domain/prestige_system.dart`, `lib/domain/save_snapshot.dart`, `lib/domain/simulation_engine.dart`, & `test/domain/v06_tavern_rarity_test.dart`
- [x] Inn & Hero Roster recruitment UI (rarity-framed applicant cards, Hire/Pin/Refresh controls, Hero sheet two-tap inline *"Retire to Countryside"*, Prestige candidate rarity frames, Top HUD Heroes readiness/rarity dot, and subtle in-world rarity shimmer/sparkles) — `lib/state/town_view_model.dart`, `lib/ui/tavern_visitors_section.dart`, `lib/ui/contextual_drawer.dart`, `lib/ui/top_hud_bar.dart`, `lib/ui/ui_theme.dart`, `lib/game/hero_paper_doll_component.dart`, `lib/game/diorama_world.dart`, `lib/game/vfx_factory.dart`, `lib/game/audio_service.dart`, & `test/ui/v06_tavern_ui_test.dart`
- [x] Headless domain & widget tests verifying hiring economy invariants, soft-lock safety, rarity scaling bounds, Guild Hall pool gating, pin persistence, retirement cleanup, and `v1 -> v2` save migration — `test/domain/v06_tavern_rarity_test.dart` & `test/ui/v06_tavern_ui_test.dart`

---

## Milestone v0.7 — Tavern Rebalance, Heroic Quirks & Mythic Unique Heroes (Completed)
- [x] Charter-scaled manual refresh costs (`1★: 25g` → `5★: 2,500g`, `1.5x` ramp), tightened Charter rarity odds, updated Epic (`3.0x`) / Legendary (`5.5x`) / Mythic (`9.0x`) hiring multipliers, and `0 / 10` **Tavern Buzz** pity guarantee (`1★` Rare+, `2★–3★` Epic+, `4★–5★` Legendary+) — `assets/data/v04_config.json`, `lib/domain/config.dart`, `lib/domain/tavern_recruitment_system.dart`, & `test/domain/v07_tavern_quirks_mythic_test.dart`
- [x] **Heroic Quirks** data catalog & gameplay hooks (8 positive quirks rolled on Legendary recruits: *Big Tipper*, *Boss Slayer*, *Homebody*, *Fast Sleeper*, *Pack Leader*, *Lucky Scavenger*, *Sweet Tooth*, *Stalwart*) — `lib/domain/hero_quirks.dart`, `lib/domain/models.dart`, `lib/domain/economy_system.dart`, `lib/domain/combat_system.dart`, `lib/domain/rescue_cart_system.dart`, `lib/domain/hero_ai_state_machine.dart`, `lib/domain/simulation_engine.dart`, `lib/domain/dungeon_system.dart`, & `test/domain/v07_tavern_quirks_mythic_test.dart`
- [x] **Mythic Unique Heroes** (`HeroRarity.mythic`, `+30%` stats, `+20%` XP/rent, `+1` starting level) featuring 8 handcrafted named Tier-1 legends (2 per base class, flexible evolutions), strict uniqueness across active roster & Pioneer Caravan (retirement returns to pool), custom visual aura/barks, and Signature Quirks — `lib/domain/hero_quirks.dart`, `lib/domain/tavern_recruitment_system.dart`, `lib/domain/prestige_system.dart`, `lib/domain/simulation_engine.dart`, `lib/game/hero_paper_doll_component.dart`, `lib/game/vfx_factory.dart`, & `test/domain/v07_tavern_quirks_mythic_test.dart`
- [x] Save Snapshot `schemaVersion: 3` (`migrateV2ToV3`, preserving `v1 -> v2 -> v3`) persisting `tavernBuzzCount`, `heroicQuirkId`, `mythicId`, and account-level `recruitedMythicIds` — `lib/domain/save_snapshot.dart`, `lib/domain/simulation_engine.dart`, `test/domain/v06_tavern_rarity_test.dart`, & `test/domain/v07_tavern_quirks_mythic_test.dart`
- [x] Tavern UI updates (Tavern Buzz progress bar, Quirk badges, Prismatic Mythic frames, accidental-refresh confirm prompt for unpinned Mythics, and Top HUD Mythic readiness dot) — `lib/state/town_view_model.dart`, `lib/ui/ui_theme.dart`, `lib/ui/tavern_visitors_section.dart`, `lib/ui/contextual_drawer.dart`, & `test/ui/v07_tavern_quirks_mythic_ui_test.dart`
- [x] Deterministic headless domain & widget tests verifying Charter refresh scaling, 10-refresh pity reset, Mythic uniqueness & retirement return, Quirk modifiers, accidental-refresh guard, and `v2 -> v3` migration — `test/domain/v07_tavern_quirks_mythic_test.dart` & `test/ui/v07_tavern_quirks_mythic_ui_test.dart`

---

## Milestone v0.8 — Golden Wilds Sightings & Hero Weapon/Armor Mastery (Completed)
- [x] Periodic **Golden Wilds Sightings** spawner (~3–5 min active cadence, ~60s escape window) for *Golden Slime*, *Gilded Goblin*, and *Starlight Stag* with Priority Bounty Flag rally support, *Gilded Fortune* sparkle/gold reward, and **Starlight Polish** account drops — `lib/domain/golden_wilds_system.dart`, `lib/domain/simulation_engine.dart`, `lib/domain/models.dart`, & `test/domain/v08_golden_wilds_mastery_test.dart`
- [x] Per-hero **Weapon Mastery** & **Armor Mastery** progression (`Rank 0` Standard → `Rank 5` Mythic-Forged, `+0%` to `+42%` equipped gear stat scaling, `1 / 2 / 4 / 7 / 12` Starlight Polish costs) persisting on Pioneer Caravan heroes while preserving the Smithy closed-loop economy — `lib/domain/gear_mastery.dart`, `lib/domain/models.dart`, `lib/domain/prestige_system.dart`, `lib/domain/simulation_engine.dart`, & `test/domain/v08_golden_wilds_mastery_test.dart`
- [x] Save Snapshot `schemaVersion: 4` (`migrateV3ToV4`, preserving `v1 -> v2 -> v3 -> v4`) persisting account-level `starlightPolish` and per-hero `weaponMasteryRank` / `armorMasteryRank` (clamped `0..5`) — `lib/domain/save_snapshot.dart`, `lib/domain/simulation_engine.dart`, `test/domain/v06_tavern_rarity_test.dart`, `test/domain/v07_tavern_quirks_mythic_test.dart`, & `test/domain/v08_golden_wilds_mastery_test.dart`
- [x] Flame VFX & UI: shimmering Golden Wilds monster rendering + tappable directional Top HUD tracking pill + chime/fanfare, modular paper-doll weapon/armor tint & sparkle glows (`Rank 1–5`), *Gilded Fortune* buff aura, and Hero/Monster drawer Mastery & sighting controls — `lib/game/monster_component.dart`, `lib/game/hero_paper_doll_component.dart`, `lib/game/vfx_factory.dart`, `lib/game/audio_service.dart`, `lib/state/town_view_model.dart`, `lib/ui/top_hud_bar.dart`, `lib/ui/contextual_drawer.dart`, & `test/ui/v08_golden_wilds_mastery_ui_test.dart`
- [x] Headless domain & widget tests verifying sighting spawn/escape timers, Polish payout & spending bounds, gear scaling with empty-slot reset on prestige, and `v3 -> v4` migration — `test/domain/v08_golden_wilds_mastery_test.dart` & `test/ui/v08_golden_wilds_mastery_ui_test.dart`

---

## Milestone v0.9 — Town Relics Vault, Boss Trophies & Traveling Curio Wagon (Completed)
- [x] Permanent **Royal Relic Vault** domain model, catalog config (`12` Relics: `6` Boss + `6` Curio Wagon), and hot-swappable **Active Pedestal Slots** (`2` base + `3` Radial Skill Tree keystones `C3_RELIC_PEDESTAL_3`, `P3_RELIC_PEDESTAL_4`, `P5_RELIC_PEDESTAL_5` = `5` max) — `lib/domain/town_relics.dart`, `lib/domain/skill_tree.dart`, `lib/domain/prestige_system.dart`, `lib/domain/simulation_engine.dart`, & `test/domain/v09_town_relics_curio_test.dart`
- [x] **Star Polish** duplicate upgrade meter (`★1`–`★5` at `1 / 2 / 4 / 7 / 12` total copies, `1.00x`–`2.15x` scaling) with overflow conversion to Treasury Gold (`500g`, no Crown Seals) — `lib/domain/town_relics.dart`, `lib/domain/simulation_engine.dart`, & `test/domain/v09_town_relics_curio_test.dart`
- [x] Dual Relic acquisition sources: guaranteed first-clear + `30%` repeat **Signature Boss Relic** drops from Set-Piece/Apex/Abyssal bosses, and periodic Town Plaza **Traveling Curio Wagon** (5–8 min cadence, 90s stay, 3 rotating Town/Economy Relics, 1 Pin slot, optional Charter-scaled gold refresh/summon) — `lib/domain/curio_wagon_system.dart`, `lib/domain/simulation_engine.dart`, & `test/domain/v09_town_relics_curio_test.dart`
- [x] Save Snapshot `schemaVersion: 5` (`migrateV4ToV5`, preserving `v1 -> v2 -> v3 -> v4 -> v5`) persisting `relicVaultCopies`, `activeRelicIds` (clamped to unlocked slots), and Curio Wagon timer/pin state — `lib/domain/save_snapshot.dart`, `lib/domain/simulation_engine.dart`, `test/domain/v06_tavern_rarity_test.dart`, `test/domain/v07_tavern_quirks_mythic_test.dart`, `test/domain/v08_golden_wilds_mastery_test.dart`, & `test/domain/v09_town_relics_curio_test.dart`
- [x] Relic Vault drawer UI, hot-swap pedestal picker, Curio Wagon Plaza diorama prop & drawer sheet, Top HUD Relics/Curio pills, VFX/audio, and Radial Skill Tree expansion (`38` → `41` nodes) — `lib/state/town_view_model.dart`, `lib/ui/top_hud_bar.dart`, `lib/ui/contextual_drawer.dart`, `lib/game/diorama_world.dart`, `lib/game/vfx_factory.dart`, `lib/game/audio_service.dart`, `test/domain/v04_skill_tree_test.dart`, & `test/ui/v09_town_relics_curio_ui_test.dart`
- [x] Headless domain & widget tests verifying slot unlock gating, hot-swap effect recalculation, Star Polish duplicate math & overflow, Curio Wagon pin/refresh/buy, Prestige persistence, and `v4 -> v5` migration — `test/domain/v09_town_relics_curio_test.dart` & `test/ui/v09_town_relics_curio_ui_test.dart`

---

## Milestone v1.0 — Royal Deeds (Achievements) & Crown Seal Milestones (Planned)
- [ ] Permanent **Royal Deeds** lifetime stat counters & 5-tier (`Bronze → Silver → Gold → Royal → Mythic`) achievement catalog across 4 categories (`Class Mastery`, `Monster & Dungeon Hunter`, `Town & Commerce`, `Tavern & Legends`) with tiny hard-capped micro-bonuses — `docs/GDD.md §8.7`
- [ ] **Deed Points** & cumulative milestone payout system awarding **Crown Seals** into `AccountMetaState` (no physical town flair props in v1.0) — `docs/GDD.md §8.7`
- [ ] Save Snapshot `schemaVersion: 6` (`migrateV5ToV6`) persisting `deedCounters`, claimed Deed milestone IDs, and lifetime per-class/economy stat tallies — `docs/GDD.md §12.2`
- [ ] Royal Deeds UI sheet (category tabs, progress bars, capped bonus summary, Deed Milestone Crown Seal bar, and claim toast notifications) — `docs/GDD.md §8.7`
- [ ] Headless domain & widget tests verifying counter increments, tier cap ceilings, idempotent Crown Seal milestone claims, prestige persistence, and `v5 -> v6` migration — `test/domain/` & `test/ui/`