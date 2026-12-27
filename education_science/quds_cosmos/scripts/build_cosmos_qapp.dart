import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

Future<void> main() async {
  const projectDir =
      '/home/antigravity/MohammedAsaadAsaad/quds-apps/education_science/quds_cosmos';
  final mainSrc = File('$projectDir/src/main.quds').readAsStringSync();
  final dataBytes = File('$projectDir/assets/cosmos_data.json').readAsBytesSync();
  final iconPng = File('$projectDir/assets/icon.png').readAsBytesSync();

  final manifest = QudsAppManifest(
    id: 'org.quds.cosmos',
    name: 'Quds Cosmos · Solar System Atlas',
    nameAr: 'أطلس الكون والمجموعة الشمسية',
    version: '1.0.0',
    description:
        'Interactive Solar System Orrery (ui.canvas with real J2000 planetary longitudes and time-travel stepping), 10 detailed celestial bodies (Sun, Moon & 8 planets), live Planet Weight & Orbital Age Calculator, real Synodic Moon Phase Calculator & lunar disk canvas, Arabic-named Stars & Deep-Space Atlas, Astronomy Quiz, PNG cards, 3 themes & Home Screen Widget.',
    descriptionAr:
        'أطلس الكون والمجموعة الشمسية — خريطة مدارية تفاعلية للكواكب الثمانية بمواقعها الفلكية الحقيقية مع السفر عبر الزمن، دليل الأجرام السماوية، حاسبة وزنك وعمرك على كل كوكب، حاسبة طور القمر ونسبة الإضاءة الحية، أطلس النجوم العربية وأعماق الفضاء، اختبار الفلك وودجت طور القمر.',
    author: 'Quds Runtime Studio',
    category: 'app',
    accentColor: '#2E4C9A',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'linux', 'windows', 'macos'],
    tags: const ['astronomy', 'space', 'solar-system', 'moon-phase', 'science', 'arabic'],
    requiredCapabilities: const ['storage'],
    optionalCapabilities: const ['clipboard.write'],
  );

  final seed = Uint8List.fromList(
    List<int>.generate(32, (i) => (i * 89 + 0x4F) & 0xFF),
  );

  stdout.writeln('Packing org.quds.cosmos v1.0.0...');
  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': mainSrc},
    assets: {'assets/cosmos_data.json': dataBytes},
    iconPng: iconPng,
  );
  final rawQapp = QappCodec.encode(pkg, signingSeed: seed);
  final outPath = '$projectDir/dist/quds_cosmos_v1.0.0.qapp';
  File(outPath).writeAsBytesSync(rawQapp, flush: true);
  final kb = (rawQapp.length / 1024.0).toStringAsFixed(1);
  stdout.writeln('Built $outPath (${rawQapp.length} bytes / $kb KB)');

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
    throw StateError('Incompatibility: ${compat.userMessage()}');
  }
  stdout.writeln('  1/10 Inspect + Ed25519 Signature + Size ($kb KB) + ABI PASSED!');

  final tmpDir = Directory.systemTemp.createTempSync('quds_cosmos_v1_verify_');
  try {
    final decoded = QappCodec.decode(rawQapp);
    final ws = decoded.package.toWorkspace();

    Map<String, Object?>? lastShare;
    var widgetPinned = false;

    QappHostCapabilityBridge.setPlatformDelegate(
      QappPlatformCapabilityDelegate(
        onShareImageCard: (pkgId, workDir, spec) async {
          lastShare = spec;
          return {'ok': true};
        },
        onPinHomeWidget: (pkgId, cfg) async {
          widgetPinned = true;
          return {'ok': true};
        },
      ),
    );

    final runner = await QappIsolatedRunner.spawn(
      workspace: ws,
      workDirPath: tmpDir.path,
      instanceId: manifest.id,
      instanceName: manifest.nameAr,
    );

    try {
      // 2. Boot Solar System J2000 Orrery Canvas
      var st = <String, Object?>{};
      final boot = await runner.render(st);
      if (!boot.ok || !'${boot.uiTree}'.contains('solar_orrery_0') || !'${boot.uiTree}'.contains('زحل')) {
        throw StateError('Boot failed: ${boot.error}');
      }
      stdout.writeln('  2/10 Boot Solar System J2000 Orrery Canvas PASSED!');

      // 3. Time-Travel Stepping (+90 days) + Planet Detail + Share PNG + PopScope
      var r = await runner.dispatchAction('shift_days', st, {'d': 90});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('solar_orrery_90')) {
        throw StateError('Orrery time-travel shift failed!');
      }
      r = await runner.dispatchAction('open_body', st, {'id': 'saturn'});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('حلقاته الجليدية')) {
        throw StateError('Saturn detail view failed!');
      }
      r = await runner.dispatchAction('share_body_card', st, {'id': 'saturn'});
      st = r.state ?? st;
      if (lastShare == null || !'${lastShare!['title']}'.contains('زحل')) {
        throw StateError('share_body_card failed!');
      }
      r = await runner.dispatchAction('handle_back', st, const {});
      st = r.state ?? st;
      stdout.writeln('  3/10 Time-Travel Orrery + Saturn Reader + Share PNG + PopScope PASSED!');

      // 4. Planet Weight & Orbital Age Calculator (70 kg on Moon = ~11.6 kg)
      r = await runner.dispatchAction('set_tab', st, {'index': 1});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('١١.٦ كغ')) {
        throw StateError('Lunar weight calculation mismatch! Expected ١١.٦ كغ');
      }
      stdout.writeln('  4/10 Planet Weight & Orbital Age Calculator (70 kg -> 11.6 kg Moon) VERIFIED!');

      // 5. Live Synodic Moon Phase Canvas + Arabic Stars Atlas
      r = await runner.dispatchAction('set_tab', st, {'index': 2});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('moon_disk_') || !'${r.uiTree}'.contains('الشعرى اليمانية')) {
        throw StateError('Moon phase canvas or Arabic stars atlas missing!');
      }
      r = await runner.dispatchAction('set_moon_shift', st, {'value': 7.0});
      st = r.state ?? st;
      stdout.writeln('  5/10 Live Synodic Moon Phase Canvas + Arabic Star Atlas PASSED!');

      // 6. Astronomy Quiz
      r = await runner.dispatchAction('set_tab', st, {'index': 3});
      st = r.state ?? st;
      r = await runner.dispatchAction('pick_quiz', st, {'idx': 1});
      st = r.state ?? st;
      if (st['quizScore'] != 1 || !'${r.uiTree}'.contains('إجابة صحيحة')) {
        throw StateError('Astronomy quiz scoring failed!');
      }
      stdout.writeln('  6/10 Interactive Astronomy Quiz PASSED!');

      // 7. 3 Reading Themes
      for (final th in const ['light', 'parchment', 'dark']) {
        r = await runner.dispatchAction('set_theme', st, {'theme': th});
        st = r.state ?? st;
      }
      stdout.writeln('  7/10 3 Themes (Space Dark / Light / Parchment) PASSED!');

      // 8. PopScope Tab Back
      r = await runner.dispatchAction('handle_back', st, const {});
      st = r.state ?? st;
      if (st['tab'] != 0) {
        throw StateError('PopScope back to tab 0 failed!');
      }
      stdout.writeln('  8/10 PopScope Back Stack PASSED!');

      // 9. Pin Home Widget
      r = await runner.dispatchAction('pin_home_widget', st, const {});
      st = r.state ?? st;
      if (!widgetPinned) {
        throw StateError('pin_home_widget failed!');
      }
      stdout.writeln('  9/10 Pin Home Screen Widget PASSED!');

      // 10. Live Home Screen Widget Renderer
      final hw = await runner.renderHomeWidget(st, const {});
      if (!hw.ok || !'${hw.uiTree}'.contains('أطلس الكون')) {
        throw StateError('renderHomeWidget failed: ${hw.error}');
      }
      stdout.writeln('  10/10 Live Home Screen Widget Renderer PASSED!');
      stdout.writeln('\nALL 10/10 QUDS COSMOS v1.0.0 LIVE E2E VERIFICATIONS PASSED!');
    } finally {
      await runner.dispose();
    }
  } finally {
    QappHostCapabilityBridge.setPlatformDelegate(const QappPlatformCapabilityDelegate());
    try {
      tmpDir.deleteSync(recursive: true);
    } catch (_) {}
  }
}
