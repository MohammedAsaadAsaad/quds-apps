import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:quds/interpreter.dart';
import 'package:quds/src/interpreter/qapp_isolated_runner.dart';

/// Builds a smooth 28x16 Torus `.obj` + `.mtl` with Sapphire & Gold bands.
(String, String) buildTorusObj() {
  const majorSegs = 28;
  const minorSegs = 16;
  const majorR = 1.0;
  const minorR = 0.36;
  final sb = StringBuffer()..writeln('mtllib torus_gem.mtl');
  for (var i = 0; i < majorSegs; i++) {
    final u = 2 * math.pi * i / majorSegs;
    final cu = math.cos(u), su = math.sin(u);
    for (var j = 0; j < minorSegs; j++) {
      final v = 2 * math.pi * j / minorSegs;
      final cv = math.cos(v), sv = math.sin(v);
      final r = majorR + minorR * cv;
      sb.writeln(
          'v ${(r * cu).toStringAsFixed(5)} ${(minorR * sv).toStringAsFixed(5)} ${(r * su).toStringAsFixed(5)}');
      sb.writeln(
          'vn ${(cv * cu).toStringAsFixed(5)} ${sv.toStringAsFixed(5)} ${(cv * su).toStringAsFixed(5)}');
    }
  }
  for (var i = 0; i < majorSegs; i++) {
    final iNext = (i + 1) % majorSegs;
    sb.writeln((i % 2 == 0) ? 'usemtl SapphireBand' : 'usemtl GoldBand');
    for (var j = 0; j < minorSegs; j++) {
      final jNext = (j + 1) % minorSegs;
      final a = i * minorSegs + j + 1;
      final b = iNext * minorSegs + j + 1;
      final c = iNext * minorSegs + jNext + 1;
      final d = i * minorSegs + jNext + 1;
      sb.writeln('f $a//$a $b//$b $c//$c $d//$d');
    }
  }
  const mtl = '''
newmtl SapphireBand
Kd 0.14 0.56 0.96
newmtl GoldBand
Kd 0.96 0.68 0.12
''';
  return (sb.toString(), mtl);
}

/// Builds a smooth geodesic-like UV sphere gemstone `.obj` + `.mtl` (Emerald & Cyan).
(String, String) buildCrystalSphereObj() {
  const rings = 16;
  const slices = 24;
  final sb = StringBuffer()..writeln('mtllib crystal_orb.mtl');
  // Top pole (1)
  sb.writeln('v 0.0 1.0 0.0');
  sb.writeln('vn 0.0 1.0 0.0');
  for (var r = 1; r < rings; r++) {
    final phi = math.pi * r / rings;
    final y = math.cos(phi);
    final rad = math.sin(phi);
    for (var s = 0; s < slices; s++) {
      final t = 2 * math.pi * s / slices;
      final x = rad * math.cos(t);
      final z = rad * math.sin(t);
      // Subtle sculpted crystal wave modulation
      final mod = 1.0 + 0.08 * math.cos(6 * t) * math.sin(phi);
      sb.writeln(
          'v ${(x * mod).toStringAsFixed(5)} ${(y * mod).toStringAsFixed(5)} ${(z * mod).toStringAsFixed(5)}');
      sb.writeln(
          'vn ${x.toStringAsFixed(5)} ${y.toStringAsFixed(5)} ${z.toStringAsFixed(5)}');
    }
  }
  final botIdx = 1 + (rings - 1) * slices + 1;
  sb.writeln('v 0.0 -1.0 0.0');
  sb.writeln('vn 0.0 -1.0 0.0');

  sb.writeln('usemtl EmeraldCrown');
  for (var s = 0; s < slices; s++) {
    final a = 2 + s;
    final b = 2 + ((s + 1) % slices);
    sb.writeln('f 1//1 $b//$b $a//$a');
  }
  for (var r = 0; r < rings - 2; r++) {
    sb.writeln(r < (rings - 2) ~/ 2 ? 'usemtl CyanFacet' : 'usemtl EmeraldCrown');
    final row0 = 2 + r * slices;
    final row1 = 2 + (r + 1) * slices;
    for (var s = 0; s < slices; s++) {
      final sNext = (s + 1) % slices;
      final a = row0 + s;
      final b = row0 + sNext;
      final c = row1 + sNext;
      final d = row1 + s;
      sb.writeln('f $a//$a $b//$b $c//$c $d//$d');
    }
  }
  sb.writeln('usemtl GoldCore');
  final lastRow = 2 + (rings - 2) * slices;
  for (var s = 0; s < slices; s++) {
    final a = lastRow + s;
    final b = lastRow + ((s + 1) % slices);
    sb.writeln('f $a//$a $b//$b $botIdx//$botIdx');
  }

  const mtl = '''
newmtl EmeraldCrown
Kd 0.08 0.78 0.56
newmtl CyanFacet
Kd 0.22 0.74 0.97
newmtl GoldCore
Kd 0.98 0.75 0.14
''';
  return (sb.toString(), mtl);
}

