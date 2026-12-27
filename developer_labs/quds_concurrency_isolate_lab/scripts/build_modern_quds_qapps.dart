import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

// Real UTF-8 Unicode isolate markers (U+2066 LRI, U+2069 PDI) injected into
// Quds source so inline LTR tokens inside Arabic sentences never reverse and
// Quds lexer never sees an unsupported \uXXXX escape sequence.
const String _lri = '\u2066';
const String _pdi = '\u2069';

String _injectLtrHelper(String src) =>
    src.replaceAll('__LRI__', _lri).replaceAll('__PDI__', _pdi);

final String exactRadixCalcSource = _injectLtrHelper(r'''
use quds:ui as ui
use quds:math::exact::decimal

ltr(s: String) -> String = "__LRI__{s}__PDI__"

heroCard(iconName: String, title: String, subtitle: String, c1: String, c2: String, border: String, accent: String, badgeBg: String) -> Map:
  return ui.box(
    px: 14,
    py: 12,
    radius: 18,
    gradient: [c1, c2],
    borderColor: border,
    borderWidth: 1,
    child: ui.row([
      ui.box(
        width: 40,
        height: 40,
        radius: 12,
        bg: badgeBg,
        align: "center",
        child: ui.icon(iconName, size: 22, color: accent)
      ),
      ui.expanded(
        child: ui.column([
          ui.text(title, size: 14, bold: true, color: accent),
          ui.sizedBox(height: 2),
          ui.text(subtitle, size: 12, color: "#475569")
        ], crossAlign: "start")
      )
    ], mainSize: "max", gap: 12)
  )

segTab(caption: String, iconName: String, active: bool, action: String, payload: Map, accent: String) -> Map:
  return ui.expanded(
    child: ui.box(
      px: 8,
      py: 9,
      radius: 11,
      bg: if active: "#FFFFFF" else: "#00000000",
      shadowColor: if active: "#1A0F172A" else: null,
      shadowBlur: 8,
      align: "center",
      onTap: action,
      payload: payload,
      child: ui.row([
        ui.icon(iconName, size: 16, color: if active: accent else: "#64748B"),
        ui.text(caption, size: 12, bold: active, color: if active: accent else: "#64748B")
      ], align: "center", gap: 6)
    )
  )

pillOption(caption: String, active: bool, action: String, payload: Map, accent: String, softBg: String, softBorder: String) -> Map:
  return ui.expanded(
    child: ui.box(
      px: 6,
      py: 8,
      radius: 11,
      bg: if active: softBg else: "#F8FAFC",
      borderColor: if active: accent else: "#E2E8F0",
      borderWidth: if active: 1.5 else: 1.0,
      align: "center",
      onTap: action,
      payload: payload,
      child: ui.text(caption, size: 12, bold: active, color: if active: accent else: "#475569")
    )
  )

kvRow(caption: String, value: String, accent: String = "#0F172A") -> Map:
  return ui.box(
    px: 12,
    py: 10,
    radius: 13,
    bg: "#F8FAFC",
    borderColor: "#E2E8F0",
    borderWidth: 1,
    child: ui.row([
      ui.flexible(child: ui.text(caption, size: 13, color: "#475569", bold: true)),
      ui.spacer(),
      ui.ltr(ui.text(value, size: 14, bold: true, color: accent, tabular: true))
    ], mainSize: "max", gap: 8)
  )

kvWide(caption: String, value: String, accent: String = "#0F172A") -> Map:
  return ui.box(
    px: 12,
    py: 10,
    radius: 13,
    bg: "#F8FAFC",
    borderColor: "#E2E8F0",
    borderWidth: 1,
    child: ui.column([
      ui.text(caption, size: 12, color: "#64748B", bold: true),
      ui.sizedBox(height: 4),
      ui.ltr(ui.text(value, size: 15, bold: true, color: accent, tabular: true))
    ], crossAlign: "start")
  )

statTile(caption: String, value: String, bg: String, border: String, accent: String) -> Map:
  return ui.expanded(
    child: ui.box(
      px: 12,
      py: 10,
      radius: 14,
      bg: bg,
      borderColor: border,
      borderWidth: 1,
      child: ui.column([
        ui.text(caption, size: 11, color: "#64748B", bold: true),
        ui.sizedBox(height: 4),
        ui.ltr(ui.text(value, size: 14, bold: true, color: accent, tabular: true))
      ], crossAlign: "start")
    )
  )

ensureState(st: Map) -> Map:
  if st["tab"] == null:
    st["tab"] = 0
  if st["preset"] == null:
    st["preset"] = "base5"
  if st["targetBase"] == null:
    st["targetBase"] = 10
  if st["qty"] == null:
    st["qty"] = 3
  if st["rounding"] == null:
    st["rounding"] = "halfEven"
  return st

onAction(action: String, st: Map, payload: Map) -> Map:
  ensureState(st)
  if action == "set_tab":
    st["tab"] = payload["index"]
    return st
  if action == "set_preset":
    st["preset"] = payload["id"]
    return st
  if action == "set_base":
    st["targetBase"] = payload["base"]
    return st
  if action == "inc_qty":
    st["qty"] = st["qty"] + 1
    return st
  if action == "dec_qty":
    if st["qty"] > 1:
      st["qty"] = st["qty"] - 1
    return st
  if action == "set_rounding":
    st["rounding"] = payload["mode"]
    return st
  return st

render(st: Map) -> Map:
  ensureState(st)
  tab = st["tab"]
  var content = []

  if tab == 0:
    preset = st["preset"]
    targetBase = st["targetBase"]
    var a = 5r12.34
    var b = 5r3.21
    var presetTitle = "النظام الخماسي (الأساس 5)"
    var literalHint = "5r12.34   ·   5r3.21"
    var wideMode = false
    if preset == "base2":
      a = 2r1010_0101.11
      b = 2r0011_0010.01
      presetTitle = "النظام الثنائي (الأساس 2 بفواصل _)"
      literalHint = "2r1010_0101.11   ·   2r0011_0010.01"
      wideMode = true
    if preset == "base3":
      a = 3r0.1
      b = 3r0.2
      presetTitle = "النظام الثلاثي (ثلث دقيق 100%)"
      literalHint = "3r0.1   ·   3r0.2"
    if preset == "base16":
      a = 16rA.8
      b = 16r5.8
      presetTitle = "النظام الست عشري (الأساس 16)"
      literalHint = "16rA.8   ·   16r5.8"

    sumR = a + b
    diffR = a - b
    prodR = a * b
    converted = sumR.toBase(targetBase, places: 4)
    decSum = sumR.toDecimal(places: 4)
    fracSum = sumR.toFraction()
    crossExact = 5r12.34.toFraction() + 2r10.1.toFraction()

    p5 = map:
      "id": "base5"
    p2 = map:
      "id": "base2"
    p3 = map:
      "id": "base3"
    p16 = map:
      "id": "base16"

    b2 = map:
      "base": 2
    b5 = map:
      "base": 5
    b10 = map:
      "base": 10
    b16 = map:
      "base": 16

    sumRow = if wideMode: kvWide("الجمع  {ltr('A + B')}", sumR.toNotation(), accent: "#0F766E") else: kvRow("الجمع  {ltr('A + B')}", sumR.toNotation(), accent: "#0F766E")
    diffRow = if wideMode: kvWide("الطرح  {ltr('A - B')}", diffR.toNotation(), accent: "#0369A1") else: kvRow("الطرح  {ltr('A - B')}", diffR.toNotation(), accent: "#0369A1")
    prodRow = if wideMode: kvWide("الضرب  {ltr('A * B')}", prodR.toNotation(), accent: "#7C3AED") else: kvRow("الضرب  {ltr('A * B')}", prodR.toNotation(), accent: "#7C3AED")

    content = [
      heroCard(
        "calculate",
        "كسور دقيقة بأي أساس من 2 إلى 36",
        "صيغة {ltr('<base>r<digits>')} مفحوصة وقت الترجمة دون أخطاء {ltr('double')}",
        "#ECFEFF",
        "#F0FDF4",
        "#A5F3FC",
        "#0F766E",
        "#CCFBF1"
      ),
      ui.sizedBox(height: 12),
      ui.box(
        px: 14,
        py: 14,
        radius: 18,
        bg: "#FFFFFF",
        borderColor: "#E2E8F0",
        borderWidth: 1,
        shadowColor: "#100F172A",
        shadowBlur: 10,
        child: ui.column([
          ui.text(presetTitle, size: 15, bold: true, color: "#0F172A"),
          ui.sizedBox(height: 4),
          ui.box(
            px: 10,
            py: 5,
            radius: 8,
            bg: "#F1F5F9",
            child: ui.ltr(ui.text(literalHint, size: 12, bold: true, color: "#334155", tabular: true))
          ),
          ui.sizedBox(height: 10),
          ui.row([
            pillOption("أساس 5", preset == "base5", "set_preset", p5, "#0F766E", "#CCFBF1", "#5EEAD4"),
            pillOption("أساس 2", preset == "base2", "set_preset", p2, "#0F766E", "#CCFBF1", "#5EEAD4"),
            pillOption("أساس 3", preset == "base3", "set_preset", p3, "#0F766E", "#CCFBF1", "#5EEAD4"),
            pillOption("أساس 16", preset == "base16", "set_preset", p16, "#0F766E", "#CCFBF1", "#5EEAD4")
          ], mainSize: "max", gap: 6),
          ui.sizedBox(height: 12),
          ui.row([
            statTile("العدد الأول (A)", a.toNotation(), "#F0FDF4", "#BBF7D0", "#047857"),
            statTile("العدد الثاني (B)", b.toNotation(), "#EFF6FF", "#BFDBFE", "#1D4ED8")
          ], mainSize: "max", gap: 8),
          ui.sizedBox(height: 10),
          sumRow,
          ui.sizedBox(height: 6),
          diffRow,
          ui.sizedBox(height: 6),
          prodRow,
          ui.sizedBox(height: 10),
          ui.divider(),
          ui.sizedBox(height: 8),
          kvRow("المكافئ العشري ({ltr('Decimal')})", "{decSum}", accent: "#0F172A"),
          ui.sizedBox(height: 6),
          kvRow("الكسر الدقيق ({ltr('BigFraction')})", "{fracSum}", accent: "#334155"),
          ui.sizedBox(height: 6),
          kvWide("جمع أساسين مختلفين ({ltr('5r12.34 + 2r10.1')})", "{crossExact}  (= 10.26)", accent: "#047857")
        ])
      ),
      ui.sizedBox(height: 12),
      ui.box(
        px: 14,
        py: 14,
        radius: 18,
        bg: "#FFFFFF",
        borderColor: "#E2E8F0",
        borderWidth: 1,
        shadowColor: "#100F172A",
        shadowBlur: 10,
        child: ui.column([
          ui.row([
            ui.icon("swap", size: 18, color: "#0F766E"),
            ui.text("التحويل المباشر للأساس ({ltr('toBase')})", size: 15, bold: true, color: "#0F172A")
          ], gap: 6),
          ui.sizedBox(height: 3),
          ui.text("تحويل {ltr(sumR.toNotation())} مباشرة إلى الأساس {targetBase}", size: 12, color: "#64748B"),
          ui.sizedBox(height: 10),
          ui.row([
            pillOption("أساس 2", targetBase == 2, "set_base", b2, "#0369A1", "#E0F2FE", "#7DD3FC"),
            pillOption("أساس 5", targetBase == 5, "set_base", b5, "#0369A1", "#E0F2FE", "#7DD3FC"),
            pillOption("أساس 10", targetBase == 10, "set_base", b10, "#0369A1", "#E0F2FE", "#7DD3FC"),
            pillOption("أساس 16", targetBase == 16, "set_base", b16, "#0369A1", "#E0F2FE", "#7DD3FC")
          ], mainSize: "max", gap: 6),
          ui.sizedBox(height: 12),
          ui.box(
            px: 14,
            py: 12,
            radius: 14,
            bg: "#ECFDF5",
            borderColor: "#6EE7B7",
            borderWidth: 1,
            child: ui.column([
              ui.text("النتيجة المحوّلة", size: 12, bold: true, color: "#065F46"),
              ui.sizedBox(height: 4),
              ui.ltr(ui.text(converted.toNotation(), size: 17, bold: true, color: "#047857", tabular: true))
            ], crossAlign: "start")
          )
        ])
      )
    ]

  if tab == 1:
    qty = st["qty"]
    rounding = st["rounding"]
    unitPrice = dec"19.99"
    qtyDec = Decimal.fromInt(qty)
    subtotal = unitPrice * qtyDec
    vat = (subtotal * dec"0.15").round(places: 2, rounding: rounding)
    grandTotal = subtotal + vat
    drift = 0.1 + 0.2
    exact03 = dec"0.1" + dec"0.2"
    inBase5 = grandTotal.toRadix(5, places: 2)

    mEven = map:
      "mode": "halfEven"
    mAway = map:
      "mode": "halfAway"
    mFloor = map:
      "mode": "floor"
    mCeil = map:
      "mode": "ceiling"

    content = [
      heroCard(
        "verified",
        "الحساب العشري المالي الدقيق",
        "قيم {ltr('dec\"...\"')} تحفظ الخانات بدقة تامة وتمنع انحراف الفاصلة العائمة",
        "#ECFDF5",
        "#EFF6FF",
        "#A7F3D0",
        "#047857",
        "#D1FAE5"
      ),
      ui.sizedBox(height: 12),
      ui.box(
        px: 14,
        py: 14,
        radius: 18,
        bg: "#FFFFFF",
        borderColor: "#E2E8F0",
        borderWidth: 1,
        shadowColor: "#100F172A",
        shadowBlur: 10,
        child: ui.column([
          ui.text("اختبار الدقة: {ltr('0.1 + 0.2')}", size: 15, bold: true, color: "#0F172A"),
          ui.sizedBox(height: 10),
          ui.row([
            statTile("الثنائي double", "{drift}", "#FEF2F2", "#FECACA", "#B91C1C"),
            statTile("العشري dec ✅", "{exact03}", "#ECFDF5", "#A7F3D0", "#047857")
          ], mainSize: "max", gap: 8)
        ])
      ),
      ui.sizedBox(height: 12),
      ui.box(
        px: 14,
        py: 14,
        radius: 18,
        bg: "#FFFFFF",
        borderColor: "#E2E8F0",
        borderWidth: 1,
        shadowColor: "#100F172A",
        shadowBlur: 10,
        child: ui.column([
          ui.text("فاتورة دقيقة (سعر الوحدة {ltr('19.99')})", size: 15, bold: true, color: "#0F172A"),
          ui.sizedBox(height: 2),
          ui.text("وضع التقريب المختار: {ltr(rounding)}", size: 12, color: "#64748B"),
          ui.sizedBox(height: 10),
          ui.row([
            ui.button("− تقليل", onTap: "dec_qty"),
            ui.expanded(
              child: ui.box(
                py: 10,
                radius: 12,
                bg: "#F1F5F9",
                borderColor: "#E2E8F0",
                borderWidth: 1,
                align: "center",
                child: ui.text("الكمية: {qty}", size: 14, bold: true, color: "#0F172A")
              )
            ),
            ui.button("+ زيادة", onTap: "inc_qty", primary: true)
          ], mainSize: "max", gap: 8),
          ui.sizedBox(height: 10),
          ui.row([
            pillOption("halfEven", rounding == "halfEven", "set_rounding", mEven, "#047857", "#D1FAE5", "#6EE7B7"),
            pillOption("halfAway", rounding == "halfAway", "set_rounding", mAway, "#047857", "#D1FAE5", "#6EE7B7"),
            pillOption("floor", rounding == "floor", "set_rounding", mFloor, "#047857", "#D1FAE5", "#6EE7B7"),
            pillOption("ceiling", rounding == "ceiling", "set_rounding", mCeil, "#047857", "#D1FAE5", "#6EE7B7")
          ], mainSize: "max", gap: 5),
          ui.sizedBox(height: 12),
          kvRow("المجموع الفرعي", "{subtotal}", accent: "#0F172A"),
          ui.sizedBox(height: 6),
          kvRow("ضريبة القيمة المضافة (15%)", "{vat}", accent: "#0369A1"),
          ui.sizedBox(height: 8),
          ui.box(
            px: 14,
            py: 12,
            radius: 14,
            bg: "#ECFDF5",
            borderColor: "#6EE7B7",
            borderWidth: 1,
            child: ui.row([
              ui.text("الإجمالي النهائي", size: 14, bold: true, color: "#065F46"),
              ui.spacer(),
              ui.ltr(ui.text("{grandTotal}", size: 18, bold: true, color: "#047857", tabular: true))
            ], mainSize: "max")
          ),
          ui.sizedBox(height: 8),
          kvRow("الإجمالي بالأساس 5 ({ltr('toRadix')})", inBase5.toNotation(), accent: "#7C3AED")
        ])
      )
    ]

  t0 = map:
    "index": 0
  t1 = map:
    "index": 1

  return ui.page(
    title: "حاسبة الأساسات",
    subtitle: "الأنظمة العددية والدقة",
    theme: "light",
    bg: "#F8FAFC",
    rtl: true,
    scroll: true,
    body: ui.column([
      ui.box(
        padding: 4,
        radius: 14,
        bg: "#E2E8F0",
        child: ui.row([
          segTab("الأساسات (2..36)", "calculate", tab == 0, "set_tab", t0, "#0F766E"),
          segTab("العشري الدقيق", "verified", tab == 1, "set_tab", t1, "#047857")
        ], mainSize: "max", gap: 4)
      ),
      ui.sizedBox(height: 12),
      ...content
    ])
  )
''');

