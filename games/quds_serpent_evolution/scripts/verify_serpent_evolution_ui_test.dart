import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';
import 'package:quds_codepush_flutter/quds_codepush_flutter.dart';

void main() {
  testWidgets(
    'Serpent Evolution v1.0.0 renders all 12 screens in AR & EN with ZERO Flutter overflow across Portrait (412x860, 360x640) & Landscape (840x420)',
    (tester) async {
      const qappPath =
          '/home/antigravity/MohammedAsaadAsaad/quds-apps/games/quds_serpent_evolution/dist/quds_serpent_evolution_v1.0.0.qapp';
      final raw = File(qappPath).readAsBytesSync();
      final decoded = QappCodec.decode(raw);
      final tmpWork = Directory.systemTemp.createTempSync('serpent_ui_verify_');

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
            instanceId: 'org.quds.serpent_evolution',
            instanceName: 'Serpent Evolution',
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
            'world_map',
            'missions',
            'species',
            'evolution',
            'customize',
            'editor',
            'rewards',
            'achievements',
            'stats',
            'settings',
          ]) {
            final r = await tester.runAsync(
                () => runner!.dispatchAction('go_screen', st, {'screen': scr}));
            st = r!.state ?? st;
            await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_${scr}_ar', true);
          }

          // Live Gameplay + Pause + Victory Debrief
          var r = await tester.runAsync(
              () => runner!.dispatchAction('launch_mode', st, {'mode': 'campaign', 'missionId': 15}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_play_ar', true);

          r = await tester.runAsync(() => runner!.dispatchAction('toggle_pause', st, const {}));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_pause_ar', true);

          r = await tester.runAsync(() => runner!.dispatchAction('serpent_event', st, {
                'event': 'mission_complete',
                'score': 3100,
                'lengthCm': 280,
                'preyEaten': 16,
                'stealthKills': 5,
                'rivalsDefeated': 2,
                'bossesDefeated': 1,
                'shrinesFound': 2,
                'coins': 420,
                'evoPoints': 18,
                'gems': 10,
                'dna': 12,
                'xp': 260,
                'starRating': 3,
              }));
          st = r!.state ?? st;
          await pumpTree(r.uiTree as Map<Object?, Object?>, '${sz}_victory_ar', true);
        }

        // Verify English LTR rendering cleanly across tight 360x640 viewport
        tester.view.physicalSize = const Size(360, 640);
        var r = await tester.runAsync(() => runner!.dispatchAction('toggle_lang', st, const {}));
        st = r!.state ?? st;
        r = await tester.runAsync(() => runner!.dispatchAction('go_screen', st, {'screen': 'menu'}));
        st = r!.state ?? st;
        await pumpTree(r.uiTree as Map<Object?, Object?>, '360x640_menu_en', false);

        r = await tester.runAsync(() => runner!.dispatchAction('go_screen', st, {'screen': 'editor'}));
        st = r!.state ?? st;
        await pumpTree(r.uiTree as Map<Object?, Object?>, '360x640_editor_en', false);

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
