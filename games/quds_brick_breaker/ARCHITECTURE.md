# Quds Brick Breaker Pro — Architecture Documentation

## 1. Layered Modular Architecture

The application strictly separates high-frequency real-time simulation and batched rendering from declarative UI, progression, and persistence:

| Module | Location | Responsibility |
|---|---|---|
| **Typed Entity & Config Layer** | `quds_codepush_flutter/lib/src/arcade_engine/arcade_types.dart` | `BrickType` (10 types), `PowerUpSpec` (13 power-ups with costs/durations/cooldowns/stacking), `ArcadeThemePalette` (5 themes), `ArcadeLevelData` (compact RLE JSON codec) |
| **Procedural Level & BFS Layer** | `quds_codepush_flutter/lib/src/arcade_engine/arcade_levels.dart` | 120 deterministic campaign levels across 10 archetypes, Daily/Endless/Survival/10K Stress generators, and BFS reachability validator & auto-repair |
| **Fixed-Timestep CCD Physics Engine** | `quds_codepush_flutter/lib/src/arcade_engine/arcade_physics.dart` | 120 Hz fixed-timestep loop, swept Continuous Collision Detection (CCD), O(1) grid indexing, spatial-hash O(N) ball-to-ball collisions, typed object pools (600 balls, 1,200 particles, 80 lasers, 32 drops, 28 rings), paddle AI & angle deflection, anti-stuck/anti-loop guards |
| **Batched GPU Renderer** | `quds_codepush_flutter/lib/src/arcade_engine/arcade_renderer.dart` | `ArcadeBrickLayerCache` (`ui.Picture` static layer), `ArcadeArenaPainter` (`CustomPainter`), zero per-brick Flutter widgets, velocity trails, adaptive particle density, screen shake, live FPS/physics HUD |
| **Procedural Audio & Haptics** | `arcade_audio.dart` + `QudsArcadeAudioEngine.kt` | Pure 16-bit PCM WAV synthesis for SFX (ascending combo pitch) & ambient synth BGM, low-latency Android `SoundPool` bridge (`quds.runtime/arcade_audio`), desktop fallback, configurable `HapticFeedback` |
| **Interactive Gameplay Widget** | `grid_arcade_widget.dart` (`ui.gridArcade`) | Zero-rebuild Flutter `Ticker` loop, touch-drag + mouse hover/drag + keyboard (`Left`/`Right`/`A`/`D`/`Space`/`P`), throttled milestone/HUD events |
| **Interactive Level Editor Widget** | `grid_editor_widget.dart` (`ui.gridEditor`) | Brush, Line, Rect, Circle, Polygon, Flood-Fill, Entrance Carve, Symmetry Mirror, 50-step Undo/Redo, live BFS reachability badge, JSON export/import & instant playtest |
| **Quds App Shell & 11 Screens** | `games/quds_brick_breaker/src/main.quds` | All 11 screens (Menu, 120-Level Select, Gameplay HUD & 13-Power Dock, Pause, Win, Game Over, Shop, Achievements, Stats/Benchmark, Settings, Editor), Star economy, auto-save JSON storage (`rt.writeFile`) |

## 2. Memory & Performance Strategy
- **Zero Per-Brick Widgets:** Bricks are stored in flat `Uint8List` arrays (`brickTypes`, `brickHp`, `brickMaxHp`, `brickColor`) indexed by `row * cols + col`. A 10,600-brick level consumes ~53 KB total RAM.
- **Zero-Allocation Hot Loop:** Balls, particles, lasers, drops, shockwave rings, and the spatial hash table for ball-to-ball collisions all live in pre-allocated `Float32List` / `Uint8List` / `Int32List` pools.
- **Dirty-Cached Static Rendering:** `ArcadeBrickLayerCache` records the brick grid into a `ui.Picture` only when `bricksDirty == true` or theme changes, reducing static 10,000-brick rendering to a single `Canvas.drawPicture` call.
- **Anti-Tunneling Swept CCD:** Each ball computes `subSteps = ceil((speed * dt) / (0.42 * min(ballRadius, min(cellW, cellH))))`, preventing fast balls from passing through thin 1-cell barriers even on `100×106` micro-brick grids.
- **Deterministic BFS Reachability Validation:** Every generated level runs BFS from the bottom launch row across empty cells, destructible bricks, and paired teleporters to verify 100% of required bricks are reachable (auto-carving 2-cell doorways through blocking steel walls if needed).