final String modernSyntaxLabSource = _injectLtrHelper(r'''
use quds:ui as ui

ltr(s: String) -> String = "__LRI__{s}__PDI__"

bijection HttpStatus(code: int <-> label: String):
  200 <-> "OK"
  201 <-> "Created"
  400 <-> "Bad Request"
  404 <-> "Not Found"
  500 <-> "Server Error"

flags Access:
  read
  write
  deploy
  admin = read | write | deploy

type Env = "dev" | "staging" | "prod"

value class Member:
  id: int required
  name: String required
  role: String = "member"
  active: bool = true

heroCard(iconName: String, title: String, subtitle: String, c1: String, c2: String, border: String, accent: String, badgeBg: String) -> Map:
  return ui.box(
    px: 14,
    py: 12,
    radius: 18,
    gradient: [c1, c2],
    borderColor: border,
    borderWidth: 1,
    child: ui.row([
      ui.box(
        width: 40,
        height: 40,
        radius: 12,
        bg: badgeBg,
        align: "center",
        child: ui.icon(iconName, size: 22, color: accent)
      ),
      ui.expanded(
        child: ui.column([
          ui.text(title, size: 14, bold: true, color: accent),
          ui.sizedBox(height: 2),
          ui.text(subtitle, size: 12, color: "#475569")
        ], crossAlign: "start")
      )
    ], mainSize: "max", gap: 12)
  )

segTab(caption: String, active: bool, action: String, payload: Map, accent: String) -> Map:
  return ui.expanded(
    child: ui.box(
      px: 6,
      py: 9,
      radius: 11,
      bg: if active: "#FFFFFF" else: "#00000000",
      shadowColor: if active: "#1A0F172A" else: null,
      shadowBlur: 8,
      align: "center",
      onTap: action,
      payload: payload,
      child: ui.text(caption, size: 12, bold: active, color: if active: accent else: "#64748B")
    )
  )

pillOption(caption: String, active: bool, action: String, payload: Map, accent: String, softBg: String) -> Map:
  return ui.expanded(
    child: ui.box(
      px: 6,
      py: 8,
      radius: 11,
      bg: if active: softBg else: "#F8FAFC",
      borderColor: if active: accent else: "#E2E8F0",
      borderWidth: if active: 1.5 else: 1.0,
      align: "center",
      onTap: action,
      payload: payload,
      child: ui.ltr(ui.text(caption, size: 12, bold: active, color: if active: accent else: "#475569"))
    )
  )

statTile(caption: String, value: String, bg: String, border: String, accent: String, isLtrValue: bool = true) -> Map:
  valWidget = if isLtrValue: ui.ltr(ui.text(value, size: 14, bold: true, color: accent, tabular: true)) else: ui.text(value, size: 14, bold: true, color: accent)
  return ui.expanded(
    child: ui.box(
      px: 10,
      py: 10,
      radius: 14,
      bg: bg,
      borderColor: border,
      borderWidth: 1,
      child: ui.column([
        ui.text(caption, size: 11, color: "#64748B", bold: true),
        ui.sizedBox(height: 4),
        valWidget
      ], crossAlign: "start")
    )
  )

codeDemoRow(title: String, codeSnippet: String, outputText: String) -> Map:
  return ui.box(
    px: 12,
    py: 10,
    radius: 14,
    bg: "#F8FAFC",
    borderColor: "#E2E8F0",
    borderWidth: 1,
    child: ui.column([
      ui.text(title, size: 12, bold: true, color: "#334155"),
      ui.sizedBox(height: 5),
      ui.box(
        px: 10,
        py: 7,
        radius: 9,
        bg: "#EFF6FF",
        borderColor: "#BFDBFE",
        borderWidth: 1,
        child: ui.ltr(ui.text(codeSnippet, size: 12, bold: true, color: "#1E40AF"))
      ),
      ui.sizedBox(height: 6),
      ui.text("النتيجة: {outputText}", size: 12, color: "#047857", bold: true)
    ], crossAlign: "start")
  )

ensureState(st: Map) -> Map:
  if st["tab"] == null:
    st["tab"] = 0
  if st["hasRead"] == null:
    st["hasRead"] = true
  if st["hasWrite"] == null:
    st["hasWrite"] = true
  if st["hasDeploy"] == null:
    st["hasDeploy"] = false
  if st["httpCode"] == null:
    st["httpCode"] = 200
  if st["env"] == null:
    st["env"] = "prod"
  if st["rxSample"] == null:
    st["rxSample"] = "2026-12-09"
  if st["memberActive"] == null:
    st["memberActive"] = true
  return st

onAction(action: String, st: Map, payload: Map) -> Map:
  ensureState(st)
  if action == "set_tab":
    st["tab"] = payload["index"]
    return st
  if action == "toggle_read":
    st["hasRead"] = not st["hasRead"]
    return st
  if action == "toggle_write":
    st["hasWrite"] = not st["hasWrite"]
    return st
  if action == "toggle_deploy":
    st["hasDeploy"] = not st["hasDeploy"]
    return st
  if action == "set_code":
    st["httpCode"] = payload["code"]
    return st
  if action == "set_env":
    st["env"] = payload["env"]
    return st
  if action == "set_rx":
    st["rxSample"] = payload["sample"]
    return st
  if action == "toggle_active":
    st["memberActive"] = not st["memberActive"]
    return st
  return st

render(st: Map) -> Map:
  ensureState(st)
  tab = st["tab"]
  var content = []
  empty = map:
    "v": 1

  if tab == 0:
    var perms = Access.none
    if st["hasRead"]:
      perms = perms | Access.read
    if st["hasWrite"]:
      perms = perms | Access.write
    if st["hasDeploy"]:
      perms = perms | Access.deploy

    code = st["httpCode"]
    lbl = HttpStatus.toLabel(code)
    backCode = HttpStatus.toCode(lbl)
    env: Env = st["env"]
    isAdmin = Access.admin in perms

    c200 = map:
      "code": 200
    c201 = map:
      "code": 201
    c404 = map:
      "code": 404
    c500 = map:
      "code": 500
    eDev = map:
      "env": "dev"
    eStg = map:
      "env": "staging"
    ePrd = map:
      "env": "prod"

    content = [
      heroCard(
        "sparkle",
        "أقصر 85% من دارت بـ 15 سطراً فقط",
        "الأعلام {ltr('flags')} · التقابل {ltr('bijection')} · الاتحادات الحرفية",
        "#F5F3FF",
        "#EFF6FF",
        "#DDD6FE",
        "#6D28D9",
        "#EDE9FE"
      ),
      ui.sizedBox(height: 12),
      ui.box(
        px: 14,
        py: 14,
        radius: 18,
        bg: "#FFFFFF",
        borderColor: "#E2E8F0",
        borderWidth: 1,
        shadowColor: "#100F172A",
        shadowBlur: 10,
        child: ui.column([
          ui.text("الأعلام الثنائية ({ltr('flags Access')})", size: 15, bold: true, color: "#0F172A"),
          ui.sizedBox(height: 9),
          ui.row([
            pillOption("read", st["hasRead"], "toggle_read", empty, "#6D28D9", "#EDE9FE"),
            pillOption("write", st["hasWrite"], "toggle_write", empty, "#6D28D9", "#EDE9FE"),
            pillOption("deploy", st["hasDeploy"], "toggle_deploy", empty, "#6D28D9", "#EDE9FE")
          ], mainSize: "max", gap: 8),
          ui.sizedBox(height: 10),
          ui.row([
            statTile("الأعلام النشطة", "{perms.names}", "#F8FAFC", "#E2E8F0", "#0F172A", isLtrValue: true),
            statTile("صلاحية admin؟", if isAdmin: "نعم (كاملة) ✅" else: "لا (جزئية)", if isAdmin: "#ECFDF5" else: "#FFFBEB", if isAdmin: "#A7F3D0" else: "#FDE68A", if isAdmin: "#047857" else: "#B45309", isLtrValue: false)
          ], mainSize: "max", gap: 8)
        ])
      ),
      ui.sizedBox(height: 12),
      ui.box(
        px: 14,
        py: 14,
        radius: 18,
        bg: "#FFFFFF",
        borderColor: "#E2E8F0",
        borderWidth: 1,
        shadowColor: "#100F172A",
        shadowBlur: 10,
        child: ui.column([
          ui.text("التقابل ثنائي الاتجاه ({ltr('bijection')})", size: 15, bold: true, color: "#0F172A"),
          ui.sizedBox(height: 9),
          ui.row([
            pillOption("200", code == 200, "set_code", c200, "#1D4ED8", "#DBEAFE"),
            pillOption("201", code == 201, "set_code", c201, "#1D4ED8", "#DBEAFE"),
            pillOption("404", code == 404, "set_code", c404, "#1D4ED8", "#DBEAFE"),
            pillOption("500", code == 500, "set_code", c500, "#1D4ED8", "#DBEAFE")
          ], mainSize: "max", gap: 6),
          ui.sizedBox(height: 10),
          ui.row([
            statTile(ltr("toLabel({code})"), "{lbl}", "#EFF6FF", "#BFDBFE", "#1D4ED8"),
            statTile(ltr("toCode('{lbl}')"), "{backCode}", "#ECFDF5", "#A7F3D0", "#047857")
          ], mainSize: "max", gap: 8)
        ])
      ),
      ui.sizedBox(height: 12),
      ui.box(
        px: 14,
        py: 14,
        radius: 18,
        bg: "#FFFFFF",
        borderColor: "#E2E8F0",
        borderWidth: 1,
        shadowColor: "#100F172A",
        shadowBlur: 10,
        child: ui.column([
          ui.text("الاتحاد الحرفي ({ltr('type Env')})", size: 15, bold: true, color: "#0F172A"),
          ui.sizedBox(height: 3),
          ui.text("القيم المسموحة: {ltr('{Env.values}')}", size: 12, color: "#64748B"),
          ui.sizedBox(height: 9),
          ui.row([
            pillOption("dev", env == "dev", "set_env", eDev, "#0F766E", "#CCFBF1"),
            pillOption("staging", env == "staging", "set_env", eStg, "#0F766E", "#CCFBF1"),
            pillOption("prod", env == "prod", "set_env", ePrd, "#0F766E", "#CCFBF1")
          ], mainSize: "max", gap: 8)
        ])
      )
    ]

  if tab == 1:
    sample = st["rxSample"]
    dateRx = regex"^(?<year>\d{4})-(?<month>\d{2})-(?<day>\d{2})$"
    parsed = dateRx.parse(sample)
    patternText = r'regex"^(?<year>\d{4})-(?<month>\d{2})-(?<day>\d{2})$"'

    var statusBanner = ui.box(
      px: 12,
      py: 10,
      radius: 13,
      bg: "#FEF2F2",
      borderColor: "#FECACA",
      borderWidth: 1,
      child: ui.text("❌ المدخل لا يطابق صيغة التاريخ {ltr('YYYY-MM-DD')}", size: 13, bold: true, color: "#B91C1C")
    )
    var fieldsRow = []
    if parsed != null:
      statusBanner = ui.box(
        px: 12,
        py: 10,
        radius: 13,
        bg: "#ECFDF5",
        borderColor: "#A7F3D0",
        borderWidth: 1,
        child: ui.text("✅ تطابق تام — تم استخراج سجل مُنمّط مباشرة!", size: 13, bold: true, color: "#047857")
      )
      fieldsRow = [
        ui.sizedBox(height: 10),
        ui.row([
          statTile("السنة (year)", "{parsed.year}", "#EFF6FF", "#BFDBFE", "#1D4ED8"),
          statTile("الشهر (month)", "{parsed.month}", "#F0FDF4", "#BBF7D0", "#047857"),
          statTile("اليوم (day)", "{parsed.day}", "#F5F3FF", "#DDD6FE", "#6D28D9")
        ], mainSize: "max", gap: 8)
      ]

    s1 = map:
      "sample": "2026-12-09"
    s2 = map:
      "sample": "1999-07-21"
    s3 = map:
      "sample": "not-a-date"

    content = [
      heroCard(
        "search",
        "التعبيرات النمطية الموثّقة ({ltr('regex')})",
        "تُفحص وقت الترجمة وتُعيد سجلاً بحقول مسمّاة بلا تحويل يدوي",
        "#ECFEFF",
        "#EFF6FF",
        "#BAE6FD",
        "#0369A1",
        "#E0F2FE"
      ),
      ui.sizedBox(height: 12),
      ui.box(
        px: 14,
        py: 14,
        radius: 18,
        bg: "#FFFFFF",
        borderColor: "#E2E8F0",
        borderWidth: 1,
        shadowColor: "#100F172A",
        shadowBlur: 10,
        child: ui.column([
          ui.text("النمط المُعرّف", size: 13, bold: true, color: "#475569"),
          ui.sizedBox(height: 6),
          ui.box(
            px: 11,
            py: 9,
            radius: 11,
            bg: "#F8FAFC",
            borderColor: "#CBD5E1",
            borderWidth: 1,
            child: ui.ltr(ui.text(patternText, size: 12, bold: true, color: "#0F172A"))
          ),
          ui.sizedBox(height: 12),
          ui.text("اختر مدخلاً للاختبار (الحالي: {ltr(sample)})", size: 12, color: "#64748B"),
          ui.sizedBox(height: 8),
          ui.row([
            pillOption("2026-12-09", sample == "2026-12-09", "set_rx", s1, "#0369A1", "#E0F2FE"),
            pillOption("1999-07-21", sample == "1999-07-21", "set_rx", s2, "#0369A1", "#E0F2FE"),
            pillOption("not-a-date", sample == "not-a-date", "set_rx", s3, "#B91C1C", "#FEE2E2")
          ], mainSize: "max", gap: 6),
          ui.sizedBox(height: 12),
          statusBanner,
          ...fieldsRow
        ])
      )
    ]

  if tab == 2:
    id = 42
    name = "ليلى"
    role = "مهندسة"
    active = st["memberActive"]

    m1 = Member(:id, :name, :role)
    m2 = m1.copyWith(:active)
    m3 = Member:
      :id
      :name
      role: "قائدة فريق"
    badge = (:id, :name)
    mixed = (99, :name, :role)

    content = [
      heroCard(
        "code",
        "اختصار {ltr(':name')} الموحّد (أقصر 65% من دارت)",
        "لا داعي لتكرار {ltr('id: id, name: name')} في الاستدعاءات أو الكتل أو السجلات",
        "#ECFDF5",
        "#F0FDF4",
        "#A7F3D0",
        "#047857",
        "#D1FAE5"
      ),
      ui.sizedBox(height: 12),
      ui.box(
        px: 14,
        py: 14,
        radius: 18,
        bg: "#FFFFFF",
        borderColor: "#E2E8F0",
        borderWidth: 1,
        shadowColor: "#100F172A",
        shadowBlur: 10,
        child: ui.column([
          ui.button(
            if active: "إيقاف الحالة عبر {ltr('copyWith(:active)')}" else: "تفعيل الحالة عبر {ltr('copyWith(:active)')}",
            onTap: "toggle_active",
            primary: true,
            fullWidth: true
          ),
          ui.sizedBox(height: 12),
          codeDemoRow("1) البناء المختصر", "Member(:id, :name, :role)", "{ltr('#{m1.id}')} · {m1.name} · {m1.role}"),
          ui.sizedBox(height: 8),
          codeDemoRow("2) النسخ المختصر", "m1.copyWith(:active)", if m2.active: "{ltr('active = true')} ✅" else: "{ltr('active = false')} ⏸"),
          ui.sizedBox(height: 8),
          codeDemoRow("3) الكتلة المُزاحة", "Member:  :id  /  :name  /  role: \"قائدة فريق\"", "{ltr('#{m3.id}')} · {m3.name} · {m3.role}"),
          ui.sizedBox(height: 8),
          codeDemoRow("4) السجل المُسمّى", "badge = (:id, :name)", "{ltr('id={badge.id}')} · {badge.name}"),
          ui.sizedBox(height: 8),
          codeDemoRow("5) السجل المختلط", "mixed = (99, :name, :role)", "{ltr('#{mixed.$1}')} · {mixed.name} · {mixed.role}")
        ])
      )
    ]

  t0 = map:
    "index": 0
  t1 = map:
    "index": 1
  t2 = map:
    "index": 2

  return ui.page(
    title: "قواعد قدس",
    subtitle: "الأعلام والتقابل والاختصار",
    theme: "light",
    bg: "#F8FAFC",
    rtl: true,
    scroll: true,
    body: ui.column([
      ui.box(
        padding: 4,
        radius: 14,
        bg: "#E2E8F0",
        child: ui.row([
          segTab("الأعلام والتقابل", tab == 0, "set_tab", t0, "#6D28D9"),
          segTab(ltr("regex"), tab == 1, "set_tab", t1, "#0369A1"),
          segTab("اختصار {ltr(':name')}", tab == 2, "set_tab", t2, "#047857")
        ], mainSize: "max", gap: 4)
      ),
      ui.sizedBox(height: 12),
      ...content
    ])
  )
''');

