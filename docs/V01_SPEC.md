# **Herding Heroes — v0.1 Playable Prototype Specification**

High-Fidelity Autonomous Hero Loop Specification for Headless AI Generation and Antigravity Execution.

# **1\. Prototype Objective & Strict Scope Guardrails**

## **1.1 Objective**

The v0.1 release delivers a fully playable, self-contained, vertical-slice prototype running natively on mobile (iOS / Android) and desktop (macOS / Windows / Linux) within a framed portrait aspect ratio (9:16) for rapid local playtesting without requiring a mobile emulator. The purpose is to validate the core 30-to-60-second autonomous hero simulation loop:

* Heroes spawn and rest at the Inn.  
* Heroes walk to town shops to purchase weapons, armor, potions, and guild skill tomes using private pocket gold.  
* Town shops deduct a 25% base sales tax on every transaction, depositing it into the player's Treasury.  
* Heroes pathfind through the Town Gate into the Ring 1 Perimeter Wilds, auto-targeting monster camps and Priority Bounties.  
* Tactical combat executes via role-based AI (melee squires, kiting apprentices, spell rotations, hit-flash and ice shaders, particle bursts).  
* Knocked-out heroes display a dizzy state while the invulnerable Inn Rescue Cart dispatches, collects the body, and transports them back for a Cozy Beds recovery nap.  
* Players reinvest Treasury gold into infinite building micro-upgrades and town skill research via a contextual bottom drawer.

## **1.2 Explicitly Out of Scope for v0.1**

To ensure high stability and rapid autonomous compilation, the following systems are strictly barred from the v0.1 build:

* Town Charter tier advancements (Charter 2-Star through 5-Star).  
* Hero Cottages, Manors, and Housing placement.  
* Class Evolutions at Level 10 and 20 (Paladin, Berserker, Archmage, Spellblade).  
* Set-Piece Dungeons, Boss Shards, and instanced raids.  
* Prestige system / Pioneer Caravans.  
* Crown Seals and Meta-Progression relics.  
* Radial Royal Guild Skill Tree.  
* Offline background catch-up timers and push notifications.  
* Audio clips, background music, and synthetic SFX (visual juices and floating barks take priority).

```
                      +-----------------------------+

                      |   Inn & Cozy Tavern Spawn   |
|---|
                                     |
                                     v
                      +-----------------------------+
                      | Shop Town (Smithy, Potions) |
                      |    Generates Treasury Tax   |
                      +--------------+--------------+
                                     |
                                     v
                      +-----------------------------+
                      | Guild Hall (Learn Skills)   |
                      +--------------+--------------+
                                     |
                                     v
                      +-----------------------------+
                      | Ring 1 Wilds: Fight Monsters|
                      +-------+--------------+------+
                              |              |
                Bag >= 60g    |              | HP == 0 (Knockout)
                or Low HP     |              v
                              |     +-----------------------------+
                              |     | Inn Rescue Cart Dispatched  |
                              |     +--------------+--------------+
                              |                    |
                              v                    v
                      +-----------------------------+
                      | Return to Inn / Recovery Nap|
                      +-----------------------------+
```

# **2\. Tech Stack, Architecture & Antigravity Engineering Rules**

## **2.1 Framework & Package Manifest**

* **Engine:** Flutter (latest stable, Impeller rendering backend explicitly enabled; desktop targets macos, windows, and linux enabled alongside ios and android).  
* **Game Engine:** Flame (^1.38.2) and flame\_svg (^2.0.0).  
* **State Management:** Provider (^6.1.6) and ChangeNotifier for UI binding. Riverpod, BLoC, and external ECS frameworks are prohibited to prevent state synchronization overhead.  
* **Scene Editing:** Strictly code-first. Manual GUI scene graphs or binary map assets (.tmx/.tmj) are forbidden.

## **2.2 Strict Typing & Analysis Options**

The root `analysis_options.yaml` must enforce strict typing without dynamic escapes:

