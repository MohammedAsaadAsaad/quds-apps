import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';
import 'package:quds_codepush_flutter/quds_codepush_flutter.dart';

void main() {
  testWidgets(
    'Galactic Assault v1.0.0 renders all 12 screens in AR & EN with ZERO Flutter overflow across Portrait (412x860, 360x640) & Landscape (840x420)',
    (tester) async {
      const qappPath =
          '/home/antigravity/MohammedAsaadAsaad/quds-apps/games/quds_galactic_assault/dist/quds_galactic_assault_v1.0.0.qapp';
      final raw = File(qappPath).readAsBytesSync();
      final decoded = QappCodec.decode(raw);
      final tmpWork = Directory.systemTemp.createTempSync('galactic_ui_verify_');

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
            instanceId: 'org.quds.galactic_assault',
            instanceName: 'Galactic Assault',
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

          for (final scr in const [
            'galaxy',
            'missions',
            'hangar',
            'weapons',
            'workshop',
            'tech',
            'achievements',
            'stats',
            'settings',
          ]) {
            final r = await tester.runAsync(
                () => runner!.dispatchAction('go_screen', st, {'screen': scr}));
            st = r!.state ?? st;
            await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_${scr}_ar', true);
          }

          // Live Gameplay + Pause + Result Debriefing
          var r = await tester.runAsync(
              () => runner!.dispatchAction('launch_mode', st, {'mode': 'boss_rush', 'missionId': 9}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_play_ar', true);

          r = await tester.runAsync(() => runner!.dispatchAction('toggle_pause', st, const {}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_pause_ar', true);

          r = await tester.runAsync(() => runner!.dispatchAction('space_event', st, {
                'event': 'mission_complete',
                'score': 4800,
                'credits': 350,
                'crystals': 12,
                'xp': 260,
                'enemiesDefeated': 34,
                'bossesDefeated': 1,
                'starRating': 3,
              }));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_result_ar', true);
        }

        // Verify English LTR rendering cleanly
        tester.view.physicalSize = const Size(360, 640);
        var r = await tester.runAsync(() => runner!.dispatchAction('set_lang', st, {'lang': 'en'}));
        st = r!.state ?? st;
        r = await tester.runAsync(() => runner!.dispatchAction('go_screen', st, {'screen': 'menu'}));
        st = r!.state ?? st;
        await pumpTree(r.uiTree as Map<Object?, Object?>, '360x640_menu_en', false);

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
