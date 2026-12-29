import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';
import 'package:quds_codepush_flutter/quds_codepush_flutter.dart';

void _seedChapterFromFullBook(
  String fullBookJsonPath,
  String destPath,
  int targetChapterId,
) {
  final srcFile = File(fullBookJsonPath);
  if (!srcFile.existsSync()) return;
  final data = jsonDecode(srcFile.readAsStringSync()) as Map<String, dynamic>;
  final allHadiths = (data['hadiths'] as List).cast<Map<String, dynamic>>();
  final chHadiths = allHadiths
      .where((h) => (h['chapterId'] as num?)?.toInt() == targetChapterId)
      .take(15)
      .toList();
  final out = File(destPath)..parent.createSync(recursive: true);
  out.writeAsStringSync(jsonEncode({'hadiths': chHadiths}));
}

void _copyDirSync(Directory src, Directory dst) {
  if (!src.existsSync()) return;
  dst.createSync(recursive: true);
  for (final entity in src.listSync(recursive: false)) {
    final name = entity.uri.pathSegments.where((s) => s.isNotEmpty).last;
    if (entity is File) {
      entity.copySync('${dst.path}/$name');
    } else if (entity is Directory) {
      _copyDirSync(entity, Directory('${dst.path}/$name'));
    }
  }
}