```
analyzer:
  language:
    strict-casts: true
    strict-inference: true
    strict-raw-types: true
  errors:
    missing_required_param: error
    missing_return: error
    todo: ignore
```

## **2.3 SOLID Separation of Concerns**

1. **Pure Dart Domain Layer (`lib/domain/`):** Contains zero imports from `package:flutter` or `package:flame`. All hero AI state machines, math formulas, inventory management, drop calculations, and movement paths run against logical units and deterministic floating-point delta times. This design allows headless test suites to simulate 30 minutes of high-speed town progression in under 50 milliseconds.  
2. **Code-First Flame View Layer (`lib/game/`):** Consists of pure Dart classes inheriting from Flame `PositionComponent`, `World`, `CameraComponent`, and `ParticleSystemComponent`. Entities read domain model states every tick and interpolate their visual representations.  
3. **Reactive UI Layer (`lib/ui/`, `lib/state/`):** A lightweight Flutter layer layered over the Flame canvas via a `Stack`. The `TownViewModel` subscribes to game tick events and publishes throttled updates (10Hz) to Flutter HUD bars, contextual inspection sheets, and micro-upgrade buttons.

## **2.4 Graceful Procedural Fallbacks**

Every building, hero modular layer, monster entity, and icon must compile and run even if no external asset files exist. Components check `Flame.images` cache; if an image key is unpopulated, the component immediately falls back to code-drawn `Canvas` drawing operations (rounded rects, drop-shadowed polygons, colored badges, and dynamic text labels).

# **3\. Repository & Module Structure**

```
herding_heroes/
|-- AGENTS.md
|-- README.md
|-- ROADMAP.md
|-- analysis_options.yaml
|-- pubspec.yaml
|-- assets/
|   |-- data/
|   |   `-- v01_config.json
|   |-- shaders/
|   |   |-- glow_aura.frag
|   |   |-- ice_tint.frag
|   |   `-- hit_flash.frag
|   `-- sprites/
|       |-- heroes/
|       |-- monsters/
|       `-- buildings/
|-- lib/
|   |-- domain/
|   |   |-- domain.dart
|   |   |-- combat_system.dart
|   |   |-- economy_system.dart
|   |   |-- hero_ai_state_machine.dart
|   |   |-- models.dart
|   |   |-- rescue_cart_system.dart
|   |   `-- simulation_engine.dart
|   |-- game/
|   |   |-- game.dart
|   |   |-- diorama_world.dart
|   |   |-- hero_paper_doll_component.dart
|   |   |-- monster_component.dart
|   |   |-- building_component.dart
|   |   |-- rescue_cart_component.dart
|   |   |-- floating_bark_component.dart
|   |   `-- vfx_factory.dart
|   |-- state/
|   |   |-- state.dart
|   |   `-- town_view_model.dart
|   |-- ui/
|   |   |-- ui.dart
|   |   |-- contextual_drawer.dart
|   |   |-- portrait_game_screen.dart
|   |   `-- top_hud_bar.dart
|   `-- main.dart
|-- test/
|   `-- domain/
|       |-- combat_test.dart
|       |-- economy_test.dart
|       `-- rescue_cart_test.dart
`-- tools/
    `-- asset_pipeline/
        `-- clean_cutouts.py
```

## **3.1 Python Asset Utility (`tools/asset_pipeline/clean_cutouts.py`)**

This automation script uses `rembg` and `Pillow` to clean up AI-generated PNG sprites by stripping solid backdrops and trimming alpha margins:

