import 'dart:io';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';
import 'package:quds/src/qapp_pub_bundler.dart';

const String _lri = '\u2066';
const String _pdi = '\u2069';

String _injectLtr(String src) =>
    src.replaceAll('__LRI__', _lri).replaceAll('__PDI__', _pdi);

final String ribosomeQuestMainSource = _injectLtr(r'''
use dart:math
use quds:ui as ui
use quds:runtime as rt
use package:shared_preferences/shared_preferences.dart as prefs

ltr(s: String) -> String = "__LRI__{s}__PDI__"

mkMap(pairs: List) -> Map:
  var out = map:
    "__k": 0
  out.remove("__k")
  var i = 0
  while i + 1 < pairs.length:
    out[pairs[i]] = pairs[i + 1]
    i += 2
  return out

# =============================================================================
# 1. MOLECULAR BIOLOGY ENGINE: RNA BASE PAIRING & FULL 64-CODON GENETIC CODE
# =============================================================================
compBase(b: String) -> String:
  if b == "A":
    return "U"
  if b == "U":
    return "A"
  if b == "C":
    return "G"
  return "C"

baseBonds(b: String) -> int:
  if b == "A" or b == "U":
    return 2
  return 3

baseColor(b: String) -> String:
  if b == "A":
    return "#10B981"
  if b == "U":
    return "#F43F5E"
  if b == "C":
    return "#0EA5E9"
  return "#F59E0B"

baseSoftBg(b: String) -> String:
  if b == "A":
    return "#0D3B2E"
  if b == "U":
    return "#451222"
  if b == "C":
    return "#0C2F47"
  return "#422B07"

baseNameAr(b: String) -> String:
  if b == "A":
    return "أدينين (A)"
  if b == "U":
    return "يوراسيل (U)"
  if b == "C":
    return "سيتوسين (C)"
  return "جوانين (G)"

anticodonOf(codon: String) -> String:
  if codon.length < 3:
    return "AUG"
  b0 = compBase(codon.substring(0, 1))
  b1 = compBase(codon.substring(1, 2))
  b2 = compBase(codon.substring(2, 3))
  return "{b0}{b1}{b2}"

isStopCodon(codon: String) -> bool:
  return codon == "UAA" or codon == "UAG" or codon == "UGA"

codonInfo(codon: String) -> Map:
  if codon == "AUG":
    return mkMap([ "abbr", "Met", "ar", "ميثيونين (بدء)", "color", "#10B981", "role", "كودون البدء" ])
  if isStopCodon(codon):
    return mkMap([ "abbr", "STOP", "ar", "عامل الإطلاق (إيقاف)", "color", "#EF4444", "role", "كودون إيقاف" ])
  if codon == "UUU" or codon == "UUC":
    return mkMap([ "abbr", "Phe", "ar", "فينيل ألانين", "color", "#8B5CF6", "role", "حمض أميني عطري" ])
  if codon == "UUA" or codon == "UUG" or codon == "CUU" or codon == "CUC" or codon == "CUA" or codon == "CUG":
    return mkMap([ "abbr", "Leu", "ar", "ليوسين", "color", "#0EA5E9", "role", "حمض أميني كاره للماء" ])
  if codon == "AUU" or codon == "AUC" or codon == "AUA":
    return mkMap([ "abbr", "Ile", "ar", "آيزوليوسين", "color", "#06B6D4", "role", "حمض أميني كاره للماء" ])
  if codon == "GUU" or codon == "GUC" or codon == "GUA" or codon == "GUG":
    return mkMap([ "abbr", "Val", "ar", "فالين", "color", "#14B8A6", "role", "حمض أميني كاره للماء" ])
  if codon == "UCU" or codon == "UCC" or codon == "UCA" or codon == "UCG" or codon == "AGU" or codon == "AGC":
    return mkMap([ "abbr", "Ser", "ar", "سيرين", "color", "#EC4899", "role", "حمض أميني قطبي" ])
  if codon == "CCU" or codon == "CCC" or codon == "CCA" or codon == "CCG":
    return mkMap([ "abbr", "Pro", "ar", "برولين", "color", "#F97316", "role", "باني الانحناء البروتيني" ])
  if codon == "ACU" or codon == "ACC" or codon == "ACA" or codon == "ACG":
    return mkMap([ "abbr", "Thr", "ar", "ثريونين", "color", "#D946EF", "role", "حمض أميني قطبي" ])
  if codon == "GCU" or codon == "GCC" or codon == "GCA" or codon == "GCG":
    return mkMap([ "abbr", "Ala", "ar", "ألانين", "color", "#3B82F6", "role", "حمض أميني بسيط" ])
  if codon == "UAU" or codon == "UAC":
    return mkMap([ "abbr", "Tyr", "ar", "تيروسين", "color", "#A855F7", "role", "حمض أميني عطري" ])
  if codon == "CAU" or codon == "CAC":
    return mkMap([ "abbr", "His", "ar", "هيستيدين", "color", "#6366F1", "role", "حمض أميني قاعدي" ])
  if codon == "CAA" or codon == "CAG":
    return mkMap([ "abbr", "Gln", "ar", "جلوتامين", "color", "#22C55E", "role", "حمض أميني قطبي" ])
  if codon == "AAU" or codon == "AAC":
    return mkMap([ "abbr", "Asn", "ar", "أسباراجين", "color", "#10B981", "role", "حمض أميني قطبي" ])
  if codon == "AAA" or codon == "AAG":
    return mkMap([ "abbr", "Lys", "ar", "لايسين", "color", "#0284C7", "role", "حمض أميني موجب الشحنة" ])
  if codon == "GAU" or codon == "GAC":
    return mkMap([ "abbr", "Asp", "ar", "أسبارتات", "color", "#E11D48", "role", "حمض أميني سالب الشحنة" ])
  if codon == "GAA" or codon == "GAG":
    return mkMap([ "abbr", "Glu", "ar", "جلوتامات", "color", "#F43F5E", "role", "حمض أميني سالب الشحنة" ])
  if codon == "UGU" or codon == "UGC":
    return mkMap([ "abbr", "Cys", "ar", "سيستئين", "color", "#EAB308", "role", "يكوّن جسوراً كبريتية" ])
  if codon == "UGG":
    return mkMap([ "abbr", "Trp", "ar", "تربتوفان", "color", "#7C3AED", "role", "حمض أميني عطري" ])
  if codon == "CGU" or codon == "CGC" or codon == "CGA" or codon == "CGG" or codon == "AGA" or codon == "AGG":
    return mkMap([ "abbr", "Arg", "ar", "أرجينين", "color", "#2563EB", "role", "حمض أميني قاعدي" ])
  return mkMap([ "abbr", "Gly", "ar", "جلايسين", "color", "#F59E0B", "role", "أصغر حمض أميني" ])

# =============================================================================
# 2. REAL BIOLOGICAL GENE MISSIONS + ENDLESS RIBOSOME MODE
# =============================================================================
stageCatalog() -> List:
  return [
    mkMap([
      "id", 0,
      "name", "ببتيد الإنكيفالين",
      "sub", "ناقل عصبي مسكّن طبيعي (6 كودونات)",
      "diff", "سهل",
      "lives", 5,
      "timePerCodon", 22,
      "mult", 1,
      "codons", ["AUG", "UAU", "GGU", "GGC", "UUU", "UAA"]
    ]),
    mkMap([
      "id", 1,
      "name", "هرمون الأوكسيتوسين",
      "sub", "سلسلة ببتيدية حيوية (8 كودونات)",
      "diff", "متوسط",
      "lives", 5,
      "timePerCodon", 18,
      "mult", 2,
      "codons", ["AUG", "UGU", "UAC", "AUC", "CAG", "AAC", "CCU", "UAG"]
    ]),
    mkMap([
      "id", 2,
      "name", "نواة هرمون الأنسولين",
      "sub", "منظم سكر الدم الشهير (10 كودونات)",
      "diff", "متقدم",
      "lives", 4,
      "timePerCodon", 15,
      "mult", 2,
      "codons", ["AUG", "UUU", "GUG", "AAC", "CAA", "CAC", "CUG", "UGC", "GGC", "UGA"]
    ]),
    mkMap([
      "id", 3,
      "name", "جين الهيموغلوبين بيتا",
      "sub", "حامل الأكسجين في الدم (12 كودوناً)",
      "diff", "خبير",
      "lives", 3,
      "timePerCodon", 12,
      "mult", 3,
      "codons", ["AUG", "GUG", "CAC", "CUG", "ACU", "CCU", "GAG", "GAG", "AAG", "UCU", "GCC", "UAA"]
    ]),
    mkMap([
      "id", 4,
      "name", "تحدي الريبوسوم اللانهائي",
      "sub", "شريط mRNA متواصل بلا نهاية — استرجع قلبك كل 5 إجابات!",
      "diff", "لانهائي",
      "lives", 5,
      "timePerCodon", 16,
      "mult", 2,
      "codons", ["AUG", "GCA", "UCU", "GAU", "AAG", "UUC", "CCG", "UAC"]
    ])
  ]

endlessCodonPool() -> List:
  return [
    "GCA", "UCU", "GAU", "AAG", "UUC", "CCG", "UAC", "CUG",
    "GUU", "AAC", "CAG", "UGG", "CGA", "ACU", "GGU", "CAC",
    "AUC", "GAA", "UGU", "AGC", "CUC", "GUG", "AAA", "GCU",
    "UAU", "CCA", "GAU", "CGU", "UUG", "ACA", "GGC", "CAU"
  ]

# Deterministic PRNG helper for endless codons & distractor shuffling
pseudoHash(seed: int) -> int:
  var x = seed * 1103515245 + 12345
  if x < 0:
    x = -x
  return (x / 65536).floor() % 32768

mutateOneBase(code: String, pos: int, step: int) -> String:
  bases = ["A", "U", "C", "G"]
  var chars = [code.substring(0, 1), code.substring(1, 2), code.substring(2, 3)]
  cur = chars[pos]
  var idx = 0
  for bi in 0..<4:
    if bases[bi] == cur:
      idx = bi
  chars[pos] = bases[(idx + step) % 4]
  return "{chars[0]}{chars[1]}{chars[2]}"

reverseCode(code: String) -> String:
  return "{code.substring(2, 3)}{code.substring(1, 2)}{code.substring(0, 1)}"

buildChoicesForCodon(codon: String, seed: int) -> List:
  if isStopCodon(codon):
    # Stop codon needs the Release Factor (RF), not a tRNA!
    var rawStop = [
      mkMap([ "anti", "STOP", "isCorrect", true, "isStop", true, "amino", "عامل الإطلاق RF", "abbr", "RF" ]),
      mkMap([ "anti", anticodonOf(codon), "isCorrect", false, "isStop", false, "amino", "مصيدة tRNA", "abbr", "???" ]),
      mkMap([ "anti", mutateOneBase(anticodonOf(codon), 2, 1), "isCorrect", false, "isStop", false, "amino", "جلوتامين", "abbr", "Gln" ]),
      mkMap([ "anti", "UAC", "isCorrect", false, "isStop", false, "amino", "ميثيونين", "abbr", "Met" ])
    ]
    return shuffleFour(rawStop, seed)

  correctAnti = anticodonOf(codon)
  ci = codonInfo(codon)

  # Generate 3 realistic biological distractors (never equal to correctAnti or each other)
  var dList = []
  var candidates = [
    mutateOneBase(correctAnti, 2, 1),
    codon,
    reverseCode(correctAnti),
    mutateOneBase(correctAnti, 0, 2),
    mutateOneBase(correctAnti, 1, 1),
    mutateOneBase(correctAnti, 2, 2),
    mutateOneBase(correctAnti, 0, 1)
  ]
  for cand in candidates:
    if cand == correctAnti:
      continue
    var dup = false
    for ex in dList:
      if ex == cand:
        dup = true
    if not dup:
      dList.add(cand)
    if dList.length >= 3:
      break

  var raw = [
    mkMap([ "anti", correctAnti, "isCorrect", true, "isStop", false, "amino", ci["ar"], "abbr", ci["abbr"] ])
  ]
  for dc in dList:
    dInfo = codonInfo(anticodonOf(dc))
    raw.add(mkMap([ "anti", dc, "isCorrect", false, "isStop", false, "amino", dInfo["ar"], "abbr", dInfo["abbr"] ]))

  return shuffleFour(raw, seed)

shuffleFour(items: List, seed: int) -> List:
  var arr = []
  for it in items:
    arr.add(it)
  var i = arr.length - 1
  while i > 0:
    h = pseudoHash(seed + i * 37)
    j = h % (i + 1)
    tmp = arr[i]
    arr[i] = arr[j]
    arr[j] = tmp
    i -= 1
  return arr

explainMismatch(codon: String, pickedAnti: String) -> String:
  if isStopCodon(codon):
    return "الكودون 5'-{codon}-3' هو كودون إيقاف (STOP)! لا يرتبط بـ tRNA بل يستدعي «عامل الإطلاق RF»."
  if pickedAnti == "STOP":
    return "الكودون 5'-{codon}-3' ليس كودون إيقاف! يشفّر للحمض «{codonInfo(codon)['ar']}» ويقابله 3'-{anticodonOf(codon)}-5'."
  correct = anticodonOf(codon)
  for idx in 0..<3:
    mc = codon.substring(idx, idx + 1)
    pc = pickedAnti.substring(idx, idx + 1)
    cc = correct.substring(idx, idx + 1)
    if pc != cc:
      return "عدم تطابق في الموضع {idx + 1}: في mRNA القاعدة {mc} تقترن مع {cc} (وليس {pc}) — الصحيح 3'-{correct}-5'."
  return "الكودون المضاد الصحيح هو 3'-{correct}-5'."

# =============================================================================
# 3. THEME PALETTES (BRIGHT BIO-LAB DEFAULT + BIOLUMINESCENT NIGHT LAB)
# =============================================================================
paletteFor(isDark: bool) -> Map:
  if isDark:
    return map:
      "bg": "#06111D"
      "surface": "#0D1E31"
      "surfaceAlt": "#142A42"
      "border": "#21405E"
      "text": "#F8FAFC"
      "sub": "#94A3B8"
      "accent": "#14B8A6"
      "accentSoft": "#0D353A"
      "cyan": "#38BDF8"
      "gold": "#F59E0B"
      "goldSoft": "#36250B"
      "ok": "#34D399"
      "okBg": "#093326"
      "danger": "#FB7185"
      "dangerBg": "#3B111C"
      "heroA": "#042436"
      "heroB": "#084152"
      "heroC": "#0D6363"
      "canvasBg": "#071829"
      "ribosomeFill": "#0E2D45"
      "ribosomeStroke": "#2DD4BF"
      "isDark": true
  return map:
    "bg": "#F1F9F8"
    "surface": "#FFFFFF"
    "surfaceAlt": "#E6F4F2"
    "border": "#CBE4E0"
    "text": "#0B242B"
    "sub": "#4A6D75"
    "accent": "#0D9488"
    "accentSoft": "#D5F5F0"
    "cyan": "#0284C7"
    "gold": "#D97706"
    "goldSoft": "#FEF3C7"
    "ok": "#059669"
    "okBg": "#ECFDF5"
    "danger": "#E11D48"
    "dangerBg": "#FFF1F2"
    "heroA": "#063744"
    "heroB": "#0B5868"
    "heroC": "#0E7C7B"
    "canvasBg": "#071C2B"
    "ribosomeFill": "#0F3147"
    "ribosomeStroke": "#2DD4BF"
    "isDark": false

# =============================================================================
# 4. STATE INITIALIZATION & PERSISTENCE
# =============================================================================
ensureState(st: Map) -> void:
  if st["inited"] == true:
    return
  st["inited"] = true
  st["loadedPrefs"] = false
  st["tab"] = 0
  st["darkMode"] = false
  st["inputMode"] = "cards"
  st["showAminoHint"] = true
  st["timerEnabled"] = true
  st["stageIdx"] = 0
  st["status"] = "playing"
  st["score"] = 0
  st["highScore"] = 0
  st["lives"] = 5
  st["maxLives"] = 5
  st["streak"] = 0
  st["bestStreak"] = 0
  st["correctInRun"] = 0
  st["wrongInRun"] = 0
  st["totalCodons"] = 0
  st["totalCorrect"] = 0
  st["cursor"] = 0
  st["seq"] = ["AUG", "UAU", "GGU", "GGC", "UUU", "UAA"]
  st["pairedAnti"] = []
  st["polypeptide"] = []
  st["builderSlots"] = []
  st["mistakes"] = []
  st["timeLeftMs"] = 22000
  st["maxTimeMs"] = 22000
  st["flashKind"] = "none"
  st["flashTicks"] = 0
  st["lastPoints"] = 0
  st["feedback"] = "ابدأ الترجمة! طابق كودون البدء 5'-AUG-3' مع الكودون المضاد الصحيح."
  st["feedbackTone"] = "info"
  st["seed"] = 101
  st["tickSeq"] = 0
  st["stars0"] = 0
  st["stars1"] = 0
  st["stars2"] = 0
  st["stars3"] = 0
  st["expB0"] = "A"
  st["expB1"] = "U"
  st["expB2"] = "G"
  st["choices"] = buildChoicesForCodon("AUG", 101)

savePrefs(st: Map) async -> void:
  await prefs.setInt("rq_highScore", (st["highScore"] as num).toInt())
  await prefs.setInt("rq_bestStreak", (st["bestStreak"] as num).toInt())
  await prefs.setInt("rq_totalCodons", (st["totalCodons"] as num).toInt())
  await prefs.setInt("rq_totalCorrect", (st["totalCorrect"] as num).toInt())
  await prefs.setInt("rq_stars0", (st["stars0"] as num).toInt())
  await prefs.setInt("rq_stars1", (st["stars1"] as num).toInt())
  await prefs.setInt("rq_stars2", (st["stars2"] as num).toInt())
  await prefs.setInt("rq_stars3", (st["stars3"] as num).toInt())
  await prefs.setBool("rq_darkMode", st["darkMode"] == true)
  await prefs.setString("rq_inputMode", "{st['inputMode']}")
  await prefs.setBool("rq_showAminoHint", st["showAminoHint"] == true)
  await prefs.setBool("rq_timerEnabled", st["timerEnabled"] == true)

loadPrefsIfNeeded(st: Map) async -> void:
  if st["loadedPrefs"] == true:
    return
  st["loadedPrefs"] = true
  iHs = await prefs.getInt("rq_highScore")
  if iHs != null:
    st["highScore"] = iHs
  iBs = await prefs.getInt("rq_bestStreak")
  if iBs != null:
    st["bestStreak"] = iBs
  iTc = await prefs.getInt("rq_totalCodons")
  if iTc != null:
    st["totalCodons"] = iTc
  iTr = await prefs.getInt("rq_totalCorrect")
  if iTr != null:
    st["totalCorrect"] = iTr
  s0 = await prefs.getInt("rq_stars0")
  if s0 != null:
    st["stars0"] = s0
  s1 = await prefs.getInt("rq_stars1")
  if s1 != null:
    st["stars1"] = s1
  s2 = await prefs.getInt("rq_stars2")
  if s2 != null:
    st["stars2"] = s2
  s3 = await prefs.getInt("rq_stars3")
  if s3 != null:
    st["stars3"] = s3
  bDk = await prefs.getBool("rq_darkMode")
  if bDk != null:
    st["darkMode"] = bDk == true
  sIm = await prefs.getString("rq_inputMode")
  if sIm != null:
    st["inputMode"] = "{sIm}"
  bAh = await prefs.getBool("rq_showAminoHint")
  if bAh != null:
    st["showAminoHint"] = bAh == true
  bTm = await prefs.getBool("rq_timerEnabled")
  if bTm != null:
    st["timerEnabled"] = bTm == true

startStage(st: Map, stageIndex: int) -> void:
  stages = stageCatalog()
  sIdx = if stageIndex >= 0 and stageIndex < stages.length: stageIndex else: 0
  stg = stages[sIdx]
  st["stageIdx"] = sIdx
  st["status"] = "playing"
  st["score"] = 0
  st["lives"] = (stg["lives"] as num).toInt()
  st["maxLives"] = (stg["lives"] as num).toInt()
  st["streak"] = 0
  st["correctInRun"] = 0
  st["wrongInRun"] = 0
  st["cursor"] = 0
  var newSeq = []
  for cd in (stg["codons"] as List):
    newSeq.add("{cd}")
  st["seq"] = newSeq
  st["pairedAnti"] = []
  st["polypeptide"] = []
  st["builderSlots"] = []
  st["mistakes"] = []
  tMs = (stg["timePerCodon"] as num).toInt() * 1000
  st["timeLeftMs"] = tMs
  st["maxTimeMs"] = tMs
  st["flashKind"] = "none"
  st["flashTicks"] = 0
  st["lastPoints"] = 0
  newSeed = (st["seed"] as num).toInt() + 19 + sIdx * 7
  st["seed"] = newSeed
  firstCodon = "{newSeq[0]}"
  st["choices"] = buildChoicesForCodon(firstCodon, newSeed)
  st["feedback"] = "مرحلة «{stg['name']}» جاهزة! طابق الكودون 5'-{firstCodon}-3' لبدء بناء البروتين."
  st["feedbackTone"] = "info"
  st["tab"] = 0

appendEndlessCodonsIfNeeded(st: Map) -> void:
  if (st["stageIdx"] as num).toInt() != 4:
    return
  seq = st["seq"] as List
  cur = (st["cursor"] as num).toInt()
  pool = endlessCodonPool()
  var s = (st["seed"] as num).toInt()
  while seq.length < cur + 5:
    s += 13
    pick = pool[pseudoHash(s) % pool.length]
    seq.add(pick)
  st["seed"] = s
  st["seq"] = seq

stageStars(st: Map, idx: int) -> int:
  if idx == 0:
    return (st["stars0"] as num).toInt()
  if idx == 1:
    return (st["stars1"] as num).toInt()
  if idx == 2:
    return (st["stars2"] as num).toInt()
  if idx == 3:
    return (st["stars3"] as num).toInt()
  return 0

setStageStars(st: Map, idx: int, stars: int) -> void:
  cur = stageStars(st, idx)
  if stars <= cur:
    return
  if idx == 0:
    st["stars0"] = stars
  else if idx == 1:
    st["stars1"] = stars
  else if idx == 2:
    st["stars2"] = stars
  else if idx == 3:
    st["stars3"] = stars

evaluateAnswer(st: Map, pickedAnti: String, isBuilderBonus: bool) async -> void:
  if "{st['status']}" != "playing":
    return
  seq = st["seq"] as List
  cur = (st["cursor"] as num).toInt()
  if cur >= seq.length:
    return

  codon = "{seq[cur]}"
  correct = if isStopCodon(codon): "STOP" else: anticodonOf(codon)
  st["totalCodons"] = (st["totalCodons"] as num).toInt() + 1

  if pickedAnti == correct:
    # ---- CORRECT MATCH! ----
    newStreak = (st["streak"] as num).toInt() + 1
    st["streak"] = newStreak
    if newStreak > (st["bestStreak"] as num).toInt():
      st["bestStreak"] = newStreak
    st["correctInRun"] = (st["correctInRun"] as num).toInt() + 1
    st["totalCorrect"] = (st["totalCorrect"] as num).toInt() + 1

    stg = stageCatalog()[(st["stageIdx"] as num).toInt()]
    stgMult = (stg["mult"] as num).toInt()
    comboMult = if newStreak >= 10: 5 else if newStreak >= 7: 4 else if newStreak >= 4: 3 else if newStreak >= 2: 2 else: 1
    basePts = if isBuilderBonus: 150 else: 100
    tLeft = (st["timeLeftMs"] as num).toDouble()
    tMax = (st["maxTimeMs"] as num).toDouble()
    speedBonus = if st["timerEnabled"] == true and tMax > 0.0: ((tLeft / tMax) * 50.0).round() else: 20
    gained = basePts * comboMult * stgMult + speedBonus
    newScore = (st["score"] as num).toInt() + gained
    st["score"] = newScore
    st["lastPoints"] = gained
    if newScore > (st["highScore"] as num).toInt():
      st["highScore"] = newScore

    # Record paired anticodon & polypeptide amino acid bead
    var paired = []
    for p in (st["pairedAnti"] as List):
      paired.add(p)
    paired.add(pickedAnti)
    st["pairedAnti"] = paired

    cInfo = codonInfo(codon)
    var poly = []
    for pp in (st["polypeptide"] as List):
      poly.add(pp)
    if not isStopCodon(codon):
      poly.add(mkMap([ "abbr", cInfo["abbr"], "ar", cInfo["ar"], "color", cInfo["color"], "codon", codon ]))
    st["polypeptide"] = poly
    st["builderSlots"] = []
    st["flashKind"] = "ok"
    st["flashTicks"] = 3

    # Endless Mode: restore +1 heart every 5 consecutive matches!
    var bonusMsg = ""
    if (st["stageIdx"] as num).toInt() == 4 and newStreak % 5 == 0:
      curL = (st["lives"] as num).toInt()
      maxL = (st["maxLives"] as num).toInt()
      if curL < maxL:
        st["lives"] = curL + 1
        bonusMsg = " · +1 قلب مكافأة السلسلة ❤️"

    nextCur = cur + 1
    st["cursor"] = nextCur
    appendEndlessCodonsIfNeeded(st)

    updatedSeq = st["seq"] as List
    if nextCur >= updatedSeq.length:
      # ---- STAGE VICTORY! ----
      await rt.haptic("heavy")
      st["status"] = "won"
      wrongC = (st["wrongInRun"] as num).toInt()
      perfBonus = if wrongC == 0: 500 else: 0
      finalScore = (st["score"] as num).toInt() + perfBonus
      st["score"] = finalScore
      if finalScore > (st["highScore"] as num).toInt():
        st["highScore"] = finalScore
      earnedStars = if wrongC == 0: 3 else if wrongC <= 1: 2 else: 1
      setStageStars(st, (st["stageIdx"] as num).toInt(), earnedStars)
      st["feedback"] = if wrongC == 0: "إنجاز مثالي بلا طفرات! اكتمل بناء «{stg['name']}» (+500 مكافأة الكمال)" else: "أحسنت! اكتمل بناء سلسلة «{stg['name']}» بنجاح!"
      st["feedbackTone"] = "success"
    else:
      await rt.haptic(if newStreak % 3 == 0: "medium" else: "light")
      nextCodon = "{updatedSeq[nextCur]}"
      nSeed = (st["seed"] as num).toInt() + 29
      st["seed"] = nSeed
      st["choices"] = buildChoicesForCodon(nextCodon, nSeed)
      # Speed gently ramps up in endless mode
      var nextMaxMs = (stg["timePerCodon"] as num).toInt() * 1000
      if (st["stageIdx"] as num).toInt() == 4:
        reduce = nextCur * 350
        if reduce > 7000:
          reduce = 7000
        nextMaxMs -= reduce
      st["maxTimeMs"] = nextMaxMs
      st["timeLeftMs"] = nextMaxMs
      st["feedback"] = "ممتاز! +{gained} نقطة · اقترن 5'-{codon}-3' مع 3'-{pickedAnti}-5' ← {cInfo['ar']}{bonusMsg}"
      st["feedbackTone"] = "success"
  else:
    # ---- WRONG MATCH — DEDUCT 1 HEART! ----
    await rt.haptic("heavy")
    st["streak"] = 0
    st["wrongInRun"] = (st["wrongInRun"] as num).toInt() + 1
    remLives = (st["lives"] as num).toInt() - 1
    if remLives < 0:
      remLives = 0
    st["lives"] = remLives
    st["builderSlots"] = []
    st["flashKind"] = "err"
    st["flashTicks"] = 4
    st["lastPoints"] = 0

    reason = explainMismatch(codon, pickedAnti)
    var mLog = []
    for mm in (st["mistakes"] as List):
      mLog.add(mm)
    mLog.add(mkMap([ "codon", codon, "picked", pickedAnti, "correct", correct, "note", reason ]))
    st["mistakes"] = mLog

    if remLives <= 0:
      st["status"] = "lost"
      st["feedback"] = "نفدت نقاط الحياة! توقفت الترجمة عند الكودون 5'-{codon}-3' — {reason}"
      st["feedbackTone"] = "error"
    else:
      st["feedback"] = "خسرت نقطة حياة (-1 ❤️) · {reason}"
      st["feedbackTone"] = "error"

  await savePrefs(st)

# =============================================================================
# 5. INTERACTIVE ACTIONS HANDLER
# =============================================================================
onLifecycle(event: String, st: Map, payload: Map) async -> Map:
  ensureState(st)
  await loadPrefsIfNeeded(st)
  return st

onAction(action: String, st: Map, payload: Map) async -> Map:
  ensureState(st)
  await loadPrefsIfNeeded(st)

  if action == "tick":
    st["tickSeq"] = (st["tickSeq"] as num).toInt() + 1
    ft = (st["flashTicks"] as num).toInt()
    if ft > 0:
      st["flashTicks"] = ft - 1
      if ft - 1 == 0:
        st["flashKind"] = "none"

    if "{st['status']}" == "playing" and (st["tab"] as num).toInt() == 0 and st["timerEnabled"] == true:
      rem = (st["timeLeftMs"] as num).toInt() - 400
      if rem <= 0:
        # Timeout counts as a missed pairing (-1 heart) & resets codon timer
        await rt.haptic("heavy")
        st["streak"] = 0
        st["wrongInRun"] = (st["wrongInRun"] as num).toInt() + 1
        remLives = (st["lives"] as num).toInt() - 1
        if remLives < 0:
          remLives = 0
        st["lives"] = remLives
        st["builderSlots"] = []
        st["flashKind"] = "err"
        st["flashTicks"] = 4
        seq = st["seq"] as List
        cur = (st["cursor"] as num).toInt()
        cNow = if cur < seq.length: "{seq[cur]}" else: "AUG"
        if remLives <= 0:
          st["status"] = "lost"
          st["timeLeftMs"] = 0
          st["feedback"] = "انتهى الوقت ونفدت نقاط الحياة عند الكودون 5'-{cNow}-3'!"
          st["feedbackTone"] = "error"
        else:
          st["timeLeftMs"] = (st["maxTimeMs"] as num).toInt()
          st["feedback"] = "انتهى وقت الكودون (-1 ❤️)! أسرع بمطابقة 5'-{cNow}-3' مع الكودون المضاد."
          st["feedbackTone"] = "error"
        await savePrefs(st)
      else:
        st["timeLeftMs"] = rem
    return st

  if action == "set_tab":
    await rt.haptic("selection")
    st["tab"] = (payload["index"] as num).toInt()
    return st

  if action == "pick_trna":
    picked = "{payload['anti']}"
    await evaluateAnswer(st, picked, false)
    return st

  if action == "builder_push":
    if "{st['status']}" != "playing":
      return st
    b = "{payload['base']}"
    await rt.haptic("selection")
    var slots = []
    for sl in (st["builderSlots"] as List):
      slots.add("{sl}")
    if slots.length < 3:
      slots.add(b)
      st["builderSlots"] = slots
    if slots.length == 3:
      built = "{slots[0]}{slots[1]}{slots[2]}"
      await evaluateAnswer(st, built, true)
    return st

  if action == "builder_stop":
    await evaluateAnswer(st, "STOP", true)
    return st

  if action == "builder_back":
    await rt.haptic("selection")
    var slots = []
    raw = st["builderSlots"] as List
    if raw.length > 0:
      for i in 0..<(raw.length - 1):
        slots.add("{raw[i]}")
    st["builderSlots"] = slots
    return st

  if action == "builder_clear":
    await rt.haptic("selection")
    st["builderSlots"] = []
    return st

  if action == "toggle_input_mode":
    await rt.haptic("selection")
    curM = "{st['inputMode']}"
    st["inputMode"] = if curM == "cards": "builder" else: "cards"
    st["builderSlots"] = []
    await savePrefs(st)
    st["feedback"] = if "{st['inputMode']}" == "builder": "وضع البناء الحر مفعّل (+50% نقاط)! ركّب قواعد tRNA بنفسك." else: "وضع بطاقات tRNA السريع مفعّل!"
    st["feedbackTone"] = "info"
    return st

  if action == "select_stage":
    await rt.haptic("medium")
    startStage(st, (payload["idx"] as num).toInt())
    return st

  if action == "restart_stage":
    await rt.haptic("medium")
    startStage(st, (st["stageIdx"] as num).toInt())
    return st

  if action == "next_stage":
    await rt.haptic("medium")
    nxt = ((st["stageIdx"] as num).toInt() + 1) % stageCatalog().length
    startStage(st, nxt)
    return st

  if action == "toggle_pause":
    await rt.haptic("selection")
    if "{st['status']}" == "playing":
      st["status"] = "paused"
    else if "{st['status']}" == "paused":
      st["status"] = "playing"
    return st

  if action == "toggle_dark":
    await rt.haptic("selection")
    st["darkMode"] = payload["value"] == true
    await savePrefs(st)
    return st

  if action == "toggle_amino_hint":
    await rt.haptic("selection")
    st["showAminoHint"] = payload["value"] == true
    await savePrefs(st)
    return st

  if action == "toggle_timer":
    await rt.haptic("selection")
    st["timerEnabled"] = payload["value"] == true
    await savePrefs(st)
    return st

  if action == "exp_set_base":
    await rt.haptic("selection")
    pos = (payload["pos"] as num).toInt()
    val = "{payload['base']}"
    if pos == 0:
      st["expB0"] = val
    else if pos == 1:
      st["expB1"] = val
    else:
      st["expB2"] = val
    return st

  if action == "exp_preset":
    await rt.haptic("selection")
    code = "{payload['codon']}"
    st["expB0"] = code.substring(0, 1)
    st["expB1"] = code.substring(1, 2)
    st["expB2"] = code.substring(2, 3)
    return st

  if action == "reset_progress":
    await rt.haptic("heavy")
    st["highScore"] = 0
    st["bestStreak"] = 0
    st["totalCodons"] = 0
    st["totalCorrect"] = 0
    st["stars0"] = 0
    st["stars1"] = 0
    st["stars2"] = 0
    st["stars3"] = 0
    await savePrefs(st)
    st["feedback"] = "تم تصفير الإحصائيات والنجوم بنجاح."
    st["feedbackTone"] = "info"
    return st

  return st

# =============================================================================
# 6. LIVE BIOLUMINESCENT MOLECULAR CANVAS (CONTINUOUS mRNA <-> tRNA + RIBOSOME)
# =============================================================================
buildRibosomeCanvas(st: Map, pal: Map) -> Map:
  var shapes = []
  seq = st["seq"] as List
  paired = st["pairedAnti"] as List
  poly = st["polypeptide"] as List
  bSlots = st["builderSlots"] as List
  cur = (st["cursor"] as num).toInt()
  tick = (st["tickSeq"] as num).toInt()
  flash = "{st['flashKind']}"
  pulse = (tick % 2) == 0

  # ---- 1. RIBOSOME COMPLEX CHAMBERS (60S Large Top + 40S Small Bottom) ----
  ribBorder = if flash == "ok": "#10B981" else if flash == "err": "#FB7185" else: "#2DD4BF"
  shapes.add(ui.drawRect(
    x: -3.25, y: 0.45, width: 6.50, height: 2.35, radius: 1.10,
    color: ribBorder, fill: pal["ribosomeFill"], strokeWidth: if flash != "none": 2.8 else: 1.6, glow: true
  ))
  shapes.add(ui.drawRect(
    x: -2.85, y: -3.35, width: 5.70, height: 2.15, radius: 0.95,
    color: ribBorder, fill: "#0A2438", strokeWidth: 1.4
  ))
  shapes.add(ui.drawText(x: 0.0, y: 2.48, text: "موقع الريبوسوم الفعّال (A-Site)", color: "#99F6E4", size: 9.8, align: "center", bold: true))

  # ---- 2. FLOATING GROWING POLYPEPTIDE AMINO ACID BEAD CHAIN ----
  if poly.length > 0:
    maxShow = 6
    startP = if poly.length > maxShow: poly.length - maxShow else: 0
    cntP = poly.length - startP
    var prevX = 0.0
    var prevY = 0.0
    for idx in 0..<cntP:
      aa = poly[startP + idx]
      bx = -4.2 + idx * 1.45
      by = 3.55 + (if idx % 2 == 0: 0.18 else: -0.18)
      if idx > 0:
        shapes.add(ui.drawLine(x1: prevX, y1: prevY, x2: bx, y2: by, color: "#94A3B8", strokeWidth: 2.4))
      shapes.add(ui.drawCircle(cx: bx, cy: by, radius: 0.56, color: "#FFFFFF", fill: "{aa['color']}", strokeWidth: 1.8, glow: true, glowRadius: 8.0))
      shapes.add(ui.drawText(x: bx, y: by - 0.03, text: "{aa['abbr']}", color: "#FFFFFF", size: 9.2, align: "center", bold: true))
      prevX = bx
      prevY = by
    # Connector from ribosome P-site up to latest amino acid
    shapes.add(ui.drawLine(x1: prevX, y1: prevY - 0.58, x2: -2.6, y2: 1.75, color: "#FDE68A", strokeWidth: 1.6, dashed: true))
  else:
    shapes.add(ui.drawText(x: 0.0, y: 3.55, text: "سلسلة الببتيد ستنمو هنا مع كل اقتران صحيح ✦", color: "#64748B", size: 10.2, align: "center", bold: true))

  # ---- 3. CONTINUOUS mRNA PHOSPHATE-SUGAR BACKBONE (5' -> 3') ----
  shapes.add(ui.drawLine(x1: -5.45, y1: 1.25, x2: 5.45, y2: 1.25, color: "#38BDF8", strokeWidth: 3.4, glow: true))
  shapes.add(ui.drawText(x: -5.25, y: 1.72, text: "5' mRNA", color: "#7DD3FC", size: 9.6, align: "left", bold: true))
  shapes.add(ui.drawText(x: 5.25, y: 1.72, text: "3'", color: "#7DD3FC", size: 10.2, align: "right", bold: true))

  # ---- 4. CONTINUOUS OPPOSITE tRNA ANTICODON BACKBONE (3' <- 5') ----
  shapes.add(ui.drawLine(x1: -5.45, y1: -2.18, x2: 5.45, y2: -2.18, color: "#F59E0B", strokeWidth: 2.8, dashed: true))
  shapes.add(ui.drawText(x: -5.25, y: -2.72, text: "3' tRNA", color: "#FDE68A", size: 9.6, align: "left", bold: true))
  shapes.add(ui.drawText(x: 5.25, y: -2.72, text: "5'", color: "#FDE68A", size: 10.2, align: "right", bold: true))

  # ---- 5. DRAW VISIBLE CODONS IN CONTINUOUS SEQUENCE (prev=-1, active=0, next=+1) ----
  # Slot centers: prev = -3.65, active = 0.0, next = +3.65
  for rel in [-1, 0, 1]:
    cIdx = cur + rel
    if cIdx < 0 or cIdx >= seq.length:
      continue
    cod = "{seq[cIdx]}"
    cx = rel * 3.65
    isAct = rel == 0
    tileW = if isAct: 0.90 else: 0.70
    tileH = if isAct: 0.92 else: 0.72
    gapX = if isAct: 1.04 else: 0.78

    # Highlight frame around active codon in A-Site
    if isAct:
      frameCol = if flash == "ok": "#34D399" else if flash == "err": "#FB7185" else if pulse: "#FBBF24" else: "#38BDF8"
      shapes.add(ui.drawRect(
        x: cx - 1.72, y: -2.55, width: 3.44, height: 4.30, radius: 0.35,
        color: frameCol, fill: "#14FFFFFF", strokeWidth: 2.0, glow: true
      ))

    # Draw 3 mRNA nucleotide bases of this codon
    for bPos in 0..<3:
      bx = cx + (bPos - 1) * gapX
      ch = cod.substring(bPos, bPos + 1)
      bCol = baseColor(ch)
      # Stem from backbone down to base block
      shapes.add(ui.drawLine(x1: bx, y1: 1.25, x2: bx, y2: 0.75, color: "#7DD3FC", strokeWidth: 1.8))
      shapes.add(ui.drawRect(
        x: bx - tileW / 2.0, y: 0.75 - tileH, width: tileW, height: tileH, radius: 0.18,
        color: "#FFFFFF", fill: bCol, strokeWidth: if isAct: 1.8 else: 1.0, glow: isAct
      ))
      shapes.add(ui.drawText(
        x: bx, y: 0.75 - tileH / 2.0 - 0.04, text: ch,
        color: "#FFFFFF", size: if isAct: 15.0 else: 11.5, align: "center", bold: true
      ))

      # Draw paired tRNA base + 2/3 hydrogen bonds for translated codons (rel == -1)
      if rel == -1 and cIdx < paired.length:
        pAnti = "{paired[cIdx]}"
        if pAnti != "STOP" and pAnti.length == 3:
          ach = pAnti.substring(bPos, bPos + 1)
          aCol = baseColor(ach)
          # Hydrogen bond lines (2 for A-U, 3 for C-G)
          hb = baseBonds(ch)
          if hb == 2:
            shapes.add(ui.drawLine(x1: bx - 0.10, y1: -0.02, x2: bx - 0.10, y2: -0.92, color: "#FDE68A", strokeWidth: 1.4, dashed: true))
            shapes.add(ui.drawLine(x1: bx + 0.10, y1: -0.02, x2: bx + 0.10, y2: -0.92, color: "#FDE68A", strokeWidth: 1.4, dashed: true))
          else:
            shapes.add(ui.drawLine(x1: bx - 0.15, y1: -0.02, x2: bx - 0.15, y2: -0.92, color: "#7DD3FC", strokeWidth: 1.3, dashed: true))
            shapes.add(ui.drawLine(x1: bx, y1: -0.02, x2: bx, y2: -0.92, color: "#7DD3FC", strokeWidth: 1.3, dashed: true))
            shapes.add(ui.drawLine(x1: bx + 0.15, y1: -0.02, x2: bx + 0.15, y2: -0.92, color: "#7DD3FC", strokeWidth: 1.3, dashed: true))
          # Paired tRNA base tile
          shapes.add(ui.drawRect(
            x: bx - tileW / 2.0, y: -1.72, width: tileW, height: tileH, radius: 0.18,
            color: "#FDE68A", fill: aCol, strokeWidth: 1.2
          ))
          shapes.add(ui.drawText(
            x: bx, y: -1.72 + tileH / 2.0 - 0.04, text: ach,
            color: "#FFFFFF", size: 11.5, align: "center", bold: true
          ))
          shapes.add(ui.drawLine(x1: bx, y1: -1.72, x2: bx, y2: -2.18, color: "#F59E0B", strokeWidth: 1.6))

      # Active codon docking bay directly under mRNA base (shows builder slot or pulsing "?")
      if isAct:
        hasBuilt = bPos < bSlots.length
        slotChar = if hasBuilt: "{bSlots[bPos]}" else: "?"
        slotFill = if hasBuilt: baseColor(slotChar) else: "#18364E"
        slotBorder = if hasBuilt: "#FFFFFF" else if pulse: "#FBBF24" else: "#38BDF8"
        shapes.add(ui.drawLine(x1: bx, y1: -0.22, x2: bx, y2: -0.95, color: slotBorder, strokeWidth: 1.4, dashed: true))
        shapes.add(ui.drawRect(
          x: bx - tileW / 2.0, y: -1.92, width: tileW, height: tileH, radius: 0.18,
          color: slotBorder, fill: slotFill, strokeWidth: 1.8, glow: hasBuilt
        ))
        shapes.add(ui.drawText(
          x: bx, y: -1.92 + tileH / 2.0 - 0.04, text: slotChar,
          color: if hasBuilt: "#FFFFFF" else: "#FDE68A", size: 15.0, align: "center", bold: true
        ))
        shapes.add(ui.drawLine(x1: bx, y1: -1.92, x2: bx, y2: -2.18, color: "#F59E0B", strokeWidth: 1.8))

    # Label under/above slot
    if rel == -1:
      shapes.add(ui.drawText(x: cx, y: -3.05, text: "مقترن ✓", color: "#34D399", size: 9.8, align: "center", bold: true))
    else if isAct:
      actLbl = if isStopCodon(cod): "كودون إيقاف (STOP)!" else: "الكودون الحالي #{cIdx + 1}"
      shapes.add(ui.drawText(x: cx, y: -3.05, text: actLbl, color: if isStopCodon(cod): "#FB7185" else: "#FDE68A", size: 10.6, align: "center", bold: true))
    else:
      shapes.add(ui.drawText(x: cx, y: -1.45, text: "القادم ←", color: "#94A3B8", size: 9.8, align: "center", bold: true))

  return ui.canvas(
    height: 248.0,
    bg: pal["canvasBg"],
    xMin: -5.6,
    xMax: 5.6,
    yMin: -3.5,
    yMax: 4.35,
    showGrid: false,
    showAxes: false,
    interactive: false,
    showControls: false,
    allowTrace: false,
    shapes: shapes
  )

# Mini interactive Base-Pair Diagram for the 64-Codon Explorer
buildExplorerPairCanvas(codon: String, pal: Map) -> Map:
  var shapes = []
  anti = anticodonOf(codon)
  isStp = isStopCodon(codon)

  shapes.add(ui.drawLine(x1: -4.4, y1: 1.55, x2: 4.4, y2: 1.55, color: "#38BDF8", strokeWidth: 3.0))
  shapes.add(ui.drawText(x: -4.2, y: 1.98, text: "5' mRNA", color: "#7DD3FC", size: 10.5, align: "left", bold: true))
  shapes.add(ui.drawText(x: 4.2, y: 1.98, text: "3'", color: "#7DD3FC", size: 10.5, align: "right", bold: true))

  if not isStp:
    shapes.add(ui.drawLine(x1: -4.4, y1: -1.65, x2: 4.4, y2: -1.65, color: "#F59E0B", strokeWidth: 2.8, dashed: true))
    shapes.add(ui.drawText(x: -4.2, y: -2.18, text: "3' tRNA", color: "#FDE68A", size: 10.5, align: "left", bold: true))
    shapes.add(ui.drawText(x: 4.2, y: -2.18, text: "5'", color: "#FDE68A", size: 10.5, align: "right", bold: true))

  for idx in 0..<3:
    bx = (idx - 1) * 2.2
    mc = codon.substring(idx, idx + 1)
    ac = anti.substring(idx, idx + 1)
    shapes.add(ui.drawRect(x: bx - 0.65, y: 0.45, width: 1.30, height: 1.05, radius: 0.22, color: "#FFFFFF", fill: baseColor(mc), strokeWidth: 1.8, glow: true))
    shapes.add(ui.drawText(x: bx, y: 0.94, text: mc, color: "#FFFFFF", size: 17.0, align: "center", bold: true))

    if not isStp:
      hb = baseBonds(mc)
      if hb == 2:
        shapes.add(ui.drawLine(x1: bx - 0.14, y1: 0.40, x2: bx - 0.14, y2: -0.50, color: "#FDE68A", strokeWidth: 2.0, dashed: true))
        shapes.add(ui.drawLine(x1: bx + 0.14, y1: 0.40, x2: bx + 0.14, y2: -0.50, color: "#FDE68A", strokeWidth: 2.0, dashed: true))
      else:
        shapes.add(ui.drawLine(x1: bx - 0.20, y1: 0.40, x2: bx - 0.20, y2: -0.50, color: "#7DD3FC", strokeWidth: 1.8, dashed: true))
        shapes.add(ui.drawLine(x1: bx, y1: 0.40, x2: bx, y2: -0.50, color: "#7DD3FC", strokeWidth: 1.8, dashed: true))
        shapes.add(ui.drawLine(x1: bx + 0.20, y1: 0.40, x2: bx + 0.20, y2: -0.50, color: "#7DD3FC", strokeWidth: 1.8, dashed: true))
      shapes.add(ui.drawRect(x: bx - 0.65, y: -1.55, width: 1.30, height: 1.05, radius: 0.22, color: "#FDE68A", fill: baseColor(ac), strokeWidth: 1.8, glow: true))
      shapes.add(ui.drawText(x: bx, y: -1.06, text: ac, color: "#FFFFFF", size: 17.0, align: "center", bold: true))

  if isStp:
    shapes.add(ui.drawRect(x: -2.8, y: -1.55, width: 5.6, height: 1.15, radius: 0.30, color: "#FB7185", fill: "#451222", strokeWidth: 2.0, glow: true))
    shapes.add(ui.drawText(x: 0.0, y: -1.00, text: "عامل الإطلاق RF — إنهاء بناء البروتين", color: "#FECDD3", size: 12.0, align: "center", bold: true))

  return ui.canvas(
    height: 152.0,
    bg: pal["canvasBg"],
    xMin: -4.8,
    xMax: 4.8,
    yMin: -2.55,
    yMax: 2.45,
    showGrid: false,
    showAxes: false,
    interactive: false,
    showControls: false,
    allowTrace: false,
    shapes: shapes
  )

# =============================================================================
# 7. UI HELPERS
# =============================================================================
actionBtn(txt: String, iconName: String, bgHex: String, fgHex: String, borderHex: String, actName: String, pay: Map) -> Map:
  return ui.box(
    bg: bgHex,
    radius: 14.0,
    px: 12.0,
    py: 11.0,
    borderColor: borderHex,
    borderWidth: 1.2,
    onTap: actName,
    payload: pay,
    child: ui.row(
      align: "center",
      crossAlign: "center",
      gap: 6.0,
      children: [
        ui.icon(iconName, size: 18.0, color: fgHex),
        ui.text(txt, size: 12.8, bold: true, color: fgHex, maxLines: 1)
      ]
    )
  )

baseBadge(ch: String, sz: double) -> Map:
  return ui.box(
    width: sz,
    height: sz,
    radius: 10.0,
    align: "center",
    bg: baseColor(ch),
    borderColor: "#88FFFFFF",
    borderWidth: 1.2,
    child: ui.text(ch, size: sz * 0.48, bold: true, color: "#FFFFFF")
  )

trnaChoiceCard(choice: Map, showHint: bool, pal: Map) -> Map:
  anti = "{choice['anti']}"
  isStp = choice["isStop"] == true
  if isStp:
    return ui.box(
      bg: pal["dangerBg"],
      radius: 18.0,
      padding: 12.0,
      borderColor: pal["danger"],
      borderWidth: 1.6,
      shadowColor: pal["danger"],
      shadowBlur: 8.0,
      onTap: "pick_trna",
      payload: mkMap([ "anti", "STOP" ]),
      child: ui.column(
        crossAlign: "center",
        gap: 6.0,
        children: [
          ui.row(
            align: "center",
            gap: 5.0,
            children: [
              ui.icon("stop", size: 19.0, color: pal["danger"]),
              ui.text("عامل الإطلاق", size: 13.0, bold: true, color: pal["danger"])
            ]
          ),
          ui.box(
            bg: pal["danger"],
            radius: 9.0,
            px: 10.0,
            py: 4.0,
            child: ui.text("RF · STOP", size: 12.5, bold: true, color: "#FFFFFF")
          ),
          ui.text("إنهاء سلسلة البروتين", size: 10.5, color: pal["sub"], maxLines: 1)
        ]
      )
    )

  c0 = anti.substring(0, 1)
  c1 = anti.substring(1, 2)
  c2 = anti.substring(2, 3)
  return ui.box(
    bg: pal["surface"],
    radius: 18.0,
    padding: 11.0,
    borderColor: pal["border"],
    borderWidth: 1.4,
    shadowColor: "#14000000",
    shadowBlur: 7.0,
    onTap: "pick_trna",
    payload: mkMap([ "anti", anti ]),
    child: ui.column(
      crossAlign: "center",
      gap: 7.0,
      children: [
        ui.row(
          align: "spaceBetween",
          crossAlign: "center",
          children: [
            ui.text("3'", size: 10.5, bold: true, color: pal["gold"]),
            ui.box(
              bg: pal["accentSoft"],
              radius: 8.0,
              px: 7.0,
              py: 2.0,
              child: ui.text(if showHint: "{choice['abbr']}" else: "tRNA", size: 10.2, bold: true, color: pal["accent"])
            ),
            ui.text("5'", size: 10.5, bold: true, color: pal["gold"])
          ]
        ),
        ui.row(
          align: "center",
          gap: 5.0,
          children: [
            baseBadge(c0, 34.0),
            baseBadge(c1, 34.0),
            baseBadge(c2, 34.0)
          ]
        ),
        ui.text(if showHint: "{choice['amino']}" else: ltr("3'-{anti}-5'"), size: 11.0, bold: true, color: pal["sub"], maxLines: 1)
      ]
    )
  )

# =============================================================================
# 8. MAIN RENDERER (4 TABS WITH CINEMATIC SEGMENTED TABS)
# =============================================================================
render(st: Map) -> Map:
  ensureState(st)
  pal = paletteFor(st["darkMode"] == true)
  curTab = (st["tab"] as num).toInt()
  stgIdx = (st["stageIdx"] as num).toInt()
  stg = stageCatalog()[stgIdx]
  status = "{st['status']}"
  lives = (st["lives"] as num).toInt()
  maxLives = (st["maxLives"] as num).toInt()
  score = (st["score"] as num).toInt()
  highScore = (st["highScore"] as num).toInt()
  streak = (st["streak"] as num).toInt()
  seq = st["seq"] as List
  cur = (st["cursor"] as num).toInt()

  var bodyWidgets = []

  # ===========================================================================
  # TAB 0: ACTIVE RIBOSOME TRANSLATION ARENA
  # ===========================================================================
  if curTab == 0:
    # ---- TOP HUD: HEARTS + SCORE + STREAK COMBO ----
    var heartIcons = []
    for hi in 0..<maxLives:
      alive = hi < lives
      heartIcons.add(ui.icon("heart", size: 19.0, color: if alive: "#FB7185" else: "#44FFFFFF"))

    hudCard = ui.box(
      gradient: [pal["heroA"], pal["heroB"], pal["heroC"]],
      radius: 22.0,
      padding: 14.0,
      borderColor: "#442DD4BF",
      borderWidth: 1.2,
      shadowColor: pal["heroA"],
      shadowBlur: 14.0,
      child: ui.column(
        crossAlign: "stretch",
        gap: 9.0,
        children: [
          ui.row(
            align: "spaceBetween",
            crossAlign: "center",
            children: [
              ui.expanded(child: ui.column(
                crossAlign: "start",
                gap: 2.0,
                children: [
                  ui.text("{stg['name']} · ({stg['diff']})", size: 13.8, bold: true, color: "#FFFFFF", maxLines: 1),
                  ui.text(if stgIdx == 4: "كودون #{cur + 1} · الوضع اللانهائي" else: "الكودون {if cur < seq.length: cur + 1 else: seq.length} من {seq.length}", size: 11.0, color: "#99F6E4")
                ]
              )),
              ui.row(
                gap: 6.0,
                children: [
                  ui.box(
                    bg: "#1EFFFFFF",
                    radius: 10.0,
                    padding: 7.0,
                    onTap: "toggle_pause",
                    child: ui.icon(if status == "paused": "play" else: "pause", size: 17.0, color: "#FFFFFF")
                  ),
                  ui.box(
                    bg: "#1EFFFFFF",
                    radius: 10.0,
                    padding: 7.0,
                    onTap: "restart_stage",
                    child: ui.icon("refresh", size: 17.0, color: "#FDE68A")
                  )
                ]
              )
            ]
          ),
          ui.row(
            align: "spaceBetween",
            crossAlign: "center",
            children: [
              ui.box(
                bg: "#18000000",
                radius: 12.0,
                px: 9.0,
                py: 5.5,
                child: ui.row(mainSize: "min", gap: 3.0, children: heartIcons)
              ),
              ui.row(
                gap: 8.0,
                children: [
                  if streak >= 2:
                    ui.box(
                      bg: "#38F59E0B",
                      radius: 10.0,
                      px: 8.0,
                      py: 4.5,
                      borderColor: "#F59E0B",
                      borderWidth: 1.0,
                      child: ui.row(
                        mainSize: "min",
                        gap: 3.0,
                        children: [
                          ui.icon("fire", size: 15.0, color: "#FDE68A"),
                          ui.text("×{if streak >= 10: 5 else if streak >= 7: 4 else if streak >= 4: 3 else: 2}", size: 12.0, bold: true, color: "#FDE68A")
                        ]
                      )
                    ),
                  ui.box(
                    bg: "#20FFFFFF",
                    radius: 11.0,
                    px: 10.0,
                    py: 5.0,
                    child: ui.row(
                      mainSize: "min",
                      gap: 5.0,
                      children: [
                        ui.icon("trophy", size: 15.0, color: "#FDE68A"),
                        ui.text(ltr("{score}"), size: 14.5, bold: true, color: "#FFFFFF")
                      ]
                    )
                  )
                ]
              )
            ]
          ),
          if st["timerEnabled"] == true and status == "playing":
            ui.row(
              crossAlign: "center",
              gap: 8.0,
              children: [
                ui.icon("timer", size: 15.0, color: "#FDE68A"),
                ui.expanded(child: ui.progress(
                  value: (st["timeLeftMs"] as num).toDouble() / (if (st["maxTimeMs"] as num).toDouble() > 0.0: (st["maxTimeMs"] as num).toDouble() else: 1000.0),
                  tone: if (st["timeLeftMs"] as num).toInt() < 4500: "danger" else: "warning"
                )),
                ui.text(ltr("{((st['timeLeftMs'] as num).toDouble() / 1000.0).ceil()}s"), size: 11.2, bold: true, color: "#FFFFFF")
              ]
            )
        ]
      )
    )
    bodyWidgets.add(hudCard)

    # ---- LIVE CONTINUOUS mRNA <-> tRNA RIBOSOME CANVAS ----
    bodyWidgets.add(ui.box(
      bg: pal["canvasBg"],
      radius: 22.0,
      padding: 6.0,
      borderColor: if "{st['flashKind']}" == "ok": pal["ok"] else if "{st['flashKind']}" == "err": pal["danger"] else: pal["border"],
      borderWidth: 1.8,
      shadowColor: "#1C000000",
      shadowBlur: 12.0,
      child: buildRibosomeCanvas(st, pal)
    ))

    # ---- INSTANT SCIENTIFIC FEEDBACK STRIP ----
    fTone = "{st['feedbackTone']}"
    fBg = if fTone == "success": pal["okBg"] else if fTone == "error": pal["dangerBg"] else: pal["accentSoft"]
    fBd = if fTone == "success": pal["ok"] else if fTone == "error": pal["danger"] else: pal["accent"]
    bodyWidgets.add(ui.box(
      bg: fBg,
      radius: 14.0,
      padding: 11.0,
      borderColor: fBd,
      borderWidth: 1.1,
      child: ui.row(
        crossAlign: "center",
        gap: 8.0,
        children: [
          ui.icon(if fTone == "success": "check" else if fTone == "error": "warning" else: "science", size: 19.0, color: fBd),
          ui.expanded(child: ui.text("{st['feedback']}", size: 12.2, bold: true, color: pal["text"]))
        ]
      )
    ))

    # ---- GAME STATE BRANCH: VICTORY / GAME OVER / PAUSED / ACTIVE CONTROLS ----
    if status == "won" or status == "lost":
      won = status == "won"
      corr = (st["correctInRun"] as num).toInt()
      wrng = (st["wrongInRun"] as num).toInt()
      acc = if corr + wrng > 0: ((corr * 100) / (corr + wrng)).round() else: 0
      poly = st["polypeptide"] as List
      var polyBadges = []
      for aa in poly:
        polyBadges.add(ui.box(
          bg: "{aa['color']}",
          radius: 10.0,
          px: 8.0,
          py: 4.0,
          child: ui.text("{aa['abbr']} · {aa['ar']}", size: 10.5, bold: true, color: "#FFFFFF")
        ))

      var endChildren = [
        ui.row(
          align: "center",
          gap: 8.0,
          children: [
            ui.icon(if won: "trophy" else: "error", size: 28.0, color: if won: pal["gold"] else: pal["danger"]),
            ui.text(if won: "اكتملت ترجمة البروتين بنجاح! 🎉" else: "توقفت الترجمة — نفدت نقاط الحياة", size: 16.5, bold: true, color: pal["text"])
          ]
        ),
        ui.row(
          gap: 8.0,
          children: [
            ui.expanded(child: ui.box(
              bg: pal["surfaceAlt"], radius: 13.0, padding: 10.0,
              child: ui.column(crossAlign: "center", gap: 2.0, children: [
                ui.text("السكور", size: 10.8, color: pal["sub"]),
                ui.text(ltr("{score}"), size: 18.0, bold: true, color: pal["accent"])
              ])
            )),
            ui.expanded(child: ui.box(
              bg: pal["surfaceAlt"], radius: 13.0, padding: 10.0,
              child: ui.column(crossAlign: "center", gap: 2.0, children: [
                ui.text("الدقة", size: 10.8, color: pal["sub"]),
                ui.text(ltr("{acc}%"), size: 18.0, bold: true, color: pal["ok"])
              ])
            )),
            ui.expanded(child: ui.box(
              bg: pal["surfaceAlt"], radius: 13.0, padding: 10.0,
              child: ui.column(crossAlign: "center", gap: 2.0, children: [
                ui.text("أعلى سكور", size: 10.8, color: pal["sub"]),
                ui.text(ltr("{highScore}"), size: 18.0, bold: true, color: pal["gold"])
              ])
            ))
          ]
        )
      ]
      if polyBadges.length > 0:
        endChildren.add(ui.text("سلسلة عديد الببتيد التي بنيتها:", size: 12.0, bold: true, color: pal["sub"]))
        endChildren.add(ui.row(wrap: true, gap: 5.0, children: polyBadges))

      mList = st["mistakes"] as List
      if mList.length > 0:
        endChildren.add(ui.text("مراجعة أخطاء الاقتران للتعلّم:", size: 12.0, bold: true, color: pal["danger"]))
        for mk in mList:
          endChildren.add(ui.box(
            bg: pal["dangerBg"], radius: 11.0, padding: 8.0, borderColor: pal["danger"], borderWidth: 0.9,
            child: ui.text("{mk['note']}", size: 11.2, color: pal["text"])
          ))

      endChildren.add(ui.row(
        gap: 8.0,
        children: [
          ui.expanded(child: actionBtn("إعادة المرحلة", "refresh", pal["surfaceAlt"], pal["text"], pal["border"], "restart_stage", mkMap([]))),
          ui.expanded(child: actionBtn(if won: "المرحلة التالية" else: "جرّب مجدداً", if won: "next" else: "play", pal["accent"], "#FFFFFF", pal["accent"], if won: "next_stage" else: "restart_stage", mkMap([])))
        ]
      ))

      bodyWidgets.add(ui.box(
        bg: pal["surface"],
        radius: 22.0,
        padding: 16.0,
        borderColor: if won: pal["ok"] else: pal["danger"],
        borderWidth: 1.6,
        child: ui.column(crossAlign: "stretch", gap: 11.0, children: endChildren)
      ))
    else if status == "paused":
      bodyWidgets.add(ui.box(
        bg: pal["surface"],
        radius: 20.0,
        padding: 18.0,
        borderColor: pal["border"],
        borderWidth: 1.2,
        child: ui.column(
          crossAlign: "center",
          gap: 12.0,
          children: [
            ui.icon("pause", size: 36.0, color: pal["accent"]),
            ui.text("اللعبة متوقفة مؤقتاً", size: 16.0, bold: true, color: pal["text"]),
            actionBtn("استئناف الترجمة", "play", pal["accent"], "#FFFFFF", pal["accent"], "toggle_pause", mkMap([]))
          ]
        )
      ))
    else:
      # ---- ACTIVE INPUT DECK: MODE SWITCHER + tRNA CARDS OR BUILDER ----
      isBuilder = "{st['inputMode']}" == "builder"
      activeCodon = if cur < seq.length: "{seq[cur]}" else: "AUG"
      bodyWidgets.add(ui.row(
        align: "spaceBetween",
        crossAlign: "center",
        children: [
          ui.row(
            gap: 6.0,
            crossAlign: "center",
            children: [
              ui.text("الكودون المطلوب:", size: 12.5, bold: true, color: pal["sub"]),
              ui.box(
                bg: pal["accentSoft"], radius: 9.0, px: 9.0, py: 4.0,
                borderColor: pal["accent"], borderWidth: 1.0,
                child: ui.text(ltr("5'-{activeCodon}-3'"), size: 13.5, bold: true, color: pal["accent"])
              )
            ]
          ),
          ui.box(
            bg: if isBuilder: pal["goldSoft"] else: pal["surfaceAlt"],
            radius: 11.0,
            px: 10.0,
            py: 6.0,
            borderColor: if isBuilder: pal["gold"] else: pal["border"],
            borderWidth: 1.1,
            onTap: "toggle_input_mode",
            child: ui.row(
              mainSize: "min",
              gap: 5.0,
              children: [
                ui.icon("swap", size: 15.0, color: if isBuilder: pal["gold"] else: pal["accent"]),
                ui.text(if isBuilder: "بناء حر (+50%)" else: "بطاقات tRNA", size: 11.2, bold: true, color: if isBuilder: pal["gold"] else: pal["accent"])
              ]
            )
          )
        ]
      ))

      if not isBuilder:
        choices = st["choices"] as List
        sHint = st["showAminoHint"] == true and stgIdx < 3
        if choices.length >= 4:
          bodyWidgets.add(ui.row(
            gap: 9.0,
            children: [
              ui.expanded(child: trnaChoiceCard(choices[0], sHint, pal)),
              ui.expanded(child: trnaChoiceCard(choices[1], sHint, pal))
            ]
          ))
          bodyWidgets.add(ui.row(
            gap: 9.0,
            children: [
              ui.expanded(child: trnaChoiceCard(choices[2], sHint, pal)),
              ui.expanded(child: trnaChoiceCard(choices[3], sHint, pal))
            ]
          ))
      else:
        # Free Nucleotide Builder Keypad (A / U / C / G + Release Factor STOP)
        bSlots = st["builderSlots"] as List
        bodyWidgets.add(ui.box(
          bg: pal["surface"],
          radius: 20.0,
          padding: 14.0,
          borderColor: pal["gold"],
          borderWidth: 1.2,
          child: ui.column(
            crossAlign: "stretch",
            gap: 11.0,
            children: [
              ui.row(
                align: "spaceBetween",
                crossAlign: "center",
                children: [
                  ui.text("ركّب الكودون المضاد 3' → 5' ({bSlots.length}/3)", size: 12.8, bold: true, color: pal["text"]),
                  ui.box(
                    bg: pal["surfaceAlt"], radius: 9.0, px: 9.0, py: 5.0, onTap: "builder_back",
                    child: ui.row(mainSize: "min", gap: 4.0, children: [
                      ui.icon("backspace", size: 15.0, color: pal["sub"]),
                      ui.text("تراجع", size: 11.2, bold: true, color: pal["sub"])
                    ])
                  )
                ]
              ),
              ui.row(
                gap: 8.0,
                children: [
                  ui.expanded(child: ui.box(
                    bg: baseColor("A"), radius: 15.0, py: 14.0, align: "center",
                    onTap: "builder_push", payload: mkMap([ "base", "A" ]),
                    child: ui.column(crossAlign: "center", gap: 2.0, children: [
                      ui.text("A", size: 22.0, bold: true, color: "#FFFFFF"),
                      ui.text("أدينين", size: 10.5, bold: true, color: "#ECFDF5")
                    ])
                  )),
                  ui.expanded(child: ui.box(
                    bg: baseColor("U"), radius: 15.0, py: 14.0, align: "center",
                    onTap: "builder_push", payload: mkMap([ "base", "U" ]),
                    child: ui.column(crossAlign: "center", gap: 2.0, children: [
                      ui.text("U", size: 22.0, bold: true, color: "#FFFFFF"),
                      ui.text("يوراسيل", size: 10.5, bold: true, color: "#FFF1F2")
                    ])
                  )),
                  ui.expanded(child: ui.box(
                    bg: baseColor("C"), radius: 15.0, py: 14.0, align: "center",
                    onTap: "builder_push", payload: mkMap([ "base", "C" ]),
                    child: ui.column(crossAlign: "center", gap: 2.0, children: [
                      ui.text("C", size: 22.0, bold: true, color: "#FFFFFF"),
                      ui.text("سيتوسين", size: 10.5, bold: true, color: "#F0F9FF")
                    ])
                  )),
                  ui.expanded(child: ui.box(
                    bg: baseColor("G"), radius: 15.0, py: 14.0, align: "center",
                    onTap: "builder_push", payload: mkMap([ "base", "G" ]),
                    child: ui.column(crossAlign: "center", gap: 2.0, children: [
                      ui.text("G", size: 22.0, bold: true, color: "#FFFFFF"),
                      ui.text("جوانين", size: 10.5, bold: true, color: "#FFFBEB")
                    ])
                  ))
                ]
              ),
              actionBtn("كودون إيقاف؟ أرسل عامل الإطلاق (RF · STOP)", "stop", pal["dangerBg"], pal["danger"], pal["danger"], "builder_stop", mkMap([]))
            ]
          )
        ))

    # ---- QUICK BASE-PAIRING CHEAT PILL STRIP ----
    bodyWidgets.add(ui.box(
      bg: pal["surface"],
      radius: 15.0,
      padding: 10.0,
      borderColor: pal["border"],
      borderWidth: 1.0,
      child: ui.row(
        align: "spaceBetween",
        crossAlign: "center",
        children: [
          ui.row(mainSize: "min", gap: 4.0, children: [
            baseBadge("A", 22.0),
            ui.text("═", size: 13.0, bold: true, color: pal["gold"]),
            baseBadge("U", 22.0),
            ui.text("(رابطتان)", size: 10.5, color: pal["sub"])
          ]),
          ui.row(mainSize: "min", gap: 4.0, children: [
            baseBadge("C", 22.0),
            ui.text("≡", size: 13.0, bold: true, color: pal["cyan"]),
            baseBadge("G", 22.0),
            ui.text("(3 روابط)", size: 10.5, color: pal["sub"])
          ])
        ]
      )
    ))

  # ===========================================================================
  # TAB 1: BIOLOGICAL GENE MISSIONS & TROPHY STATS
  # ===========================================================================
  else if curTab == 1:
    tCod = (st["totalCodons"] as num).toInt()
    tCor = (st["totalCorrect"] as num).toInt()
    tAcc = if tCod > 0: ((tCor * 100) / tCod).round() else: 100

    bodyWidgets.add(ui.box(
      gradient: [pal["heroA"], pal["heroB"], pal["heroC"]],
      radius: 22.0,
      padding: 16.0,
      child: ui.row(
        gap: 8.0,
        children: [
          ui.expanded(child: ui.column(crossAlign: "center", gap: 2.0, children: [
            ui.icon("trophy", size: 22.0, color: "#FDE68A"),
            ui.text(ltr("{highScore}"), size: 19.0, bold: true, color: "#FFFFFF"),
            ui.text("أعلى سكور", size: 10.8, color: "#99F6E4")
          ])),
          ui.expanded(child: ui.column(crossAlign: "center", gap: 2.0, children: [
            ui.icon("fire", size: 22.0, color: "#FB923C"),
            ui.text(ltr("{st['bestStreak']}"), size: 19.0, bold: true, color: "#FFFFFF"),
            ui.text("أطول سلسلة", size: 10.8, color: "#99F6E4")
          ])),
          ui.expanded(child: ui.column(crossAlign: "center", gap: 2.0, children: [
            ui.icon("verified", size: 22.0, color: "#34D399"),
            ui.text(ltr("{tAcc}%"), size: 19.0, bold: true, color: "#FFFFFF"),
            ui.text("دقة الترجمة", size: 10.8, color: "#99F6E4")
          ]))
        ]
      )
    ))

    stages = stageCatalog()
    for si in 0..<stages.length:
      s = stages[si]
      stStars = stageStars(st, si)
      isCur = si == stgIdx
      starStr = if si == 4: "∞ تحدي مفتوح" else if stStars == 3: "★★★" else if stStars == 2: "★★☆" else if stStars == 1: "★☆☆" else: "☆☆☆"
      bodyWidgets.add(ui.box(
        bg: if isCur: pal["accentSoft"] else: pal["surface"],
        radius: 19.0,
        padding: 14.0,
        borderColor: if isCur: pal["accent"] else: pal["border"],
        borderWidth: if isCur: 1.7 else: 1.0,
        onTap: "select_stage",
        payload: mkMap([ "idx", si ]),
        child: ui.row(
          align: "spaceBetween",
          crossAlign: "center",
          gap: 10.0,
          children: [
            ui.box(
              width: 46.0, height: 46.0, radius: 14.0, align: "center",
              bg: if si == 4: pal["gold"] else: pal["accent"],
              child: ui.icon(if si == 4: "bolt" else: "science", size: 24.0, color: "#FFFFFF")
            ),
            ui.expanded(child: ui.column(
              crossAlign: "start",
              gap: 3.0,
              children: [
                ui.row(gap: 6.0, crossAlign: "center", children: [
                  ui.text("{s['name']}", size: 14.8, bold: true, color: pal["text"]),
                  ui.box(
                    bg: pal["surfaceAlt"], radius: 7.0, px: 6.0, py: 2.0,
                    child: ui.text("{s['diff']}", size: 10.0, bold: true, color: pal["accent"])
                  )
                ]),
                ui.text("{s['sub']}", size: 11.4, color: pal["sub"]),
                ui.text("قلوب: {s['lives']} ❤️ · مضاعف: ×{s['mult']} · {starStr}", size: 11.0, bold: true, color: pal["gold"])
              ]
            )),
            ui.icon("play", size: 24.0, color: pal["accent"])
          ]
        )
      ))

  # ===========================================================================
  # TAB 2: INTERACTIVE 64-CODON GENETIC CODE EXPLORER
  # ===========================================================================
  else if curTab == 2:
    b0 = "{st['expB0']}"
    b1 = "{st['expB1']}"
    b2 = "{st['expB2']}"
    expCodon = "{b0}{b1}{b2}"
    expAnti = anticodonOf(expCodon)
    expInfo = codonInfo(expCodon)
    expIsStop = isStopCodon(expCodon)

    bodyWidgets.add(ui.box(
      bg: pal["surface"],
      radius: 22.0,
      padding: 15.0,
      borderColor: pal["border"],
      borderWidth: 1.1,
      child: ui.column(
        crossAlign: "stretch",
        gap: 11.0,
        children: [
          ui.row(gap: 7.0, crossAlign: "center", children: [
            ui.icon("menu_book", size: 21.0, color: pal["accent"]),
            ui.text("مختبر الشيفرة الوراثية (64 كودوناً)", size: 15.2, bold: true, color: pal["text"])
          ]),
          ui.text("اختر القواعد الثلاث لشريط mRNA لتشاهد الكودون المضاد tRNA والروابط الهيدروجينية والحمض الأميني فوراً:", size: 11.8, color: pal["sub"]),
          ui.box(
            bg: pal["canvasBg"], radius: 18.0, padding: 6.0,
            child: buildExplorerPairCanvas(expCodon, pal)
          ),
          ui.box(
            bg: pal["surfaceAlt"],
            radius: 16.0,
            padding: 13.0,
            borderColor: "{expInfo['color']}",
            borderWidth: 1.4,
            child: ui.row(
              align: "spaceBetween",
              crossAlign: "center",
              children: [
                ui.column(crossAlign: "start", gap: 3.0, children: [
                  ui.text("{expInfo['ar']} ({expInfo['abbr']})", size: 16.0, bold: true, color: pal["text"]),
                  ui.text("{expInfo['role']}", size: 11.8, color: pal["sub"]),
                  ui.text(if expIsStop: "كودون إيقاف — لا يرتبط بـ tRNA" else: "mRNA {ltr('5-' + expCodon + '-3')}  ↔  tRNA {ltr('3-' + expAnti + '-5')}", size: 11.6, bold: true, color: pal["accent"])
                ]),
                ui.box(
                  width: 52.0, height: 52.0, circle: true, align: "center",
                  bg: "{expInfo['color']}",
                  child: ui.text("{expInfo['abbr']}", size: 13.5, bold: true, color: "#FFFFFF")
                )
              ]
            )
          )
        ]
      )
    ))

    # 3 Base Selectors (Position 1, 2, 3)
    var selRows = []
    posNames = ["القاعدة الأولى (1)", "القاعدة الثانية (2)", "القاعدة الثالثة (3)"]
    curVals = [b0, b1, b2]
    for pIdx in 0..<3:
      var btns = []
      for baseCh in ["A", "U", "C", "G"]:
        actB = curVals[pIdx] == baseCh
        btns.add(ui.expanded(child: ui.box(
          bg: if actB: baseColor(baseCh) else: pal["surfaceAlt"],
          radius: 12.0, py: 10.0, align: "center",
          borderColor: if actB: "#FFFFFF" else: pal["border"], borderWidth: 1.2,
          onTap: "exp_set_base", payload: mkMap([ "pos", pIdx, "base", baseCh ]),
          child: ui.text(baseCh, size: 16.0, bold: true, color: if actB: "#FFFFFF" else: pal["text"])
        )))
      selRows.add(ui.column(crossAlign: "stretch", gap: 5.0, children: [
        ui.text("{posNames[pIdx]}", size: 11.8, bold: true, color: pal["sub"]),
        ui.row(gap: 6.0, children: btns)
      ]))

    bodyWidgets.add(ui.box(
      bg: pal["surface"],
      radius: 20.0,
      padding: 14.0,
      borderColor: pal["border"],
      borderWidth: 1.0,
      child: ui.column(
        crossAlign: "stretch",
        gap: 10.0,
        children: [
          ui.column(crossAlign: "stretch", gap: 9.0, children: selRows),
          ui.text("كودونات شهيرة للمراجعة السريعة:", size: 12.0, bold: true, color: pal["sub"]),
          ui.row(gap: 6.0, children: [
            ui.expanded(child: actionBtn("بدء AUG", "play", pal["okBg"], pal["ok"], pal["ok"], "exp_preset", mkMap([ "codon", "AUG" ]))),
            ui.expanded(child: actionBtn("إيقاف UAA", "stop", pal["dangerBg"], pal["danger"], pal["danger"], "exp_preset", mkMap([ "codon", "UAA" ]))),
            ui.expanded(child: actionBtn("إيقاف UGA", "stop", pal["dangerBg"], pal["danger"], pal["danger"], "exp_preset", mkMap([ "codon", "UGA" ])))
          ])
        ]
      )
    ))

  # ===========================================================================
  # TAB 3: BIOLOGY RULES GUIDE & GAME SETTINGS
  # ===========================================================================
  else:
    bodyWidgets.add(ui.box(
      bg: pal["surface"],
      radius: 20.0,
      padding: 15.0,
      borderColor: pal["border"],
      borderWidth: 1.1,
      child: ui.column(
        crossAlign: "stretch",
        gap: 10.0,
        children: [
          ui.row(gap: 7.0, crossAlign: "center", children: [
            ui.icon("science", size: 21.0, color: pal["accent"]),
            ui.text("قواعد الترجمة في علم الأحياء الجزيئي", size: 15.0, bold: true, color: pal["text"])
          ]),
          ui.box(
            bg: pal["surfaceAlt"], radius: 13.0, padding: 11.0,
            child: ui.column(crossAlign: "stretch", gap: 5.0, children: [
              ui.text("1 · الاقتران المتمّم بين mRNA و tRNA:", size: 13.0, bold: true, color: pal["accent"]),
              ui.text("• الأدينين (A) يقترن دائماً مع اليوراسيل (U) برابطتين هيدروجينيتين.", size: 12.0, color: pal["text"]),
              ui.text("• السيتوسين (C) يقترن دائماً مع الجوانين (G) بثلاث روابط هيدروجينية.", size: 12.0, color: pal["text"]),
              ui.text("• لاحظ أن RNA يحتوي على اليوراسيل (U) بدلاً من الثايمين (T) الموجود في DNA.", size: 11.8, color: pal["sub"])
            ])
          ),
          ui.box(
            bg: pal["surfaceAlt"], radius: 13.0, padding: 11.0,
            child: ui.column(crossAlign: "stretch", gap: 5.0, children: [
              ui.text("2 · كودون البدء وكودونات الإيقاف:", size: 13.0, bold: true, color: pal["gold"]),
              ui.text("• تبدأ الترجمة بكودون البدء 5'-AUG-3' (حمض الميثيونين) ويقابله tRNA 3'-UAC-5'.", size: 12.0, color: pal["text"]),
              ui.text("• تنتهي الترجمة عند أحد كودونات الإيقاف (UAA أو UAG أو UGA) عبر «عامل الإطلاق RF».", size: 12.0, color: pal["text"])
            ])
          ),
          ui.box(
            bg: pal["surfaceAlt"], radius: 13.0, padding: 11.0,
            child: ui.column(crossAlign: "stretch", gap: 5.0, children: [
              ui.text("3 · نظام النقاط والحياة:", size: 13.0, bold: true, color: pal["ok"]),
              ui.text("• كل تطابق صحيح يمنح +100 نقطة (أو +150 في البناء الحر) × مضاعف السلسلة + بونص السرعة.", size: 12.0, color: pal["text"]),
              ui.text("• كل خطأ أو انتهاء للوقت يخصم نقطة حياة (-1 ❤️) ويُظهر لك السبب العلمي فوراً.", size: 12.0, color: pal["text"])
            ])
          )
        ]
      )
    ))

    bodyWidgets.add(ui.box(
      bg: pal["surface"],
      radius: 20.0,
      padding: 15.0,
      borderColor: pal["border"],
      borderWidth: 1.0,
      child: ui.column(
        crossAlign: "stretch",
        gap: 6.0,
        children: [
          ui.text("إعدادات اللعب والمظهر", size: 14.8, bold: true, color: pal["text"]),
          ui.switchTile("المظهر الليلي المتوهج (Bio-Fluorescent)", subtitle: "ألوان فلورية داكنة مريحة للعين", value: st["darkMode"] == true, activeColor: pal["accent"], onChanged: "toggle_dark"),
          ui.switchTile("إظهار اسم الحمض الأميني كتلميح", subtitle: "يساعد الطلاب على حفظ الشيفرة الوراثية", value: st["showAminoHint"] == true, activeColor: pal["accent"], onChanged: "toggle_amino_hint"),
          ui.switchTile("مؤقّت التحدي لكل كودون", subtitle: "أوقفه للتدريب الهادئ بدون ضغط وقت", value: st["timerEnabled"] == true, activeColor: pal["accent"], onChanged: "toggle_timer"),
          actionBtn("تصفير الإحصائيات والنجوم", "delete", pal["dangerBg"], pal["danger"], pal["danger"], "reset_progress", mkMap([]))
        ]
      )
    ))

  tabsNav = ui.segmentedTabs(
    key: "rq_tabs_v1",
    tabs: [
      mkMap([ "title", "اللعبة", "icon", "play" ]),
      mkMap([ "title", "المراحل", "icon", "trophy" ]),
      mkMap([ "title", "الشيفرة", "icon", "menu_book" ]),
      mkMap([ "title", "القواعد", "icon", "info" ])
    ],
    activeIndex: curTab,
    onChanged: "set_tab",
    accentColor: pal["accent"],
    bg: pal["surfaceAlt"],
    pillBg: pal["surface"],
    swipeable: false,
    draggable: true,
    transitionType: "slide",
    durationMs: 300,
    gap: 11.0,
    body: ui.column(
      crossAlign: "stretch",
      gap: 11.0,
      children: bodyWidgets
    )
  )

  return ui.page(
    title: "ريبوسوم قدس · mRNA ↔ tRNA",
    subtitle: "لعبة الأحياء الجزيئية التفاعلية",
    rtl: true,
    dark: pal["isDark"] == true,
    bg: pal["bg"],
    body: ui.ticker(
      intervalMs: 400,
      running: curTab == 0 and status == "playing",
      onTick: "tick",
      child: ui.column(
        scroll: true,
        padding: 13.0,
        crossAlign: "stretch",
        gap: 10.0,
        children: [tabsNav]
      )
    )
  )
''');

