import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';
import 'package:quds_codepush_flutter/quds_codepush_flutter.dart';

void main() {
  testWidgets(
    'Quds NoteCraft v2.0.0 renders clean 3-tab UI, LOCKED full-screen S-Pen canvas, drawers, Note Editor, To-Do, Focus & Settings with ZERO overflow on 412x860 & 360x640',
    (tester) async {
      const qappPath =
          '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13/scratch/quds_notecraft_v2.0.0.qapp';
      final rawQapp = File(qappPath).readAsBytesSync();
      final decoded = QappCodec.decode(rawQapp);
      final pkg = decoded.package;
      final tmpWork = Directory.systemTemp.createTempSync('notecraft_v2_ui_test_');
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

          var st = <String, Object?>{};
          final boot = await tester.runAsync(() => runner!.render(st));
          expect(boot!.ok, isTrue, reason: 'Boot error: ${boot.error}');
          await pumpTree(boot.uiTree as Map<Object?, Object?>);

          // Create Dialog + Note Editor (Text + Preview + Locked Embedded S-Pen)
          var r = await tester.runAsync(
              () => runner!.dispatchAction('open_create_dialog', st, const {}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);
          r = await tester.runAsync(
              () => runner!.dispatchAction('close_dialog', st, const {}));
          st = r!.state ?? st;

          r = await tester.runAsync(
              () => runner!.dispatchAction('open_note', st, {'id': 'n_welcome'}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          r = await tester.runAsync(
              () => runner!.dispatchAction('toggle_note_preview', st, const {}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          r = await tester.runAsync(() =>
              runner!.dispatchAction('set_note_editor_tab', st, {'mode': 'ink'}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          // Locked Full-Screen S-Pen Tab 1 + Real Vertical S-Pen Drag + Color & Paper Drawers!
          r = await tester.runAsync(
              () => runner!.dispatchAction('set_tab', st, {'index': 1}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          // Verify QudsInkPadWidget takes >= 55% of the full screen height and accepts vertical S-Pen strokes cleanly!
          final padFinder = find.byType(QudsInkPadWidget);
          expect(padFinder, findsOneWidget);
          final padRect = tester.getRect(padFinder);
          expect(padRect.height, greaterThan(sz.height * 0.55));
          final stylus = await tester.createGesture(kind: PointerDeviceKind.stylus);
          await stylus.down(padRect.center + const Offset(0, 70));
          await stylus.moveTo(padRect.center + const Offset(0, -80));
          await stylus.up();
          await tester.pump();

          for (final dr in const ['color', 'paper']) {
            r = await tester.runAsync(() =>
                runner!.dispatchAction('toggle_ink_drawer', st, {'drawer': dr}));
            st = r!.state ?? st;
            await pumpTree(r.uiTree as Map<Object?, Object?>);
          }

          // Clean To-Do Tab 2 (List, Kanban, Matrix & Task Editor)
          r = await tester.runAsync(
              () => runner!.dispatchAction('set_tab', st, {'index': 2}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          r = await tester.runAsync(
              () => runner!.dispatchAction('cycle_todo_view', st, const {}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          r = await tester.runAsync(
              () => runner!.dispatchAction('cycle_todo_view', st, const {}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          r = await tester.runAsync(
              () => runner!.dispatchAction('open_task', st, {'id': 't_1'}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          // Focus Overlay & Settings Overlay (Light + Dark)
          r = await tester.runAsync(
              () => runner!.dispatchAction('open_focus_overlay', st, const {}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          r = await tester.runAsync(
              () => runner!.dispatchAction('open_settings_overlay', st, const {}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          r = await tester.runAsync(
              () => runner!.dispatchAction('set_theme', st, {'theme': 'dark'}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>);

          r = await tester.runAsync(
              () => runner!.dispatchAction('set_theme', st, {'theme': 'paper'}));
          st = r!.state ?? st;
        }

        expect(
          flutterErrors,
          isEmpty,
          reason: 'Flutter overflow/layout errors in Quds NoteCraft v2.0.0: $flutterErrors',
        );
      } finally {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        await tester.runAsync(() => runner?.terminate() ?? Future<void>.value());
        FlutterError.onError = oldHandler;
        if (tmpWork.existsSync()) tmpWork.deleteSync(recursive: true);
      }
    },
  );
}
