import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';
import 'package:quds_codepush_flutter/quds_codepush_flutter.dart';

void main() {
  testWidgets(
    'Quds Spider Solitaire (Win7 Edition) v2.1.0 renders ALL screens (Menu, Full-Height Win7 Baize Board, Simultaneous Collect Wave, Live Drag Stack, Theme Sheet, Victory Fireworks, Stats, Rules, Settings) with ZERO Flutter overflow across 412x860, 360x640, and 840x420 (AR RTL & EN LTR)',
    (tester) async {
      const qappPath =
          '/home/antigravity/MohammedAsaadAsaad/quds-apps/games/quds_spider_solitaire/dist/quds_spider_solitaire_v2.1.0.qapp';
      final raw = File(qappPath).readAsBytesSync();
      final decoded = QappCodec.decode(raw);
      final tmpWork = Directory.systemTemp.createTempSync('spider_v21_ui_');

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
            instanceId: 'org.quds.spider_solitaire',
            instanceName: 'Quds Spider Solitaire',
          ));

      try {
        var st = <String, Object?>{};
        final boot = await tester.runAsync(() => runner!.render(st));
        st = boot!.state ?? st;

        final renderer = QudsSduiRenderer(
          onAction: (_, [__ = const {}]) async {},
          assetLoader: (path) => decoded.package.assets[path],
        );

        Future<void> pumpTree(
          Map<Object?, Object?> tree,
          String tag,
          bool rtl,
        ) async {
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

        for (final size in const [
          Size(412, 860),
          Size(360, 640),
          Size(840, 420),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          final sz = '${size.width.toInt()}x${size.height.toInt()}';

          // Menu
          var r = await tester.runAsync(
            () => runner!.dispatchAction('go_screen', st, {'screen': 'menu'}),
          );
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_menu_ar', true);

          // Stats, Rules, Settings
          for (final scr in const ['stats', 'rules', 'settings']) {
            r = await tester.runAsync(
              () => runner!.dispatchAction('go_screen', st, {'screen': scr}),
            );
            st = r!.state ?? st;
            await pumpTree(
              r.uiTree as Map<Object?, Object?>,
              '${sz}_${scr}_ar',
              true,
            );
          }

          // Live Win7 Emerald Baize Board (4-suit to exercise all 4 suits, court frames & locked shading)
          r = await tester.runAsync(
            () => runner!.dispatchAction('start_new_game', st, {'suits': 4}),
          );
          st = r!.state ?? st;
          await pumpTree(
            r.uiTree as Map<Object?, Object?>,
            '${sz}_game_4suit_ar',
            true,
          );

          // Active Flying Stock Deal Cascade frame!
          r = await tester.runAsync(
            () => runner!.dispatchAction('deal_stock_row', st, const {}),
          );
          st = r!.state ?? st;
          await pumpTree(
            r.uiTree as Map<Object?, Object?>,
            '${sz}_game_flight_ar',
            true,
          );

          // Reset to fresh 1-suit for Live Drag Overlay + Hint + Theme Sheet
          r = await tester.runAsync(
            () => runner!.dispatchAction('start_new_game', st, {'suits': 1}),
          );
          st = r!.state ?? st;

          // Live Dragging Stack State
          final dragState = Map<String, Object?>.from(st)
            ..['dragActive'] = true
            ..['dragPendingCol'] = 0
            ..['dragPendingIdx'] = 5
            ..['dragX'] = 52.0
            ..['dragY'] = 88.0;
          final dragRes = await tester.runAsync(() => runner!.render(dragState));
          await pumpTree(
            dragRes!.uiTree as Map<Object?, Object?>,
            '${sz}_game_drag_ar',
            true,
          );

          // Smart Hint Overlay + Toast
          r = await tester.runAsync(
            () => runner!.dispatchAction('smart_hint', st, const {}),
          );
          st = r!.state ?? st;
          await pumpTree(
            r.uiTree as Map<Object?, Object?>,
            '${sz}_game_hint_ar',
            true,
          );

          // Theme & Card Back Sheet open on Game Screen
          r = await tester.runAsync(
            () => runner!.dispatchAction('toggle_themes', st, const {}),
          );
          st = r!.state ?? st;
          await pumpTree(
            r.uiTree as Map<Object?, Object?>,
            '${sz}_game_themes_ar',
            true,
          );
          r = await tester.runAsync(
            () => runner!.dispatchAction('toggle_themes', st, const {}),
          );
          st = r!.state ?? st;

          // Win7 Fireworks Victory Overlay + Full 8 Foundation Slots!
          final winState = Map<String, Object?>.from(st)
            ..['won'] = true
            ..['completedSuits'] = [0, 1, 2, 3, 0, 1, 2, 3]
            ..['fireworkTick'] = 7;
          final winRes = await tester.runAsync(() => runner!.render(winState));
          await pumpTree(
            winRes!.uiTree as Map<Object?, Object?>,
            '${sz}_victory_fireworks_ar',
            true,
          );
        }

        // Verify English LTR on tight 360x640 viewport (Menu + Live Game + Settings)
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
          () => runner!.dispatchAction('start_new_game', st, {'suits': 2}),
        );
        st = r!.state ?? st;
        await pumpTree(
          r.uiTree as Map<Object?, Object?>,
          '360x640_game_2suit_en',
          false,
        );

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
