import 'dart:io';
import 'dart:typed_data';
import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

Future<void> main() async {
  const projectDir = '/home/antigravity/MohammedAsaadAsaad/quds-apps/productivity/quds_habits';
  final mainSrc = File('$projectDir/src/main.quds').readAsStringSync();
  final iconPng = File('$projectDir/assets/icon.png').readAsBytesSync();
  final manifest = QudsAppManifest(
    id: 'org.quds.habits',
    name: 'Quds Habits · Daily Streaks & Routines',
    nameAr: 'عاداتي — متابع العادات والسلاسل',
    version: '1.0.0',
    description: 'Daily habit tracker with haptic check-ins, streaks, 7-day consistency visual log, PNG share card, OS daily alarms & Home Widget.',
    descriptionAr: 'متابع العادات اليومية والسلاسل مع سجل أسبوعي بصري، تذكير يومي بالنظام، مشاركة بطاقة الإنجاز وودجت الشاشة الرئيسية.',
    author: 'Quds Runtime Studio',
    category: 'app',
    accentColor: '#059669',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'linux', 'windows', 'macos'],
    tags: const ['habits', 'streaks', 'productivity', 'routine', 'arabic'],
    requiredCapabilities: const ['storage', 'alarms', 'notifications'],
    optionalCapabilities: const ['clipboard.write'],
  );
  final seed = Uint8List.fromList(List<int>.generate(32, (i) => (i * 107 + 0x52) & 0xFF));
  final rawQapp = QappCodec.encode(
    QappPackage.build(manifest: manifest, files: {'main.quds': mainSrc}, iconPng: iconPng),
    signingSeed: seed,
  );
  Directory('$projectDir/dist').createSync(recursive: true);
  final outPath = '$projectDir/dist/quds_habits_v1.0.0.qapp';
  File(outPath).writeAsBytesSync(rawQapp, flush: true);
  final kb = (rawQapp.length / 1024.0).toStringAsFixed(1);
  stdout.writeln('Built $outPath (${rawQapp.length} bytes / $kb KB)');

  final info = QappCodec.inspect(rawQapp);
  if (!info.isSigned || !info.signatureVerified) throw StateError('Bad sig');
  stdout.writeln('  1/8 Inspect + Ed25519 Signature ($kb KB) PASSED!');

  final tmpDir = Directory.systemTemp.createTempSync('quds_habits_v1_verify_');
  try {
    final ws = QappCodec.decode(rawQapp).package.toWorkspace();
    String? clip;
    String? alarmId;
    var shared = false;
    var pinned = false;
    QappHostCapabilityBridge.setPlatformDelegate(QappPlatformCapabilityDelegate(
      onClipboardWrite: (t) async { clip = t; return true; },
      onShareImageCard: (p, w, s) async { shared = true; return {'ok': true}; },
      onScheduleOsAlarm: (p, i, id, e, t, b, snd, stp, rep) async { alarmId = id; return {'ok': true}; },
      onCancelOsAlarm: (p, id) async => true,
      onPinHomeWidget: (p, c) async { pinned = true; return {'ok': true}; },
    ));
    final runner = await QappIsolatedRunner.spawn(
      workspace: ws, workDirPath: tmpDir.path, instanceId: manifest.id, instanceName: manifest.nameAr,
    );
    for (final c in const ['alarms', 'notifications', 'clipboard.write']) {
      await runner.grantCapabilityLease(c);
    }
    try {
      var st = <String, Object?>{};
      final boot = await runner.render(st);
      if (!boot.ok || !'${boot.uiTree}'.contains('قراءة ورد القرآن')) {
        throw StateError('Boot failed: ${boot.error}');
      }
      stdout.writeln('  2/8 Boot 5 Starter Habits PASSED!');

      var r = await runner.dispatchAction('toggle_habit', st, {'id': 'h2'});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('سلسلة ٦ يوم')) throw StateError('Streak increment failed');
      stdout.writeln('  3/8 Haptic Check-In + Streak Increment PASSED!');

      r = await runner.dispatchAction('toggle_add', st, const {});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_new_title', st, {'value': 'تمارين إطالة'});
      st = r.state ?? st;
      r = await runner.dispatchAction('add_habit', st, const {});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('تمارين إطالة')) throw StateError('Custom habit add failed');
      stdout.writeln('  4/8 Custom Habit Creation PASSED!');

      r = await runner.dispatchAction('set_tab', st, {'index': 1});
      st = r.state ?? st;
      r = await runner.dispatchAction('share_streak_card', st, const {});
      st = r.state ?? st;
      r = await runner.dispatchAction('copy_summary', st, const {});
      st = r.state ?? st;
      if (!shared || clip == null || !clip!.contains('3/6')) throw StateError('Share/copy failed');
      stdout.writeln('  5/8 7-Day History + Share PNG + Clipboard PASSED!');

      r = await runner.dispatchAction('set_tab', st, {'index': 2});
      st = r.state ?? st;
      r = await runner.dispatchAction('toggle_reminder', st, const {});
      st = r.state ?? st;
      if (alarmId != 'habits_daily_alarm') throw StateError('OS alarm failed');
      stdout.writeln('  6/8 Persistent OS Daily Reminder PASSED!');

      r = await runner.dispatchAction('set_tab', st, {'index': 3});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_theme', st, {'theme': 'emerald'});
      st = r.state ?? st;
      r = await runner.dispatchAction('pin_home_widget', st, const {});
      st = r.state ?? st;
      if (!pinned) throw StateError('Pin widget failed');
      stdout.writeln('  7/8 Theme Switch + Pin Home Widget PASSED!');

      final hw = await runner.renderHomeWidget(st, const {});
      if (!hw.ok || !'${hw.uiTree}'.contains('عاداتي')) throw StateError('Home widget failed');
      stdout.writeln('  8/8 Live Home Screen Widget Renderer PASSED!');
      stdout.writeln('\nALL 8/8 QUDS HABITS v1.0.0 LIVE E2E VERIFICATIONS PASSED!');
    } finally {
      await runner.dispose();
    }
  } finally {
    QappHostCapabilityBridge.setPlatformDelegate(const QappPlatformCapabilityDelegate());
    try { tmpDir.deleteSync(recursive: true); } catch (_) {}
  }
}