```py
import os
from pathlib import Path
from PIL import Image
from rembg import remove

SPRITE_DIR = Path("../../assets/sprites")

def process_sprites():
    for ext in ("*.png", "*.jpg"):
        for file_path in SPRITE_DIR.rglob(ext):
            with open(file_path, "rb") as input_file:
                input_bytes = input_file.read()
                output_bytes = remove(input_bytes)
            
            output_path = file_path.with_suffix(".png")
            with open(output_path, "wb") as output_file:
                output_file.write(output_bytes)
            
            # Trim bounding transparent edges
            with Image.open(output_path) as img:
                bbox = img.getbbox()
                if bbox:
                    trimmed = img.crop(bbox)
                    trimmed.save(output_path, optimize=True)
            print(f"Processed: {output_path.name}")

if __name__ == "__main__":
    process_sprites()
```

# **4\. Unified Pannable World & v0.1 Town Layout**

## **4.1 Coordinate Space & Camera Bounds**

* **World Canvas:** 1600 logical units wide by 1600 logical units tall.  
* **Town Enclosure:** Centered at (800, 800), occupying an 8x8 tile grid where 1 tile \= 64x64 units (Total: 512x512 units, from (544, 544\) to (1056, 1056)).  
* **Town Gates:** Main gate opening situated on the South Wall at (800, 1056), with an auxiliary opening on the East Wall at (1056, 800).  
* **Camera Rig:** Spawns centered at (800, 1000\) focused on the South Gate so that town activity and outer wilderness are simultaneously visible. Supports single-finger pan and two-finger pinch-zoom on touch screens, as well as mouse click-drag pan and mouse scroll-wheel zoom (via PointerScrollEvent) on desktop, clamped between 0.6x and 1.8x.

```
+-------------------------------------------------------------------+ (0,0)
|  Ring 1 Wilds (1600 x 1600)                                       |
|                                                                   |
|         [Outer Camp: Wolves] (300, 300)                           |
|                                                                   |
|              +-------------------------------------+ (544,544)    |
|              |  Town Walled Enclosure (512x512)    |              |
|              |   [Inn & Tavern]    [Apothecary]    |              |
|              |      (3x3)              (2x2)       |              |
|              |                                     |    East Gate |
|              |   [Smithy]          [Guild Halls]   |===>          |
|              |     (2x2)               (2x2)       |              |
|              +----------------==+==================+ (1056,1056)  |
|                                 || South Gate                     |
|                                 \/                                |
|         [Inner Camp: Slimes]          [Inner Camp: Goblins]       |
|              (650, 1250)                   (950, 1250)            |
|                                                                   |
|                      [Outer Camp: Wolves] (1300, 1300)            |
+-------------------------------------------------------------------+ (1600,1600)
```

## **4.2 Building Placements & Infinite Micro-Upgrades**

All structures are pre-placed at game boot:

| Building ID | Footprint | World Pos (Center) | Primary Function | v0.1 Infinite Micro-Upgrade | Base Cost & Scaling |
| :---- | :---- | :---- | :---- | :---- | :---- |
| `inn_cozy_tavern` | 3x3 (192x192) | (672, 672\) | Spawn hero, recovery nap, rescue cart hub | **Cozy Beds:** \+0.5% HP/MP & recovery speed per level | 40g base, 1.12x exponential |
| `weapon_smithy` | 2x2 (128x128) | (672, 928\) | Sells permanent weapons & armor | **Master Anvil:** \+0.5% town tax cut per level | 50g base, 1.12x exponential |
| `apothecary` | 2x2 (128x128) | (928, 672\) | Sells consumable Minor Health Vials | **Potent Distilling:** \+0.5% potion potency per level | 45g base, 1.12x exponential |
| `warriors_hall` | 2x2 (128x128) | (928, 864\) | Teaches Vanguard skills (Aegis Aura) | **Shield Drills:** \+0.5% warrior skill potency per level | 55g base, 1.12x exponential |
| `mages_tower` | 2x2 (128x128) | (928, 992\) | Teaches Striker skills (Fireball, Frost Nova) | **Mana Condenser:** \+0.5% spell damage per level | 55g base, 1.12x exponential |

## **4.3 Monster Camp Topology**

