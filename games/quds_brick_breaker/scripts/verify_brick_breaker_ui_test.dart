import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';
import 'package:quds_codepush_flutter/quds_codepush_flutter.dart';

void main() {
  testWidgets(
    'Quds Brick Breaker Pro v3.0.0 (Real-Time CCD + 18x16 Spatial Grid) renders ALL screens with ZERO Flutter overflow across 412x860, 360x640, and 840x420 (AR & EN)',
    (tester) async {
      const qappPath =
          '/home/antigravity/MohammedAsaadAsaad/quds-apps/games/quds_brick_breaker/dist/quds_brick_breaker_v3.0.0.qapp';
      final raw = File(qappPath).readAsBytesSync();
      final decoded = QappCodec.decode(raw);
      final tmpWork = Directory.systemTemp.createTempSync('brick_v30_ui_');

      final flutterErrors = <String>[];
      var curStep = 'init';
      final oldHandler = FlutterError.onError;
      FlutterError.onError = (details) {
        flutterErrors.add('[$curStep] ${details.exceptionAsString()}');
        oldHandler?.call(details);
      };

      final runner = await tester.runAsync(() => QappIsolatedRunner.spawn(
            workspace: decoded.package.toWorkspace(),
            workDirPath: tmpWork.path,
            instanceId: 'org.quds.brick_breaker',
            instanceName: 'Quds Brick Breaker Pro',
          ));

      try {
        var st = <String, Object?>{};
        final boot = await tester.runAsync(() => runner!.render(st));
        st = boot!.state ?? st;

        final renderer = QudsSduiRenderer(
          onAction: (_, [__ = const {}]) async {},
          assetLoader: (path) => decoded.package.assets[path],
        );

        Future<void> pumpTree(Map<Object?, Object?> tree, String tag, bool rtl) async {
          curStep = tag;
          await tester.pumpWidget(
            MaterialApp(
              home: Directionality(
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                child: Scaffold(
                  body: Builder(builder: (ctx) => renderer.render(ctx, tree)),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 60));
        }

        for (final size in const [Size(412, 860), Size(360, 640), Size(840, 420)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          final sz = '${size.width.toInt()}x${size.height.toInt()}';

          for (final scr in const ['menu', 'levels', 'editor', 'shop', 'achievements', 'stats', 'settings']) {
            final r = await tester.runAsync(
              () => runner!.dispatchAction('go_screen', st, {'screen': scr}),
            );
            st = r!.state ?? st;
            await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_${scr}_ar', true);
          }

          // Live Pure-Quds 18x16 Arena + Active Power-Up Buff HUD + FPS Overlay
          var r = await tester.runAsync(
            () => runner!.dispatchAction('play_level', st, {'mode': 'campaign', 'levelId': 1}),
          );
          st = r!.state ?? st;
          r = await tester.runAsync(
            () => runner!.dispatchAction('use_powerup', st, {'id': 'fireball'}),
          );
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_play_ar', true);

          // Pause Overlay
          r = await tester.runAsync(
            () => runner!.dispatchAction('toggle_pause', st, const {}),
          );
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_pause_ar', true);
          r = await tester.runAsync(
            () => runner!.dispatchAction('toggle_pause', st, const {}),
          );
          st = r!.state ?? st;
        }

        // Verify English LTR on tight 360x640 viewport
        tester.view.physicalSize = const Size(360, 640);
        var r = await tester.runAsync(
          () => runner!.dispatchAction('toggle_lang', st, const {}),
        );
        st = r!.state ?? st;
        r = await tester.runAsync(
          () => runner!.dispatchAction('go_screen', st, {'screen': 'menu'}),
        );
        st = r!.state ?? st;
        await pumpTree(r.uiTree as Map<Object?, Object?>, '360x640_menu_en', false);

        r = await tester.runAsync(
          () => runner!.dispatchAction('play_level', st, {'mode': 'campaign', 'levelId': 49}),
        );
        st = r!.state ?? st;
        await pumpTree(r.uiTree as Map<Object?, Object?>, '360x640_play_en', false);

        expect(flutterErrors, isEmpty, reason: 'Flutter UI errors: $flutterErrors');
      } finally {
        FlutterError.onError = oldHandler;
        tester.view.resetPhysicalSize();
        await tester.runAsync(() => runner!.terminate());
        if (tmpWork.existsSync()) tmpWork.deleteSync(recursive: true);
      }
    },
  );
}
