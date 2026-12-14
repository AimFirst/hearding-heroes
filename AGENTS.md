# AGENTS.md — Engineering & Architecture Guidelines for Herding Heroes

You are working on **Herding Heroes** (`herding_heroes`), a mobile-first portrait (9:16) cozy indirect-control kingdom simulator built with **Flutter (Impeller)**, **Flame (`^1.38.0`)**, and **Provider (`^6.1.0`)**.

Follow these engineering standards on every task. Do not take shortcuts, silence warnings, or hardcode temporary hacks.

## Canonical Design References
- **Full Game Design Document:** `docs/GDD.md`
- **Active Prototype Specification:** `docs/V01_SPEC.md`
- **Feature Progress Tracker:** `ROADMAP.md`

---

## 1. Core Design & SOLID Principles

- **Single Responsibility (SRP):** Keep domain logic, rendering/VFX, UI state binding, and widget presentation strictly separated. A class should have one clear reason to change.
- **Open/Closed (OCP):** Design systems for expansion. Drive entity stats, shop catalogs, skill tomes, building upgrades, and enemy archetypes from JSON data (`assets/data/*.json`) and polymorphic role/ability strategies rather than sprawling `switch` blocks.
- **Liskov Substitution (LSP):** All combat roles, abilities, and building upgrade tracks must honor their base contracts cleanly without special-case runtime type checks.
- **Interface Segregation (ISP):** Expose narrow, read-only interfaces or view models to UI drawers rather than passing mutable simulation engines into Flutter widgets.
- **Dependency Inversion (DIP):** High-level simulation rules (`lib/domain/`) must never depend on Flame rendering components (`lib/game/`) or Flutter UI (`lib/ui/`). Dependencies point strictly inward toward `lib/domain/`.

---

## 2. Strict Layer Boundaries & Tech Stack Rules

1. **Pure Dart Domain (`lib/domain/`):**
   - **ZERO imports** from `package:flutter` or `package:flame`.
   - All simulation ticks, hero AI state machines, combat math, economy transactions, and timers must run deterministically against an explicit `double dt` step so headless `flutter test` suites can simulate multi-minute runs in milliseconds.
2. **Code-First Flame World (`lib/game/`):**
   - Build all worlds, cameras, modular paper-doll components, particle bursts, and GLSL fragment shaders in pure Dart code. Do not use binary map editors (`.tmx`/`.tmj`) or manual GUI scene files.
   - Components interpolate and render state owned by `lib/domain/`; never duplicate authoritative HP, gold, or cooldown state inside Flame components.
   - Every visual sprite/building/monster must include a procedural `Canvas` fallback renderer so the game compiles and runs cleanly even if PNG/SVG files are missing from `assets/sprites/`.
3. **UI & State Binding (`lib/state/`, `lib/ui/`):**
   - Use **`provider` + `ChangeNotifier`** exclusively for reactive UI state (`TownViewModel`). Do **not** introduce Riverpod, BLoC, or third-party ECS packages.
   - Keep `lib/ui/` focused on portrait HUD overlays, contextual bottom drawers, and custom painters.

---

## 3. Code Quality, Typing & No-Shortcuts Policy

- **Strict Static Typing:** `analysis_options.yaml` enforces `strict-casts`, `strict-inference`, and `strict-raw-types`. Never use `dynamic`, unsafe casts (`as`), or `// ignore:` lint suppressions to bypass type errors.
- **Root-Cause Fixes Only:** When a bug or test failure occurs, diagnose and fix the underlying state transition or invariant in `lib/domain/`—never patch symptoms in the UI or rendering layer.
- **Data-Driven Configuration:** Keep tuning numbers (costs, scaling multipliers, HP/ATK stats, cooldowns, XP curves) inside `assets/data/*.json` rather than scattering magic numbers in Dart files.
- **Barrel Files & Self-Documenting Code:**
  - Maintain barrel export files (`lib/domain/domain.dart`, `lib/game/game.dart`, `lib/state/state.dart`, `lib/ui/ui.dart`) whenever adding, renaming, or removing files.
  - Include a concise `///` doc-comment at the top of every public class describing its responsibility.

---

## 4. Feature Tracking & Definition of Done

Before considering any task complete, verify all of the following:

1. **Scope Check:** Confirm the change aligns with the active milestone in `ROADMAP.md` and does not pull in out-of-scope systems prematurely.
2. **Unit Tests:** Add or update deterministic headless unit tests under `test/domain/` covering new simulation rules, edge cases (such as `0g` recovery fee waivers or flee thresholds), and invariants (no negative gold or HP).
3. **Static Analysis & Test Gate:** Run both commands and ensure zero warnings or errors:
   - `dart analyze --fatal-infos`
   - `flutter test`
4. **Roadmap Sync:** Update `ROADMAP.md` in the same commit, marking completed items `[x]` with a reference to the test file or config entry that verifies them.