* **Inner Camp 1 (Forest Slimes):** Logical pos (650, 1250), \~200 units from South Gate. Spawns 2 Slimes. Re-spawn interval: 8 seconds after clear.  
* **Inner Camp 2 (Thorn Goblins):** Logical pos (950, 1250), \~200 units from South Gate. Spawns 2 Goblins. Re-spawn interval: 12 seconds after clear.  
* **Outer Camp 1 (Wild Timber Wolves):** Logical pos (300, 300), Northwest corner. Spawns 2 Wolves. Re-spawn interval: 18 seconds after clear.  
* **Outer Camp 2 (Wild Timber Wolves):** Logical pos (1300, 1300), Southeast corner. Spawns 2 Wolves. Re-spawn interval: 18 seconds after clear.

# **5\. Autonomous Hero Loop, Combat AI & Rescue Cart Rules**

## **5.1 Roster Initialization**

On fresh startup, the game spawns four Level 1 Heroes:

* 2 Squires: Vanguard frontline combatants.  
* 2 Apprentices: Ranged magic strikers.  
* Pocket Gold: 35g initial balance each.  
* Cosmetic Personality Traits: Assigned randomly from `Penny-Pincher`, `Drama Queen`, `Overconfident`, `Foodie`.

## **5.2 Deterministic AI State Machine**

Hero behavior is evaluated every simulation tick via an explicit finite state machine (FSM):

```
+------------+       Low HP/0 Pots       +------------+
| RestAtInn  | <------------------------ | ReturnTown | <----+
+-----+------+                           +------------+      |
      | Fully Rested                                         |
      v                                                      | Bag >= 60g
+------------+                                               | or Flee Trigger
|  ShopTown  |                                               |
+-----+------+                                               |
      | Consumables/Gear Evaluated                           |
      v                                                      |
+------------+        Target Cleared / Low HP                |
| TrainGuild | ----------------------------------------------+
+-----+------+                                               |
      | Skills Evaluated                                     |
      v                                                      |
+------------+                                               |
| PatrolHunt | ----------------------------------------------+
+-----+------+
      | Knocked Out (HP == 0)
      v
+------------+      Rescue Cart Returns
| KnockedOut | -----------------------------------------------> RestAtInn
+------------+
```

1. **`RestAtInn`:** Hero rests at Inn, regenerating HP and MP. When full, transitions to `ShopTown`.  
2. **`ShopTown`:** Hero checks needs sequentially:  
   * **Potion Check:** Visits Apothecary. If hero has fewer than 2 Minor Health Vials and pocket gold \>= 15g, buys up to capacity.  
   * **Equipment Check:** Visits Smithy. Evaluates available catalog items that match hero class and level requirements. If an upgrade is affordable, buys it and equips it immediately.  
   * Transitions to `TrainGuild`.  
3. **`TrainGuild`:** Hero visits their class guild hall (`warriors_hall` or `mages_tower`). If a researched skill is affordable, unlearned, and matches the hero's level, the hero spends pocket gold to learn it. Transitions to `PatrolHunt`.  
4. **`PatrolHunt`:**  
   * Pathfinds through the nearest gate toward either:  
     * An active Priority Bounty flag, or  
     * The nearest active monster camp suitable for their level.  
   * On reaching aggro range, initiates tactical combat.  
   * Loops combat turns until camp is cleared, bag gold reaches 60g, or health drops below flee threshold.  
5. **`ReturnTown`:** Hero disengages and returns along the path to the Inn. Transitions to `RestAtInn`.  
6. **`KnockedOut`:** HP reaches 0\. Entity enters surrender mode and waits for the rescue cart.

## **5.3 Combat Behaviors by Class**

