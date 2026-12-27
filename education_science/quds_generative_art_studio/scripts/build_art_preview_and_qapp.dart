import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';

Future<void> main() async {
  final root = Directory.current.path;
  final artDir =
      '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13';
  final scratchDir = Directory('$artDir/scratch')..createSync(recursive: true);

  final spiralCode =
      File('$root/examples/generative_art/rainbow_spiral.quds').readAsStringSync();
  final lotusCode =
      File('$root/examples/generative_art/lotus_bloom.quds').readAsStringSync();
  final pendulumCode =
      File('$root/examples/generative_art/double_pendulum_chaos.quds')
          .readAsStringSync();
  final studioCode =
      File('$root/examples/generative_art/generative_art_studio.quds')
          .readAsStringSync();

  // 1. Run Rainbow Spiral
  final spiralSession = QudsSession(policy: QudsExecutionPolicy.scientific());
  final spiralRes = await spiralSession.run(spiralCode);
  if (!spiralRes.succeeded) {
    stderr.writeln('Spiral failed: ${spiralRes.error}');
    exit(1);
  }
  final spiralSvg = spiralRes.lastGeometryScene!.toSvg(width: 560, height: 560);
  stdout.writeln(
      'Spiral OK: ${spiralRes.lastGeometryScene!.primitives.length} primitives');

  // 2. Run Lotus Bloom across frames
  final lotusSession = QudsSession(policy: QudsExecutionPolicy.scientific());
  final lotusFrames =
      await lotusSession.runTimeline(lotusCode, frames: 5, dt: 1.0);
  for (final f in lotusFrames) {
    if (!f.succeeded) {
      stderr.writeln('Lotus failed: ${f.error}');
      exit(1);
    }
  }
  final lotusSvgMid =
      lotusFrames[2].lastGeometryScene!.toSvg(width: 560, height: 560);
  final lotusSvgFull =
      lotusFrames[4].lastGeometryScene!.toSvg(width: 560, height: 560);
  stdout.writeln(
      'Lotus OK: full bloom ${lotusFrames[4].lastGeometryScene!.primitives.length} primitives');

  // 3. Run Double Pendulum Chaos up to ~6.25s (260 frames * 3 * 0.008 = 6.24s)
  final pendSession = QudsSession(policy: QudsExecutionPolicy.scientific());
  final sw = Stopwatch()..start();
  final pendFrames = await pendSession.runTimeline(
    pendulumCode,
    frames: 260,
    dt: 1.0 / 60.0,
  );
  sw.stop();
  for (final f in pendFrames) {
    if (!f.succeeded) {
      stderr.writeln('Pendulum failed: ${f.error}');
      exit(1);
    }
  }
  final pendSvg =
      pendFrames.last.lastGeometryScene!.toSvg(width: 560, height: 560);
  stdout.writeln(
      'Pendulum OK: 260 frames (t=6.24s, 150 pendulums) in ${sw.elapsedMilliseconds}ms (${(sw.elapsedMilliseconds / 260.0).toStringAsFixed(2)} ms/frame)');

  // 4. Verify combined studio app in all 3 modes
  for (final m in ['spiral', 'lotus', 'pendulum']) {
    final s = QudsSession(policy: QudsExecutionPolicy.scientific());
    final r = await s.run(studioCode, interactiveInputs: {'art_mode': m});
    if (!r.succeeded) {
      stderr.writeln('Studio mode=$m failed: ${r.error}');
      exit(1);
    }
    stdout.writeln('Studio mode=$m OK (${r.lastGeometryScene?.title})');
  }

  // Save SVGs for inspection / embedding
  File('${scratchDir.path}/spiral.svg').writeAsStringSync(spiralSvg);
  File('${scratchDir.path}/lotus_mid.svg').writeAsStringSync(lotusSvgMid);
  File('${scratchDir.path}/lotus_full.svg').writeAsStringSync(lotusSvgFull);
  File('${scratchDir.path}/pendulum.svg').writeAsStringSync(pendSvg);

  // 5. Pack signed .qapp with crisp 256x256 PNG icon
  final iconPngFile = File('${scratchDir.path}/icon_generative_art_256.png');
  final Uint8List iconBytes = iconPngFile.readAsBytesSync();
  final keyPair = generateEd25519KeyPair();
  final manifest = QudsAppManifest(
    id: 'quds_generative_art_studio',
    name: 'Quds Generative Art & Chaos',
    nameAr: 'استوديو قدس للفن التوليدي والفوضى',
    version: '1.0.0',
    author: 'Quds Team',
    description:
        '3-in-1 live 60fps generative art studio: Rainbow Hexagonal Spiral (quds:pen), Animated Lotus Bloom (QUDS-178), and 150 Double Pendulums Chaos (vectorized Float64Array).',
    descriptionAr:
        'استوديو تفاعلي 3 في 1 بسرعة 60 إطار/ثانية: الحلزون السداسي، تفتح زهرة اللوتس، وفوضى 150 بندولاً مزدوجاً بحسابات متجهية.',
    category: 'math',
    hostType: QudsRuntimeType.ui,
    profile: 'scientific',
    compatibility: const QudsRuntimeCompatibility(
      minRuntime: '1.2.0',
      maxRuntime: '<2.0.0',
      languageSpec: '1.2',
      bytecodeAbi: 1,
    ),
    requiredCapabilities: const ['quds:pen@1', 'quds:viz@2'],
    tags: QudsAppManifest.normalizeTags(
        ['فن-توليدي', 'فيزياء', 'رياضيات', 'turtle', 'chaos']),
    iconPath: 'assets/icon.png',
  );

  final pkg = QappPackage.build(
    manifest: manifest,
    files: {
      'main.quds': studioCode,
      'rainbow_spiral.quds': spiralCode,
      'lotus_bloom.quds': lotusCode,
      'double_pendulum_chaos.quds': pendulumCode,
    },
    iconPng: iconBytes,
  );
  final encoded = QappCodec.encode(pkg, signingSeed: keyPair.seed);
  final outQapp = File('${scratchDir.path}/quds_generative_art_studio.qapp');
  outQapp.writeAsBytesSync(encoded);

  // Verify decode + signature
  final decoded = QappCodec.decode(
    encoded,
    trustedPublicKeys: [keyPair.publicKey],
    requireSignature: true,
    enforceRuntime: QudsRuntimeInfo.currentPlayer,
  );
  stdout.writeln(
      'QAPP packed & verified: ${outQapp.path} (${encoded.length} bytes, signed=${decoded.signatureVerified})');

  // Write JSON payload for HTML artifact builder
  File('${scratchDir.path}/showcase_data.json').writeAsStringSync(jsonEncode({
    'spiralSvg': spiralSvg,
    'lotusMidSvg': lotusSvgMid,
    'lotusFullSvg': lotusSvgFull,
    'pendulumSvg': pendSvg,
    'spiralCode': spiralCode,
    'lotusCode': lotusCode,
    'pendulumCode': pendulumCode,
    'pendulumMsPerFrame': (sw.elapsedMilliseconds / 260.0).toStringAsFixed(2),
    'qappBytes': encoded.length,
  }));
}
