import 'dart:io';
import 'dart:typed_data';
import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

Future<void> main() async {
  const projectDir = '/home/antigravity/MohammedAsaadAsaad/quds-apps/education_science/quds_physics_lab';
  final mainSrc = File('$projectDir/src/main.quds').readAsStringSync();
  final iconPng = File('$projectDir/assets/icon.png').readAsBytesSync();
  final manifest = QudsAppManifest(
    id: 'org.quds.physics_lab',
    name: 'Quds Physics Lab · Mechanics & Optics',
    nameAr: 'مختبر الفيزياء — الميكانيكا والبصريات',
    version: '1.0.0',
    description: 'Live Projectile Mechanics & Thin-Lens Ray-Tracing Optics Lab on Canvas with Physics Unit Converter, Laws Reference, 10-Q Quiz & Home Widget.',
    descriptionAr: 'مختبر فيزياء حيّ للمقذوفات وتتبع أشعة العدسات الرقيقة مع محول وحدات وقوانين واختبار علمي وودجت.',
    author: 'Quds Runtime Studio',
    category: 'app',
    accentColor: '#2F54EB',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'linux', 'windows', 'macos'],
    tags: const ['physics', 'mechanics', 'optics', 'science', 'education', 'arabic'],
    requiredCapabilities: const ['storage'],
    optionalCapabilities: const ['clipboard.write'],
  );
  final seed = Uint8List.fromList(List<int>.generate(32, (i) => (i * 113 + 0x61) & 0xFF));
  final rawQapp = QappCodec.encode(
    QappPackage.build(manifest: manifest, files: {'main.quds': mainSrc}, iconPng: iconPng),
    signingSeed: seed,
  );
  Directory('$projectDir/dist').createSync(recursive: true);
  final outPath = '$projectDir/dist/quds_physics_lab_v1.0.0.qapp';
  File(outPath).writeAsBytesSync(rawQapp, flush: true);
  final kb = (rawQapp.length / 1024.0).toStringAsFixed(1);
  stdout.writeln('Built $outPath (${rawQapp.length} bytes / $kb KB)');

  final info = QappCodec.inspect(rawQapp);
  if (!info.isSigned || !info.signatureVerified) throw StateError('Bad sig');
  stdout.writeln('  1/8 Inspect + Ed25519 Signature ($kb KB) PASSED!');

  final tmpDir = Directory.systemTemp.createTempSync('quds_physics_v1_verify_');
  try {
    final ws = QappCodec.decode(rawQapp).package.toWorkspace();
    var shared = false;
    var pinned = false;
    QappHostCapabilityBridge.setPlatformDelegate(QappPlatformCapabilityDelegate(
      onShareImageCard: (p, w, s) async { shared = true; return {'ok': true}; },
      onPinHomeWidget: (p, c) async { pinned = true; return {'ok': true}; },
    ));
    final runner = await QappIsolatedRunner.spawn(
      workspace: ws, workDirPath: tmpDir.path, instanceId: manifest.id, instanceName: manifest.nameAr,
    );
    try {
      var st = <String, Object?>{};
      final boot = await runner.render(st);
      if (!boot.ok || !'${boot.uiTree}'.contains('مختبر المقذوفات')) {
        throw StateError('Boot failed: ${boot.error}');
      }
      stdout.writeln('  2/8 Boot Live Projectile Canvas (v0=30, 45°, Earth) PASSED!');

      var r = await runner.dispatchAction('set_planet', st, {'p': 'moon'});
      st = r.state ?? st;
      r = await runner.dispatchAction('share_proj_card', st, const {});
      st = r.state ?? st;
      if (!shared || !'${r.uiTree}'.contains('القمر')) throw StateError('Projectile planet/share failed');
      stdout.writeln('  3/8 Gravity Switch (Moon 1.62) + PNG Share PASSED!');

      r = await runner.dispatchAction('set_tab', st, {'index': 1});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('حقيقية مقلوبة')) throw StateError('Convex optics failed');
      r = await runner.dispatchAction('set_lens', st, {'t': 'concave'});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('خيالية معتدلة')) throw StateError('Concave optics failed');
      stdout.writeln('  4/8 Thin-Lens Optics Ray-Tracing (Convex & Concave) PASSED!');

      r = await runner.dispatchAction('set_tab', st, {'index': 2});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_uval', st, {'value': '100'});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('٣٧٣.١٥ K')) throw StateError('Unit converter failed: ${r.uiTree}');
      stdout.writeln('  5/8 Live Physics Unit Converter (100°C -> 373.15 K) PASSED!');

      r = await runner.dispatchAction('set_tab', st, {'index': 3});
      st = r.state ?? st;
      r = await runner.dispatchAction('quiz_pick', st, {'i': 1});
      st = r.state ?? st;
      if (st['quizScore'] != 1) throw StateError('Quiz scoring failed');
      stdout.writeln('  6/8 Interactive 10-Question Physics Quiz PASSED!');

      r = await runner.dispatchAction('pin_home_widget', st, const {});
      st = r.state ?? st;
      if (!pinned) throw StateError('Pin widget failed');
      stdout.writeln('  7/8 Pin Home Widget PASSED!');

      final hw = await runner.renderHomeWidget(st, const {});
      if (!hw.ok || !'${hw.uiTree}'.contains('قانون اليوم')) throw StateError('Home widget failed');
      stdout.writeln('  8/8 Live Home Screen Widget Renderer PASSED!');
      stdout.writeln('\nALL 8/8 QUDS PHYSICS LAB v1.0.0 LIVE E2E VERIFICATIONS PASSED!');
    } finally {
      await runner.dispose();
    }
  } finally {
    QappHostCapabilityBridge.setPlatformDelegate(const QappPlatformCapabilityDelegate());
    try { tmpDir.deleteSync(recursive: true); } catch (_) {}
  }
}
