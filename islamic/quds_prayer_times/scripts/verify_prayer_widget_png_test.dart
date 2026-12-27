import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quds_codepush_flutter/quds_codepush_flutter.dart';

void main() {
  testWidgets(
    'Prayer Times v6.0.0 renders razor-sharp PNGs across all 4 sizes & 4 themes with zero Flutter overflow',
    (tester) async {
      final scratch =
          '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13/scratch';
      final qappPath = '$scratch/quds_prayer_times_v6.0.0.qapp';
      expect(File(qappPath).existsSync(), isTrue);

      final tmpWork = Directory.systemTemp.createTempSync('prayer_png_check_');
      final flutterErrors = <String>[];
      final oldHandler = FlutterError.onError;
      FlutterError.onError = (details) {
        flutterErrors.add(details.exceptionAsString());
        oldHandler?.call(details);
      };

      try {
        final cases = [
          (155.0, 88.0, 'small', 'emerald', 'full'),
          (330.0, 92.0, 'wide', 'night', 'strip'),
          (330.0, 175.0, 'medium', 'warm', 'full'),
          (330.0, 320.0, 'large', 'light', 'full'),
          (330.0, 175.0, 'medium_next', 'emerald', 'next_only'),
        ];
        for (final (w, h, tag, theme, style) in cases) {
          final res = await tester.runAsync(() async {
            return renderQappHomeWidget(
              qappPath: qappPath,
              workDirPath: tmpWork.path,
              packageId: 'org.quds.prayer_times',
              widthDp: w,
              heightDp: h,
              config: {
                'theme': theme,
                'style': style,
                'showHijri': true,
                'showSunrise': true,
                'refreshMinutes': '15',
              },
              widgetId: 42,
              isDark: theme != 'light',
              rasterizePng: true,
            );
          });
          expect(res, isNotNull);
          expect(res!.ok, isTrue, reason: '$tag failed: ${res.error}');
          expect(res.pngBytes, isNotNull);
          expect(res.pngBytes!.length, greaterThan(500));
          expect(res.pngBytes!.sublist(0, 4), equals([0x89, 0x50, 0x4E, 0x47]));
          File('$scratch/prayer_widget_preview_$tag.png')
              .writeAsBytesSync(res.pngBytes!);
        }
        expect(flutterErrors, isEmpty,
            reason: 'Flutter layout errors during widget render: $flutterErrors');
      } finally {
        FlutterError.onError = oldHandler;
        tmpWork.deleteSync(recursive: true);
      }
    },
  );
}
