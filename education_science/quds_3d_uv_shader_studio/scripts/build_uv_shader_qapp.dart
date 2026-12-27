import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

const String _uvStudioMainQuds = r'''
# ستوديو مجسمات .obj وخامات quds:shader (GPU UV Texture Mapping) — Quds v2.1
use quds:ui as ui
use quds:shader as shader
use quds:math as math

_ensure(st: Map) -> Map:
  if st["ready"] == true:
    return st
  st["ready"] = true
  st["model"] = "torus"
  st["tex"] = "marble"
  st["autoSpin"] = true
  st["wire"] = false
  st["smooth"] = true
  st["phase"] = 0
  st["changes"] = 0
  st["statusTone"] = "info"
  st["statusTitle"] = "ستوديو الإكساء بالخامات (GPU UV Mapping)"
  st["statusMsg"] = "اسحب بإصبعك لتدوير المجسّم 360° وجرّب تبديل المجسّم والخامة أدناه."
  return st

_buildTorusObj() -> String:
  var lines: List = []
  var segU = 18
  var segV = 12
  var R = 1.05
  var r = 0.42
  var pi2 = 6.28318530718
  var i = 0
  while i <= segU:
    u = i / segU
    theta = u * pi2
    ct = math.cos(theta)
    st = math.sin(theta)
    var j = 0
    while j <= segV:
      v = j / segV
      phi = v * pi2
      cp = math.cos(phi)
      sp = math.sin(phi)
      x = (R + r * cp) * ct
      y = r * sp
      z = (R + r * cp) * st
      lines.add("v {x} {y} {z}")
      lines.add("vt {u * 2.0} {v * 2.0}")
      j += 1
    i += 1
  stride = segV + 1
  var fi = 0
  while fi < segU:
    var fj = 0
    while fj < segV:
      a = fi * stride + fj + 1
      b = (fi + 1) * stride + fj + 1
      c = (fi + 1) * stride + (fj + 1) + 1
      d = fi * stride + (fj + 1) + 1
      lines.add("f {a}/{a} {b}/{b} {c}/{c}")
      lines.add("f {a}/{a} {c}/{c} {d}/{d}")
      fj += 1
    fi += 1
  return lines.join("\n")

_buildVaseObj() -> String:
  var lines: List = []
  var rings = 14
  var slices = 18
  var pi2 = 6.28318530718
  var i = 0
  while i <= rings:
    v = i / rings
    y = -1.15 + v * 2.3
    rad = 0.42 + 0.52 * math.sin(v * 3.14159265) + 0.18 * math.cos(v * 6.2831853)
    var j = 0
    while j <= slices:
      u = j / slices
      ang = u * pi2
      x = rad * math.cos(ang)
      z = rad * math.sin(ang)
      lines.add("v {x} {y} {z}")
      lines.add("vt {u * 2.0} {v}")
      j += 1
    i += 1
  stride = slices + 1
  var ri = 0
  while ri < rings:
    var sj = 0
    while sj < slices:
      a = ri * stride + sj + 1
      b = (ri + 1) * stride + sj + 1
      c = (ri + 1) * stride + (sj + 1) + 1
      d = ri * stride + (sj + 1) + 1
      lines.add("f {a}/{a} {b}/{b} {c}/{c}")
      lines.add("f {a}/{a} {c}/{c} {d}/{d}")
      sj += 1
    ri += 1
  return lines.join("\n")

_buildGemObj() -> String:
  var lines: List = []
  var sides = 10
  var pi2 = 6.28318530718
  # 1: top apex, 2: bottom apex
  lines.add("v 0 1.25 0")
  lines.add("vt 0.5 1.0")
  lines.add("v 0 -1.25 0")
  lines.add("vt 0.5 0.0")
  # upper crown ring (3..sides+3) and lower girdle ring
  var j = 0
  while j <= sides:
    u = j / sides
    ang = u * pi2
    lines.add("v {0.72 * math.cos(ang)} 0.48 {0.72 * math.sin(ang)}")
    lines.add("vt {u * 2.0} 0.72")
    j += 1
  var k = 0
  while k <= sides:
    u = k / sides
    ang = u * pi2
    lines.add("v {1.05 * math.cos(ang)} -0.05 {1.05 * math.sin(ang)}")
    lines.add("vt {u * 2.0} 0.45")
    k += 1
  crownStart = 3
  girdleStart = 3 + sides + 1
  var s = 0
  while s < sides:
    c1 = crownStart + s
    c2 = crownStart + s + 1
    g1 = girdleStart + s
    g2 = girdleStart + s + 1
    lines.add("f 1/1 {c1}/{c1} {c2}/{c2}")
    lines.add("f {c1}/{c1} {g1}/{g1} {g2}/{g2}")
    lines.add("f {c1}/{c1} {g2}/{g2} {c2}/{c2}")
    lines.add("f 2/2 {g2}/{g2} {g1}/{g1}")
    s += 1
  return lines.join("\n")

_buildRippleGrid(phase: int) -> List:
  var rows: List = []
  var n = 15
  var ph = phase * 0.7
  var r = 0
  while r < n:
    x = -2.8 + (5.6 * r) / (n - 1)
    var row: List = []
    var c = 0
    while c < n:
      y = -2.8 + (5.6 * c) / (n - 1)
      dist = math.sqrt(x * x + y * y)
      z = math.sin(dist * 1.9 - ph) * 0.85 + math.cos(x * 0.8) * 0.25
      row.add([x, y, z])
      c += 1
    rows.add(row)
    r += 1
  return rows

_generateTexture(texName: String, phase: int) -> dynamic:
  if texName == "custom":
    ph = phase * 0.8
    kernel = (u, v, t) -> :
      w1 = math.sin(u * 18.0 + ph) * math.cos(v * 18.0 - ph)
      w2 = math.sin((u + v) * 22.0 + ph)
      gold = w1 * 0.5 + 0.5
      teal = w2 * 0.5 + 0.5
      return [0.14 + 0.82 * gold, 0.42 + 0.48 * teal, 0.28 + 0.65 * (1.0 - gold), 1.0]
    return shader.render(64, 64, kernel)
  return shader.preset(texName, width: 80, height: 80)

_modelLabel(m: String) -> String:
  if m == "torus":
    return "حلقة Torus (.obj)"
  if m == "vase":
    return "مزهرية Vase (.obj)"
  if m == "gem":
    return "جوهرة Gem (.obj)"
  return "سطح موجي (meshGrid)"

_texLabel(tx: String) -> String:
  if tx == "marble":
    return "رخام Marble"
  if tx == "wood":
    return "خشب Wood"
  if tx == "ocean":
    return "محيط Ocean"
  if tx == "plasma":
    return "بلازما Plasma"
  if tx == "checker":
    return "شبكة UV Checker"
  return "شادر قدس مخصص"

render(st: Map) -> Map:
  _ensure(st)
  modelName = "{st["model"] ?? "torus"}"
  texName = "{st["tex"] ?? "marble"}"
  autoSpin = st["autoSpin"] == true
  wire = st["wire"] == true
  smooth = st["smooth"] != false
  phase = st["phase"] ?? 0
  changes = st["changes"] ?? 0
  tone = "{st["statusTone"] ?? "info"}"
  sTitle = "{st["statusTitle"] ?? ""}"
  sMsg = "{st["statusMsg"] ?? ""}"

  texObj = _generateTexture(texName, phase)
  texUri = texObj.toDataUri()

  var models: List = []
  var meshes: List = []
  if modelName == "grid":
    meshes.add(ui.meshGrid(_buildRippleGrid(phase), texture: texObj, opacity: 0.96, smooth: smooth))
  else:
    objStr = if modelName == "torus": _buildTorusObj() else if modelName == "vase": _buildVaseObj() else: _buildGemObj()
    models.add(ui.model3d(obj: objStr, texture: texObj, scale: 1.45, smooth: smooth))

  return ui.page(
    title: "ستوديو خامات 3D UV · قدس v2.1",
    theme: "light",
    rtl: true,
    scroll: true,
    body: ui.column(
      gap: 12.0,
      padding: 14.0,
      children: [
        ui.banner(title: sTitle, subtitle: sMsg, tone: tone),
        ui.viewport3d(
          height: 330.0,
          smooth: smooth,
          wireframe: wire,
          autoSpin: autoSpin,
          showAxes: true,
          showBox: false,
          models: models,
          meshes: meshes
        ),
        ui.card(
          title: "1. اختيار المجسّم ثلاثي الأبعاد (.obj / meshGrid)",
          subtitle: "المجسّم النشط: {_modelLabel(modelName)} · تغييرات الجلسة: {changes}",
          body: ui.row(
            gap: 8.0,
            wrap: true,
            children: [
              ui.button(label: "حلقة Torus", icon: "cube", primary: modelName == "torus", onTap: "model:torus"),
              ui.button(label: "مزهرية Vase", icon: "layers", primary: modelName == "vase", onTap: "model:vase"),
              ui.button(label: "جوهرة Gem", icon: "diamond", primary: modelName == "gem", onTap: "model:gem"),
              ui.button(label: "سطح موجي Grid", icon: "grid", primary: modelName == "grid", onTap: "model:grid")
            ]
          )
        ),
        ui.card(
          title: "2. اختيار الخامة الحقيقية (quds:shader → GPU ImageShader)",
          subtitle: "الخامة النشطة: {_texLabel(texName)}",
          body: ui.column(
            gap: 10.0,
            children: [
              ui.row(
                gap: 8.0,
                wrap: true,
                children: [
                  ui.button(label: "رخام Marble", primary: texName == "marble", onTap: "tex:marble"),
                  ui.button(label: "خشب Wood", primary: texName == "wood", onTap: "tex:wood"),
                  ui.button(label: "محيط Ocean", primary: texName == "ocean", onTap: "tex:ocean"),
                  ui.button(label: "بلازما Plasma", primary: texName == "plasma", onTap: "tex:plasma"),
                  ui.button(label: "شبكة UV", primary: texName == "checker", onTap: "tex:checker"),
                  ui.button(label: "شادر قدس مخصص", icon: "auto_awesome", primary: texName == "custom", onTap: "tex:custom")
                ]
              ),
              ui.row(
                gap: 10.0,
                children: [
                  ui.image(src: texUri, width: 72.0, height: 72.0, radius: 12.0),
                  ui.expanded(
                    child: ui.column(
                      gap: 4.0,
                      children: [
                        ui.text("معاينة خريطة الخامة 2D (UV Map)", bold: true),
                        ui.text("تُكسى مباشرة على مثلثات المجسّم عبر ui.ImageShader مع إضاءة Gouraud ثلاثية الأبعاد.")
                      ]
                    )
                  )
                ]
              )
            ]
          )
        ),
        ui.card(
          title: "3. تحكم الإظهار والحركة (وجرّب زر v2.1 في الزاوية لحفظ/استعادة اللقطة!)",
          body: ui.row(
            gap: 8.0,
            wrap: true,
            children: [
              ui.button(label: if autoSpin: "إيقاف الدوران" else: "تشغيل الدوران", icon: if autoSpin: "pause" else: "play", outlined: true, onTap: "toggle:spin"),
              ui.button(label: if wire: "عرض مُكسى" else: "شبكة Wireframe", icon: "grid", outlined: true, onTap: "toggle:wire"),
              ui.button(label: if smooth: "تظليل مسطّح" else: "تظليل ناعم", icon: "tune", outlined: true, onTap: "toggle:smooth"),
              ui.button(label: "تحريك الطور (Phase +1)", icon: "bolt", primary: true, onTap: "step:phase")
            ]
          )
        )
      ]
    )
  )

onAction(action: String, st: Map, payload: Map) -> Map:
  _ensure(st)
  ch = (st["changes"] ?? 0) + 1
  st["changes"] = ch
  if action.startsWith("model:"):
    m = action.substring(6)
    st["model"] = m
    st["statusTone"] = "success"
    st["statusTitle"] = "✓ تم تحميل المجسّم بنجاح"
    st["statusMsg"] = "المجسّم النشط الآن: {_modelLabel(m)} مكسو بخامة {_texLabel("{st["tex"] ?? "marble"}")}"
  else if action.startsWith("tex:"):
    tx = action.substring(4)
    st["tex"] = tx
    st["statusTone"] = "success"
    st["statusTitle"] = "✓ تم تطبيق الخامة بالـ GPU"
    st["statusMsg"] = "تم إكساء {_modelLabel("{st["model"] ?? "torus"}")} بخامة {_texLabel(tx)} مع إضاءة ناعمة."
  else if action == "toggle:spin":
    st["autoSpin"] = not (st["autoSpin"] == true)
    st["statusTone"] = "info"
    st["statusTitle"] = "تم تحديث الدوران التلقائي"
    st["statusMsg"] = if st["autoSpin"] == true: "الدوران التلقائي 360° يعمل الآن." else: "تم إيقاف الدوران — حرّك المجسّم يدوياً باللمس."
  else if action == "toggle:wire":
    st["wire"] = not (st["wire"] == true)
    st["statusTone"] = "info"
    st["statusTitle"] = "تم تبديل وضع العرض"
    st["statusMsg"] = if st["wire"] == true: "وضع الشبكة الهندسية (Wireframe) مفعّل." else: "وضع الإكساء بالخامات (GPU Textured) مفعّل."
  else if action == "toggle:smooth":
    st["smooth"] = not (st["smooth"] != false)
    st["statusTone"] = "info"
    st["statusTitle"] = "تم تبديل التظليل"
    st["statusMsg"] = if st["smooth"] == true: "التظليل الناعم (Gouraud Smooth) مفعّل." else: "التظليل المسطّح (Flat Faceted) مفعّل."
  else if action == "step:phase":
    p = (st["phase"] ?? 0) + 1
    st["phase"] = p
    st["statusTone"] = "success"
    st["statusTitle"] = "✓ تم تحديث الطور (Phase = {p})"
    st["statusMsg"] = "تم إعادة توليد الشادر/الموجة للطور {p} — يمكنك حفظ هذه الحالة عبر زر v2.1!"
  return st
''';

