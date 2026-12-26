# **Game Design Document: Cozy Indirect-Control Kingdom Sim**

## **A Mobile-First Autonomous Hero RPG & Town Management Framework**

# **1\. Document Overview**

This Game Design Document specifies the complete design architecture, systems interactions, progression curves, and presentation guidelines for a cozy, mobile-first indirect-control fantasy kingdom simulator. It serves as the primary systems blueprint for designers, content creators, and engineers.

| Parameter | Specification | Notes |
| :---- | :---- | :---- |
| **Project Title** | Herding Heroes (Package / Repo: herding\_heroes) | Game Design Document: Cozy Indirect-Control Kingdom Sim |
| **Genre** | Cozy Indirect-Control Sim / Autonomous Hero RPG | High focus on environmental influence over direct commands |
| **Target Platform** | iOS / Android (Mobile-First) \+ Desktop (macOS / Windows / Linux) | Native portrait (9:16) mode with one-handed thumb interaction zone; desktop builds render in a framed 9:16 portrait viewport with mouse drag-pan and scroll-wheel zoom for rapid testing and playtesting |
| **Key Inspirations** | *Majesty: The Fantasy Kingdom Sim*, *Lessaria*, *Dungeon Village 2* | Indirect agency meets Japanese sim-rpg cozy aesthetics |
| **Business Model** | Premium Upfront (\$4.99 \- \$7.99) or Free Starter Town with One-Time Full Game Unlock | Zero energy bars, zero gacha/lootboxes, zero predatory timers |
| **Technical Stack & Engine** | Flutter (Impeller) \+ Flame (1.38+) \+ Provider \+ Pure Dart Simulation | 100% code-first 2D cutout/SVG/GLSL pipeline; pure Dart domain layer decoupled from rendering for headless unit testing and AI-assisted development (see companion v0.1 Prototype Specification) |

# **2\. High Concept & Core Design Pillars**

## **2.1 Elevator Pitch**

Build and nurture a self-sustaining fantasy adventure town from a muddy frontier outpost into a bustling 5-Star Royal Capital. Watch eccentric chibi heroes autonomously patrol the wilds, haggle at your shops, learn flashy Guild Hall spells, build personal cottages, and evolve into legendary classes—all accompanied by lighthearted, tongue-in-cheek humor and a strict zero-permadeath rule.

## **2.2 Visual Style & Tone**

* **Aesthetic:** Crisp 2D illustrated and vector cutout chibi art with bold ink outlines, exaggerated weapon and hat silhouettes, modular paper-doll character layering (Base Body, Class Headgear, Held Weapon), and engine-rendered aura rings and spell shaders.  
* **Camera & Viewport:** Continuous pannable diorama portrait viewport, allowing players to smoothly scroll from the central walled town outward into the surrounding wilds.  
* **Humor & Expression:** Lighthearted fantasy tropes, comedic bark bubbles, animated slapstick retreats upon knockout, and expressive chibi reactions.  
* **Asset & Animation Approach:** Characters, buildings, and gear are produced as high-DPI static 2D cutouts and scalable SVGs, animated via engine-agnostic procedural tweens (squash-and-stretch hops, weapon swing arcs, and shader outlines) so new gear tiers and class evolutions swap cleanly without frame-by-frame sprite sheets.

## **2.3 The Five Core Pillars**

* **Pillar 1: Nudge, Never Micromanage:** The player acts as town planner, sovereign, and shopkeeper—never commanding individual hero pathfinding or targeting. Heroes respond to organic needs, shop pricing, guild unlocks, and optional bounties.  
* **Pillar 2: Cozy Safety Net:** Permadeath is nonexistent. Defeated heroes wave a white surrender flag, get scooped up by a dedicated, invulnerable Inn Rescue Cart, and rest up in bed with a steaming mug of cocoa.  
* **Pillar 3: Persistent Hero Attachment & Visual Growth:** Heroes possess randomized names, visual accessories, and distinct cosmetic personality barks. Watching a ragged recruit grow into a master Paladin residing in a customized cottage drives emotional retention.  
* **Pillar 4: Dual-Track Progression:** Combines low-friction, granular micro-upgrades (yielding steady percentage improvements) with milestone-driven tier blueprints that demand town planning and structural requirements.  
* **Pillar 5: Living Terrarium Pacing:** The active world operates like a cozy fishbowl with speed controls. To respect player attention and prevent anxiety, active simulation pauses when offline, replacing lost time with a stacked "Well-Rested" boost and accumulated rent on return.

# **3\. Core Gameplay Loops & Pacing**

## **3.1 The Three-Tier Loop Hierarchy**

* **Micro-Loop (30–60 Seconds):**  
  * Heroes awaken at the Inn, browse local shops, restock consumables, and purchase upgraded gear.  
  * Heroes march autonomously into the Perimeter Wilds, engage level-appropriate monsters, and acquire loot.  
  * Heroes return to town to spend their gold. The player reinvests treasury tax into infinite micro-upgrades or saves toward blueprint thresholds.  
* **Meso-Loop (10–20 Minutes):**  
  * Player achieves Star Charter milestones, expanding the physical town boundaries.  
  * High-loyalty heroes clear lots to build custom cottages, paying residential tribute.  
  * Players research high-tier skill tomes and set class evolution pathways for Level 10 and Level 20 heroes.  
  * Player initiates prepared Set-Piece Dungeon raids to secure rare crafting blueprints and regional trophies.  
* **Macro-Loop (Multi-Hour / Multi-Day Run):**  
  * Grow the settlement to a 5-Star Royal Charter, construct meta-structures, and topple the Regional Apex Threat.  
  * Dive into optional high-difficulty Abyssal Dungeons to farm Crown Seals.  
  * Found a New Charter via the Pioneer Caravan across infinite prestige ranks, advancing automatically to the next rotating visual biome theme with carrying forward veteran champions and prestige perks.

## **3.2 Time & Simulation Philosophy**

* **Active Terrarium Simulation:** Combat pathfinding, shopping, and wild spawns execute exclusively while the application is active or minimized in short memory suspend.  
* **Offline Catch-Up Engine:**  
  * **Overnight Housing Tribute:** Accumulates residential rent and basic tavern lodging fees up to an 8-hour cap.  
  * **Well-Rested Multiplier:** When returning from an absence greater than 30 minutes, heroes receive a temporary Well-Rested aura granting \+25% XP and \+25% Gold dropped for the next 10 active minutes.  
