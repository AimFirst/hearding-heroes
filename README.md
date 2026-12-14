# Herding Heroes

A cozy, mobile-first (9:16 portrait) indirect-control fantasy kingdom simulator inspired by *Majesty* and *Dungeon Village*. Build and upgrade a self-sustaining adventure town, nudge autonomous chibi heroes with Priority Bounties and Guild Hall skill tomes, watch them fight in the Perimeter Wilds, and rescue knocked-out heroes via the invulnerable Inn Rescue Cart—with zero permadeath and zero predatory monetization.

---

## Design docs


## Architecture Overview

The codebase enforces strict separation between simulation, rendering, and mobile UI:

```text
herding_heroes/
├── AGENTS.md                  # AI coding agent rules, SOLID standards & Definition of Done
├── README.md                  # Project overview & developer workflow
├── ROADMAP.md                 # Living feature checklist tracked against GDD & prototype milestones
├── analysis_options.yaml      # Strict Dart static analysis rules
├── pubspec.yaml               # Flutter, Flame, flame_svg & Provider dependencies
├── assets/
│   ├── data/                  # Data-driven JSON tuning tables (v01_config.json)
│   ├── shaders/               # Custom GLSL fragment shaders (glow_aura, ice_tint, hit_flash)
│   └── sprites/               # 2D chibi cutouts & SVGs (with procedural Canvas fallbacks)
├── lib/
│   ├── domain/                # Pure Dart simulation core (zero Flutter/Flame dependencies)
│   ├── game/                  # Flame diorama world, camera, paper-doll sprites & VFX
│   ├── state/                 # ChangeNotifier + Provider view models bridging domain to UI
│   ├── ui/                    # Portrait HUD bar & contextual bottom inspection drawers
│   └── main.dart              # App entry point & dependency wiring
├── test/
│   └── domain/                # Fast headless simulation, combat & economy unit tests
└── tools/
    └── asset_pipeline/        # Python background-removal & sprite-trimming scripts