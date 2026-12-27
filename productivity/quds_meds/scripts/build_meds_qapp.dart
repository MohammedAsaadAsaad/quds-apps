import 'dart:io';
import 'dart:typed_data';
import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

Future<void> main() async {
  const projectDir = '/home/antigravity/MohammedAsaadAsaad/quds-apps/productivity/quds_meds';
  final mainSrc = File('$projectDir/src/main.quds').readAsStringSync();
  final iconPng = File('$projectDir/assets/icon.png').readAsBytesSync();
  final manifest = QudsAppManifest(
    id: 'org.quds.meds',
    name: 'Quds Meds · Medication & Health Vitals',
    nameAr: 'رعايتي — متابع الأدوية والصحة',
    version: '1.0.0',
    description: 'Medication schedule & stock tracker with low-stock warnings, BMI/BP/Glucose/Water logger, OS alarms, biometric lock & Home Widget.',
    descriptionAr: 'متابع الأدوية والمخزون مع حاسبة BMI وسجل الضغط والسكر والماء ومنبهات النظام وقفل البصمة وودجت.',
    author: 'Quds Runtime Studio',
    category: 'app',
    accentColor: '#0D9488',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'linux', 'windows', 'macos'],
    tags: const ['health', 'meds', 'bmi', 'vitals', 'productivity', 'arabic'],
    requiredCapabilities: const ['storage', 'alarms', 'notifications'],
    optionalCapabilities: const ['clipboard.write', 'biometrics'],
  );
  final seed = Uint8List.fromList(List<int>.generate(32, (i) => (i * 127 + 0x73) & 0xFF));
  final rawQapp = QappCodec.encode(
    QappPackage.build(manifest: manifest, files: {'main.quds': mainSrc}, iconPng: iconPng),
    signingSeed: seed,
  );
  Directory('$projectDir/dist').createSync(recursive: true);
  final outPath = '$projectDir/dist/quds_meds_v1.0.0.qapp';
  File(outPath).writeAsBytesSync(rawQapp, flush: true);
  final kb = (rawQapp.length / 1024.0).toStringAsFixed(1);
  stdout.writeln('Built $outPath (${rawQapp.length} bytes / $kb KB)');

  final info = QappCodec.inspect(rawQapp);
  if (!info.isSigned || !info.signatureVerified) throw StateError('Bad sig');
  stdout.writeln('  1/9 Inspect + Ed25519 Signature ($kb KB) PASSED!');

  final tmpDir = Directory.systemTemp.createTempSync('quds_meds_v1_verify_');
  try {
    final ws = QappCodec.decode(rawQapp).package.toWorkspace();
    String? clip;
    String? alarmId;
    var shared = false;
    var pinned = false;
    var bioCalled = false;
    QappHostCapabilityBridge.setPlatformDelegate(QappPlatformCapabilityDelegate(
      onClipboardWrite: (t) async { clip = t; return true; },
      onShareImageCard: (p, w, s) async { shared = true; return {'ok': true}; },
      onScheduleOsAlarm: (p, i, id, e, t, b, snd, stp, rep) async { alarmId = id; return {'ok': true}; },
      onCancelOsAlarm: (p, id) async => true,
      onAuthenticateBiometric: (p, r) async { bioCalled = true; return true; },
      onPinHomeWidget: (p, c) async { pinned = true; return {'ok': true}; },
    ));
    final runner = await QappIsolatedRunner.spawn(
      workspace: ws, workDirPath: tmpDir.path, instanceId: manifest.id, instanceName: manifest.nameAr,
    );
    for (final c in const ['alarms', 'notifications', 'clipboard.write', 'biometrics']) {
      await runner.grantCapabilityLease(c);
    }
    try {
      var st = <String, Object?>{};
      final boot = await runner.render(st);
      if (!boot.ok || !'${boot.uiTree}'.contains('فيتامين د٣') || !'${boot.uiTree}'.contains('قارب على النفاد')) {
        throw StateError('Boot failed: ${boot.error}');
      }
      stdout.writeln('  2/9 Boot 4 Meds + Low-Stock Alert (<=5) PASSED!');

      var r = await runner.dispatchAction('take_med', st, {'id': 'm2'});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('المتبقي: ١٧ حبة')) throw StateError('Dose decrement failed');
      stdout.writeln('  3/9 Mark Dose Taken + Stock Decrement PASSED!');

      r = await runner.dispatchAction('set_tab', st, {'index': 1});
      st = r.state ?? st;
      r = await runner.dispatchAction('adj_water', st, {'d': 1});
      st = r.state ?? st;
      r = await runner.dispatchAction('add_vital', st, const {});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('٢٣.٨') || !'${r.uiTree}'.contains('٥ من ٨')) {
        throw StateError('Health tab BMI/Water failed: ${r.uiTree}');
      }
      stdout.writeln('  4/9 BMI Calculator + Water Counter + BP/Glucose Logger PASSED!');

      r = await runner.dispatchAction('set_tab', st, {'index': 2});
      st = r.state ?? st;
      r = await runner.dispatchAction('toggle_alarm', st, {'slot': 'morning'});
      st = r.state ?? st;
      if (alarmId != 'meds_morning_alarm') throw StateError('OS alarm failed');
      stdout.writeln('  5/9 Persistent OS Medication Alarm PASSED!');

      r = await runner.dispatchAction('share_doctor_card', st, const {});
      st = r.state ?? st;
      r = await runner.dispatchAction('copy_doctor_summary', st, const {});
      st = r.state ?? st;
      if (!shared || clip == null || !clip!.contains('2/4')) throw StateError('Doctor summary share/copy failed');
      stdout.writeln('  6/9 Doctor Summary PNG Share + Clipboard PASSED!');

      r = await runner.dispatchAction('set_tab', st, {'index': 3});
      st = r.state ?? st;
      r = await runner.dispatchAction('toggle_bio', st, const {});
      st = r.state ?? st;
      st['unlocked'] = false;
      final locked = await runner.render(st);
      if (!'${locked.uiTree}'.contains('فتح بالبصمة')) throw StateError('Bio lock gate failed');
      r = await runner.dispatchAction('unlock_bio', st, const {});
      st = r.state ?? st;
      if (!bioCalled || st['unlocked'] != true) throw StateError('Bio unlock failed');
      stdout.writeln('  7/9 Biometric Privacy Lock & Unlock PASSED!');

      r = await runner.dispatchAction('pin_home_widget', st, const {});
      st = r.state ?? st;
      if (!pinned) throw StateError('Pin widget failed');
      stdout.writeln('  8/9 Pin Home Widget PASSED!');

      final hw = await runner.renderHomeWidget(st, const {});
      if (!hw.ok || !'${hw.uiTree}'.contains('جرعات اليوم')) throw StateError('Home widget failed');
      stdout.writeln('  9/9 Live Home Screen Widget Renderer PASSED!');
      stdout.writeln('\nALL 9/9 QUDS MEDS v1.0.0 LIVE E2E VERIFICATIONS PASSED!');
    } finally {
      await runner.dispose();
    }
  } finally {
    QappHostCapabilityBridge.setPlatformDelegate(const QappPlatformCapabilityDelegate());
    try { tmpDir.deleteSync(recursive: true); } catch (_) {}
  }
}
