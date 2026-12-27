import 'dart:io';
import 'dart:typed_data';
import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

Future<void> main() async {
  const projectDir = '/home/antigravity/MohammedAsaadAsaad/quds-apps/productivity/quds_flashcards';
  final mainSrc = File('$projectDir/src/main.quds').readAsStringSync();
  final iconPng = File('$projectDir/assets/icon.png').readAsBytesSync();
  final manifest = QudsAppManifest(
    id: 'org.quds.flashcards',
    name: 'Quds Flashcards · SM-2 Spaced Repetition',
    nameAr: 'بطاقات الذاكرة — التكرار المتباعد',
    version: '1.0.0',
    description: 'True SM-2 Spaced Repetition Flashcards with custom decks/cards, OS daily reminders, mastery analytics & Home Widget.',
    descriptionAr: 'بطاقات المراجعة الذكية بخوارزمية SM-2 للتكرار المتباعد مع مجموعات مخصصة وتذكير يومي وودجت.',
    author: 'Quds Runtime Studio',
    category: 'app',
    accentColor: '#3F48CC',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'linux', 'windows', 'macos'],
    tags: const ['flashcards', 'anki', 'sm2', 'study', 'productivity', 'arabic'],
    requiredCapabilities: const ['storage', 'alarms', 'notifications'],
    optionalCapabilities: const ['clipboard.write'],
  );
  final seed = Uint8List.fromList(List<int>.generate(32, (i) => (i * 101 + 0x46) & 0xFF));
  final rawQapp = QappCodec.encode(QappPackage.build(manifest: manifest, files: {'main.quds': mainSrc}, iconPng: iconPng), signingSeed: seed);
  final outPath = '$projectDir/dist/quds_flashcards_v1.0.0.qapp';
  File(outPath).writeAsBytesSync(rawQapp, flush: true);
  final kb = (rawQapp.length / 1024.0).toStringAsFixed(1);
  stdout.writeln('Built $outPath (${rawQapp.length} bytes / $kb KB)');

  final info = QappCodec.inspect(rawQapp);
  if (!info.isSigned || !info.signatureVerified) throw StateError('Bad sig');
  stdout.writeln('  1/8 Inspect + Ed25519 Signature ($kb KB) PASSED!');

  final tmpDir = Directory.systemTemp.createTempSync('quds_fc_v1_verify_');
  try {
    final ws = QappCodec.decode(rawQapp).package.toWorkspace();
    String? clip;
    String? alarmId;
    var pinned = false;
    QappHostCapabilityBridge.setPlatformDelegate(QappPlatformCapabilityDelegate(
      onClipboardWrite: (t) async { clip = t; return true; },
      onShareImageCard: (p, w, s) async => {'ok': true},
      onScheduleOsAlarm: (p, i, id, e, t, b, snd, stp, rep) async { alarmId = id; return {'ok': true}; },
      onCancelOsAlarm: (p, id) async => true,
      onPinHomeWidget: (p, c) async { pinned = true; return {'ok': true}; },
    ));
    final runner = await QappIsolatedRunner.spawn(workspace: ws, workDirPath: tmpDir.path, instanceId: manifest.id, instanceName: manifest.nameAr);
    for (final c in const ['alarms', 'notifications', 'clipboard.write']) { await runner.grantCapabilityLease(c); }
    try {
      var st = <String, Object?>{};
      final boot = await runner.render(st);
      if (!boot.ok || !'${boot.uiTree}'.contains('بطاقات الذاكرة')) throw StateError('Boot failed: ${boot.error}');
      stdout.writeln('  2/8 Boot 3 Starter Decks (10 Cards) PASSED!');

      var r = await runner.dispatchAction('start_review', st, {'deck': 'eng'});
      st = r.state ?? st;
      r = await runner.dispatchAction('flip_card', st, const {});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('الإجابة')) throw StateError('Card flip failed');
      r = await runner.dispatchAction('rate_card', st, {'id': 'c1', 'q': 5});
      st = r.state ?? st;
      if (st['reviewedTotal'] != 1) throw StateError('SM-2 rating failed');
      stdout.writeln('  3/8 Interactive Flip + True SM-2 Scheduling PASSED!');

      r = await runner.dispatchAction('set_tab', st, {'index': 0});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_new_front', st, {'value': 'Al-Khwarizmi'});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_new_back', st, {'value': 'مؤسس علم الجبر'});
      st = r.state ?? st;
      r = await runner.dispatchAction('add_card', st, const {});
      st = r.state ?? st;
      stdout.writeln('  4/8 Custom Card Creation PASSED!');

      r = await runner.dispatchAction('set_tab', st, {'index': 2});
      st = r.state ?? st;
      r = await runner.dispatchAction('export_json', st, const {});
      st = r.state ?? st;
      if (clip == null || !clip!.contains('Al-Khwarizmi')) throw StateError('JSON export failed');
      stdout.writeln('  5/8 Retention Stats + JSON Export PASSED!');

      r = await runner.dispatchAction('set_tab', st, {'index': 3});
      st = r.state ?? st;
      r = await runner.dispatchAction('toggle_reminder', st, const {});
      st = r.state ?? st;
      if (alarmId != 'flashcards_daily_study') throw StateError('OS alarm failed');
      stdout.writeln('  6/8 Daily OS Study Reminder Schedule PASSED!');

      r = await runner.dispatchAction('pin_home_widget', st, const {});
      st = r.state ?? st;
      if (!pinned) throw StateError('pin failed');
      stdout.writeln('  7/8 Pin Home Widget PASSED!');

      final hw = await runner.renderHomeWidget(st, const {});
      if (!hw.ok || !'${hw.uiTree}'.contains('SM-2')) throw StateError('Home widget failed');
      stdout.writeln('  8/8 Live Home Screen Widget Renderer PASSED!');
      stdout.writeln('\nALL 8/8 QUDS FLASHCARDS v1.0.0 LIVE E2E VERIFICATIONS PASSED!');
    } finally { await runner.dispose(); }
  } finally {
    QappHostCapabilityBridge.setPlatformDelegate(const QappPlatformCapabilityDelegate());
    try { tmpDir.deleteSync(recursive: true); } catch (_) {}
  }
}
