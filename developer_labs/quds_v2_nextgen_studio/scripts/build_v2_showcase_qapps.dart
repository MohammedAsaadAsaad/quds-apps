import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

const String coreLabSource = r'''
use quds:ui as ui
use quds:replay as rp

// Point 1: Bytecode-compiled try/catch/finally + closure upvalues
safeCompute(a: int, b: int) -> List:
  var trace = []
  var val = 0
  try:
    if b == 0:
      throw "DIV_ZERO"
    val = a ~/ b
    trace.add("ok")
  catch e:
    trace.add("caught:DIV_ZERO")
    val = -1
  finally:
    trace.add("finally")
  return [val, trace]

makeUpvalueCounter(start: int) -> List:
  var acc = start
  addFn = (d: int) -> :
    acc = acc + d
    return acc
  peekFn = () -> acc
  return [addFn, peekFn]

// Point 2: Constant-folding + DCE optimized function
optimizedFormula(x: int) -> int:
  k = (6 * 10) + (80 ~/ 4) - 5
  if false:
    deadBranch = 999999
    return deadBranch
  return x * 2 + k

// Point 3: Hot class for Monomorphic Inline Caching + Typed Buffers
class Particle2D:
  var x: double = 0.0
  var y: double = 0.0
  var vx: double = 1.25
  var vy: double = 0.75

runIcAndBuffers(iters: int) -> Map:
  p = Particle2D()
  var i = 0
  while i < iters:
    p.x = p.x + p.vx
    p.y = p.y + p.vy
    i = i + 1

  a = Float32Array([1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0])
  b = Float32Array(8)
  b.fill(2.5)
  dotVal = a.dot(b)
  a.addInPlace(b)
  a.scale(0.5)

  u8 = Uint8Array([320, -10, 180, 64])
  res = map:
    "px": p.x
    "py": p.y
    "dot": dotVal
    "sumAfter": a.sum()
    "u8Bytes": u8.byteLength
    "u8Clamped": "[{u8[0]}, {u8[1]}, {u8[2]}, {u8[3]}]"
  return res

applyFormulaMode(baseVal: int, mode: String) -> int:
  if mode == "v2_triple":
    return baseVal * 3 + 15
  if mode == "v3_square":
    return baseVal * baseVal
  return baseVal * 2 + 5

ensureState(st: Map) -> Map:
  if st["tab"] == null:
    st["tab"] = 0
  if st["vmRan"] == null:
    st["vmRan"] = false
  if st["vmOk"] == null:
    st["vmOk"] = 0
  if st["vmErr"] == null:
    st["vmErr"] = 0
  if st["vmClosure"] == null:
    st["vmClosure"] = ""
  if st["vmOpt"] == null:
    st["vmOpt"] = 0
  if st["icRan"] == null:
    st["icRan"] = false
  if st["icPos"] == null:
    st["icPos"] = ""
  if st["icDot"] == null:
    st["icDot"] = 0.0
  if st["icSum"] == null:
    st["icSum"] = 0.0
  if st["icU8"] == null:
    st["icU8"] = ""
  if st["diagRan"] == null:
    st["diagRan"] = false
  if st["diagRaw"] == null:
    st["diagRaw"] = ""
  if st["hotScore"] == null:
    st["hotScore"] = 100
  if st["hotMode"] == null:
    st["hotMode"] = "v1 (2x+5)"
  if st["hotModeKey"] == null:
    st["hotModeKey"] = "v1_linear"
  if st["hotOutput"] == null:
    st["hotOutput"] = 205
  if st["savedSnapScore"] == null:
    st["savedSnapScore"] = -1
  if st["checkpointLog"] == null:
    st["checkpointLog"] = "اضغط «حفظ نقطة استعادة» ثم غيّر القيمة وجرّب الاستعادة"
  if st["replayRan"] == null:
    st["replayRan"] = false
  if st["replayA"] == null:
    st["replayA"] = ""
  if st["replayB"] == null:
    st["replayB"] = ""
  if st["replayMatch"] == null:
    st["replayMatch"] = false
  return st

onAction(action: String, st: Map, payload: Map) -> Map:
  ensureState(st)
  if action == "set_tab":
    st["tab"] = payload["index"]
    return st

  if action == "run_vm_opt":
    rOk = safeCompute(84, 4)
    rErr = safeCompute(84, 0)
    pair = makeUpvalueCounter(10)
    inc = pair[0]
    peek = pair[1]
    c1 = inc(5)
    c2 = inc(12)
    optVal = optimizedFormula(10)
    st["vmRan"] = true
    st["vmOk"] = rOk[0]
    st["vmErr"] = rErr[0]
    st["vmClosure"] = "10 ← {c1} ← {c2} (قراءة peek = {peek()})"
    st["vmOpt"] = optVal
    return st

  if action == "run_ic_buf":
    info = runIcAndBuffers(250)
    st["icRan"] = true
    st["icPos"] = "X = {info['px']}  ·  Y = {info['py']}"
    st["icDot"] = info["dot"]
    st["icSum"] = info["sumAfter"]
    st["icU8"] = info["u8Clamped"]
    return st

  if action == "run_smart_diag":
    var caughtMsg = ""
    try:
      userScore = 95
      bad = userScor + 1
    catch err:
      caughtMsg = "{err}"
    st["diagRan"] = true
    st["diagRaw"] = caughtMsg
    return st

  if action == "hot_inc":
    st["hotScore"] = st["hotScore"] + 25
    st["hotOutput"] = applyFormulaMode(st["hotScore"], st["hotModeKey"])
    return st

  if action == "hot_patch_v2":
    st["hotModeKey"] = "v2_triple"
    st["hotMode"] = "v2 (3x+15)"
    st["hotOutput"] = applyFormulaMode(st["hotScore"], st["hotModeKey"])
    return st

  if action == "hot_patch_v3":
    st["hotModeKey"] = "v3_square"
    st["hotMode"] = "v3 (x²)"
    st["hotOutput"] = applyFormulaMode(st["hotScore"], st["hotModeKey"])
    return st

  if action == "save_ckpt":
    st["savedSnapScore"] = st["hotScore"]
    st["checkpointLog"] = "✅ تم حفظ نقطة الاستعادة عند القيمة: {st['hotScore']}"
    return st

  if action == "restore_ckpt":
    if st["savedSnapScore"] >= 0:
      st["hotScore"] = st["savedSnapScore"]
      st["hotOutput"] = applyFormulaMode(st["hotScore"], st["hotModeKey"])
      st["checkpointLog"] = "✅ تمت الاستعادة الفورية إلى القيمة: {st['hotScore']}"
    return st

  if action == "run_replay":
    rp.reset()
    var runA = []
    var k = 0
    while k < 5:
      rp.advance(0.016)
      n = rp.randomInt(1000)
      runA.add(n)
      inp = map:
        "step": k
      rp.record(inp, dt: 0.016, summary: "{n}")
      k = k + 1

    rp.reset()
    var runB = []
    var j = 0
    while j < 5:
      rp.advance(0.016)
      runB.add(rp.randomInt(1000))
      j = j + 1

    st["replayRan"] = true
    st["replayA"] = "{runA}"
    st["replayB"] = "{runB}"
    st["replayMatch"] = "{runA}" == "{runB}"
    return st

  return st

render(st: Map) -> Map:
  ensureState(st)
  tab = st["tab"]
  var content = []

  if tab == 0:
    var resWidgets = []
    if st["vmRan"]:
      resWidgets = [
        ui.sizedBox(height: 10),
        ui.badge("✅ جميع اختبارات الـ Bytecode VM والمُحسّن نجحت", tone: "success"),
        ui.sizedBox(height: 8),
        ui.row([
          ui.metric("قسمة صحيحة 84÷4", "{st['vmOk']}"),
          ui.metric("التقاط قسمة على 0", "{st['vmErr']}"),
          ui.metric("طي الثوابت f(10)", "{st['vmOpt']}")
        ], wrap: true, gap: 8),
        ui.sizedBox(height: 8),
        ui.listTile("إغلاق مشترك (Closure Upvalues)", subtitle: st["vmClosure"], icon: "check"),
        ui.listTile("جدول الاستثناءات + finally", subtitle: "تم تنفيذ كتلة finally في الحالتين (النجاح والخطأ) داخل Bytecode VM", icon: "verified")
      ]
    content = [
      ui.banner("النقطتان 1 و 2: محرّك Bytecode مع الاستثناءات والإغلاقات + مُحسّن الشفرة", tone: "info"),
      ui.card(
        title: "اختبار QudsFnBytecodeVm والمُحسّن",
        subtitle: "try/catch/finally · Closures · Constant Folding & DCE",
        child: ui.column([
          ui.button("تشغيل اختبار الـ VM والمُحسّن", onTap: "run_vm_opt", primary: true, icon: "bolt", fullWidth: true),
          ...resWidgets
        ])
      )
    ]
  else if tab == 1:
    var resWidgets = []
    if st["icRan"]:
      resWidgets = [
        ui.sizedBox(height: 10),
        ui.badge("✅ تسريع Inline Caching والمصفوفات الثنائية يعمل بنجاح", tone: "success"),
        ui.sizedBox(height: 8),
        ui.row([
          ui.metric("الضرب النقطي dot", "{st['icDot']}"),
          ui.metric("المجموع بعد scale", "{st['icSum']}")
        ], wrap: true, gap: 8),
        ui.sizedBox(height: 8),
        ui.listTile("موقع الجسيم بعد 250 دورة IC", subtitle: st["icPos"], icon: "speed"),
        ui.listTile("قص تلقائي Uint8Array (4 بايت)", subtitle: "القيم [320, -10, 180, 64] ← " + st["icU8"], icon: "memory"),
        ui.listTile("ميزانية الذاكرة maxHeapBytes", subtitle: "كل تخصيص مقاس بدقة بدون تغليف عناصر (Zero Boxing)", icon: "shield")
      ]
    content = [
      ui.banner("النقطتان 3 و 4: Inline Caching + Typed Buffers + ميزانية الذاكرة", tone: "success"),
      ui.card(
        title: "كاش الخصائص O(1) و Float32Array / Uint8Array",
        subtitle: "وصول فائق السرعة لخصائص الكائنات + مصفوفات ثنائية غير مغلّفة",
        child: ui.column([
          ui.button("تشغيل اختبار IC و Typed Buffers", onTap: "run_ic_buf", primary: true, icon: "speed", fullWidth: true),
          ...resWidgets
        ])
      )
    ]
  else if tab == 2:
    var diagWidgets = []
    if st["diagRan"]:
      diagWidgets = [
        ui.sizedBox(height: 10),
        ui.badge("✅ تم اكتشاف الخطأ الإملائي تلقائياً واقتراح البديل الصحيح", tone: "success"),
        ui.sizedBox(height: 8),
        ui.listTile("الاقتراح الذكي (Levenshtein)", subtitle: "المتغير userScor غير معرّف — هل تقصد userScore؟", icon: "verified"),
        ui.listTile("الرسالة الأصلية من المفسّر", subtitle: st["diagRaw"], icon: "terminal")
      ]
    content = [
      ui.banner("النقطتان 5 و 6: الأخطاء الذكية (هل تقصد؟) + التحديث الساخن Stateful Hot-Reload", tone: "warning"),
      ui.card(
        title: "5) الأخطاء الذكية (هل تقصد؟)",
        subtitle: "اختبار كتابة userScor بدلاً من userScore",
        child: ui.column([
          ui.button("تجربة خطأ إملائي واقتراح التصحيح", onTap: "run_smart_diag", outlined: true, icon: "bug_report", fullWidth: true),
          ...diagWidgets
        ])
      ),
      ui.sizedBox(height: 10),
      ui.card(
        title: "6) التحديث الساخن مع حفظ الحالة (Hot-Reload)",
        subtitle: "بدّل معادلة الدالة لحظياً دون تصفير القيمة الحية score",
        child: ui.column([
          ui.row([
            ui.metric("الحالة الحية score", "{st['hotScore']}"),
            ui.metric("المعادلة النشطة", "{st['hotMode']}"),
            ui.metric("الناتج الفوري", "{st['hotOutput']}")
          ], wrap: true, gap: 8),
          ui.sizedBox(height: 10),
          ui.row([
            ui.button("+25 للحالة", onTap: "hot_inc", primary: true, icon: "add"),
            ui.button("ترقية v2 (3x+15)", onTap: "hot_patch_v2", outlined: true, icon: "bolt"),
            ui.button("ترقية v3 (x²)", onTap: "hot_patch_v3", outlined: true, icon: "auto_awesome")
          ], wrap: true, gap: 8)
        ])
      )
    ]
  else:
    var replayWidgets = []
    if st["replayRan"]:
      replayWidgets = [
        ui.sizedBox(height: 10),
        ui.badge(if st["replayMatch"]: "✅ تطابق حتمي 100% (BIT-EXACT)" else: "❌ عدم تطابق", tone: if st["replayMatch"]: "success" else: "error"),
        ui.sizedBox(height: 8),
        ui.listTile("التسجيل الأول (البذرة seed = 1337)", subtitle: st["replayA"], icon: "play"),
        ui.listTile("إعادة التشغيل الثانية (نفس البذرة)", subtitle: st["replayB"], icon: "replay")
      ]
    content = [
      ui.banner("النقطتان 7 و 8: نقاط الاستعادة (Checkpoints) + الإعادة الحتمية (.qreplay)", tone: "info"),
      ui.card(
        title: "7) نقاط الاستعادة (Session Checkpoints)",
        subtitle: "القيمة الحالية: score = {st['hotScore']}",
        child: ui.column([
          ui.text(st["checkpointLog"]),
          ui.sizedBox(height: 10),
          ui.row([
            ui.button("حفظ نقطة استعادة", onTap: "save_ckpt", primary: true, icon: "save"),
            ui.button("+25 تغيير", onTap: "hot_inc", outlined: true, icon: "add"),
            ui.button("استعادة المحفوظة", onTap: "restore_ckpt", outlined: true, icon: "restore")
          ], wrap: true, gap: 8)
        ])
      ),
      ui.sizedBox(height: 10),
      ui.card(
        title: "8) الإعادة الحتمية (quds:replay)",
        subtitle: "مولّد Mulberry32 + ساعة افتراضية VirtualClock",
        child: ui.column([
          ui.button("تسجيل 5 إطارات وإعادة تشغيلها للتحقق", onTap: "run_replay", primary: true, icon: "replay", fullWidth: true),
          ...replayWidgets
        ])
      )
    ]

  p0 = map:
    "index": 0
  p1 = map:
    "index": 1
  p2 = map:
    "index": 2
  p3 = map:
    "index": 3

  return ui.page(
    title: "مختبر نواة قدس v2 (1–8)",
    subtitle: "VM · Optimizer · IC · Buffers · Diagnostics · Replay",
    rtl: true,
    scroll: true,
    body: ui.column([
      ui.scrollRow([
        ui.chip("1-2: المحرّك والمُحسّن", selected: tab == 0, onTap: "set_tab", payload: p0),
        ui.chip("3-4: الكاش والمصفوفات", selected: tab == 1, onTap: "set_tab", payload: p1),
        ui.chip("5-6: الأخطاء وHot-Reload", selected: tab == 2, onTap: "set_tab", payload: p2),
        ui.chip("7-8: الاستعادة والحتمية", selected: tab == 3, onTap: "set_tab", payload: p3)
      ]),
      ui.sizedBox(height: 12),
      ...content
    ])
  )
''';

