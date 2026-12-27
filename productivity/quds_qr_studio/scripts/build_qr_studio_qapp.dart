import 'dart:io';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';
import 'package:quds/src/qapp_pub_bundler.dart';

const String _lri = '\u2066';
const String _pdi = '\u2069';

String _injectLtr(String src) =>
    src.replaceAll('__LRI__', _lri).replaceAll('__PDI__', _pdi);

final String qrStudioMainSource = _injectLtr(r'''
use quds:ui as ui
use quds:workdir as wd
use package:qr/qr.dart
use package:shared_preferences/shared_preferences.dart as prefs
use package:share_plus/share_plus.dart as sharePlus
use package:flutter_local_notifications/flutter_local_notifications.dart as notifs
use package:device_info_plus/device_info_plus.dart as deviceInfo
use package:connectivity_plus/connectivity_plus.dart as connectivity
use package:permission_handler/permission_handler.dart as permHandler

ltr(s: String) -> String = "__LRI__{s}__PDI__"

# Compute & cache real ISO/IEC 18004 QR matrix using pub.dev `package:qr`
rebuildQrIfNeeded(st: Map) -> void:
  text = "{st['qrText']}"
  ecc = "{st['ecc']}"
  key = "{text}|{ecc}"
  if st["cachedKey"] == key and st["qrRows"] != null:
    return
  safeText = if text.trim().isEmpty: "https://quds-lang.dev" else: text
  var level = QrErrorCorrectLevel.M
  if ecc == "L":
    level = QrErrorCorrectLevel.L
  if ecc == "Q":
    level = QrErrorCorrectLevel.Q
  if ecc == "H":
    level = QrErrorCorrectLevel.H

  qrCode = QrCode.fromData(data: safeText, errorCorrectLevel: level)
  qrImg = QrImage.withMaskPattern(qrCode, 0)
  n = qrImg.moduleCount
  rows = []
  var darkTotal = 0
  for r in 0..<n:
    var rowStr = ""
    for c in 0..<n:
      if qrImg.isDark(r, c):
        rowStr = "{rowStr}1"
        darkTotal += 1
      else:
        rowStr = "{rowStr}0"
    rows.add(rowStr)

  st["cachedKey"] = key
  st["qrSize"] = n
  st["qrDark"] = darkTotal
  st["qrVersion"] = qrCode.typeNumber
  st["qrRows"] = rows

isFinderCell(r: int, c: int, n: int) -> bool:
  if r < 7 and c < 7:
    return true
  if r < 7 and c >= n - 7:
    return true
  if r >= n - 7 and c < 7:
    return true
  return false

addFinderEye(shapes: List, x0: double, y0: double, eyeColor: String, dotStyle: String) -> void:
  outerR = if dotStyle == "square": 0.0 else: 13.0
  midR = if dotStyle == "square": 0.0 else: 9.0
  innerR = if dotStyle == "square": 0.0 else: (if dotStyle == "dots": 14.0 else: 6.0)
  shapes.add(ui.drawRect(
    x: x0,
    y: y0,
    width: 7.0,
    height: 7.0,
    radius: outerR,
    color: eyeColor,
    fill: eyeColor,
    strokeWidth: 0.0
  ))
  shapes.add(ui.drawRect(
    x: x0 + 1.0,
    y: y0 + 1.0,
    width: 5.0,
    height: 5.0,
    radius: midR,
    color: "#FFFFFF",
    fill: "#FFFFFF",
    strokeWidth: 0.0
  ))
  shapes.add(ui.drawRect(
    x: x0 + 2.0,
    y: y0 + 2.0,
    width: 3.0,
    height: 3.0,
    radius: innerR,
    color: eyeColor,
    fill: eyeColor,
    strokeWidth: 0.0
  ))

buildQrShapes(st: Map, fgColor: String, eyeColor: String, dotStyle: String) -> List:
  rows = st["qrRows"]
  n = st["qrSize"]
  shapes = []
  if rows == null or n == null:
    return shapes

  # Crisp 3 seamless nested Finder Eyes (Top-Left, Top-Right, Bottom-Left)
  addFinderEye(shapes, 0.0, (n - 7) * 1.0, eyeColor, dotStyle)
  addFinderEye(shapes, (n - 7) * 1.0, (n - 7) * 1.0, eyeColor, dotStyle)
  addFinderEye(shapes, 0.0, 0.0, eyeColor, dotStyle)

  # Data & timing modules (skip finder cells to avoid cracks)
  for r in 0..<n:
    rowStr = "{rows[r]}"
    wy = (n - 1 - r) * 1.0
    for c in 0..<n:
      if isFinderCell(r, c, n):
        continue
      ch = rowStr.substring(c, c + 1)
      if ch == "1":
        wx = c * 1.0
        if dotStyle == "dots":
          shapes.add(ui.drawCircle(
            cx: wx + 0.5,
            cy: wy + 0.5,
            radius: 0.42,
            color: fgColor,
            fill: fgColor,
            strokeWidth: 0.0
          ))
        else:
          rad = if dotStyle == "rounded": 2.4 else: 0.0
          pad = if dotStyle == "rounded": 0.07 else: 0.0
          sz = 1.0 - pad * 2.0
          shapes.add(ui.drawRect(
            x: wx + pad,
            y: wy + pad,
            width: sz,
            height: sz,
            radius: rad,
            color: fgColor,
            fill: fgColor,
            strokeWidth: 0.0
          ))
  return shapes

buildQrSvg(st: Map, fgColor: String, eyeColor: String) -> String:
  rows = st["qrRows"]
  n = st["qrSize"]
  vb = n + 4
  var svg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 {vb} {vb}' width='512' height='512'>"
  svg = "{svg}<rect width='{vb}' height='{vb}' rx='2' fill='#FFFFFF'/>"
  for r in 0..<n:
    rowStr = "{rows[r]}"
    for c in 0..<n:
      if rowStr.substring(c, c + 1) == "1":
        col = if isFinderCell(r, c, n): eyeColor else: fgColor
        rx = c + 2
        ry = r + 2
        svg = "{svg}<rect x='{rx}' y='{ry}' width='1' height='1' rx='0.22' fill='{col}'/>"
  svg = "{svg}</svg>"
  return svg

themePalette(themeId: String) -> Map:
  if themeId == "lavender":
    return map:
      "name": "لافندر"
      "c1": "#F5F3FF"
      "c2": "#EFF6FF"
      "border": "#C4B5FD"
      "accent": "#6D28D9"
      "badgeBg": "#EDE9FE"
      "fg": "#3B0764"
      "eye": "#7C3AED"
      "glow": "#287C3AED"
  if themeId == "sunset":
    return map:
      "name": "غروب"
      "c1": "#FFF7ED"
      "c2": "#FEF2F2"
      "border": "#FDBA74"
      "accent": "#C2410C"
      "badgeBg": "#FFEDD5"
      "fg": "#7C2D12"
      "eye": "#EA580C"
      "glow": "#28F97316"
  if themeId == "ocean":
    return map:
      "name": "سماوي"
      "c1": "#EFF6FF"
      "c2": "#ECFEFF"
      "border": "#93C5FD"
      "accent": "#1D4ED8"
      "badgeBg": "#DBEAFE"
      "fg": "#1E3A8A"
      "eye": "#2563EB"
      "glow": "#283B82F6"
  if themeId == "classic":
    return map:
      "name": "كلاسيكي"
      "c1": "#F8FAFC"
      "c2": "#F1F5F9"
      "border": "#CBD5E1"
      "accent": "#0F172A"
      "badgeBg": "#E2E8F0"
      "fg": "#0F172A"
      "eye": "#0F172A"
      "glow": "#200F172A"
  return map:
    "name": "زمردي"
    "c1": "#ECFDF5"
    "c2": "#ECFEFF"
    "border": "#6EE7B7"
    "accent": "#0F766E"
    "badgeBg": "#CCFBF1"
    "fg": "#064E3B"
    "eye": "#0D9488"
    "glow": "#2810B981"

nextThemeId(cur: String) -> String:
  if cur == "mint":
    return "lavender"
  if cur == "lavender":
    return "sunset"
  if cur == "sunset":
    return "ocean"
  if cur == "ocean":
    return "classic"
  return "mint"

animConfig(animId: String) -> Map:
  if animId == "dissolve":
    return map:
      "name": "حائط يذوب"
      "preset": "dissolve"
      "curve": "easeOutCubic"
      "durationMs": 580
      "boxCurve": "easeOutCubic"
  if animId == "blinds":
    return map:
      "name": "شرائح ستارة"
      "preset": "blinds"
      "curve": "easeOutCubic"
      "durationMs": 520
      "boxCurve": "easeOutCubic"
  if animId == "iris":
    return map:
      "name": "عدسة دائرية"
      "preset": "iris"
      "curve": "easeOutCubic"
      "durationMs": 480
      "boxCurve": "easeOutBack"
  if animId == "flip3d":
    return map:
      "name": "قلب ثلاثي 3D"
      "preset": "flip3d"
      "curve": "easeOutBack"
      "durationMs": 520
      "boxCurve": "easeOutBack"
  if animId == "wave":
    return map:
      "name": "موجة سائلة"
      "preset": "wave"
      "curve": "easeOutCubic"
      "durationMs": 560
      "boxCurve": "easeOutCubic"
  return map:
    "name": "ستارة تفتح"
    "preset": "curtain"
    "curve": "easeOutCubic"
    "durationMs": 520
    "boxCurve": "easeOutCubic"

pillBtn(caption: String, active: bool, action: String, payload: Map, accent: String, softBg: String, boxCurve: String) -> Map:
  return ui.expanded(
    child: ui.animatedBox(
      durationMs: 240,
      curve: boxCurve,
      px: 5,
      py: 8,
      radius: 11,
      bg: if active: softBg else: "#F8FAFC",
      borderColor: if active: accent else: "#E2E8F0",
      borderWidth: if active: 1.6 else: 1.0,
      align: "center",
      onTap: action,
      payload: payload,
      child: ui.text(caption, size: 11, bold: active, color: if active: accent else: "#475569", maxLines: 1)
    )
  )

actionTile(caption: String, iconName: String, action: String, filled: bool, accent: String, softBg: String) -> Map:
  return ui.expanded(
    child: ui.animatedBox(
      durationMs: 220,
      curve: "easeOutCubic",
      px: 8,
      py: 11,
      radius: 13,
      bg: if filled: accent else: softBg,
      borderColor: if filled: accent else: "#CBD5E1",
      borderWidth: if filled: 0.0 else: 1.0,
      align: "center",
      onTap: action,
      child: ui.row([
        ui.icon(iconName, size: 15, color: if filled: "#FFFFFF" else: accent),
        ui.text(caption, size: 12, bold: true, color: if filled: "#FFFFFF" else: accent, maxLines: 1)
      ], align: "center", gap: 5)
    )
  )

colorDot(themeId: String, swatchColor: String, active: bool, boxCurve: String) -> Map:
  p = map:
    "theme": themeId
  return ui.expanded(
    child: ui.animatedBox(
      durationMs: 280,
      curve: boxCurve,
      py: 8,
      radius: 12,
      bg: if active: "#FFFFFF" else: "#F8FAFC",
      borderColor: if active: swatchColor else: "#E2E8F0",
      borderWidth: if active: 2.0 else: 1.0,
      shadowColor: if active: "#1A0F172A" else: null,
      shadowBlur: if active: 8 else: 0,
      align: "center",
      onTap: "set_theme",
      payload: p,
      child: ui.animatedBox(
        durationMs: 280,
        curve: boxCurve,
        width: if active: 24 else: 18,
        height: if active: 24 else: 18,
        circle: true,
        bg: swatchColor
      )
    )
  )

miniStat(caption: String, value: String, bg: String, border: String, accent: String) -> Map:
  return ui.expanded(
    child: ui.box(
      px: 10,
      py: 9,
      radius: 13,
      bg: bg,
      borderColor: border,
      borderWidth: 1,
      child: ui.column([
        ui.text(caption, size: 10, color: "#64748B", bold: true),
        ui.sizedBox(height: 3),
        ui.ltr(ui.text(value, size: 13, bold: true, color: accent, tabular: true, maxLines: 1))
      ], crossAlign: "start")
    )
  )

permRow(capId: String, title: String, iconName: String, permMap: Map, accent: String, softBg: String) -> Map:
  info = permMap[capId]
  var hostOk = false
  var osOk = false
  if info != null:
    hostOk = info["hostGranted"] == true
    osOk = info["osGranted"] == true
  bothOk = hostOk and osOk
  reqPayload = map:
    "capability": capId
    "title": title
  return ui.box(
    px: 11,
    py: 10,
    radius: 13,
    bg: if bothOk: "#F0FDF4" else: "#F8FAFC",
    borderColor: if bothOk: "#86EFAC" else: "#E2E8F0",
    borderWidth: 1,
    child: ui.row([
      ui.box(
        width: 34,
        height: 34,
        radius: 10,
        bg: if bothOk: "#DCFCE7" else: softBg,
        align: "center",
        child: ui.icon(iconName, size: 18, color: if bothOk: "#15803D" else: accent)
      ),
      ui.expanded(
        child: ui.column([
          ui.text(title, size: 12, bold: true, color: "#0F172A"),
          ui.sizedBox(height: 2),
          ui.text(
            if bothOk: "الحزمة ✅ · النظام ✅" else: (if hostOk: "الحزمة ✅ · النظام غير مفعّل ⚠️" else: "الحزمة غير مفعّلة · اضغط للطلب"),
            size: 10,
            color: if bothOk: "#15803D" else: "#B45309",
            bold: true
          )
        ], crossAlign: "start")
      ),
      ui.box(
        px: 10,
        py: 7,
        radius: 10,
        bg: if bothOk: "#DCFCE7" else: accent,
        onTap: "request_perm",
        payload: reqPayload,
        child: ui.text(
          if bothOk: "مفعّلة" else: "طلب",
          size: 11,
          bold: true,
          color: if bothOk: "#15803D" else: "#FFFFFF"
        )
      )
    ], mainSize: "max", gap: 9)
  )

parseSavedList(raw: String) -> List:
  out = []
  if raw.trim().isEmpty:
    return out
  parts = raw.split("\n")
  for line in parts:
    t = line.trim()
    if t.isNotEmpty:
      out.add(t)
  return out

joinSavedList(items: List) -> String:
  var out = ""
  for i in 0..<items.length:
    if i > 0:
      out = "{out}\n"
    out = "{out}{items[i]}"
  return out

refreshPermStatuses(st: Map) async -> void:
  pMap = map:
    "notifications": await permHandler.status("notifications")
    "camera": await permHandler.status("camera")
    "location.foreground": await permHandler.status("location.foreground")
    "microphone": await permHandler.status("microphone")
  st["permStatuses"] = pMap

buildNotifActions() -> List:
  a1 = map:
    "id": "open_favorites"
    "label": "فتح المفضّلة"
  a2 = map:
    "id": "cycle_theme"
    "label": "تغيير اللون"
  a3 = map:
    "id": "trigger_curtain"
    "label": "حركة ستارة"
  return [a1, a2, a3]

sendRichQrNotification(st: Map, notifId: int, title: String, body: String) async -> Map:
  stCheck = await permHandler.status("notifications")
  if stCheck["granted"] != true:
    await permHandler.request("notifications", reason: "لعرض إشعارات ستوديو QR بأيقونة الحزمة وأزرار التفاعل السريع داخل النظام.")
  tapPayload = map:
    "source": "notification_tap"
  return await notifs.show(
    notifId,
    title,
    body,
    action: "open_favorites",
    payload: tapPayload,
    actions: buildNotifActions()
  )

ensureState(st: Map) -> Map:
  if st["tab"] == null:
    st["tab"] = 0
  if st["preset"] == null:
    st["preset"] = "quds"
  if st["qrText"] == null:
    st["qrText"] = "https://mohammedasaadasaad.github.io/quds_lang/"
  if st["qrTitle"] == null:
    st["qrTitle"] = "موقع لغة قدس"
  if st["theme"] == null:
    st["theme"] = "mint"
  if st["dotStyle"] == null:
    st["dotStyle"] = "rounded"
  if st["animStyle"] == null:
    st["animStyle"] = "curtain"
  if st["tabAnimCustom"] == null:
    st["tabAnimCustom"] = true
  if st["ecc"] == null:
    st["ecc"] = "M"
  if st["cardRadius"] == null:
    st["cardRadius"] = 22
  if st["animNonce"] == null:
    st["animNonce"] = 0
  if st["savedItems"] == null:
    st["savedItems"] = []
  if st["prefsLoaded"] == null:
    st["prefsLoaded"] = false
  if st["toast"] == null:
    st["toast"] = ""
  if st["toastTone"] == null:
    st["toastTone"] = "info"
  if st["exportedPath"] == null:
    st["exportedPath"] = ""
  if st["deviceSummary"] == null:
    st["deviceSummary"] = "اضغط «إرسال إشعار تفاعلي» لتجربة أيقونة الحزمة والأزرار!"
  if st["netStatus"] == null:
    st["netStatus"] = "—"
  if st["osName"] == null:
    st["osName"] = "—"
  if st["permStatuses"] == null:
    st["permStatuses"] = Map()
  rebuildQrIfNeeded(st)
  return st

onAction(action: String, st: Map, payload: Map) async -> Map:
  ensureState(st)

  if st["prefsLoaded"] != true:
    savedRaw = await prefs.getString("qr_favorites_v1")
    if savedRaw != null:
      st["savedItems"] = parseSavedList("{savedRaw}")
    st["prefsLoaded"] = true

  if action == "set_tab":
    st["tab"] = payload["index"]
    if st["tab"] == 2:
      dInfo = await deviceInfo.deviceInfo()
      nInfo = await connectivity.checkConnectivity()
      st["osName"] = "{dInfo['platform'] ?? dInfo['os'] ?? 'Quds Runtime'}"
      st["netStatus"] = "{nInfo['status'] ?? (if nInfo['connected'] == true: 'متصل ✅' else: 'غير متصل')}"
      await refreshPermStatuses(st)
    return st

  if action == "open_favorites" or action == "_notification_tap":
    st["tab"] = 1
    st["toast"] = "🔔 تم الفتح مباشرة من الإشعار إلى تبويب المفضّلة!"
    st["toastTone"] = "success"
    return st

  if action == "cycle_theme":
    st["tab"] = 0
    st["theme"] = nextThemeId("{st['theme']}")
    st["animNonce"] = st["animNonce"] + 1
    pal = themePalette("{st['theme']}")
    st["toast"] = "🎨 تم تنفيذ أمر الإشعار: تغيير اللون إلى «{pal['name']}»!"
    st["toastTone"] = "success"
    return st

  if action == "trigger_curtain":
    st["tab"] = 0
    st["animStyle"] = "curtain"
    st["animNonce"] = st["animNonce"] + 1
    st["toast"] = "🎭 تم تنفيذ أمر الإشعار: تشغيل حركة الستارة المفتوحة!"
    st["toastTone"] = "info"
    return st

  if action == "set_preset":
    pid = "{payload['id']}"
    st["preset"] = pid
    if pid == "quds":
      st["qrTitle"] = "موقع لغة قدس"
      st["qrText"] = "https://mohammedasaadasaad.github.io/quds_lang/"
    if pid == "wifi":
      st["qrTitle"] = "شبكة Wi-Fi منزلية"
      st["qrText"] = "WIFI:T:WPA;S:QudsHome;P:welcome2026;;"
    if pid == "hello":
      st["qrTitle"] = "رسالة ترحيب"
      st["qrText"] = "مرحباً من ستوديو قدس التفاعلي!"
    if pid == "card":
      st["qrTitle"] = "بطاقة تواصل"
      st["qrText"] = "MECARD:N:Quds Developer;URL:https://quds-lang.dev;;"
    st["animNonce"] = st["animNonce"] + 1
    st["toast"] = ""
    rebuildQrIfNeeded(st)
    return st

  if action == "edit_text":
    val = "{payload['value'] ?? ''}"
    st["qrText"] = val
    st["qrTitle"] = "نص مخصص"
    st["preset"] = "custom"
    rebuildQrIfNeeded(st)
    return st

  if action == "set_theme":
    st["theme"] = "{payload['theme']}"
    st["animNonce"] = st["animNonce"] + 1
    return st

  if action == "set_dots":
    st["dotStyle"] = "{payload['style']}"
    st["animNonce"] = st["animNonce"] + 1
    return st

  if action == "set_anim":
    st["animStyle"] = "{payload['style']}"
    st["animNonce"] = st["animNonce"] + 1
    st["toast"] = "✨ حركة «{animConfig(st['animStyle'])['name']}» مفعّلة للبطاقة والتبويبات!"
    st["toastTone"] = "info"
    return st

  if action == "toggle_tab_anim":
    st["tabAnimCustom"] = payload["value"] == true
    return st

  if action == "set_ecc":
    st["ecc"] = "{payload['ecc']}"
    st["animNonce"] = st["animNonce"] + 1
    rebuildQrIfNeeded(st)
    return st

  if action == "set_radius":
    st["cardRadius"] = payload["value"]
    return st

  if action == "pulse_anim":
    st["animNonce"] = st["animNonce"] + 1
    st["toast"] = "✨ إعادة تشغيل حركة «{animConfig(st['animStyle'])['name']}»"
    st["toastTone"] = "info"
    return st

  if action == "save_favorite":
    items = st["savedItems"]
    entry = "{st['qrTitle']}|{st['qrText']}|{st['theme']}"
    var exists = false
    for it in items:
      if "{it}" == entry:
        exists = true
    if not exists:
      items.add(entry)
      st["savedItems"] = items
      await prefs.setString("qr_favorites_v1", joinSavedList(items))
    nRes = await sendRichQrNotification(
      st,
      101,
      "تم حفظ بطاقة QR — {st['qrTitle']}",
      "اضغط على الإشعار لفتح المفضّلة أو استخدم الأزرار السريعة بالأسفل!"
    )
    if nRes["ok"] == true:
      st["toast"] = "✅ تم الحفظ وإرسال إشعار بأيقونة الحزمة مع 3 أزرار تفاعلية!"
      st["toastTone"] = "success"
    else:
      st["toast"] = "✅ تم الحفظ! (امنح صلاحية الإشعارات لعرض الإشعار التفاعلي)"
      st["toastTone"] = "info"
    return st

  if action == "share_qr":
    await sharePlus.share("{st['qrText']}", subject: "{st['qrTitle']}")
    st["toast"] = "📋 تم نسخ/مشاركة محتوى QR عبر share_plus!"
    st["toastTone"] = "success"
    return st

  if action == "export_svg":
    pal = themePalette("{st['theme']}")
    svg = buildQrSvg(st, "{pal['fg']}", "{pal['eye']}")
    fname = "qr_export_{st['theme']}.svg"
    wd.writeText(fname, svg)
    st["exportedPath"] = fname
    st["toast"] = "💾 تم تصدير ملف SVG في مجلد العمل: {ltr(fname)}"
    st["toastTone"] = "success"
    return st

  if action == "load_favorite":
    raw = "{payload['entry']}"
    parts = raw.split("|")
    if parts.length >= 2:
      st["qrTitle"] = parts[0]
      st["qrText"] = parts[1]
      if parts.length >= 3:
        st["theme"] = parts[2]
      st["preset"] = "custom"
      st["tab"] = 0
      st["animNonce"] = st["animNonce"] + 1
      rebuildQrIfNeeded(st)
      st["toast"] = "✨ تم فتح البطاقة المحفوظة!"
      st["toastTone"] = "info"
    return st

  if action == "delete_favorite":
    idx = payload["index"]
    oldList = st["savedItems"]
    nextList = []
    for i in 0..<oldList.length:
      if i != idx:
        nextList.add(oldList[i])
    st["savedItems"] = nextList
    await prefs.setString("qr_favorites_v1", joinSavedList(nextList))
    st["toast"] = "تم حذف البطاقة من المفضّلة"
    st["toastTone"] = "info"
    return st

  if action == "request_perm":
    cap = "{payload['capability']}"
    capTitle = "{payload['title'] ?? cap}"
    res = await permHandler.request(cap, reason: "تطلب حزمة ستوديو QR صلاحية «{capTitle}»؛ وإذا لم تكن مفعّلة لمشغّل قدس سيطلبها من نظام أندرويد تلقائياً.")
    await refreshPermStatuses(st)
    if res["granted"] == true:
      st["toast"] = "✅ صلاحية «{capTitle}» مفعّلة الآن للحزمة والمشغّل!"
      st["toastTone"] = "success"
    else:
      st["toast"] = "🔐 تم إرسال طلب صلاحية «{capTitle}» إلى مشغّل قدس ونظام أندرويد"
      st["toastTone"] = "info"
    return st

  if action == "probe_host":
    dInfo = await deviceInfo.deviceInfo()
    nInfo = await connectivity.checkConnectivity()
    st["osName"] = "{dInfo['platform'] ?? dInfo['os'] ?? 'Quds Runtime'}"
    st["netStatus"] = "{nInfo['status'] ?? (if nInfo['connected'] == true: 'متصل ✅' else: 'غير متصل')}"
    await refreshPermStatuses(st)
    nRes = await sendRichQrNotification(
      st,
      102,
      "ستوديو QR الحيّ — إشعار تفاعلي",
      "جرّب الضغط على «تغيير اللون» أو «حركة ستارة» أو «فتح المفضّلة» لتنفيذها فوراً!"
    )
    if nRes["ok"] == true:
      st["deviceSummary"] = "تم إرسال الإشعار بأيقونة الحزمة و3 أزرار تفاعلية ✅"
      st["toast"] = "🔔 تم إرسال إشعار تفاعلي! اسحب شريط الإشعارات وجرّب الأزرار"
      st["toastTone"] = "success"
    else:
      st["deviceSummary"] = "تم طلب صلاحية الإشعارات من المشغّل والنظام 🔐"
      st["toast"] = "🔐 يرجى السماح بصلاحية الإشعارات في النافذة المنبثقة"
      st["toastTone"] = "info"
    return st

  return st

render(st: Map) -> Map:
  ensureState(st)
  tab = st["tab"]
  pal = themePalette("{st['theme']}")
  anim = animConfig("{st['animStyle']}")
  boxCurve = "{anim['boxCurve']}"
  accent = "{pal['accent']}"
  cardRad = st["cardRadius"]

  var toastWidgetList = []
  if "{st['toast']}".isNotEmpty:
    isOk = st["toastTone"] == "success"
    toastWidgetList = [
      ui.animatedBox(
        durationMs: 280,
        curve: "easeOutBack",
        px: 12,
        py: 9,
        radius: 12,
        bg: if isOk: "#ECFDF5" else: "#EFF6FF",
        borderColor: if isOk: "#A7F3D0" else: "#BFDBFE",
        borderWidth: 1,
        child: ui.text("{st['toast']}", size: 12, bold: true, color: if isOk: "#047857" else: "#1D4ED8")
      ),
      ui.sizedBox(height: 10)
    ]

  var tabBody = ui.column([])

  if tab == 0:
    shapes = buildQrShapes(st, "{pal['fg']}", "{pal['eye']}", "{st['dotStyle']}")
    n = st["qrSize"]
    qrStage = ui.transition(
      routeKey: "qr_{st['theme']}_{st['dotStyle']}_{st['animStyle']}_{st['animNonce']}",
      preset: "{anim['preset']}",
      curve: "{anim['curve']}",
      durationMs: anim["durationMs"],
      child: ui.animatedBox(
        durationMs: 360,
        curve: boxCurve,
        px: 14,
        py: 14,
        radius: cardRad,
        gradient: [pal["c1"], pal["c2"]],
        borderColor: pal["border"],
        borderWidth: 1.5,
        shadowColor: pal["glow"],
        shadowBlur: 18,
        child: ui.column([
          ui.row([
            ui.box(
              px: 10,
              py: 4,
              radius: 99,
              bg: pal["badgeBg"],
              child: ui.text("{st['qrTitle']}", size: 11, bold: true, color: accent)
            ),
            ui.spacer(),
            ui.ltr(ui.text("QR v{st['qrVersion']} · {n}×{n}", size: 11, bold: true, color: accent, tabular: true))
          ], mainSize: "max"),
          ui.sizedBox(height: 12),
          ui.animatedBox(
            durationMs: 320,
            curve: boxCurve,
            radius: if cardRad > 6: cardRad - 6 else: 6,
            bg: "#FFFFFF",
            borderColor: "#E2E8F0",
            borderWidth: 1,
            padding: 12,
            shadowColor: "#120F172A",
            shadowBlur: 10,
            child: ui.canvas(
              key: "qr_canvas_{st['theme']}_{st['dotStyle']}_{st['cachedKey']}",
              height: 244,
              bg: "#FFFFFF",
              xMin: -1.4,
              xMax: n + 1.4,
              yMin: -1.4,
              yMax: n + 1.4,
              lockAspect: true,
              showGrid: false,
              showAxes: false,
              interactive: false,
              showControls: false,
              showBounds: false,
              allowTrace: false,
              shapes: shapes
            )
          ),
          ui.sizedBox(height: 9),
          ui.text("رمز QR متناسق 1:1 بعيون مصمّمة — وجّه كاميرا أي هاتف للمسح الفوري!", size: 11, color: "#475569", align: "center")
        ])
      )
    )

    pQuds = map:
      "id": "quds"
    pWifi = map:
      "id": "wifi"
    pHello = map:
      "id": "hello"
    pCard = map:
      "id": "card"

    dSq = map:
      "style": "square"
    dRnd = map:
      "style": "rounded"
    dDot = map:
      "style": "dots"

    aCurtain = map:
      "style": "curtain"
    aDissolve = map:
      "style": "dissolve"
    aBlinds = map:
      "style": "blinds"
    aIris = map:
      "style": "iris"
    aFlip = map:
      "style": "flip3d"
    aWave = map:
      "style": "wave"

    eL = map:
      "ecc": "L"
    eM = map:
      "ecc": "M"
    eQ = map:
      "ecc": "Q"
    eH = map:
      "ecc": "H"

    tabBody = ui.column([
      qrStage,
      ui.sizedBox(height: 12),
      ui.box(
        px: 14,
        py: 12,
        radius: 18,
        bg: "#FFFFFF",
        borderColor: "#E2E8F0",
        borderWidth: 1,
        shadowColor: "#100F172A",
        shadowBlur: 10,
        child: ui.column([
          ui.row([
            actionTile("حفظ", "save", "save_favorite", true, accent, "{pal['badgeBg']}"),
            actionTile("مشاركة", "copy", "share_qr", false, accent, "{pal['badgeBg']}"),
            actionTile("SVG", "file", "export_svg", false, accent, "#F1F5F9")
          ], mainSize: "max", gap: 7),
          ui.sizedBox(height: 11),
          ui.text("قوالب سريعة للتجربة", size: 13, bold: true, color: "#0F172A"),
          ui.sizedBox(height: 7),
          ui.row([
            pillBtn("موقع قدس", st["preset"] == "quds", "set_preset", pQuds, accent, "{pal['badgeBg']}", boxCurve),
            pillBtn("Wi-Fi", st["preset"] == "wifi", "set_preset", pWifi, accent, "{pal['badgeBg']}", boxCurve),
            pillBtn("ترحيب", st["preset"] == "hello", "set_preset", pHello, accent, "{pal['badgeBg']}", boxCurve),
            pillBtn("بطاقة", st["preset"] == "card", "set_preset", pCard, accent, "{pal['badgeBg']}", boxCurve)
          ], mainSize: "max", gap: 5),
          ui.sizedBox(height: 10),
          ui.ltr(
            ui.textField(
              key: "qr_input",
              label: "رابط أو نص QR",
              hint: "https://example.com",
              value: "{st['qrText']}",
              onSubmit: "edit_text",
              onChanged: "edit_text",
              filled: true
            )
          )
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
            ui.icon("animation", size: 18, color: accent),
            ui.text("حركات الانتقال السينمائية والمظهر", size: 13.5, bold: true, color: "#0F172A"),
            ui.spacer(),
            ui.box(
              px: 10,
              py: 5,
              radius: 99,
              bg: pal["badgeBg"],
              onTap: "pulse_anim",
              child: ui.text("✨ جرّب", size: 11, bold: true, color: accent)
            )
          ], mainSize: "max", gap: 6),
          ui.sizedBox(height: 10),
          ui.text("حركة الانتقال المخصّصة ({anim['name']})", size: 12, color: "#64748B", bold: true),
          ui.sizedBox(height: 6),
          ui.row([
            pillBtn("🎭 ستارة", st["animStyle"] == "curtain", "set_anim", aCurtain, accent, "{pal['badgeBg']}", boxCurve),
            pillBtn("🧱 ذوبان", st["animStyle"] == "dissolve", "set_anim", aDissolve, accent, "{pal['badgeBg']}", boxCurve),
            pillBtn("🪟 شرائح", st["animStyle"] == "blinds", "set_anim", aBlinds, accent, "{pal['badgeBg']}", boxCurve)
          ], mainSize: "max", gap: 5),
          ui.sizedBox(height: 6),
          ui.row([
            pillBtn("⭕ عدسة", st["animStyle"] == "iris", "set_anim", aIris, accent, "{pal['badgeBg']}", boxCurve),
            pillBtn("🃏 قلب 3D", st["animStyle"] == "flip3d", "set_anim", aFlip, accent, "{pal['badgeBg']}", boxCurve),
            pillBtn("🌊 موجة", st["animStyle"] == "wave", "set_anim", aWave, accent, "{pal['badgeBg']}", boxCurve)
          ], mainSize: "max", gap: 5),
          ui.sizedBox(height: 6),
          ui.toggle(
            label: "تطبيق الحركة المخصّصة على التبويبات أيضاً",
            subtitle: "أوقفها للانزلاق الطبيعي عند السحب بين التبويبات",
            value: st["tabAnimCustom"] == true,
            activeColor: accent,
            onChanged: "toggle_tab_anim"
          ),
          ui.sizedBox(height: 8),
          ui.text("لون البطاقة ({pal['name']})", size: 12, color: "#64748B", bold: true),
          ui.sizedBox(height: 6),
          ui.row([
            colorDot("mint", "#0D9488", st["theme"] == "mint", boxCurve),
            colorDot("lavender", "#7C3AED", st["theme"] == "lavender", boxCurve),
            colorDot("sunset", "#EA580C", st["theme"] == "sunset", boxCurve),
            colorDot("ocean", "#2563EB", st["theme"] == "ocean", boxCurve),
            colorDot("classic", "#0F172A", st["theme"] == "classic", boxCurve)
          ], mainSize: "max", gap: 6),
          ui.sizedBox(height: 10),
          ui.text("نمط نقاط QR", size: 12, color: "#64748B", bold: true),
          ui.sizedBox(height: 6),
          ui.row([
            pillBtn("مربّع", st["dotStyle"] == "square", "set_dots", dSq, accent, "{pal['badgeBg']}", boxCurve),
            pillBtn("ناعم", st["dotStyle"] == "rounded", "set_dots", dRnd, accent, "{pal['badgeBg']}", boxCurve),
            pillBtn("لؤلؤي", st["dotStyle"] == "dots", "set_dots", dDot, accent, "{pal['badgeBg']}", boxCurve)
          ], mainSize: "max", gap: 6),
          ui.sizedBox(height: 10),
          ui.text("مستوى تصحيح الخطأ ({ltr('package:qr')})", size: 12, color: "#64748B", bold: true),
          ui.sizedBox(height: 6),
          ui.row([
            pillBtn("L (7%)", st["ecc"] == "L", "set_ecc", eL, accent, "{pal['badgeBg']}", boxCurve),
            pillBtn("M (15%)", st["ecc"] == "M", "set_ecc", eM, accent, "{pal['badgeBg']}", boxCurve),
            pillBtn("Q (25%)", st["ecc"] == "Q", "set_ecc", eQ, accent, "{pal['badgeBg']}", boxCurve),
            pillBtn("H (30%)", st["ecc"] == "H", "set_ecc", eH, accent, "{pal['badgeBg']}", boxCurve)
          ], mainSize: "max", gap: 5),
          ui.sizedBox(height: 8),
          ui.slider(
            key: "radius_slider",
            label: "نعومة حواف البطاقة ({cardRad}px)",
            value: cardRad,
            min: 8,
            max: 30,
            divisions: 11,
            onChanged: "set_radius"
          )
        ])
      )
    ])

  if tab == 1:
    items = st["savedItems"]
    var cards = []
    if items.length == 0:
      cards = [
        ui.box(
          px: 16,
          py: 24,
          radius: 18,
          bg: "#FFFFFF",
          borderColor: "#E2E8F0",
          borderWidth: 1,
          align: "center",
          child: ui.column([
            ui.icon("star", size: 32, color: "#94A3B8"),
            ui.sizedBox(height: 8),
            ui.text("لا توجد بطاقات محفوظة بعد", size: 14, bold: true, color: "#334155"),
            ui.sizedBox(height: 4),
            ui.text("اضغط «حفظ» من تبويب الاستوديو لحفظ البطاقة وإرسال إشعار بأزرار تفاعلية!", size: 12, color: "#64748B", align: "center")
          ], crossAlign: "center")
        )
      ]
    else:
      for i in 0..<items.length:
        raw = "{items[i]}"
        parts = raw.split("|")
        cTitle = if parts.length >= 1: parts[0] else: "بطاقة"
        cVal = if parts.length >= 2: parts[1] else: raw
        cTheme = if parts.length >= 3: parts[2] else: "mint"
        cPal = themePalette(cTheme)
        pLoad = map:
          "entry": raw
        pDel = map:
          "index": i
        cards.add(ui.box(
          px: 13,
          py: 12,
          radius: 16,
          bg: "#FFFFFF",
          borderColor: cPal["border"],
          borderWidth: 1.2,
          shadowColor: "#100F172A",
          shadowBlur: 8,
          child: ui.column([
            ui.row([
              ui.box(width: 10, height: 10, circle: true, bg: cPal["eye"]),
              ui.text(cTitle, size: 14, bold: true, color: "#0F172A"),
              ui.spacer(),
              ui.box(
                px: 9,
                py: 4,
                radius: 8,
                bg: cPal["badgeBg"],
                onTap: "load_favorite",
                payload: pLoad,
                child: ui.text("فتح", size: 11, bold: true, color: cPal["accent"])
              ),
              ui.box(
                px: 8,
                py: 4,
                radius: 8,
                bg: "#FEF2F2",
                onTap: "delete_favorite",
                payload: pDel,
                child: ui.text("حذف", size: 11, bold: true, color: "#B91C1C")
              )
            ], mainSize: "max", gap: 6),
            ui.sizedBox(height: 6),
            ui.ltr(ui.text(cVal, size: 12, color: "#475569", maxLines: 2))
          ], crossAlign: "start")
        ))
        cards.add(ui.sizedBox(height: 8))

    tabBody = ui.column([
      ui.box(
        px: 14,
        py: 12,
        radius: 16,
        gradient: [pal["c1"], pal["c2"]],
        borderColor: pal["border"],
        borderWidth: 1,
        child: ui.row([
          ui.icon("save", size: 22, color: accent),
          ui.expanded(
            child: ui.column([
              ui.text("المفضّلة الدائمة ({items.length})", size: 14, bold: true, color: accent),
              ui.text("محفوظة عبر {ltr('shared_preferences')} — ويمكن فتحها مباشرة من زر الإشعار!", size: 11, color: "#475569")
            ], crossAlign: "start")
          )
        ], mainSize: "max", gap: 10)
      ),
      ui.sizedBox(height: 12),
      ...cards
    ])

  if tab == 2:
    pMap = st["permStatuses"]
    tabBody = ui.column([
      ui.box(
        px: 14,
        py: 12,
        radius: 16,
        gradient: [pal["c1"], pal["c2"]],
        borderColor: pal["border"],
        borderWidth: 1,
        child: ui.row([
          ui.icon("verified", size: 22, color: accent),
          ui.expanded(
            child: ui.column([
              ui.text("مركز الصلاحيات التلقائي والإشعارات التفاعلية", size: 13.5, bold: true, color: accent),
              ui.text("اطلب أي صلاحية؛ وإذا لم تكن مفعّلة للمشغّل يطلبها من أندرويد تلقائياً لتمريرها للحزمة!", size: 11, color: "#475569")
            ], crossAlign: "start")
          )
        ], mainSize: "max", gap: 10)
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
          ui.text("طلب الصلاحيات بمرحلتين (الحزمة ← المشغّل ← أندرويد)", size: 13, bold: true, color: "#0F172A"),
          ui.sizedBox(height: 9),
          permRow("notifications", "الإشعارات المحلية", "bell", pMap, accent, "{pal['badgeBg']}"),
          ui.sizedBox(height: 7),
          permRow("camera", "الكاميرا", "eye", pMap, accent, "{pal['badgeBg']}"),
          ui.sizedBox(height: 7),
          permRow("location.foreground", "الموقع الجغرافي", "location", pMap, accent, "{pal['badgeBg']}"),
          ui.sizedBox(height: 7),
          permRow("microphone", "الميكروفون", "mic", pMap, accent, "{pal['badgeBg']}")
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
          ui.text("تجربة الإشعار بأيقونة الحزمة + أزرار الأوامر", size: 13.5, bold: true, color: "#0F172A"),
          ui.sizedBox(height: 8),
          ui.row([
            miniStat("حزمة pub.dev", "qr ^3.0.2", "#ECFDF5", "#A7F3D0", "#047857"),
            miniStat("المنصّة", "{st['osName']}", "#F5F3FF", "#DDD6FE", "#6D28D9"),
            miniStat("الشبكة", "{st['netStatus']}", "#FFF7ED", "#FED7AA", "#C2410C")
          ], mainSize: "max", gap: 6),
          ui.sizedBox(height: 12),
          ui.button("إرسال إشعار تفاعلي بأيقونة الحزمة 🔔", icon: "bell", onTap: "probe_host", primary: true, fullWidth: true),
          ui.sizedBox(height: 8),
          ui.text("{st['deviceSummary']}", size: 11, color: "#475569", align: "center")
        ])
      )
    ])

  tab0 = map:
    "title": "الاستوديو"
    "icon": "sparkle"
  tab1 = map:
    "title": "المفضّلة"
    "icon": "star"
  tab2 = map:
    "title": "المشغّل"
    "icon": "verified"
  tabItems = [tab0, tab1, tab2]

  tabTransType = if st["tabAnimCustom"] == true: "{anim['preset']}" else: "slide"

  return ui.page(
    title: "ستوديو QR",
    subtitle: "v1.1 · حركات سينمائية وإشعارات تفاعلية",
    theme: "light",
    bg: "#F8FAFC",
    rtl: true,
    scroll: true,
    body: ui.column([
      ...toastWidgetList,
      ui.segmentedTabs(
        key: "qr_studio_tabs",
        tabs: tabItems,
        activeIndex: tab,
        onChanged: "set_tab",
        accentColor: accent,
        swipeable: true,
        draggable: true,
        transitionType: tabTransType,
        curve: "{anim['curve']}",
        durationMs: if st["tabAnimCustom"] == true: anim["durationMs"] else: 300,
        gap: 10,
        body: ui.column([
          ui.text("💡 اسحب زرّ التبويب نفسه أو مرّر الشاشة يميناً/يساراً للتنقّل", size: 10.5, color: "#64748B", align: "center"),
          ui.sizedBox(height: 8),
          tabBody
        ])
      )
    ])
  )
''');

