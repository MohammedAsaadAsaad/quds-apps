import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';
import 'package:quds_codepush_flutter/quds_codepush_flutter.dart';

void main() {
  testWidgets(
    'Quds Brick Breaker Pro v1.1.0 renders all 11 screens & 5 themes with ZERO Flutter overflow on 412x860 & 360x640',
    (tester) async {
      const qappPath =
          '/home/antigravity/MohammedAsaadAsaad/quds-apps/games/quds_brick_breaker/dist/quds_brick_breaker_v1.1.0.qapp';
      final raw = File(qappPath).readAsBytesSync();
      final decoded = QappCodec.decode(raw);
      final tmpWork = Directory.systemTemp.createTempSync('brick_ui_verify_');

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
            instanceName: 'مُحطّم القوالب برو 10K',
          ));

      try {
        var st = <String, Object?>{};
        final boot = await tester.runAsync(() => runner!.render(st));
        st = boot!.state ?? st;

        final renderer = QudsSduiRenderer(
          onAction: (_, [__ = const {}]) async {},
          assetLoader: (path) => decoded.package.assets[path],
        );

        Future<void> pumpTree(Map<Object?, Object?> tree, String tag) async {
          curStep = tag;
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
          await tester.pump(const Duration(milliseconds: 80));
        }

        for (final size in const [Size(412, 860), Size(360, 640)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          final sz = '${size.width.toInt()}x${size.height.toInt()}';

          // Pump all 11 screens!
          await pumpTree(boot.uiTree as Map<Object?, Object?>, '${sz}_menu');

          for (final scr in const [
            'levels',
            'shop',
            'achievements',
            'stats',
            'settings',
            'editor',
          ]) {
            final r = await tester.runAsync(
                () => runner!.dispatchAction('go_screen', st, {'screen': scr}));
            st = r!.state ?? st;
            await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_$scr');
          }

          // Gameplay + Pause
          var r = await tester.runAsync(
              () => runner!.dispatchAction('start_mode', st, {'mode': 'stress10k'}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_play');

          r = await tester.runAsync(
              () => runner!.dispatchAction('toggle_pause', st, const {}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_pause');

          // Win & Game Over
          r = await tester.runAsync(() => runner!.dispatchAction('arcade_event', st, {
                'event': 'level_complete',
                'score': 3600,
                'starsEarned': 9,
                'starRating': 3,
                'bricksDestroyed': 250,
                'maxCombo': 22,
              }));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_win');

          r = await tester.runAsync(() => runner!.dispatchAction('arcade_event', st, {
                'event': 'game_over',
                'score': 900,
                'starsEarned': 1,
                'bricksDestroyed': 50,
                'maxCombo': 6,
              }));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_gameover');

          // All 5 themes check on Settings screen
          r = await tester.runAsync(
              () => runner!.dispatchAction('go_screen', st, {'screen': 'settings'}));
          st = r!.state ?? st;
          for (final th in const ['light', 'neon', 'retro', 'amoled', 'dark']) {
            r = await tester.runAsync(
                () => runner!.dispatchAction('set_theme_direct', st, {'theme': th}));
            st = r!.state ?? st;
            await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_theme_$th');
          }
        }

        expect(
          flutterErrors,
          isEmpty,
          reason:
              'Flutter layout/overflow errors in Brick Breaker Pro:\n${flutterErrors.join('\n')}',
        );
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
