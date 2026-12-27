import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';

Future<void> main() async {
  const artDir =
      '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13';
  const scratchDir = '$artDir/scratch';

  final clockCode = File('$scratchDir/quds_neon_clock.quds').readAsStringSync();

  // 1. Test across all interactive toggle combinations
  for (final smooth in [true, false]) {
    for (final h24 in [true, false]) {
      for (final ticks in [true, false]) {
        final session = QudsSession(policy: QudsExecutionPolicy.scientific());
        final res = await session.run(
          clockCode,
          interactiveInputs: {
            'smooth': smooth,
            'h24': h24,
            'ticks': ticks,
          },
        );
        if (!res.succeeded) {
          stderr.writeln(
              'Clock failed (smooth=$smooth, h24=$h24, ticks=$ticks): ${res.error}');
          exit(1);
        }
        if (res.lastGeometryScene == null) {
          stderr.writeln('Clock produced no geometry scene!');
          exit(1);
        }
      }
    }
  }

  // 2. Test timeline animation (10 frames at 30fps)
  final animSession = QudsSession(policy: QudsExecutionPolicy.scientific());
  final frames = await animSession.runTimeline(
    clockCode,
    frames: 10,
    dt: 1.0 / 30.0,
  );
  for (var i = 0; i < frames.length; i++) {
    if (!frames[i].succeeded) {
      stderr.writeln('Frame $i failed: ${frames[i].error}');
      exit(1);
    }
  }
  final lastScene = frames.last.lastGeometryScene!;
  for (final p in lastScene.primitives) {
    if (p is QudsGeoLabel) {
      if (p.text.contains('null') || p.text.isEmpty) {
        stderr.writeln('Invalid label text in ${p.id}: "${p.text}"');
        exit(1);
      }
    }
  }
  final labelTexts = [
    for (final p in lastScene.primitives)
      if (p is QudsGeoLabel) '${p.id}="${p.text}"'
  ];
  stdout.writeln(
      'Clock timeline OK: 10 frames, ${lastScene.primitives.length} primitives, labels=$labelTexts');

  // Save SVG preview
  File('$scratchDir/quds_neon_clock_preview.svg')
      .writeAsStringSync(lastScene.toSvg(width: 720, height: 500));

  // 3. Pack & Ed25519-sign .qapp
  final Uint8List iconBytes =
      File('$scratchDir/icon_neon_clock_256.png').readAsBytesSync();
  final keyPair = generateEd25519KeyPair();

  final manifest = QudsAppManifest(
    id: 'quds_neon_clock',
    name: 'Quds Neon Clock',
    nameAr: 'ساعة قدس بالوقت الحقيقي',
    version: '1.0.1',
    author: 'Quds Team',
    description:
        'Real-time analog & digital neon clock with golden bezel, smooth 30fps sweep, 12h/24h mode, and glowing hour/minute/second cards.',
    descriptionAr:
        'ساعة تناظرية ورقمية بالوقت الحقيقي بإطار ذهبي متوهّج، حركة عقارب ناعمة، نظام 12/24 ساعة، وبطاقات ساعات ودقائق وثوانٍ ملونة.',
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
    tags: QudsAppManifest.normalizeTags(['ساعة', 'وقت', 'نيون', 'clock']),
    iconPath: 'assets/icon.png',
  );

  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': clockCode},
    iconPng: iconBytes,
  );
  final encoded = QappCodec.encode(pkg, signingSeed: keyPair.seed);
  final outQapp = File('$scratchDir/quds_neon_clock.qapp');
  outQapp.writeAsBytesSync(encoded);

  // Verify decode + signature + Player runtime compatibility
  final decoded = QappCodec.decode(
    encoded,
    trustedPublicKeys: [keyPair.publicKey],
    requireSignature: true,
    enforceRuntime: QudsRuntimeInfo.currentPlayer,
  );
  stdout.writeln(
      'QAPP packed & verified: ${outQapp.path} (${encoded.length} bytes, signed=${decoded.signatureVerified}, id=${decoded.package.manifest.id})');
}