/// Builds a sleek aerospace rocket `.obj` + `.mtl` (Gold nose, Silver hull, Ruby fins).
(String, String) buildRocketObj() {
  const segs = 24;
  final sb = StringBuffer()..writeln('mtllib rocket_spire.mtl');
  // Profile (y, r) from bottom to nose
  const profile = [
    (-1.05, 0.28),
    (-0.85, 0.36),
    (-0.20, 0.42),
    (0.35, 0.38),
    (0.75, 0.24),
    (1.05, 0.08),
  ];
  // Bottom center (1)
  sb.writeln('v 0.0 -1.05 0.0');
  for (final p in profile) {
    for (var s = 0; s < segs; s++) {
      final a = 2 * math.pi * s / segs;
      sb.writeln(
          'v ${(p.$2 * math.cos(a)).toStringAsFixed(5)} ${p.$1.toStringAsFixed(5)} ${(p.$2 * math.sin(a)).toStringAsFixed(5)}');
    }
  }
  final tipIdx = 1 + profile.length * segs + 1;
  sb.writeln('v 0.0 1.25 0.0');

  // 4 triangular fins
  final finBaseStart = tipIdx + 1;
  for (var k = 0; k < 4; k++) {
    final a = k * math.pi * 0.5;
    final ca = math.cos(a), sa = math.sin(a);
    // inner top, inner bottom, outer tip
    sb.writeln(
        'v ${(0.36 * ca).toStringAsFixed(5)} -0.35 ${(0.36 * sa).toStringAsFixed(5)}');
    sb.writeln(
        'v ${(0.32 * ca).toStringAsFixed(5)} -0.98 ${(0.32 * sa).toStringAsFixed(5)}');
    sb.writeln(
        'v ${(0.88 * ca).toStringAsFixed(5)} -1.08 ${(0.88 * sa).toStringAsFixed(5)}');
  }

  // Bottom cap
  sb.writeln('usemtl NozzleDark');
  for (var s = 0; s < segs; s++) {
    final a = 2 + s;
    final b = 2 + ((s + 1) % segs);
    sb.writeln('f 1 $a $b');
  }
  // Body rings
  for (var r = 0; r < profile.length - 1; r++) {
    if (r == 0) {
      sb.writeln('usemtl RubyTrim');
    } else if (r < 3) {
      sb.writeln('usemtl SilverHull');
    } else {
      sb.writeln('usemtl GoldNose');
    }
    final row0 = 2 + r * segs;
    final row1 = 2 + (r + 1) * segs;
    for (var s = 0; s < segs; s++) {
      final sNext = (s + 1) % segs;
      sb.writeln('f ${row0 + s} ${row1 + s} ${row1 + sNext} ${row0 + sNext}');
    }
  }
  // Nose cone tip
  sb.writeln('usemtl GoldNose');
  final topRow = 2 + (profile.length - 1) * segs;
  for (var s = 0; s < segs; s++) {
    final a = topRow + s;
    final b = topRow + ((s + 1) % segs);
    sb.writeln('f $a $tipIdx $b');
  }
  // Fins
  sb.writeln('usemtl RubyTrim');
  for (var k = 0; k < 4; k++) {
    final base = finBaseStart + k * 3;
    sb.writeln('f $base ${base + 1} ${base + 2}');
    sb.writeln('f $base ${base + 2} ${base + 1}');
  }

  const mtl = '''
newmtl SilverHull
Kd 0.88 0.91 0.96
newmtl GoldNose
Kd 0.96 0.68 0.14
newmtl RubyTrim
Kd 0.94 0.27 0.36
newmtl NozzleDark
Kd 0.22 0.27 0.36
''';
  return (sb.toString(), mtl);
}