```
SQUIRE (Vanguard Melee)
[Monster] <--- (48px Engage Range) ---> [Squire]
* Drink Potion: HP < 40%
* Flee Threshold: HP < 20% (with 0 potions)
* Cast Aegis Aura: Immediate on cooldown

APPRENTICE (Backline Kiting Striker)
[Monster] <--- (72px Safe Dist) ---> <--- (192px Range) ---> [Apprentice]
* Step-Back / Kite: Monster distance < 72px
* Drink Potion: HP < 50%
* Flee Threshold: HP < 30% (with 0 potions)
* Cast Rotation: Frost Nova (if enemies >= 2 or close) -> Fireball
```

## **5.4 Knockout & Inn Rescue Cart System**

1. **Trigger:** When a hero reaches 0 HP, they do not die. They enter `KnockedOut` state, dropping to their knees with a spinning dizzy overhead visual and an oscillating white surrender flag.  
2. **De-aggro:** Monsters drop all target locks immediately and return to their camp center point.  
3. **Cart Dispatch:** The `inn_cozy_tavern` dispatches an invulnerable Inn Rescue Cart component traveling at 180 logical units per second along a straight vector to the downed hero.  
4. **Pickup & Transit:** Upon reaching the hero, the cart stows the hero and travels back to the Inn at 180 logical units per second.  
5. **Recovery Nap Calculation:** Once inside the Inn, the hero begins a timed recovery nap:

\$\$\\text{Nap Duration (seconds)} \= \\frac{\\text{Hero Level} \\times 10.0}{1.0 \+ (\\text{CozyBedsLevel} \\times 0.005)}\$\$

6. **Hot Cocoa Fee:** The Inn charges the hero a flat 5g recovery fee, deposited directly into the player's Treasury. If the hero holds 0g, the fee is waived (balance is never negative).

# **6\. Concrete v0.1 Content & Tuning Tables**

## **6.1 Economy & Progression Tuning**

* **Starting Treasury Gold:** 250g.  
* **Base Shop Sales Tax Cut:** 25% (Transfers from hero purchase price to player Treasury).  
* **Hero Experience Formula:**

\$\$\\text{XP Required to Next Level} \= \\operatorname{round}\\left(100 \\times \\text{Level}^{1.65}\\right)\$\$

* Level 1 \-\> 2: 100 XP  
* Level 2 \-\> 3: 314 XP  
* Level 3 \-\> 4: 609 XP  
* Level 4 \-\> 5: 978 XP

## **6.2 Equipment & Consumables Catalog**

| Item ID | Item Type | Class Req | Lv Req | Shop Price | Tax Yield | Stat Modifiers | Description |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| `potion_minor_hp` | Consumable | Any | 1 | 15g | 3g | Restores 40 HP | Standard healing draught; max 2 in bag |
| `wpn_bronze_sword` | Weapon | Squire | 1 | 45g | 11g | \+4 ATK | Basic tempered blade |
| `wpn_oak_staff` | Weapon | Apprentice | 1 | 45g | 11g | \+4 ATK | Sturdy carved focus staff |
| `arm_bronze_buckler` | Armor | Squire | 2 | 65g | 16g | \+25 HP, \+2 DEF | Cast bronze defensive shield |
| `arm_apprentice_robe` | Armor | Apprentice | 2 | 65g | 16g | \+15 HP, \+1 DEF, \+10 MP | Light weave with passive mana flow |
| `wpn_reinf_blade` | Weapon | Squire | 4 | 140g | 35g | \+9 ATK | Folded steel broadsword |
| `wpn_runed_wand` | Weapon | Apprentice | 4 | 140g | 35g | \+9 ATK | Crystal tip with channel groove |

## **6.3 Guild Hall Skill Tomes**

| Skill ID | Guild Hall | Research Cost | Hero Buy Cost | Min Lv | CD | Duration | Effect Description |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| `aegis_aura` | Warrior's Hall | 80g | 50g | 2 | 12s | 5.0s | Grants \+35% damage reduction; projects rotating cyan rune ring beneath caster |
| `fireball` | Mage's Tower | 80g | 50g | 2 | 8s | Instant | Fires flame burst dealing 160% ATK damage in 48px radius |
| `frost_nova` | Mage's Tower | 160g | 90g | 4 | 14s | 3.0s | Deals 110% ATK damage in 80px radius; applies ice tint shader and 60% slow |