final String concurrencyIsolateLabSource = _injectLtrHelper(r'''
use quds:ui as ui

ltr(s: String) -> String = "__LRI__{s}__PDI__"

fetchNode(name: String, delayMs: int) async -> String:
  await Future.delayed(Duration(milliseconds: delayMs))
  return "{name} ({delayMs}ms)"

checkService(name: String, healthy: bool) async -> String:
  await Future.delayed(Duration(milliseconds: 8))
  if not healthy:
    throw "{name} timeout"
  return "{name} OK"

countPrimes(limit: int) -> int:
  var count = 0
  var n = 2
  while n <= limit:
    var prime = true
    var d = 2
    while d * d <= n:
      if n % d == 0:
        prime = false
        break
      d += 1
    if prime:
      count += 1
    n += 1
  return count

heroCard(iconName: String, title: String, subtitle: String, c1: String, c2: String, border: String, accent: String, badgeBg: String) -> Map:
  return ui.box(
    px: 14,
    py: 12,
    radius: 18,
    gradient: [c1, c2],
    borderColor: border,
    borderWidth: 1,
    child: ui.row([
      ui.box(
        width: 40,
        height: 40,
        radius: 12,
        bg: badgeBg,
        align: "center",
        child: ui.icon(iconName, size: 22, color: accent)
      ),
      ui.expanded(
        child: ui.column([
          ui.text(title, size: 14, bold: true, color: accent),
          ui.sizedBox(height: 2),
          ui.text(subtitle, size: 12, color: "#475569")
        ], crossAlign: "start")
      )
    ], mainSize: "max", gap: 12)
  )

segTab(caption: String, iconName: String, active: bool, action: String, payload: Map, accent: String) -> Map:
  return ui.expanded(
    child: ui.box(
      px: 8,
      py: 9,
      radius: 11,
      bg: if active: "#FFFFFF" else: "#00000000",
      shadowColor: if active: "#1A0F172A" else: null,
      shadowBlur: 8,
      align: "center",
      onTap: action,
      payload: payload,
      child: ui.row([
        ui.icon(iconName, size: 16, color: if active: accent else: "#64748B"),
        ui.ltr(ui.text(caption, size: 12, bold: active, color: if active: accent else: "#64748B"))
      ], align: "center", gap: 6)
    )
  )

pillOption(caption: String, active: bool, action: String, payload: Map, accent: String, softBg: String) -> Map:
  return ui.expanded(
    child: ui.box(
      px: 6,
      py: 8,
      radius: 11,
      bg: if active: softBg else: "#F8FAFC",
      borderColor: if active: accent else: "#E2E8F0",
      borderWidth: if active: 1.5 else: 1.0,
      align: "center",
      onTap: action,
      payload: payload,
      child: ui.text(caption, size: 12, bold: active, color: if active: accent else: "#475569")
    )
  )

statTile(caption: String, value: String, bg: String, border: String, accent: String) -> Map:
  return ui.expanded(
    child: ui.box(
      px: 12,
      py: 10,
      radius: 14,
      bg: bg,
      borderColor: border,
      borderWidth: 1,
      child: ui.column([
        ui.text(caption, size: 11, color: "#64748B", bold: true),
        ui.sizedBox(height: 4),
        ui.ltr(ui.text(value, size: 16, bold: true, color: accent, tabular: true))
      ], crossAlign: "start")
    )
  )

serviceRow(name: String, status: String, isOk: bool) -> Map:
  return ui.box(
    px: 12,
    py: 10,
    radius: 13,
    bg: if isOk: "#F0FDF4" else: "#FEF2F2",
    borderColor: if isOk: "#BBF7D0" else: "#FECACA",
    borderWidth: 1,
    child: ui.row([
      ui.icon(if isOk: "check" else: "error", size: 18, color: if isOk: "#047857" else: "#B91C1C"),
      ui.text(name, size: 13, bold: true, color: "#0F172A"),
      ui.spacer(),
      ui.flexible(child: ui.ltr(ui.text(status, size: 12, bold: true, color: if isOk: "#047857" else: "#B91C1C")))
    ], mainSize: "max", gap: 6)
  )

ensureState(st: Map) -> Map:
  if st["tab"] == null:
    st["tab"] = 0
  if st["raceRan"] == null:
    st["raceRan"] = false
  if st["raceWinner"] == null:
    st["raceWinner"] = "—"
  if st["s1"] == null:
    st["s1"] = "—"
  if st["s2"] == null:
    st["s2"] = "—"
  if st["s3"] == null:
    st["s3"] = "—"
  if st["ok1"] == null:
    st["ok1"] = true
  if st["ok2"] == null:
    st["ok2"] = true
  if st["ok3"] == null:
    st["ok3"] = true
  if st["primeLimit"] == null:
    st["primeLimit"] = 2000
  if st["primeCount"] == null:
    st["primeCount"] = 0
  if st["isoRan"] == null:
    st["isoRan"] = false
  return st

onAction(action: String, st: Map, payload: Map) async -> Map:
  ensureState(st)
  if action == "set_tab":
    st["tab"] = payload["index"]
    return st

  if action == "run_race_settled":
    winner = await race:
      fetchNode("Edge Cache", 12)
      fetchNode("Primary DB", 45)
      fetchNode("Backup Replica", 80)
    st["raceWinner"] = winner
    st["raceRan"] = true

    (r1, r2, r3) = await settled:
      checkService("Auth", true)
      checkService("Billing", false)
      checkService("Search", true)
    st["ok1"] = r1.isOk
    st["ok2"] = r2.isOk
    st["ok3"] = r3.isOk
    st["s1"] = if r1.isOk: "OK · {r1.value}" else: "ERR · {r1.error}"
    st["s2"] = if r2.isOk: "OK · {r2.value}" else: "ERR · {r2.error}"
    st["s3"] = if r3.isOk: "OK · {r3.value}" else: "ERR · {r3.error}"
    return st

  if action == "set_limit":
    st["primeLimit"] = payload["limit"]
    return st

  if action == "run_isolate":
    lim = st["primeLimit"]
    found = await isolate:
      countPrimes(lim)
    st["primeCount"] = found
    st["isoRan"] = true
    return st

  return st

render(st: Map) -> Map:
  ensureState(st)
  tab = st["tab"]
  var content = []

  if tab == 0:
    var raceResults = []
    if st["raceRan"]:
      raceResults = [
        ui.sizedBox(height: 12),
        ui.box(
          px: 14,
          py: 12,
          radius: 14,
          bg: "#ECFDF5",
          borderColor: "#6EE7B7",
          borderWidth: 1,
          child: ui.row([
            ui.icon("trophy", size: 20, color: "#047857"),
            ui.text("الفائز في السباق", size: 13, bold: true, color: "#065F46"),
            ui.spacer(),
            ui.ltr(ui.text(st["raceWinner"], size: 14, bold: true, color: "#047857"))
          ], mainSize: "max", gap: 6)
        ),
        ui.sizedBox(height: 10),
        ui.bar(value: 0.15, label: ltr("Edge Cache · 12ms"), color: "#10B981", height: 9),
        ui.sizedBox(height: 7),
        ui.bar(value: 0.56, label: ltr("Primary DB · 45ms"), color: "#3B82F6", height: 9),
        ui.sizedBox(height: 7),
        ui.bar(value: 1.0, label: ltr("Backup Replica · 80ms"), color: "#94A3B8", height: 9),
        ui.sizedBox(height: 12),
        ui.divider(),
        ui.sizedBox(height: 10),
        ui.text("نتائج {ltr('await settled:')} (لا تتوقف عند فشل خدمة)", size: 13, bold: true, color: "#334155"),
        ui.sizedBox(height: 8),
        serviceRow("خدمة المصادقة", st["s1"], st["ok1"]),
        ui.sizedBox(height: 6),
        serviceRow("خدمة الفوترة", st["s2"], st["ok2"]),
        ui.sizedBox(height: 6),
        serviceRow("خدمة البحث", st["s3"], st["ok3"])
      ]

    content = [
      heroCard(
        "bolt",
        "التزامن المُهيكل في قدس",
        "{ltr('await race:')} للأسرع · {ltr('await settled:')} لجمع كل النتائج كـ {ltr('Result')}",
        "#EFF6FF",
        "#F0FDF4",
        "#BFDBFE",
        "#1D4ED8",
        "#DBEAFE"
      ),
      ui.sizedBox(height: 12),
      ui.box(
        px: 14,
        py: 14,
        radius: 18,
        bg: "#FFFFFF",
        borderColor: "#E2E8F0",
        borderWidth: 1,
        shadowColor: "#100F172A",
        shadowBlur: 10,
        child: ui.column([
          ui.button("تشغيل السباق وفحص الخدمات", icon: "play", onTap: "run_race_settled", primary: true, fullWidth: true),
          ...raceResults
        ])
      )
    ]

  if tab == 1:
    lim = st["primeLimit"]
    l1 = map:
      "limit": 1000
    l2 = map:
      "limit": 2000
    l3 = map:
      "limit": 5000

    var isoWidgets = []
    if st["isoRan"]:
      isoWidgets = [
        ui.sizedBox(height: 12),
        ui.box(
          px: 12,
          py: 10,
          radius: 13,
          bg: "#ECFDF5",
          borderColor: "#A7F3D0",
          borderWidth: 1,
          child: ui.text("✅ اكتمل الحساب في خيط معزول دون تجميد الواجهة", size: 13, bold: true, color: "#047857")
        ),
        ui.sizedBox(height: 10),
        ui.row([
          statTile("الحد الأقصى", "{lim}", "#EFF6FF", "#BFDBFE", "#1D4ED8"),
          statTile("الأعداد الأولية", "{st['primeCount']}", "#F0FDF4", "#BBF7D0", "#047857")
        ], mainSize: "max", gap: 8)
      ]

    content = [
      heroCard(
        "cpu",
        "العزل المتوازي ({ltr('await isolate:')})",
        "تنفيذ المهام الثقيلة في معالج منفصل مع فحص قابلية الإرسال وقت الترجمة",
        "#F0FDF4",
        "#ECFEFF",
        "#A7F3D0",
        "#0F766E",
        "#CCFBF1"
      ),
      ui.sizedBox(height: 12),
      ui.box(
        px: 14,
        py: 14,
        radius: 18,
        bg: "#FFFFFF",
        borderColor: "#E2E8F0",
        borderWidth: 1,
        shadowColor: "#100F172A",
        shadowBlur: 10,
        child: ui.column([
          ui.text("اختر نطاق حساب الأعداد الأولية", size: 14, bold: true, color: "#0F172A"),
          ui.sizedBox(height: 9),
          ui.row([
            pillOption("حتى 1000", lim == 1000, "set_limit", l1, "#0F766E", "#CCFBF1"),
            pillOption("حتى 2000", lim == 2000, "set_limit", l2, "#0F766E", "#CCFBF1"),
            pillOption("حتى 5000", lim == 5000, "set_limit", l3, "#0F766E", "#CCFBF1")
          ], mainSize: "max", gap: 8),
          ui.sizedBox(height: 12),
          ui.button("حساب داخل {ltr('await isolate:')}", icon: "cpu", onTap: "run_isolate", primary: true, fullWidth: true),
          ...isoWidgets
        ])
      )
    ]

  t0 = map:
    "index": 0
  t1 = map:
    "index": 1

  return ui.page(
    title: "التزامن والعزل",
    subtitle: "السباق والنتائج والمعالجة",
    theme: "light",
    bg: "#F8FAFC",
    rtl: true,
    scroll: true,
    body: ui.column([
      ui.box(
        padding: 4,
        radius: 14,
        bg: "#E2E8F0",
        child: ui.row([
          segTab("race & settled", "bolt", tab == 0, "set_tab", t0, "#1D4ED8"),
          segTab("await isolate:", "cpu", tab == 1, "set_tab", t1, "#0F766E")
        ], mainSize: "max", gap: 4)
      ),
      ui.sizedBox(height: 12),
      ...content
    ])
  )
''');