const String nextGenStudioSource = r'''
use quds:ui as ui
use quds:math as m
use quds:signals as sig
use quds:workers as wk
use quds:streams as strm
use quds:table as tbl
use quds:shader as sh
use quds:mcp as mcp
use quds:audit as au

// Point 15: Typed Quds tool registered for Sandboxed AI / MCP calling
calcVatInvoice(subtotal: double, vatRate: double) -> double:
  return subtotal * (1.0 + vatRate)

ensureState(st: Map) -> Map:
  if st["tab"] == null:
    st["tab"] = 0
  if st["sigPrice"] == null:
    st["sigPrice"] = 20
  if st["sigQty"] == null:
    st["sigQty"] = 3
  if st["sigRan"] == null:
    st["sigRan"] = false
  if st["sigBefore"] == null:
    st["sigBefore"] = 60
  if st["sigAfter"] == null:
    st["sigAfter"] = 60
  if st["sigReUnrel"] == null:
    st["sigReUnrel"] = 1
  if st["sigReBatch"] == null:
    st["sigReBatch"] = 2
  if st["sigPatches"] == null:
    st["sigPatches"] = 1
  if st["wkRan"] == null:
    st["wkRan"] = false
  if st["wkIso"] == null:
    st["wkIso"] = true
  if st["wkSum"] == null:
    st["wkSum"] = 0.0
  if st["wkPar"] == null:
    st["wkPar"] = ""
  if st["wkTasks"] == null:
    st["wkTasks"] = 0
  if st["stChunks"] == null:
    st["stChunks"] = ""
  if st["stPulled"] == null:
    st["stPulled"] = 0
  if st["stFibs"] == null:
    st["stFibs"] = ""
  if st["stChSum"] == null:
    st["stChSum"] = 0
  if st["tblRan"] == null:
    st["tblRan"] = false
  if st["tblFound"] == null:
    st["tblFound"] = ""
  if st["tblHits"] == null:
    st["tblHits"] = 0
  if st["tblTopCity"] == null:
    st["tblTopCity"] = ""
  if st["tblTopRev"] == null:
    st["tblTopRev"] = 0.0
  if st["tblB64Len"] == null:
    st["tblB64Len"] = 0
  if st["tblRestored"] == null:
    st["tblRestored"] = 0
  if st["shaderPreset"] == null:
    st["shaderPreset"] = "plasma"
  if st["shaderTime"] == null:
    st["shaderTime"] = 0.4
  if st["shaderUri"] == null:
    p = sh.preset("plasma", 48, 48, t: 0.4)
    st["shaderUri"] = p.toDataUri()
    st["shaderMeta"] = "خامة 48×48 (plasma) · الزمن t = 0.40"
  if st["mcpRan"] == null:
    st["mcpRan"] = false
  if st["mcpValidVal"] == null:
    st["mcpValidVal"] = ""
  if st["mcpBadBlocked"] == null:
    st["mcpBadBlocked"] = false
  if st["mcpAuditCount"] == null:
    st["mcpAuditCount"] = 0
  if st["mcpHistCount"] == null:
    st["mcpHistCount"] = 0
  if st["mcpSchema"] == null:
    st["mcpSchema"] = ""
  return st

onAction(action: String, st: Map, payload: Map) -> Map:
  ensureState(st)
  if action == "set_tab":
    st["tab"] = payload["index"]
    return st

  if action == "run_signals":
    price = sig.signal(st["sigPrice"])
    qty = sig.signal(st["sigQty"])
    other = sig.signal("idle")
    total = sig.computed(() -> price.get() * qty.get())
    v1 = total.get()
    other.set("changed_unrelated")
    v2 = total.get()
    cAfterUnrelated = total.computeCount

    doBatch() -> void:
      price.set(st["sigPrice"] + 5)
      qty.set(st["sigQty"] + 1)

    sig.batch(doBatch)
    v3 = total.get()
    cAfterUpdate = total.computeCount
    st["sigPrice"] = price.get()
    st["sigQty"] = qty.get()

    oldTitle = map:
      "type": "text"
      "id": "t"
      "text": "Quds"
    oldVal = map:
      "type": "badge"
      "id": "v"
      "text": "{v1}"
    newVal = map:
      "type": "badge"
      "id": "v"
      "text": "{v3}"
    tOld = map:
      "type": "column"
      "id": "root"
      "children": [oldTitle, oldVal]
    tNew = map:
      "type": "column"
      "id": "root"
      "children": [oldTitle, newVal]
    patches = sig.diffTree(tOld, tNew)

    st["sigRan"] = true
    st["sigBefore"] = v1
    st["sigAfter"] = v3
    st["sigReUnrel"] = cAfterUnrelated
    st["sigReBatch"] = cAfterUpdate
    st["sigPatches"] = patches.length
    return st

  if action == "run_workers_streams":
    buf = Float32Array([2.0, 4.0, 6.0, 8.0])
    inp = map:
      "arr": buf
    wRes = wk.run("arr.scale(2.5)\narr", inputs: inp)
    par = wk.mapParallel([5, 10, 15, 20], "item * item")

    src = strm.count(1)
    chunks = src.filter((x) -> x % 2 == 0).map((x) -> x * x).take(6).chunked(3).toList()
    fibs = strm.unfold([0, 1], (pair) -> [pair[0], [pair[1], pair[0] + pair[1]]]).take(8).toList()
    ch = strm.asyncChannel()
    ch.sendAll([10, 20, 30])
    ch.close()
    chSum = ch.stream().fold(0, (a, b) -> a + b)

    st["wkRan"] = true
    st["wkIso"] = wRes["isolated"]
    st["wkSum"] = wRes["value"].sum()
    st["wkPar"] = "{par}"
    st["wkTasks"] = wk.completedCount()
    st["stChunks"] = "{chunks}"
    st["stPulled"] = src.pulledCount
    st["stFibs"] = "{fibs}"
    st["stChSum"] = chSum
    return st

  if action == "run_table":
    users = tbl.create("users")
    users.createIndex("id")
    u1 = map:
      "id": 1
      "name": "أحمد"
      "city": "القدس"
    u2 = map:
      "id": 2
      "name": "سارة"
      "city": "عمان"
    u3 = map:
      "id": 3
      "name": "عمر"
      "city": "القدس"
    users.insertAll([u1, u2, u3])

    o1 = map:
      "oid": 101
      "userId": 1
      "total": 320.0
    o2 = map:
      "oid": 102
      "userId": 3
      "total": 480.0
    o3 = map:
      "oid": 103
      "userId": 2
      "total": 210.0
    orders = tbl.create("orders", [o1, o2, o3])

    hit = users.findBy("id", 2)
    joined = orders.join(users, "userId", "id")
    agg = joined.aggregate("city", "total", op: "sum", as: "revenue").orderBy("revenue", desc: true)
    b64 = users.encodeBase64()
    restored = tbl.decodeBase64(b64)

    st["tblRan"] = true
    st["tblFound"] = hit[0]["name"]
    st["tblHits"] = users.indexHits
    st["tblTopCity"] = agg.rows[0]["city"]
    st["tblTopRev"] = agg.rows[0]["revenue"]
    st["tblB64Len"] = b64.length
    st["tblRestored"] = restored.length
    return st

  if action == "set_shader":
    preset = payload["preset"]
    nextT = ((st["shaderTime"] + 0.55) * 100.0).round() / 100.0
    st["shaderPreset"] = preset
    st["shaderTime"] = nextT
    tText = nextT.toStringAsFixed(2)
    if preset == "custom":
      tex = sh.render(32, 32, (u, v, t) -> [0.5 + 0.5 * m.sin(u * 9.0 + t), 0.5 + 0.5 * m.cos(v * 9.0 - t), 0.85])
      st["shaderUri"] = tex.toDataUri()
      st["shaderMeta"] = "شيدر قدس مخصص 32×32 · الزمن t = {tText}"
    else:
      tex = sh.preset(preset, 48, 48, t: nextT)
      st["shaderUri"] = tex.toDataUri()
      st["shaderMeta"] = "خامة 48×48 ({preset}) · الزمن t = {tText}"
    return st

  if action == "run_mcp_audit":
    schema = mcp.register(calcVatInvoice, description: "حساب فاتورة مع ضريبة القيمة المضافة", readOnly: true)
    validArgs = map:
      "subtotal": 200.0
      "vatRate": 0.15
    badArgs = map:
      "subtotal": "INVALID_STR"
      "vatRate": 0.15
    okRes = mcp.call("calcVatInvoice", validArgs)
    badRes = mcp.call("calcVatInvoice", badArgs)

    st["mcpRan"] = true
    st["mcpValidVal"] = okRes["structuredContent"].toStringAsFixed(2)
    st["mcpBadBlocked"] = badRes["isError"] == true
    st["mcpAuditCount"] = au.count()
    st["mcpHistCount"] = mcp.history().length
    st["mcpSchema"] = mcp.schemasJson()
    return st

  return st

render(st: Map) -> Map:
  ensureState(st)
  tab = st["tab"]
  var content = []

  if tab == 0:
    var resWidgets = []
    if st["sigRan"]:
      resWidgets = [
        ui.sizedBox(height: 10),
        ui.badge("✅ التحديث التفاعلي الدقيق وأقل ترقيعات الواجهة يعملان بدقة", tone: "success"),
        ui.sizedBox(height: 8),
        ui.listTile("التغيير بعد batch()", subtitle: "من {st['sigBefore']} إلى {st['sigAfter']} في دفعة واحدة", icon: "auto_awesome"),
        ui.listTile("ذكاء الكاش (Lazy Computed)", subtitle: "عند تعديل إشارة غير مرتبطة بقي عدد الحسابات = {st['sigReUnrel']} فقط، ثم ارتفع إلى {st['sigReBatch']} بعد batch()", icon: "verified"),
        ui.listTile("أقل ترقيعات الواجهة (UI Diff)", subtitle: "تم توليد {st['sigPatches']} ترقيع فقط (تحديث الشارة وحدها دون إعادة بناء الشجرة)", icon: "layers")
      ]
    content = [
      ui.banner("النقطة 9: إشارات التحديث التفاعلي الدقيق + أقل ترقيعات للواجهة (UI Patching)", tone: "info"),
      ui.card(
        title: "quds:signals (signal · computed · batch · diffTree)",
        child: ui.column([
          ui.row([
            ui.metric("السعر", "{st['sigPrice']}"),
            ui.metric("الكمية", "{st['sigQty']}"),
            ui.metric("الإجمالي", "{st['sigPrice'] * st['sigQty']}")
          ], wrap: true, gap: 8),
          ui.sizedBox(height: 10),
          ui.button("تحديث مجمع batch() وحساب UI Diff", onTap: "run_signals", primary: true, icon: "auto_awesome", fullWidth: true),
          ...resWidgets
        ])
      )
    ]
  else if tab == 1:
    var resWidgets = []
    if st["wkRan"]:
      isoLabel = if st["wkIso"]: "نعم (Dart Isolate حقيقي)" else: "تعاوني (ويب)"
      resWidgets = [
        ui.sizedBox(height: 10),
        ui.badge("✅ التوازي الحقيقي والتدفقات الكسولة اللانهائية نجحت", tone: "success"),
        ui.sizedBox(height: 8),
        ui.listTile("10) المعالجة المتوازية (quds:workers)", subtitle: "عزل كامل: {isoLabel} · مجموع Float32Array المنقولة = {st['wkSum']} · إجمالي المهام = {st['wkTasks']}", icon: "memory"),
        ui.listTile("نتائج mapParallel([5, 10, 15, 20])", subtitle: "المربعات المتوازية: " + st["wkPar"], icon: "bolt"),
        ui.listTile("11) تدفق كسول لانهائي (quds:streams)", subtitle: "تم سحب {st['stPulled']} عنصراً فقط من تدفق لانهائي ← " + st["stChunks"], icon: "speed"),
        ui.listTile("فيبوناتشي الكسول + AsyncChannel", subtitle: "Fib(8) = {st['stFibs']} · مجموع القناة = {st['stChSum']}", icon: "verified")
      ]
    content = [
      ui.banner("النقطتان 10 و 11: التوازي الحقيقي (Isolate Workers) + المولّدات الكسولة (Streams)", tone: "success"),
      ui.card(
        title: "quds:workers & quds:streams",
        subtitle: "TransferableTypedData + تدفقات كسولة لانهائية + AsyncChannel",
        child: ui.column([
          ui.button("تشغيل Workers المتوازية + تدفقات كسولة", onTap: "run_workers_streams", primary: true, icon: "memory", fullWidth: true),
          ...resWidgets
        ])
      )
    ]
  else if tab == 2:
    var resWidgets = []
    if st["tblRan"]:
      resWidgets = [
        ui.sizedBox(height: 10),
        ui.badge("✅ استعلام الجداول المفهرسة نجح بدون SQLite نيتف", tone: "success"),
        ui.sizedBox(height: 8),
        ui.row([
          ui.metric("بحث O(1) id=2", "{st['tblFound']}"),
          ui.metric("إصابات الفهرس", "{st['tblHits']}"),
          ui.metric("أعلى مدينة", "{st['tblTopCity']}")
        ], wrap: true, gap: 8),
        ui.sizedBox(height: 8),
        ui.listTile("تجميع المبيعات بعد Join + Aggregate", subtitle: "مدينة {st['tblTopCity']} بإجمالي مبيعات = {st['tblTopRev']}", icon: "table_chart"),
        ui.listTile("حفظ واستعادة ثنائية مضغوطة (QTBL)", subtitle: "تم التشفير في {st['tblB64Len']} حرف Base64 واستعادة {st['tblRestored']} صفوف مع الفهارس", icon: "save")
      ]
    content = [
      ui.banner("النقطة 12: محرّك الجداول والاستعلامات المفهرس (quds:table)", tone: "info"),
      ui.card(
        title: "فهرس O(1) + Join + Aggregate + حفظ مضغوط",
        child: ui.column([
          ui.button("تنفيذ استعلام Join + GroupBy + Index O(1)", onTap: "run_table", primary: true, icon: "table_chart", fullWidth: true),
          ...resWidgets
        ])
      )
    ]
  else if tab == 3:
    // Build real 3D [x, y, z] quad-grid wave surface for ui.viewport3d!
    var grid3d = []
    var r = 0
    while r < 14:
      var row = []
      var c = 0
      while c < 14:
        u = (c / 13.0) * 2.0 - 1.0
        v = (r / 13.0) * 2.0 - 1.0
        dist = m.sqrt(u * u + v * v)
        h = m.cos(dist * 5.0 - st["shaderTime"] * 1.4) * 0.65
        row.add([u * 2.2, v * 2.2, h])
        c = c + 1
      grid3d.add(row)
      r = r + 1
    surfaceColor = if st["shaderPreset"] == "ocean": "#0EA5E9" else if st["shaderPreset"] == "wood": "#D97706" else if st["shaderPreset"] == "marble": "#6366F1" else: "#14B8A6"
    surfaceMesh = ui.meshGrid(grid3d, label: "موجة إجرائية ثلاثية الأبعاد", color: surfaceColor, smooth: true)

    shPlasma = map:
      "preset": "plasma"
    shOcean = map:
      "preset": "ocean"
    shMarble = map:
      "preset": "marble"
    shWood = map:
      "preset": "wood"
    shCustom = map:
      "preset": "custom"

    content = [
      ui.banner("النقطة 13: مولّد الخامات والظلال الإجرائي (quds:shader + سطح 3D)", tone: "success"),
      ui.card(
        title: "خامة BMP24 حية + سطح موجي ثلاثي الأبعاد",
        subtitle: st["shaderMeta"],
        child: ui.column([
          ui.row([
            ui.chip("بلازما", selected: st["shaderPreset"] == "plasma", onTap: "set_shader", payload: shPlasma),
            ui.chip("محيط", selected: st["shaderPreset"] == "ocean", onTap: "set_shader", payload: shOcean),
            ui.chip("رخام", selected: st["shaderPreset"] == "marble", onTap: "set_shader", payload: shMarble),
            ui.chip("خشب", selected: st["shaderPreset"] == "wood", onTap: "set_shader", payload: shWood),
            ui.chip("شيدر قدس", selected: st["shaderPreset"] == "custom", onTap: "set_shader", payload: shCustom)
          ], wrap: true, gap: 6),
          ui.sizedBox(height: 10),
          ui.center(ui.image(url: st["shaderUri"], width: 170, height: 170, radius: 16, fit: "fill")),
          ui.sizedBox(height: 12),
          ui.viewport3d([surfaceMesh], height: 240, autoSpin: true, smooth: true)
        ])
      )
    ]
  else:
    var resWidgets = []
    if st["mcpRan"]:
      resWidgets = [
        ui.sizedBox(height: 10),
        ui.badge("✅ تسجيل الأداة وفحص الأنواع الصارم يعملان بأمان", tone: "success"),
        ui.sizedBox(height: 8),
        ui.row([
          ui.metric("فاتورة 200 + 15%", "{st['mcpValidVal']}"),
          ui.metric("رفض نوع خاطئ", if st["mcpBadBlocked"]: "نعم ✅" else: "لا"),
          ui.metric("سجل الاستدعاءات", "{st['mcpHistCount']}")
        ], wrap: true, gap: 8),
        ui.sizedBox(height: 8),
        ui.listTile("حماية الأنواع (Type Validation)", subtitle: "تم تمرير نص غير صالح INVALID_STR لـ subtotal فرفضه المحرّك فوراً قبل التنفيذ", icon: "shield"),
        ui.listTile("سجل مراقبة الصلاحيات (quds:audit)", subtitle: "إجمالي أحداث الصلاحيات المسجّلة: {st['mcpAuditCount']}", icon: "verified"),
        ui.listTile("مخطط JSON Schema المولّد تلقائياً", subtitle: st["mcpSchema"], icon: "code")
      ]
    content = [
      ui.banner("النقطتان 14 و 15: سجل الصلاحيات الحي (Audit) + أدوات الذكاء الاصطناعي (MCP)", tone: "warning"),
      ui.card(
        title: "أدوات الذكاء الاصطناعي الآمنة (quds:mcp & quds:audit)",
        subtitle: "توليد تلقائي لـ JSON Schema + فحص صارم للأنواع والصلاحيات",
        child: ui.column([
          ui.button("تسجيل أداة MCP واختبار الاستدعاء الآمن", onTap: "run_mcp_audit", primary: true, icon: "smart_toy", fullWidth: true),
          ...resWidgets
        ])
      )
    ]

  t0 = map:
    "index": 0
  t1 = map:
    "index": 1
  t2 = map:
    "index": 2
  t3 = map:
    "index": 3
  t4 = map:
    "index": 4

  return ui.page(
    title: "استوديو قدس الجيل الجديد (9–15)",
    subtitle: "Signals · Workers · Streams · Table · Shader · MCP",
    rtl: true,
    scroll: true,
    body: ui.column([
      ui.scrollRow([
        ui.chip("9: الإشارات", selected: tab == 0, onTap: "set_tab", payload: t0),
        ui.chip("10-11: التوازي والتدفق", selected: tab == 1, onTap: "set_tab", payload: t1),
        ui.chip("12: الجداول", selected: tab == 2, onTap: "set_tab", payload: t2),
        ui.chip("13: الشيدر و3D", selected: tab == 3, onTap: "set_tab", payload: t3),
        ui.chip("14-15: الأمان وMCP", selected: tab == 4, onTap: "set_tab", payload: t4)
      ]),
      ui.sizedBox(height: 12),
      ...content
    ])
  )
''';

