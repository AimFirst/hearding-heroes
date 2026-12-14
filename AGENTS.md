# AGENTS.md — Architecture, Security & Engineering Guidelines for Herding Heroes

You are working on **Herding Heroes** (`herding_heroes`), a mobile-first portrait (`9:16`) cozy indirect-control kingdom simulator built with **Flutter (Impeller)**, **Flame (`^1.38.2`)**, and **Provider (`^6.1.6`)**, targeting `iOS`, `Android`, `macOS`, `Windows`, and `Linux`.

## Canonical Design References
- **Full Game Design Document:** `docs/GDD.md`
- **Active Prototype Specification:** `docs/V01_SPEC.md`
- **Feature Progress Tracker:** `ROADMAP.md`

Follow these standards on every task. Do not take shortcuts, silence warnings, or ship insecure patterns.

---

## 1. Core Design & SOLID Principles

- **Single Responsibility (SRP):** Keep domain simulation (`lib/domain/`), Flame rendering/VFX (`lib/game/`), reactive UI state (`lib/state/`), and Flutter presentation (`lib/ui/`) strictly separated.
- **Open/Closed (OCP):** Drive stats, shop catalogs, skill tomes, building upgrades, and enemy archetypes from JSON data (`assets/data/*.json`) and polymorphic role/ability strategies rather than sprawling `switch` blocks.
- **Liskov Substitution (LSP):** All combat roles, abilities, and building upgrade tracks must honor their base contracts cleanly without special-case runtime type checks.
- **Interface Segregation (ISP):** Expose narrow, read-only view models (`TownViewModel`) to Flutter drawers rather than passing mutable simulation engines into UI widgets.
- **Dependency Inversion (DIP):** High-level simulation rules (`lib/domain/`) must have **zero imports** from `package:flutter` or `package:flame`. Dependencies point strictly inward toward `lib/domain/`.

---

## 2. Security, Public Repository & Supply-Chain Hardening

This repository is **public**, and compiled client binaries can be unpacked and inspected. Enforce these security rules at all times:

1. **Zero Secrets in Git or Client Binaries:**
   - **NEVER** commit API keys, tokens, signing keystores (`.jks`, `.keystore`, `.p12`, `.mobileprovision`), `.env` files, `dart_defines.json`, or credentials to Git.
   - **NEVER** hardcode secrets in Dart source code. If future milestones require build-time configuration, inject non-secret values via `--dart-define` / `--dart-define-from-file` (with define files gitignored) and keep sensitive secrets strictly server-side.
   - Verify `.gitignore` covers secret, keystore, and local environment patterns before committing.
2. **Latest Dependencies & Supply-Chain Auditing:**
   - Always target the **latest stable versions** of vetted `pub.dev` packages (`flame: ^1.38.2`, `flame_svg: ^2.0.0`, `provider: ^6.1.6`, `flutter_lints: ^5.0.0`) and keep `pubspec.lock` committed so dependency graphs remain reproducible and auditable.
   - Before adding or upgrading any package, check `flutter pub outdated`, verify package health/maintenance, and remove any unused dependencies to minimize supply-chain attack surface.
   - Keep the Flutter and Dart SDKs current (`Dart 3.12+` / `Flutter 3.41+`) to retain symlink-hardened `pub` package extraction fixes.
3. **Post-Quantum & Transport Cryptography Readiness:**
   - Keep v0.1 offline-first with zero outbound network calls.
   - When future versions add cloud sync, leaderboards, or store receipt verification, use platform-native HTTP clients (`cupertino_http` on Apple platforms, `cronet_http` on Android) so OS-level BoringSSL / Network.framework negotiates hybrid post-quantum TLS key exchange (`X25519MLKEM768`) automatically rather than relying on classical-only defaults.
   - Never disable certificate validation (`badCertificateCallback` must never return `true`), enforce HTTPS-only connections, and never write custom cryptographic algorithms.
4. **Input Validation, Save Integrity & Runtime Safety:**
   - Validate schemas and clamp numeric bounds on all parsed JSON configs (`assets/data/*.json`) and local save files so malformed or tampered data cannot cause crashes, negative balances, or infinite loops.
   - Never use dynamic code execution, `eval`, or untrusted WebView JavaScript channels.
   - Guard verbose debug logs behind `kDebugMode` so release builds (`flutter build --obfuscate --split-debug-info`) do not leak internal state.

---

## 3. Performance & 60 FPS Mobile/Desktop Guidelines

- **Pre-Cache Assets & Shaders:** Load all PNG sprites, SVGs, and `FragmentProgram` GLSL shaders (`assets/shaders/*.frag`) once during `onLoad()`. Never perform disk I/O or shader compilation inside `update(double dt)` or `render(Canvas canvas)`.
- **Zero Per-Frame Garbage Collection Churn:** Avoid allocating `Paint`, `TextPainter`, `Shader`, `Rect`, or temporary collections inside hot `update` / `render` loops; reuse cached objects.
- **Bounded VFX & Throttled UI:** Cap active particle bursts and floating damage/bark components, and throttle `TownViewModel` `notifyListeners()` updates to ~10 Hz rather than rebuilding Flutter widgets at 60 FPS.
- **Deterministic Simulation Tick:** Keep `lib/domain/` allocation-light and deterministic against explicit `double dt` steps so headless unit tests simulate multi-minute runs in milliseconds.

---

## 4. Automated Asset Generation & Procedural Fallbacks

- **Built-In Asset Generation:** Use Antigravity's built-in image generation subagent (Nano Banana 3) to generate 2D chibi cutout PNGs (heroes, modular headgear/weapons, monsters, and town buildings) directly on **transparent backgrounds** into `assets/sprites/`. Pass an existing sprite as a visual reference when generating new assets to maintain consistent ink outlines and proportions.
- **Procedural Canvas Fallbacks:** Every component in `lib/game/` must check whether its sprite is loaded and gracefully fall back to styled `Canvas` vector shapes if an image asset is not yet present, ensuring the app compiles and runs at every stage.

---

## 5. Code Quality, Typing & Definition of Done

- **Strict Static Typing:** `analysis_options.yaml` enforces `strict-casts`, `strict-inference`, and `strict-raw-types`. Never use `dynamic`, unsafe casts, or `// ignore:` lint suppressions.
- **Root-Cause Fixes Only:** Diagnose and fix simulation bugs at their root in `lib/domain/`—never mask state bugs in the UI or rendering layer.
- **Barrel Files & Doc-Comments:** Keep barrel exports (`lib/domain/domain.dart`, `lib/game/game.dart`, `lib/state/state.dart`, `lib/ui/ui.dart`) up to date and place a concise `///` doc-comment on every public class.

### Definition of Done (Required Before Completing Any Task)
1. **Security & Diff Check:** Confirm no secrets, keys, `.env` files, or debug backdoors appear in `git status` or `git diff`.
2. **Unit Tests:** Add or update deterministic headless tests in `test/domain/` covering new simulation behavior, edge cases (`0g` recovery waivers, flee thresholds), and invariants (`gold >= 0`, `hp >= 0`).
3. **Static Analysis & Test Gate:** Run both commands and ensure zero warnings or errors:
   - `dart analyze --fatal-infos`
   - `flutter test`
4. **Roadmap Sync:** Update `ROADMAP.md` in the same commit, marking completed items `[x]` with a reference to the test file or config key that verifies them.