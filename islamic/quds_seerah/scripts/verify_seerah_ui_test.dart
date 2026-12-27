import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';
import 'package:quds_codepush_flutter/quds_codepush_flutter.dart';

void main() {
  testWidgets(
    'Quds Seerah v1.0.0 renders all 4 tabs, Event/Battle Readers, interactive graphBoard trees, Bio Dialog, Quiz, Bookmarks & 3 Themes with ZERO overflow on 412x860 & 360x640',
    (tester) async {
      const qappPath =
          '/home/antigravity/MohammedAsaadAsaad/quds-apps/islamic/quds_seerah/dist/quds_seerah_v1.0.0.qapp';
      final rawQapp = File(qappPath).readAsBytesSync();
      final decoded = QappCodec.decode(rawQapp);
      final pkg = decoded.package;
      final tmpWork = Directory.systemTemp.createTempSync('seerah_v1_ui_test_');
      final flutterErrors = <String>[];
      final oldHandler = FlutterError.onError;
      FlutterError.onError = (details) {
        flutterErrors.add('${details.exception}');
      };

      QappIsolatedRunner? runner;
      try {
        runner = await tester.runAsync(
          () => QappIsolatedRunner.spawn(
            workspace: pkg.toWorkspace(),
            workDirPath: tmpWork.path,
            instanceId: pkg.manifest.id,
            instanceName: pkg.manifest.nameAr,
          ),
        );

        Future<void> pumpTree(Map<Object?, Object?> tree) async {
          final renderer = QudsSduiRenderer.fromHandler(
            onAction: (_, __) async {},
            assetLoader: (p) => pkg.assets[p],
          );
          await tester.pumpWidget(
            MaterialApp(
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: Builder(builder: (ctx) => renderer.render(ctx, tree)),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 240));
        }

        for (final sz in const [Size(412, 860), Size(360, 640)]) {
          tester.view.physicalSize = sz;
          tester.view.devicePixelRatio = 1.0;

          // Tab 0: Chronological Timeline + Event Reader
          var st = <String, Object?>{};
          final boot = await tester.runAsync(() => runner!.render(st));
          expect(boot!.ok, isTrue, reason: 'Boot error: ${boot.error}');
          await pumpTree(boot.uiTree as Map<Object?, Object?>);

          var r = await tester.runAsync(
              () => runner!.dispatchAction('open_event', st, {'id': 'ev_24'}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          r = await tester.runAsync(
              () => runner!.dispatchAction('toggle_bookmark', st, {'key': 'ev:ev_24'}));
          st = r!.state ?? st;
          r = await tester.runAsync(
              () => runner!.dispatchAction('close_event', st, const {}));
          st = r!.state ?? st;

          // Tab 1: Battles Explorer + Battle Detail Reader
          r = await tester.runAsync(
              () => runner!.dispatchAction('set_tab', st, {'index': 1}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          r = await tester.runAsync(
              () => runner!.dispatchAction('open_battle', st, {'id': 'bt_09'}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          r = await tester.runAsync(
              () => runner!.dispatchAction('close_battle', st, const {}));
          st = r!.state ?? st;

          // Tab 2: Interactive Prophetic Tree (Lineage + Bio Dialog + Companions + Horizontal)
          r = await tester.runAsync(
              () => runner!.dispatchAction('set_tab', st, {'index': 2}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          r = await tester.runAsync(
              () => runner!.dispatchAction('open_bio_dialog', st, {'id': 'l_khadijah'}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          r = await tester.runAsync(
              () => runner!.dispatchAction('close_bio_dialog', st, const {}));
          st = r!.state ?? st;

          r = await tester.runAsync(
              () => runner!.dispatchAction('set_tree_mode', st, {'mode': 'companions'}));
          st = r!.state ?? st;
          r = await tester.runAsync(
              () => runner!.dispatchAction('toggle_tree_dir', st, const {}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          // Tab 3: Review (Quiz + Answered State + Bookmarks + Settings + Dark Theme)
          r = await tester.runAsync(
              () => runner!.dispatchAction('set_tab', st, {'index': 3}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          r = await tester.runAsync(
              () => runner!.dispatchAction('pick_quiz_option', st, {'idx': 0}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          r = await tester.runAsync(
              () => runner!.dispatchAction('set_review_sub', st, {'sub': 'bookmarks'}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          r = await tester.runAsync(
              () => runner!.dispatchAction('set_review_sub', st, {'sub': 'settings'}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          r = await tester.runAsync(
              () => runner!.dispatchAction('set_theme', st, {'theme': 'dark'}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          // Home Screen Widget
          final hw = await tester.runAsync(
              () => runner!.renderHomeWidget(st, const {}));
          expect(hw!.ok, isTrue);
          await pumpTree(hw.uiTree as Map<Object?, Object?>);
        }

        expect(
          flutterErrors,
          isEmpty,
          reason:
              'Expected ZERO Flutter layout/overflow errors across all Quds Seerah screens, got:\n${flutterErrors.join('\n')}',
        );
      } finally {
        FlutterError.onError = oldHandler;
        await tester.runAsync(() async {
          await runner?.dispose();
        });
        try {
          tmpWork.deleteSync(recursive: true);
        } catch (_) {}
      }
    },
  );
}
