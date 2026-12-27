import 'dart:io';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

const String _lri = '\u2066';
const String _pdi = '\u2069';

String _injectLtr(String src) =>
    src.replaceAll('__LRI__', _lri).replaceAll('__PDI__', _pdi);

/// Pure-Quds reusable general DC linear network solver (Modified Nodal Analysis
/// + Gaussian Elimination with partial pivoting). Zero language/SDK coupling.
final String circuitSolverSource = r'''
absVal(x: double) -> double:
  if x < 0.0:
    return -x
  return x

fmt1(x: double) -> String:
  v = (x * 10.0).round() / 10.0
  s = v.toStringAsFixed(1)
  if s.endsWith(".0"):
    return s.substring(0, s.length - 2)
  return s

fmt2(x: double) -> String:
  v = (x * 100.0).round() / 100.0
  s = v.toStringAsFixed(2)
  if s.endsWith("00"):
    return s.substring(0, s.length - 3)
  if s.endsWith("0"):
    return s.substring(0, s.length - 1)
  return s

# General N x N linear system solver A * x = b (Gaussian elimination + partial pivoting)
solveLinearSystem(aIn: List, bIn: List) -> List:
  n = bIn.length
  a = []
  b = []
  for i in 0..<n:
    row = []
    srcRow = aIn[i]
    for j in 0..<n:
      row.add(srcRow[j] * 1.0)
    a.add(row)
    b.add(bIn[i] * 1.0)

  for col in 0..<n:
    var piv = col
    var maxVal = absVal(a[col][col])
    for r in (col + 1)..<n:
      cand = absVal(a[r][col])
      if cand > maxVal:
        maxVal = cand
        piv = r
    if piv != col:
      tmpRow = a[col]
      a[col] = a[piv]
      a[piv] = tmpRow
      tmpB = b[col]
      b[col] = b[piv]
      b[piv] = tmpB

    diag = a[col][col]
    if absVal(diag) < 0.0000000001:
      continue

    for r in (col + 1)..<n:
      factor = a[r][col] / diag
      if absVal(factor) < 0.000000000001:
        continue
      for c in col..<n:
        a[r][c] = a[r][c] - factor * a[col][c]
      b[r] = b[r] - factor * b[col]

  x = []
  for i in 0..<n:
    x.add(0.0)

  var r = n - 1
  while r >= 0:
    var sum = b[r]
    for c in (r + 1)..<n:
      sum = sum - a[r][c] * x[c]
    diag = a[r][r]
    if absVal(diag) > 0.0000000001:
      x[r] = sum / diag
    r -= 1

  return x

# General Modified Nodal Analysis (MNA) solver for ANY resistive DC network.
# Node 0 is reference ground (0V).
# resistors: list of {"id", "name", "n1", "n2", "r", "color"}
# sources:   list of {"id", "pos", "neg", "v"}  (V_pos - V_neg = v)
solveNetwork(nodeCount: int, resistors: List, sources: List) -> Map:
  unkNodes = nodeCount - 1
  srcCount = sources.length
  dim = unkNodes + srcCount

  mat = []
  rhs = []
  for i in 0..<dim:
    row = []
    for j in 0..<dim:
      row.add(0.0)
    mat.add(row)
    rhs.add(0.0)

  # Stamp resistors (conductance G = 1 / R)
  for res in resistors:
    n1 = res["n1"]
    n2 = res["n2"]
    rVal = res["r"] * 1.0
    g = 1.0 / (if rVal < 0.01: 0.01 else: rVal)
    if n1 > 0:
      i1 = n1 - 1
      mat[i1][i1] = mat[i1][i1] + g
    if n2 > 0:
      i2 = n2 - 1
      mat[i2][i2] = mat[i2][i2] + g
    if n1 > 0 and n2 > 0:
      i1 = n1 - 1
      i2 = n2 - 1
      mat[i1][i2] = mat[i1][i2] - g
      mat[i2][i1] = mat[i2][i1] - g

  # Stamp independent voltage sources
  for sIdx in 0..<srcCount:
    src = sources[sIdx]
    pos = src["pos"]
    neg = src["neg"]
    vVal = src["v"] * 1.0
    rowIdx = unkNodes + sIdx
    if pos > 0:
      mat[pos - 1][rowIdx] = mat[pos - 1][rowIdx] + 1.0
      mat[rowIdx][pos - 1] = mat[rowIdx][pos - 1] + 1.0
    if neg > 0:
      mat[neg - 1][rowIdx] = mat[neg - 1][rowIdx] - 1.0
      mat[rowIdx][neg - 1] = mat[rowIdx][neg - 1] - 1.0
    rhs[rowIdx] = vVal

  sol = solveLinearSystem(mat, rhs)

  voltages = [0.0]
  for i in 0..<unkNodes:
    voltages.add(sol[i])

  # Source current (positive magnitude delivered by first source)
  var totalCurrent = 0.0
  var sourceV = 10.0
  if srcCount > 0:
    totalCurrent = absVal(sol[unkNodes])
    sourceV = sources[0]["v"] * 1.0

  branches = []
  var sumBranchPower = 0.0
  for res in resistors:
    n1 = res["n1"]
    n2 = res["n2"]
    rVal = res["r"] * 1.0
    v1 = voltages[n1]
    v2 = voltages[n2]
    # Electron flow current from n1 -> n2 is (v2 - v1) / R (electrons move low V -> high V)
    iElec = (v2 - v1) / rVal
    iConv = (v1 - v2) / rVal
    dv = absVal(v2 - v1)
    pwr = (dv * dv) / rVal
    sumBranchPower += pwr
    b = map:
      "id": res["id"]
      "name": res["name"]
      "n1": n1
      "n2": n2
      "r": rVal
      "color": res["color"]
      "v1": v1
      "v2": v2
      "dv": dv
      "iElec": iElec
      "iConv": iConv
      "iAbs": absVal(iElec)
      "power": pwr
    branches.add(b)

  # KCL residual check on internal nodes (nodes not directly tied to voltage source)
  nodeNet = []
  for k in 0..<nodeCount:
    nodeNet.add(0.0)
  for b in branches:
    n1 = b["n1"]
    n2 = b["n2"]
    ie = b["iElec"]
    nodeNet[n1] = nodeNet[n1] - ie
    nodeNet[n2] = nodeNet[n2] + ie

  rEq = if totalCurrent > 0.000001: sourceV / totalCurrent else: 0.0
  totalPower = sourceV * totalCurrent

  return map:
    "voltages": voltages
    "branches": branches
    "totalCurrent": totalCurrent
    "sourceV": sourceV
    "rEq": rEq
    "totalPower": totalPower
    "sumBranchPower": sumBranchPower
    "nodeNet": nodeNet
    "matrixA": mat
    "vecB": rhs
''';