const String mainQudsSource = r'''
use quds:ui as ui
use quds:math as math

_build2dShapes(mode: String) -> List:
  if mode == "rose":
    pts = []
    for i in 0..120:
      t = (i / 120.0) * 6.2831853
      r = 3.6 * math.cos(3.0 * t)
      pts.add([r * math.cos(t), r * math.sin(t)])
    return [
      ui.drawPolyline(points: pts, color: "#F472B6", strokeWidth: 2.8, smooth: true, glow: true, label: "r = 3.6 cos(3θ)"),
      ui.drawCircle(cx: 0.0, cy: 0.0, radius: 0.22, color: "#FDE047", fill: "#FDE047")
    ]
  if mode == "shapes":
    bell = []
    for i in 0..64:
      x = -5.5 + i * (11.0 / 64.0)
      y = 3.4 * math.exp(-0.22 * x * x) - 1.2
      bell.add([x, y])
    return [
      ui.drawPolyline(points: bell, color: "#34D399", strokeWidth: 2.8, smooth: true, glow: true, fill: "#34D399", label: "Gaussian Bell"),
      ui.drawRect(x: -5.2, y: 3.3, width: 2.6, height: 1.4, radius: 10.0, color: "#38BDF8", fill: "#38BDF8", strokeWidth: 2.2),
      ui.drawCircle(cx: 3.8, cy: 2.5, radius: 0.95, color: "#F59E0B", fill: "#F59E0B", strokeWidth: 2.2),
      ui.drawText(x: -4.9, y: 2.45, text: "Smooth Rect", color: "#E2E8F0", size: 11.0)
    ]
  # Default: Damped Sine + Harmonic Wave
  pts1 = []
  pts2 = []
  for i in 0..72:
    x = -6.0 + i * (12.0 / 72.0)
    pts1.add([x, math.sin(x * 1.4) * math.exp(-0.045 * x * x) * 3.4])
    pts2.add([x, math.cos(x * 0.85) * 1.6])
  return [
    ui.drawPolyline(points: pts1, color: "#38BDF8", strokeWidth: 2.8, smooth: true, glow: true, fill: "#38BDF8", label: "Damped Sine"),
    ui.drawPolyline(points: pts2, color: "#F59E0B", strokeWidth: 2.2, smooth: true, label: "Harmonic Cos")
  ]

_build3dSurface(surf: String) -> List:
  steps = 26
  rows = []
  for r in 0..steps:
    y = -3.8 + (r / steps) * 7.6
    row = []
    for c in 0..steps:
      x = -3.8 + (c / steps) * 7.6
      var z = 0.0
      if surf == "saddle":
        z = (x * x - y * y) * 0.14
      else if surf == "waves":
        z = (math.sin(x * 1.3) + math.cos(y * 1.3)) * 0.85
      else:
        dist = math.sqrt(x * x + y * y)
        z = 2.6 * math.sin(dist * 1.55) / (0.65 + dist * 0.55)
      row.add([x, y, z])
    rows.add(row)
  return rows

render(st: Map) -> Map:
  tab = st["tab"] ?? "obj"
  modelKey = st["model"] ?? "torus"
  smoothObj = st["smoothObj"] ?? true
  wireObj = st["wireObj"] ?? false
  spinObj = st["spinObj"] ?? true
  mode2d = st["mode2d"] ?? "wave"
  surf3d = st["surf3d"] ?? "sinc"
  pal3d = st["pal3d"] ?? "plasma"
  wire3d = st["wire3d"] ?? false

  var modelPath = "assets/torus_gem.obj"
  var modelTitle = "جوهرة طوقية ثنائية المواد (torus_gem.obj + .mtl)"
  if modelKey == "crystal":
    modelPath = "assets/crystal_orb.obj"
    modelTitle = "كرة كريستالية منحوتة (crystal_orb.obj + .mtl)"
  else if modelKey == "rocket":
    modelPath = "assets/rocket_spire.obj"
    modelTitle = "صاروخ فضائي متعدد المواد (rocket_spire.obj + .mtl)"

  tabsRow = ui.row(
    gap: 8,
    children: [
      ui.button(label: "نماذج .obj", primary: tab == "obj", onTap: "tab_obj"),
      ui.button(label: "دوال 2D", primary: tab == "2d", onTap: "tab_2d"),
      ui.button(label: "أسطح 3D", primary: tab == "3d", onTap: "tab_3d")
    ]
  )

  var content = ui.column(gap: 10, children: [])
  if tab == "obj":
    content = ui.column(
      gap: 10,
      children: [
        ui.row(
          gap: 8,
          children: [
            ui.button(label: "طوق ثنائي اللون", primary: modelKey == "torus", onTap: "model_torus"),
            ui.button(label: "كرة كريستال", primary: modelKey == "crystal", onTap: "model_crystal"),
            ui.button(label: "صاروخ 3D", primary: modelKey == "rocket", onTap: "model_rocket")
          ]
        ),
        ui.viewport3d(
          key: "obj_viewer_" + modelKey,
          height: 360,
          bg: "#070D1A",
          yaw: 0.62,
          pitch: 0.44,
          zoom: 1.15,
          wireframe: wireObj,
          showAxes: false,
          showBox: false,
          autoSpin: spinObj,
          smooth: smoothObj,
          models: [
            ui.model3d(path: modelPath, scale: 1.35, smooth: smoothObj, color: "#38BDF8", label: modelTitle)
          ]
        ),
        ui.card(
          title: modelTitle,
          subtitle: "اسحب للتدوير 360° • قرّب للتكبير • يدعم vn + vt + .mtl تلقائياً",
          body: ui.row(
            gap: 8,
            children: [
              ui.button(label: if smoothObj: "تظليل Gouraud ناعم ✓" else: "تظليل مسطّح", primary: smoothObj, onTap: "toggle_smooth_obj"),
              ui.button(label: if wireObj: "الشبكة: مفعّلة" else: "الشبكة: مخفية", primary: wireObj, onTap: "toggle_wire_obj"),
              ui.button(label: if spinObj: "دوران: يعمل" else: "دوران: متوقف", primary: spinObj, onTap: "toggle_spin_obj")
            ]
          )
        )
      ]
    )
  else if tab == "2d":
    shapes = _build2dShapes(mode2d)
    content = ui.column(
      gap: 10,
      children: [
        ui.row(
          gap: 8,
          children: [
            ui.button(label: "موجة جيبية", primary: mode2d == "wave", onTap: "2d_wave"),
            ui.button(label: "وردة بارامترية", primary: mode2d == "rose", onTap: "2d_rose"),
            ui.button(label: "جرس غاوس وأشكال", primary: mode2d == "shapes", onTap: "2d_shapes")
          ]
        ),
        ui.canvas(
          key: "smooth_2d_" + mode2d,
          height: 360,
          bg: "#090F1E",
          xMin: -6.5,
          xMax: 6.5,
          yMin: -4.2,
          yMax: 4.2,
          showGrid: true,
          showAxes: true,
          interactive: true,
          shapes: shapes
        ),
        ui.banner(title: "منحنيات Centripetal Catmull-Rom فائقة النعومة مع Anti-Aliasing وتكبير تفاعلي", tone: "info")
      ]
    )
  else:
    rows = _build3dSurface(surf3d)
    content = ui.column(
      gap: 10,
      children: [
        ui.row(
          gap: 8,
          children: [
            ui.button(label: "موجة Sinc", primary: surf3d == "sinc", onTap: "3d_sinc"),
            ui.button(label: "سرج زائدي", primary: surf3d == "saddle", onTap: "3d_saddle"),
            ui.button(label: "تداخل موجي", primary: surf3d == "waves", onTap: "3d_waves")
          ]
        ),
        ui.viewport3d(
          key: "smooth_surf_" + surf3d + "_" + pal3d,
          height: 360,
          bg: "#070D1A",
          yaw: 0.72,
          pitch: 0.54,
          zoom: 1.05,
          wireframe: wire3d,
          showAxes: true,
          showBox: false,
          autoSpin: false,
          smooth: true,
          meshes: [
            ui.meshGrid(rows: rows, palette: pal3d, smooth: true, opacity: 0.96, label: "z = f(x, y)")
          ]
        ),
        ui.row(
          gap: 8,
          children: [
            ui.button(label: "Plasma", primary: pal3d == "plasma", onTap: "pal_plasma"),
            ui.button(label: "Ocean", primary: pal3d == "ocean", onTap: "pal_ocean"),
            ui.button(label: "Viridis", primary: pal3d == "viridis", onTap: "pal_viridis"),
            ui.button(label: if wire3d: "الشبكة ✓" else: "ناعم بالكامل", primary: not wire3d, onTap: "toggle_wire_3d")
          ]
        )
      ]
    )

  return ui.page(
    title: "مختبر 3D والرسوم الناعمة",
    theme: "dark",
    rtl: true,
    scroll: true,
    bg: "#060B16",
    body: ui.column(
      padding: 14,
      gap: 12,
      children: [
        ui.banner(title: "عارض نماذج Wavefront .obj + .mtl ومنحنيات وأسطح رياضية ناعمة بـ GPU Gouraud", tone: "accent"),
        tabsRow,
        content
      ]
    )
  )

onAction(action: String, st: Map, payload: Map) -> Map:
  if action == "tab_obj":
    st["tab"] = "obj"
  else if action == "tab_2d":
    st["tab"] = "2d"
  else if action == "tab_3d":
    st["tab"] = "3d"
  else if action == "model_torus":
    st["model"] = "torus"
  else if action == "model_crystal":
    st["model"] = "crystal"
  else if action == "model_rocket":
    st["model"] = "rocket"
  else if action == "toggle_smooth_obj":
    cur = st["smoothObj"] ?? true
    st["smoothObj"] = not cur
  else if action == "toggle_wire_obj":
    cur = st["wireObj"] ?? false
    st["wireObj"] = not cur
  else if action == "toggle_spin_obj":
    cur = st["spinObj"] ?? true
    st["spinObj"] = not cur
  else if action == "2d_wave":
    st["mode2d"] = "wave"
  else if action == "2d_rose":
    st["mode2d"] = "rose"
  else if action == "2d_shapes":
    st["mode2d"] = "shapes"
  else if action == "3d_sinc":
    st["surf3d"] = "sinc"
  else if action == "3d_saddle":
    st["surf3d"] = "saddle"
  else if action == "3d_waves":
    st["surf3d"] = "waves"
  else if action == "pal_plasma":
    st["pal3d"] = "plasma"
  else if action == "pal_ocean":
    st["pal3d"] = "ocean"
  else if action == "pal_viridis":
    st["pal3d"] = "viridis"
  else if action == "toggle_wire_3d":
    cur = st["wire3d"] ?? false
    st["wire3d"] = not cur
  return st
''';

