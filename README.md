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
```

## CI/CD, Web & Releases

GitHub Actions automates verification, web deployment, and multi-platform builds:

- **CI & Web Deploy** (`.github/workflows/ci.yml`): Runs `dart analyze --fatal-infos` and `flutter test` on every push and PR to `main`, builds the Web release, and deploys `main` to GitHub Pages.
- **Build & Release All Targets** (`.github/workflows/release.yml`): Runs on version tags (`v*`) or manual dispatch (`workflow_dispatch`). Builds Web, Android (`.apk` / `.aab`), Linux (`x64`), Windows (`x64`), macOS, and unsigned iOS bundles, generates `SHA256SUMS.txt`, and publishes them to a GitHub Release when triggered by a tag.

### Repository Configuration

- **GitHub Pages:** In **Settings -> Pages**, set **Source** to **GitHub Actions**.
- **Supabase Cloud Sync (Optional):** Add repository variables `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` under **Settings -> Secrets and variables -> Actions -> Variables**. When unset, builds run offline/local-only with graceful fallback.
- **Custom Web Base Path (Optional):** Set `WEB_BASE_HREF` (defaults to `/<repo-name>/` for GitHub Pages project sites; set to `/` for custom domains).

### Cutting a Release

```bash
git tag v0.5.0
git push origin v0.5.0
```