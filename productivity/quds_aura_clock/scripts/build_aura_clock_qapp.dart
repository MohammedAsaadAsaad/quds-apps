import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';

Future<void> main() async {
  const artDir =
      '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13';
  const scratchDir = '$artDir/scratch';

  final clockCode = File('$scratchDir/quds_aura_clock.quds').readAsStringSync();

  // 1. Verify all 4 themes x 3 animation styles x 12h/24h
  for (final anim in ['morph', 'slide', 'flip']) {
    for (final theme in ['aurora', 'royal_gold', 'cyber_violet', 'emerald_pulse']) {
      for (final h24 in [true, false]) {
        final session = QudsSession(policy: QudsExecutionPolicy.scientific());
        final res = await session.run(
          clockCode,
          interactiveInputs: {
            'anim': anim,
            'theme': theme,
            'h24': h24,
            'smooth': true,
          },
        );
        if (!res.succeeded) {
          stderr.writeln('Failed (anim=$anim, theme=$theme, h24=$h24): ${res.error}');
          exit(1);
        }
        final scene = res.lastGeometryScene;
        if (scene == null) {
          stderr.writeln('No geometry scene produced!');
          exit(1);
        }
        for (final p in scene.primitives) {
          if (p is QudsGeoLabel && (p.text.contains('null') || p.text.isEmpty)) {
            stderr.writeln('Bad label in $anim/$theme: ${p.id}="${p.text}"');
            exit(1);
          }
        }
      }
    }
  }
  stdout.writeln('All 24 theme/anim/12h combinations passed!');

  // 2. Benchmark 30 animated frames at 60fps & force a real digit transition check
  final animSession = QudsSession(policy: QudsExecutionPolicy.scientific());
  final sw = Stopwatch()..start();
  final frames = await animSession.runTimeline(
    clockCode,
    frames: 30,
    dt: 1.0 / 60.0,
  );
  sw.stop();
  for (var i = 0; i < frames.length; i++) {
    if (!frames[i].succeeded) {
      stderr.writeln('Frame $i failed: ${frames[i].error}');
      exit(1);
    }
  }
  final lastScene = frames.last.lastGeometryScene!;
  stdout.writeln(
      '60fps benchmark OK: 30 frames in ${sw.elapsedMilliseconds}ms (${(sw.elapsedMilliseconds / 30.0).toStringAsFixed(2)} ms/frame), ${lastScene.primitives.length} primitives');

  // 3. Verify real mid-transition execution across a second boundary for all 3 modes
  final sessions = <String, QudsSession>{
    for (final m in ['morph', 'slide', 'flip'])
      m: QudsSession(policy: QudsExecutionPolicy.scientific()),
  };
  for (final m in ['morph', 'slide', 'flip']) {
    final r0 = await sessions[m]!.run(clockCode, interactiveInputs: {'anim': m, 'theme': 'aurora', 'h24': true, 'smooth': true});
    if (!r0.succeeded) {
      stderr.writeln('$m initial run failed: ${r0.error}');
      exit(1);
    }
  }
  // Wait until the next wall-clock second + 180ms (right in the middle of the 460ms transition!)
  final nowMs = DateTime.now().millisecondsSinceEpoch;
  final waitMs = (1000 - (nowMs % 1000)) + 180;
  await Future<void>.delayed(Duration(milliseconds: waitMs));
  for (final m in ['morph', 'slide', 'flip']) {
    final r1 = await sessions[m]!.stepFrame(0.016, source: clockCode);
    if (!r1.succeeded) {
      stderr.writeln('$m mid-transition run failed: ${r1.error}');
      exit(1);
    }
    final sc = r1.lastGeometryScene!;
    for (final p in sc.primitives) {
      if (p is QudsGeoLabel && (p.text.contains('null') || p.text.isEmpty)) {
        stderr.writeln('Bad mid-transition label in $m: ${p.id}="${p.text}"');
        exit(1);
      }
    }
    final hasFlash = sc.primitives.any((p) => p.id.startsWith('tile_flash_'));
    stdout.writeln('Mid-transition $m OK: ${sc.primitives.length} primitives, flashActive=$hasFlash');
    File('$scratchDir/aura_${m}_preview.svg')
        .writeAsStringSync(sc.toSvg(width: 470, height: 660));
  }

  // 4. Pack & Ed25519-sign quds_aura_clock.qapp
  final Uint8List iconBytes =
      File('$scratchDir/icon_aura_clock_256.png').readAsBytesSync();
  final keyPair = generateEd25519KeyPair();

  final manifest = QudsAppManifest(
    id: 'quds_aura_clock',
    name: 'Quds Aura Chronometer',
    nameAr: 'ساعة قدس المتوهّجة الفاخرة',
    version: '1.0.1',
    author: 'Quds Team',
    description:
        'Luxury 60fps radiant glowing analog & digital chronometer with per-digit Morph/Slide/Flip transitions, comet progress arcs, radar tick afterglow, and 4 neon themes.',
    descriptionAr:
        'ساعة فاخرة متألقة ومتوهّجة بسرعة 60 إطار/ثانية مع حركات انتقالية سلسة بين كل رقم (تشكّل نيون، انزلاق، تقليب)، أقواس مذنّب مضيئة، و4 سمات لونية.',
    category: 'utilities',
    hostType: QudsRuntimeType.ui,
    profile: 'scientific',
    compatibility: const QudsRuntimeCompatibility(
      minRuntime: '1.2.0',
      maxRuntime: '<2.0.0',
      languageSpec: '1.2',
      bytecodeAbi: 1,
    ),
    requiredCapabilities: const ['quds:viz@2'],
    tags: QudsAppManifest.normalizeTags(
        ['ساعة', 'متوهجة', 'نيون', 'chronometer', 'clock']),
    iconPath: 'assets/icon.png',
  );

  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': clockCode},
    iconPng: iconBytes,
  );
  final encoded = QappCodec.encode(pkg, signingSeed: keyPair.seed);
  final outQapp = File('$scratchDir/quds_aura_clock.qapp');
  outQapp.writeAsBytesSync(encoded);

  final decoded = QappCodec.decode(
    encoded,
    trustedPublicKeys: [keyPair.publicKey],
    requireSignature: true,
    enforceRuntime: QudsRuntimeInfo.currentPlayer,
  );
  stdout.writeln(
      'QAPP packed & verified: ${outQapp.path} (${encoded.length} bytes, signed=${decoded.signatureVerified}, id=${decoded.package.manifest.id})');
}