## **6.4 Ring 1 Monsters**

| Monster ID | Max HP | ATK | DEF | Move Speed | Attack Interval | XP Reward | Gold Drop |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| `forest_slime` | 45 | 6 | 1 | 40 px/s | 1.2s | 18 | 10g |
| `thorn_goblin` | 65 | 10 | 2 | 55 px/s | 1.5s | 32 | 18g |
| `timber_wolf` | 110 | 16 | 4 | 75 px/s | 1.0s | 55 | 28g |

## **6.5 Priority Bounty System**

* The player can tap any active monster to spend 25g from the Treasury and plant a Priority Bounty Flag on it.  
* The flagged monster displays an animated banner overhead.  
* The nearest unengaged hero in `PatrolHunt` prioritizes this target above normal camp proximity logic.  
* Defeating the flagged monster rewards an additional 25g bonus directly into the slaying hero's bag.

# **7\. Visual Effects, Shaders & Portrait UI Specification**

## **7.1 Modular Paper-Doll Layering**

Heroes are assembled from 3 discrete visual layers rendered from back to front:

1. `Body Layer`: Base skin silhouette (with color-coded tunic: blue for Squire, purple for Apprentice).  
2. `Headgear Layer`: Helmet, hood, or hair geometry.  
3. `Weapon Layer`: Slotted weapon sprite or vector polygon.

**Motion Tweens:**

* **Locomotion Bounce:** While moving, the paper-doll applies an 8Hz vertical sine oscillation (\$\\Delta y \= \\sin(\\text{time} \\times 16\) \\times 3.0\\text{px}\$) to simulate walking steps.  
* **Attack Slash Arc:** On basic attack trigger, the weapon rotates \+45 degrees and snaps forward through a \-90 degree arc over 120ms before resetting.

## **7.2 Custom GLSL Shaders & Particle Effects**

### **1\. Level-Up Pillar**

* Golden light beam (32px wide, 200px high) fades in over 1.2s.  
* 16 rising star particles burst upward at 120 px/s with linear alpha fade.  
* Hero paper-doll runs a gold highlight outline pulse for 1.2 seconds.  
* Floating text badge: `"LEVEL UP!"` floats up 24px and fades out.

### **2\. Ice Tint Shader (`assets/shaders/ice_tint.frag`)**

Applies a cyan crystalline color grading and frost border over the target:l  
\#version 460 core  
\#include \<flutter/runtime\_effect.glsl\>

uniform vec2 uResolution;  
uniform float uProgress;  
uniform sampler2D uTexture;

out vec4 fragColor;

void main() {  
vec2 uv \= FlutterFragCoord().xy / uResolution;  
vec4 texColor \= texture(uTexture, uv);  
if (texColor.a \== 0.0) {  
fragColor \= vec4(0.0);  
return;  
}  
vec3 iceTint \= vec3(0.2, 0.75, 1.0);  
vec3 tinted \= mix(texColor.rgb, iceTint, 0.55 \* uProgress);  
tinted \+= vec3(0.1, 0.2, 0.3) \* (1.0 \- uv.y) \* uProgress;  
fragColor \= vec4(tinted, texColor.a);  
}

````

#### 3. Shield Aura Ring (`assets/shaders/glow_aura.frag`)
Renders an animated glowing rune ring below the hero while `aegis_aura` is active:

