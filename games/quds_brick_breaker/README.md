# Quds Brick Breaker Pro (`v3.0.0`) — مُحطّم القوالب برو

A 100% pure-Quds high-performance 2D arcade Brick Breaker package (`org.quds.brick_breaker`) running offline across Android, iOS, Web, Windows, macOS, and Linux via Quds Player (`quds:ui`, `quds:storage`, `quds:runtime`).

## Highlights in `v3.0.0`

- **Real-Time Zero-Wave Physics (`rt.nowMs()` Drag-Synced CCD)**:
  - Sub-stepped continuous collision detection (`subDt <= 8.5ms`, `1..4` substeps per frame) driven by true wall-clock elapsed time (`rt.nowMs()`).
  - Physics advances seamlessly on **both** `game_tick` (`16ms` ticker) **and** `arena_drag`, completely eliminating wavy/stuttering ball trajectories during rapid paddle dragging (`maxDev = 0.0000` across interleaved drag/tick linearity tests).
  - Exact circle-to-AABB **Minimum Translation Vector (MTV) push-out** on brick impacts, strict speed conservation, paddle contact-offset reflection angles, anti-horizontal/vertical loop guards, and optional **Ball-to-Ball elastic collisions**.
- **High-Density `18×16` Spatial Brick Grid (`288` Tiny Square Cells)**:
  - Flat parallel arrays (`gridTypes`, `gridHp`, `gridRegen`) enable **O(1)** collision checks (`1..4` cells per ball) and **60+ FPS** rendering (`~11.6ms` tick / `~13.0ms` drag on 208 micro-bricks).
  - **120 Deterministic Levels across 10 Worlds** with **BFS Reachability Validation** guaranteeing every destructible brick is reachable:
    1. Narrow-Gate Vaults · 2. Spiral Vortices · 3. Nested Chambers · 4. Geometric Mandalas · 5. `18×16` Pixel Art · 6. Twin Citadels · 7. Micro Labyrinths · 8. Portal Chambers · 9. Kinetic Corridors · 10. Grand Matrices.
- **10 Brick Types & 13 Power-Ups**:
  - Bricks: Normal, Armored (multi-HP), Indestructible Steel, Explosive (5×5 shockwave), Regenerating, Reward, Multiplier, Linked Portal Pairs, Kinetic Moving Bricks, and Chain-Reaction Cross Surge.
  - Power-Ups (collectible capsules + quick dock + active countdown pills): `x3 Balls`, `+3 Balls`, `Giant Ball`, `Fireball`, `Laser Paddle`, `Blast`, `Wide Paddle`, `Slow-Mo`, `Magnet`, `Safety Floor`, `Homing Ball`, `Freeze`, and `Black Hole`.
- **Upgraded `18×14` Interactive Level Editor**:
  - Brush, Line, Rectangle, Circle, and **BFS Flood-Fill** tools, Mirror symmetry, Undo/Redo stacks, Random generator, `QBB3:` export code, and instant playtesting.
- **Full Progression & Customization**:
  - All 11 screens (Main Menu, 120 Levels, Gameplay, Pause, Victory, Game Over, Shop & Permanent Upgrades, Achievements, Statistics, Settings, Level Editor), 5 themes (Dark, Neon, Light, Retro, AMOLED), 5 paddle skins, 5 ball skins, Live FPS/ms Performance Overlay toggle, Haptic feedback, and Arabic (RTL) + English (LTR).

## Build & Verification

```bash
# Build signed .qapp + run 10/10 E2E, linearity, reachability & 60-FPS benchmark
dart --packages=.dart_tool/package_config.json run /home/antigravity/MohammedAsaadAsaad/quds-apps/games/quds_brick_breaker/scripts/build_brick_breaker_qapp.dart

# Verify 0 Flutter overflow across 412x860, 360x640, 840x420 (AR & EN)
flutter test /home/antigravity/MohammedAsaadAsaad/quds-apps/games/quds_brick_breaker/scripts/verify_brick_breaker_ui_test.dart
```
