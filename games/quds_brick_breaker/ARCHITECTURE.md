# Quds Brick Breaker Pro `v3.0.0` — Architecture

`org.quds.brick_breaker` is implemented 100% in pure Quds (`src/main.quds`) using only generic platform modules (`quds:ui`, `quds:storage`, `quds:runtime`), with zero game-specific native/Dart hooks.

## Modular Breakdown (`src/main.quds`)

1. **Core Math & Deterministic RNG** (`idiv`, `clampD`, `clampI`, `sqrtApprox`, `nextRng`)
2. **Catalogs & O(1) Color Tables** (`WORLDS`, `POWER_SPECS`, `BRICK_SPECS`, `THEMES_META`, `PADDLE_SKINS`, `BALL_SKINS`, `ACHIEVEMENTS`, `ROW_FILLS`, `ROW_EDGES`)
3. **State & Persistent Storage** (`defaultState`, `hydrateState`, `saveProgress` via `quds:storage`)
4. **High-Density `18×16` Spatial Grid Level Generator & BFS Validator**:
   - `pickWorldCell` + `pixelArtBrick` generate 120 deterministic micro-brick formations (`5.0 × 5.0` square cells over `x ∈ [5..95], y ∈ [58..138]`).
   - `validateLevelReachability` executes a 4-neighbor BFS (+ portal teleport edges) from the open flight zone and downgrades blocking steel cells if any destructible brick is unreachable.
5. **Real-Time Sub-Stepped CCD Physics Engine (`advancePhysicsToNow`)**:
   - Driven by monotonic `rt.nowMs()` wall-clock delta (`dtMs` clamped to `[1..48]ms`), invoked on both `game_tick` (`16ms`) and `arena_drag` so finger dragging never stalls or warps ball trajectories.
   - Subdivided into `1..4` equal CCD steps (`subDt <= 8.5ms`).
   - **O(1) Grid Collision**: Converts ball AABB `[x±r, y±r]` directly into `[r0..r1] × [c0..c1]` (`1..4` cells), picks nearest overlap, applies exact **MTV penetration push-out**, reflects velocity along face/corner normal, and enforces `[minSpd..maxSpd]` + anti-horizontal/vertical loop guards via `enforceBallSpeed`.
   - Framerate-independent millisecond timers (`tGiant`, `tFire`, `tLaser`, `tWide`, `tSlow`, `tMagnet`, `tShield`, `tHoming`, `tFreeze`, `tBlackHole`), moving bricks, linked portal cooldowns, regenerating bricks, optional ball-to-ball elastic collisions, expanding shockwaves, and sparks.
6. **Minimalist 2D Canvas Renderer (`buildArenaCanvas`)**:
   - Emits 1 rounded square `ui.drawRect` per normal brick and minimal geometric glyphs only on special bricks (`t >= 2`), keeping draw lists lightweight (`~220–280` shapes) for sustained 60+ FPS (`11.6ms` tick / `13.0ms` drag in worker-resident `dispatchActionFast`).
   - True 3-stage physics-synced velocity ball trails, active buff countdown pills, and optional Live Performance Overlay (`FPS · ms · bricks · balls`).
7. **Interactive `18×14` Level Editor**:
   - Brush, Line, Rect, Circle, BFS Flood-Fill, Mirror symmetry, 16-deep Undo/Redo stacks, `QBB3:` export format, and instant playtesting.
8. **11 UI Screens & Async Action Dispatcher** (`render`, `onAction`, event-gated `rt.haptic`).
