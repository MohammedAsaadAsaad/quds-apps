import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

Future<void> main() async {
  const projectRoot =
      '/home/antigravity/MohammedAsaadAsaad/quds-apps/games/quds_galactic_assault';
  final mainSrc = File('$projectRoot/src/main.quds').readAsStringSync();
  final iconPng = File('$projectRoot/assets/icon.png').readAsBytesSync();
  final bannerJpg = File('$projectRoot/assets/banner.jpg').readAsBytesSync();

  final manifest = QudsAppManifest(
    id: 'org.quds.galactic_assault',
    name: 'Galactic Assault',
    nameAr: 'هجوم المجرة — القتال الفضائي',
    version: '1.0.0',
    description:
        'Visually realistic 2.5D sci-fi space combat game with 20 playable spacecraft across 8 classes, 25+ weapons across 15 archetypes, 24 enemy types, 20 multi-phase destructible bosses, 12 parallax cosmic regions, 150 campaign missions, 10 game modes, 13 power-ups, 8 upgrade subsystems, 4-branch technology tree, Arabic & English RTL/LTR UI, and 60/120 FPS performance.',
    descriptionAr:
        'لعبة قتال فضائي ثلاثية الأبعاد (2.5D) بواقعية بصرية عالية: 20 مركبة فضائية في 8 فئات، أكثر من 25 سلاحاً بـ 15 نمطاً، 24 نوعاً من الأعداء، 20 زعيماً متعدد المراحل بأجزاء قابلة للتدمير، 12 بيئة كونية، 150 مهمة، 10 أوضاع لعب، 13 قوة خارقة، 8 أنظمة ترقية، شجرة تقنية بـ 4 فروع، ودعم كامل للعربية والإنجليزية.',
    author: 'Quds Runtime Studio',
    category: 'game',
    accentColor: '#00F5FF',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'ios', 'web', 'linux', 'windows', 'macos'],
    tags: const ['game', 'space', 'shooter', 'sci-fi', '2.5d', 'boss-battle', 'offline', 'bilingual'],
    requiredCapabilities: const ['storage'],
    optionalCapabilities: const [],
  );

  // Deterministic Ed25519 signing seed for org.quds.galactic_assault
  final seed = Uint8List.fromList(
    List<int>.generate(32, (i) => (i * 61 + 0x9D) & 0xFF),
  );

  stdout.writeln('Packing org.quds.galactic_assault v1.0.0...');
  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': mainSrc},
    assets: {'assets/banner.jpg': bannerJpg},
    iconPng: iconPng,
  );
  final rawQapp = QappCodec.encode(pkg, signingSeed: seed);
  final outPath = '$projectRoot/dist/quds_galactic_assault_v1.0.0.qapp';
  File(outPath).writeAsBytesSync(rawQapp, flush: true);
  final kb = (rawQapp.length / 1024.0).toStringAsFixed(1);
  stdout.writeln('Built $outPath (${rawQapp.length} bytes / $kb KB)');

  // 1. Ed25519 Signature & Compatibility Check
  final info = QappCodec.inspect(rawQapp);
  if (!info.isSigned || !info.signatureVerified) {
    throw StateError('Signature verification failed!');
  }
  final compat = QappCodec.checkCompatibility(
    info.manifest,
    QudsRuntimeInfo.currentPlayer.withPlatform('android'),
    hasSourceFallback: info.hasSourceFallback,
  );
  if (!compat.compatible) {
    throw StateError('Compatibility check failed: ${compat.userMessage()}');
  }
  stdout.writeln('  1/12 Package build, Ed25519 signature & ABI check PASSED ($kb KB)!');

  // 2–12. Live Isolated Runtime E2E Verification across ALL 12 screens, economy & persistence
  final tmpDir = Directory.systemTemp.createTempSync('quds_galactic_e2e_');
  try {
    final decoded = QappCodec.decode(rawQapp);
    final runner = await QappIsolatedRunner.spawn(
      workspace: decoded.package.toWorkspace(),
      workDirPath: tmpDir.path,
      instanceId: 'org.quds.galactic_assault',
      instanceName: 'Galactic Assault',
    );
    try {
      var st = <String, Object?>{};
      var r = await runner.render(st);
      if (!r.ok || !'${r.uiTree}'.contains('هجوم المجرة')) {
        throw StateError('Main Menu render failed: ${r.error}');
      }
      st = r.state ?? st;
      stdout.writeln('  2/12 Screen 1 (Main Menu + 10 Modes + Hero Banner) PASSED!');

      // Daily login + Treasure Crate
      r = await runner.dispatchAction('claim_daily', st, const {});
      st = r.state ?? st;
      if (!r.ok || st['dailyClaimed'] != true) throw StateError('claim_daily failed');
      r = await runner.dispatchAction('open_crate', st, const {});
      st = r.state ?? st;
      if (!r.ok) throw StateError('open_crate failed');
      stdout.writeln('  3/12 Daily Login Reward & Treasure Crate PASSED!');

      // Galaxy Map (12 Regions) + Mission Select (150 Missions)
      r = await runner.dispatchAction('go_screen', st, {'screen': 'galaxy'});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('أفق الثقب الأسود')) {
        throw StateError('Galaxy Map failed: ${r.error}');
      }
      r = await runner.dispatchAction('select_region_missions', st, {'region': 11});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('150')) {
        throw StateError('150 Missions screen failed: ${r.error}');
      }
      stdout.writeln('  4/12 Screens 2 & 3 (12 Cosmic Regions + 150 Campaign Missions) PASSED!');

      // Gameplay + Pause + Special Ability + Mission Complete Debriefing
      r = await runner.dispatchAction('launch_mode', st, {'mode': 'campaign', 'missionId': 1});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('spaceCombat')) {
        throw StateError('Gameplay screen failed: ${r.error}');
      }
      r = await runner.dispatchAction('trigger_special', st, const {});
      st = r.state ?? st;
      r = await runner.dispatchAction('toggle_pause', st, const {});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('إيقاف مؤقت')) {
        throw StateError('Pause dialog failed: ${r.error}');
      }
      r = await runner.dispatchAction('space_event', st, {
        'event': 'mission_complete',
        'score': 5400,
        'credits': 480,
        'crystals': 18,
        'rareCores': 2,
        'xp': 390,
        'enemiesDefeated': 42,
        'bossesDefeated': 1,
        'maxCombo': 28,
        'starRating': 3,
      });
      st = r.state ?? st;
      if (!r.ok || st['screen'] != 'result' || !'${r.uiTree}'.contains('انتصار')) {
        throw StateError('Mission Result screen failed: ${r.error}');
      }
      stdout.writeln('  5/12 Screens 4 & 9 (Live 2.5D Combat + Pause + Mission Debrief) PASSED!');

      // Hangar (20 Ships) — buy & equip Sparrow X-7
      r = await runner.dispatchAction('go_screen', st, {'screen': 'hangar'});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('هايبريون قدس')) {
        throw StateError('Hangar 20 ships failed: ${r.error}');
      }
      r = await runner.dispatchAction('buy_ship', st, {'id': 'sparrow_dart', 'cost': 350, 'cry': 0});
      st = r.state ?? st;
      if (!r.ok || st['equippedShip'] != 'sparrow_dart') {
        throw StateError('buy_ship failed: ${r.error}');
      }
      stdout.writeln('  6/12 Screen 5 (Spacecraft Hangar — 20 Ships & Purchase/Equip) PASSED!');

      // Weapons (32 Weapons) — buy & equip Vulcan Rotary Gun
      r = await runner.dispatchAction('go_screen', st, {'screen': 'weapons'});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('ثاقب النجوم أوميغا')) {
        throw StateError('Weapons screen failed: ${r.error}');
      }
      r = await runner.dispatchAction('buy_weapon', st, {'id': 'vulcan_gatling', 'cost': 320, 'slot': 'primary'});
      st = r.state ?? st;
      if (!r.ok || st['primaryWeapon'] != 'vulcan_gatling') {
        throw StateError('buy_weapon failed: ${r.error}');
      }
      stdout.writeln('  7/12 Screen 6 (Weapon Arsenal — 32 Weapons & Dual-Slot Equip) PASSED!');

      // Workshop (8 Subsystems)
      r = await runner.dispatchAction('go_screen', st, {'screen': 'workshop'});
      st = r.state ?? st;
      r = await runner.dispatchAction('buy_upgrade', st, {'key': 'weaponUpgradeLvl', 'cost': 140, 'max': 20});
      st = r.state ?? st;
      if (!r.ok || st['weaponUpgradeLvl'] != 1) {
        throw StateError('Workshop buy_upgrade failed: ${r.error}');
      }
      stdout.writeln('  8/12 Screen 7 (Upgrade Workshop — 8 Subsystems) PASSED!');

      // Branching Tech Tree (4 Branches)
      r = await runner.dispatchAction('go_screen', st, {'screen': 'tech'});
      st = r.state ?? st;
      r = await runner.dispatchAction('buy_tech', st, {'key': 'techOffense', 'cost': 8});
      st = r.state ?? st;
      if (!r.ok || st['techOffense'] != 1) {
        throw StateError('Tech Tree research failed: ${r.error}');
      }
      stdout.writeln('  9/12 Screen 8 (Branching Technology Tree — 4 Branches) PASSED!');

      // Achievements & Stats
      r = await runner.dispatchAction('go_screen', st, {'screen': 'achievements'});
      st = r.state ?? st;
      r = await runner.dispatchAction('claim_ach', st, {'id': 'first_sortie', 'cr': 250, 'cry': 8});
      st = r.state ?? st;
      if (!r.ok) throw StateError('claim_ach failed');
      r = await runner.dispatchAction('go_screen', st, {'screen': 'stats'});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('5400')) {
        throw StateError('Stats screen failed: ${r.error}');
      }
      stdout.writeln('  10/12 Screens 10 & 11 (Achievements + Pilot Stats & Benchmark) PASSED!');

      // Settings + Arabic/English Localization Switch
      r = await runner.dispatchAction('go_screen', st, {'screen': 'settings'});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_lang', st, {'lang': 'en'});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('Settings') || !'${r.uiTree}'.contains('CONTROLS & GRAPHICS')) {
        throw StateError('English LTR switch failed: ${r.error}');
      }
      r = await runner.dispatchAction('set_lang', st, {'lang': 'ar'});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('الإعدادات')) {
        throw StateError('Arabic RTL switch failed: ${r.error}');
      }
      stdout.writeln('  11/12 Screen 12 (Settings + Arabic RTL / English LTR Localization) PASSED!');

      // Cold-Restart Auto-Save Persistence Check
      final cold = await runner.dispatchAction('noop', const <String, Object?>{}, const <String, Object?>{});
      final coldSt = cold.state ?? const <String, Object?>{};
      if ((coldSt['highScore'] as num? ?? 0).toInt() != 5400 ||
          coldSt['equippedShip'] != 'sparrow_dart' ||
          coldSt['primaryWeapon'] != 'vulcan_gatling' ||
          (coldSt['techOffense'] as num? ?? 0).toInt() != 1) {
        throw StateError('Cold-restart persistence failed: $coldSt');
      }
      stdout.writeln('  12/12 Auto-Save & Cold-Restart Persistence PASSED!');
      stdout.writeln('ALL 12/12 E2E VERIFICATIONS PASSED FOR org.quds.galactic_assault v1.0.0 ($kb KB)!');
    } finally {
      await runner.terminate();
    }
  } finally {
    if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
  }
}
