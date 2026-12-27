import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';
import 'package:quds_codepush_flutter/quds_codepush_flutter.dart';

void main() {
  testWidgets('Quds Flashcards SM-2 v1.0.0 ZERO overflow on 412x860 & 360x640', (tester) async {
    const qappPath = '/home/antigravity/MohammedAsaadAsaad/quds-apps/productivity/quds_flashcards/dist/quds_flashcards_v1.0.0.qapp';
    final pkg = QappCodec.decode(File(qappPath).readAsBytesSync()).package;
    final tmpWork = Directory.systemTemp.createTempSync('fc_v1_ui_test_');
    final errs = <String>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) => errs.add('${d.exception}');
    QappIsolatedRunner? runner;
    try {
      runner = await tester.runAsync(() => QappIsolatedRunner.spawn(
        workspace: pkg.toWorkspace(), workDirPath: tmpWork.path, instanceId: pkg.manifest.id, instanceName: pkg.manifest.nameAr,
      ));
      Future<void> pump(Map<Object?, Object?> tree) async {
        final rend = QudsSduiRenderer.fromHandler(onAction: (_, __) async {}, assetLoader: (p) => pkg.assets[p]);
        await tester.pumpWidget(MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: Builder(builder: (c) => rend.render(c, tree)))));
        await tester.pump(const Duration(milliseconds: 200));
      }
      for (final sz in const [Size(412, 860), Size(360, 640)]) {
        tester.view.physicalSize = sz;
        tester.view.devicePixelRatio = 1.0;
        var st = <String, Object?>{};
        final b = await tester.runAsync(() => runner!.render(st));
        expect(b!.ok, isTrue);
        await pump(b.uiTree as Map<Object?, Object?>);
        var r = await tester.runAsync(() => runner!.dispatchAction('start_review', st, {'deck': 'all'}));
        st = r!.state ?? st;
        r = await tester.runAsync(() => runner!.dispatchAction('flip_card', st, const {}));
        st = r!.state ?? st;
        await pump(r.uiTree as Map<Object?, Object?>);
        for (final idx in const [2, 3]) {
          r = await tester.runAsync(() => runner!.dispatchAction('set_tab', st, {'index': idx}));
          st = r!.state ?? st;
          await pump(r.uiTree as Map<Object?, Object?>);
        }
        final hw = await tester.runAsync(() => runner!.renderHomeWidget(st, const {}));
        expect(hw!.ok, isTrue);
        await pump(hw.uiTree as Map<Object?, Object?>);
      }
      expect(errs, isEmpty, reason: 'Overflow errors:\n${errs.join('\n')}');
    } finally {
      FlutterError.onError = old;
      await tester.runAsync(() async => await runner?.dispose());
      try { tmpWork.deleteSync(recursive: true); } catch (_) {}
    }
  });
}