Future<void> main() async {
  const scratch =
      '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13/scratch';

  stdout.writeln(
    'Bundling real pub.dev dependencies (qr + 6 shimmed packages incl. permission_handler)...',
  );
  final pubRes = await bundleQappPubDependencies(
    {
      'qr': '^3.0.2',
      'shared_preferences': '^2.3.0',
      'share_plus': '^10.0.0',
      'flutter_local_notifications': '^17.2.0',
      'device_info_plus': '^10.1.0',
      'connectivity_plus': '^6.0.0',
      'permission_handler': '^11.3.0',
    },
    offlineFirst: true,
  );
  stdout.writeln('  Bundled packages: ${pubRes.bundledPackages.join(', ')}');
  stdout.writeln('  Shimmed packages: ${pubRes.shimmedPackages.join(', ')}');
  stdout.writeln(
    '  Auto capabilities: ${pubRes.autoRequiredCapabilities.join(', ')}',
  );
  stdout.writeln('  Total bundled files: ${pubRes.files.length}');

  final iconBytes = File('$scratch/icon_qr_studio_light.png').readAsBytesSync();
  final kp = generateEd25519KeyPair();
  final allCaps = <String>{
    'quds:ui@1',
    'workdir',
    ...pubRes.autoRequiredCapabilities,
  }.toList()
    ..sort();

  final manifest = QudsAppManifest(
    id: 'org.quds.qr_studio',
    name: 'ستوديو QR الحيّ',
    version: '1.1.0',
    description:
        'ستوديو QR 1:1 احترافي مع حركات انتقال سينمائية (ستارة/ذوبان/شرائح/عدسة/قلب 3D/موجة)، تبويبات قابلة للسحب، إشعارات بأيقونة الحزمة وأزرار تفاعلية، وطلب صلاحيات تلقائي بمرحلتين.',
    entryPoint: 'main.quds',
    hostType: QudsRuntimeType.ui,
    requiredCapabilities: allCaps,
    optionalCapabilities: const ['camera', 'location.foreground', 'microphone'],
    tags: const ['pub.dev', 'qr', 'animations', 'notifications', 'permissions'],
  );

  final allFiles = <String, String>{
    ...pubRes.files,
    'main.quds': qrStudioMainSource,
  };

  final pkg = QappPackage.build(
    manifest: manifest,
    files: allFiles,
    iconPng: iconBytes,
    includeBytecode: true,
    includeSourceFallback: true,
  );
  final encoded = QappCodec.encode(pkg, signingSeed: kp.seed);
  final outPath = '$scratch/quds_qr_studio_v11.qapp';
  File(outPath).writeAsBytesSync(encoded);
  stdout.writeln(
    'Built $outPath (${(encoded.length / 1024).toStringAsFixed(1)} KB)',
  );

  final decoded = QappCodec.decode(
    encoded,
    trustedPublicKeys: [kp.publicKey],
    requireSignature: true,
    enforceRuntime: QudsRuntimeInfo.currentPlayer,
  );
  if (QappCodec.extractIcon(encoded) == null) {
    throw StateError('Missing icon in $outPath');
  }

  final tmpDir = Directory.systemTemp.createTempSync('qr_studio_v11_verify_');
  try {
    final ws = QudsWorkspace(files: decoded.package.bundle.files);
    final runner = await QappIsolatedRunner.spawn(
      workspace: ws,
      workDirPath: tmpDir.path,
    );
    try {
      var st = <String, Object?>{};
      final sw = Stopwatch()..start();
      final r0 = await runner.render(st);
      if (!r0.ok || r0.uiTree is! Map) {
        throw StateError('Initial render failed: ${r0.error}');
      }
      stdout.writeln('  Initial render OK in ${sw.elapsedMilliseconds}ms');
      st = r0.state ?? st;

      final actions = <(String, Map<String, Object?>)>[
        ('set_anim', {'style': 'curtain'}),
        ('set_anim', {'style': 'dissolve'}),
        ('set_anim', {'style': 'blinds'}),
        ('set_anim', {'style': 'iris'}),
        ('set_anim', {'style': 'flip3d'}),
        ('set_anim', {'style': 'wave'}),
        ('set_theme', {'theme': 'lavender'}),
        ('set_dots', {'style': 'dots'}),
        ('set_preset', {'id': 'wifi'}),
        ('save_favorite', {}),
        ('share_qr', {}),
        ('export_svg', {}),
        ('open_favorites', {}),
        ('cycle_theme', {}),
        ('trigger_curtain', {}),
        ('set_tab', {'index': 2}),
        ('request_perm', {'capability': 'camera', 'title': 'الكاميرا'}),
        ('probe_host', {}),
      ];
      for (final (act, pay) in actions) {
        sw.reset();
        final res = await runner.dispatchAction(act, st, pay);
        if (!res.ok || res.uiTree is! Map) {
          throw StateError('Action "$act" failed: ${res.error}');
        }
        st = res.state ?? st;
        stdout.writeln('  Action "$act" OK (${sw.elapsedMilliseconds}ms)');
      }

      final svgFile = File('${tmpDir.path}/qr_export_lavender.svg');
      if (!svgFile.existsSync() ||
          !svgFile.readAsStringSync().contains('<svg')) {
        throw StateError('Expected exported SVG file in workDir!');
      }
      stdout.writeln(
        '  Exported SVG verified (${svgFile.lengthSync()} bytes) in workDir!',
      );
      stdout.writeln('\nLIVE VERIFIED org.quds.qr_studio v1.1.0 — 100% PASS!');
    } finally {
      await runner.dispose();
    }
  } finally {
    tmpDir.deleteSync(recursive: true);
  }
}
