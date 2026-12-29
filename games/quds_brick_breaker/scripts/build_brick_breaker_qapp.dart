import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

Future<void> main() async {
  const projectRoot =
      '/home/antigravity/MohammedAsaadAsaad/quds-apps/games/quds_brick_breaker';
  Directory('$projectRoot/dist').createSync(recursive: true);

  final mainSrc = File('$projectRoot/src/main.quds').readAsStringSync();
  final iconPng = File('$projectRoot/assets/icon.png').readAsBytesSync();

  final manifest = QudsAppManifest(
    id: 'org.quds.brick_breaker',
    name: 'Quds Brick Breaker Pro',
    nameAr: 'مُحطّم القوالب برو (100% Pure Quds)',
    version: '2.1.0',
    description:
        '100% pure-Quds 2D arcade Brick Breaker built exclusively on generic quds:ui (ui.canvas + ui.ticker)! Features fast 3-substep CCD physics, 100% direct full-screen touch & drag controls (no bottom slider or launch button), 10 brick types, 13 power-ups, 120 levels across 10 worlds, Endless/Survival/Daily modes, interactive touch Level Editor, 5 themes, skins, achievements, shop, and auto-save.',
    descriptionAr:
        'لعبة تكسير الطوب الاحترافية مبنية بالكامل 100% بلغة قدس الخالصة على لوحة الرسم العامة ui.canvas! حركة سريعة وسلسة، تحكم كامل 100% باللمس والسحب المباشر على ساحة اللعب (بدون شريط تمرير أو زر إطلاق سفلي)، 10 أنواع طوب، 13 قوة خارقة، 120 مستوى عبر 10 عوالم، محرر مستويات تفاعلي باللمس، 5 ثيمات وتصاميم مضارب وكرات، متجر وإنجازات وحفظ تلقائي.',
    author: 'Quds Runtime Studio',
    category: 'game',
    accentColor: '#38BDF8',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'ios', 'web', 'linux', 'windows', 'macos'],
    tags: const ['game', 'arcade', 'brick-breaker', 'physics', 'level-editor', 'offline', 'pure-quds'],
    requiredCapabilities: const ['storage'],
    optionalCapabilities: const [],
  );

  final seed = Uint8List.fromList(
    List<int>.generate(32, (i) => (i * 53 + 0xB2) & 0xFF),
  );

  stdout.writeln(
    'Packing org.quds.brick_breaker v2.1.0 (100% pure Quds, fast physics + 100% touch controls)...',
  );
  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': mainSrc},
    assets: const {},
    iconPng: iconPng,
  );
  final rawQapp = QappCodec.encode(pkg, signingSeed: seed);
  final outPath = '$projectRoot/dist/quds_brick_breaker_v2.1.0.qapp';
  File(outPath).writeAsBytesSync(rawQapp, flush: true);
  final kb = (rawQapp.length / 1024.0).toStringAsFixed(1);
  stdout.writeln('Built $outPath (${rawQapp.length} bytes / $kb KB)');

  // 1. Ed25519 Signature & ABI verification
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

  // 2. Direct Pure-Quds 120-Level Generation & Physics Engine Verification
  final basePol = QudsExecutionPolicy.scientific();
  final sess = QudsSession(
    policy: basePol.copyWith(
      allowedLibraries: {...?basePol.allowedLibraries, 'quds:runtime'},
    ),
  );
  sess.registerHostModule(
    buildQudsRuntimeModule(
      packageId: 'org.quds.brick_breaker',
      instanceId: 'brick_rules_test',
      instanceName: 'Brick Rules Test',
      getDeniedCapabilities: () => const <String>{},
      onCapabilityInvoke: (cap, op, payload) async => {'ok': true},
    ),
  );
  try {
    final loadRes = await sess.run(mainSrc, file: 'main.quds');
    if (!loadRes.succeeded) {
      throw StateError('Pure Quds compilation/load failed: ${loadRes.error}');
    }
    final checkRes = await sess.run('''
# Verify all 10 worlds (levels 1, 13, 25, 37, 49, 61, 73, 85, 97, 109) generate valid destructible bricks
var _allOk = true
var _lv = 1
while _lv <= 120:
  _bs = generateLevelBricks(_lv, "campaign", [])
  if countDestructible(_bs) < 1:
    _allOk = false
  _lv = _lv + 12

# Verify power-up x3_balls & tactical explosion physics directly
var _st = defaultState()
_st = startLevelState(_st, "campaign", 1)
_rem0 = asInt(_st["remBricks"], 0)
_st = activatePowerUp(_st, "x3_balls")
_ballsAfterX3 = asList(_st["balls"]).length
_st = activatePowerUp(_st, "explosion")
_remAfterBlast = countDestructible(asList(_st["bricks"]))
[_allOk, _rem0 > 10, _ballsAfterX3 >= 3, _remAfterBlast < _rem0]
''');
    if (!checkRes.succeeded) {
      throw StateError('Pure Quds physics check failed: ${checkRes.error}');
    }
    if ('${checkRes.value}' != '[true, true, true, true]') {
      throw StateError('Physics check mismatch: ${checkRes.value}');
    }
    stdout.writeln('  2/10 Pure-Quds 120-Level Generator + Physics + Power-Ups PASSED!');
  } finally {
    await sess.dispose();
  }

  // 3-10. Isolated Runner Full Lifecycle E2E Verification
  final tmpDir = Directory.systemTemp.createTempSync('quds_brick_v21_e2e_');
  try {
    final decoded = QappCodec.decode(rawQapp);
    var runner = await QappIsolatedRunner.spawn(
      workspace: decoded.package.toWorkspace(),
      workDirPath: tmpDir.path,
      instanceId: 'org.quds.brick_breaker',
      instanceName: 'Quds Brick Breaker Pro',
    );
    try {
      // 3. Main Menu Render
      var st = <String, Object?>{};
      var res = await runner.render(st);
      if (!res.ok || !'${res.uiTree}'.contains('مُحطّم القوالب')) {
        throw StateError('Main Menu render failed: ${res.error}');
      }
      st = res.state ?? st;
      stdout.writeln('  3/10 Pure-Quds Main Menu Render PASSED!');

      // 4. Start Campaign Level 1 -> Generic ui.canvas + ui.ticker (ZERO gridArcade & ZERO bottom slider/launch!)
      res = await runner.dispatchAction(
        'play_level',
        st,
        {'mode': 'campaign', 'levelId': 1},
      );
      st = res.state ?? st;
      final playTree = '${res.uiTree}';
      if (!res.ok ||
          st['screen'] != 'play' ||
          !playTree.contains('canvas') ||
          !playTree.contains('ticker') ||
          playTree.contains('paddle_slider') ||
          playTree.contains('launch_balls') ||
          playTree.contains('gridArcade')) {
        throw StateError('Live pure-Quds full-touch arena failed: ${res.error}');
      }
      stdout.writeln('  4/10 Pure Full-Touch ui.canvas Arena (Zero Slider/Launch Bar) PASSED!');

      // 5. Direct Arena Drag + Release-to-Launch + Brisk 15-Tick Ball Travel Verification!
      res = await runner.dispatchAction('arena_drag', st, {'x': 68.0, 'y': 20.0, 'phase': 'move'});
      st = res.state ?? st;
      // Releasing finger launches stuck ball automatically!
      res = await runner.dispatchAction('arena_drag', st, {'x': 68.0, 'y': 20.0, 'phase': 'up'});
      st = res.state ?? st;
      final bAfterUp = (st['balls'] as List).first as Map;
      if (bAfterUp['stuck'] == true) {
        throw StateError('Releasing drag did not launch the ball!');
      }
      final yBefore = (bAfterUp['y'] as num).toDouble();
      for (var t = 0; t < 15; t++) {
        res = await runner.dispatchAction('game_tick', st, const {});
        st = res.state ?? st;
      }
      final yAfter = (((st['balls'] as List).first as Map)['y'] as num).toDouble();
      if (!res.ok || (yAfter - yBefore).abs() < 30.0) {
        throw StateError('Ball simulation too slow or stuck: yBefore=$yBefore yAfter=$yAfter');
      }
      stdout.writeln('  5/10 Direct Touch Drag + Release-to-Launch + Fast Physics (Δy=${(yAfter - yBefore).toStringAsFixed(1)} in 15 ticks) PASSED!');

      // 6. All 13 Power-Ups Activation Check
      for (final pid in const [
        'x3_balls',
        'plus3_balls',
        'giant_ball',
        'fireball',
        'laser_paddle',
        'explosion',
        'wide_paddle',
        'slow_motion',
        'magnetic_paddle',
        'safety_floor',
        'homing_ball',
        'freeze',
        'black_hole',
      ]) {
        res = await runner.dispatchAction('use_powerup', st, {'id': pid});
        st = res.state ?? st;
        if (!res.ok) throw StateError('Power-up $pid failed: ${res.error}');
      }
      res = await runner.dispatchAction('game_tick', st, const {});
      st = res.state ?? st;
      if (!res.ok || (st['balls'] as List).length < 4) {
        throw StateError('Multi-ball power-ups did not spawn balls!');
      }
      stdout.writeln('  6/10 All 13 Power-Ups Live Execution PASSED!');

      // 7. Interactive Pure-Quds Level Editor Paint + Test Play!
      res = await runner.dispatchAction('go_screen', st, {'screen': 'editor'});
      st = res.state ?? st;
      res = await runner.dispatchAction('ed_set_brush', st, {'id': 4});
      st = res.state ?? st;
      res = await runner.dispatchAction('ed_paint', st, {'x': 25.0, 'y': 75.0});
      st = res.state ?? st;
      res = await runner.dispatchAction('play_level', st, {'mode': 'custom', 'levelId': 999});
      st = res.state ?? st;
      if (!res.ok || st['screen'] != 'play' || (st['bricks'] as List).isEmpty) {
        throw StateError('Custom editor level play failed: ${res.error}');
      }
      stdout.writeln('  7/10 Interactive Pure-Quds Level Editor + Instant Play PASSED!');

      // 8. Shop, Themes, Skins, Levels, Achievements, Stats & Settings
      for (final scr in const ['levels', 'shop', 'achievements', 'stats', 'settings']) {
        res = await runner.dispatchAction('go_screen', st, {'screen': scr});
        st = res.state ?? st;
        if (!res.ok) throw StateError('Screen $scr failed: ${res.error}');
      }
      res = await runner.dispatchAction('pick_theme', st, {'id': 'neon', 'cost': 0});
      st = res.state ?? st;
      res = await runner.dispatchAction('toggle_lang', st, const {});
      st = res.state ?? st;
      if (!res.ok || st['theme'] != 'neon' || st['lang'] != 'en') {
        throw StateError('Theme/Lang switch failed!');
      }
      stdout.writeln('  8/10 Levels, Shop, Themes, Achievements, Stats & EN Switch PASSED!');

      // 9. Pause & Speed Control
      res = await runner.dispatchAction('play_level', st, {'mode': 'endless', 'levelId': 1});
      st = res.state ?? st;
      res = await runner.dispatchAction('toggle_pause', st, const {});
      st = res.state ?? st;
      res = await runner.dispatchAction('set_speed', st, {'val': 0.72});
      st = res.state ?? st;
      if (!res.ok || st['paused'] != true || ((st['speedScale'] as num).toDouble() - 0.72).abs() > 0.01) {
        throw StateError('Pause/speed control failed!');
      }
      stdout.writeln('  9/10 Endless Mode, Pause Menu & Speed Presets PASSED!');

      await runner.terminate();

      // 10. Cold-Restart Storage Persistence
      runner = await QappIsolatedRunner.spawn(
        workspace: decoded.package.toWorkspace(),
        workDirPath: tmpDir.path,
        instanceId: 'org.quds.brick_breaker',
        instanceName: 'Quds Brick Breaker Pro',
      );
      final reboot = await runner.dispatchAction('go_screen', <String, Object?>{}, {'screen': 'menu'});
      final reSt = reboot.state ?? <String, Object?>{};
      if (!reboot.ok || reSt['theme'] != 'neon' || reSt['lang'] != 'en') {
        throw StateError('Cold-restart persistence failed: $reSt');
      }
      stdout.writeln('  10/10 Cold-Restart Storage Persistence PASSED!');
    } finally {
      await runner.terminate();
    }
  } finally {
    if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
  }

  stdout.writeln('\nALL 10/10 E2E CHECKS PASSED FOR Quds Brick Breaker Pro v2.1.0 (100% Pure Quds, Fast + Full Touch)!');
}