void main() {
  testWidgets(
    'Quds Hadith v6.3.0 (Frosted Glassmorphic UI + Audited RTL Arrows + Mustalah Encyclopedia & Diagrams + 9-Book Rijal Stats) renders all screens & 3 themes with ZERO Flutter overflow on 412x860 & 360x640',
    (tester) async {
      const projectRoot =
          '/home/antigravity/MohammedAsaadAsaad/quds-apps/islamic/quds_hadith';
      final scratch =
          '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13/scratch';
      final raw = File('$projectRoot/dist/quds_hadith_v6.3.0.qapp').readAsBytesSync();
      final decoded = QappCodec.decode(raw);
      final tmpWork = Directory.systemTemp.createTempSync('hadith_ui_verify_v630_');

      // Seed real Bukhari, Muslim, Abi Dawud, Ibn Majah, Ahmad, Darimi chapters offline-safely!
      final bkDir = Directory('${tmpWork.path}/books/bukhari')..createSync(recursive: true);
      final msDir = Directory('${tmpWork.path}/books/muslim')..createSync(recursive: true);
      for (final pair in const [
        ('bukhari', '1', '1.json'),
        ('muslim', '1', '1.json'),
      ]) {
        final f = File('/tmp/hadith_inspect/${pair.$1}_ch${pair.$2}.json');
        if (f.existsSync()) {
          f.copySync('${pair.$1 == 'bukhari' ? bkDir.path : msDir.path}/${pair.$3}');
        }
      }
      _seedChapterFromFullBook('/tmp/hadith9/abudawud.json', '${tmpWork.path}/books/abudawud/1.json', 1);
      _seedChapterFromFullBook('/tmp/hadith9/ibnmajah.json', '${tmpWork.path}/books/ibnmajah/introduction.json', 0);
      _seedChapterFromFullBook('/tmp/hadith9/ahmed.json', '${tmpWork.path}/books/ahmed/1.json', 1);
      _seedChapterFromFullBook('/tmp/hadith9/darimi.json', '${tmpWork.path}/books/darimi/introduction.json', 0);

      final flutterErrors = <String>[];
      var currentStep = 'init';
      final oldHandler = FlutterError.onError;
      FlutterError.onError = (details) {
        flutterErrors.add('[$currentStep] ${details.exceptionAsString()}');
        oldHandler?.call(details);
      };

      final runner = await tester.runAsync(() => QappIsolatedRunner.spawn(
            workspace: decoded.package.toWorkspace(),
            workDirPath: tmpWork.path,
            instanceId: 'org.quds.hadith',
            instanceName: 'موسوعة الكتب التسعة والأسانيد',
          ));

      try {
        var st = <String, Object?>{};
        final boot = await tester.runAsync(() => runner!.render(st));
        st = boot!.state ?? st;

        final renderer = QudsSduiRenderer(
          onAction: (_, [__ = const {}]) async {},
          assetLoader: (path) => decoded.package.assets[path],
        );

        Future<void> pumpTree(Map<Object?, Object?> tree, [String step = '']) async {
          if (step.isNotEmpty) currentStep = step;
          await tester.pumpWidget(
            MaterialApp(
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: Builder(builder: (ctx) => renderer.render(ctx, tree)),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 180));
        }

        // First pump Fresh-Install states (indexesReady == false) on 360x640!
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        await pumpTree(boot.uiTree as Map<Object?, Object?>, 'fresh_t0');
        var rFresh = await tester.runAsync(() => runner!.dispatchAction('set_tab', st, {'index': 1}));
        await pumpTree(rFresh!.uiTree as Map<Object?, Object?>, 'fresh_t1');
        rFresh = await tester.runAsync(() => runner!.dispatchAction('set_tab', st, {'index': 2}));
        await pumpTree(rFresh!.uiTree as Map<Object?, Object?>, 'fresh_t2');
        rFresh = await tester.runAsync(() => runner!.dispatchAction('set_tab', st, {'index': 4}));
        await pumpTree(rFresh!.uiTree as Map<Object?, Object?>, 'fresh_t4');

        // Now hydrate tmpWork/indexes/ cleanly (simulating completed 2.7 MB v6 ZIP extraction)
        _copyDirSync(
          Directory('$scratch/hadith_data/assets/data'),
          Directory('${tmpWork.path}/indexes'),
        );
        st = <String, Object?>{};
        final boot2 = await tester.runAsync(() => runner!.render(st));
        st = boot2!.state ?? st;

        for (final size in const [Size(412, 860), Size(360, 640)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          final szTag = '${size.width.toInt()}x${size.height.toInt()}';

          // 1. Clean Dropdown Home Screen + Live Index Pack Banner
          var dlSt = Map<String, Object?>.from(st)
            ..['tab'] = 0
            ..['idxPackActive'] = true
            ..['idxPackStatus'] = 'downloading'
            ..['idxPackPct'] = 64
            ..['idxPackBytes'] = 1795000;
          var r = await tester.runAsync(() => runner!.render(dlSt));
          await pumpTree(r!.uiTree as Map<Object?, Object?>, '${szTag}_home');

          // 2. Bukhari #1 & Abi Dawud #1 Hadith Detail + Grading Dialogs
          r = await tester.runAsync(() => runner!.dispatchAction('open_hadith', st, {'book': 'bukhari', 'chId': 1, 'num': 1}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${szTag}_bk1');

          r = await tester.runAsync(() => runner!.dispatchAction('open_grade_guide', st, const {}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${szTag}_grade_guide');

          r = await tester.runAsync(() => runner!.dispatchAction('close_grade_dialog', st, const {}));
          st = r!.state ?? st;

          // 3. Library Tab + Mustalah from the Beginning Encyclopedia + Visual Diagrams!
          r = await tester.runAsync(() => runner!.dispatchAction('set_tab', st, {'index': 4}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${szTag}_lib');

          r = await tester.runAsync(() => runner!.dispatchAction('open_mustalah', st, const {}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${szTag}_mustalah_all');

          for (final tid in const [
            'isnad',
            'marfu',
            'mashhur',
            'muallaq',
            'mursal',
            'mudal',
            'munqati',
            'mudallas',
            'rijal_taswiyah',
            'mutabi',
            'rijal_la_bas',
          ]) {
            r = await tester.runAsync(() => runner!.dispatchAction('open_mustalah_term', st, {'id': tid}));
            st = r!.state ?? st;
            await pumpTree(r.uiTree as Map<Object?, Object?>, '${szTag}_term_$tid');
          }

          r = await tester.runAsync(() => runner!.dispatchAction('close_mustalah_term', st, const {}));
          st = r!.state ?? st;
          r = await tester.runAsync(() => runner!.dispatchAction('set_mustalah_sec', st, {'value': 'rijal_terms'}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${szTag}_rijal_terms');

          r = await tester.runAsync(() => runner!.dispatchAction('close_mustalah', st, const {}));
          st = r!.state ?? st;

          // 4. Narrators Tab + Independent Book Tree
          r = await tester.runAsync(() => runner!.dispatchAction('open_book_rijal', st, {'book': 'abudawud'}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${szTag}_rijal');

          r = await tester.runAsync(() => runner!.dispatchAction('open_book_tree', st, {'book': 'bukhari'}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${szTag}_tree');

          // 5. Verify all 3 Frosted Glassmorphic Themes (night, light, parchment) with zero overflow!
          r = await tester.runAsync(() => runner!.dispatchAction('set_tab', st, {'index': 4}));
          st = r!.state ?? st;
          for (final th in const ['night', 'light', 'parchment']) {
            r = await tester.runAsync(() => runner!.dispatchAction('set_theme', st, {'theme': th}));
            st = r!.state ?? st;
            await pumpTree(r.uiTree as Map<Object?, Object?>, '${szTag}_theme_${th}_lib');
          }

          r = await tester.runAsync(() => runner!.dispatchAction('set_tab', st, {'index': 0}));
          st = r!.state ?? st;
        }

        expect(flutterErrors, isEmpty,
            reason: 'Flutter overflow/layout errors in Quds Hadith v6.3.0 UI:\n${flutterErrors.join('\n')}');
      } finally {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        await tester.runAsync(() => runner?.terminate() ?? Future<void>.value());
        FlutterError.onError = oldHandler;
        tmpWork.deleteSync(recursive: true);
      }
    },
  );
}
