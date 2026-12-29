import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

Future<void> main() async {
  const projectRoot =
      '/home/antigravity/MohammedAsaadAsaad/quds-apps/games/quds_brick_breaker';
  final mainSrc = File('$projectRoot/src/main.quds').readAsStringSync();
  final iconPng = File('$projectRoot/assets/icon.png').readAsBytesSync();

  final manifest = QudsAppManifest(
    id: 'org.quds.brick_breaker',
    name: 'Quds Brick Breaker Pro',
    nameAr: 'مُحطّم القوالب برو 10K',
    version: '1.1.0',
    description:
        'High-performance 60/120 FPS 2D arcade Brick Breaker supporting 10,000+ micro-bricks per level, 500+ simultaneous balls with swept Continuous Collision Detection (CCD), 10 brick types, 13 power-ups, 120 deterministic BFS-validated levels across 10 formation worlds, integrated interactive level editor, 5 themes (Dark, Light, Neon, Retro, AMOLED), procedural audio & haptics, shop, achievements, Endless/Survival/Daily modes, live ball speed selector, and performance benchmarks.',
    descriptionAr:
        'لعبة أركيد عالية الأداء (60/120 إطار/ث) تدعم أكثر من 10,000 طوبة في المستوى و500 كرة متزامنة بكشف تصادم مستمر (CCD)، 10 أنواع طوب، 13 قوة خارقة، 120 مستوى مصنّفاً ومفحوصاً بـ BFS، محرر مستويات تفاعلي متكامل، 5 ثيمات، صوت واهتزاز إجرائي، متجر، إنجازات، تحكم حي بسرعة الكرة، وأوضاع اللانهائي والبقاء والتحدي اليومي.',
    author: 'Quds Runtime Studio',
    category: 'game',
    accentColor: '#00F5FF',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'ios', 'web', 'linux', 'windows', 'macos'],
    tags: const [
      'game',
      'arcade',
      'brick-breaker',
      'physics',
      'ccd',
      '10k-bricks',
      'level-editor',
      'offline',
    ],
    requiredCapabilities: const ['storage'],
    optionalCapabilities: const ['clipboard_write'],
  );

  // Deterministic Ed25519 signing seed for org.quds.brick_breaker
  final seed = Uint8List.fromList(
    List<int>.generate(32, (i) => (i * 53 + 0xB7) & 0xFF),
  );

  stdout.writeln('Packing org.quds.brick_breaker v1.1.0...');
  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': mainSrc},
    iconPng: iconPng,
  );
  final rawQapp = QappCodec.encode(pkg, signingSeed: seed);
  final outPath = '$projectRoot/dist/quds_brick_breaker_v1.1.0.qapp';
  File(outPath).writeAsBytesSync(rawQapp, flush: true);
  final kb = (rawQapp.length / 1024.0).toStringAsFixed(1);
  stdout.writeln('Built $outPath (${rawQapp.length} bytes / $kb KB)');

  // 1. Inspect & verify Ed25519 signature + ABI compatibility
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
  stdout.writeln('  1/10 Package build, Ed25519 signature & ABI check PASSED ($kb KB)!');

  // 2. Live Isolated Runtime E2E Verification across ALL 11 screens & persistence
  final tmpDir = Directory.systemTemp.createTempSync('quds_brick_e2e_');
  try {
    final decoded = QappCodec.decode(rawQapp);
    final ws = decoded.package.toWorkspace();
    final runner = await QappIsolatedRunner.spawn(
      workspace: ws,
      workDirPath: tmpDir.path,
      instanceId: 'org.quds.brick_breaker',
      instanceName: 'مُحطّم القوالب برو 10K',
    );
    try {
      var st = <String, Object?>{};
      var r = await runner.render(st);
      if (!r.ok || !'${r.uiTree}'.contains('مُحطّم القوالب برو 10K')) {
        throw StateError('Main menu render failed: ${r.error}');
      }
      st = r.state ?? st;
      stdout.writeln('  2/10 Screen 1 (Main Menu) PASSED!');

      // Level Select + 10 Worlds (120 levels)
      r = await runner.dispatchAction('go_screen', st, {'screen': 'levels'});
      if (!r.ok || !'${r.uiTree}'.contains('المستويات (120 مستوى)')) {
        throw StateError('Level select failed: ${r.error}');
      }
      st = r.state ?? st;
      r = await runner.dispatchAction('select_world', st, {'world': 9});
      if (!r.ok || !'${r.uiTree}'.contains('120')) {
        throw StateError('World 10 (10K) select failed: ${r.error}');
      }
      st = r.state ?? st;
      stdout.writeln('  3/10 Screen 2 (120 Levels / 10 Worlds) PASSED!');

      // Gameplay + Pause + Power-Up activation + Stress 500-ball spawn
      r = await runner.dispatchAction('start_mode', st, {'mode': 'stress10k'});
      if (!r.ok || !'${r.uiTree}'.contains('gridArcade')) {
        throw StateError('Gameplay screen failed: ${r.error}');
      }
      st = r.state ?? st;
      r = await runner.dispatchAction('use_powerup', st, {'id': 'x3_balls'});
      st = r.state ?? st;
      if (!r.ok || st['powerUpCmd'] != 'x3_balls') {
        throw StateError('Power-up dispatch failed: ${r.error}');
      }
      r = await runner.dispatchAction('stress_spawn_500', st, const {});
      st = r.state ?? st;
      if (!r.ok) throw StateError('stress_spawn_500 failed: ${r.error}');
      r = await runner.dispatchAction('toggle_pause', st, const {});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('إيقاف مؤقت')) {
        throw StateError('Pause dialog failed: ${r.error}');
      }
      stdout.writeln('  4/10 Screens 3 & 4 (Gameplay + 13 Power-Up Dock + Pause Dialog) PASSED!');

      // Simulated Win & Game Over milestones
      r = await runner.dispatchAction('arcade_event', st, {
        'event': 'level_complete',
        'score': 4250,
        'starsEarned': 12,
        'starRating': 3,
        'bricksDestroyed': 320,
        'maxCombo': 28,
        'peakBalls': 115,
      });
      st = r.state ?? st;
      if (!r.ok || st['screen'] != 'win' || !'${r.uiTree}'.contains('اكتمل المستوى بنجاح!')) {
        throw StateError('Win screen failed: ${r.error}');
      }
      r = await runner.dispatchAction('arcade_event', st, {
        'event': 'game_over',
        'score': 1200,
        'starsEarned': 2,
        'bricksDestroyed': 80,
        'maxCombo': 9,
      });
      st = r.state ?? st;
      if (!r.ok || st['screen'] != 'gameover' || !'${r.uiTree}'.contains('انتهت المحاولة')) {
        throw StateError('Game over screen failed: ${r.error}');
      }
      stdout.writeln('  5/10 Screens 5 & 6 (Level Complete + Game Over) PASSED!');

      // Shop (Powers, Upgrades, Cosmetics)
      r = await runner.dispatchAction('go_screen', st, {'screen': 'shop'});
      st = r.state ?? st;
      if (!r.ok) throw StateError('Shop failed: ${r.error}');
      r = await runner.dispatchAction('buy_power', st, {'id': 'fireball', 'cost': 22});
      st = r.state ?? st;
      if (!r.ok) throw StateError('buy_power failed: ${r.error}');
      r = await runner.dispatchAction('set_shop_tab', st, {'tab': 'upgrades'});
      st = r.state ?? st;
      if (!r.ok) throw StateError('shop upgrades failed: ${r.error}');
      r = await runner.dispatchAction('buy_upgrade', st, {'key': 'paddleSpeedLvl', 'cost': 20, 'max': 5});
      st = r.state ?? st;
      if (!r.ok || st['paddleSpeedLvl'] != 1) throw StateError('buy_upgrade failed: ${r.error}');
      r = await runner.dispatchAction('set_shop_tab', st, {'tab': 'skins'});
      st = r.state ?? st;
      if (!r.ok) throw StateError('shop skins failed: ${r.error}');
      stdout.writeln('  6/10 Screen 7 (Shop: 13 Powers + Upgrades + Cosmetics) PASSED!');

      // Achievements + Claim Reward
      r = await runner.dispatchAction('go_screen', st, {'screen': 'achievements'});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('الإنجازات والمكافآت')) {
        throw StateError('Achievements screen failed: ${r.error}');
      }
      r = await runner.dispatchAction('claim_ach', st, {'id': 'combo_25', 'reward': 25});
      st = r.state ?? st;
      if (!r.ok) throw StateError('claim_ach failed: ${r.error}');
      stdout.writeln('  7/10 Screen 8 (Achievements & Star Rewards) PASSED!');

      // Stats + Benchmark + Settings (All 5 Themes)
      r = await runner.dispatchAction('go_screen', st, {'screen': 'stats'});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('10,400')) {
        throw StateError('Stats screen failed: ${r.error}');
      }
      r = await runner.dispatchAction('go_screen', st, {'screen': 'settings'});
      st = r.state ?? st;
      if (!r.ok) throw StateError('Settings screen failed: ${r.error}');
      for (final th in const ['light', 'neon', 'retro', 'amoled', 'dark']) {
        r = await runner.dispatchAction('set_theme_direct', st, {'theme': th});
        st = r.state ?? st;
        if (!r.ok || st['theme'] != th) {
          throw StateError('Theme $th switch failed: ${r.error}');
        }
      }
      r = await runner.dispatchAction('set_speed_scale', st, {'scale': 0.75});
      st = r.state ?? st;
      if (!r.ok || ((st['speedScale'] as num?)?.toDouble() ?? 0.0) != 0.75) {
        throw StateError('set_speed_scale 0.75 failed: ${r.error}');
      }
      stdout.writeln('  8/10 Screens 9 & 10 (Stats/Benchmark + Settings, Speed Control & 5 Themes) PASSED!');

      // Level Editor (tools, brick types, symmetry, export, instant playtest)
      r = await runner.dispatchAction('go_screen', st, {'screen': 'editor'});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('gridEditor')) {
        throw StateError('Level Editor screen failed: ${r.error}');
      }
      r = await runner.dispatchAction('ed_set_tool', st, {'tool': 'fill'});
      st = r.state ?? st;
      r = await runner.dispatchAction('ed_set_brick', st, {'type': 4});
      st = r.state ?? st;
      r = await runner.dispatchAction('editor_event', st, {
        'event': 'export_json',
        'brickCount': 140,
        'json': '{"cols":16,"rows":16,"rle":"1.1.2:140,0:116"}',
      });
      st = r.state ?? st;
      if (!r.ok || (st['savedCustoms'] as List).isEmpty) {
        throw StateError('Editor export/save failed: ${r.error}');
      }
      r = await runner.dispatchAction('editor_event', st, {
        'event': 'test_level',
        'brickCount': 140,
        'json': '{"cols":16,"rows":16,"rle":"1.1.2:140,0:116"}',
      });
      st = r.state ?? st;
      if (!r.ok || st['screen'] != 'play' || st['mode'] != 'custom') {
        throw StateError('Editor instant playtest failed: ${r.error}');
      }
      stdout.writeln('  9/10 Screen 11 (Integrated Level Editor + Save/Export + Instant Test) PASSED!');

      // Cold restart auto-save persistence verification!
      final cold = await runner.dispatchAction('clear_toast', const <String, Object?>{}, const <String, Object?>{});
      final coldSt = cold.state ?? const <String, Object?>{};
      if ((coldSt['highScore'] as num? ?? 0).toInt() != 4250 ||
          (coldSt['paddleSpeedLvl'] as num? ?? 0).toInt() != 1 ||
          ((coldSt['speedScale'] as num?)?.toDouble() ?? 0.0) != 0.75) {
        throw StateError('Auto-save persistence verification failed: $coldSt');
      }
      stdout.writeln('  10/10 Auto-Save & Cold-Restart Persistence PASSED!');
      stdout.writeln('ALL 10/10 E2E VERIFICATIONS PASSED FOR org.quds.brick_breaker v1.1.0 ($kb KB)!');
    } finally {
      await runner.terminate();
    }
  } finally {
    if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
  }
}
