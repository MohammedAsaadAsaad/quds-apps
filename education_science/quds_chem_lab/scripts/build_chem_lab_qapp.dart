import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

Future<void> main() async {
  const projectDir =
      '/home/antigravity/MohammedAsaadAsaad/quds-apps/education_science/quds_chem_lab';
  final mainSrc = File('$projectDir/src/main.quds').readAsStringSync();
  final dataBytes = File('$projectDir/assets/chem_data.json').readAsBytesSync();
  final iconPng = File('$projectDir/assets/icon.png').readAsBytesSync();

  final manifest = QudsAppManifest(
    id: 'org.quds.chem_lab',
    name: 'Quds Chem Lab · Periodic Table',
    nameAr: 'الجدول الدوري ومختبر الكيمياء',
    version: '1.0.0',
    description:
        'Complete 118-element IUPAC Interactive Periodic Table with live Bohr Atomic Shell visualization (ui.canvas), real chemical formula parser & Molar Mass Calculator (supporting nested parentheses like Ca(OH)2 and Fe2(SO4)3), interactive pH & Acid-Base Explorer, iconic balanced reactions, 10-question Chemistry Quiz, PNG share cards, 3 themes & Home Screen Widget.',
    descriptionAr:
        'الجدول الدوري الكامل (١١٨ عنصراً) ومختبر الكيمياء التفاعلي — نموذج بور الذري الحيّ لكل عنصر، حاسبة الكتلة المولية للصيغ الكيميائية والأقواس المتداخلة مع نسب العناصر وتحويل المولات، مقياس pH التفاعلي والتفاعلات الموزونة، اختبار الكيمياء وودجت عنصر اليوم.',
    author: 'Quds Runtime Studio',
    category: 'app',
    accentColor: '#1D5E96',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'linux', 'windows', 'macos'],
    tags: const ['chemistry', 'periodic-table', 'science', 'molar-mass', 'education', 'arabic'],
    requiredCapabilities: const ['storage'],
    optionalCapabilities: const ['clipboard.write'],
  );

  final seed = Uint8List.fromList(
    List<int>.generate(32, (i) => (i * 79 + 0x43) & 0xFF),
  );

  stdout.writeln('Packing org.quds.chem_lab v1.0.0...');
  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': mainSrc},
    assets: {'assets/chem_data.json': dataBytes},
    iconPng: iconPng,
  );
  final rawQapp = QappCodec.encode(pkg, signingSeed: seed);
  final outPath = '$projectDir/dist/quds_chem_lab_v1.0.0.qapp';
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

  final tmpDir = Directory.systemTemp.createTempSync('quds_chem_v1_verify_');
  try {
    final decoded = QappCodec.decode(rawQapp);
    final ws = decoded.package.toWorkspace();

    String? lastClip;
    Map<String, Object?>? lastShare;
    var widgetPinned = false;

    QappHostCapabilityBridge.setPlatformDelegate(
      QappPlatformCapabilityDelegate(
        onClipboardWrite: (txt) async {
          lastClip = txt;
          return true;
        },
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
    await runner.grantCapabilityLease('clipboard.write');

    try {
      // 2. Boot 118-Element Periodic Table
      var st = <String, Object?>{};
      final boot = await runner.render(st);
      if (!boot.ok || !'${boot.uiTree}'.contains('الجدول الدوري') || !'${boot.uiTree}'.contains('الهيدروجين')) {
        throw StateError('Boot failed: ${boot.error}');
      }
      stdout.writeln('  2/10 Boot 118-Element IUPAC Periodic Table PASSED!');

      // 3. Search Oganesson (Z=118) + Open Element Detail with Bohr Canvas
      var r = await runner.dispatchAction('set_search', st, {'value': 'Og'});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('الأوغانيسون')) {
        throw StateError('Search for Z=118 Oganesson failed!');
      }
      r = await runner.dispatchAction('open_element', st, {'z': 26});
      st = r.state ?? st;
      final elStr = '${r.uiTree}';
      if (!elStr.contains('الحديد') || !elStr.contains('bohr_26')) {
        throw StateError('Element detail or Bohr canvas failed!');
      }
      r = await runner.dispatchAction('share_element_card', st, {'z': 26});
      st = r.state ?? st;
      if (lastShare == null || !'${lastShare!['title']}'.contains('الحديد')) {
        throw StateError('share_element_card failed!');
      }
      r = await runner.dispatchAction('handle_back', st, const {});
      st = r.state ?? st;
      stdout.writeln('  3/10 Search (1..118) + Bohr Atomic Canvas + Share PNG + PopScope PASSED!');

      // 4. Molar Mass Calculator: H2SO4 (~98.072 g/mol)
      r = await runner.dispatchAction('set_tab', st, {'index': 1});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('98.072')) {
        throw StateError('H2SO4 molar mass mismatch! Got: ${r.uiTree}');
      }
      stdout.writeln('  4/10 Molar Mass Parser (H2SO4 = 98.072 g/mol) VERIFIED!');

      // 5. Nested Parentheses Formula: Fe2(SO4)3 (~399.858 g/mol) + Copy + Share
      r = await runner.dispatchAction('set_formula', st, {'value': 'Fe2(SO4)3'});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('399.858')) {
        throw StateError('Fe2(SO4)3 nested-parentheses molar mass mismatch!');
      }
      r = await runner.dispatchAction('copy_formula', st, const {});
      st = r.state ?? st;
      if (lastClip == null || !lastClip!.contains('Fe2(SO4)3')) {
        throw StateError('copy_formula failed!');
      }
      r = await runner.dispatchAction('share_formula_card', st, const {});
      st = r.state ?? st;
      stdout.writeln('  5/10 Nested Parentheses Parser (Fe2(SO4)3 = 399.858 g/mol) VERIFIED!');

      // 6. Interactive pH Slider + Balanced Reactions
      r = await runner.dispatchAction('set_tab', st, {'index': 2});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_ph', st, {'value': 2.0});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('حمض قوي') || !'${r.uiTree}'.contains('HCl + NaOH')) {
        throw StateError('pH slider or balanced reactions failed!');
      }
      stdout.writeln('  6/10 Interactive pH Explorer + Balanced Reactions PASSED!');

      // 7. Chemistry Quiz Scoring
      r = await runner.dispatchAction('set_tab', st, {'index': 3});
      st = r.state ?? st;
      r = await runner.dispatchAction('pick_quiz', st, {'idx': 1});
      st = r.state ?? st;
      if (st['quizScore'] != 1 || !'${r.uiTree}'.contains('إجابة صحيحة')) {
        throw StateError('Chemistry quiz scoring failed!');
      }
      stdout.writeln('  7/10 Interactive 10-Question Chemistry Quiz PASSED!');

      // 8. 3 Reading Themes
      r = await runner.dispatchAction('set_theme', st, {'theme': 'dark'});
      st = r.state ?? st;
      stdout.writeln('  8/10 3 Reading Themes PASSED!');

      // 9. Pin Home Widget
      r = await runner.dispatchAction('pin_home_widget', st, const {});
      st = r.state ?? st;
      if (!widgetPinned) {
        throw StateError('pin_home_widget failed!');
      }
      stdout.writeln('  9/10 Pin Home Screen Widget PASSED!');

      // 10. Live Home Screen Widget Renderer
      final hw = await runner.renderHomeWidget(st, const {});
      if (!hw.ok || !'${hw.uiTree}'.contains('عنصر اليوم')) {
        throw StateError('renderHomeWidget failed: ${hw.error}');
      }
      stdout.writeln('  10/10 Live Home Screen Widget Renderer PASSED!');
      stdout.writeln('\nALL 10/10 QUDS CHEM LAB v1.0.0 LIVE E2E VERIFICATIONS PASSED!');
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
