import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';
import 'package:quds_codepush_flutter/quds_codepush_flutter.dart';

void main() {
  testWidgets(
    'Quds Hand LAN v5.0.0 (Pro Casino Table + Smooth Glides + 4 Themes + History Peek) renders ALL screens with ZERO Flutter overflow across 412x860, 360x640, and 840x420 (AR & EN)',
    (tester) async {
      const qappPath =
          '/home/antigravity/MohammedAsaadAsaad/quds-apps/games/quds_hand_lan/dist/quds_hand_lan_v5.0.0.qapp';
      final raw = File(qappPath).readAsBytesSync();
      final decoded = QappCodec.decode(raw);
      final tmpWork = Directory.systemTemp.createTempSync('hand_lan_v5_ui_');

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
            instanceId: 'org.quds.hand_lan',
            instanceName: 'Quds Hand LAN',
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

          await pumpTree(boot.uiTree as Map<Object?, Object?>, '${sz}_menu_ar', true);

          for (final scr in const ['rules', 'stats', 'settings']) {
            final r = await tester.runAsync(
                () => runner!.dispatchAction('go_screen', st, {'screen': scr}));
            st = r!.state ?? st;
            await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_${scr}_ar', true);
          }

          // Host Lobby
          var r = await tester.runAsync(() => runner!
              .dispatchAction('start_host_lobby', st, {'port': 0, 'discovery': false}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_host_lobby_ar', true);

          // Join Lobby
          r = await tester.runAsync(
              () => runner!.dispatchAction('start_join_lobby', st, const {}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_join_lobby_ar', true);

          // Live Luxury Casino Table (test Burgundy theme on 360x640, Obsidian on 840x420!)
          final th = size.width == 360 ? 'burgundy' : (size.width == 840 ? 'obsidian' : 'emerald');
          r = await tester.runAsync(() => runner!.dispatchAction('set_str', st, {'key': 'theme', 'val': th}));
          st = r!.state ?? st;
          r = await tester.runAsync(
              () => runner!.dispatchAction('start_solo', st, const {}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_table_${th}_ar', true);

          // Step 2 bot beats so center discard + turnNotice + history peek render live!
          r = await tester.runAsync(() => runner!.dispatchAction('table_tick', st, const {}));
          st = r!.state ?? st;
          r = await tester.runAsync(() => runner!.dispatchAction('table_tick', st, const {}));
          st = r!.state ?? st;
          r = await tester.runAsync(() => runner!.dispatchAction('toggle_history', st, const {}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_table_history_ar', true);

          r = await tester.runAsync(
              () => runner!.dispatchAction('auto_arrange_hand', st, const {}));
          if (!r!.ok || r.uiTree == null) {
            throw StateError('auto_arrange_hand failed at $sz: ${r.error}');
          }
          st = r.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_table_autogroup_ar', true);

          // Toggle Emotes + Scoreboard on live table
          r = await tester.runAsync(
              () => runner!.dispatchAction('toggle_emotes', st, const {}));
          st = r!.state ?? st;
          r = await tester.runAsync(
              () => runner!.dispatchAction('toggle_scores', st, const {}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_table_overlays_ar', true);

          // Back to menu
          r = await tester.runAsync(
              () => runner!.dispatchAction('leave_lan', st, const {}));
          st = r!.state ?? st;
        }

        // Verify English LTR on tight 360x640 viewport (Menu + Live Table)
        tester.view.physicalSize = const Size(360, 640);
        var r = await tester.runAsync(
            () => runner!.dispatchAction('toggle_lang', st, const {}));
        st = r!.state ?? st;
        await pumpTree(r.uiTree as Map<Object?, Object?>, '360x640_menu_en', false);

        r = await tester.runAsync(
            () => runner!.dispatchAction('start_solo', st, const {}));
        st = r!.state ?? st;
        await pumpTree(r.uiTree as Map<Object?, Object?>, '360x640_table_en', false);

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
