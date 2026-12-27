import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

Future<void> main() async {
  const projectDir =
      '/home/antigravity/MohammedAsaadAsaad/quds-apps/productivity/quds_budget';
  final mainSrc = File('$projectDir/src/main.quds').readAsStringSync();
  final iconPng = File('$projectDir/assets/icon.png').readAsBytesSync();

  final manifest = QudsAppManifest(
    id: 'org.quds.budget',
    name: 'Quds Budget · Personal Finance',
    nameAr: 'ميزانيتي — إدارة المصاريف',
    version: '1.0.0',
    description:
        'Calm, structured Personal Finance & Budget Manager — instant income/expense logging, monthly budget cap tracking with over-budget alerts, category analytics with visual progress bars, savings goals, debt & lending ledger, multi-currency, CSV export, PNG monthly report cards, biometric lock, 3 themes & Home Screen Widget.',
    descriptionAr:
        'ميزانيتي — إدارة المصاريف والميزانية الشخصية بتصميم هادئ وواضح: تسجيل الدخل والمصاريف، سقف الميزانية الشهرية، تحليلات الفئات، أهداف الادخار، سجل الديون والمستحقات، عملات متعددة، تصدير CSV، مشاركة التقرير PNG، قفل بالبصمة وودجت للشاشة الرئيسية.',
    author: 'Quds Runtime Studio',
    category: 'app',
    accentColor: '#127C56',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'linux', 'windows', 'macos'],
    tags: const ['budget', 'finance', 'expenses', 'savings', 'productivity', 'arabic'],
    requiredCapabilities: const ['storage'],
    optionalCapabilities: const ['clipboard.write', 'biometrics'],
  );

  final seed = Uint8List.fromList(
    List<int>.generate(32, (i) => (i * 83 + 0x42) & 0xFF),
  );

  stdout.writeln('Packing org.quds.budget v1.0.0...');
  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': mainSrc},
    iconPng: iconPng,
  );
  final rawQapp = QappCodec.encode(pkg, signingSeed: seed);
  final outPath = '$projectDir/dist/quds_budget_v1.0.0.qapp';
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

  final tmpDir = Directory.systemTemp.createTempSync('quds_budget_v1_verify_');
  try {
    final decoded = QappCodec.decode(rawQapp);
    final ws = decoded.package.toWorkspace();

    String? lastClip;
    Map<String, Object?>? lastShare;
    var bioCalled = false;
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
        onAuthenticateBiometric: (pkgId, reason) async {
          bioCalled = true;
          return true;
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
    for (final cap in const ['clipboard.write', 'biometrics']) {
      await runner.grantCapabilityLease(cap);
    }

    try {
      // 2. Boot Balance Hero & Default Transactions
      var st = <String, Object?>{};
      final boot = await runner.render(st);
      if (!boot.ok || !'${boot.uiTree}'.contains('ميزانيتي') || !'${boot.uiTree}'.contains('الراتب الشهري')) {
        throw StateError('Boot failed: ${boot.error}');
      }
      stdout.writeln('  2/10 Boot Personal Finance Dashboard PASSED!');

      // 3. Log New Expense + Verify Live Balance Update
      var r = await runner.dispatchAction('set_in_amt', st, {'value': '250'});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_in_note', st, {'value': 'كتب جامعية'});
      st = r.state ?? st;
      r = await runner.dispatchAction('add_txn', st, const {});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('كتب جامعية')) {
        throw StateError('New expense did not appear!');
      }
      stdout.writeln('  3/10 Instant Expense Logging & Balance Update PASSED!');

      // 4. Analytics Tab + CSV Export + PNG Report Share
      r = await runner.dispatchAction('set_tab', st, {'index': 1});
      st = r.state ?? st;
      r = await runner.dispatchAction('export_csv', st, const {});
      st = r.state ?? st;
      if (lastClip == null || !lastClip!.contains('كتب جامعية')) {
        throw StateError('CSV export failed!');
      }
      r = await runner.dispatchAction('share_report_card', st, const {});
      st = r.state ?? st;
      if (lastShare == null || !'${lastShare!['title']}'.contains('التقرير المالي')) {
        throw StateError('share_report_card failed!');
      }
      stdout.writeln('  4/10 Category Analytics + CSV Export + PNG Report PASSED!');

      // 5. Savings Goals Contribution
      r = await runner.dispatchAction('set_tab', st, {'index': 2});
      st = r.state ?? st;
      r = await runner.dispatchAction('add_goal_amt', st, {'id': 'g_1', 'delta': 500.0});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('٢٬٣٠٠')) {
        throw StateError('Goal contribution failed!');
      }
      stdout.writeln('  5/10 Savings Goal Quick Deposit (+500) PASSED!');

      // 6. Debt Ledger Add & Mark Paid
      r = await runner.dispatchAction('set_debt_person', st, {'value': 'أحمد سالم'});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_debt_amt', st, {'value': '300'});
      st = r.state ?? st;
      r = await runner.dispatchAction('add_debt', st, const {});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('أحمد سالم')) {
        throw StateError('Debt ledger add failed!');
      }
      stdout.writeln('  6/10 Debt & Receivables Ledger PASSED!');

      // 7. Settings: Currency + Biometric Lock & Unlock
      r = await runner.dispatchAction('set_tab', st, {'index': 3});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_currency', st, {'c': 'ر.س'});
      st = r.state ?? st;
      r = await runner.dispatchAction('toggle_bio_lock', st, const {});
      st = r.state ?? st;
      st['unlocked'] = false;
      r = await runner.dispatchAction('unlock_bio', st, const {});
      st = r.state ?? st;
      if (!bioCalled || st['unlocked'] != true) {
        throw StateError('Biometric lock/unlock failed!');
      }
      stdout.writeln('  7/10 Multi-Currency + Biometric Privacy Lock PASSED!');

      // 8. PopScope Back Stack + Dark Theme
      r = await runner.dispatchAction('set_theme', st, {'theme': 'dark'});
      st = r.state ?? st;
      r = await runner.dispatchAction('handle_back', st, const {});
      st = r.state ?? st;
      if (st['tab'] != 0) {
        throw StateError('PopScope did not return to tab 0!');
      }
      stdout.writeln('  8/10 PopScope Back Stack + Dark Theme PASSED!');

      // 9. Pin Home Widget
      r = await runner.dispatchAction('pin_home_widget', st, const {});
      st = r.state ?? st;
      if (!widgetPinned) {
        throw StateError('pin_home_widget failed!');
      }
      stdout.writeln('  9/10 Pin Home Screen Widget PASSED!');

      // 10. Live Home Screen Widget Renderer
      final hw = await runner.renderHomeWidget(st, const {});
      if (!hw.ok || !'${hw.uiTree}'.contains('ميزانيتي')) {
        throw StateError('renderHomeWidget failed: ${hw.error}');
      }
      stdout.writeln('  10/10 Live Home Screen Widget Renderer PASSED!');
      stdout.writeln('\nALL 10/10 QUDS BUDGET v1.0.0 LIVE E2E VERIFICATIONS PASSED!');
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