```glsl
#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 uResolution;
uniform float uTime;

out vec4 fragColor;

void main() {
    vec2 uv = (FlutterFragCoord().xy - 0.5 * uResolution) / min(uResolution.x, uResolution.y);
    float dist = length(uv);
    float ring = smoothstep(0.42, 0.40, dist) * smoothstep(0.35, 0.37, dist);
    float angle = atan(uv.y, uv.x);
    float pulse = 0.5 + 0.5 * sin(angle * 6.0 + uTime * 4.0);
    vec3 cyanColor = vec3(0.0, 0.85, 1.0) * ring * (0.7 + 0.3 * pulse);
    fragColor = vec4(cyanColor, ring * 0.75);
}
````

### **4\. Hit Flash Shader (`assets/shaders/hit_flash.frag`) & Combat Particles**

* **Hit Flash:** Overwrites the entity's non-transparent pixels with solid white for 80ms on taking damage.  
* **Floating Numbers:** White integers for normal hits; enlarged yellow text with an exclamation point for critical hits.  
* **Coin Pop:** 6 golden circular particles burst out radially on enemy defeat, traveling 30px before arcing downward.  
* **Floating Speech Barks:** Personality-driven speech bubbles that appear for 2.0s above the hero's head:  
  * *Penny-Pincher:* `"Every coin counts!"` / `"Is that repair fee mandatory?"`  
  * *Drama Queen:* `"A scratch! I am mortally wounded!"` / `"Fetch the cart now!"`  
  * *Overconfident:* `"This wolf cannot touch me."` / `"Too easy!"`  
  * *Foodie:* `"Craving tavern roast..."` / `"I fight better on full stew."`

## **7.3 Portrait UI Layout**

On desktop platforms (macOS / Windows / Linux), the root widget centers a 9:16 portrait container (e.g., 450x800 logical viewport via a constrained AspectRatio) over a dark letterbox backdrop so local playtesting mirrors the exact mobile framing, click/touch boundaries, and HUD proportions.

```
+-------------------------------------------------------------+ (0,0)
| [Gold: 385g]     [Heroes: 3 Active, 1 Rest]    [Pause 1x 2x]| Top HUD Bar
+-------------------------------------------------------------+
|                                                             |
|                                                             |
|                                                             |
|                                                             |
|                 Flame Canvas Diorama View                   |
|                   (Pannable / Pinch-Zoom)                   |
|                                                             |
|                                                             |
|                                                             |
|                                                             |
+-------------------------------------------------------------+
| Contextual Drawer (Tapped Hero, Building, or Monster)       |
|                                                             |
| +---------------------------------------------------------+ |
| | [Icon] Hero: Gerald the Bold (Lv.3 Squire)    [HP: 85%] | |
| | Status: Fighting Thorn Goblin (Wilds Camp 2)            | |
| | Gear: Bronze Sword (+4 ATK), Bronze Buckler (+25 HP)    | |
| | Bag: 42g | Skills: Aegis Aura | Trait: Overconfident    | |
| +---------------------------------------------------------+ |
+-------------------------------------------------------------+ (Screen Bottom)
```

1. **Top HUD Bar:** Fixed overlay anchored to top safe area.  
   * Treasury Gold Counter (displays current town gold balance).  
   * Active / Recovering Hero metrics counter.  
   * Time Scale Multiplier controls: `[Pause]`, `[1x]`, `[2x]`.  
2. **Bottom Contextual Drawer:** Slides upward when any game entity is tapped:  
   * **Building View:** Shows building name, current upgrade tier, micro-upgrade action button with current stat, next tier stat, and gold cost. Guild halls also show skill research action buttons.  
   * **Hero View:** Shows portrait icon, name, class, cosmetic trait badge, Level/XP progress bar, HP/MP bars, bag gold balance, equipped weapon/armor names, learned skills, and current FSM state.  
   * **Monster View:** Shows creature title, current HP / Max HP bar, ATK/DEF stats, and a `"Place Bounty Flag (25g)"` action button.

# **8\. Verification & Acceptance Criteria for Antigravity**

## **8.1 Automated Headless Unit Tests (`test/domain/`)**

All tests run via standard `flutter test` without graphic device dependencies:

```
// test/domain/economy_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/simulation_engine.dart';

