import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';
import 'package:quds_codepush_flutter/quds_codepush_flutter.dart';

void main() {
  testWidgets(
    'Quds Mushaf v4.6.0 Interactive Audio Player Widget renders cleanly across all 4 sizes & 4 themes with zero Flutter overflow',
    (tester) async {
      final scratch =
          '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13/scratch';
      final qappPath = '$scratch/quds_mushaf_v4.6.0.qapp';
      expect(File(qappPath).existsSync(), isTrue);

      final tmpWork = Directory.systemTemp.createTempSync('mushaf_widget_png_');
      final flutterErrors = <String>[];
      final oldHandler = FlutterError.onError;
      FlutterError.onError = (details) {
        flutterErrors.add(details.exceptionAsString());
        oldHandler?.call(details);
      };

      try {
        final cases = [
          (155.0, 95.0, 'small', 'emerald', 3, false),
          (330.0, 95.0, 'wide', 'night', 5, false),
          (330.0, 175.0, 'medium', 'gold', 5, true),
          (330.0, 320.0, 'large', 'light', 5, true),
        ];
        for (final (w, h, tag, theme, expectedCtrls, expectedSeek) in cases) {
          final res = await tester.runAsync(() async {
            return renderQappHomeWidget(
              qappPath: qappPath,
              workDirPath: tmpWork.path,
              packageId: 'org.quds.mushaf',
              widthDp: w,
              heightDp: h,
              config: {
                'reciterId': '7',
                'theme': theme,
                'repeatMode': 'auto_next',
                'speed': '1.0',
                'showDetails': true,
              },
              widgetId: 55,
              isDark: theme != 'light',
              rasterizePng: true,
            );
          });
          expect(res, isNotNull);
          expect(res!.ok, isTrue, reason: '$tag failed: ${res.error}');
          expect(res.controls.length, expectedCtrls, reason: '$tag controls');
          expect(res.seekEnabled, expectedSeek, reason: '$tag seekEnabled');
          expect(res.hideRefreshButton, isTrue);
          expect(res.pngBytes, isNotNull);
          expect(res.pngBytes!.length, greaterThan(500));
          expect(res.pngBytes!.sublist(0, 4), equals([0x89, 0x50, 0x4E, 0x47]));
          File('$scratch/mushaf_widget_preview_$tag.png')
              .writeAsBytesSync(res.pngBytes!);
        }
        expect(flutterErrors, isEmpty,
            reason: 'Flutter layout errors during Mushaf widget render: $flutterErrors');
      } finally {
        FlutterError.onError = oldHandler;
        tmpWork.deleteSync(recursive: true);
      }
    },
  );

  testWidgets(
    'Quds Mushaf v4.6.0 Contextual Ayah Toolbar renders directly above/below ayah with ZERO Flutter overflow on 412x860 & 360x640',
    (tester) async {
      final scratch =
          '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13/scratch';
      final raw = File('$scratch/quds_mushaf_v4.6.0.qapp').readAsBytesSync();
      final decoded = QappCodec.decode(raw);
      final tmpWork = Directory.systemTemp.createTempSync('mushaf_toolbar_ui_');
      final pagesDir = Directory('${tmpWork.path}/pages')..createSync(recursive: true);
      File('${pagesDir.path}/page311.png').writeAsBytesSync(decoded.package.iconPng!);
      final flutterErrors = <String>[];
      final oldHandler = FlutterError.onError;
      FlutterError.onError = (details) {
        flutterErrors.add(details.exceptionAsString());
        oldHandler?.call(details);
      };

      final runner = await tester.runAsync(() => QappIsolatedRunner.spawn(
            workspace: decoded.package.toWorkspace(),
            workDirPath: tmpWork.path,
            instanceId: 'org.quds.mushaf',
            instanceName: 'المصحف الشريف',
          ));

      try {
        var st = <String, Object?>{};
        final boot = await tester.runAsync(() => runner!.render(st));
        st = boot!.state ?? st;
        final go = await tester.runAsync(() => runner!.dispatchAction('go_page', st, {'page': 311}));
        st = go!.state ?? st;

        for (final size in const [Size(412, 860), Size(360, 640)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          final renderer = QudsSduiRenderer(
            onAction: (_, [__ = const {}]) async {},
            fileBytesLoader: (rel) {
              final f = File('${tmpWork.path}/$rel');
              return f.existsSync() ? f.readAsBytesSync() : null;
            },
          );

          // Single-ayah above (19:84), top-ayah below (19:77), multi-select mode
          for (final tap in const [
            {'page': 311, 'nx': 0.35, 'ny': 0.43},
            {'page': 311, 'nx': 0.50, 'ny': 0.05},
          ]) {
            final res = await tester.runAsync(() => runner!.dispatchAction('page_tap', st, tap));
            st = res!.state ?? st;
            await tester.pumpWidget(
              MaterialApp(
                home: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Scaffold(
                    body: Builder(
                      builder: (ctx) => renderer.render(ctx, res.uiTree as Map<Object?, Object?>),
                    ),
                  ),
                ),
              ),
            );
            await tester.pump(const Duration(milliseconds: 250));
          }

          // Also render multi-select mode toolbar!
          final ms = await tester.runAsync(() => runner!.dispatchAction('toggle_multi_select', st, const {}));
          st = ms!.state ?? st;
          await tester.pumpWidget(
            MaterialApp(
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: Builder(
                    builder: (ctx) => renderer.render(ctx, ms.uiTree as Map<Object?, Object?>),
                  ),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 250));
          final clr = await tester.runAsync(() => runner!.dispatchAction('clear_sel_ayah', st, const {}));
          st = clr!.state ?? st;
        }
        expect(flutterErrors, isEmpty,
            reason: 'Flutter overflow/layout errors on contextual toolbar: $flutterErrors');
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