* **Persistence & Cloud Sync:** See [Section 12: Persistence, Offline Resume & Cloud Sync Architecture](#12-persistence-offline-resume--cloud-sync-architecture) for the local-first save format, cross-launch offline catch-up integration, and optional Supabase cloud sync design.

# **4\. Hero Systems: Autonomy, Growth, Classes & Skills**

## **4.1 Autonomous Daily Schedule State Machine**

Heroes run a non-interruptible utility-based daily schedule state machine:

```
[Wake at Inn/Cottage] -> [Assess Equipment & Potions] -> [Shop Phase]
       ^                                                      |
       |                                                      v
[Recovery Sleep] <- [Loot & Return] <- [Patrol & Hunt] <- [Train at Guild]
```

* **Rest/Recover:** Idle in bed at the Inn (or Personal Cottage/Manor) until HP/MP replenish. If knocked out, the hero takes a level-scaled recovery nap (10 seconds at Level 1 up to a 5-minute / 300-second base cap at Level 30+, running on simulation speed). Recovery speed is boosted town-wide by the Inn's Cozy Beds micro-upgrade and stacks with Personal Cottage (+15%) and Two-Story Manor (+30%) bonuses.  
* **Shop Phase:** Evaluate equipped weapon, armor, and potion count. If personal gold exceeds shop prices and level requirements are met, queue at the shop counter.  
* **Train Phase:** If unlearned Guild Hall skills are unlocked and affordable, travel to the Guild Hall to purchase and learn the technique.  
* **Patrol & Hunt:** March to concentric perimeter wild rings that match current hero level. Engage roaming monsters on sight.  
* **Loot & Return:** Upon bag fullness or low HP (under 25%), disengage, path back to town gates, and deposit taxes at the Treasury via shop purchases.

## **4.2 Cosmetic Personality Traits & Floating Barks**

Traits alter only speech-bubble visual flavor and idle animations. Combat balance remains clean and predictable across classes.

| Trait Name | Ambient Bark Trigger | Example Bark Line | Cosmetic Idle Animation |
| :---- | :---- | :---- | :---- |
| **Penny-Pincher** | Browsing the Weapon Smithy | *"Is this iron broadsword really worth 200g?\!"* | Counts small coin pouch |
| **Drama Queen** | Falling below 50% HP | *"A scratch\! Woe is me, my armor is tarnished\!"* | Faints backward comically |
| **Overconfident** | Entering high-level hunting ring | *"Step aside rookies, a true legend has arrived."* | Flexes with sparkly VFX |
| **Foodie** | Exiting the Tavern | *"The goblin-stew had surprisingly delicate notes."* | Chews oversized drumstick |

## **4.3 Multi-Tier Class Evolution Tree**

Heroes begin as one of four basic archetypes, selecting a Tier-2 specialization at Level 10 and a Tier-3 capstone at Level 20\.

| Tier 1 (Level 1\) | Tier 2 Specialization (Level 10\) | Tier 3 Capstone Evolution (Level 20\) | Primary Combat Role |
| :---- | :---- | :---- | :---- |
| **Squire** | **Paladin** | Templar Vanguard | Defensive Tank / Aura Buffer |
|  | **Berserker** | Juggernaut Marauder | Melee DPS / Cleave Specialist |
| **Scout** | **Sharpshooter** | Hawkeye Ranger | Single-Target Ranged Physical |
|  | **Treasure Hunter** | Shadow Assassin | Crit Striker / Bonus Gold Scavenger |
| **Apprentice** | **Archmage** | Elementalist Sovereign | AoE Burst Magic / Debuffer |
|  | **Spellblade** | Arcane Knight | Hybrid Melee / Barrier Striker |
| **Acolyte** | **High Cleric** | Saint of Dawn | Direct Healer / Cleanse Supporter |
|  | **Battle Monk** | Divine Brawler | Melee Off-Healer / Disrupter |

## **4.4 Career Goal Selection & Promotion Flow**

* **Player-Assigned Career Goals:** Players tap any Level 10 or 20 hero to inspect their progression tree. Unmet building requirements appear greyed out with specific blueprints noted.  
* **Gold-Funded Promotion Crests:** Once selected by the player, the hero saves their personal loot earnings. When the gold threshold is reached, they visit the class building to purchase their promotion crest, prompting a town fanfare animation.

## **4.5 Guild Hall Skill Progression & Combat Execution**

* **Clean Proximity Targeting:** Combat uses clean proximity targeting where roaming monsters engage the closest hero, allowing frontline Warriors and Paladins to naturally absorb hits without complex threat or aggro tables.  
* **Researching Skill Tomes:** The sovereign purchases skill blueprints inside class-specific Guild Halls using Town Treasury gold once Charter Star Rank requirements are met.  
* **Hero Learning:** Eligible heroes spend their personal hunting loot to acquire unlocked skills at their class guild.  
* **Combat Execution (Full Arsenal Rotation):** Heroes maintain an autonomous skill rotation based on internal cooldowns, executing priorities dynamically (e.g., Acolyte casts Sunbeam Heal when ally HP is under 50%; Warrior casts Aegis Aura when engaging elite packs).  
* **Prestige Skill Retention:** Heroes carried over through the Pioneer Caravan retain all previously learned Guild Hall skills at Level 1, entering the new settlement as seasoned prodigies.

| Starter Guild Hall | Base Class | Infinite Micro-Upgrade | Charter-Gated Skill Tomes |
| :---- | :---- | :---- | :---- |
| **Warrior's Hall** | Squire | **Shield Drills:** \+0.5% Warrior armor & skill damage | **1-Star:** Aegis Aura (Lv. 3, glowing blue shield bubble) **2-Star:** Whirlwind Cleave (Lv. 8, spinning AoE slash) **4-Star:** Bulwark Stance (Lv. 15, heavy damage-reduction shield reflecting damage) |
| **Scout's Lodge** | Scout | **Fletching Bench:** \+0.5% Scout crit & skill damage | **1-Star:** Piercing Volley (Lv. 3, glowing arrow piercing frontline mobs) **2-Star:** Evasive Roll (Lv. 8, dashes backward with brief dodge/damage reduction) **4-Star:** Marked Target (Lv. 15, crosshair debuff increasing boss damage taken) |
| **Mage's Tower** | Apprentice | **Mana Condenser:** \+0.5% spell damage | **1-Star:** Fireball (Lv. 3, exploding AoE fireball) **2-Star:** Frost Nova (Lv. 8, expanding ice ring freezing nearby mobs) **4-Star:** Chain Lightning (Lv. 15, arcs across up to 4 enemies) |
| **Acolyte's Chapel** | Acolyte | **Sacred Incense:** \+0.5% healing & buff potency | **1-Star:** Sunbeam Heal (Lv. 3, golden beam healing lowest-HP ally) **2-Star:** Blessing of Haste (Lv. 8, winged-boot sparkles boosting party speed) **4-Star:** Sanctuary Ward (Lv. 15, party-wide damage reduction aura) |

## **4.6 Knockout, Inn Rescue Cart & Recovery Loop**

* **Perimeter Wilds Knockout:** When a hero reaches 0 HP, they drop into a dizzy knockout pose, pop a white surrender flag with a dramatic bark, and roaming monsters immediately disengage and return to their patrol zone.  
* **Invulnerable Inn Rescue Cart:** The Inn immediately dispatches a non-combatant Rescue Cart that rolls straight to the downed hero. Monsters ignore the cart so it cannot be attacked, delayed, or destroyed, and active heroes never interrupt their own routines or risk chain-knockouts trying to perform rescues.  
* **Drop-Off & Recovery Nap:** The cart delivers the hero to the Inn & Cozy Tavern (or directly to their Personal Cottage/Manor if they own one). Base knockout nap duration scales linearly with hero level (10 seconds at Level 1 up to a 300-second / 5-minute cap at Level 30+, ticking at 1x/2x simulation speed) so losing a high-level veteran carries meaningful downtime without permadeath. The Inn's Cozy Beds micro-upgrade (+0.5% recovery speed per level) applies globally to both the Inn and all Personal Cottages and Manors, stacking additively with the Cottage (+15%) and Two-Story Manor (+30%) recovery speed bonuses so owning a home is always strictly faster than sleeping at the Inn. Upon waking, the hero pays a modest 'Hot Cocoa & Bandages' recovery fee from their pocket gold into the Town Treasury (waived on the house if the hero has 0 gold so progression cannot stall).  
* **Set-Piece Dungeon Knockouts:** If individual heroes hit 0 HP during a dungeon room, they stay downed until the room is cleared; surviving Acolyte/Cleric allies revive them at 25% HP between rooms (otherwise they safely sit out remaining rooms). If the entire raiding party is knocked out simultaneously, the expedition fails without awarding Boss Shards and the Inn Rescue Cart hauls the whole squad back to town.

## **4.7 Combat AI Roles & Autonomous Engagement Rules**

While cosmetic personality traits never alter combat behavior, every class in the multi-tier evolution tree maps cleanly to one of four Combat AI Roles. This keeps autonomous combat readable, balanced, and predictable across all three evolution tiers.

| Combat AI Role | Assigned Classes (Tiers 1–3) | Tactical Positioning & Engagement Rule |
| :---- | :---- | :---- |
| **Frontline Vanguard** *(Tank / Anchor)* | Squire (T1), Paladin (T2), Templar Vanguard (T3), Spellblade (T2), Arcane Knight (T3) | Closes straight to melee range (0-1 tile) and intercepts incoming enemies via proximity targeting. |
| **Melee Bruiser** *(Close-Range DPS)* | Berserker (T2), Juggernaut Marauder (T3), Treasure Hunter (T2), Shadow Assassin (T3), Battle Monk (T2), Divine Brawler (T3) | Closes to melee range (0-1 tile), flanking targets once a Vanguard engages or darting in for burst combos. |
| **Backline Striker** *(Ranged DPS)* | Scout (T1), Sharpshooter (T2), Hawkeye Ranger (T3), Apprentice (T1), Archmage (T2), Elementalist Sovereign (T3) | Maintains 3-5 tiles of standoff distance; steps back or uses mobility/control skills (such as Evasive Roll or Frost Nova) if an enemy closes within 1.5 tiles. |
| **Backline Support** *(Healer / Buffer)* | Acolyte (T1), High Cleric (T2), Saint of Dawn (T3) | Trails 3-4 tiles behind allied fighters, prioritizing line-of-sight to injured allies and avoiding solo hunts whenever allies are available. |

The following behavioral matrix specifies level tolerance thresholds, disengagement rules, and preparation routines for each role:

| Combat AI Role | Target Level Tolerance (Solo vs. Grouped) | Flee & Retreat Thresholds (Perimeter Wilds)\* | Town Routine Appetite (Shopping / Training / Hunting) |
| :---- | :---- | :---- | :---- |
| **Frontline Vanguard** | Engages monsters up to \+2 levels above hero level solo, or up to \+4 levels with at least 1 nearby ally. | Uses potion below 40% HP; flees toward town gates below 20% HP with 0 potions. | High defensive prep (prioritizes armor/shield upgrades and potions first) followed by high combat stamina (hunts until bags are 100% full or HP drops to flee threshold). |
| **Melee Bruiser** | Engages monsters up to \+1 level solo, or up to \+3 levels when paired with a Vanguard or Support. | Uses potion below 45% HP; flees toward town gates below 25% HP with 0 potions. | High offensive prep (prioritizes weapon upgrades and damage skills over armor) with greedy loot appetite (pushes for maximum gold drops before returning). |
| **Backline Striker** | Engages monsters at \+0 levels (equal or lower) solo, or up to \+3 levels when a Frontline Vanguard is within aggro range. | Uses potion below 50% HP; flees below 30% HP (or below 40% HP if an enemy closes to melee range with no tank nearby). | Cautious prep (always buys at least 1-2 healing potions before leaving town; prioritizes weapon/spell power upgrades and trails departing Vanguards). |
| **Backline Support** | Never seeks solo hunts; attaches to a departing Vanguard/Bruiser at the town gate to form organic 2-to-3 hero squads, and only attacks monsters at \-2 levels or lower if caught alone. | Uses self-heal below 60% HP; flees below 35% HP or immediately if their escorting frontline ally is knocked out. | Guild & buff priority (checks Guild Hall for healing/buff tomes and Inn/Bakery buffs first, then immediately shadows the next departing fighter). |

*\*Note: Inside Set-Piece Dungeons, heroes do not flee out of the dungeon mid-fight—they fight until the room clears or rely on inter-room Acolyte/Cleric revives.*

## **4.8 Inn Tavern Recruitment Board, Hero Rarity & Roster Management**

Rather than silently auto-spawning heroes on a timer, roster growth is player-driven through the **Inn Visitor Board** inside the Inn & Cozy Tavern. This turns every open population slot into a meaningful decision, builds early emotional attachment (Pillar 3), and pairs naturally with the Pioneer Caravan macro-loop.

* **Starting Roster & Soft-Lock Safety:**
  * A fresh **1-Star Frontier Camp** (`populationCap: 4`) starts with **2 guaranteed Level 1 starters** (`1 Squire`, `1 Apprentice`), **2 open hiring slots**, **3 initial visitors** already waiting at the Inn, and enough starting Treasury gold to hire immediately. This guarantees the town begins generating gold and XP right away while giving the player two immediate roster choices.
  * On Prestige (**Founding a New Charter**), migrated Pioneer Caravan veterans fill the first 2–5 slots (retaining their **rarity**, evolved class, learned Guild Hall skills, and Pioneer Stars), and remaining slots open for Tavern recruitment. If fewer than 2 Pioneers exist, the roster is padded with Level 1 starters so at least 2 active heroes are always present at run start.
* **Inn Visitor Board (Rotating Cozy Applicants):**
  * Shows **3 prospective visitors** at once (expandable to 4 via future Inn or Skill Tree upgrades), naturally rotating every **45–60 seconds** of active simulation time.
  * Each applicant card displays their generated name (plus heroic epithet for Rare+), Tier-1 class, portrait, cosmetic personality trait, Rarity tier badge, starting level (`Lv. 1`, or `Lv. 5` at 3-Star Charter with the **Guild Training Yard** built), and Treasury gold hiring fee.
* **Tier-1 Recruitment Only:**
  * The Tavern Board exclusively recruits **Tier-1 base classes** (`Squire`, `Apprentice`, `Scout`, `Acolyte`, plus any future Tier-1 base archetypes unlocked in the Radial Royal Guild Skill Tree).
  * Tier-2 and Tier-3 specializations are **never** hired directly—leveling a recruit to Level 10/20 and guiding their promotion through Specialization Halls remains a deliberate, rewarding milestone.
* **Guild Hall Pool Gating:**
  * Visitors roll exclusively from Tier-1 classes whose corresponding **Guild Hall** is constructed in town (`Warrior's Hall`, `Mage's Tower`, `Scout's Lodge`, `Acolyte's Chapel`, and any future Tier-1 halls).
  * Build order directly shapes the visitor pool (e.g., building only `Warrior's Hall` and `Acolyte's Chapel` early biases arrivals toward tanks and healers). When 3 or more Tier-1 Guild Halls are built, duplicate classes are avoided within the same visitor batch whenever possible.
* **Manual Refresh, Tavern Buzz Pity, Pin / Reserve Room & Cozy Retirement:**
  * **Refresh Tavern:** Optional Treasury gold button (gold-only, zero token clutter) to replace all unpinned visitors immediately. Under the planned `v0.7` rebalance, base refresh cost scales with **Town Charter Star Rank** (`1★: 25g`, `2★: 75g`, `3★: 250g`, `4★: 800g`, `5★: 2,500g`) and escalates `1.5x` per manual refresh within a rotation window, resetting to its base cost on the next natural 45–60s rotation.
  * **Tavern Buzz Pity Meter *(Planned `v0.7`)*:** Each consecutive manual refresh without rolling the Charter's featured rarity advances a visible **`0 / 10` Tavern Buzz** meter. On the **10th manual refresh**, 1 unpinned visitor slot is guaranteed to roll at least that Charter's featured tier (**`1★`:** Rare+, **`2★–3★`:** Epic+, **`4★–5★`:** Legendary+). Rolling the featured tier naturally or via pity resets the meter to `0`. **Mythic** unique heroes stay outside the short pity loop.
  * **Pin / Reserve Room:** Players may lock **1 visitor** at the Inn so they remain pinned across natural and manual refreshes while saving Treasury gold or promoting the Town Charter.
  * **Cozy Retirement (*"Retire to Countryside"*):** Any existing hero can be gracefully dismissed from the Hero inspection sheet with a happy farewell bark, immediately freeing their population slot and vacating their Cottage/Manor back to an unowned lot. Retirement is disabled if it would leave fewer than 1 hero in town or while the hero is actively inside a Set-Piece Dungeon raid.
* **Hero Rarity (In-Game Renown Tiers — Zero Monetized Gacha):**
  * Visitors roll an in-game renown tier recruited solely with **Town Treasury Gold** (zero real-money currency, lootboxes, or energy timers).
  * Rarity grants tight, balanced stat and economy bonuses tuned to complement **Pioneer Stars** so a roster of Commons can still clear 5-Star content while a Rare/Epic/Legendary/Mythic feels exciting and becomes a prime Pioneer Caravan candidate.

| Rarity / Renown | Stat Bonus (HP/MP/ATK/DEF) | Cozy Flavor & Quirk Bonus | Hiring Cost Multiplier *(Planned `v0.7`)* | Visual Presentation |
| :---- | :---- | :---- | :---- | :---- |
| **Common** | Baseline (`1.00x`, \+0%) | None | `1.0x` | Standard bronze frame |
| **Rare** | `+8%` (`1.08x`) | \+5% XP gain | `1.6x` | Sapphire border \+ title |
| **Epic** | `+16%` (`1.16x`) | \+10% XP & \+10% cottage rent | `3.0x` *(v0.6: `2.8x`)* | Amethyst border \+ subtle sparkle |
| **Legendary** | `+25%` (`1.25x`) | \+15% XP, \+15% cottage rent, \+1 bonus starting level & **1 rolled Heroic Quirk** *(v0.7)* | `5.5x` *(v0.6: `4.5x`)* | Gold crest \+ heroic epithet |
| **Mythic** *(Planned `v0.7`)* | `+30%` (`1.30x`) | \+20% XP, \+20% cottage rent, \+1 bonus starting level & **1 bespoke Signature Quirk** | `9.0x` | Prismatic crest, unique flourish & aura |

* **Heroic Quirks *(Planned `v0.7`)*:** Every **Legendary** recruit rolls **1 positive cozy Quirk** from a shared 8-quirk pool (*Big Tipper*, *Boss Slayer*, *Homebody*, *Fast Sleeper*, *Pack Leader*, *Lucky Scavenger*, *Sweet Tooth*, *Stalwart*). Quirks drive horizontal chase and Pioneer curation without locking players into rigid builds.
* **Mythic Unique Heroes *(Planned `v0.7`)*:** A handcrafted cast of **8 named Tier-1 legends** (`2` Squires, `2` Apprentices, `2` Scouts, `2` Acolytes) that evolve down either Tier-2/Tier-3 branch just like standard recruits.
  * **Strict Uniqueness:** Once recruited onto the active roster or carried in the Pioneer Caravan, a Mythic is removed from the Tavern pool so duplicates can never exist; retiring a Mythic returns them to the pool.
  * **Identity & Protection:** Each Mythic features a custom visual flourish/aura, unique comedic bark lines, a bespoke Signature Quirk, and an **accidental-refresh confirmation prompt** whenever an unpinned Mythic is waiting on the Tavern Board.
* **Charter-Scaled Visitor Rarity Odds *(Planned `v0.7` Target Rates)*:** Higher Town Charter Star Ranks raise town renown, gradually attracting Epics, Legendaries, and ultra-rare Mythics *(current `v0.6` live build omits Mythic and uses slightly looser `2★–5★` Legendary odds of `0.5% / 2% / 5% / 9%`)*:

| Charter Rank | Common | Rare | Epic | Legendary | Mythic *(v0.7)* |
| :---- | :---- | :---- | :---- | :---- | :---- |
| **1-Star (Frontier Camp)** | 89.0% | 10.0% | 1.0% | 0.0% | 0.0% |
| **2-Star (Settled Village)** | 78.5% | 17.5% | 3.75% | 0.25% | 0.0% |
| **3-Star (Bustling Town)** | 66.15% | 24.0% | 9.0% | 0.75% | 0.10% |
| **4-Star (Trade Hub)** | 54.75% | 29.0% | 14.0% | 2.0% | 0.25% |
| **5-Star (Royal Charter)** | 43.5% | 33.0% | 19.0% | 4.0% | 0.50% |

* **UI Integration:**
  * Recruitment lives inside the **Inn & Cozy Tavern** drawer (*"Tavern Visitors"* section) and via a **"Recruit (X Open)"** action at the top of the **Hero Roster** drawer, keeping the 5-button `BottomActionDock` uncluttered.
  * The top HUD `Heroes` counter displays a subtle colored readiness dot whenever open population slots have an affordable visitor waiting (tinted to match the highest waiting Rare / Epic / Legendary / Mythic tier).

## **4.9 Hero Weapon & Armor Mastery** *(Planned `v0.8`)*

To deliver the thrill of upgrading hero gear quality **without** breaking the Smithy closed-loop economy on Prestige resets, gear quality is tracked per hero as permanent **Weapon Mastery** and **Armor Mastery** ranks (`Rank 0` → `Rank 5`).

* **Preserves the Closed-Loop Economy:** Pioneers still arrive in a new Charter with empty equipment slots and buy Bronze → Iron → Steel → Mithril gear from the Smithy (keeping town sales tax active). Their Mastery rank persists permanently on Pioneer Caravan heroes and scales *whatever* weapon or armor they currently hold by a percentage multiplier.
* **Starlight Polish Upgrades (Hybrid Application Model):** Defeating rare **Golden Wilds Sightings** (Section 7.1) awards both immediate combat/gold celebration and account-persistent **Starlight Polish**, which the player spends intentionally on any hero's sheet to raise their **Weapon Mastery** or **Armor Mastery** by `+1` rank.
* **Modular Paper-Doll Visuals:** Each Mastery rank tints and enhances the hero's modular `Weapon` or `Headgear`/armor cutout layer via existing GLSL shader pipelines so veteran champions visually stand out on the diorama.

| Mastery Rank | Title | Equipped Weapon ATK / Armor DEF Bonus | Starlight Polish Cost (Next Step) | Paper-Doll Visual Tint / Effect |
| :---- | :---- | :---- | :---- | :---- |
| **Rank 0** | Standard | `+0%` | `1` Polish (→ Rank 1) | Default cutout |
| **Rank 1** | Fine | `+6%` | `2` Polish (→ Rank 2) | Silver sheen |
| **Rank 2** | Tempered | `+12%` | `4` Polish (→ Rank 3) | Sapphire glint |
| **Rank 3** | Masterwork | `+20%` | `7` Polish (→ Rank 4) | Amethyst shimmer |
| **Rank 4** | Relic-Forged | `+30%` | `12` Polish (→ Rank 5) | Solar gold gleam |
| **Rank 5** | Mythic-Forged | `+42%` | Max Rank | Prismatic radiant aura |

## **4.10 Cozy Adventuring Parties** *(v1.2)*

Players may optionally group heroes into up to **4 named squads** (`Crimson Wolves`, `Sapphire Owls`, `Emerald Stags`, `Amber Shields`, max `4` heroes each) via the **Town Heroes** Roster (`All Heroes | Parties` tabs) or each hero's inline Squad selector while preserving 100% indirect control:

* **Shared Target Anchor:** Squadmates prefer joining a living partner's active wild camp/target rather than scattering across the Perimeter Wilds, with zero crowding penalty against their own party.
* **Timeout-Capped Gate Rally:** When a hero is ready to depart town and no squadmate is already outdoors, they wait near the gate for up to **`12.0s`** for ready squadmates (skipping knocked-out, napping, or dungeon-bound allies) before marching out regardless so deadlocks are impossible.
* **Pace-Matching March & Synced Town Return:** While marching outside combat, faster squadmates throttle to `35%` speed whenever `> 95px` ahead of trailing squadmates so the pack walks together. When one hero heads home with a full bag, nearby squadmates (`<= 240px`) whose bags are already `>= 55%` full return together.
* **Party-First Anchoring & Synergy:** `BacklineSupport` (`95px` leash) and `BacklineStriker` prioritize anchoring behind **their own party's** Vanguard/Bruiser first. Fighting within `180px` of at least one living squadmate grants **`+5%` Defense** and **`+5%` kill XP**. Squadmates wear a matching colored crest ring and pip under their feet on the diorama, and `partyId` persists across saves (`schemaVersion: 8`).

# **5\. Town Management, Buildings & Closed-Loop Economy**

## **5.1 Closed-Loop Economic Model**

```
[Monsters / Wilds]
      │ (Yields Gold Drops)
      ▼
[Hero Personal Pouches]
      │
      ├───────────────────────┬───────────────────────┐
      │ (Shop Purchases)      │ (Training Fees)       │ (Tavern / Lodging)
      ▼                       ▼                       ▼
[Commercial Shops]      [Guild Halls]           [Inn & Tavern]
      │                       │                       │
      └───────────────────────┴───────────────────────┘
                              │
                              │ (Calculated Town Sales Tax % + Housing Tribute)
                              ▼
                     [Town Treasury Gold]
                              │
            ┌─────────────────┴─────────────────┐
            │                                   │
            ▼                                   ▼
[Infinite Micro-Upgrades]             [Major Tier Blueprints]
(+0.5% Speed, Potion Efficacy)        (Iron Forges, Tier-2 Class Halls)
```

## **5.2 Building Catalog & Upgrade Tracks**

Buildings are categorized by function and unlocked through starter placement, Town Charter ranks, or nodes in the Radial Royal Guild Skill Tree. Each structure supports an infinite micro-upgrade gold sink alongside zero to four Charter-gated major milestone unlocks.

| Building Name | Unlock Gate & Method | Footprint | Infinite Micro-Upgrade | Charter-Gated Major Unlocks |
| :---- | :---- | :---- | :---- | :---- |
| **Inn & Cozy Tavern** | 1-Star Charter (Starter) | 3x3 | **Cozy Beds:** \+0.5% HP/MP & knockout recovery speed (applies town-wide to Inn, Cottages, and Manors) | **2-Star:** Hearty Tavern Stew (temporary \+Max HP buffer) **4-Star:** Heroic Feasts (boosts XP earned on next hunt) |
| **Weapon & Armor Smithy** | 1-Star Charter (Starter) | 2x2 | **Master Anvil:** \+0.5% forging speed & shop profit cut | **1-Star:** Bronze Gear (Lv. 1+) **2-Star:** Iron Gear (Lv. 6+) **3-Star:** Steel Gear (Lv. 12+) **4-Star:** Mithril & Celestial Gear (Lv. 18+) |
| **Alchemy Apothecary** | 1-Star Charter (Starter) | 2x2 | **Potent Distilling:** \+0.5% potion healing & buff strength | **1-Star:** Minor Health Vials **2-Star:** Greater Potions & Antidotes **4-Star:** Heroic Elixirs (temporary \+Attack/Speed tonic) |
| **Starter Guild Halls** (Warrior, Scout, Mage, Acolyte) | 1-Star Charter (Starter) | 2x2 each | **Class Mastery Drills:** \+0.5% class combat & skill potency | **1-Star, 2-Star, 4-Star:** 3 Tier-1/Tier-2 skill tomes per guild hall (Lv. 3, Lv. 8, Lv. 15 requirements) |
| **Cozy Bakery** | 2-Star Charter | 2x2 | **Warm Ovens:** \+0.5% pastry gold profit & movement speed buff | **3-Star:** Honey-Glazed Sweetrolls (temporary movement & attack haste buff) |
| **Hero Residential Lots** | 2-Star Charter | 1x1 each | **Neighborhood Beautification:** \+0.5% cottage rent | **2-Star:** Personal Cottages grant \+15% knockout recovery speed stacked on top of Cozy Beds (cap scales **12** at 2★–3★ → **16** at 4★ → **20** at 5★). **4-Star:** Manor Upgrades (Lv. 15+ heroes double rent tribute & increase recovery bonus to \+30%) |
| **Enchanter's Workshop** *(v1.2)* | 3-Star Charter (No Skill Tree) | 2x2 | **Arcane Etching:** \+0.5% equipped Charm stats & gold bonus potency | **3-Star:** Lucky Clover Charm (Lv. 8), Ember Whetstone (Lv. 11) **4-Star:** Runic Wardstone (Lv. 14), Starlight Amulet (Lv. 18) |
| **Gate Watchtower** *(v1.2)* | 3-Star Charter (No Skill Tree) | 2x2 | **Watchfire Ballistas:** \+1.0% siege volley damage per level | Automated bolts every 2.5s vs. Frontier Siege bosses & `-35%` gate breach rate |
| **Bounty Hall** *(v1.2)* | 3-Star Charter (No Skill Tree) | 2x2 | **Guild Ledgers:** \+0.5% Wanted Contract gold payout per level | Posts 3 rotating **Wanted Contracts** awarding boosted Treasury Gold, Hero Pocket Gold stipends & Boss Shards (no Starlight Polish) |
| **Royal Festival Pavilion** *(v1.2)* | 4-Star Charter (No Skill Tree) | 3x3 | **Festival Lanterns:** \+0.5% Town Festival duration per level | Hosts timed **Heroic Feast** (`350g`, `+25%` XP / `+15%` Max HP), **Market Day** (`300g`, `+15%` sales tax / `0.5x` bag return), **Festival of Valor** (`1,200g + 5◆`, `+25%` ATK / `+15%` Speed), and **Starlight Lure** (`2,500g + 12◆`, `1h` CD, summons Golden Wilds sighting + `+20%` gold drops) |
| **Guild Training Yard** | Skill Tree \+ 2-Star Charter | 3x3 | **Combat Curriculum:** \+0.5% passive town-wide XP gain on all kills | **3-Star:** Bootcamp Orientation (newly hired recruits arrive at Level 5 instead of Level 1\) |
| **Grand Marketplace** | Skill Tree \+ 3-Star Charter | 4x4 | **Trade Tariffs:** \+0.5% passive Treasury gold per tick | **4-Star:** Traveling Merchant Caravan (periodic visit pays lump-sum tariff & triggers "Market Day" spending frenzy) |
| **Royal Tax Office** | Skill Tree \+ 4-Star Charter | 2x2 | **Creative Accounting:** \+0.5% sales tax efficiency & treasury interest | None (0 Major Unlocks) |
| **Class Specialization Halls** (8 Branches: Paladin, Berserker, Archery Range, Shadow Guild, Arcane Observatory, Runic Forge, Grand Cathedral, Monastery) | Skill Tree Node 1 \+ 3-Star Charter (Base); Skill Tree Node 2 \+ 4-Star Charter (Grandmaster Wing) | 3x3 each | **Specialist Training Drills:** \+0.5% specialization combat efficiency | **3-Star:** Base Hall unlock enables Level 10 Tier-2 class promotions & 1 Tier-2 ability tome. **4-Star:** Grandmaster Wing upgrade adds banners/towers to sprite and enables Level 20 Tier-3 capstone promotions & 1 ultimate ability tome. |

## **5.3 Organic Town Layout & Travel Flow**

Artificial building adjacency combo bonuses are omitted so players never feel constrained by rigid grid puzzles or wiki lookups. Instead, town planning is driven purely by visual charm, decorative props, and organic hero walking efficiency:

* **Walking Efficiency & Gate Proximity:** Placing high-frequency structures like the Alchemy Apothecary and Smithy near the town gates reduces hero commute times, allowing them to restock and return to hunting much faster.  
* **Aesthetic Freedom & Visual Charm:** Players can arrange districts freely around roads, parks, and decorative props that enhance overall town visual charm without penalties or rigid proximity requirements.  
* **Residential Clustering:** Grouping hero cottages in quiet outer neighborhoods creates picturesque suburban quarters while keeping commercial transit lanes clear for active questers.

## **5.4 Currencies, Sources & Sinks**

The economy operates across distinct personal, town-level, and account-wide currencies and milestone counters. Major Tier Blueprints (such as Iron or Steel weapons) and Guild Hall Skill Tomes are gated cleanly by Town Charter Star Rank plus Treasury Gold, whereas infinite micro-upgrades remain ungated so players always have an active gold sink.

| Currency / Counter | Scope & Persistence | Primary Sources | Primary Sinks & Utility |
| :---- | :---- | :---- | :---- |
| **Hero Pocket Gold** | Per-Hero (Resets on Prestige) | Defeating monsters in the Perimeter Wilds, looting chests in Set-Piece Dungeons, and receiving Dungeon Quest Call bonus incentives. | Permanent weapons and armor at Smithy, consumable potions at Alchemy Apothecary, learning Guild Hall abilities, Level 10/20 Promotion Crests, Inn lodging, and personal Hero Cottages. |
| **Town Treasury Gold** | Player/Town (Resets on Prestige) | Sales tax / shop cuts on hero purchases, periodic Hero Cottage rent/tributes, passive income from Grand Marketplace and Royal Tax Office, and accumulated overnight housing tribute. | Constructing new buildings, hiring Tavern visitors, refreshing the Inn Visitor Board, infinite shop/guild micro-upgrades, researching major tier blueprints and skill tomes, planting Priority Bounty flags, funding Dungeon incentives, and paying the gold portion of Town Charter promotions. |
| **Boss Shards** | Player/Town (Resets on Prestige) | Defeating Set-Piece Dungeon bosses (primary source) and rare drops from late-tier Perimeter elites. | Spent alongside Treasury Gold to manually promote the Town Charter Rank (2-Star through 5-Star) once star prerequisites are met. |
| **Crown Seals** | Account-Wide (Persists Forever) | Awarded upon reaching 5-Star Royal Charter and defeating the Regional Apex Threat, scaled by Hero Cottages built, Town Valuation milestones, and post-boss Abyssal Dungeons cleared. | Spent in the Radial Royal Guild Skill Tree for permanent stat bonuses, extra Pioneer Caravan slots, and specialized building blueprints. |
| **Pioneer Stars** | Per-Hero Non-Spendable Rank (Persists Forever, Hard-Capped at 5 Stars) | Earned (+1 Star per migration, up to 5 Stars max) whenever a hero is chosen for the Pioneer Caravan. | Grants \+3% base stats, \+5% XP gain, and \+5% bonus periodic cottage rent/tribute per star (capping at \+15% base stats, \+25% XP gain, and \+25% bonus cottage rent at 5 Stars). |
| **Starlight Polish** *(Planned `v0.8`)* | Account-Wide (Persists Forever) | Defeating rare **Golden Wilds Sightings** (`Golden Slime`, `Gilded Goblin`, `Starlight Stag`) before they flee. | Spent directly on any chosen hero's sheet to upgrade permanent **Weapon Mastery** or **Armor Mastery** ranks (`Rank 0` → `Rank 5`). |

# **6\. Progression Ladder: Town Charter Ranks**

Settlement growth is governed by five Star Charter tiers. Advancing tiers expands building boundaries and opens new gameplay systems. Reaching a new Town Charter Star Rank requires meeting the star milestones and then manually triggering "Promote Charter" by paying both Town Treasury Gold and Boss Shards.

| Charter Rank | Title | Buildings & Major Upgrades Unlocked | Building Grid Size | Star Promotion Requirements |
| :---- | :---- | :---- | :---- | :---- |
| **1-Star** | **Frontier Camp** | Starter Inn & Cozy Tavern, Weapon & Armor Smithy (Bronze Gear Lv. 1+), Alchemy Apothecary (Minor Health Vials), 4 Starter Guild Halls (Tier-1 Lv. 3 Skill Tomes), Perimeter Wilds Ring 1 | 8 x 8 Grid | Default starting tier |
| **2-Star** | **Settled Village** | Cozy Bakery, Hero Residential Lots, Guild Training Yard (Skill Tree unlock), Smithy Iron Gear (Lv. 6+), Apothecary Greater Potions, Inn Hearty Tavern Stew, Guild Halls Tier-2 Lv. 8 Skill Tomes, Layout Rearrange Mode, Perimeter Wilds Ring 2, Bounty Flags | 12 x 12 Grid | 3 Starter Heroes at Level 5; 2,500g \+ 3 Boss Shards |
| **3-Star** | **Bustling Town** | Enchanter's Workshop (Charms), Gate Watchtower, Bounty Hall (Wanted Contracts), 8 Class Specialization Halls (Base Hall, Skill Tree unlock: Level 10 Tier-2 promotions & 1 skill tome), Grand Marketplace (Skill Tree unlock), Smithy Steel Gear (Lv. 12+), Bakery Honey-Glazed Sweetrolls, Training Yard Bootcamp Orientation (Recruits start Lv. 5), Layout Rearrange Expansion, Set-Piece Dungeon Portals | 16 x 16 Grid | 2 Hero Cottages Built; 6 Heroes at Level 10; 10,000g \+ 8 Boss Shards |
| **4-Star** | **Trade Hub** | Royal Festival Pavilion (Town Festivals), 16 Hero Houses Cap, Royal Tax Office (Skill Tree unlock), Class Specialization Halls Grandmaster Wing Upgrade (Skill Tree unlock: Level 20 Tier-3 capstones & ultimate tome), Hero Residential Manor Upgrades (Lv. 15+ heroes), Smithy Mithril & Celestial Gear (Lv. 18+), Apothecary Heroic Elixirs, Marketplace Traveling Caravan, Guild Halls Lv. 15 Tomes, Perimeter Wilds Ring 3 | 20 x 20 Grid | 6 Hero Cottages Built; Complete 2 Dungeon Expeditions; 30,000g \+ 15 Boss Shards |
| **5-Star** | **Royal Charter** | 20 Hero Houses Cap, Regional Apex Boss Spawn, Abyssal Post-Game Dungeon, Founding a New Charter (Prestige Caravan Ritual) | 24 x 24 Grid | Defeat 4 Dungeon Bosses; 10 Hero Cottages; 100,000g \+ 25 Boss Shards |

# **7\. World, Exploration & Set-Piece Dungeons**

```
+-------------------------------------------------------------+
|           UNIFIED CONTINUOUS PANNABLE WORLD MAP             |
|                                                             |
|        +-------------------------------------------+        |
|        |          PERIMETER WILDS (OUTER)          |        |
|        |       [Apex Threat & Dungeon Portals]     |        |
|        |   +-----------------------------------+   |        |
|        |   |      PERIMETER WILDS (INNER)      |   |        |
|        |   |    [Wandering Monsters & Bounties]|   |        |
|        |   |   +===========================+   |   |        |
|        |   |   | [GATES]   TOWN WALLS      |   |   |        |
|        |   |   |    CENTRAL SETTLEMENT     |   |   |        |
|        |   |   | (Shops, Guilds, Cottages) |   |   |        |
|        |   |   |          [GATES]          |   |   |        |
|        |   |   +===========================+   |   |        |
|        |   +-----------------------------------+   |        |
|        +-------------------------------------------+        |
|                                                             |
|  <--- Pan / Scroll Smoothly to Inspect Wilds or Town --->   |
+-------------------------------------------------------------+
```

## **7.1 Perimeter Wilds & Priority Bounties**

* **Seamless Continuous Wilds:** Concentric wilderness zones encircle the central walled town on a single seamless map. Players can smoothly pan outward past the gates to watch heroes patrol and monsters spawn dynamically.  
* **Priority Bounty Flags:** Players can spend small gold amounts from the Treasury to plant visual Bounties on specific elite spawns. Heroes assess bounty payouts relative to their travel distance and redirect their patrol paths accordingly.  
* **Golden Wilds Sightings *(Planned `v0.8`)*:** Every **3–5 minutes** of active simulation, a rare shimmering creature (**Golden Slime**, **Gilded Goblin**, or **Starlight Stag**) wanders through the Perimeter Wilds with a sparkle chime and off-screen directional indicator, fleeing after **~60 seconds** unless caught. Rallying heroes with a Priority Bounty Flag to defeat it grants participating heroes bonus gold and a 60-second *Gilded Fortune* sparkle aura, while awarding account-persistent **Starlight Polish** for upgrading any hero's Weapon or Armor Mastery (Section 4.9).

## **7.2 Set-Piece Dungeon Expeditions**

Dungeons are self-contained, multi-room boss raids situated on the wild perimeter. They do not trigger automatically, leaving preparation entirely to the player:

* **Inspection:** Tapping a Dungeon Portal reveals boss affinities, floor mechanics, and loot blueprints.  
* **Town Preparation:** The player monitors hero gear and consumable stockpiles, ensuring the roster is fully supplied.  
* **Quest Call Announcement:** The player sounds the Expedition Horn, posting a Dungeon Quest Call. Players can contribute bonus gold incentives to draw their strongest heroes to the muster point.  
* **Multi-Chamber Clear:** The raiding party enters the portal, fighting room-by-room without player micro-management, culminating in an Apex Boss encounter. Defeating Set-Piece Dungeon bosses guarantees Boss Shards used for Town Charter promotions.  
* **Signature Boss Relic Drops *(Planned `v0.9`)*:** First-ever defeat of each Set-Piece, Apex, or Abyssal boss guarantees its signature `★1` **Town Relic** in the permanent Royal Relic Vault; repeat clears carry a **30% drop chance** for duplicate copies that advance the Relic's **Star Polish** meter (`★1 → ★5`, Section 8.6).

## **7.3 Rotating Biome Themes & Reskin Architecture**

* **Deterministic Rotating Biome Cycle:** Instead of a manual biome picker screen, the kingdom uses a deterministic rotating cycle to govern environmental themes across runs:  
  * **Run 1 (First Town):** Always begins in Sunlit Meadow for clear, high-contrast onboarding readability.  
  * **Subsequent Prestiges (Frontier Rank 2, 3, 4...):** Automatically advances through unlocked biomes in a fixed sequential rotation (Sunlit Meadow \-\> Autumn Highlands \-\> Whispering Mire \-\> Frostpeak Pass \-\> Cinder Wastes \-\> repeat). This guarantees visual variety on every run without duplicate RNG rolls or extra pre-run UI screens.  
  * **Launch Scope & Expansion:** Version 1.0 launches with 1 complete biome tileset (Sunlit Meadow). Additional biomes slot cleanly into the rotation pool in future updates as purely cosmetic skins (terrain tilesets, ambient weather, and enemy skin swaps) without requiring any stat or progression rebalancing.  
1. **Sunlit Meadow (Launch Biome v1.0):** Vibrant rolling grasslands, bright flora, forest slimes, and goblin raiders.  
2. **Autumn Highlands (Expansion Pool):** Golden-leaf canopies, breezy crags, highland wolves, and woodland bandits.  
3. **Whispering Mire (Expansion Pool):** Bioluminescent misty marshes, murky pools, bog creepers, and toxic marsh fauna.  
4. **Frostpeak Pass (Expansion Pool):** Snow-covered pine groves, glacial drifts, ice drakes, and frost yetis.  
5. **Cinder Wastes (Expansion Pool):** Obsidian plateaus, amber lava rivulets, ash clouds, and magma elementals.

## **7.4 Enemy Roster, Visual Readability & Combat Mechanics**

* **Visual Design & Silhouette Readability (2D Chibi Cutout Style):**  
  * **Distinct Monster Outlines:** Monsters use bold dark ink outlines paired with glowing monster eyes and saturated elemental palettes so they never visually blend into heroes during crowded melee clumps.  
  * **Three-Tier Scale Hierarchy:** Standard Wild Mobs render at 0.85x-1.0x hero scale; Perimeter Elites render at 1.35x scale with a floating crown/horn badge so players immediately spot prime Bounty Flag targets; Dungeon and Apex Bosses render at 1.8x-2.2x scale with clear red ground telegraph zones before heavy AoE skills.  
  * **Archetype-to-Skin Separation:** Every enemy is defined by a single Mechanical Archetype ID (determining Level, HP, Attack, Defense, Attack Speed, XP, Gold, AI Behavior, and Signature Skill). Each biome simply maps a visual skin and localized name onto those exact archetypes (for example, the Level 1 Melee Swarmer uses identical stats everywhere while appearing as a Forest Slime in Sunlit Meadow, a Frost Sprite in Frostpeak Pass, or a Cinder Wisp in Cinder Wastes). On repeat prestige runs, enemy stats and rewards scale globally via the Frontier Rank multiplier (+15% HP/Attack and \+10% XP/Gold per prestige rank).

**Perimeter Wilds Enemy Archetypes (Rings 1, 2, and 3\)**

| Archetype ID | Zone / Level | Role | Biome Skin Mapping (Launch & Pool) | Combat Stats | Rewards | AI Behavior & Signature Skill |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| **R1\_SWARMER** | Ring 1 (Lv. 1\) | Melee Swarmer | **Sunlit Meadow:** Forest Slime *Skins: Frost Sprite, Cinder Wisp, Bog Blob* | 45 HP, 6 ATK, 1 DEF, 1.2s Spd | 18 XP, 8g | Engages closest target; Gelatinous Bounce (every 8s, 120% physical damage with minor knockback hop). |
| **R1\_SKIRMISHER** | Ring 1 (Lv. 3\) | Ranged Harrier | **Sunlit Meadow:** Thorn Goblin *Skins: Snow Imp, Ash Slinger, Mire Dartling* | 65 HP, 10 ATK, 2 DEF, 1.5s Spd (4-tile range) | 32 XP, 14g | Keeps 3-4 tiles standoff distance; Poisoned Pebble (every 10s, applies minor 4s poison DoT). |
| **R1\_PACK\_HUNTER** | Ring 1 (Lv. 5\) | Fast Bruiser | **Sunlit Meadow:** Wild Timber Wolf *Skins: Dire Frosthound, Magma Jackal, Marsh Stalker* | 110 HP, 16 ATK, 4 DEF, 1.0s Spd | 55 XP, 22g | Spawns in pairs with fast move speed; Pack Howl (at 50% HP, boosts nearby wolves' attack speed by \+20% for 6s). |
| **R2\_BRUTE** | Ring 2 (Lv. 8\) | Armored Bruiser | **Sunlit Meadow:** Moss Golem *Skins: Glacial Golem, Obsidian Crusher, Peat Colossus* | 260 HP, 24 ATK, 12 DEF, 2.0s Spd | 115 XP, 45g | High physical armor; Ground Slam (every 10s, telegraphed 2-tile AoE stomp). |
| **R2\_SHAMAN** | Ring 2 (Lv. 10\) | Caster / Support | **Sunlit Meadow:** Mire Lurker Shaman *Skins: Frost Hexer, Ember Acolyte, Bog Witch* | 190 HP, 28 ATK, 6 DEF, 1.6s Spd (4-tile range) | 145 XP, 58g | Trails behind Brutes; Murky Mend (every 9s, heals lowest-HP nearby monster for 20% HP). |
| **R2\_ELITE\_HYDRA** | Ring 2 (Lv. 14\) | Roaming Elite | **Sunlit Meadow:** Deep Swamp Hydra *Skins: Hoarfrost Drake, Lavaback Wyvern, Elder Bog Hydra* | 680 HP, 42 ATK, 15 DEF, 1.5s Spd (1.35x scale) | 340 XP, 140g | Prime Bounty target; Triple Snap (every 8s, cleaves all melee attackers in a frontal arc). |
| **R3\_VANGUARD\_KNIGHT** | Ring 3 (Lv. 18\) | Heavy Sentinel | **Sunlit Meadow:** Briar Dreadknight *Skins: Frostbound Warden, Ashen Paladin, Thorn Sovereign* | 950 HP, 58 ATK, 26 DEF, 1.6s Spd | 520 XP, 210g | High defense/resistance; Thorny Bulwark (every 12s, temporary shield reflecting 25% melee damage). |
| **R3\_ELITE\_WYRM** | Ring 3 (Lv. 22\) | Roaming Elite | **Sunlit Meadow:** Glacial Wyrm *Skins: Sunfire Wyrm, Stormcrest Dragon, Mire Basilisk* | 1,850 HP, 82 ATK, 30 DEF, 1.4s Spd (1.4x scale) | 950 XP, 380g (15% 1 Boss Shard) | High-value Bounty target; Frostfire Breath (every 10s, telegraphed cone dealing heavy magic damage \+ brief slow). |

**Set-Piece Dungeon & Apex Boss Roster**

| Boss Name | Encounter & Level Gate | Base Stats | Encounter Mechanics | Victory Rewards |
| :---- | :---- | :---- | :---- | :---- |
| **Forest Boar Alpha** | Dungeon 1 (Lv. 5\) — 2-Star Gate | 850 HP, 26 ATK | Telegraphed Wild Charge line dash with stun. | 3 Boss Shards, 250g party split |
| **Mire Witch Matron** | Dungeon 2 (Lv. 10\) — 3-Star Gate | 2,400 HP, 45 ATK | Summons 2 Swarmer adds \+ Toxic Cauldron AoE ring. | 5 Boss Shards, 750g party split |
| **Wyrmfang Lieutenant** | Dungeon 3 (Lv. 15\) — 4-Star Gate | 5,800 HP, 78 ATK | Cleave Swipe frontal arc \+ Molten Scales defense buff. | 8 Boss Shards, 2,000g party split |
| **Abyssal Gatekeeper** | Dungeon 4 (Lv. 20\) — 5-Star Gate | 12,500 HP, 115 ATK | Shadow Nova full-room pulse \+ Void Chains brief root. | 12 Boss Shards, 5,000g party split |
| **Regional Apex Sovereign** | Regional Apex Threat (Lv. 25\) | 26,000 HP, 160 ATK | Multi-phase: Meteor Slam, Royal Roar knockback, Enrage \<25% HP. | Unlocks Prestige, 50 Base Crown Seals |
| **Abyssal Sanctum Warden** | Abyssal Endgame Raid (Lv. 30+) | 48,000 HP, 220 ATK | Repeatable endgame raid boss with stacking void auras. | \+15 Crown Seals per clear |

# **8\. Prestige & Meta-Progression: Founding a New Charter**

## **8.1 The Prestige Threshold**

Upon reaching a 5-Star Royal Charter and defeating the Regional Apex Threat, the sovereign may interact with the Royal Cartographer to execute the **Found a New Charter** ritual. Prestige scales infinitely (Frontier Rank 1, 2, 3...) with mathematical stat and reward multipliers rather than hitting a content ceiling. The completed town remains preserved on the global Kingdom Map as an interactive landmark yielding passive kingdom tributes.

## **8.2 What Resets vs. What Persists**

| Game System | Reset on New Charter | Persist Across Lifetime Account |
| :---- | :---- | :---- |
| **Town Treasury Gold & Materials** | **YES** | NO |
| **Constructed Buildings & Layout** | **YES** | NO |
| **Infinite Micro-Upgrade Levels** | **YES** | NO |
| **Current Town Star Charter Level** | **YES** | NO |
| **Recruited Rookie Heroes** | **YES** | NO |
| **Selected Pioneer Caravan Heroes** | NO | **YES** *(retains Rarity, Quirks, Mythic identity & Mastery ranks)* |
| **Royal Guild Skill Tree Unlocks** | NO | **YES** |
| **Acquired Crown Seals** | NO | **YES** |
| **Starlight Polish** *(Planned `v0.8`)* | NO | **YES** |
| **Royal Relic Vault & Star Ranks** *(Planned `v0.9`)* | NO | **YES** |
| **Royal Deeds (Achievements & Lifetime Stats)** *(Planned `v1.0`)* | NO | **YES** |
| **Guild Codex Discoveries & Bestiary Entries** | NO | **YES** |
| **Biome Cosmetic Badges & Tributes** | NO | **YES** |

## **8.3 The Pioneer Caravan**

Players select 2 veteran heroes (expandable up to 5 via the Royal Guild Skill Tree) to migrate to the new frontier.

* **What Pioneers Retain:** Character Name, **Hero Rarity Tier**, **Heroic Quirks & Mythic Unique Identity** *(planned `v0.7`)*, Cosmetic Personality Traits, Evolved Class Silhouette, All Learned Guild Hall Spells, **Weapon & Armor Mastery Ranks** *(planned `v0.8`)*, and their lifetime monster kill record.  
* **The Pioneer Star Buff:** Pioneer Stars are hard-capped at 5 Stars. Each migration awards the hero \+1 Pioneer Star, granting \+3% baseline stat scaling, \+5% XP acquisition multiplier, and \+5% bonus periodic cottage rent/tribute per star (capping at \+15% base stats, \+25% XP, and \+25% bonus rent at 5 Stars), ensuring veteran Pioneers feel rewarding without soloing endgame content.  
* **The Fresh Start:** Pioneers arrive in basic peasant clothing with empty equipment slots and reset to Level 1\. This allows players to watch their signature champions conquer new gear tiers with their full arsenal of retained abilities.

## **8.4 Crown Seals & Endgame Optimization**

Crown Seals serve as the permanent meta-currency, awarded upon Charter completion and scaled via late-game achievements:

Crown Seals \= Base Completion (50) \+ (Hero Cottages x 5\) \+ (Town Valuation / 10,000) \+ (Abyssal Dungeons Cleared x 15\)

## **8.5 The Radial Royal Guild Skill Tree (Constellation Web)**

A 360-degree pannable and pinch-zoomable constellation web rooted at the central Kingdom Standard. Rigid concentric ring gates are removed in favor of an open node-and-line dependency graph: players can view every silhouette from the start and beeline down preferred branches rather than being forced to buy out an entire ring before advancing.

* 

```
                     [ARCANE & FAITH QUADRANT]
            (Arcane Observatory, Runic Forge, Cathedral)
                                 ▲
                                 │
   [MARTIAL QUADRANT]            │            [CIVIC & COMMERCE]
  (Paladin, Berserker,  ◄─── [KINGDOM] ───►  (Training Yard, Market,
   Sharpshooter, Shadow)      [STANDARD]      Tax Office Keystones)
                                 │
                                 ▼
                    [PIONEER & SOVEREIGN QUADRANT]
                (Caravan Slots 3-5, Heirloom Weaponry)
```

* **Hybrid Node Types:**  
  * **Multi-Rank Stepping-Stone Nodes (3 to 5 Ranks, e.g., 0/3 or 0/5):** Incremental stat, XP, and economy upgrades (such as Weapon Drills, Devout Vows, or Seed Capital) that grant immediate per-rank bonuses. Outgoing dependency lines unlock once the node reaches Max Rank.  
  * **Single-Rank Milestone & Building Keystones (1/1):** Binary unlocks for specialized buildings (Guild Training Yard, Grand Marketplace, Royal Tax Office, the 8 Class Specialization Halls and their Grandmaster Wings), extra Pioneer Caravan slots (3rd, 4th, and 5th), and build-defining mechanics (such as Heirloom Enchantments, allowing Pioneers to retain 20% of their highest-tier weapon stats).  
* **Multi-Line Convergence & Strategic Tradeoffs:** While standard stepping-stone nodes require 1 incoming prerequisite line, major mid- and outer-tree keystones require 2 to 3 converging lines from different sub-branches (for example, unlocking the Paladin Barracks requires maxing both a Martial attack node and a Faith healing/recovery node). This creates meaningful build-order tradeoffs across runs.  
* **Four Directional Quadrants & Major Anchors:**  
  * **Martial Quadrant:** Branches into Squire and Scout specialization trees (Paladin Barracks, Berserker Pit, Archery Range, Shadow Guild) and their 4-Star Grandmaster Wings.  
  * **Arcane & Faith Quadrant:** Branches into Apprentice and Acolyte specialization trees (Arcane Observatory, Runic Forge, Grand Cathedral, Monastery) and their 4-Star Grandmaster Wings.  
  * **Civic & Commerce Quadrant:** Stepping-stone economy and XP nodes leading to the Guild Training Yard (2-Star), Grand Marketplace (3-Star), and Royal Tax Office (4-Star).  
  * **Pioneer & Sovereign Quadrant:** Stepping-stone travel and prestige nodes leading to the 3rd, 4th, and 5th Pioneer Caravan slots and cross-branch Heirloom Enchantment keystones.

### **8.5.1 First-Pass Skill Tree Node Catalog**

The following catalog defines the concrete node dataset (`38` live nodes in `v0.4` + `3` planned Relic Pedestal keystones in `v0.9` = **`41` planned nodes**), organized by the central root and four directional quadrants for immediate mapping into an engine dependency graph.  
**Central Root Node**

| Node ID | Display Name | Ranks | Seal Cost | Prerequisites | Mechanical Effect |
| :---- | :---- | :---- | :---- | :---- | :---- |
| **ROOT\_STANDARD** | Kingdom Standard | 1/1 | 0 Seals | None | Unlocks all 4 starting quadrant paths |

**Martial Quadrant**

| Node ID | Display Name | Ranks | Seal Cost | Prerequisites | Mechanical Effect |
| :---- | :---- | :---- | :---- | :---- | :---- |
| **M1\_WEAPON\_DRILLS** | Weapon Drills | 0/3 | 10 / 15 / 20 Seals | ROOT\_STANDARD | \+4% Physical Attack per rank (+12% max) |
| **M2\_IRON\_STANCE** | Iron Stance | 0/3 | 15 / 25 / 35 Seals | M1\_WEAPON\_DRILLS | \+5% Hero Max HP & Defense per rank (+15% max) |
| **M2\_SWIFT\_STRIDE** | Swift Stride | 0/3 | 15 / 25 / 35 Seals | M1\_WEAPON\_DRILLS | \+5% Movement & Attack Speed per rank (+15% max) |
| **M3\_PALADIN\_HALL** | Paladin Barracks Blueprint | 1/1 | 60 Seals | M2\_IRON\_STANCE \+ A2\_DEVOUT\_VOWS (Multi-line) | Unlocks Paladin Barracks at 3-Star Charter (Lv. 10 Paladin promotions) |
| **M3\_BERSERKER\_PIT** | Berserker Pit Blueprint | 1/1 | 55 Seals | M2\_IRON\_STANCE | Unlocks Berserker Pit at 3-Star Charter (Lv. 10 Berserker promotions) |
| **M3\_ARCHERY\_RANGE** | Archery Range Blueprint | 1/1 | 55 Seals | M2\_SWIFT\_STRIDE | Unlocks Archery Range at 3-Star Charter (Lv. 10 Sharpshooter promotions) |
| **M3\_SHADOW\_GUILD** | Shadow Guild Blueprint | 1/1 | 60 Seals | M2\_SWIFT\_STRIDE \+ C2\_MARKET\_SAVVY (Multi-line) | Unlocks Shadow Guild at 3-Star Charter (Lv. 10 Treasure Hunter promotions) |
| **M4\_MARTIAL\_MASTERY** | Martial Mastery | 0/4 | 30 / 45 / 60 / 80 Seals | M2\_IRON\_STANCE or M2\_SWIFT\_STRIDE | \+5% Tier-2 & Tier-3 Martial Skill Potency per rank (+20% max) |
| **M5\_TEMPLAR\_WING** | Templar Grandmaster Wing | 1/1 | 150 Seals | M3\_PALADIN\_HALL \+ M4\_MARTIAL\_MASTERY (Multi-line) | Unlocks 4-Star Grandmaster Wing for Paladin Barracks (Lv. 20 Templar Vanguard) |
| **M5\_JUGGERNAUT\_WING** | Juggernaut Grandmaster Wing | 1/1 | 140 Seals | M3\_BERSERKER\_PIT \+ M4\_MARTIAL\_MASTERY (Multi-line) | Unlocks 4-Star Grandmaster Wing for Berserker Pit (Lv. 20 Juggernaut Marauder) |
| **M5\_HAWKEYE\_WING** | Hawkeye Grandmaster Wing | 1/1 | 140 Seals | M3\_ARCHERY\_RANGE \+ M4\_MARTIAL\_MASTERY (Multi-line) | Unlocks 4-Star Grandmaster Wing for Archery Range (Lv. 20 Hawkeye Ranger) |
| **M5\_ASSASSIN\_WING** | Assassin Grandmaster Wing | 1/1 | 150 Seals | M3\_SHADOW\_GUILD \+ M4\_MARTIAL\_MASTERY (Multi-line) | Unlocks 4-Star Grandmaster Wing for Shadow Guild (Lv. 20 Shadow Assassin) |

**Arcane & Faith Quadrant**

| Node ID | Display Name | Ranks | Seal Cost | Prerequisites | Mechanical Effect |
| :---- | :---- | :---- | :---- | :---- | :---- |
| **A1\_ARCANE\_STUDIES** | Arcane & Sacred Studies | 0/3 | 10 / 15 / 20 Seals | ROOT\_STANDARD | \+4% Magic & Healing Potency per rank (+12% max) |
| **A2\_MANA\_WELL** | Mana Well | 0/3 | 15 / 25 / 35 Seals | A1\_ARCANE\_STUDIES | \-4% Skill Cooldown Time per rank (-12% max) |
| **A2\_DEVOUT\_VOWS** | Devout Vows | 0/3 | 15 / 25 / 35 Seals | A1\_ARCANE\_STUDIES | \+5% Potion & Inn Recovery Efficacy per rank (+15% max) |
| **A3\_ARCANE\_OBS** | Arcane Observatory Blueprint | 1/1 | 55 Seals | A2\_MANA\_WELL | Unlocks Arcane Observatory at 3-Star Charter (Lv. 10 Archmage promotions) |
| **A3\_RUNIC\_FORGE** | Runic Forge Blueprint | 1/1 | 60 Seals | A2\_MANA\_WELL \+ M2\_IRON\_STANCE (Multi-line) | Unlocks Runic Forge at 3-Star Charter (Lv. 10 Spellblade promotions) |
| **A3\_CATHEDRAL** | Grand Cathedral Blueprint | 1/1 | 55 Seals | A2\_DEVOUT\_VOWS | Unlocks Grand Cathedral at 3-Star Charter (Lv. 10 High Cleric promotions) |
| **A3\_MONASTERY** | Monastery Blueprint | 1/1 | 60 Seals | A2\_DEVOUT\_VOWS \+ M2\_SWIFT\_STRIDE (Multi-line) | Unlocks Monastery at 3-Star Charter (Lv. 10 Battle Monk promotions) |
| **A4\_MYSTIC\_MASTERY** | Mystic Mastery | 0/4 | 30 / 45 / 60 / 80 Seals | A2\_MANA\_WELL or A2\_DEVOUT\_VOWS | \+5% Tier-2 & Tier-3 Spell & Aura Potency per rank (+20% max) |
| **A5\_ELEMENTALIST\_WING** | Elementalist Grandmaster Wing | 1/1 | 140 Seals | A3\_ARCANE\_OBS \+ A4\_MYSTIC\_MASTERY (Multi-line) | Unlocks 4-Star Grandmaster Wing for Arcane Observatory (Lv. 20 Elementalist Sovereign) |
| **A5\_ARCANE\_KNIGHT\_WING** | Arcane Knight Grandmaster Wing | 1/1 | 150 Seals | A3\_RUNIC\_FORGE \+ A4\_MYSTIC\_MASTERY (Multi-line) | Unlocks 4-Star Grandmaster Wing for Runic Forge (Lv. 20 Arcane Knight) |
| **A5\_SAINT\_WING** | Saint of Dawn Grandmaster Wing | 1/1 | 140 Seals | A3\_CATHEDRAL \+ A4\_MYSTIC\_MASTERY (Multi-line) | Unlocks 4-Star Grandmaster Wing for Grand Cathedral (Lv. 20 Saint of Dawn) |
| **A5\_BRAWLER\_WING** | Divine Brawler Grandmaster Wing | 1/1 | 150 Seals | A3\_MONASTERY \+ A4\_MYSTIC\_MASTERY (Multi-line) | Unlocks 4-Star Grandmaster Wing for Monastery (Lv. 20 Divine Brawler) |

**Civic & Commerce Quadrant**

| Node ID | Display Name | Ranks | Seal Cost | Prerequisites | Mechanical Effect |
| :---- | :---- | :---- | :---- | :---- | :---- |
| **C1\_SEED\_CAPITAL** | Seed Capital | 0/5 | 8 / 12 / 18 / 25 / 35 Seals | ROOT\_STANDARD | \+150g Starting Town Treasury Gold per rank (+750g max) |
| **C2\_MARKET\_SAVVY** | Market Savvy | 0/4 | 15 / 25 / 40 / 60 Seals | C1\_SEED\_CAPITAL | \+4% Town Sales Tax Cut on shop purchases per rank (+16% max) |
| **C2\_DRILL\_SERGEANT** | Drill Sergeant | 0/4 | 15 / 25 / 40 / 60 Seals | C1\_SEED\_CAPITAL | \+5% Global Hero XP Gain per rank (+20% max) |
| **C3\_TRAINING\_YARD** | Guild Training Yard Blueprint | 1/1 | 45 Seals | C2\_DRILL\_SERGEANT | Unlocks Guild Training Yard at 2-Star Charter |
| **C3\_GRAND\_MARKET** | Grand Marketplace Blueprint | 1/1 | 85 Seals | C2\_MARKET\_SAVVY \+ C2\_DRILL\_SERGEANT (Multi-line) | Unlocks Grand Marketplace at 3-Star Charter |
| **C4\_THRIFTY\_ARCHITECT** | Thrifty Architect | 0/3 | 35 / 55 / 80 Seals | C3\_GRAND\_MARKET | \-5% Infinite Micro-Upgrade Gold Cost Scaling per rank (-15% max) |
| **C3\_RELIC\_PEDESTAL\_3** *(Planned `v0.9`)* | 3rd Relic Pedestal | 1/1 | 70 Seals | C2\_MARKET\_SAVVY | Increases active Town Relic Pedestal slots from 2 to 3 |
| **C5\_ROYAL\_TAX\_OFFICE** | Royal Tax Office Blueprint | 1/1 | 160 Seals | C4\_THRIFTY\_ARCHITECT \+ C3\_TRAINING\_YARD (Multi-line) | Unlocks Royal Tax Office at 4-Star Charter |

**Pioneer & Sovereign Quadrant**

| Node ID | Display Name | Ranks | Seal Cost | Prerequisites | Mechanical Effect |
| :---- | :---- | :---- | :---- | :---- | :---- |
| **P1\_WAYFARER\_BOOTS** | Wayfarer's Compass | 0/3 | 10 / 18 / 28 Seals | ROOT\_STANDARD | \+5% Hero Loot Gold Dropped by Monsters per rank (+15% max) |
| **P2\_CARAVAN\_SLOT\_3** | 3rd Pioneer Caravan Slot | 1/1 | 50 Seals | P1\_WAYFARER\_BOOTS | Increases Pioneer Caravan capacity from 2 to 3 heroes |
| **P2\_VETERAN\_MENTORSHIP** | Veteran Mentorship | 0/3 | 20 / 35 / 55 Seals | P1\_WAYFARER\_BOOTS | Non-Pioneer recruits gain \+5% bonus XP per Pioneer in town per rank (+15% per Pioneer max) |
| **P3\_CARAVAN\_SLOT\_4** | 4th Pioneer Caravan Slot | 1/1 | 120 Seals | P2\_CARAVAN\_SLOT\_3 \+ P2\_VETERAN\_MENTORSHIP (Multi-line) | Increases Pioneer Caravan capacity from 3 to 4 heroes |
| **P3\_RELIC\_PEDESTAL\_4** *(Planned `v0.9`)* | 4th Relic Pedestal | 1/1 | 110 Seals | P2\_CARAVAN\_SLOT\_3 | Increases active Town Relic Pedestal slots from 3 to 4 |
| **P4\_HEIRLOOM\_ENCHANT** | Heirloom Enchantments | 1/1 | 180 Seals | P3\_CARAVAN\_SLOT\_4 \+ C2\_MARKET\_SAVVY (Multi-line) | Pioneers start each new run with a spectral charm granting 20% of their previous run's highest weapon attack |
| **P5\_CARAVAN\_SLOT\_5** | 5th Pioneer Caravan Slot | 1/1 | 250 Seals | P4\_HEIRLOOM\_ENCHANT \+ C5\_ROYAL\_TAX\_OFFICE (Multi-line) | Increases Pioneer Caravan capacity to its maximum of 5 heroes |
| **P5\_RELIC\_PEDESTAL\_5** *(Planned `v0.9`)* | 5th Relic Pedestal | 1/1 | 220 Seals | P3\_RELIC\_PEDESTAL\_4 \+ C4\_THRIFTY\_ARCHITECT (Multi-line) | Increases active Town Relic Pedestal slots to its maximum of 5 |

## **8.6 Town Relics Vault & Traveling Curio Wagon** *(Planned `v0.9`)*

Town Relics give the entire settlement a permanent, strategic loadout system that persists across prestiges while rewarding both Set-Piece Dungeon replays and opportunistic plaza shopping.

* **Permanent Royal Relic Vault:** Once unlocked, every Relic remains permanently stored in the account-wide **Royal Relic Vault** across all future Charters.
* **Active Pedestal Slots (`2` Base + `3` Skill Tree = `5` Max):**
  * Kingdoms begin with **2 base active Relic Pedestal slots** available during Run 1.
  * Slots **3, 4, and 5** unlock permanently via the Radial Royal Guild Skill Tree (`C3_RELIC_PEDESTAL_3`, `P3_RELIC_PEDESTAL_4`, and `P5_RELIC_PEDESTAL_5`).
  * **Hot-Swappable Anytime:** Players may freely swap active Relics in and out of unlocked pedestals at any point during a run—enabling immediate satisfaction upon unlocking a drop and tactical shifts (e.g., economy/XP Relics early in a run → combat/boss Relics before Apex raids).
* **Duplicate Star Polish Meter (`★1 → ★5`):** Duplicate copies never feel wasted; each extra copy fills that Relic's Star Polish meter to amplify its effect. Copies earned after reaching `★5` convert cleanly into bonus **Treasury Gold** (`500g`) so low-tier dungeons cannot be farmed for Crown Seals.

| Relic Star Rank | Total Copies Required | Effect Multiplier | Overflow Behavior |
| :---- | :---- | :---- | :---- |
| **★1** | `1` copy (initial unlock) | `1.00x` | — |
| **★2** | `2` copies total | `1.25x` | — |
| **★3** | `4` copies total | `1.50x` | — |
| **★4** | `7` copies total | `1.80x` | — |
| **★5** | `12` copies total | `2.15x` | Future duplicates convert to **Treasury Gold** (`500g`) |

* **Dual Acquisition Sources:**
  * **Dungeon Boss Relics:** Every Set-Piece, Apex, and Abyssal boss guarantees its signature `★1` Relic on first-ever defeat, with a **30% drop chance** on repeat clears to fuel Star Polish upgrades.
  * **Traveling Curio Wagon:** Periodically visits the central Town Plaza (every **5–8 minutes** of active simulation, staying **90 seconds**, with an optional escalating Treasury Gold early-summon/refresh button). Offers **3 rotating Town/Economy Relics** purchasable with Treasury Gold plus **1 Pin slot** matching the Tavern Board UX.

## **8.7 Royal Deeds (Achievements) & Crown Seal Milestones** *(Planned `v1.0`)*

**Royal Deeds** turn every minute of cozy observation into permanent account-wide progression via lifetime stat counters and multi-tier achievement tracks. Physical town flair props are intentionally deferred from `v1.0` to keep town grid space and asset scope lean.

* **Five-Tier Achievement Tracks (`Bronze → Silver → Gold → Royal → Mythic`):** Each track grants a tiny, hard-capped permanent account bonus so 30–50+ deeds remain rewarding without breaking endgame combat math.
* **Four Core Categories:**

| Category | Example Tracked Lifetime Stats | Example Capped Micro-Bonus |
| :---- | :---- | :---- |
| **Class Mastery** | Total kills per base archetype, Acolyte healing done, Squire damage mitigated | Up to `+3.0%` max class-specific ATK / DEF / Heal potency per track |
| **Monster & Dungeon Hunter** | Total monster kills, Perimeter Elites defeated, Dungeon clears, Golden Wilds caught | Up to `+3.0%`–`+5.0%` max loot gold, boss damage, or Starlight Polish bonus |
| **Town & Commerce** | Lifetime sales tax collected, potions/gear sold, cottages/manors built, pastries bought | Up to `+3.0%` max sales tax cut, cottage rent, or recovery speed |
| **Tavern & Legends** | Heroes hired, Legendaries recruited, unique Mythics discovered, Tier-3 Capstones unlocked | Up to `+2.0%` max Tavern Luck (Rare+ odds) or `-10%` refresh cost discount |

* **Deed Milestones → Crown Seals:** Completing each achievement tier grants **Deed Points**. Crossing cumulative Deed Point milestone thresholds pays out **Crown Seals** that feed directly into the Radial Royal Guild Skill Tree (including the 3rd–5th Relic Pedestal keystones).

# **9\. Player Controls, Portrait UI & Information Architecture**

## **9.1 Single-Screen Vertical Wireframe Hierarchy**

```
+-------------------------------------------------------------+
| TOP STATUS HUD: [Gold: 12,450] [Stars: 3★] [Seals: 120] [1x/2x] |
+-------------------------------------------------------------+
|                                                             |
|             UNIFIED SCROLLABLE MAP VIEWPORT                 |
|                                                             |
|    [Surrounding Perimeter Wilds: Monsters, Spawns, Bounties]|
|        +-----------------------------------------------+    |
|        |       CENTRAL WALLED SETTLEMENT               |    |
|        | (Shops, Guild Halls, Cottages, Pathways)      |    |
|        +-----------------------------------------------+    |
|    [Outer Wilds: Elite Threats, Dungeon Portals]            |
|                                                             |
|       <-- Smooth continuous scroll / pan in any direction --> |
|                                                             |
+-------------------------------------------------------------+
| CONTEXTUAL INSPECTION DRAWER: Tap Hero, Shop, or Monster    |
+-------------------------------------------------------------+
| NAVIGATION TABS: [Town] [Heroes] [Research] [Charter Quest] |
+-------------------------------------------------------------+
```

## **9.2 Critical Player Decision Matrix**

| Game Phase | Tactical & Strategic Player Decisions |
| :---- | :---- |
| **Active Simulation** | Adjust 1x/2x game speed; spot check low-health heroes; tag elite wandering monsters with Bounty Flags. |
| **Town Management** | Arrange town layout for walking efficiency; balance spending between infinite micro-upgrades and Charter-gated milestone blueprints. |
| **Hero Steering** | Select Level 10/20 class paths for heroes; purchase Guild Hall skill tomes that complement current combat needs. |
| **Tavern Recruitment** | Check rotating Inn Visitor Board applicants; pin desired Rare/Epic/Legendary visitors while saving gold; shape the Tier-1 visitor pool via Guild Hall build order; retire heroes to remodel the roster. |
| **Expedition Calls** | Stock the town with potions and armor; fund quest incentives to draw veterans to set-piece Dungeons. |
| **Prestige Migration** | Hand-pick Pioneer Caravan members; spend Crown Seals in the radial skill tree to tailor future runs. |

## **9.3 Diegetic Feedback & Readability**

* **Hero Status Bubbles:** Emotive icons float above hero heads when actions occur: coins indicate purchases, tankards signal tavern visits, and zzz's mark recovery naps.  
* **Equipment Visual Upgrades:** Weapons and headgear dynamically update through modular 2D attachment swaps, evolving from wooden clubs and simple caps into ornate forged blades, feathered helmets, and glowing celestial armaments.  
* **Spell Tells:** Spells feature engine-rendered under-foot aura rings, colored outline shaders, and high-contrast additive particle bursts—such as spinning gold halos for clerics and glowing blue ground shields for paladins—keeping combat readable on a compact mobile display.

# **10\. Audio, Juice & Polish**

* **Tactile Audio Landscape:** Procedural and synthesized tactile audio layered with responsive environmental foley.  
  * **Smithy:** Crisp, rhythmic metallic clinks accompanied by subtle anvil vibrations.  
  * **Alchemy Apothecary:** Liquid glugs, glass cork pops, and boiling kettle ambient hums.  
  * **Inn & Tavern:** Muffled fireside crackles, gentle acoustic lute melodies, and celebratory tankard clinks.  
  * **Hero Barks:** Expressive, high-pitched vocal blips reminiscent of classic life simulators.  
* **Visual Polish & Haptics:**  
  * **Haptic Pops:** Subtle haptic feedback when dragging buildings into valid grid cells or clicking upgrade buttons.  
  * **Promotion Fanfare:** Screen confetti bursts, miniature trumpeting herald animations, and golden light rays whenever a hero purchases a class evolution.  
  * **Dungeon Clears:** Satisfying slow-motion pause on final boss hits with expressive squash-and-stretch character animation juice, followed by an explosion of bouncing treasure chests and gold coins.

# **11\. Balancing & Tuning Appendix**

The following parameter frameworks are established for internal balancing and system tuning across playtest builds.

## **11.1 Star Charter Thresholds**

| Charter Rank | Hero Population Cap | Treasury Upgrade Target | Boss Shards Cost | Milestone Boss Target | Crown Seal Value |
| :---- | :---- | :---- | :---- | :---- | :---- |
| **1-Star** | 4 Heroes | 2,500g Accumulated | — | Forest Boar Alpha | 0 Seals |
| **2-Star** | 8 Heroes | 10,000g Accumulated | 3 Boss Shards | Mire Witch Matron | 5 Seals |
| **3-Star** | 12 Heroes | 30,000g Accumulated | 8 Boss Shards | Wyrmfang Lieutenant | 15 Seals |
| **4-Star** | 16 Heroes | 75,000g Accumulated | 15 Boss Shards | Abyssal Gatekeeper | 30 Seals |
| **5-Star** | 20 Heroes | 150,000g Accumulated | 25 Boss Shards | Regional Apex Sovereign | 50 Base Seals |

## **11.2 Micro-Upgrade Cost & Progression Curve**

Micro-upgrades provide a steady sink for gold, following an exponential cost formula paired with fixed linear yield steps:

Upgrade Cost \= Base Cost x (1.12)^(Current Level)

Stat Benefit \= Base Stat \+ (Current Level x 0.5%)

| Upgrade Level | Smithy Craft Speed (Base: 5.0s) | Alchemy Efficacy (Base: 50 HP) | Shop Gold Siphon (Base: 10%) | Gold Cost |
| :---- | :---- | :---- | :---- | :---- |
| **Level 1** | 4.97s | 50.25 HP | 10.05% | 50g |
| **Level 10** | 4.76s | 52.50 HP | 10.50% | 155g |
| **Level 25** | 4.41s | 56.25 HP | 11.25% | 850g |
| **Level 50** | 3.89s | 62.50 HP | 12.50% | 14,500g |
| **Level 100** | 3.03s | 75.00 HP | 15.00% | 4,200,000g |

## **11.3 Hero XP & Level Progression Model**

XP Required to Advance \= 100 x (Hero Level)^1.65

| Hero Level | Target XP Required | Primary Milestone Unlock | Target Monster Hunt Bracket |
| :---- | :---- | :---- | :---- |
| **Level 1** | 100 XP | Base Equipment Tier 1 | Forest Slimes (Perimeter 1\) |
| **Level 5** | 1,420 XP | Tier-1 Guild Hall Skill Slot 2 | Wild Wolf Packs (Perimeter 1\) |
| **Level 10** | 4,460 XP | **Tier-2 Class Promotion Choice** | Mire Lurkers (Perimeter 2\) |
| **Level 15** | 8,820 XP | Personal Hero Cottage Eligibility | Deep Swamp Hydras (Perimeter 2\) |
| **Level 20** | 14,400 XP | **Tier-3 Capstone Class Evolution** | Glacial Wyrms (Perimeter 3\) |
| **Level 25** | 21,120 XP | Master Equipment Tier 4 Mastery | Apex Dungeon Encounters |

## **11.4 Pioneer Hero Stat Scaling Formulation**

When a hero completes a charter run and joins the Pioneer Caravan, they gain a permanent Pioneer Star. Their progression scaling updates according to the following formulas:

Base Stat Multiplier \= 1.0 \+ (Pioneer Stars x 0.03)

XP Gain Multiplier \= 1.0 \+ (Pioneer Stars x 0.05)

| Lifetime Prestige Stars | HP / Defense Bonus | Base Attack Bonus | Passive XP Rate | Perks & Retained Spells |
| :---- | :---- | :---- | :---- | :---- |
| **0 Stars (Rookie)** | \+0% | \+0% | 1.00x Base | 0 Spells Retained |
| **1 Star (Pioneer)** | \+3% | \+3% | 1.05x Base | All Learned Spells Active; \+5% Periodic Cottage Rent |
| **2 Stars (Veteran)** | \+6% | \+6% | 1.10x Base | All Learned Spells Active; \+10% Periodic Cottage Rent |
| **3 Stars (Heroic)** | \+9% | \+9% | 1.15x Base | All Learned Spells Active; \+15% Periodic Cottage Rent |
| **4 Stars (Mythic)** | \+12% | \+12% | 1.20x Base | All Learned Spells Active; \+20% Periodic Cottage Rent |
| **5 Stars (Max Cap)** | \+15% | \+15% | 1.25x Base | All Learned Spells Active; \+25% Periodic Cottage Rent |

## **11.5 Knockout Recovery Time Scaling**

Knockout recovery durations scale linearly based on hero level and are accelerated town-wide by Cozy Beds and residential housing upgrades:

Base Nap Duration \= min(300s, Hero Level x 10s)

Recovery Speed Multiplier \= 1.0 \+ (Cozy Beds Level x 0.005) \+ Housing Bonus (0% Inn, \+15% Cottage, \+30% Manor)

Final Nap Duration \= Base Nap Duration / Recovery Speed Multiplier (runs on 1x/2x simulation clock)

| Hero Level (Base Nap) | Unupgraded Inn (Lv. 0 Cozy Beds) | Inn \+ Cozy Beds Lv. 50 (+25%) | Cottage \+ Cozy Beds Lv. 50 (+40%) | Manor \+ Cozy Beds Lv. 50 (+55%) |
| :---- | :---- | :---- | :---- | :---- |
| **Level 1 (10s Base)** | 10.0s | 8.0s | 7.1s | 6.5s |
| **Level 10 (100s Base)** | 100.0s | 80.0s | 71.4s | 64.5s |
| **Level 20 (200s Base)** | 200.0s | 160.0s | 142.9s | 129.0s |
| **Level 30+ Cap (300s Base)** | 300.0s (5m 00s) | 240.0s (4m 00s) | 214.3s (3m 34s) | 193.5s (3m 14s) |

## **11.6 Hero Rarity, Hiring Cost & Tavern Refresh Scaling**

Rarity stat multipliers scale multiplicatively alongside class evolution, Pioneer Stars, and Royal Guild Skill Tree bonuses, while XP and cottage rent bonuses stack cleanly onto existing hero multipliers. Planned **Weapon & Armor Mastery** (`v0.8`) scales the hero's currently equipped weapon ATK or armor DEF before class/rarity/star multipliers are applied:

Effective Stat \= round(BaseWithLevelAndGear x ClassEvolutionMult x PioneerStarMult x RarityStatMult x SkillTreeMult)

Effective XP Multiplier \= PioneerXpMult x (1.0 \+ RarityXpBonus)

Effective Rent Bonus \= PioneerRentBonus \+ RarityRentBonus

Tavern hiring costs scale gently with current roster size (after the 2 guaranteed starters) and rarity tier so early slots remain brisk while late-game roster expansion stays a meaningful Treasury gold sink. The table below reflects the planned **`v0.7`** rebalance multipliers *(current `v0.6` live build uses `Epic: 2.8x`, `Legendary: 4.5x`, and omits `Mythic`)*:

BaseHireCost \= 50g

HireCost \= round(BaseHireCost x (1.0 \+ max(0, RosterCount \- 2) x 0.15) x RarityCostMultiplier)

| Roster Size (Current) | Common (`1.0x`) | Rare (`1.6x`) | Epic (`3.0x`) | Legendary (`5.5x`) | Mythic (`9.0x`, `v0.7`) |
| :---- | :---- | :---- | :---- | :---- | :---- |
| **2 Heroes (3rd Slot)** | 50g | 80g | 150g | 275g | 450g |
| **4 Heroes (5th Slot)** | 65g | 104g | 195g | 358g | 585g |
| **8 Heroes (9th Slot)** | 95g | 152g | 285g | 523g | 855g |
| **12 Heroes (13th Slot)** | 125g | 200g | 375g | 688g | 1,125g |
| **16 Heroes (17th Slot)** | 155g | 248g | 465g | 853g | 1,395g |

**Charter-Scaled Manual Tavern Refresh Cost & Tavern Buzz Pity** *(Planned `v0.7`)*

Manual refresh cost scales by Town Charter Star Rank and ramps `1.5x` per consecutive manual refresh within a rotation window (`round(BaseRefreshCost * 1.5^ManualRefreshCount)`), resetting on the next natural 45–60s rotation. The **Tavern Buzz** pity bar (`0 / 10`) guarantees 1 slot meets the featured tier on the 10th consecutive manual refresh without rolling it:

| Charter Rank | Base Manual Refresh Cost | 3rd Refresh Cost | 5th Refresh Cost | Tavern Buzz (10th-Refresh) Guarantee |
| :---- | :---- | :---- | :---- | :---- |
| **1-Star (Frontier Camp)** | 25g | 56g | 127g | Rare+ |
| **2-Star (Settled Village)** | 75g | 169g | 380g | Epic+ |
| **3-Star (Bustling Town)** | 250g | 563g | 1,266g | Epic+ |
| **4-Star (Trade Hub)** | 800g | 1,800g | 4,050g | Legendary+ |
| **5-Star (Royal Charter)** | 2,500g | 5,625g | 12,656g | Legendary+ |

# **12\. Persistence, Offline Resume & Cloud Sync Architecture**

This section specifies the canonical persistence, cross-launch offline catch-up, and optional cloud synchronization architecture for **Herding Heroes** across all five supported targets (`iOS`, `Android`, `macOS`, `Windows`, and `Linux`).

## **12.1 Architectural Principles & Phased Rollout**

* **Local-First Source of Truth:** Local disk storage is always the primary source of truth. Players can launch, play, save, and resume offline with zero login wall and zero outbound network calls.
* **Single Kingdom Slot Per Account:** Each local installation and each authenticated cloud account maintains exactly one active kingdom save slot (`user_id` primary key on the backend), aligning cleanly with the infinite Prestige loop.
* **Two-Phase Rollout:**
  * **Phase 1 — Local-First Persistence & Cross-Launch Offline Catch-Up:** Atomic local JSON saves, corruption recovery, schema migrations, and persistent `savedAtUtc` timestamps feeding `OfflineCatchUpSystem` across full app restarts.
  * **Phase 2 — Optional Supabase Cloud Sync:** Opt-in Supabase Auth (starting with Email & Password so dev/testing needs no custom SMTP or deep links; Sign in with Apple + Google Sign-In deferred to a later mobile polish pass) backed by Postgres RLS and optimistic concurrency sync.
* **SOLID / DIP Layer Separation:** Serialization logic remains pure Dart with zero Flutter, Flame, or Supabase imports. Storage and network adapters live behind narrow repository interfaces in a dedicated `lib/persistence/` layer:

```text
lib/
|-- domain/
|   `-- save_snapshot.dart       # Versioned SaveSnapshot DTO, JSON codec, validation, clamping & migrations (pure Dart)
`-- persistence/
    |-- persistence.dart         # Barrel exports
    |-- save_repository.dart     # Abstract LocalSaveStore & CloudSaveStore contracts
    |-- file_save_store.dart     # Atomic local JSON file store (path_provider) with .tmp/.bak rotation
    |-- supabase_save_store.dart # Phase 2 Supabase Auth + Postgres RPC adapter
    `-- sync_coordinator.dart    # Dirty tracking, debounced autosave, lifecycle push & conflict resolution
```

## **12.2 Canonical Save Snapshot Schema (`schemaVersion: 1`)**

By persisting only mutable progression state and IDs while re-hydrating immutable balance definitions from `GameConfig` (`assets/data/v04_config.json`), a full late-game kingdom serializes to roughly **5–15 KB** of compact JSON.

| Domain Group | Durable Persisted State | Normalized / Re-Hydrated on Load |
| :---- | :---- | :---- |
| **Save Envelope** | `schemaVersion`, `saveRevision` (monotonic int), `savedAtUtc` (ISO-8601 UTC), `deviceId`, `checksum` (SHA-256 over canonical payload), `pendingCloudSync` (local flag) | Never trust `checksum` or metadata blindly; recompute & validate on every load |
| **Account Meta (`AccountMetaState`)** | `frontierRank`, `crownSeals`, `lifetimeCrownSealsEarned`, `lifetimeDungeonsCleared`, `totalAbyssalClears`, `skillTree.ranks`, `preservedLandmarks`, `unlockedBiomeBadges` *(Planned `v0.7`–`v1.0`: `recruitedMythicIds`, `starlightPolish`, `relicVault` copy counts & `activeRelicIds`, `deedCounters` & claimed `deedMilestoneIds`)* | Derived multipliers (`enemyStatMultiplier`, `enemyRewardMultiplier`, `SkillTreeBonuses`, active Relic effects, Deed micro-bonuses) recomputed dynamically |
| **Town & Economy (`SimulationEngine`)** | `treasuryGold`, `bossShards`, `charterStarRank`, `activeTownGridSize`, `totalDungeonsCleared`, `apexSovereignDefeated`, `abyssalClearsThisRun`, `wellRestedRemainingSec`, `elapsedSeconds`, `unlockedItemIds`, `researchedSkillIds`, `timeScale`, entity ID sequence counters, pinned Tavern visitor snapshot (and visitor refresh state; `v0.7` adds `tavernBuzzCount`; `v0.9` adds Curio Wagon timer/pinned offer) | Static building/item/skill/camp definitions re-hydrated by ID from `GameConfig`; `layoutVersion` reset to `0` so renderers re-bake cleanly |
| **Buildings (`BuildingState`)** | `id`, `plotId`, `position`, `upgradeLevel`, `housingTier`, `ownerHeroId`, `hasGrandmasterWing`, `rentTimerSec` | Static footprints, base costs, multipliers, and passive income rates re-hydrated from config; `doorGlowRemaining` reset to `0` |
| **Heroes (`HeroEntity`)** | `id`, `name`, `role`, `classId`, `careerGoalClassId`, `rarity` (introduced in `schemaVersion: 2`; `migrateV1ToV2` defaults legacy heroes to `common`), `trait`, `level`, `xp`, `pocketGold`, `potions`, `equippedWeaponId`, `equippedArmorId`, `learnedSkillIds`, `homeBuildingId`, `pioneerStars`, `lifetimeKills`, `heirloomAtkBonus`, `highestWeaponAtkThisRun`, `currentHp`, `currentMp`, `recoveryNapRemaining`, `needsHotCocoaFee` *(Planned `v0.7`–`v0.8`: `heroicQuirkId`, `mythicId`, `weaponMasteryRank`, `armorMasteryRank`)* | Non-knocked-out heroes resume cleanly at the Inn (or their Cottage/Manor) with exact HP/MP/potions/gear/XP/gold intact; knocked-out heroes retain `recoveryNapRemaining` so offline catch-up resolves naps; mid-flight Rescue Cart, aggro locks, and combat VFX timers reset |
| **Dungeons & Wilds** | Per-portal `clearCount` and cooldown timer; player audio preferences (`musicEnabled`, `sfxEnabled`) | Active wild monsters, Golden Wilds timers & camp waves respawn cleanly on load; any in-progress dungeon expedition resets to `idle` and refunds `bonusIncentiveGold` so heroes can never soft-lock in `dungeonCombat`; transient UI selection & camera zoom reset to default |

**Forward Schema Migration Plan (`v0.7` → `v1.0`):**

* `schemaVersion: 3` (`v0.7`): Adds `tavernBuzzCount`, `HeroEntity.heroicQuirkId`, `HeroEntity.mythicId`, and account-level `recruitedMythicIds` (`migrateV2ToV3` defaults missing fields to `0` / `null` / empty).
* `schemaVersion: 4` (`v0.8`): Adds account-level `starlightPolish` and per-hero `weaponMasteryRank` / `armorMasteryRank` clamped to `0..5` (`migrateV3ToV4`).
* `schemaVersion: 5` (`v0.9`): Adds account-level `relicVault` copy counts, `activeRelicIds` (clamped to unlocked pedestal capacity `2..5`), and Traveling Curio Wagon rotation/pin state (`migrateV4ToV5`).
* `schemaVersion: 6` (`v1.0`): Adds account-level `deedCounters`, claimed Deed milestone IDs, and lifetime per-class/economy stat tallies (`migrateV5ToV6`).

**Validation, Clamping & Forward Migrations:**

* `SaveSnapshot.fromJson()` validates every field's runtime type without `dynamic` escapes and clamps all numeric invariants (`treasuryGold >= 0`, `bossShards >= 0`, `crownSeals >= 0`, `charterStarRank` in `1..5`, `frontierRank >= 1`, `pioneerStars` in `0..5`, `level >= 1`, `xp >= 0`, `potions >= 0`, `currentHp >= 0`, `currentMp >= 0`).
* Unknown item, skill, node, or building IDs (e.g., after future content patches) are dropped gracefully rather than throwing.
* A SHA-256 digest over the canonical serialized payload detects partial writes or accidental file corruption; on integrity failure, the loader falls back to the backup slot (`save_v1.bak.json`).
* Sequential pure-Dart migration functions (`migrateV1ToV2`, etc.) upgrade older `schemaVersion` payloads deterministically before hydration.

## **12.3 Phase 1: Local-First Storage & Cross-Launch Offline Catch-Up**

* **Atomic Two-Slot File Storage (`FileSaveStore`):**
  * Stores saves in the platform application support directory via `path_provider` (`save_v1.json`, `save_v1.bak.json`, and staging file `save_v1.tmp`).
  * Writes serialize to `save_v1.tmp`, flush to disk (`flush: true`), rotate the previous verified `save_v1.json` to `save_v1.bak.json`, and atomically rename `save_v1.tmp` over `save_v1.json`.
  * On load, if `save_v1.json` is missing, unreadable, or fails schema/checksum validation, the loader attempts `save_v1.bak.json` before starting a fresh kingdom.
* **Local Save Triggers:**
  1. **High-value mutations (debounced 2s):** Charter promotion, Prestige (`Found a New Charter`), Skill Tree node purchase, building constructed/moved/upgraded, shop item or skill tome unlocked, and Set-Piece/Apex/Abyssal dungeon cleared.
  2. **Periodic dirty autosave:** Every **30 seconds** while the simulation is unpaused and marked dirty.
  3. **Lifecycle transitions:** On `AppLifecycleState.inactive`, `paused`, `hidden`, and `detached` (saving on `inactive`/`paused` is required on iOS/Android because mobile OSes frequently terminate suspended apps without firing `detached`).
* **Cross-Launch Offline Catch-Up:**
  * On startup, after hydrating `SaveSnapshot`, compute `elapsed = nowUtc.difference(snapshot.savedAtUtc)`.
  * Guard against negative clock skew (`elapsed < Duration.zero` is treated as `Duration.zero`) and clamp to the 8-hour ceiling inside `OfflineCatchUpSystem`.
  * Invoke `applyOfflineAbsence(elapsed)` so overnight housing tribute, completed recovery naps, and the 10-minute `Well-Rested` return aura (`+25%` XP/Gold for absences `>= 30 minutes`) work identically across full app restarts and in-memory suspends in `PortraitGameScreen`.

## **12.4 Phase 2: Supabase Backend Schema, RLS & Optimistic Concurrency**

The backend uses a single exposed Postgres table (`public.player_saves`) storing summary columns alongside the `jsonb` snapshot payload so conflict checks never require downloading or parsing full blobs.

```sql
-- Single kingdom save slot per authenticated user.
create table public.player_saves (
  user_id uuid primary key references auth.users(id) on delete cascade,
  schema_version integer not null check (schema_version >= 1),
  save_revision bigint not null default 1 check (save_revision >= 1),
  frontier_rank integer not null default 1 check (frontier_rank >= 1),
  charter_star_rank integer not null default 1 check (charter_star_rank between 1 and 5),
  crown_seals integer not null default 0 check (crown_seals >= 0),
  playtime_seconds double precision not null default 0 check (playtime_seconds >= 0),
  device_id text not null,
  payload jsonb not null check (pg_column_size(payload) <= 262144),
  updated_at timestamptz not null default now()
);

alter table public.player_saves enable row level security;

-- Explicit grants (required when Data API auto-exposure is disabled).
revoke all on table public.player_saves from anon;
grant select, insert, update, delete on table public.player_saves to authenticated;

-- Strict owner-only RLS policies (never use deprecated auth.role()).
create policy "player_saves_select_own"
  on public.player_saves for select
  to authenticated
  using ((select auth.uid()) = user_id);

create policy "player_saves_insert_own"
  on public.player_saves for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

create policy "player_saves_update_own"
  on public.player_saves for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "player_saves_delete_own"
  on public.player_saves for delete
  to authenticated
  using ((select auth.uid()) = user_id);

-- Atomic compare-and-swap upsert RPC preventing silent overwrites across devices.
create or replace function public.upsert_player_save(
  p_expected_revision bigint,
  p_schema_version integer,
  p_frontier_rank integer,
  p_charter_star_rank integer,
  p_crown_seals integer,
  p_playtime_seconds double precision,
  p_device_id text,
  p_payload jsonb
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_user_id uuid := (select auth.uid());
  v_row public.player_saves%rowtype;
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  if p_expected_revision = 0 then
    insert into public.player_saves (
      user_id, schema_version, save_revision, frontier_rank,
      charter_star_rank, crown_seals, playtime_seconds, device_id, payload, updated_at
    )
    values (
      v_user_id, p_schema_version, 1, p_frontier_rank,
      p_charter_star_rank, p_crown_seals, p_playtime_seconds, p_device_id, p_payload, now()
    )
    on conflict (user_id) do nothing
    returning * into v_row;

    if found then
      return jsonb_build_object(
        'status', 'ok',
        'save_revision', v_row.save_revision,
        'updated_at', v_row.updated_at
      );
    end if;
  else
    update public.player_saves
       set schema_version = p_schema_version,
           save_revision = save_revision + 1,
           frontier_rank = p_frontier_rank,
           charter_star_rank = p_charter_star_rank,
           crown_seals = p_crown_seals,
           playtime_seconds = p_playtime_seconds,
           device_id = p_device_id,
           payload = p_payload,
           updated_at = now()
     where user_id = v_user_id
       and save_revision = p_expected_revision
    returning * into v_row;

    if found then
      return jsonb_build_object(
        'status', 'ok',
        'save_revision', v_row.save_revision,
        'updated_at', v_row.updated_at
      );
    end if;
  end if;

  select * into v_row
    from public.player_saves
   where user_id = v_user_id;

  return jsonb_build_object(
    'status', 'conflict',
    'remote', jsonb_build_object(
      'schema_version', v_row.schema_version,
      'save_revision', v_row.save_revision,
      'frontier_rank', v_row.frontier_rank,
      'charter_star_rank', v_row.charter_star_rank,
      'crown_seals', v_row.crown_seals,
      'playtime_seconds', v_row.playtime_seconds,
      'device_id', v_row.device_id,
      'updated_at', v_row.updated_at
    )
  );
end;
$$;

revoke all on function public.upsert_player_save(
  bigint, integer, integer, integer, integer, double precision, text, jsonb
) from public;
grant execute on function public.upsert_player_save(
  bigint, integer, integer, integer, integer, double precision, text, jsonb
) to authenticated;
```

* **Migration Hygiene:** Before committing any Supabase migration, run `supabase db advisors` (CLI v2.81.3+) or MCP `get_advisors` and resolve all security/performance warnings. Keep `upsert_player_save` as `SECURITY INVOKER` so Postgres RLS always applies.

## **12.5 Authentication, Sync Cadence & Conflict Resolution**

* **Guest-First UX:** Zero outbound network calls occur until a player explicitly opts in via **Settings → Cloud Save**. Local play continues seamlessly if the player never signs in or goes offline.
* **Authentication Providers:**
  * **Phase 2 Launch:** **Email & Password** (`signUp` / `signInWithPassword`) via Supabase Auth, working uniformly across `iOS`, `Android`, `macOS`, `Windows`, and `Linux` with zero custom SMTP or deep-link setup (with `Confirm email` disabled during dev/testing).
  * **Future Mobile Polish:** Add **Sign in with Apple** and **Google Sign-In** together for one-tap mobile sign-in (Apple App Store guidelines require Sign in with Apple whenever third-party social login is offered).
* **Cloud Sync Triggers (when signed in):**
  1. **App launch & foreground resume:** Query remote summary columns (`save_revision`, `updated_at`) and compare against local `lastSyncedRevision`.
  2. **High-value milestones (debounced 5s):** Charter promotion, Prestige, Skill Tree purchase, and Dungeon clear.
  3. **Periodic dirty push:** Every **3–5 minutes** while active and dirty.
  4. **On backgrounding (`paused`/`hidden`):** Best-effort push; if offline or interrupted, the local save is already durable and flagged `pendingCloudSync = true` for automatic retry on next launch.
  5. **Manual control:** A **"Sync Now"** button and last-synced status indicator inside Settings.
* **Conflict Resolution Rules (Never Silently Overwrite):**
  * **Fast-Forward Push:** `cloud.save_revision == local.lastSyncedRevision` (or no cloud row exists) and local is dirty → call `upsert_player_save` with `expected_revision`.
  * **Fast-Forward Pull:** Local is clean and `cloud.save_revision > local.lastSyncedRevision` → download remote `payload`, validate, write atomically locally, and hydrate.
  * **Diverged Conflict:** Local is dirty **and** `cloud.save_revision > local.lastSyncedRevision` (e.g., offline play on two devices) → surface a side-by-side **Conflict Picker** modal comparing `Frontier Rank`, `Charter ★`, `Crown Seals`, `Playtime`, and `Last Saved` so the player explicitly selects **"Keep This Device"** or **"Load Cloud Save"**.

## **12.6 Security, Privacy & Transport Hardening (`AGENTS.md` Compliance)**

* **Zero Secrets in Git or Client Binaries:** Inject non-secret configuration (`SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`) via `--dart-define-from-file=dart_defines.json` (gitignored in `.gitignore`). Never commit `.env` files, keys, or ship a `service_role` / secret key in the client binary.
* **Post-Quantum-Ready Transport:** On Phase 2 integration, pass platform-native HTTP clients (`cupertino_http` on Apple platforms, `cronet_http` on Android) into `Supabase.initialize(httpClient: ...)` so OS-level Network.framework / BoringSSL negotiates hybrid post-quantum TLS (`X25519MLKEM768`) automatically. Keep certificate validation strictly enabled and enforce HTTPS-only URLs.
* **Auth & Session Safety:** Never use `user_metadata` claims for authorization. Store Supabase session tokens via platform-secure storage, and guard verbose sync logs behind `kDebugMode`.
* **In-App Account Deletion (App Store Guideline 5.1.1(v) & GDPR):** Provide a **Delete Cloud Account** action inside Settings that signs out / revokes local sessions first and invokes a server-side Supabase Edge Function to delete the user's `auth.users` record (cascading automatically to `public.player_saves`). Local play remains intact if the user chooses to keep their device save.

## **12.7 Automated Verification Plan**

* **Phase 1 Tests:**
  * `test/domain/save_snapshot_test.dart` — full export/import round-trip covering Prestige ranks, Royal Skill Tree ranks, Pioneer Stars & Heirloom bonuses, cottages/manors, hero gear/skills/naps, dungeon cooldowns, strict bounds clamping, unknown-ID dropping, SHA-256 mismatch detection, and negative clock skew handling.
  * `test/persistence/file_save_store_test.dart` — atomic `.tmp` → `save_v1.json` replacement, `.bak.json` rotation, and automatic fallback when the primary file is truncated or corrupted.
* **Phase 2 Tests:**
  * `test/persistence/sync_coordinator_test.dart` — deterministic tests against a fake `CloudSaveStore` verifying fast-forward push/pull, conflict detection without silent overwrite, debounced milestone triggers, and `pendingCloudSync` offline retry recovery.
  * **Supabase Integration Check:** Verify RLS isolation across two distinct test accounts (confirming cross-user `SELECT`/`UPDATE`/`DELETE` return empty/rejected), test `upsert_player_save` optimistic conflict behavior, and run `supabase db advisors` with zero unresolved security findings.

