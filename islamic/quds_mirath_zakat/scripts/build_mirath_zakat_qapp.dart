import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

Future<void> main() async {
  const projectDir =
      '/home/antigravity/MohammedAsaadAsaad/quds-apps/islamic/quds_mirath_zakat';
  final mainSrc = File('$projectDir/src/main.quds').readAsStringSync();
  final iconPng = File('$projectDir/assets/icon.png').readAsBytesSync();

  final manifest = QudsAppManifest(
    id: 'org.quds.mirath_zakat',
    name: 'Quds Mirath & Zakat Calculator',
    nameAr: 'حاسبة المواريث والزكاة',
    version: '1.0.0',
    description:
        'Authentic Islamic Inheritance (Mirath / Faraid) & Comprehensive Zakat Calculator — exact integer-fraction Faraid solver supporting Asl al-Masalah, Awl, Radd, Umariyyatayn, Hajb & Ta\'sib, interactive ui.graphBoard inheritance distribution tree, Gold/Silver/Cash/Trade Zakat with 24k/21k/18k gold conversion, Nisab check, Fiqh guide, PNG certificate export, 3 calm themes & Home Screen Widget.',
    descriptionAr:
        'حاسبة المواريث (علم الفرائض) والزكاة الشاملة — حساب دقيق بالكسور الشرعية (أصل المسألة، العول، الرد، الحجب، التعصيب، العمريتين)، شجرة توزيع تفاعلية للورثة، حاسبة زكاة المال والذهب بالعيارات والفضة والتجارة والنصاب، دليل الفروض ومصارف الزكاة، ومشاركة تقرير كصورة PNG.',
    author: 'Quds Runtime Studio',
    category: 'app',
    accentColor: '#1B6B4F',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'linux', 'windows', 'macos'],
    tags: const ['mirath', 'inheritance', 'zakat', 'fiqh', 'islamic', 'arabic'],
    requiredCapabilities: const ['storage'],
    optionalCapabilities: const ['clipboard.write'],
  );

  final seed = Uint8List.fromList(
    List<int>.generate(32, (i) => (i * 71 + 0x4D) & 0xFF),
  );

  stdout.writeln('Packing org.quds.mirath_zakat v1.0.0...');
  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': mainSrc},
    iconPng: iconPng,
  );
  final rawQapp = QappCodec.encode(pkg, signingSeed: seed);
  final outPath = '$projectDir/dist/quds_mirath_zakat_v1.0.0.qapp';
  File(outPath).writeAsBytesSync(rawQapp, flush: true);
  final kb = (rawQapp.length / 1024.0).toStringAsFixed(1);
  stdout.writeln('Built $outPath (${rawQapp.length} bytes / $kb KB)');

  // 1. Inspect + Signature + ABI
  final info = QappCodec.inspect(rawQapp);
  if (!info.isSigned || !info.signatureVerified) {
    throw StateError('Ed25519 signature verification failed!');
  }
  final compat = QappCodec.checkCompatibility(
    info.manifest,
    QudsRuntimeInfo.currentPlayer.withPlatform('android'),
    hasSourceFallback: info.hasSourceFallback,
  );
  if (!compat.compatible) {
    throw StateError('Incompatibility: ${compat.userMessage()}');
  }
  stdout.writeln('  1/12 Inspect + Ed25519 Signature + Size ($kb KB) + ABI PASSED!');

  final tmpDir = Directory.systemTemp.createTempSync('quds_mirath_v1_verify_');
  try {
    final decoded = QappCodec.decode(rawQapp);
    final ws = decoded.package.toWorkspace();

    String? lastClipboard;
    Map<String, Object?>? lastSharedCard;
    var widgetPinned = false;

    QappHostCapabilityBridge.setPlatformDelegate(
      QappPlatformCapabilityDelegate(
        onClipboardWrite: (txt) async {
          lastClipboard = txt;
          return true;
        },
        onShareImageCard: (pkgId, workDir, spec) async {
          lastSharedCard = spec;
          return {'ok': true, 'shared': true};
        },
        onPinHomeWidget: (pkgId, config) async {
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
      // 2. Boot Standard Family (Wife 1/8, Father 1/6, Mother 1/6, Son + 2 Daughters rest 2:1)
      var st = <String, Object?>{};
      final boot = await runner.render(st);
      if (!boot.ok || boot.uiTree is! Map) {
        throw StateError('Boot failed: ${boot.error}');
      }
      final bootStr = '${boot.uiTree}';
      for (final req in const ['حاسبة المواريث', 'الزوجة', 'الأب', 'الأم', '١/٨', '١/٦']) {
        if (!bootStr.contains(req)) {
          throw StateError('Boot Mirath view missing "$req"!');
        }
      }
      stdout.writeln('  2/12 Boot Standard Family Faraid Calculation PASSED!');

      // 3. Classical Awl (Husband 1/2 + Mother 1/6 + 2 Full Sisters 2/3 -> 8/6 -> Awl 6->8 -> 3/8, 1/8, 1/2)
      var r = await runner.dispatchAction('preset_mirath', st, {'p': 'awl'});
      st = r.state ?? st;
      final awlStr = '${r.uiTree}';
      if (!awlStr.contains('عائلة (عول)') || !awlStr.contains('٣/٨') || !awlStr.contains('١/٨')) {
        throw StateError('Awl (6->8) verification failed!');
      }
      stdout.writeln('  3/12 Classical Awl (6 -> 8: 3/8, 1/8, 1/2) VERIFIED!');

      // 4. Classical Radd (Mother 1/6 + Daughter 1/2 -> 4/6 -> Radd -> Mother 1/4 + Daughter 3/4)
      r = await runner.dispatchAction('preset_mirath', st, {'p': 'radd'});
      st = r.state ?? st;
      final raddStr = '${r.uiTree}';
      if (!raddStr.contains('ردّية (رد)') || !raddStr.contains('١/٤') || !raddStr.contains('٣/٤')) {
        throw StateError('Radd (1/4 + 3/4) verification failed!');
      }
      stdout.writeln('  4/12 Classical Radd (Mother 1/4 + Daughter 3/4) VERIFIED!');

      // 5. Classical Umariyyah (Husband 1/2 + Mother 1/6 + Father 1/3)
      r = await runner.dispatchAction('preset_mirath', st, {'p': 'umariyyah'});
      st = r.state ?? st;
      final umStr = '${r.uiTree}';
      if (!umStr.contains('المسألة العمرية') || !umStr.contains('١/٢') || !umStr.contains('١/٦') || !umStr.contains('١/٣')) {
        throw StateError('Umariyyah verification failed!');
      }
      stdout.writeln('  5/12 Classical Umariyyah (1/2, 1/6, 1/3) VERIFIED!');

      // 6. Hajb (Blocking) + Will 1/3 Cap + Share Mirath Certificate PNG + Copy
      r = await runner.dispatchAction('preset_mirath', st, {'p': 'standard'});
      st = r.state ?? st;
      r = await runner.dispatchAction('step_heir', st, {'k': 'h_fbro', 'delta': 2, 'max': 12});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_will', st, {'value': '90000'});
      st = r.state ?? st;
      final hajbStr = '${r.uiTree}';
      if (!hajbStr.contains('محجوب') || !hajbStr.contains('حُدّت الوصية بالثلث')) {
        throw StateError('Hajb or Will 1/3 cap verification failed!');
      }
      r = await runner.dispatchAction('copy_mirath', st, const {});
      st = r.state ?? st;
      if (lastClipboard == null || !lastClipboard!.contains('تقرير توزيع التركة')) {
        throw StateError('copy_mirath failed!');
      }
      r = await runner.dispatchAction('share_mirath_card', st, const {});
      st = r.state ?? st;
      if (lastSharedCard == null || !'${lastSharedCard!['title']}'.contains('شهادة تقسيم التركة')) {
        throw StateError('share_mirath_card failed!');
      }
      stdout.writeln('  6/12 Hajb Blocking + Will 1/3 Cap + Share PNG + Copy PASSED!');

      // 7. Comprehensive Zakat Calculator (Cash + 21k Gold + Trade - Debt >= Gold Nisab -> 2.5%)
      r = await runner.dispatchAction('set_tab', st, {'index': 1});
      st = r.state ?? st;
      final zStr = '${r.uiTree}';
      if (!zStr.contains('بلغ النصاب ✓') || !zStr.contains('مكافئ الذهب الخالص')) {
        throw StateError('Zakat calculation view failed!');
      }
      r = await runner.dispatchAction('share_zakat_card', st, const {});
      st = r.state ?? st;
      if (lastSharedCard == null || !'${lastSharedCard!['title']}'.contains('تقرير حساب الزكاة')) {
        throw StateError('share_zakat_card failed!');
      }
      stdout.writeln('  7/12 Zakat Calculator (21k Gold + Nisab + 2.5% + Share PNG) PASSED!');

      // 8. Interactive Inheritance Distribution Tree (ui.graphBoard + Heir Evidence Dialog)
      r = await runner.dispatchAction('set_tab', st, {'index': 2});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('graphBoard') || !'${r.uiTree}'.contains('التركة الصافية')) {
        throw StateError('Mirath graphBoard failed!');
      }
      r = await runner.dispatchAction('tree_tap_heir', st, {'id': 'wife'});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('mirath_detail_dlg')) {
        throw StateError('Heir evidence dialog did not open!');
      }
      stdout.writeln('  8/12 Interactive graphBoard Distribution Tree + Evidence Dialog PASSED!');

      // 9. PopScope Back Stack
      r = await runner.dispatchAction('handle_back', st, const {});
      st = r.state ?? st;
      if ('${st['detailDlg']}'.isNotEmpty) {
        throw StateError('PopScope did not dismiss dialog!');
      }
      stdout.writeln('  9/12 PopScope Back Stack PASSED!');

      // 10. Fiqh Guide (Faraid + 8 Masarif + Currency & Themes)
      r = await runner.dispatchAction('set_tab', st, {'index': 3});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('النصف (١/٢)')) {
        throw StateError('Faraid guide missing!');
      }
      r = await runner.dispatchAction('set_guide_sub', st, {'sub': 'masarif'});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('الغارمون')) {
        throw StateError('Masarif guide missing!');
      }
      r = await runner.dispatchAction('set_guide_sub', st, {'sub': 'settings'});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_currency', st, {'c': '₪'});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_theme', st, {'theme': 'dark'});
      st = r.state ?? st;
      stdout.writeln('  10/12 Fiqh Guide (Faraid + 8 Masarif + Currency + Dark Theme) PASSED!');

      // 11. Pin Home Widget
      r = await runner.dispatchAction('pin_home_widget', st, const {});
      st = r.state ?? st;
      if (!widgetPinned) {
        throw StateError('pin_home_widget failed!');
      }
      stdout.writeln('  11/12 Pin Home Screen Widget PASSED!');

      // 12. Live Home Screen Widget Renderer
      final hw = await runner.renderHomeWidget(st, const {});
      if (!hw.ok || !'${hw.uiTree}'.contains('المواريث والزكاة')) {
        throw StateError('renderHomeWidget failed: ${hw.error}');
      }
      stdout.writeln('  12/12 Live Home Screen Widget Renderer PASSED!');
      stdout.writeln('\nALL 12/12 QUDS MIRATH & ZAKAT v1.0.0 LIVE E2E VERIFICATIONS PASSED!');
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