void main() {
  test('Simulate 10-Minute Economy Run: Verify progression and zero deadlocks', () {
    final engine = SimulationEngine.createDefault();
    const double dt = 0.1;
    const int totalSteps = (10 * 60) ~/ dt; // 6000 ticks

    for (int i = 0; i < totalSteps; i++) {
      engine.tick(dt);
      // Validate gold balances never turn negative
      expect(engine.treasuryGold >= 0, isTrue);
      for (final hero in engine.heroes) {
        expect(hero.pocketGold >= 0, isTrue);
        expect(hero.currentHp >= 0, isTrue);
      }
    }

    // After 10 minutes, heroes must have earned gold and leveled up
    expect(engine.heroes.any((h) => h.level > 1), isTrue);
    expect(engine.treasuryGold > 250, isTrue); // Town gathered sales taxes
  });
}
```

```
// test/domain/combat_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/models.dart';
import 'package:herding_heroes/domain/combat_system.dart';

void main() {
  test('Tactical Combat: Apprentice kites and casts Frost Nova', () {
    final apprentice = HeroEntity.createApprentice(level: 4)..learnSkill(SkillCatalog.frostNova);
    final wolf = MonsterEntity.createTimberWolf();

    // Apprentice positioned at 50px (inside 72px kite threshold)
    apprentice.position = Vector2(0, 0);
    wolf.position = Vector2(50, 0);

    final action = CombatSystem.evaluateHeroAction(apprentice, [wolf], 0.1);
    expect(action.type, equals(CombatActionType.kiteBackward));

    // Force distance to 120px and test Frost Nova trigger
    wolf.position = Vector2(120, 0);
    final castAction = CombatSystem.evaluateHeroAction(apprentice, [wolf], 0.1);
    expect(castAction.type, equals(CombatActionType.castSkill));
    expect(castAction.skillId, equals('frost_nova'));
  });
}
```

```
// test/domain/rescue_cart_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:herding_heroes/domain/simulation_engine.dart';
import 'package:herding_heroes/domain/models.dart';

void main() {
  test('Rescue Cart Loop: Dispatches, collects downed hero, and finishes recovery', () {
    final engine = SimulationEngine.createDefault();
    final squire = engine.heroes.firstWhere((h) => h.role == HeroRole.squire);
    
    // Force Squire to 0 HP
    squire.applyDamage(9999);
    expect(squire.state, equals(HeroState.knockedOut));

    // Tick engine until cart travels to hero and brings them back to Inn
    bool reachedResting = false;
    for (int i = 0; i < 600; i++) { // 60 simulated seconds
      engine.tick(0.1);
      if (squire.state == HeroState.restAtInn) {
        reachedResting = true;
        break;
      }
    }

    expect(reachedResting, isTrue);
    expect(squire.currentHp, greaterThan(0));
  });
}
```

## **8.2 Interactive Smoke Test Checklist**

When launched via Antigravity, the prototype satisfies all points below:

* The app compiles with zero warnings or analyzer errors under strict typing flags.  
* Portrait screen launches locked at a 9:16 aspect layout.  
* Pannable canvas starts focused on the South Town Gate, smoothly scrolling across town interiors and perimeter camps without stutter.  
* Squires move into melee attack range against Slimes and Goblins, triggering hit flashes, white damage text, and blade arcs.  
* Apprentices maintain standoff distance, stepping back if enemies approach within 72 units, and casting Fireball or Frost Nova.  
* Monster defeats produce radial coin particles and drop loot into hero inventory bags.  
* Heroes pathfind back into town, visit the Apothecary to restock potions, visit the Smithy to buy upgraded armor, and deposit a 25% cut of their spent gold into the Treasury.  
* Tapping a building, hero, or monster opens the Contextual Drawer with live-updating statistics.  
* Reinvesting Treasury gold into building micro-upgrades immediately scales building levels, applies stat improvements, and deducts the appropriate gold amount.

