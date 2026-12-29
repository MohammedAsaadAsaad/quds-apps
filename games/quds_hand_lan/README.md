# Quds Hand LAN (`v5.0.0` Pro Casino Edition) — هاند قدس برو

A 100% pure-Quds offline 108-card Arab/Levantine Hand (Rummy) game (`org.quds.hand_lan`) with instant QR & Mobile Hotspot LAN multiplayer, anti-cheat private hands, and smart AI bots.

## What's New in `v5.0.0`

- **4 Live-Applied Luxury Casino Tables**: Emerald Classic, Royal Burgundy, Sapphire VIP, and Obsidian Gold — layered dark wood/obsidian rail, metallic bezel trim, and dynamic felt gradient applied directly to the table.
- **Silky-Smooth Motion & Tactile Feedback**:
  - Smooth screen transitions (`ui.transition`, `fadeThrough`), animated slide-up center discard glides (`slideUp`), layered 3D-thickness stock & discard piles, animated card selection lift (`ui.animatedBox`), and event-gated haptic feedback (`rt.haptic`).
  - Smooth **2-phase smart AI bots** (`380ms` ticker: Beat 1 draws & announces via the live table action pill; Beat 2 melds, swaps Jokers, lays off, and performs synergy-aware discards).
- **Pro Hand Ergonomics**:
  - **Discard History Peek**: Tap the history button beside the center discard pile to inspect the last 4 thrown cards.
  - **Exact Per-Meld Lay-Off & Joker-Swap Highlights**: Selecting a card while opened glows only compatible table melds in emerald (`+ إلصاق`) or gold (`★ بدل جوكر`).
  - **Newly-Drawn `NEW` Card Highlight**: Instantly spot your freshly drawn card in your 15-card hand.
  - **Live Deadwood Counter & Enhanced Smart Hint**: Tracks live loose-card deadwood penalty and suggests Joker swaps, lay-offs, best in-hand melds, or optimal low-synergy discards.
  - **Incremental-Pruned Auto Meld Detection**: Fast DP contiguous meld detection (`34ms` per drop commit; 60 FPS native drag reordering & flick-up throw via `ui.reorderableRow`) with per-card `brokenGroupKeys` preservation.

## Build & Verification

```bash
# Build signed .qapp + run 12/12 E2E, QR pairing & benchmark checks
dart --packages=.dart_tool/package_config.json run /home/antigravity/MohammedAsaadAsaad/quds-apps/games/quds_hand_lan/scripts/build_hand_lan_qapp.dart

# Verify 0 Flutter overflow across 412x860, 360x640, 840x420 (AR & EN)
flutter test /home/antigravity/MohammedAsaadAsaad/quds-apps/games/quds_hand_lan/scripts/verify_hand_lan_ui_test.dart
```