/// Pure-Quds reusable vector schematic renderer built strictly on generic
/// `quds:ui` 2D canvas primitives (`drawLine`, `drawPolyline`, `drawCircle`,
/// `drawBadge`, `drawFlow`, `drawText`, `drawArrow`).
final String schematicDrawSource = r'''
use quds:ui as ui
use dart:math as math
use circuit_solver as solver

# Draws an angled crisp zig-zag resistor between (x1, y1) and (x2, y2)
drawZigZagResistor(
  shapes: List,
  x1: double,
  y1: double,
  x2: double,
  y2: double,
  color: String,
  active: bool,
  leadFrac: double = 0.27,
  teeth: int = 6,
  amp: double = 0.34
) -> void:
  dx = x2 - x1
  dy = y2 - y1
  len = math.sqrt(dx * dx + dy * dy)
  if len < 0.001:
    return
  ux = dx / len
  uy = dy / len
  nx = -uy
  ny = ux

  startD = len * leadFrac
  endD = len * (1.0 - leadFrac)
  sx = x1 + ux * startD
  sy = y1 + uy * startD
  ex = x1 + ux * endD
  ey = y1 + uy * endD

  # Neutral connecting leads
  leadCol = if active: "#CBD5E1" else: "#64748B"
  shapes.add(ui.drawLine(x1: x1, y1: y1, x2: sx, y2: sy, color: leadCol, strokeWidth: 2.0))
  shapes.add(ui.drawLine(x1: ex, y1: ey, x2: x2, y2: y2, color: leadCol, strokeWidth: 2.0))

  # Zig-zag body
  pts = [[sx, sy]]
  bodyLen = endD - startD
  seg = bodyLen / (teeth * 2.0)
  for k in 0..<teeth:
    dA = startD + (k * 2.0 + 0.5) * seg
    dB = startD + (k * 2.0 + 1.5) * seg
    pts.add([x1 + ux * dA + nx * amp, y1 + uy * dA + ny * amp])
    pts.add([x1 + ux * dB - nx * amp, y1 + uy * dB - ny * amp])
  pts.add([ex, ey])

  shapes.add(ui.drawPolyline(
    points: pts,
    color: color,
    strokeWidth: if active: 2.7 else: 2.1,
    smooth: false,
    glow: active
  ))

# Draws the sleek multi-plate cyan DC battery symbol matching the reference design
drawBattery(
  shapes: List,
  x: double,
  yMid: double,
  vText: String,
  electronMode: bool,
  active: bool
) -> void:
  col = "#38BDF8"
  # 2-cell battery plates: top = negative (short thick), bottom = positive (long thin)
  yTop = yMid + 0.85
  y2 = yMid + 0.35
  y3 = yMid - 0.35
  yBot = yMid - 0.85

  # Top plate (short thick)
  shapes.add(ui.drawLine(x1: x - 0.42, y1: yTop, x2: x + 0.42, y2: yTop, color: col, strokeWidth: 3.2, glow: active))
  # Second plate (long)
  shapes.add(ui.drawLine(x1: x - 0.78, y1: y2, x2: x + 0.78, y2: y2, color: col, strokeWidth: 2.0, glow: active))
  # Dashed connector between cells
  shapes.add(ui.drawLine(x1: x, y1: y2 - 0.08, x2: x, y2: y3 + 0.08, color: "#64748B", strokeWidth: 1.5, dashed: true))
  # Third plate (short thick)
  shapes.add(ui.drawLine(x1: x - 0.42, y1: y3, x2: x + 0.42, y2: y3, color: col, strokeWidth: 3.2, glow: active))
  # Bottom plate (long)
  shapes.add(ui.drawLine(x1: x - 0.78, y1: yBot, x2: x + 0.78, y2: yBot, color: col, strokeWidth: 2.0, glow: active))

  # Polarity marks & voltage readout
  topSign = if electronMode: "−" else: "+"
  botSign = if electronMode: "+" else: "−"
  shapes.add(ui.drawText(x: x + 0.65, y: yTop + 0.25, text: topSign, color: "#E2E8F0", size: 14.0, align: "center", bold: true))
  shapes.add(ui.drawText(x: x + 0.65, y: yBot - 0.25, text: botSign, color: "#E2E8F0", size: 14.0, align: "center", bold: true))
  shapes.add(ui.drawText(x: x + 1.05, y: yMid, text: vText, color: "#38BDF8", size: 13.0, align: "center", bold: true))

drawNodeDot(shapes: List, x: double, y: double, caption: String, ox: double, oy: double, glow: bool) -> void:
  shapes.add(ui.drawCircle(
    cx: x,
    cy: y,
    pixelRadius: 5.2,
    color: "#151D26",
    fill: "#F8FAFC",
    strokeWidth: 1.5,
    glow: glow,
    glowRadius: 12.0
  ))
  if caption.isNotEmpty:
    shapes.add(ui.drawText(x: x + ox, y: y + oy, text: caption, color: "#E2E8F0", size: 12.5, align: "center", bold: true))

# Builds the Wheatstone Bridge schematic & step-synchronized 60 FPS flow particles
buildBridgeShapes(sol: Map, step: int, electronMode: bool, speedMul: double) -> List:
  shapes = []
  branches = sol["branches"]
  b1 = branches[0] # Top-Left R1 (Top -> L)
  b2 = branches[1] # Top-Right R2 (Top -> R)
  bm = branches[2] # Middle Rm (L -> R)
  b3 = branches[3] # Bottom-Left R3 (L -> Bot)
  b4 = branches[4] # Bottom-Right R4 (R -> Bot)
  it = sol["totalCurrent"]
  srcV = sol["sourceV"]

  # Key world coordinates (view: x in [-0.6, 11.4], y in [0.0, 7.6])
  bx = 1.15
  yMid = 3.8
  yTop = 6.55
  yBot = 1.05
  tx = 6.75
  ty = 6.55
  lx = 3.95
  ly = 3.8
  rx = 9.55
  ry = 3.8
  botX = 6.75
  botY = 1.05

  # Outer source rails
  railCol = "#CBD5E1"
  shapes.add(ui.drawPolyline(
    points: [[bx, yMid + 0.85], [bx, yTop], [tx, ty]],
    color: railCol,
    strokeWidth: 2.1,
    smooth: false
  ))
  shapes.add(ui.drawPolyline(
    points: [[bx, yMid - 0.85], [bx, yBot], [botX, botY]],
    color: railCol,
    strokeWidth: 2.1,
    smooth: false
  ))

  # Battery symbol
  drawBattery(shapes, bx, yMid, "{solver.fmt1(srcV)}V", electronMode, step == 0 or step == 1 or step == 4)

  # 5 Resistors (exact screenshot color coding!)
  drawZigZagResistor(shapes, tx, ty, lx, ly, "{b1['color']}", step == 0 or step == 2)
  drawZigZagResistor(shapes, tx, ty, rx, ry, "{b2['color']}", step == 0 or step == 2)
  drawZigZagResistor(shapes, lx, ly, rx, ry, "{bm['color']}", step == 0 or step == 3, leadFrac: 0.35, teeth: 7, amp: 0.28)
  drawZigZagResistor(shapes, lx, ly, botX, botY, "{b3['color']}", step == 0 or step == 4)
  drawZigZagResistor(shapes, rx, ry, botX, botY, "{b4['color']}", step == 0 or step == 4)

  # Resistor value labels (Ω)
  shapes.add(ui.drawText(x: 5.85, y: 4.95, text: "{solver.fmt1(b1['r'])}Ω", color: "{b1['color']}", size: 12.0, align: "center"))
  shapes.add(ui.drawText(x: 7.72, y: 4.95, text: "{solver.fmt1(b2['r'])}Ω", color: "{b2['color']}", size: 12.0, align: "center"))
  shapes.add(ui.drawText(x: 6.75, y: 3.18, text: "{solver.fmt1(bm['r'])}Ω", color: "{bm['color']}", size: 12.0, align: "center"))
  shapes.add(ui.drawText(x: 5.85, y: 2.65, text: "{solver.fmt1(b3['r'])}Ω", color: "{b3['color']}", size: 12.0, align: "center"))
  shapes.add(ui.drawText(x: 7.72, y: 2.65, text: "{solver.fmt1(b4['r'])}Ω", color: "{b4['color']}", size: 12.0, align: "center"))

  # Current readouts with directional arrows
  topArrow = if electronMode: "→" else: "←"
  shapes.add(ui.drawText(x: 3.35, y: 7.02, text: "{solver.fmt2(it)}A {topArrow}", color: "#2DD4BF", size: 12.5, align: "center"))

  i1Signed = if electronMode: b1["iElec"] else: b1["iConv"]
  i2Signed = if electronMode: b2["iElec"] else: b2["iConv"]
  imSigned = if electronMode: bm["iElec"] else: bm["iConv"]
  i3Signed = if electronMode: b3["iElec"] else: b3["iConv"]
  i4Signed = if electronMode: b4["iElec"] else: b4["iConv"]

  a1 = if i1Signed >= 0.0: "↙" else: "↗"
  a2 = if i2Signed >= 0.0: "↘" else: "↖"
  am = if solver.absVal(imSigned) < 0.005: "·" else: (if imSigned > 0.0: "→" else: "←")
  a3 = if i3Signed >= 0.0: "↘" else: "↖"
  a4 = if i4Signed >= 0.0: "↙" else: "↗"

  if step == 0 or step >= 2:
    shapes.add(ui.drawText(x: 4.35, y: 5.65, text: "{solver.fmt2(b1['iAbs'])}A {a1}", color: "{b1['color']}", size: 11.5, align: "center"))
    shapes.add(ui.drawText(x: 9.20, y: 5.65, text: "{a2} {solver.fmt2(b2['iAbs'])}A", color: "{b2['color']}", size: 11.5, align: "center"))
  if step == 0 or step >= 3:
    midTxt = if solver.absVal(imSigned) < 0.005: "0A (متوازنة)" else: "{solver.fmt2(bm['iAbs'])}A {am}"
    shapes.add(ui.drawText(x: 6.75, y: 4.40, text: midTxt, color: "{bm['color']}", size: 11.5, align: "center"))
  if step == 0 or step == 4:
    shapes.add(ui.drawText(x: 4.35, y: 1.95, text: "{solver.fmt2(b3['iAbs'])}A {a3}", color: "{b3['color']}", size: 11.5, align: "center"))
    shapes.add(ui.drawText(x: 9.20, y: 1.95, text: "{a4} {solver.fmt2(b4['iAbs'])}A", color: "{b4['color']}", size: 11.5, align: "center"))

  # Junction Nodes (Top, Left L, Right R, Bottom)
  drawNodeDot(shapes, tx, ty, "", 0.0, 0.0, step == 2)
  drawNodeDot(shapes, lx, ly, "L", -0.52, 0.0, step == 1 or step == 3)
  drawNodeDot(shapes, rx, ry, "R", 0.52, 0.0, step == 1 or step == 3)
  drawNodeDot(shapes, botX, botY, "", 0.0, 0.0, step == 4)

  # --- Native 60 FPS Glowing Current Flow Particles ---
  topRailPts = if electronMode: [[bx, yMid + 0.92], [bx, yTop], [tx, ty]] else: [[tx, ty], [bx, yTop], [bx, yMid + 0.92]]
  botRailPts = if electronMode: [[botX, botY], [bx, yBot], [bx, yMid - 0.92]] else: [[bx, yMid - 0.92], [bx, yBot], [botX, botY]]

  p1Pts = if i1Signed >= 0.0: [[tx, ty], [lx, ly]] else: [[lx, ly], [tx, ty]]
  p2Pts = if i2Signed >= 0.0: [[tx, ty], [rx, ry]] else: [[rx, ry], [tx, ty]]
  pmPts = if imSigned >= 0.0: [[lx, ly], [rx, ry]] else: [[rx, ry], [lx, ly]]
  p3Pts = if i3Signed >= 0.0: [[lx, ly], [botX, botY]] else: [[botX, botY], [lx, ly]]
  p4Pts = if i4Signed >= 0.0: [[rx, ry], [botX, botY]] else: [[botX, botY], [rx, ry]]

  # Helper speed scaling proportional to current magnitude
  spdBase = 0.55 * speedMul
  sTop = (0.85 + it * 0.25) * spdBase
  s1 = (0.60 + b1["iAbs"] * 0.30) * spdBase
  s2 = (0.60 + b2["iAbs"] * 0.30) * spdBase
  sm = (0.55 + bm["iAbs"] * 0.32) * spdBase
  s3 = (0.60 + b3["iAbs"] * 0.30) * spdBase
  s4 = (0.60 + b4["iAbs"] * 0.30) * spdBase

  if step == 0 or step == 1:
    shapes.add(ui.drawFlow(
      points: topRailPts,
      color: "#2DD4BF",
      speed: sTop,
      count: if step == 1: 1 else: 3,
      radius: if step == 1: 6.2 else: 4.8,
      glow: true,
      trail: true,
      badge: if step == 1: "{solver.fmt2(it)}A" else: null,
      badgeOffsetX: 26.0,
      badgeOffsetY: 0.0
    ))

  if step == 0 or step == 2:
    shapes.add(ui.drawFlow(
      points: p1Pts,
      color: "{b1['color']}",
      speed: s1,
      count: if step == 2: 1 else: 2,
      radius: if step == 2: 6.0 else: 4.5,
      glow: true,
      trail: true,
      badge: if step == 2: "{solver.fmt2(b1['iAbs'])}A" else: null,
      badgeOffsetX: -30.0,
      badgeOffsetY: -12.0
    ))
    shapes.add(ui.drawFlow(
      points: p2Pts,
      color: "{b2['color']}",
      speed: s2,
      count: if step == 2: 1 else: 2,
      radius: if step == 2: 6.0 else: 4.5,
      glow: true,
      trail: true,
      badge: if step == 2: "{solver.fmt2(b2['iAbs'])}A" else: null,
      badgeOffsetX: 30.0,
      badgeOffsetY: -12.0
    ))

  if (step == 0 or step == 3) and bm["iAbs"] > 0.005:
    shapes.add(ui.drawFlow(
      points: pmPts,
      color: "{bm['color']}",
      speed: sm,
      count: if step == 3: 1 else: 2,
      radius: if step == 3: 6.0 else: 4.5,
      glow: true,
      trail: true,
      badge: if step == 3: "{solver.fmt2(bm['iAbs'])}A" else: null,
      badgeOffsetX: 0.0,
      badgeOffsetY: -22.0
    ))

  if step == 0 or step == 4:
    shapes.add(ui.drawFlow(
      points: p3Pts,
      color: "{b3['color']}",
      speed: s3,
      count: if step == 4: 1 else: 2,
      radius: if step == 4: 5.8 else: 4.5,
      glow: true,
      trail: true,
      badge: if step == 4: "{solver.fmt2(b3['iAbs'])}A" else: null,
      badgeOffsetX: -28.0,
      badgeOffsetY: 14.0
    ))
    shapes.add(ui.drawFlow(
      points: p4Pts,
      color: "{b4['color']}",
      speed: s4,
      count: if step == 4: 1 else: 2,
      radius: if step == 4: 5.8 else: 4.5,
      glow: true,
      trail: true,
      badge: if step == 4: "{solver.fmt2(b4['iAbs'])}A" else: null,
      badgeOffsetX: 28.0,
      badgeOffsetY: 14.0
    ))
    shapes.add(ui.drawFlow(
      points: botRailPts,
      color: "#2DD4BF",
      speed: sTop,
      count: if step == 4: 1 else: 3,
      radius: if step == 4: 6.2 else: 4.8,
      glow: true,
      trail: true,
      badge: if step == 4: "{solver.fmt2(it)}A" else: null,
      badgeOffsetX: 28.0,
      badgeOffsetY: 0.0
    ))

  # Caption at bottom of blueprint
  capTxt = if electronMode: "Dots show electron flow: − to +" else: "Dots show conventional current: + to −"
  shapes.add(ui.drawText(x: 5.6, y: 0.32, text: capTxt, color: "#94A3B8", size: 10.5, align: "center", bold: false))

  return shapes

# Builds the Series-Parallel Network schematic using the same general primitives
buildLadderShapes(sol: Map, step: int, electronMode: bool, speedMul: double) -> List:
  shapes = []
  branches = sol["branches"]
  b1 = branches[0] # Series top R1 (Top -> A)
  b2 = branches[1] # Parallel left R2 (A -> B)
  b3 = branches[2] # Parallel right R3 (A -> B)
  b4 = branches[3] # Series bottom R4 (B -> Bot)
  it = sol["totalCurrent"]
  srcV = sol["sourceV"]

  bx = 1.25
  yMid = 3.8
  yTop = 6.3
  yBot = 1.3
  ax = 6.6
  ay = 5.4
  px1 = 4.9
  px2 = 8.3
  bx2 = 6.6
  by2 = 2.2

  railCol = "#CBD5E1"
  shapes.add(ui.drawPolyline(points: [[bx, yMid + 0.85], [bx, yTop], [3.1, yTop]], color: railCol, strokeWidth: 2.1, smooth: false))
  shapes.add(ui.drawPolyline(points: [[6.6, yTop], [ax, ay]], color: railCol, strokeWidth: 2.1, smooth: false))
  shapes.add(ui.drawLine(x1: px1, y1: ay, x2: px2, y2: ay, color: railCol, strokeWidth: 2.0))
  shapes.add(ui.drawLine(x1: px1, y1: by2, x2: px2, y2: by2, color: railCol, strokeWidth: 2.0))
  shapes.add(ui.drawPolyline(points: [[bx2, by2], [6.6, yBot]], color: railCol, strokeWidth: 2.1, smooth: false))
  shapes.add(ui.drawPolyline(points: [[3.1, yBot], [bx, yBot], [bx, yMid - 0.85]], color: railCol, strokeWidth: 2.1, smooth: false))

  drawBattery(shapes, bx, yMid, "{solver.fmt1(srcV)}V", electronMode, true)

  drawZigZagResistor(shapes, 3.1, yTop, 6.6, yTop, "{b1['color']}", step == 0 or step == 1, leadFrac: 0.20, teeth: 6, amp: 0.28)
  drawZigZagResistor(shapes, px1, ay, px1, by2, "{b2['color']}", step == 0 or step == 2 or step == 3, leadFrac: 0.22, teeth: 6, amp: 0.28)
  drawZigZagResistor(shapes, px2, ay, px2, by2, "{b3['color']}", step == 0 or step == 2 or step == 3, leadFrac: 0.22, teeth: 6, amp: 0.28)
  drawZigZagResistor(shapes, 6.6, yBot, 3.1, yBot, "{b4['color']}", step == 0 or step == 4, leadFrac: 0.20, teeth: 6, amp: 0.28)

  shapes.add(ui.drawText(x: 4.85, y: 6.90, text: "R1={solver.fmt1(b1['r'])}Ω · {solver.fmt2(b1['iAbs'])}A", color: "{b1['color']}", size: 11.5, align: "center"))
  shapes.add(ui.drawText(x: 3.70, y: 3.80, text: "R2={solver.fmt1(b2['r'])}Ω\n{solver.fmt2(b2['iAbs'])}A", color: "{b2['color']}", size: 11.0, align: "center"))
  shapes.add(ui.drawText(x: 9.55, y: 3.80, text: "R3={solver.fmt1(b3['r'])}Ω\n{solver.fmt2(b3['iAbs'])}A", color: "{b3['color']}", size: 11.0, align: "center"))
  shapes.add(ui.drawText(x: 4.85, y: 0.72, text: "R4={solver.fmt1(b4['r'])}Ω · {solver.fmt2(b4['iAbs'])}A", color: "{b4['color']}", size: 11.5, align: "center"))

  drawNodeDot(shapes, ax, ay, "A", 0.0, 0.42, step == 2)
  drawNodeDot(shapes, bx2, by2, "B", 0.0, -0.42, step == 4)

  spdBase = 0.55 * speedMul
  topPath = if electronMode: [[bx, yMid + 0.9], [bx, yTop], [6.6, yTop], [ax, ay]] else: [[ax, ay], [6.6, yTop], [bx, yTop], [bx, yMid + 0.9]]
  leftPath = if electronMode: [[ax, ay], [px1, ay], [px1, by2], [bx2, by2]] else: [[bx2, by2], [px1, by2], [px1, ay], [ax, ay]]
  rightPath = if electronMode: [[ax, ay], [px2, ay], [px2, by2], [bx2, by2]] else: [[bx2, by2], [px2, by2], [px2, ay], [ax, ay]]
  botPath = if electronMode: [[bx2, by2], [6.6, yBot], [bx, yBot], [bx, yMid - 0.9]] else: [[bx, yMid - 0.9], [bx, yBot], [6.6, yBot], [bx2, by2]]

  shapes.add(ui.drawFlow(points: topPath, color: "{b1['color']}", speed: (0.8 + it * 0.25) * spdBase, count: 2, radius: 5.0, badge: if step == 1: "{solver.fmt2(it)}A" else: null))
  shapes.add(ui.drawFlow(points: leftPath, color: "{b2['color']}", speed: (0.6 + b2["iAbs"] * 0.3) * spdBase, count: 2, radius: 4.8, badge: if step == 2 or step == 3: "{solver.fmt2(b2['iAbs'])}A" else: null))
  shapes.add(ui.drawFlow(points: rightPath, color: "{b3['color']}", speed: (0.6 + b3["iAbs"] * 0.3) * spdBase, count: 2, radius: 4.8, badge: if step == 2 or step == 3: "{solver.fmt2(b3['iAbs'])}A" else: null))
  shapes.add(ui.drawFlow(points: botPath, color: "{b4['color']}", speed: (0.8 + it * 0.25) * spdBase, count: 2, radius: 5.0, badge: if step == 4: "{solver.fmt2(it)}A" else: null))

  capTxt = if electronMode: "Dots show electron flow: − to +" else: "Dots show conventional current: + to −"
  shapes.add(ui.drawText(x: 5.6, y: 0.22, text: capTxt, color: "#94A3B8", size: 10.5, align: "center", bold: false))
  return shapes
''';