Future<void> main(List<String> args) async {
  final outPath = args.isNotEmpty
      ? args.first
      : '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13/scratch/quds_3d_obj_lab.qapp';
  final iconPath =
      '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13/scratch/quds_3d_obj_lab_icon.png';
  final iconBytes = File(iconPath).readAsBytesSync();

  final (torusObj, torusMtl) = buildTorusObj();
  final (crystalObj, crystalMtl) = buildCrystalSphereObj();
  final (rocketObj, rocketMtl) = buildRocketObj();

  final manifest = QudsAppManifest(
    id: 'quds_3d_obj_lab',
    name: 'Quds 3D OBJ & Smooth Math Lab',
    nameAr: 'مختبر 3D والرسوم الناعمة',
    version: '1.0.0',
    author: 'Quds Team',
    description:
        'Interactive Wavefront .obj + .mtl 3D model viewer & smooth 2D/3D GPU Gouraud math lab.',
    descriptionAr:
        'عارض تفاعلي لنماذج Wavefront .obj + .mtl ثلاثية الأبعاد مع رسوم ودوال وأسطح رياضية فائقة النعومة.',
    category: 'app',
    tags: const ['3D', 'OBJ', 'رياضيات', 'رسوم'],
    accentColor: '#38BDF8',
    entryPoint: 'main.quds',
    hostType: QudsRuntimeType.ui,
    profile: 'ui',
    iconPath: 'assets/icon.png',
  );

  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': mainQudsSource},
    iconPng: iconBytes,
    assets: {
      'assets/torus_gem.obj': Uint8List.fromList(utf8.encode(torusObj)),
      'assets/torus_gem.mtl': Uint8List.fromList(utf8.encode(torusMtl)),
      'assets/crystal_orb.obj': Uint8List.fromList(utf8.encode(crystalObj)),
      'assets/crystal_orb.mtl': Uint8List.fromList(utf8.encode(crystalMtl)),
      'assets/rocket_spire.obj': Uint8List.fromList(utf8.encode(rocketObj)),
      'assets/rocket_spire.mtl': Uint8List.fromList(utf8.encode(rocketMtl)),
    },
  );

  final kp = generateEd25519KeyPair();
  final bytes = QappCodec.encode(pkg, signingSeed: kp.seed);

  // Decode & live-execute all 3 tabs to guarantee ZERO runtime errors!
  final decoded = QappCodec.decode(bytes);
  if (!decoded.signatureVerified) {
    throw StateError('Signature verification failed!');
  }
  final ws = decoded.package.toWorkspace();
  final runner = await QappIsolatedRunner.spawn(
    workspace: ws,
    workDirPath: Directory.systemTemp.path,
    initialState: const <String, Object?>{},
  );
  try {
    final rObj = await runner.render(const {'tab': 'obj'});
    if (!rObj.ok || rObj.uiTree == null) {
      throw StateError('OBJ tab failed: ${rObj.error}');
    }
    final objJson = jsonEncode(rObj.uiTree);
    if (!objJson.contains('SapphireBand') || !objJson.contains('GoldBand')) {
      throw StateError('OBJ/MTL auto-loading did not inject companion .mtl!');
    }

    final rRocket = await runner.dispatchAction(
      'model_rocket',
      const {'tab': 'obj'},
      const {},
    );
    if (!rRocket.ok ||
        !jsonEncode(rRocket.uiTree).contains('GoldNose')) {
      throw StateError('Rocket OBJ/MTL switch failed: ${rRocket.error}');
    }

    final r2d = await runner.render(const {'tab': '2d', 'mode2d': 'rose'});
    if (!r2d.ok || r2d.uiTree == null) {
      throw StateError('2D tab failed: ${r2d.error}');
    }

    final r3d = await runner.render(const {'tab': '3d', 'surf3d': 'sinc'});
    if (!r3d.ok || r3d.uiTree == null) {
      throw StateError('3D surface tab failed: ${r3d.error}');
    }
  } finally {
    await runner.terminate(reason: 'verify_done');
  }

  File(outPath)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(bytes);
  print(
    'SUCCESS: Built, signed, & verified $outPath (${bytes.length} bytes, '
    '3 OBJ+MTL models, all 3 tabs executed cleanly!)',
  );
}