Future<void> main() async {
  const scratchDir =
      '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13/scratch';
  const iconPath =
      '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13/quds_uv_shader_3d_icon_1796533561510.jpg';
  Directory(scratchDir).createSync(recursive: true);

  final ws = QudsWorkspace(
    name: 'quds_3d_uv_shader_studio',
    entryPoint: 'main.quds',
    files: {'main.quds': _uvStudioMainQuds},
  );

  // Live-verify inside QappIsolatedRunner (render + EVERY model + EVERY texture + checkpoint!)
  final tmpWorkDir = Directory('$scratchDir/verify_uv_studio')
    ..createSync(recursive: true);
  final runner = await QappIsolatedRunner.spawn(
    workspace: ws,
    workDirPath: tmpWorkDir.path,
    initialState: {'ar': true},
  );
  try {
    var st = Map<String, Object?>.from(runner.lastKnownState);
    final r0 = await runner.render(st);
    if (!r0.ok || r0.uiTree == null) {
      throw StateError('Initial render failed: ${r0.error}');
    }
    print('✅ Initial render OK');

    for (final act in [
      'model:vase',
      'tex:wood',
      'model:gem',
      'tex:ocean',
      'tex:plasma',
      'tex:checker',
      'tex:custom',
      'model:grid',
      'step:phase',
      'toggle:wire',
      'toggle:wire',
      'toggle:spin',
    ]) {
      final resp = await runner.dispatchAction(act, st, const {});
      if (!resp.ok || resp.uiTree == null) {
        throw StateError('Action "$act" failed: ${resp.error}');
      }
      st = resp.state ?? st;
      print('✅ Action "$act" OK (changes=${st['changes']})');
    }

    // Also verify v2.1 Save Checkpoint, mutate, Restore Checkpoint, and Audit/Leases!
    final ckSave = await runner.saveCheckpoint(st, label: 'verify');
    if (!ckSave.ok) throw StateError('saveCheckpoint failed: ${ckSave.error}');
    print('✅ saveCheckpoint OK (${ckSave.extra['bytes']} bytes)');

    final rMut = await runner.dispatchAction('model:torus', st, const {});
    st = rMut.state ?? st;
    final ckRest = await runner.restoreCheckpoint();
    if (!ckRest.ok) throw StateError('restoreCheckpoint failed: ${ckRest.error}');
    if (ckRest.state?['model'] != 'grid') {
      throw StateError('Expected restored model=grid, got ${ckRest.state?['model']}');
    }
    print('✅ restoreCheckpoint OK (restored model=${ckRest.state?['model']})');

    final leaseRes = await runner.grantCapabilityLease('net.http', ttlSeconds: 300);
    if (!leaseRes.ok) throw StateError('grantLease failed: ${leaseRes.error}');
    final snapRes = await runner.fetchAuditSnapshot();
    final leases = snapRes.extra['activeLeases'] as List?;
    if (leases == null || leases.isEmpty) {
      throw StateError('Expected 1 active lease after grant');
    }
    await runner.revokeCapabilityLease(all: true);
    print('✅ grantLease + fetchAuditSnapshot + revokeAll OK');
  } finally {
    await runner.terminate(reason: 'verify_done');
  }

  // Package as signed .qapp with embedded icon!
  final iconBytes = File(iconPath).readAsBytesSync();
  final manifest = QudsAppManifest(
    id: 'quds.showcase.uv_shader_3d_studio',
    name: 'Quds 3D UV Shader Studio',
    nameAr: 'ستوديو مجسمات .obj وخامات Shader',
    version: '1.0.0',
    description:
        'Interactive GPU UV Texture Mapping studio for Wavefront .obj models (Torus, Vase, Gem) and 3D meshGrid surfaces using real quds:shader textures.',
    descriptionAr:
        'ستوديو تفاعلي لإكساء مجسمات .obj ثلاثية الأبعاد (حلقة، مزهرية، جوهرة) والسطوح الموجية بخامات quds:shader الحقيقية عبر الـ GPU.',
    entryPoint: 'main.quds',
    hostType: QudsRuntimeType.ui,
    profile: 'standard',
    category: 'graphics',
    accentColor: '#06B6D4',
    tags: const ['3d', 'obj', 'uv', 'shader', 'v2.1'],
    compatibility: const QudsRuntimeCompatibility(
      minRuntime: '1.2.0',
      maxRuntime: '<2.0.0',
      languageSpec: '1.2',
      bytecodeAbi: 1,
    ),
  );
  final signingSeed =
      Uint8List.fromList(List<int>.generate(32, (i) => (i * 19 + 7) & 0xFF));
  final bundle = QbcBundle.compileFromSources(
    entryPoint: 'main.quds',
    files: {'main.quds': _uvStudioMainQuds},
  );
  final pkg = QappPackage(
    manifest: manifest,
    bundle: bundle,
    iconPng: iconBytes,
  );
  final qappBytes = QappCodec.encode(pkg, signingSeed: signingSeed);
  final outPath = '$scratchDir/quds_3d_uv_shader_studio.qapp';
  File(outPath).writeAsBytesSync(qappBytes);
  print(
    '🎉 Built signed .qapp: $outPath (${(qappBytes.length / 1024).toStringAsFixed(1)} KB)',
  );
}
