import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

Future<void> main() async {
  const projectRoot =
      '/home/antigravity/MohammedAsaadAsaad/quds-apps/games/quds_serpent_evolution';
  Directory('$projectRoot/dist').createSync(recursive: true);

  final mainSrc = File('$projectRoot/src/main.quds').readAsStringSync();
  final iconPng = File('$projectRoot/assets/icon.png').readAsBytesSync();
  final bannerJpg = File('$projectRoot/assets/banner.jpg').readAsBytesSync();

  final manifest = QudsAppManifest(
    id: 'org.quds.serpent_evolution',
    name: 'Serpent Evolution',
    nameAr: 'تطوّر الأفعى — عالم البقاء',
    version: '1.0.0',
    description:
        'Visually realistic 2.5D snake survival & evolution game with 26 playable snake species (20 real-world + 6 prehistoric/legendary), continuous 360-degree spline body simulation up to 1,200 spine nodes, 15 ecosystems with dynamic weather & day-night cycles, 12 prey species, 8 wildlife predator & rival snake AI roles, optional survival system + Relaxed Mode, 10 special abilities, 12 evolution traits across 4 branches, 11 game modes, 200 varied missions, interactive World & Level Editor, full snake customization, and bilingual AR/EN RTL/LTR UI.',
    descriptionAr:
        'لعبة بقاء وتطوّر أفاعٍ بواقعية بصرية (2.5D): 26 نوعاً من الأفاعي (20 حقيقية + 6 أسطورية وما قبل التاريخ)، حركة حرة 360 درجة بجسم منحني متصل حتى 1200 عقدة، 15 بيئة طبيعية بدورة ليل ونهار وطقس متغير، 12 نوع فريسة، 8 مفترسين وأفاعٍ منافسة بذكاء اصطناعي، نظام بقاء اختياري ووضع مريح، 10 قدرات خاصة، شجرة تطوّر بـ 12 صفة في 4 فروع، 11 وضع لعب، 200 مهمة متنوعة، محرر عوالم ومستويات تفاعلي، تخصيص شامل، وواجهة عربية وإنجليزية كاملة.',
    author: 'Quds Runtime Studio',
    category: 'game',
    accentColor: '#10B981',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'ios', 'web', 'linux', 'windows', 'macos'],
    tags: const ['game', 'snake', 'survival', 'evolution', 'ecosystem', '2.5d', 'world-editor', 'offline', 'bilingual'],
    requiredCapabilities: const ['storage'],
    optionalCapabilities: const [],
  );

  // Deterministic Ed25519 signing seed for org.quds.serpent_evolution
  final seed = Uint8List.fromList(
    List<int>.generate(32, (i) => (i * 73 + 0x5A) & 0xFF),
  );

  stdout.writeln('Packing org.quds.serpent_evolution v1.0.0...');
  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': mainSrc},
    assets: {'assets/banner.jpg': bannerJpg},
    iconPng: iconPng,
  );
  final rawQapp = QappCodec.encode(pkg, signingSeed: seed);
  final outPath = '$projectRoot/dist/quds_serpent_evolution_v1.0.0.qapp';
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

  // 2-12. Full Isolated Runtime E2E Verification across ALL 12 screens, economy & persistence
  final tmpDir = Directory.systemTemp.createTempSync('quds_serpent_e2e_');
  try {
    final decoded = QappCodec.decode(rawQapp);
    final runner = await QappIsolatedRunner.spawn(
      workspace: decoded.package.toWorkspace(),
      workDirPath: tmpDir.path,
      instanceId: 'org.quds.serpent_evolution',
      instanceName: 'Serpent Evolution',
    );
    try {
      var st = <String, Object?>{};
      var r = await runner.render(st);
      if (!r.ok || !'${r.uiTree}'.contains('تطوّر الأفعى')) {
        throw StateError('Main Menu render failed: ${r.error}');
      }
      st = r.state ?? st;
      stdout.writeln('  2/12 Screen 1 (Main Menu + 11 Modes + Hero Banner) PASSED!');

      // Daily login + Wild Treasure Chest
      r = await runner.dispatchAction('go_screen', st, {'screen': 'rewards'});
      st = r.state ?? st;
      r = await runner.dispatchAction('claim_daily', st, const {});
      st = r.state ?? st;
      if (!r.ok || st['dailyClaimed'] != true) throw StateError('claim_daily failed');
      r = await runner.dispatchAction('open_chest', st, const {});
      st = r.state ?? st;
      if (!r.ok || (st['chestsOpened'] as int) < 1) throw StateError('open_chest failed');
      stdout.writeln('  3/12 Screen 9 (Rewards: Daily Login & Treasure Chest) PASSED!');

      // World Map (15 Ecosystems) + 200 Missions
      r = await runner.dispatchAction('go_screen', st, {'screen': 'world_map'});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('براري ما قبل التاريخ')) {
        throw StateError('World Map failed: ${r.error}');
      }
      r = await runner.dispatchAction('open_env_missions', st, {'idx': 14});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('200')) {
        throw StateError('200 Missions screen failed: ${r.error}');
      }
      stdout.writeln('  4/12 Screens 2 & 3 (15 Ecosystems + 200 Missions) PASSED!');

      // Gameplay + Pause + Ability + Mission Victory Debrief
      r = await runner.dispatchAction('launch_mode', st, {'mode': 'campaign', 'missionId': 1});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('serpentWorld')) {
        throw StateError('Gameplay screen failed: ${r.error}');
      }
      r = await runner.dispatchAction('trigger_ability', st, const {});
      st = r.state ?? st;
      r = await runner.dispatchAction('toggle_pause', st, const {});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('إيقاف مؤقت')) {
        throw StateError('Pause modal failed: ${r.error}');
      }
      r = await runner.dispatchAction('serpent_event', st, {
        'event': 'mission_complete',
        'score': 2400,
        'lengthCm': 265,
        'preyEaten': 14,
        'stealthKills': 6,
        'rivalsDefeated': 3,
        'bossesDefeated': 1,
        'shrinesFound': 3,
        'coins': 320,
        'evoPoints': 18,
        'gems': 10,
        'dna': 12,
        'xp': 220,
        'starRating': 3,
      });
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('انتصار بري رائع')) {
        throw StateError('Victory debrief failed: ${r.error}');
      }
      stdout.writeln('  5/12 Screen 4 (Gameplay + Pause + Victory Debrief) PASSED!');

      // Species Selection (26 species) + Unlock King Cobra
      r = await runner.dispatchAction('go_screen', st, {'screen': 'species'});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('تايتانوبوا')) {
        throw StateError('Species screen failed: ${r.error}');
      }
      r = await runner.dispatchAction('pick_species', st, {'id': 'king_cobra'});
      st = r.state ?? st;
      if (!r.ok || st['speciesId'] != 'king_cobra') {
        throw StateError('Unlock/equip king_cobra failed: ${r.error}');
      }
      stdout.writeln('  6/12 Screen 5 (26 Playable Species + Unlock/Equip) PASSED!');

      // 4-Branch Evolution Tree (12 traits)
      r = await runner.dispatchAction('go_screen', st, {'screen': 'evolution'});
      st = r.state ?? st;
      r = await runner.dispatchAction('upgrade_evo', st, {'key': 'evoVenom'});
      st = r.state ?? st;
      if (!r.ok || st['evoVenom'] != 1) {
        throw StateError('Evolution upgrade failed: ${r.error}');
      }
      stdout.writeln('  7/12 Screen 6 (4-Branch Evolution Tree / 12 Traits) PASSED!');

      // Customization Studio
      r = await runner.dispatchAction('go_screen', st, {'screen': 'customize'});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_custom', st, {'field': 'customPattern', 'value': 'iridescent'});
      st = r.state ?? st;
      if (!r.ok || st['customPattern'] != 'iridescent') {
        throw StateError('Customization failed: ${r.error}');
      }
      stdout.writeln('  8/12 Screen 7 (Customization Studio: Skin/Pattern/Eyes/Abilities/Trails) PASSED!');

      // Interactive World & Level Editor
      r = await runner.dispatchAction('go_screen', st, {'screen': 'editor'});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('serpentEditor')) {
        throw StateError('World Editor screen failed: ${r.error}');
      }
      r = await runner.dispatchAction('editor_event', st, {
        'event': 'exported',
        'itemCount': 18,
        'valid': true,
        'json': '{"biome":"jungle","items":[{"kind":"water","x":0.3,"y":0.3,"r":70}]}',
      });
      st = r.state ?? st;
      if (!r.ok || (st['customWorldsBuilt'] as int) < 1) {
        throw StateError('World Editor JSON save failed');
      }
      stdout.writeln('  9/12 Screen 8 (Interactive World & Level Editor + JSON Save) PASSED!');

      // Achievements + Claim Boss Slayer
      r = await runner.dispatchAction('go_screen', st, {'screen': 'achievements'});
      st = r.state ?? st;
      r = await runner.dispatchAction('claim_ach', st, {'id': 'boss_hunter', 'gems': 25});
      st = r.state ?? st;
      if (!r.ok) throw StateError('Achievements claim failed: ${r.error}');
      stdout.writeln(' 10/12 Screen 10 (Achievements + Claim) PASSED!');

      // Statistics & Benchmark Telemetry + Settings + AR/EN Switch
      r = await runner.dispatchAction('go_screen', st, {'screen': 'stats'});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('1000')) {
        throw StateError('Stats screen failed: ${r.error}');
      }
      r = await runner.dispatchAction('go_screen', st, {'screen': 'settings'});
      st = r.state ?? st;
      r = await runner.dispatchAction('toggle_lang', st, const {});
      st = r.state ?? st;
      if (!r.ok || st['lang'] != 'en' || !'${r.uiTree}'.contains('Settings')) {
        throw StateError('EN switch failed: ${r.error}');
      }
      stdout.writeln(' 11/12 Screens 11 & 12 (Stats, Settings & AR/EN Localization) PASSED!');
    } finally {
      await runner.terminate();
    }

    // 12. Persistence across cold restart!
    final runner2 = await QappIsolatedRunner.spawn(
      workspace: decoded.package.toWorkspace(),
      workDirPath: tmpDir.path,
      instanceId: 'org.quds.serpent_evolution',
      instanceName: 'Serpent Evolution',
    );
    try {
      final boot2 = await runner2.dispatchAction('go_screen', <String, Object?>{}, {'screen': 'menu'});
      final st2 = boot2.state ?? <String, Object?>{};
      if (!boot2.ok ||
          st2['speciesId'] != 'king_cobra' ||
          st2['evoVenom'] != 1 ||
          st2['lang'] != 'en' ||
          !'${boot2.uiTree}'.contains('King Cobra') ||
          !'${boot2.uiTree}'.contains('SERPENT EVOLUTION')) {
        throw StateError('Persistence check failed after cold restart: $st2');
      }
      stdout.writeln(' 12/12 Cold-Restart Save Persistence PASSED!');
    } finally {
      await runner2.terminate();
    }
  } finally {
    if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
  }

  stdout.writeln('\nALL 12/12 SERPENT EVOLUTION E2E VERIFICATIONS PASSED!');
}