final String circuitLabMainSource = _injectLtr(r'''
use quds:ui as ui
use circuit_solver as solver
use schematic_draw as draw

ltr(s: String) -> String = "__LRI__{s}__PDI__"

ensureState(st: Map) -> Map:
  if st["tab"] == null:
    st["tab"] = 0
  if st["topology"] == null:
    st["topology"] = "bridge"
  if st["preset"] == null:
    st["preset"] = "classic"
  if st["step"] == null:
    st["step"] = 0
  if st["playing"] == null:
    st["playing"] = true
  if st["autoStep"] == null:
    st["autoStep"] = false
  if st["electronMode"] == null:
    st["electronMode"] = true
  if st["speedMul"] == null:
    st["speedMul"] = 1.0
  if st["v"] == null:
    st["v"] = 10.0
  if st["r1"] == null:
    st["r1"] = 2.0
  if st["r2"] == null:
    st["r2"] = 4.0
  if st["rm"] == null:
    st["rm"] = 2.0
  if st["r3"] == null:
    st["r3"] = 3.0
  if st["r4"] == null:
    st["r4"] = 1.0
  return st

solveCurrentCircuit(st: Map) -> Map:
  v = st["v"] * 1.0
  r1 = st["r1"] * 1.0
  r2 = st["r2"] * 1.0
  rm = st["rm"] * 1.0
  r3 = st["r3"] * 1.0
  r4 = st["r4"] * 1.0

  if st["topology"] == "ladder":
    # Nodes: 0=Top(0V), 1=Node A, 2=Node B, 3=Bottom(V)
    lr1 = map:
      "id": "r1"
      "name": "R1 (علوي)"
      "n1": 0
      "n2": 1
      "r": r1
      "color": "#10B981"
    lr2 = map:
      "id": "r2"
      "name": "R2 (فرع أيسر)"
      "n1": 1
      "n2": 2
      "r": r2
      "color": "#A78BFA"
    lr3 = map:
      "id": "r3"
      "name": "R3 (فرع أيمن)"
      "n1": 1
      "n2": 2
      "r": r3
      "color": "#F59E0B"
    lr4 = map:
      "id": "r4"
      "name": "R4 (سفلي)"
      "n1": 2
      "n2": 3
      "r": r4
      "color": "#38BDF8"
    lsrc = map:
      "id": "v1"
      "pos": 3
      "neg": 0
      "v": v
    return solver.solveNetwork(4, [lr1, lr2, lr3, lr4], [lsrc])

  # Wheatstone Bridge: Nodes 0=Top(0V), 1=L, 2=R, 3=Bottom(V)
  res1 = map:
    "id": "r1"
    "name": "R1 (أعلى يسار)"
    "n1": 0
    "n2": 1
    "r": r1
    "color": "#10B981"
  res2 = map:
    "id": "r2"
    "name": "R2 (أعلى يمين)"
    "n1": 0
    "n2": 2
    "r": r2
    "color": "#A78BFA"
  resM = map:
    "id": "rm"
    "name": "Rm (الجسر الأوسط)"
    "n1": 1
    "n2": 2
    "r": rm
    "color": "#F59E0B"
  res3 = map:
    "id": "r3"
    "name": "R3 (أسفل يسار)"
    "n1": 1
    "n2": 3
    "r": r3
    "color": "#FB7185"
  res4 = map:
    "id": "r4"
    "name": "R4 (أسفل يمين)"
    "n1": 2
    "n2": 3
    "r": r4
    "color": "#38BDF8"
  src0 = map:
    "id": "v1"
    "pos": 3
    "neg": 0
    "v": v
  return solver.solveNetwork(4, [res1, res2, resM, res3, res4], [src0])

stepBtn(caption: String, active: bool, idx: int) -> Map:
  p = map:
    "step": idx
  return ui.expanded(
    child: ui.animatedBox(
      durationMs: 220,
      curve: "easeOutCubic",
      px: 4,
      py: 8,
      radius: 10,
      bg: if active: "#0284C7" else: "#1E293B",
      borderColor: if active: "#38BDF8" else: "#334155",
      borderWidth: if active: 1.4 else: 1.0,
      align: "center",
      onTap: "set_step",
      payload: p,
      child: ui.text(caption, size: 11, bold: true, color: if active: "#FFFFFF" else: "#CBD5E1", maxLines: 1)
    )
  )

presetCard(caption: String, sub: String, active: bool, pid: String) -> Map:
  p = map:
    "id": pid
  return ui.expanded(
    child: ui.animatedBox(
      durationMs: 240,
      curve: "easeOutCubic",
      px: 9,
      py: 9,
      radius: 13,
      bg: if active: "#0C4A6E" else: "#1E293B",
      borderColor: if active: "#38BDF8" else: "#334155",
      borderWidth: if active: 1.5 else: 1.0,
      onTap: "set_preset",
      payload: p,
      child: ui.column([
        ui.text(caption, size: 11.5, bold: true, color: if active: "#E0F2FE" else: "#F1F5F9", maxLines: 1),
        ui.sizedBox(height: 2),
        ui.text(sub, size: 10, color: if active: "#7DD3FC" else: "#94A3B8", maxLines: 1)
      ], crossAlign: "start")
    )
  )

miniKpi(caption: String, val: String, color: String) -> Map:
  return ui.expanded(
    child: ui.box(
      px: 9,
      py: 9,
      radius: 12,
      bg: "#18212C",
      borderColor: "#2B3A4D",
      borderWidth: 1,
      child: ui.column([
        ui.text(caption, size: 10, color: "#94A3B8", bold: true),
        ui.sizedBox(height: 3),
        ui.ltr(ui.text(val, size: 14, bold: true, color: color, tabular: true, maxLines: 1))
      ], crossAlign: "start")
    )
  )

buildCalculationCard(st: Map, sol: Map) -> Map:
  step = st["step"]
  topo = "{st['topology']}"
  volts = sol["voltages"]
  branches = sol["branches"]
  vVal = solver.fmt1(sol["sourceV"])
  itStr = solver.fmt2(sol["totalCurrent"])
  reqStr = solver.fmt2(sol["rEq"])
  pwrStr = solver.fmt1(sol["totalPower"])

  if topo == "ladder":
    va = solver.fmt2(volts[1])
    vb = solver.fmt2(volts[2])
    b2 = branches[1]
    b3 = branches[2]
    r2s = solver.fmt1(b2["r"])
    r3s = solver.fmt1(b3["r"])
    rSum = solver.fmt1(b2["r"] + b3["r"])
    rPar = (b2["r"] * b3["r"]) / (b2["r"] + b3["r"])
    rParStr = solver.fmt2(rPar)
    return ui.box(
      px: 15,
      py: 14,
      radius: 18,
      bg: "#161E29",
      borderColor: "#2A384B",
      borderWidth: 1.2,
      child: ui.column([
        ui.text("خطوات الحل التلقائي — مصفوفة العقد MNA", size: 13.5, bold: true, color: "#38BDF8", align: "center"),
        ui.sizedBox(height: 4),
        ui.text("توالي وتوازي محلول بنفس المحرّك العام (بدون معادلات ثابتة)", size: 11, color: "#94A3B8", align: "center"),
        ui.sizedBox(height: 12),
        ui.formula("R_[par] = \\frac[R_2 \\times R_3][R_2 + R_3] = \\frac[{r2s} \\times {r3s}][{rSum}] = {rParStr}\\Omega", color: "#A78BFA", size: 14.5),
        ui.sizedBox(height: 10),
        ui.formula("R_[eq] = R_1 + R_[par] + R_4 = {reqStr}\\Omega \\quad , \\quad V_A = {va}V , \\; V_B = {vb}V", color: "#E2E8F0", size: 14.0),
        ui.sizedBox(height: 10),
        ui.formula("I_T = \\frac[V][R_[eq]] = \\frac[{vVal}][{reqStr}] = {itStr}A \\quad , \\quad P = V \\cdot I_T = {pwrStr}W", color: "#2DD4BF", size: 14.5)
      ], crossAlign: "start")
    )

  vl = volts[1]
  vr = volts[2]
  vlStr = solver.fmt2(vl)
  vrStr = solver.fmt2(vr)
  b1 = branches[0]
  b2 = branches[1]
  bm = branches[2]
  b3 = branches[3]
  b4 = branches[4]
  r1s = solver.fmt1(b1["r"])
  r2s = solver.fmt1(b2["r"])
  rms = solver.fmt1(bm["r"])
  r3s = solver.fmt1(b3["r"])
  r4s = solver.fmt1(b4["r"])
  i1s = solver.fmt2(b1["iAbs"])
  i2s = solver.fmt2(b2["iAbs"])
  ims = solver.fmt2(bm["iAbs"])
  i3s = solver.fmt2(b3["iAbs"])
  i4s = solver.fmt2(b4["iAbs"])
  dvmStr = solver.fmt2(bm["dv"])

  var stepSubtitle = "الوضع الحيّ الكامل — جميع التيارات تتدفق في آنٍ واحد"
  var eqWidgets = []

  if step == 1:
    stepSubtitle = "STEP 1 : معادلات كيرشوف KCL عند العقدتين L و R (العقدة العليا = 0V)"
    eqWidgets = [
      ui.formula("L: \\; \\frac[V_L][{r1s}] + \\frac[V_L - V_R][{rms}] + \\frac[V_L - {vVal}][{r3s}] = 0", color: "#10B981", size: 15.0),
      ui.sizedBox(height: 11),
      ui.formula("R: \\; \\frac[V_R][{r2s}] + \\frac[V_R - V_L][{rms}] + \\frac[V_R - {vVal}][{r4s}] = 0", color: "#A78BFA", size: 15.0),
      ui.sizedBox(height: 11),
      ui.formula("\\Rightarrow \\; V_L = {vlStr}V \\quad , \\quad V_R = {vrStr}V", color: "#38BDF8", size: 15.0, bold: true)
    ]
  else if step == 2:
    stepSubtitle = "STEP 2 : تفرّع التيار عند العقدة العليا (قانون أوم على الفرعين)"
    eqWidgets = [
      ui.formula("I_[{r1s}\\Omega] = \\frac[V_L][{r1s}] = \\frac[{vlStr}][{r1s}] = {i1s}A", color: "#10B981", size: 15.5),
      ui.sizedBox(height: 12),
      ui.formula("I_[{r2s}\\Omega] = \\frac[V_R][{r2s}] = \\frac[{vrStr}][{r2s}] = {i2s}A", color: "#A78BFA", size: 15.5),
      ui.sizedBox(height: 10),
      ui.formula("I_T = {i1s} + {i2s} = {itStr}A", color: "#2DD4BF", size: 14.5, bold: true)
    ]
  else if step == 3:
    stepSubtitle = "STEP 3 : اتجاه ومقدار التيار في الجسر الأوسط (المقاومة {rms}Ω)"
    imDir = if solver.absVal(bm["iElec"]) < 0.005: "0A" else: (if (if st["electronMode"] == true: bm["iElec"] > 0.0 else: bm["iConv"] > 0.0): "L \\rightarrow R" else: "R \\rightarrow L")
    hiV = if vr >= vl: vrStr else: vlStr
    loV = if vr >= vl: vlStr else: vrStr
    eqWidgets = [
      ui.formula("\\Delta V_m = |V_R - V_L| = |{vrStr} - {vlStr}| = {dvmStr}V", color: "#E2E8F0", size: 14.5),
      ui.sizedBox(height: 12),
      ui.formula("I_[{rms}\\Omega] = \\frac[{hiV} - {loV}][{rms}] = {ims}A \\quad ({imDir})", color: "#F59E0B", size: 15.5, bold: true)
    ]
  else if step == 4:
    stepSubtitle = "STEP 4 : التجمّع عند العقدة السفلى والتحقق النهائي من القدرة"
    eqWidgets = [
      ui.formula("I_T = I_[{r3s}\\Omega] + I_[{r4s}\\Omega] = {i3s} + {i4s} = {itStr}A", color: "#2DD4BF", size: 15.0),
      ui.sizedBox(height: 12),
      ui.formula("R_[eq] = \\frac[V][I_T] = \\frac[{vVal}][{itStr}] = {reqStr}\\Omega", color: "#E2E8F0", size: 15.0),
      ui.sizedBox(height: 12),
      ui.formula("P = V \\cdot I_T = {vVal} \\times {itStr} = {pwrStr}W", color: "#F59E0B", size: 15.5, bold: true)
    ]
  else:
    eqWidgets = [
      ui.formula("V_L = {vlStr}V , \\; V_R = {vrStr}V \\quad \\Rightarrow \\quad I_m = {ims}A", color: "#F59E0B", size: 14.5),
      ui.sizedBox(height: 10),
      ui.formula("I_T = {i1s} + {i2s} = {i3s} + {i4s} = {itStr}A", color: "#2DD4BF", size: 14.5),
      ui.sizedBox(height: 10),
      ui.formula("R_[eq] = \\frac[{vVal}][{itStr}] = {reqStr}\\Omega \\quad , \\quad P = {pwrStr}W", color: "#E2E8F0", size: 14.5)
    ]

  return ui.transition(
    routeKey: "calc_step_{step}_{topo}_{vVal}_{r1s}_{r2s}_{rms}_{r3s}_{r4s}",
    preset: "fadeThrough",
    durationMs: 280,
    child: ui.box(
      px: 15,
      py: 14,
      radius: 18,
      bg: "#161E29",
      borderColor: "#2A384B",
      borderWidth: 1.2,
      child: ui.column([
        ui.text("CALCULATION STEPS · خطوات الحساب", size: 13.0, bold: true, color: "#38BDF8", align: "center"),
        ui.sizedBox(height: 4),
        ui.text(stepSubtitle, size: 11.0, color: "#94A3B8", align: "center"),
        ui.sizedBox(height: 13),
        ...eqWidgets
      ], crossAlign: "start")
    )
  )

onAction(action: String, st: Map, payload: Map) async -> Map:
  ensureState(st)

  if action == "set_tab":
    st["tab"] = payload["index"]
    return st

  if action == "set_step":
    st["step"] = payload["step"]
    return st

  if action == "next_step":
    cur = st["step"]
    st["step"] = if cur >= 4: 0 else: cur + 1
    return st

  if action == "prev_step":
    cur = st["step"]
    st["step"] = if cur <= 0: 4 else: cur - 1
    return st

  if action == "auto_next":
    cur = st["step"]
    st["step"] = if cur >= 4: 1 else: cur + 1
    return st

  if action == "toggle_play":
    st["playing"] = not (st["playing"] == true)
    return st

  if action == "toggle_auto":
    nextAuto = not (st["autoStep"] == true)
    st["autoStep"] = nextAuto
    if nextAuto and st["step"] == 0:
      st["step"] = 1
    return st

  if action == "toggle_flow_mode":
    st["electronMode"] = not (st["electronMode"] == true)
    return st

  if action == "set_preset":
    pid = "{payload['id']}"
    st["preset"] = pid
    if pid == "classic":
      st["topology"] = "bridge"
      st["v"] = 10.0
      st["r1"] = 2.0
      st["r2"] = 4.0
      st["rm"] = 2.0
      st["r3"] = 3.0
      st["r4"] = 1.0
    if pid == "balanced":
      st["topology"] = "bridge"
      st["v"] = 10.0
      st["r1"] = 2.0
      st["r2"] = 4.0
      st["rm"] = 2.0
      st["r3"] = 1.0
      st["r4"] = 2.0
    if pid == "reverse":
      st["topology"] = "bridge"
      st["v"] = 10.0
      st["r1"] = 4.0
      st["r2"] = 1.0
      st["rm"] = 2.0
      st["r3"] = 1.0
      st["r4"] = 4.0
    if pid == "ladder":
      st["topology"] = "ladder"
      st["v"] = 12.0
      st["r1"] = 2.0
      st["r2"] = 6.0
      st["r3"] = 3.0
      st["r4"] = 2.0
    return st

  if action == "set_v":
    st["v"] = payload["value"] * 1.0
    st["preset"] = "custom"
    return st
  if action == "set_r1":
    st["r1"] = payload["value"] * 1.0
    st["preset"] = "custom"
    return st
  if action == "set_r2":
    st["r2"] = payload["value"] * 1.0
    st["preset"] = "custom"
    return st
  if action == "set_rm":
    st["rm"] = payload["value"] * 1.0
    st["preset"] = "custom"
    return st
  if action == "set_r3":
    st["r3"] = payload["value"] * 1.0
    st["preset"] = "custom"
    return st
  if action == "set_r4":
    st["r4"] = payload["value"] * 1.0
    st["preset"] = "custom"
    return st
  if action == "set_speed":
    st["speedMul"] = payload["value"] * 1.0
    return st

  return st

render(st: Map) -> Map:
  ensureState(st)
  tab = st["tab"]
  sol = solveCurrentCircuit(st)
  step = st["step"]
  playing = st["playing"] == true
  autoStep = st["autoStep"] == true
  electronMode = st["electronMode"] == true
  speedMul = st["speedMul"] * 1.0
  topo = "{st['topology']}"

  var tabBody = ui.column([])

  if tab == 0:
    shapes = if topo == "ladder": draw.buildLadderShapes(sol, step, electronMode, speedMul) else: draw.buildBridgeShapes(sol, step, electronMode, speedMul)
    headline = if topo == "ladder": "SERIES-PARALLEL NETWORK" else: "BRIDGE CIRCUIT CURRENTS"
    subHead = if topo == "ladder": "شبكة توالي وتوازي — حلّ حيّ بمصفوفة MNA" else: "كيف يتفرّع التيار ويتجمّع عبر الجسر؟"

    canvasCard = ui.box(
      px: 10,
      py: 12,
      radius: 20,
      bg: "#151D26",
      borderColor: "#263447",
      borderWidth: 1.3,
      child: ui.column([
        ui.text(headline, size: 15.0, bold: true, color: "#F8FAFC", align: "center"),
        ui.sizedBox(height: 3),
        ui.box(width: 110, height: 2.5, radius: 99, bg: "#38BDF8"),
        ui.sizedBox(height: 5),
        ui.text(subHead, size: 11.5, color: "#94A3B8", align: "center"),
        ui.sizedBox(height: 6),
        ui.canvas(
          key: "circuit_stage_{topo}",
          height: 278,
          bg: "#151D26",
          gridColor: "#1F2B38",
          xMin: -0.4,
          xMax: 11.0,
          yMin: 0.0,
          yMax: 7.5,
          showGrid: true,
          showAxes: false,
          interactive: true,
          showControls: false,
          showBounds: false,
          allowTrace: false,
          animate: true,
          playing: playing,
          timeScale: speedMul,
          shapes: shapes
        )
      ], crossAlign: "center")
    )

    stepBar = ui.row([
      stepBtn("الكل ⚡", step == 0, 0),
      stepBtn("1 KCL", step == 1, 1),
      stepBtn("2 تفرّع", step == 2, 2),
      stepBtn("3 جسر", step == 3, 3),
      stepBtn("4 تحقق", step == 4, 4)
    ], mainSize: "max", gap: 5)

    ctrlRow = ui.row([
      ui.expanded(
        child: ui.animatedBox(
          durationMs: 200,
          px: 8,
          py: 9,
          radius: 12,
          bg: if autoStep: "#0284C7" else: "#1E293B",
          borderColor: if autoStep: "#38BDF8" else: "#334155",
          borderWidth: 1.2,
          align: "center",
          onTap: "toggle_auto",
          child: ui.text(if autoStep: "⏸ إيقاف التتابع" else: "▶ عرض تلقائي", size: 11.5, bold: true, color: "#FFFFFF", maxLines: 1)
        )
      ),
      ui.expanded(
        child: ui.animatedBox(
          durationMs: 200,
          px: 8,
          py: 9,
          radius: 12,
          bg: if playing: "#134E4A" else: "#1E293B",
          borderColor: if playing: "#2DD4BF" else: "#334155",
          borderWidth: 1.2,
          align: "center",
          onTap: "toggle_play",
          child: ui.text(if playing: "⏸ إيقاف الحركة" else: "▶ تشغيل الحركة", size: 11.5, bold: true, color: "#CCFBF1", maxLines: 1)
        )
      ),
      ui.expanded(
        child: ui.animatedBox(
          durationMs: 200,
          px: 8,
          py: 9,
          radius: 12,
          bg: "#1E293B",
          borderColor: "#334155",
          borderWidth: 1.2,
          align: "center",
          onTap: "toggle_flow_mode",
          child: ui.text(if electronMode: "إلكترون −→+" else: "اصطلاحي +→−", size: 11.0, bold: true, color: "#7DD3FC", maxLines: 1)
        )
      )
    ], mainSize: "max", gap: 6)

    tabBody = ui.column([
      canvasCard,
      ui.sizedBox(height: 10),
      stepBar,
      ui.sizedBox(height: 8),
      ctrlRow,
      ui.sizedBox(height: 10),
      buildCalculationCard(st, sol)
    ])

  if tab == 1:
    var bridgeOnly = []
    if topo == "bridge":
      bridgeOnly = [
        ui.slider(
          key: "sl_rm",
          label: "المقاومة الوسطى — الجسر Rm ({solver.fmt1(st['rm'])}Ω)",
          value: st["rm"],
          min: 1.0,
          max: 10.0,
          divisions: 18,
          onChanged: "set_rm"
        )
      ]

    tabBody = ui.column([
      ui.box(
        px: 14,
        py: 13,
        radius: 18,
        bg: "#161E29",
        borderColor: "#2A384B",
        borderWidth: 1.2,
        child: ui.column([
          ui.text("قوالب دارات جاهزة للتجربة الفورية", size: 13.5, bold: true, color: "#38BDF8"),
          ui.sizedBox(height: 9),
          ui.row([
            presetCard("قنطرة الدرس", "10V · 2,4,2,3,1Ω", st["preset"] == "classic", "classic"),
            presetCard("قنطرة متوازنة", "تيار الجسر = 0A", st["preset"] == "balanced", "balanced")
          ], mainSize: "max", gap: 7),
          ui.sizedBox(height: 7),
          ui.row([
            presetCard("عكس الجسر", "التيار R → L", st["preset"] == "reverse", "reverse"),
            presetCard("توالي وتوازي", "12V · 4 مقاومات", st["preset"] == "ladder", "ladder")
          ], mainSize: "max", gap: 7)
        ])
      ),
      ui.sizedBox(height: 12),
      ui.box(
        px: 14,
        py: 13,
        radius: 18,
        bg: "#161E29",
        borderColor: "#2A384B",
        borderWidth: 1.2,
        child: ui.column([
          ui.text("تعديل الجهد والمقاومات حيّاً", size: 13.5, bold: true, color: "#F8FAFC"),
          ui.sizedBox(height: 4),
          ui.text("كل تغيير يُعيد حل مصفوفة العقد ويعدّل سرعة واتجاه الشحنات فوراً", size: 11, color: "#94A3B8"),
          ui.sizedBox(height: 10),
          ui.slider(key: "sl_v", label: "جهد المصدر V ({solver.fmt1(st['v'])}V)", value: st["v"], min: 2.0, max: 24.0, divisions: 22, onChanged: "set_v"),
          ui.slider(key: "sl_r1", label: "المقاومة R1 ({solver.fmt1(st['r1'])}Ω)", value: st["r1"], min: 1.0, max: 10.0, divisions: 18, onChanged: "set_r1"),
          ui.slider(key: "sl_r2", label: "المقاومة R2 ({solver.fmt1(st['r2'])}Ω)", value: st["r2"], min: 1.0, max: 10.0, divisions: 18, onChanged: "set_r2"),
          ...bridgeOnly,
          ui.slider(key: "sl_r3", label: "المقاومة R3 ({solver.fmt1(st['r3'])}Ω)", value: st["r3"], min: 1.0, max: 10.0, divisions: 18, onChanged: "set_r3"),
          ui.slider(key: "sl_r4", label: "المقاومة R4 ({solver.fmt1(st['r4'])}Ω)", value: st["r4"], min: 1.0, max: 10.0, divisions: 18, onChanged: "set_r4"),
          ui.slider(key: "sl_spd", label: "سرعة حركة الشحنات ({solver.fmt2(speedMul)}×)", value: speedMul, min: 0.3, max: 2.5, divisions: 22, onChanged: "set_speed")
        ])
      )
    ])

  if tab == 2:
    branches = sol["branches"]
    branchRows = []
    for b in branches:
      branchRows.add(ui.box(
        px: 12,
        py: 9,
        radius: 12,
        bg: "#111822",
        borderColor: "#243244",
        borderWidth: 1,
        child: ui.row([
          ui.box(width: 10, height: 10, circle: true, bg: "{b['color']}"),
          ui.expanded(
            child: ui.column([
              ui.text("{b['name']} ({solver.fmt1(b['r'])}Ω)", size: 12, bold: true, color: "#F1F5F9"),
              ui.ltr(ui.text("ΔV = {solver.fmt2(b['dv'])}V  ·  P = {solver.fmt2(b['power'])}W", size: 10.5, color: "#94A3B8"))
            ], crossAlign: "start")
          ),
          ui.box(
            px: 9,
            py: 4,
            radius: 8,
            bg: "#1E293B",
            borderColor: "{b['color']}",
            borderWidth: 1,
            child: ui.ltr(ui.text("{solver.fmt2(b['iAbs'])}A", size: 12, bold: true, color: "{b['color']}", tabular: true))
          )
        ], mainSize: "max", gap: 9)
      ))
      branchRows.add(ui.sizedBox(height: 7))

    volts = sol["voltages"]
    kclL = solver.absVal(sol["nodeNet"][1])
    kclR = solver.absVal(sol["nodeNet"][2])
    pDiff = solver.absVal(sol["totalPower"] - sol["sumBranchPower"])

    tabBody = ui.column([
      ui.row([
        miniKpi("التيار الكلي", "{solver.fmt2(sol['totalCurrent'])}A", "#2DD4BF"),
        miniKpi("المقاومة المكافئة", "{solver.fmt2(sol['rEq'])}Ω", "#38BDF8"),
        miniKpi("القدرة الكلية", "{solver.fmt1(sol['totalPower'])}W", "#F59E0B")
      ], mainSize: "max", gap: 7),
      ui.sizedBox(height: 11),
      ui.box(
        px: 14,
        py: 13,
        radius: 18,
        bg: "#161E29",
        borderColor: "#2A384B",
        borderWidth: 1.2,
        child: ui.column([
          ui.text("تحليل كل فرع (قانون أوم والقدرة المبدّدة)", size: 13.5, bold: true, color: "#F8FAFC"),
          ui.sizedBox(height: 10),
          ...branchRows
        ])
      ),
      ui.sizedBox(height: 11),
      ui.box(
        px: 14,
        py: 13,
        radius: 18,
        bg: "#0F2922",
        borderColor: "#10B981",
        borderWidth: 1.1,
        child: ui.column([
          ui.text("التحقق الفيزيائي التلقائي (كيرشوف + حفظ الطاقة)", size: 13, bold: true, color: "#6EE7B7"),
          ui.sizedBox(height: 8),
          ui.formula("V_1 = {solver.fmt2(volts[1])}V , \\; V_2 = {solver.fmt2(volts[2])}V , \\; V_3 = {solver.fmt1(volts[3])}V", color: "#D1FAE5", size: 13.5),
          ui.sizedBox(height: 6),
          ui.formula("\\Sigma I_[L] = {solver.fmt2(kclL)}A , \\; \\Sigma I_[R] = {solver.fmt2(kclR)}A \\; \\checkmark", color: "#34D399", size: 13.5),
          ui.sizedBox(height: 6),
          ui.formula("|P_[src] - \\Sigma I^2 R| = {solver.fmt2(pDiff)}W \\; \\checkmark", color: "#34D399", size: 13.5)
        ], crossAlign: "start")
      )
    ])

  t0 = map:
    "title": "الدارة"
    "icon": "bolt"
  t1 = map:
    "title": "القيم"
    "icon": "tune"
  t2 = map:
    "title": "التحليل"
    "icon": "analytics"

  return ui.page(
    title: "مختبر الدارات الحيّ",
    subtitle: "محرك MNA بقدس الصافية · 60 FPS",
    theme: "dark",
    bg: "#0E141C",
    accentColor: "#38BDF8",
    rtl: true,
    scroll: true,
    body: ui.ticker(
      key: "circuit_auto_step",
      intervalMs: 3600,
      running: autoStep and tab == 0,
      onTick: "auto_next",
      child: ui.segmentedTabs(
        key: "circuit_lab_tabs",
        tabs: [t0, t1, t2],
        activeIndex: tab,
        onChanged: "set_tab",
        accentColor: "#38BDF8",
        bg: "#161F2C",
        pillBg: "#0E141C",
        swipeable: true,
        draggable: true,
        transitionType: "slide",
        gap: 11,
        body: tabBody
      )
    )
  )
''');

