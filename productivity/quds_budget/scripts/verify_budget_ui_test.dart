import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';
import 'package:quds_codepush_flutter/quds_codepush_flutter.dart';

void main() {
  testWidgets(
    'Quds Budget v1.0.0 renders all 4 tabs, Dashboard, Analytics, Goals/Debts, Settings & Home Widget with ZERO overflow on 412x860 & 360x640',
    (tester) async {
      const qappPath =
          '/home/antigravity/MohammedAsaadAsaad/quds-apps/productivity/quds_budget/dist/quds_budget_v1.0.0.qapp';
      final rawQapp = File(qappPath).readAsBytesSync();
      final decoded = QappCodec.decode(rawQapp);
      final pkg = decoded.package;
      final tmpWork = Directory.systemTemp.createTempSync('budget_v1_ui_test_');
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
          await tester.pump(const Duration(milliseconds: 220));
        }

        for (final sz in const [Size(412, 860), Size(360, 640)]) {
          tester.view.physicalSize = sz;
          tester.view.devicePixelRatio = 1.0;

          var st = <String, Object?>{};
          final boot = await tester.runAsync(() => runner!.render(st));
          expect(boot!.ok, isTrue, reason: 'Boot error: ${boot.error}');
          await pumpTree(boot.uiTree as Map<Object?, Object?>);

          for (final idx in const [1, 2, 3]) {
            final r = await tester.runAsync(
                () => runner!.dispatchAction('set_tab', st, {'index': idx}));
            st = r!.state ?? st;
            await pumpTree(r.uiTree as Map<Object?, Object?>);
          }

          final dr = await tester.runAsync(
              () => runner!.dispatchAction('set_theme', st, {'theme': 'dark'}));
          st = dr!.state ?? st;
          await pumpTree(dr.uiTree as Map<Object?, Object?>);

          final hw = await tester.runAsync(
              () => runner!.renderHomeWidget(st, const {}));
          expect(hw!.ok, isTrue);
          await pumpTree(hw.uiTree as Map<Object?, Object?>);
        }

        expect(
          flutterErrors,
          isEmpty,
          reason:
              'Expected ZERO Flutter overflow errors across Quds Budget, got:\n${flutterErrors.join('\n')}',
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
