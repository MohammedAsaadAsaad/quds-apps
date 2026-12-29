# هجوم المجرة — Galactic Assault

- **Package ID:** `org.quds.galactic_assault`
- **Version:** `v1.0.0`
- **Requires:** Quds Player `v2.31.0+` (Android, iOS, Web, Windows, macOS, Linux)
- **Offline Gameplay:** 100% offline — zero network dependencies
- **Localization:** Full Arabic (`RTL`) & English (`LTR`) UI

## Overview
A production-ready, visually realistic 2.5D sci-fi space combat game powered by Quds Player's fixed-timestep `ui.spaceCombat` engine with GPU-cached metallic spacecraft sprites, multi-layer parallax cosmic environments, spatial grid collision partitioning, and 60/120 FPS performance.

## Core Content & Systems
- **20 Original Playable Spacecraft (8 Classes):** Light Fighters, Interceptors, Heavy Fighters, Bombers, Stealth Ships, Battle Cruisers, Experimental, and Legendary hulls — each with 11 configurable attributes, unique silhouette, special ability, and visually evolving upgrade tiers.
- **32 Original Weapons (15 Archetypes):** Plasma Cannons, Laser Beams, Rapid-Fire Guns, Homing Missiles, Guided Rockets, Ion Cannons, Railguns, Energy Pulses, Chain Lightning, Explosive Shells, Orbital Strikes, EMP Disruptors, Gravity Wells, Companion Drones, and Defensive Turrets — with Dual-Slot Primary & Secondary loadouts.
- **24 Enemy Archetypes (12 Roles):** Scouts, Attack Fighters, Armored Frigates, Kamikaze Drones, Stealth Cloakers, Shield Generators, Drone Carriers, Missile Launchers, Nano-Repair Ships, Elite Commanders, Bio-Mechanical Aliens, and Massive Battleships.
- **20 Multi-Phase Boss Encounters:** Destructible left & right wing turrets, defensive energy shields, exposed weak-point cores, evolving 3-phase attack scripts, summoned reinforcements, cinematic entrance warnings, and cascading multi-stage destruction sequences.
- **12 Parallax Cosmic Regions & 150 Original Campaign Missions:** Earth Orbit, Asteroid Belt, Deep Space Void, Planetary Atmosphere, Frozen Worlds, Volcanic Frontier, Alien Space Stations, Abandoned Civilizations, Black Hole Horizon, Chromatic Nebulas, Hostile Star System, and Ancient Cosmic Structures.
- **10 Game Modes:** Story Campaign, Endless Survival, Boss Rush, Time Attack, Daily Mission, Weekly Challenge, Elite Difficulty, Hardcore Mode, Procedural Missions, and Training Mode.
- **13 Collectible Power-Ups:** Triple Shot, Rapid Fire, Invincibility, Shield Restore, Health Restore, Damage Multiplier, Missile Barrage, Companion Drones, Time Slowdown, Energy Regen, Magnetic Collect, Area Nova, and Super Weapon.
- **Progression, Upgrades & Tech Tree:** Credits, Energy Crystals, Rare Cores, Pilot Ranks/XP, Daily Login Rewards, Treasure Crates, 8 Upgradeable Subsystems, and a 4-Branch Technology Tree.
- **All 12 Screens:** Main Menu, Interactive Galaxy Map, 150-Mission Select, Live 2.5D Gameplay HUD + Pause, Spacecraft Hangar, Weapon Arsenal, Upgrade Workshop, Technology Tree, Mission Results, Achievements, Pilot Stats & Device Benchmark, and Settings.

## Measured Performance Benchmark
Verified via `packages/quds_codepush_flutter/test/space_engine_test.dart`:
- **Scenario:** Active Boss #20 + 48 Simultaneous Enemies + Dual-Weapon Rapid/Triple Swarm + Spatial Grid (`12×18`)
- **Average Physics Frame Time:** **`0.092 ms/frame`** (well within both `16.67 ms` 60 FPS and `8.33 ms` 120 FPS budgets!)

## Build & Verification Commands
```bash
# 1. Run Engine Unit, Boss, Benchmark & Portrait/Landscape Widget Tests
cd quds_lang/packages/quds_codepush_flutter
flutter test test/space_engine_test.dart

# 2. Build, Ed25519-Sign & Run 12/12 E2E Tests for .qapp
cd quds_lang
dart --packages=.dart_tool/package_config.json ../quds-apps/games/quds_galactic_assault/scripts/build_galactic_assault_qapp.dart

# 3. Run Flutter Zero-Overflow UI Tests Across All 12 Screens (AR/EN, Portrait & Landscape)
cd quds_lang/packages/quds_codepush_flutter
flutter test ../../quds-apps/games/quds_galactic_assault/scripts/verify_galactic_assault_ui_test.dart
```