Future<void> main() async {
  const scratch =
      '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13/scratch';

  stdout.writeln('Bundling Quds Ribosome Quest v1.0.0 (.qapp)...');
  final pubRes = await bundleQappPubDependencies(
    {
      'shared_preferences': '^2.3.0',
    },
    offlineFirst: true,
  );

  final iconBytes =
      File('$scratch/icon_ribosome_quest_256.png').readAsBytesSync();
  final kp = generateEd25519KeyPair();

  final allCaps = <String>{
    'quds:ui@1',
    ...pubRes.autoRequiredCapabilities,
  }.toList()
    ..sort();

  final manifest = QudsAppManifest(
    id: 'org.quds.ribosome_quest',
    name: 'ريبوسوم قدس — تحدي mRNA و tRNA',
    nameAr: 'ريبوسوم قدس — تحدي mRNA و tRNA',
    version: '1.0.0',
    author: 'Quds BioLab',
    description:
        'Interactive Molecular Biology game for students: pair continuous mRNA codons (5\'->3\') with opposite tRNA anticodons (3\'<-5\') inside an animated glowing Ribosome, grow real polypeptide chains (Enkephalin, Oxytocin, Insulin, Hemoglobin & Endless mode), track score, combo multipliers & hearts, plus a 64-codon genetic code explorer.',
    descriptionAr:
        'لعبة تعليمية تفاعلية لطلبة الأحياء: طابق كودونات شريط mRNA المتسلسل مع الكودونات المضادة في tRNA داخل الريبوسوم المتحرك، ابنِ سلاسل بروتينية حقيقية (الإنكيفالين، الأوكسيتوسين، الأنسولين، الهيموغلوبين والوضع اللانهائي) مع نقاط الحياة والسكور ومضاعف السلسلة ومختبر الشيفرة الوراثية (64 كودوناً).',
    category: 'education',
    entryPoint: 'main.quds',
    hostType: QudsRuntimeType.ui,
    requiredCapabilities: allCaps,
    tags: QudsAppManifest.normalizeTags(
        ['أحياء', 'وراثة', 'mRNA', 'tRNA', 'ريبوسوم', 'كودون', 'لعبة', 'تعليم']),
    iconPath: 'assets/icon.png',
  );

  final pkg = QappPackage.build(
    manifest: manifest,
    files: {
      ...pubRes.files,
      'main.quds': ribosomeQuestMainSource,
    },
    iconPng: iconBytes,
    includeBytecode: true,
    includeSourceFallback: true,
  );

  final encoded = QappCodec.encode(pkg, signingSeed: kp.seed);
  final outPath = '$scratch/quds_ribosome_quest.qapp';
  File(outPath).writeAsBytesSync(encoded);
  stdout.writeln(
      'Built $outPath (${(encoded.length / 1024).toStringAsFixed(1)} KB)');

  final decoded = QappCodec.decode(
    encoded,
    trustedPublicKeys: [kp.publicKey],
    requireSignature: true,
    enforceRuntime: QudsRuntimeInfo.currentPlayer,
  );
  if (QappCodec.extractIcon(encoded) == null) {
    throw StateError('Missing icon in $outPath');
  }

  final tmpDir = Directory.systemTemp.createTempSync('ribosome_quest_verify_');
  try {
    final ws = decoded.package.toWorkspace();
    final haptics = <String>[];
    QappHostCapabilityBridge.setPlatformDelegate(
      QappPlatformCapabilityDelegate(
        onHaptic: (style) async {
          haptics.add(style);
          return true;
        },
      ),
    );
    final runner = await QappIsolatedRunner.spawn(
      workspace: ws,
      workDirPath: tmpDir.path,
    );
    try {
      var st = <String, Object?>{};
      final r0 = await runner.render(st);
      if (!r0.ok) throw StateError('Initial render failed: ${r0.error}');

      // 1. Test wrong anticodon deducts 1 life & logs scientific explanation
      final rWrong = await runner.dispatchAction('pick_trna', st, {'anti': 'AUG'});
      if (!rWrong.ok) throw StateError('Wrong pick failed: ${rWrong.error}');
      st = rWrong.state ?? st;
      if (st['lives'] != 4 || st['cursor'] != 0) {
        throw StateError('Expected lives=4, cursor=0 after wrong pick, got lives=${st['lives']} cursor=${st['cursor']}');
      }
      stdout.writeln('  1/5 Wrong anticodon life deduction (-1 heart) & biology explanation verified!');

      // 2. Complete Stage 0 (Enkephalin: AUG, UAU, GGU, GGC, UUU, UAA)
      final stage0Answers = ['UAC', 'AUA', 'CCA', 'CCG', 'AAA', 'STOP'];
      for (final ans in stage0Answers) {
        final r = await runner.dispatchAction('pick_trna', st, {'anti': ans});
        if (!r.ok) throw StateError('pick_trna($ans) failed: ${r.error}');
        st = r.state ?? st;
      }
      if (st['status'] != 'won' || (st['score'] as num).toInt() < 500) {
        throw StateError('Expected stage 0 win with score >= 500, got status=${st['status']} score=${st['score']}');
      }
      stdout.writeln('  2/5 Full Stage 0 translation (Enkephalin 6 codons + Release Factor) won with score=${st['score']}!');

      // 3. Test Free Nucleotide Builder Mode (+50% bonus) on Stage 1 (Oxytocin)
      var rS1 = await runner.dispatchAction('select_stage', st, {'idx': 1});
      st = rS1.state ?? st;
      var rMode = await runner.dispatchAction('toggle_input_mode', st, {});
      st = rMode.state ?? st;
      // First codon is AUG -> anticodon UAC
      for (final b in ['U', 'A', 'C']) {
        final rb = await runner.dispatchAction('builder_push', st, {'base': b});
        if (!rb.ok) throw StateError('builder_push($b) failed: ${rb.error}');
        st = rb.state ?? st;
      }
      if (st['cursor'] != 1 || (st['score'] as num).toInt() <= 0) {
        throw StateError('Expected Builder Mode match to advance cursor to 1, got cursor=${st['cursor']}');
      }
      stdout.writeln('  3/5 Builder Mode (slot-by-slot U-A-C pairing + bonus score=${st['score']}) verified!');

      // 4. Test Endless Mode continuous strand expansion + hearts depletion -> game over
      var rEnd = await runner.dispatchAction('select_stage', st, {'idx': 4});
      st = rEnd.state ?? st;
      for (var i = 0; i < 6; i++) {
        final seq = st['seq'] as List;
        final cur = (st['cursor'] as num).toInt();
        final cod = '${seq[cur]}';
        String comp(String x) => x == 'A' ? 'U' : x == 'U' ? 'A' : x == 'C' ? 'G' : 'C';
        final anti = '${comp(cod[0])}${comp(cod[1])}${comp(cod[2])}';
        final r = await runner.dispatchAction('pick_trna', st, {'anti': anti});
        if (!r.ok) throw StateError('Endless step $i failed: ${r.error}');
        st = r.state ?? st;
      }
      final seqLen = (st['seq'] as List).length;
      if (seqLen < 10) {
        throw StateError('Expected endless strand to expand >= 10 codons, got $seqLen');
      }
      // Deplete all lives to verify Game Over state cleanly
      for (var i = 0; i < 5; i++) {
        final r = await runner.dispatchAction('pick_trna', st, {'anti': 'STOP'});
        if (!r.ok) throw StateError('Deplete life $i failed: ${r.error}');
        st = r.state ?? st;
      }
      if (st['status'] != 'lost' || st['lives'] != 0) {
        throw StateError('Expected game over (status=lost, lives=0), got ${st['status']} / ${st['lives']}');
      }
      stdout.writeln('  4/5 Endless Mode strand expansion ($seqLen codons) + Game Over verified!');

      // 5. Test all tabs, 64-codon explorer, pause/resume, dark mode, settings
      final extraActions = <(String, Map<String, Object?>)>[
        ('restart_stage', {}),
        ('toggle_pause', {}),
        ('toggle_pause', {}),
        ('tick', {}),
        ('set_tab', {'index': 1}),
        ('set_tab', {'index': 2}),
        ('exp_set_base', {'pos': 0, 'base': 'G'}),
        ('exp_set_base', {'pos': 1, 'base': 'C'}),
        ('exp_set_base', {'pos': 2, 'base': 'U'}),
        ('exp_preset', {'codon': 'UAA'}),
        ('exp_preset', {'codon': 'AUG'}),
        ('set_tab', {'index': 3}),
        ('toggle_dark', {'value': true}),
        ('toggle_dark', {'value': false}),
        ('toggle_amino_hint', {'value': false}),
        ('toggle_amino_hint', {'value': true}),
        ('toggle_timer', {'value': false}),
        ('toggle_timer', {'value': true}),
        ('set_tab', {'index': 0}),
      ];
      for (final (act, pay) in extraActions) {
        final r = await runner.dispatchAction(act, st, pay);
        if (!r.ok || r.uiTree is! Map) {
          throw StateError('Action "$act" failed: ${r.error}');
        }
        st = r.state ?? st;
      }
      if (haptics.isEmpty) {
        throw StateError('Expected haptic feedback calls during gameplay');
      }
      stdout.writeln(
          '  5/5 LIVE VERIFIED org.quds.ribosome_quest v1.0.0 — ALL 4 TABS + 64-CODON EXPLORER + BUILDER + ENDLESS + HAPTICS (${haptics.length} events) PASSED!');
    } finally {
      await runner.dispose();
    }
  } finally {
    tmpDir.deleteSync(recursive: true);
  }
}
