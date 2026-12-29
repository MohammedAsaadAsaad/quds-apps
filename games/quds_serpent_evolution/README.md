# Serpent Evolution — Advanced 2.5D Snake Survival & Evolution Game

**Package ID:** `org.quds.serpent_evolution`  
**Version:** `1.0.0`  
**Requires:** Quds Player `v2.32.0+` (`ui.serpentWorld` + `ui.serpentEditor`)  
**Platforms:** Android, iOS, Web, Windows, macOS, Linux (100% Offline)

## Highlights
- **26 Playable Snake Species:** 20 realistic biological species (King Cobra, Reticulated Python, Green Anaconda, Black Mamba, Gaboon Viper, Diamondback Rattlesnake, Coral Snake, Sea Krait, Desert Horned Viper, Inland Taipan, Rainbow Boa, etc.) + 6 Prehistoric & Legendary species (Titanoboa, Gigantophis, Jörmungandr Frost-Wyrm, Volcanic Magma Basilisk, Quetzal Solar Serpent, Celestial Apex Leviathan).
- **Continuous 360° Spline Body Physics:** Ribbed organic tapered spline rendering up to **1,200 spine nodes** with natural slithering, swimming, coiling, sprinting, stealth, cast shadows, procedural scale textures (`scales`, `diamond`, `banded`, `spotted`, `striped`, `iridescent`), animated forked tongue, cobra hood, rattlesnake tail, and slit-pupil eyes — zero disconnected circles.
- **15 Living Ecosystems:** Tropical Jungle, Desert, Savanna Grassland, Swamp, Emerald River, Crystal Lake, Mountains, Rocky Caves, Forest, Abandoned Farms, Underground Tunnels, Frozen Tundra, Volcanic Caldera, Ancient Ruins, and Prehistoric Wilderness with dynamic weather (rain, dust, fog, snow, ash) and full day-night cycles.
- **Dynamic Wildlife Ecosystem AI:** 12 prey species + 8 rival segmented AI snakes + 7 predator classes (Golden Eagle, Night Owl, Mongoose, Crocodile, Shadow Panther, Giant Monitor, Apex Guardian Boss).
- **Optional Survival + Relaxed Mode:** Hunger, hydration, stamina, ambient body temperature, health & resting recovery — or toggle **Relaxed Mode** anytime to disable demanding survival drain.
- **10 Special Abilities:** Venom Strike, Rapid Surge, Camouflage, Thermal Vision, Constriction, Scale Armor, Regeneration, Predator Sense, Hydro Dive, and Intimidation.
- **11 Game Modes & 200 Varied Missions:** Story Campaign (200 missions across 12 objective types), Open-World Survival, Classic, Endless Growth, AI Snake Arena, Time Attack, Hunting Challenges, Predator Survival, Boss Battles, Daily Challenges, and Procedural Adventures.
- **4-Branch Evolution Tree (12 Traits) & Customization Studio:** Upgrade Venom, Bite, Constriction, Length, Thickness, Health, Speed, Swim Speed, Camouflage, Regeneration, Env Resistance, and Sensory Perception; customize skin colors, scale patterns, eyes, abilities, and trails.
- **Interactive World & Level Editor (`ui.serpentEditor`):** Paint Water, Foliage, Rocks, Hazards, Shrines, Rare DNA, Prey, and Predator zones across all 15 biomes with Undo/Redo, Randomize, Live Validation, JSON Save/Export, and 1-Tap Playtest.
- **Bilingual UI:** Full Arabic (RTL) & English (LTR) support.

## Performance Benchmark
Verified via `flutter test test/serpent_engine_test.dart`:
- **Stress Test:** 1,000-node giant prehistoric snake + 48 active prey + 6 segmented rival AI snakes + 8 wildlife predators simulated for 180 frames.
- **Average Physics Time:** `0.046 ms / frame` (360× faster than the 16.67 ms 60 FPS budget).

## Build & Verification
```bash
# Build, Ed25519-sign & run 12/12 Isolated Runtime E2E tests
dart run /home/antigravity/MohammedAsaadAsaad/quds-apps/games/quds_serpent_evolution/scripts/build_serpent_evolution_qapp.dart

# Run Zero-Overflow Flutter UI test across 412x860, 360x640, and 840x420 (AR & EN)
flutter test /home/antigravity/MohammedAsaadAsaad/quds-apps/games/quds_serpent_evolution/scripts/verify_serpent_evolution_ui_test.dart
```