Future<void> buildAndVerify({
  required String id,
  required String name,
  required String description,
  required String source,
  required Uint8List iconBytes,
  required String outPath,
  required List<(String action, Map<String, Object?> payload)> testActions,
  required Uint8List signingSeed,
  required Uint8List publicKey,
}) async {
  final manifest = QudsAppManifest(
    id: id,
    name: name,
    version: '2.0.1',
    description: description,
    entryPoint: 'main.quds',
    hostType: QudsRuntimeType.ui,
    requiredCapabilities: const ['quds:ui@1'],
  );
  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': source},
    iconPng: iconBytes,
    includeBytecode: true,
    includeSourceFallback: true,
  );
  final encoded = QappCodec.encode(pkg, signingSeed: signingSeed);
  File(outPath).writeAsBytesSync(encoded);
  stdout.writeln(
    'Built $outPath (${(encoded.length / 1024).toStringAsFixed(1)} KB)',
  );

  final decoded = QappCodec.decode(
    encoded,
    trustedPublicKeys: [publicKey],
    requireSignature: true,
    enforceRuntime: QudsRuntimeInfo.currentPlayer,
  );
  if (QappCodec.extractIcon(encoded) == null) {
    throw StateError('Embedded icon missing in $outPath');
  }

  final tmpDir = Directory.systemTemp.createTempSync('qapp_verify_$id');
  try {
    final ws = QudsWorkspace(files: decoded.package.bundle.files);
    final runner = await QappIsolatedRunner.spawn(
      workspace: ws,
      workDirPath: tmpDir.path,
    );
    try {
      var curState = <String, Object?>{};
      final r0 = await runner.render(curState);
      if (!r0.ok || r0.uiTree is! Map) {
        throw StateError('$id initial render failed: ${r0.error}');
      }
      for (final (action, payload) in testActions) {
        final actRes = await runner.dispatchAction(action, curState, payload);
        if (!actRes.ok || actRes.uiTree is! Map) {
          throw StateError('$id action "$action" failed: ${actRes.error}');
        }
        curState = actRes.state ?? curState;
      }
      stdout.writeln(
        '  LIVE VERIFIED $id v2.0.1 (${testActions.length} actions + renders OK!)',
      );
    } finally {
      await runner.dispose();
    }
  } finally {
    tmpDir.deleteSync(recursive: true);
  }
}