void _collectTexts(Object? node, List<String> out) {
  if (node is Map) {
    final t = node['text'];
    if (t is String) out.add(t);
    final lbl = node['label'];
    if (lbl is String) out.add(lbl);
    for (final v in node.values) {
      _collectTexts(v, out);
    }
  } else if (node is List) {
    for (final v in node) {
      _collectTexts(v, out);
    }
  }
}

void _assertCleanTree(
  String id,
  Map<Object?, Object?> tree, {
  List<String> mustContain = const [],
  List<String> mustNotContain = const [],
}) {
  if (tree['theme'] != 'light') {
    throw StateError('$id page must set theme="light", got ${tree['theme']}');
  }
  final texts = <String>[];
  _collectTexts(tree, texts);
  final joined = texts.join('\n');
  if (joined.contains(r'\u2066') || joined.contains(r'\u2069')) {
    throw StateError('$id rendered literal \\u2066 or \\u2069!');
  }
  for (final req in mustContain) {
    if (!joined.contains(req)) {
      throw StateError('$id rendered UI missing expected "$req"');
    }
  }
  for (final bad in mustNotContain) {
    if (joined.contains(bad)) {
      throw StateError('$id rendered UI contains forbidden "$bad"');
    }
  }
}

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
  Map<int, ({List<String> mustContain, List<String> mustNotContain})>
      actionAssertions = const {},
}) async {
  if (iconBytes.length < 8 ||
      iconBytes[0] != 0x89 ||
      iconBytes[1] != 0x50 ||
      iconBytes[2] != 0x4E ||
      iconBytes[3] != 0x47) {
    throw StateError('Icon for $id is not a valid PNG!');
  }
  final manifest = QudsAppManifest(
    id: id,
    name: name,
    version: '1.1.0',
    description: description,
    entryPoint: 'main.quds',
    hostType: QudsRuntimeType.ui,
    requiredCapabilities: const ['quds:ui@1'],
    tags: const ['quds150-159', 'showcase'],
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
      _assertCleanTree(id, r0.uiTree as Map<Object?, Object?>);

      for (var i = 0; i < testActions.length; i++) {
        final (action, payload) = testActions[i];
        final actRes = await runner.dispatchAction(action, curState, payload);
        if (!actRes.ok || actRes.uiTree is! Map) {
          throw StateError('$id action "$action" failed: ${actRes.error}');
        }
        curState = actRes.state ?? curState;
        final check = actionAssertions[i];
        _assertCleanTree(
          id,
          actRes.uiTree as Map<Object?, Object?>,
          mustContain: check?.mustContain ?? const [],
          mustNotContain: check?.mustNotContain ?? const [],
        );
      }
      stdout.writeln(
        '  LIVE VERIFIED $id v1.1.0 (${testActions.length} actions + UI assertions OK!)',
      );
    } finally {
      await runner.dispose();
    }
  } finally {
    tmpDir.deleteSync(recursive: true);
  }
}

