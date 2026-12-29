# مُحطّم القوالب برو 10K — Quds Brick Breaker Pro

- **Package ID:** `org.quds.brick_breaker`
- **Version:** `v1.1.0`
- **Requires:** Quds Player `v2.29.1+` (Android, iOS, Web, Windows, macOS, Linux)
- **Offline Gameplay:** 100% offline — zero network dependencies
- **Capabilities:** Required: `storage` | Optional: `clipboard_write`

## Overview
A production-ready, high-performance 2D arcade Brick Breaker built for **60/120 FPS** gameplay with **10,000+ micro-bricks per level** and **500+ simultaneously active balls** powered by swept Continuous Collision Detection (CCD), O(1) spatial grid indexing, cached `ui.Picture` static brick layers, zero-allocation typed entity pools, calm warm-start speed curve (`0.84× -> 1.00× -> 1.12×`), and live Ball Speed presets (`0.75×` / `1.0×` / `1.3×`).

## Key Features
- **10 Brick Types:** Normal, Reinforced (multi-hit), Steel (indestructible), Explosive (radial blast), Regenerating, Reward (stars + drops), Multiplier (+2 balls on break), Teleporter (paired portals A↔B), Moving (patrol paths), and Chain-Reaction (cascading destruction).
- **13 Power-Ups:** `x3 Balls`, `+3 Balls`, `Giant Ball`, `Fireball`, `Laser Paddle`, `Explosion`, `Wide Paddle`, `Slow Motion`, `Magnetic Paddle`, `Safety Floor`, `Homing Ball`, `Freeze`, and `Black Hole` — with configurable star costs, durations, cooldowns, and stacking caps.
- **120 Deterministic Playable Levels (10 Worlds):** Narrow Funnels, Spiral Vortices, Nested Vaults, Geometric Mandalas, Pixel Art Vaults, Symmetrical Citadels, Micro-Brick Mazes, Portal Chambers, Steel Labyrinths, and Mega 10K Formations — all validated via BFS reachability.
- **Extra Game Modes:** Daily Challenge (date-seeded), Endless Waves, Survival Siege, and 10,000-Brick / 500-Ball Stress Arena.
- **Integrated Level Editor:** Brush, Line, Rectangle, Circle, Polygon, Flood-Fill, Entrance Carve, Eraser, Horizontal/4-Way Symmetry, 50-step Undo/Redo, Live BFS Reachability Badge, JSON Export/Import, Random Generator, and 1-Tap Playtest.
- **5 Visual Themes & Cosmetics:** Dark, Light, Neon, Retro, AMOLED + 5 unlockable Paddle Skins + 5 unlockable Ball Skins.
- **Procedural Audio & Haptics:** Original 16-bit PCM synthesized SFX (ascending combo pitch) + ambient synth BGM + configurable haptics.
- **All 11 Screens:** Main Menu, Level Selection, Gameplay, Pause, Level Complete, Game Over, Power-Up & Upgrade Shop, Achievements, Statistics & Real-Device Benchmark, Settings, and Level Editor.

## Measured Performance Benchmark (10,400 Bricks · 528 Peak Balls)
Verified by automated Dart/Flutter test suite (`packages/quds_codepush_flutter/test/arcade_engine_test.dart`):
- **Initial Bricks:** `10,400`
- **Peak Simultaneous Balls:** `528` (CCD swept substeps enabled)
- **Simulated Frames:** `120` (`2.0 s` continuous combat)
- **Average Physics Time / Frame:** **`0.931 ms`** (`< 16.67 ms` 60-FPS budget and `< 8.33 ms` 120-FPS budget!)
- **Static Brick Render Strategy:** Single GPU `Canvas.drawPicture` call when brick grid is unchanged; dirty re-bake only on hit/break.

## Build & Verification Commands
```bash
# 1. Run Engine Unit, CCD, BFS-120, Power-Up & 10K/500-Ball Benchmark Tests
cd quds_lang/packages/quds_codepush_flutter
flutter test test/arcade_engine_test.dart

# 2. Build, Ed25519-Sign & Run 10/10 E2E Tests for .qapp
cd quds_lang
dart --packages=.dart_tool/package_config.json ../quds-apps/games/quds_brick_breaker/scripts/build_brick_breaker_qapp.dart

# 3. Run Flutter Zero-Overflow UI Tests Across All 11 Screens & 5 Themes
cd quds_lang/packages/quds_codepush_flutter
flutter test ../../quds-apps/games/quds_brick_breaker/scripts/verify_brick_breaker_ui_test.dart
```
