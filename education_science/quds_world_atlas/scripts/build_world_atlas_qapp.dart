import 'dart:io';
import 'dart:typed_data';
import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

Future<void> main() async {
  const projectDir = '/home/antigravity/MohammedAsaadAsaad/quds-apps/education_science/quds_world_atlas';
  final mainSrc = File('$projectDir/src/main.quds').readAsStringSync();
  final iconPng = File('$projectDir/assets/icon.png').readAsBytesSync();
  final dataJson = File('$projectDir/assets/world_atlas_data.json').readAsBytesSync();
  final manifest = QudsAppManifest(
    id: 'org.quds.world_atlas',
    name: 'Quds World Atlas · Countries & Capitals',
    nameAr: 'أطلس العالم — الدول والعواصم',
    version: '1.0.0',
    description: 'Offline World Atlas with 52 Arab & Global countries, bilingual search, 2-country density comparator, Arab World stats, 12-Q Capitals Quiz & Country of the Day Home Widget.',
    descriptionAr: 'أطلس جغرافي لـ ٥٢ دولة عربية وعالمية مع البحث ومقارنة الدولتين والكثافة السكانية واختبار العواصم وودجت دولة اليوم.',
    author: 'Quds Runtime Studio',
    category: 'app',
    accentColor: '#1E40AF',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'linux', 'windows', 'macos'],
    tags: const ['atlas', 'geography', 'countries', 'capitals', 'education', 'arabic'],
    requiredCapabilities: const ['storage'],
    optionalCapabilities: const ['clipboard.write'],
  );
  final seed = Uint8List.fromList(List<int>.generate(32, (i) => (i * 131 + 0x85) & 0xFF));
  final rawQapp = QappCodec.encode(
    QappPackage.build(
      manifest: manifest,
      files: {'main.quds': mainSrc},
      iconPng: iconPng,
      assets: {'assets/world_atlas_data.json': dataJson},
    ),
    signingSeed: seed,
  );
  Directory('$projectDir/dist').createSync(recursive: true);
  final outPath = '$projectDir/dist/quds_world_atlas_v1.0.0.qapp';
  File(outPath).writeAsBytesSync(rawQapp, flush: true);
  final kb = (rawQapp.length / 1024.0).toStringAsFixed(1);
  stdout.writeln('Built $outPath (${rawQapp.length} bytes / $kb KB)');

  final info = QappCodec.inspect(rawQapp);
  if (!info.isSigned || !info.signatureVerified) throw StateError('Bad sig');
  stdout.writeln('  1/9 Inspect + Ed25519 Signature ($kb KB) PASSED!');

  final tmpDir = Directory.systemTemp.createTempSync('quds_atlas_v1_verify_');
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
      if (!boot.ok || !'${boot.uiTree}'.contains('فلسطين') || !'${boot.uiTree}'.contains('القدس الشريف')) {
        throw StateError('Boot failed: ${boot.error}');
      }
      stdout.writeln('  2/9 Boot 52 Arab & Global Countries PASSED!');

      var r = await runner.dispatchAction('set_query', st, {'value': 'Japan'});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('اليابان')) throw StateError('English search failed');
      r = await runner.dispatchAction('set_query', st, {'value': 'طوكيو'});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('اليابان')) throw StateError('Arabic capital search failed');
      r = await runner.dispatchAction('set_query', st, {'value': ''});
      st = r.state ?? st;
      stdout.writeln('  3/9 Bilingual Search (Japan & طوكيو -> اليابان) PASSED!');

      r = await runner.dispatchAction('open_country', st, {'id': 'ps'});
      st = r.state ?? st;
      r = await runner.dispatchAction('share_country', st, {'id': 'ps'});
      st = r.state ?? st;
      if (!shared || !'${r.uiTree}'.contains('المسجد الأقصى')) throw StateError('Country reader/share failed');
      stdout.writeln('  4/9 Calm Country Reader + PNG Share Card PASSED!');

      r = await runner.dispatchAction('set_tab', st, {'index': 1});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('الكثافة')) throw StateError('Compare tab failed');
      stdout.writeln('  5/9 Side-by-Side 2-Country Density Comparator PASSED!');

      r = await runner.dispatchAction('set_tab', st, {'index': 2});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('٢٢ دولة عربية')) throw StateError('Saved & Arab World stats failed');
      stdout.writeln('  6/9 Saved Countries + 22 Arab Nations Stats PASSED!');

      r = await runner.dispatchAction('set_tab', st, {'index': 3});
      st = r.state ?? st;
      r = await runner.dispatchAction('quiz_pick', st, {'i': 1});
      st = r.state ?? st;
      if (st['quizScore'] != 1) throw StateError('Capitals quiz scoring failed');
      stdout.writeln('  7/9 Interactive 12-Question Capitals Quiz PASSED!');

      r = await runner.dispatchAction('pin_home_widget', st, const {});
      st = r.state ?? st;
      if (!pinned) throw StateError('Pin widget failed');
      stdout.writeln('  8/9 Pin Home Widget PASSED!');

      final hw = await runner.renderHomeWidget(st, const {});
      if (!hw.ok || !'${hw.uiTree}'.contains('دولة اليوم')) throw StateError('Home widget failed');
      stdout.writeln('  9/9 Live Country of the Day Home Widget PASSED!');
      stdout.writeln('\nALL 9/9 QUDS WORLD ATLAS v1.0.0 LIVE E2E VERIFICATIONS PASSED!');
    } finally {
      await runner.dispose();
    }
  } finally {
    QappHostCapabilityBridge.setPlatformDelegate(const QappPlatformCapabilityDelegate());
    try { tmpDir.deleteSync(recursive: true); } catch (_) {}
  }
}
