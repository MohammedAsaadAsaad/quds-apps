import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

Future<void> main() async {
  const projectDir =
      '/home/antigravity/MohammedAsaadAsaad/quds-apps/education_science/quds_arabic_lab';
  final mainSrc = File('$projectDir/src/main.quds').readAsStringSync();
  final dataBytes = File('$projectDir/assets/arabic_data.json').readAsBytesSync();
  final iconPng = File('$projectDir/assets/icon.png').readAsBytesSync();

  final manifest = QudsAppManifest(
    id: 'org.quds.arabic_lab',
    name: 'Quds Arabic Lab · Roots, Sarf & Irab',
    nameAr: 'مختبر اللغة العربية — الصرف والإعراب',
    version: '1.0.0',
    description:
        'Interactive Arabic Language Lab — Trilateral Root Dictionary (24 core roots), Live Morphological Pattern Generator (12 scales), Word-by-Word Grammatical Parsing (Irab), Classical Poetic Meters (Bahur), Quiz, PNG Cards, 3 Themes & Home Widget.',
    descriptionAr:
        'مختبر اللغة العربية — معجم الجذور الثلاثية ومشتقاتها، محرّك الميزان الصرفي التفاعلي (١٢ وزناً صرفياً)، نماذج الإعراب التفصيلي، دليل بحور الشعر العربي، اختبار العربية وودجت جذر اليوم.',
    author: 'Quds Runtime Studio',
    category: 'app',
    accentColor: '#7A2438',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'linux', 'windows', 'macos'],
    tags: const ['arabic', 'dictionary', 'grammar', 'sarf', 'irab', 'poetry', 'education'],
    requiredCapabilities: const ['storage'],
    optionalCapabilities: const ['clipboard.write'],
  );

  final seed = Uint8List.fromList(List<int>.generate(32, (i) => (i * 97 + 0x44) & 0xFF));
  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': mainSrc},
    assets: {'assets/arabic_data.json': dataBytes},
    iconPng: iconPng,
  );
  final rawQapp = QappCodec.encode(pkg, signingSeed: seed);
  final outPath = '$projectDir/dist/quds_arabic_lab_v1.0.0.qapp';
  File(outPath).writeAsBytesSync(rawQapp, flush: true);
  final kb = (rawQapp.length / 1024.0).toStringAsFixed(1);
  stdout.writeln('Built $outPath (${rawQapp.length} bytes / $kb KB)');

  final info = QappCodec.inspect(rawQapp);
  if (!info.isSigned || !info.signatureVerified) throw StateError('Bad sig');
  stdout.writeln('  1/9 Inspect + Ed25519 Signature ($kb KB) PASSED!');

  final tmpDir = Directory.systemTemp.createTempSync('quds_arabic_v1_verify_');
  try {
    final ws = QappCodec.decode(rawQapp).package.toWorkspace();
    String? lastClip;
    Map<String, Object?>? lastShare;
    var pinned = false;
    QappHostCapabilityBridge.setPlatformDelegate(QappPlatformCapabilityDelegate(
      onClipboardWrite: (t) async { lastClip = t; return true; },
      onShareImageCard: (p, w, spec) async { lastShare = spec; return {'ok': true}; },
      onPinHomeWidget: (p, c) async { pinned = true; return {'ok': true}; },
    ));
    final runner = await QappIsolatedRunner.spawn(
      workspace: ws, workDirPath: tmpDir.path, instanceId: manifest.id, instanceName: manifest.nameAr,
    );
    await runner.grantCapabilityLease('clipboard.write');
    try {
      var st = <String, Object?>{};
      final boot = await runner.render(st);
      if (!boot.ok || !'${boot.uiTree}'.contains('معجم الجذور') || !'${boot.uiTree}'.contains('ك ت ب')) {
        throw StateError('Boot failed: ${boot.error}');
      }
      stdout.writeln('  2/9 Boot 24-Root Arabic Dictionary PASSED!');

      var r = await runner.dispatchAction('send_to_sarf', st, {'root': 'نصر'});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('مَنْصُور') || !'${r.uiTree}'.contains('اِسْتَنْصَرَ')) {
        throw StateError('Live Sarf morphological generator failed!');
      }
      r = await runner.dispatchAction('copy_sarf', st, const {});
      st = r.state ?? st;
      if (lastClip == null || !lastClip!.contains('مَنْصُور')) throw StateError('copy_sarf failed!');
      stdout.writeln('  3/9 Live Sarf Morphological Engine (نصر -> مَنْصُور، اِسْتَنْصَرَ) VERIFIED!');

      r = await runner.dispatchAction('share_root_card', st, {'r': 'ع ل م', 'm': 'المعرفة', 'ex': 'وقل رب زدني علما'});
      st = r.state ?? st;
      if (lastShare == null || !'${lastShare!['title']}'.contains('ع ل م')) throw StateError('share failed');
      stdout.writeln('  4/9 Share Root PNG Card PASSED!');

      r = await runner.dispatchAction('set_tab', st, {'index': 2});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('مبتدأ مرفوع')) throw StateError('Irab view failed');
      r = await runner.dispatchAction('set_gram_sub', st, {'sub': 'bahur'});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('بحر الطويل') || !'${r.uiTree}'.contains('مُتَفَاعِلُنْ')) throw StateError('Bahur failed');
      stdout.writeln('  5/9 Word-by-Word Irab + 6 Classical Poetic Meters PASSED!');

      r = await runner.dispatchAction('set_tab', st, {'index': 3});
      st = r.state ?? st;
      r = await runner.dispatchAction('pick_quiz', st, {'idx': 1});
      st = r.state ?? st;
      if (st['quizScore'] != 1) throw StateError('Quiz failed');
      stdout.writeln('  6/9 Arabic Grammar/Sarf Quiz PASSED!');

      r = await runner.dispatchAction('set_theme', st, {'theme': 'dark'});
      st = r.state ?? st;
      r = await runner.dispatchAction('handle_back', st, const {});
      st = r.state ?? st;
      if (st['tab'] != 0) throw StateError('PopScope failed');
      stdout.writeln('  7/9 Dark Theme + PopScope Back Stack PASSED!');

      r = await runner.dispatchAction('pin_home_widget', st, const {});
      st = r.state ?? st;
      if (!pinned) throw StateError('pin widget failed');
      stdout.writeln('  8/9 Pin Home Widget PASSED!');

      final hw = await runner.renderHomeWidget(st, const {});
      if (!hw.ok || !'${hw.uiTree}'.contains('جذر اليوم')) throw StateError('Home widget failed');
      stdout.writeln('  9/9 Live Home Screen Widget Renderer PASSED!');
      stdout.writeln('\nALL 9/9 QUDS ARABIC LAB v1.0.0 LIVE E2E VERIFICATIONS PASSED!');
    } finally {
      await runner.dispose();
    }
  } finally {
    QappHostCapabilityBridge.setPlatformDelegate(const QappPlatformCapabilityDelegate());
    try { tmpDir.deleteSync(recursive: true); } catch (_) {}
  }
}