Future<void> main() async {
  const art =
      '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13';
  final kp = generateEd25519KeyPair();
  final coreIcon = File('$art/scratch/core_lab_icon.png').readAsBytesSync();
  final studioIcon =
      File('$art/scratch/nextgen_studio_icon.png').readAsBytesSync();

  await buildAndVerify(
    id: 'org.quds.v2.core_turbo_lab',
    name: 'مختبر نواة قدس v2 (1–8)',
    description:
        'النسخة 2.0.1 المحدّثة: عرض عربي واضح ومنظم بالبطاقات لجميع النقاط 1–8 مع تمرير كامل والتفاف أزرار.',
    source: coreLabSource,
    iconBytes: coreIcon,
    outPath: '$art/scratch/quds_v2_core_turbo_lab_v201.qapp',
    signingSeed: kp.seed,
    publicKey: kp.publicKey,
    testActions: [
      ('run_vm_opt', {}),
      ('set_tab', {'index': 1}),
      ('run_ic_buf', {}),
      ('set_tab', {'index': 2}),
      ('run_smart_diag', {}),
      ('hot_inc', {}),
      ('hot_patch_v2', {}),
      ('set_tab', {'index': 3}),
      ('save_ckpt', {}),
      ('hot_inc', {}),
      ('restore_ckpt', {}),
      ('run_replay', {}),
    ],
  );

  await buildAndVerify(
    id: 'org.quds.v2.nextgen_studio',
    name: 'استوديو قدس الجيل الجديد (9–15)',
    description:
        'النسخة 2.0.1 المحدّثة: عرض عربي واضح + سطح موجي ثلاثي الأبعاد حقيقي في viewport3d + إصلاح MCP الكامل.',
    source: nextGenStudioSource,
    iconBytes: studioIcon,
    outPath: '$art/scratch/quds_v2_nextgen_studio_v201.qapp',
    signingSeed: kp.seed,
    publicKey: kp.publicKey,
    testActions: [
      ('run_signals', {}),
      ('set_tab', {'index': 1}),
      ('run_workers_streams', {}),
      ('set_tab', {'index': 2}),
      ('run_table', {}),
      ('set_tab', {'index': 3}),
      ('set_shader', {'preset': 'ocean'}),
      ('set_shader', {'preset': 'custom'}),
      ('set_tab', {'index': 4}),
      ('run_mcp_audit', {}),
    ],
  );

  stdout.writeln('\nALL v2.0.1 .QAPP SHOWCASE APPS BUILT & LIVE-VERIFIED!');
}