Future<void> main() async {
  const scratch =
      '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13/scratch';
  final kp = generateEd25519KeyPair();
  final icon1 = File('$scratch/icon_exact_radix_light.png').readAsBytesSync();
  final icon2 = File('$scratch/icon_modern_syntax_light.png').readAsBytesSync();
  final icon3 = File('$scratch/icon_concurrency_light.png').readAsBytesSync();

  await buildAndVerify(
    id: 'org.quds.exact_radix_calc',
    name: 'حاسبة الأساسات',
    description:
        'النسخة 1.1: واجهة فاتحة احترافية مع عزل LTR دقيق للأرقام والكسور بالأساس 5 وأي أساس 2..36 والحساب المالي dec.',
    source: exactRadixCalcSource,
    iconBytes: icon1,
    outPath: '$scratch/quds_exact_radix_calc_v11.qapp',
    signingSeed: kp.seed,
    publicKey: kp.publicKey,
    testActions: [
      ('set_preset', {'id': 'base2'}),
      ('set_preset', {'id': 'base3'}),
      ('set_preset', {'id': 'base16'}),
      ('set_base', {'base': 2}),
      ('set_base', {'base': 5}),
      ('set_tab', {'index': 1}),
      ('inc_qty', {}),
      ('set_rounding', {'mode': 'halfAway'}),
      ('set_rounding', {'mode': 'floor'}),
    ],
    actionAssertions: {
      0: (mustContain: ['11011000.00_2'], mustNotContain: []),
      5: (mustContain: ['0.3', '19.99'], mustNotContain: []),
    },
  );

  await buildAndVerify(
    id: 'org.quds.modern_syntax_lab',
    name: 'قواعد قدس',
    description:
        'النسخة 1.1: واجهة فاتحة احترافية لـ flags وbijection والاتحادات الحرفية وregex الموثّق واختصار :name.',
    source: modernSyntaxLabSource,
    iconBytes: icon2,
    outPath: '$scratch/quds_modern_syntax_lab_v11.qapp',
    signingSeed: kp.seed,
    publicKey: kp.publicKey,
    testActions: [
      ('toggle_deploy', {}),
      ('set_code', {'code': 404}),
      ('set_env', {'env': 'staging'}),
      ('set_tab', {'index': 1}),
      ('set_rx', {'sample': '1999-07-21'}),
      ('set_rx', {'sample': 'not-a-date'}),
      ('set_tab', {'index': 2}),
      ('toggle_active', {}),
    ],
    actionAssertions: {
      3: (
        mustContain: [r'\d{4}', r'\d{2}', '2026', '12', '09'],
        mustNotContain: [r'\d4', r'\d2'],
      ),
      4: (mustContain: ['1999', '07', '21'], mustNotContain: []),
      6: (mustContain: ['Member(:id, :name, :role)'], mustNotContain: []),
    },
  );

  await buildAndVerify(
    id: 'org.quds.concurrency_isolate_lab',
    name: 'التزامن والعزل',
    description:
        'النسخة 1.1: واجهة فاتحة احترافية لتجربة await race: وawait settled: وawait isolate: مع أشرطة قياس واضحة.',
    source: concurrencyIsolateLabSource,
    iconBytes: icon3,
    outPath: '$scratch/quds_concurrency_isolate_lab_v11.qapp',
    signingSeed: kp.seed,
    publicKey: kp.publicKey,
    testActions: [
      ('run_race_settled', {}),
      ('set_tab', {'index': 1}),
      ('set_limit', {'limit': 1000}),
      ('run_isolate', {}),
    ],
    actionAssertions: {
      0: (
        mustContain: ['Edge Cache (12ms)', 'OK', 'ERR'],
        mustNotContain: [],
      ),
      3: (mustContain: ['168'], mustNotContain: []),
    },
  );

  stdout.writeln('\nALL 3 v1.1.0 LIGHT-POLISHED .QAPP APPS BUILT & LIVE-VERIFIED!');
}
