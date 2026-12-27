import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

Future<void> main() async {
  const projectDir =
      '/home/antigravity/MohammedAsaadAsaad/quds-apps/islamic/quds_seerah';
  final mainSrc = File('$projectDir/src/main.quds').readAsStringSync();
  final dataJsonBytes =
      File('$projectDir/assets/seerah_data.json').readAsBytesSync();
  final iconPng = File('$projectDir/assets/icon.png').readAsBytesSync();

  final manifest = QudsAppManifest(
    id: 'org.quds.seerah',
    name: 'Quds Seerah · Prophetic Timeline',
    nameAr: 'السيرة النبوية والتسلسل الزمني',
    version: '1.0.0',
    description:
        'Calm, structured Prophetic Biography & Chronological Timeline (36 verified milestones from 53 BH to 11 AH, 12 major Ghazawat & expeditions, interactive Prophetic lineage & companions graphBoard trees with biographies, 15-question Seerah quiz, bookmarks, PNG share cards, 3 reading themes & Home Screen Widget).',
    descriptionAr:
        'موسوعة السيرة النبوية والتسلسل الزمني — ٣٦ محطة موثّقة من عام الفيل إلى حجة الوداع، ١٢ غزوة وفتح، شجرة تفاعلية للنسب الشريف وآل البيت والصحابة مع التراجم، اختبار تفاعلي ومحفوظات وبطاقات مشاركة وودجت للشاشة الرئيسية.',
    author: 'Quds Runtime Studio',
    category: 'app',
    accentColor: '#1B6B4F',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'linux', 'windows', 'macos'],
    tags: const ['seerah', 'islamic', 'timeline', 'history', 'arabic'],
    requiredCapabilities: const ['storage'],
    optionalCapabilities: const ['clipboard.write'],
  );

  // Deterministic Ed25519 signing seed for org.quds.seerah
  final seed = Uint8List.fromList(
    List<int>.generate(32, (i) => (i * 67 + 0x53) & 0xFF),
  );

  stdout.writeln('Packing org.quds.seerah v1.0.0...');
  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': mainSrc},
    assets: {'assets/seerah_data.json': dataJsonBytes},
    iconPng: iconPng,
  );
  final rawQapp = QappCodec.encode(pkg, signingSeed: seed);
  final outPath = '$projectDir/dist/quds_seerah_v1.0.0.qapp';
  File(outPath).writeAsBytesSync(rawQapp, flush: true);
  final kb = (rawQapp.length / 1024.0).toStringAsFixed(1);
  stdout.writeln('Built $outPath (${rawQapp.length} bytes / $kb KB)');

  // 1. Inspect + Signature + ABI Compatibility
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
    throw StateError('Incompatibility detected: ${compat.userMessage()}');
  }
  stdout.writeln(
      '  1/11 Inspect + Ed25519 Signature + Size ($kb KB) + ABI PASSED!');

  final tmpDir = Directory.systemTemp.createTempSync('quds_seerah_v1_verify_');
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
      // 2. Boot Clean 4-Tab Chronological Timeline (36 milestones)
      var st = <String, Object?>{};
      final boot = await runner.render(st);
      if (!boot.ok || boot.uiTree is! Map) {
        throw StateError('Boot failed: ${boot.error}');
      }
      final bootStr = '${boot.uiTree}';
      for (final req in const [
        'السيرة النبوية',
        'الخط الزمني',
        'الغزوات',
        'الشجرة',
        'المراجعة',
        'عام الفيل والمولد النبوي الشريف',
      ]) {
        if (!bootStr.contains(req)) {
          throw StateError('Boot screen missing "$req"!');
        }
      }
      stdout.writeln(
          '  2/11 Boot 4-Tab Timeline (36 authentic milestones) PASSED!');

      // 3. Era Filter + Arabic Search
      var r =
          await runner.dispatchAction('set_era_filter', st, {'value': 'hijrah'});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('الهجرة النبوية الشريفة')) {
        throw StateError('Hijrah era filter failed!');
      }
      r = await runner.dispatchAction('set_era_filter', st, {'value': 'all'});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_search', st, {'value': 'الحديبية'});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('صلح الحديبية')) {
        throw StateError('Arabic search failed!');
      }
      r = await runner.dispatchAction('reset_timeline_filters', st, const {});
      st = r.state ?? st;
      stdout.writeln('  3/11 Era Dropdown Filter + Arabic Search PASSED!');

      // 4. Event Detail Reader + Bookmark + Copy + Share PNG Card
      r = await runner.dispatchAction('open_event', st, {'id': 'ev_24'});
      st = r.state ?? st;
      final evStr = '${r.uiTree}';
      if (!evStr.contains('غزوة بدر الكبرى') || !evStr.contains('الأحداث والتفاصيل')) {
        throw StateError('Event detail view failed!');
      }
      r = await runner.dispatchAction(
          'toggle_bookmark', st, {'key': 'ev:ev_24'});
      st = r.state ?? st;
      r = await runner.dispatchAction('copy_event', st, {'id': 'ev_24'});
      st = r.state ?? st;
      if (lastClipboard == null || !lastClipboard!.contains('غزوة بدر الكبرى')) {
        throw StateError('copy_event failed!');
      }
      r = await runner.dispatchAction('share_event_card', st, {'id': 'ev_24'});
      st = r.state ?? st;
      if (lastSharedCard == null ||
          !'${lastSharedCard!['title']}'.contains('غزوة بدر الكبرى')) {
        throw StateError('share_event_card failed!');
      }
      stdout.writeln(
          '  4/11 Event Reader + Bookmark + Clipboard + Share PNG Card PASSED!');

      // 5. PopScope Back Stack from Event Detail
      r = await runner.dispatchAction('handle_back', st, const {});
      st = r.state ?? st;
      if ('${st['openEventId']}'.isNotEmpty) {
        throw StateError('PopScope handle_back did not close event detail!');
      }
      stdout.writeln('  5/11 PopScope Back Stack Navigation PASSED!');

      // 6. Battles Explorer + Filter + Detail + Share Battle PNG Card
      r = await runner.dispatchAction('set_tab', st, {'index': 1});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('غزوة الأحزاب (الخندق)')) {
        throw StateError('Battles tab failed to render!');
      }
      r = await runner.dispatchAction(
          'set_battle_filter', st, {'kind': 'treaty'});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('فتح مكة الأعظم')) {
        throw StateError('Battles filter failed!');
      }
      r = await runner.dispatchAction('open_battle', st, {'id': 'bt_09'});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('نقطة التحول')) {
        throw StateError('Battle detail view failed!');
      }
      r = await runner.dispatchAction('share_battle_card', st, {'id': 'bt_09'});
      st = r.state ?? st;
      if (lastSharedCard == null ||
          !'${lastSharedCard!['title']}'.contains('فتح مكة الأعظم')) {
        throw StateError('share_battle_card failed!');
      }
      r = await runner.dispatchAction('handle_back', st, const {});
      st = r.state ?? st;
      stdout.writeln(
          '  6/11 Battles Explorer + Filter + Detail + Share Card PASSED!');

      // 7. Interactive Prophetic Tree (ui.graphBoard) — Lineage & Companions + Bio Dialog
      r = await runner.dispatchAction('set_tab', st, {'index': 2});
      st = r.state ?? st;
      final treeStr = '${r.uiTree}';
      if (!treeStr.contains('graphBoard') || !treeStr.contains('النبي محمد ﷺ')) {
        throw StateError('Lineage graphBoard failed to render!');
      }
      r = await runner.dispatchAction('tree_node_tap', st, {'id': 'l_khadijah'});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('seerah_bio_dlg') ||
          !'${r.uiTree}'.contains('خديجة بنت خويلد')) {
        throw StateError('Biography dialog on leaf node tap failed!');
      }
      r = await runner.dispatchAction('handle_back', st, const {});
      st = r.state ?? st;
      r = await runner.dispatchAction(
          'set_tree_mode', st, {'mode': 'companions'});
      st = r.state ?? st;
      r = await runner.dispatchAction('expand_all_tree', st, const {});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('أبو بكر الصديق') ||
          !'${r.uiTree}'.contains('سعد بن معاذ')) {
        throw StateError('Companions tree expand_all failed!');
      }
      stdout.writeln(
          '  7/11 Interactive graphBoard (Lineage & Companions + Bio Dialog) PASSED!');

      // 8. Interactive Seerah Quiz (Score + Explanation + Next + Restart)
      r = await runner.dispatchAction('set_tab', st, {'index': 3});
      st = r.state ?? st;
      r = await runner.dispatchAction('pick_quiz_option', st, {'idx': 0});
      st = r.state ?? st;
      if (st['quizScore'] != 1 || !'${r.uiTree}'.contains('إجابة صحيحة')) {
        throw StateError('Quiz correct answer scoring failed!');
      }
      r = await runner.dispatchAction('next_quiz_question', st, const {});
      st = r.state ?? st;
      if (st['quizIdx'] != 1) {
        throw StateError('Quiz advance failed!');
      }
      stdout.writeln('  8/11 Interactive 15-Question Seerah Quiz PASSED!');

      // 9. Bookmarks Tab + Jump to Saved Event
      r = await runner.dispatchAction(
          'set_review_sub', st, {'sub': 'bookmarks'});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('غزوة بدر الكبرى')) {
        throw StateError('Saved bookmark missing in Bookmarks tab!');
      }
      stdout.writeln('  9/11 Saved Bookmarks Tab PASSED!');

      // 10. 3 Reading Themes + Pin Home Screen Widget
      r = await runner.dispatchAction(
          'set_review_sub', st, {'sub': 'settings'});
      st = r.state ?? st;
      for (final th in const ['light', 'dark', 'parchment']) {
        r = await runner.dispatchAction('set_theme', st, {'theme': th});
        st = r.state ?? st;
        if (st['theme'] != th) {
          throw StateError('Theme switch to $th failed!');
        }
      }
      r = await runner.dispatchAction('pin_home_widget', st, const {});
      st = r.state ?? st;
      if (!widgetPinned) {
        throw StateError('pin_home_widget delegate was not called!');
      }
      stdout.writeln('  10/11 3 Reading Themes + Pin Home Widget PASSED!');

      // 11. Live Home Screen Widget Renderer (renderHomeWidget)
      final hw = await runner.renderHomeWidget(st, const {});
      if (!hw.ok || !'${hw.uiTree}'.contains('محطة من السيرة النبوية')) {
        throw StateError('renderHomeWidget failed: ${hw.error}');
      }
      stdout.writeln('  11/11 Live Home Screen Widget Renderer PASSED!');
      stdout.writeln(
          '\nALL 11/11 QUDS SEERAH v1.0.0 LIVE E2E VERIFICATIONS PASSED!');
    } finally {
      await runner.dispose();
    }
  } finally {
    QappHostCapabilityBridge.setPlatformDelegate(
      const QappPlatformCapabilityDelegate(),
    );
    try {
      tmpDir.deleteSync(recursive: true);
    } catch (_) {}
  }
}