Future<void> main() async {
  const scratch =
      '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13/scratch';

  final iconBytes = File('$scratch/icon_circuit_lab_light.png').readAsBytesSync();
  final kp = generateEd25519KeyPair();

  final manifest = QudsAppManifest(
    id: 'org.quds.circuit_lab',
    name: 'مختبر الدارات الحيّ',
    version: '1.0.0',
    description:
        'محاكي دارات كهربائية تفاعلي 100% بلغة قدس (بدون أي تخصيص للغة أو الـ SDK): محرّك تحليل عقدي عام (MNA)، حركة شحنات 60 FPS، وخطوات حسابية بكسور رياضية حقيقية.',
    entryPoint: 'main.quds',
    hostType: QudsRuntimeType.ui,
    requiredCapabilities: const ['quds:ui@1'],
    tags: const ['circuits', 'physics', 'education', 'math', 'animation'],
    accentColor: '#38BDF8',
  );

  final files = <String, String>{
    'circuit_solver.quds': circuitSolverSource,
    'schematic_draw.quds': schematicDrawSource,
    'main.quds': circuitLabMainSource,
  };

  final pkg = QappPackage.build(
    manifest: manifest,
    files: files,
    iconPng: iconBytes,
    includeBytecode: true,
    includeSourceFallback: true,
  );
  final encoded = QappCodec.encode(pkg, signingSeed: kp.seed);
  final outPath = '$scratch/quds_circuit_lab_v1.qapp';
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

  // Verify exact math + full interactive Qapp lifecycle in isolated runner!
  final session = QudsSession(
    projectWorkspace: QudsWorkspace(files: decoded.package.bundle.files),
  );
  final mathCheck = await session.run('''
use circuit_solver as solver

r1 = map:
  "id": "r1"
  "name": "R1"
  "n1": 0
  "n2": 1
  "r": 2.0
  "color": "#10B981"
r2 = map:
  "id": "r2"
  "name": "R2"
  "n1": 0
  "n2": 2
  "r": 4.0
  "color": "#A78BFA"
rm = map:
  "id": "rm"
  "name": "Rm"
  "n1": 1
  "n2": 2
  "r": 2.0
  "color": "#F59E0B"
r3 = map:
  "id": "r3"
  "name": "R3"
  "n1": 1
  "n2": 3
  "r": 3.0
  "color": "#FB7185"
r4 = map:
  "id": "r4"
  "name": "R4"
  "n1": 2
  "n2": 3
  "r": 1.0
  "color": "#38BDF8"
s0 = map:
  "id": "v1"
  "pos": 3
  "neg": 0
  "v": 10.0

sol = solver.solveNetwork(4, [r1, r2, rm, r3, r4], [s0])
sol
''');
  if (!mathCheck.succeeded) {
    throw StateError('Math check failed: ${mathCheck.error}');
  }
  final sol = mathCheck.value as Map<Object?, Object?>;
  final volts = sol['voltages'] as List<Object?>;
  final branches = sol['branches'] as List<Object?>;
  final vl = (volts[1] as num).toDouble();
  final vr = (volts[2] as num).toDouble();
  final it = (sol['totalCurrent'] as num).toDouble();
  final rEq = (sol['rEq'] as num).toDouble();
  final pwr = (sol['totalPower'] as num).toDouble();
  final i1 = ((branches[0] as Map)['iElec'] as num).toDouble();
  final i2 = ((branches[1] as Map)['iElec'] as num).toDouble();
  final im = ((branches[2] as Map)['iElec'] as num).toDouble();
  final i3 = ((branches[3] as Map)['iElec'] as num).toDouble();
  final i4 = ((branches[4] as Map)['iElec'] as num).toDouble();

  void assertNear(String name, double actual, double expected) {
    if ((actual - expected).abs() > 1e-4) {
      throw StateError('$name mismatch: got $actual, expected $expected');
    }
  }

  assertNear('V_L', vl, 5.2);
  assertNear('V_R', vr, 7.2);
  assertNear('I_1 (2Ω)', i1, 2.6);
  assertNear('I_2 (4Ω)', i2, 1.8);
  assertNear('I_m (2Ω)', im, 1.0);
  assertNear('I_3 (3Ω)', i3, 1.6);
  assertNear('I_4 (1Ω)', i4, 2.8);
  assertNear('I_T', it, 4.4);
  assertNear('R_eq', rEq, 10.0 / 4.4);
  assertNear('P', pwr, 44.0);
  stdout.writeln(
    '  MNA Exact Match Verified: V_L=5.2V, V_R=7.2V, I=[2.6, 1.8, 1.0, 1.6, 2.8]A, I_T=4.4A, R_eq=${rEq.toStringAsFixed(2)}Ω, P=44.0W',
  );

  final tmpDir = Directory.systemTemp.createTempSync('circuit_lab_verify_');
  try {
    final ws = QudsWorkspace(files: decoded.package.bundle.files);
    final runner = await QappIsolatedRunner.spawn(
      workspace: ws,
      workDirPath: tmpDir.path,
    );
    try {
      var st = <String, Object?>{};
      final r0 = await runner.render(st);
      if (!r0.ok || r0.uiTree is! Map) {
        throw StateError('Initial render failed: ${r0.error}');
      }
      st = r0.state ?? st;
      stdout.writeln('  Initial render OK');

      final actions = <(String, Map<String, Object?>)>[
        ('set_step', {'step': 1}),
        ('set_step', {'step': 2}),
        ('set_step', {'step': 3}),
        ('set_step', {'step': 4}),
        ('auto_next', {}),
        ('toggle_flow_mode', {}),
        ('toggle_auto', {}),
        ('toggle_play', {}),
        ('set_tab', {'index': 1}),
        ('set_preset', {'id': 'balanced'}),
        ('set_preset', {'id': 'reverse'}),
        ('set_preset', {'id': 'ladder'}),
        ('set_tab', {'index': 0}),
        ('set_tab', {'index': 2}),
        ('set_preset', {'id': 'classic'}),
        ('set_r1', {'value': 3.0}),
      ];
      for (final (act, pay) in actions) {
        final res = await runner.dispatchAction(act, st, pay);
        if (!res.ok || res.uiTree is! Map) {
          throw StateError('Action "$act" failed: ${res.error}');
        }
        st = res.state ?? st;
      }
      stdout.writeln('  All ${actions.length} interactive actions OK!');
      stdout.writeln('\nLIVE VERIFIED org.quds.circuit_lab v1.0.0 — 100% PASS!');
    } finally {
      await runner.dispose();
    }
  } finally {
    tmpDir.deleteSync(recursive: true);
  }
}
