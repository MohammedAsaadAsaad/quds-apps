import 'dart:io';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';
import 'package:quds/src/qapp_pub_bundler.dart';

const String _lri = '\u2066';
const String _pdi = '\u2069';

String _injectLtr(String src) =>
    src.replaceAll('__LRI__', _lri).replaceAll('__PDI__', _pdi);

final String prayerTimesMainSource = _injectLtr(r'''
use dart:math
use quds:ui as ui
use quds:runtime as rt
use package:shared_preferences/shared_preferences.dart as prefs
use package:flutter_local_notifications/flutter_local_notifications.dart as notifs
use package:geolocator/geolocator.dart as geo
use package:permission_handler/permission_handler.dart as permHandler
use package:share_plus/share_plus.dart as sharePlus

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
# 1. PURE-QUDS ASTRONOMICAL PRAYER TIMES & QIBLA ENGINE (NOAA / PrayTimes)
# =============================================================================
dtr(d: double) -> double = d * pi / 180.0
rtd(r: double) -> double = r * 180.0 / pi

fixAngle(a: double) -> double:
  var v = a - 360.0 * (a / 360.0).floor()
  if v < 0.0:
    v += 360.0
  return v

fixHour(h: double) -> double:
  var v = h - 24.0 * (h / 24.0).floor()
  if v < 0.0:
    v += 24.0
  return v

signedAngleDiff(target: double, current: double) -> double:
  var diff = fixAngle(target - current)
  if diff > 180.0:
    diff -= 360.0
  return diff

julianDay(year: int, month: int, day: int) -> double:
  var y = year
  var m = month
  if m <= 2:
    y -= 1
    m += 12
  a = (y / 100.0).floor()
  b = 2 - a + (a / 4.0).floor()
  return (365.25 * (y + 4716)).floor() + (30.6001 * (m + 1)).floor() + day + b - 1524.5

sunPosition(jd: double) -> Map:
  d = jd - 2451545.0
  g = fixAngle(357.529 + 0.98560028 * d)
  q = fixAngle(280.459 + 0.98564736 * d)
  l = fixAngle(q + 1.915 * sin(dtr(g)) + 0.020 * sin(dtr(2.0 * g)))
  obliq = 23.439 - 0.00000036 * d
  ra = rtd(atan2(cos(dtr(obliq)) * sin(dtr(l)), cos(dtr(l)))) / 15.0
  var eqt = q / 15.0 - fixHour(ra)
  if eqt > 12.0:
    eqt -= 24.0
  if eqt < -12.0:
    eqt += 24.0
  decl = rtd(asin(sin(dtr(obliq)) * sin(dtr(l))))
  return map:
    "decl": decl
    "eqt": eqt

midDayTime(jd: double, lng: double, tz: double) -> double:
  sp = sunPosition(jd)
  return fixHour(12.0 - sp["eqt"] - lng / 15.0 + tz)

sunAngleHour(jd: double, angleDeg: double, lat: double, lng: double, tz: double, isMorning: bool) -> double:
  sp = sunPosition(jd)
  decl = sp["decl"]
  noon = midDayTime(jd, lng, tz)
  num = -sin(dtr(angleDeg)) - sin(dtr(lat)) * sin(dtr(decl))
  den = cos(dtr(lat)) * cos(dtr(decl))
  var c = num / den
  if c > 0.9999:
    c = 0.9999
  if c < -0.9999:
    c = -0.9999
  t = rtd(acos(c)) / 15.0
  if isMorning:
    return noon - t
  return noon + t

asrHour(jd: double, shadowFactor: double, lat: double, lng: double, tz: double) -> double:
  sp = sunPosition(jd)
  decl = sp["decl"]
  diff = (lat - decl).abs()
  altDeg = rtd(atan(1.0 / (shadowFactor + tan(dtr(diff)))))
  return sunAngleHour(jd, -altDeg, lat, lng, tz, false)

computeQiblaDeg(lat: double, lng: double) -> double:
  latK = 21.422487
  lngK = 39.826206
  dLng = dtr(lngK - lng)
  y = sin(dLng)
  x = cos(dtr(lat)) * tan(dtr(latK)) - sin(dtr(lat)) * cos(dLng)
  return fixAngle(rtd(atan2(y, x)))

computeDistanceToKaabaKm(lat: double, lng: double) -> int:
  latK = 21.422487
  lngK = 39.826206
  rEarth = 6371.0
  dLat = dtr(latK - lat)
  dLng = dtr(lngK - lng)
  s1 = sin(dLat / 2.0)
  s2 = sin(dLng / 2.0)
  a = s1 * s1 + cos(dtr(lat)) * cos(dtr(latK)) * s2 * s2
  var clamped = a
  if clamped > 1.0:
    clamped = 1.0
  c = 2.0 * atan2(sqrt(clamped), sqrt(1.0 - clamped))
  return (rEarth * c).round()

qiblaCardinalAr(deg: double) -> String:
  if deg >= 337.5 or deg < 22.5:
    return "شمال"
  if deg < 67.5:
    return "شمال شرق"
  if deg < 112.5:
    return "شرق"
  if deg < 157.5:
    return "جنوب شرق"
  if deg < 202.5:
    return "جنوب"
  if deg < 247.5:
    return "جنوب غرب"
  if deg < 292.5:
    return "غرب"
  return "شمال غرب"

methodMeta(code: String) -> Map:
  if code == "palestine":
    return map:
      "name": "فلسطين · دار الإفتاء / المسجد الأقصى"
      "fajr": 20.0
      "ishaAngle": 18.0
      "ishaMin": 0.0
      "sunriseOff": -6.0
      "dhuhrOff": 0.0
      "asrOff": 0.0
      "maghribOff": 5.0
      "ishaOff": 0.0
  if code == "jordan":
    return map:
      "name": "الأردن · وزارة الأوقاف"
      "fajr": 18.0
      "ishaAngle": 18.0
      "ishaMin": 0.0
      "sunriseOff": 0.0
      "dhuhrOff": 5.0
      "asrOff": 0.0
      "maghribOff": 5.0
      "ishaOff": 0.0
  if code == "umm_al_qura":
    return map:
      "name": "أم القرى (مكة المكرمة)"
      "fajr": 18.5
      "ishaAngle": 0.0
      "ishaMin": 90.0
      "sunriseOff": 0.0
      "dhuhrOff": 0.0
      "asrOff": 0.0
      "maghribOff": 0.0
      "ishaOff": 0.0
  if code == "mwl":
    return map:
      "name": "رابطة العالم الإسلامي"
      "fajr": 18.0
      "ishaAngle": 17.0
      "ishaMin": 0.0
      "sunriseOff": 0.0
      "dhuhrOff": 0.0
      "asrOff": 0.0
      "maghribOff": 0.0
      "ishaOff": 0.0
  if code == "egypt":
    return map:
      "name": "الهيئة المصرية العامة"
      "fajr": 19.5
      "ishaAngle": 17.5
      "ishaMin": 0.0
      "sunriseOff": 0.0
      "dhuhrOff": 0.0
      "asrOff": 0.0
      "maghribOff": 0.0
      "ishaOff": 0.0
  if code == "karachi":
    return map:
      "name": "جامعة كراتشي"
      "fajr": 18.0
      "ishaAngle": 18.0
      "ishaMin": 0.0
      "sunriseOff": 0.0
      "dhuhrOff": 0.0
      "asrOff": 0.0
      "maghribOff": 0.0
      "ishaOff": 0.0
  if code == "isna":
    return map:
      "name": "أمريكا الشمالية (ISNA)"
      "fajr": 15.0
      "ishaAngle": 15.0
      "ishaMin": 0.0
      "sunriseOff": 0.0
      "dhuhrOff": 0.0
      "asrOff": 0.0
      "maghribOff": 0.0
      "ishaOff": 0.0
  return map:
    "name": "بلاد الشام · فلكي (18° / 18°)"
    "fajr": 18.0
    "ishaAngle": 18.0
    "ishaMin": 0.0
    "sunriseOff": 0.0
    "dhuhrOff": 0.0
    "asrOff": 0.0
    "maghribOff": 0.0
    "ishaOff": 0.0

computePrayerHours(year: int, month: int, day: int, lat: double, lng: double, tz: double, method: String, hanafi: bool, adjMin: double) -> Map:
  jd = julianDay(year, month, day) - lng / (15.0 * 24.0)
  mm = methodMeta(method)
  fajrA = (mm["fajr"] as num).toDouble()
  ishaA = (mm["ishaAngle"] as num).toDouble()
  ishaM = (mm["ishaMin"] as num).toDouble()
  srOff = (mm["sunriseOff"] as num).toDouble() / 60.0
  dhOff = (mm["dhuhrOff"] as num).toDouble() / 60.0
  asOff = (mm["asrOff"] as num).toDouble() / 60.0
  mgOff = (mm["maghribOff"] as num).toDouble() / 60.0
  isOff = (mm["ishaOff"] as num).toDouble() / 60.0
  adjH = adjMin / 60.0

  fajr = fixHour(sunAngleHour(jd + 5.0 / 24.0, fajrA, lat, lng, tz, true) + adjH)
  sunrise = fixHour(sunAngleHour(jd + 6.0 / 24.0, 0.833, lat, lng, tz, true) + srOff + adjH)
  dhuhr = fixHour(midDayTime(jd + 12.0 / 24.0, lng, tz) + dhOff + adjH)
  asr = fixHour(asrHour(jd + 13.0 / 24.0, if hanafi: 2.0 else: 1.0, lat, lng, tz) + asOff + adjH)
  maghrib = fixHour(sunAngleHour(jd + 18.0 / 24.0, 0.833, lat, lng, tz, false) + mgOff + adjH)
  var isha = 0.0
  if ishaM > 0.0:
    isha = fixHour(maghrib + ishaM / 60.0)
  else:
    isha = fixHour(sunAngleHour(jd + 18.0 / 24.0, ishaA, lat, lng, tz, false) + isOff + adjH)

  imsak = fixHour(fajr - 10.0 / 60.0)
  duha = fixHour(sunrise + 15.0 / 60.0)
  var nightDur = fajr + 24.0 - maghrib
  if nightDur >= 24.0:
    nightDur -= 24.0
  midnight = fixHour(maghrib + nightDur / 2.0)
  lastThird = fixHour(maghrib + nightDur * 2.0 / 3.0)
  var daylight = maghrib - sunrise
  if daylight < 0.0:
    daylight += 24.0

  return map:
    "fajr": fajr
    "sunrise": sunrise
    "dhuhr": dhuhr
    "asr": asr
    "maghrib": maghrib
    "isha": isha
    "imsak": imsak
    "duha": duha
    "midnight": midnight
    "lastThird": lastThird
    "daylight": daylight

pad2(n: int) -> String:
  if n < 10:
    return "0{n}"
  return "{n}"

formatPrayerHour(h: double, use12h: bool) -> String:
  totalMin = (h * 60.0 + 0.5).floor()
  hh24 = ((totalMin / 60).floor()) % 24
  mm = totalMin % 60
  if not use12h:
    return ltr("{pad2(hh24)}:{pad2(mm)}")
  suffix = if hh24 >= 12: "م" else: "ص"
  var hh12 = hh24 % 12
  if hh12 == 0:
    hh12 = 12
  return "{ltr(pad2(hh12) + ':' + pad2(mm))} {suffix}"

formatLiveClock(now: DateTime, use12h: bool) -> String:
  if not use12h:
    return ltr("{pad2(now.hour)}:{pad2(now.minute)}:{pad2(now.second)}")
  suffix = if now.hour >= 12: "م" else: "ص"
  var hh12 = now.hour % 12
  if hh12 == 0:
    hh12 = 12
  return "{ltr(pad2(hh12) + ':' + pad2(now.minute) + ':' + pad2(now.second))} {suffix}"

formatDurationHms(secRaw: int) -> String:
  var s = secRaw
  if s < 0:
    s = 0
  hh = (s / 3600).floor()
  mm = ((s % 3600) / 60).floor()
  ss = s % 60
  return ltr("{pad2(hh)}:{pad2(mm)}:{pad2(ss)}")

formatDurationHmAr(hours: double) -> String:
  totalMin = (hours * 60.0 + 0.5).floor()
  hh = (totalMin / 60).floor()
  mm = totalMin % 60
  return "{hh} س {mm} د"

formatPrayerHourCompact(h: double, use12h: bool) -> String:
  totalMin = (h * 60.0 + 0.5).floor()
  hh24 = ((totalMin / 60).floor()) % 24
  mm = totalMin % 60
  if not use12h:
    return ltr("{pad2(hh24)}:{pad2(mm)}")
  var hh12 = hh24 % 12
  if hh12 == 0:
    hh12 = 12
  return ltr("{hh12}:{pad2(mm)}")

hijriMonthNameAr(m: int) -> String:
  months = [
    "محرم", "صفر", "ربيع الأول", "ربيع الآخر",
    "جمادى الأولى", "جمادى الآخرة", "رجب", "شعبان",
    "رمضان", "شوال", "ذو القعدة", "ذو الحجة"
  ]
  if m >= 1 and m <= 12:
    return months[m - 1]
  return "رمضان"

gregToHijri(year: int, month: int, day: int, hijriOffset: int) -> Map:
  jd = julianDay(year, month, day).floor() + 1 + hijriOffset
  l0 = jd - 1948440 + 10632
  n = ((l0 - 1) / 10631.0).floor()
  l1 = l0 - 10631 * n + 354
  j = ((10985 - l1) / 5316.0).floor() * ((50 * l1) / 17719.0).floor() + (l1 / 5670.0).floor() * ((43 * l1) / 15238.0).floor()
  l2 = l1 - ((30 - j) / 15.0).floor() * ((17719 * j) / 50.0).floor() - (j / 16.0).floor() * ((15238 * j) / 43.0).floor() + 29
  hMonth = ((24 * l2) / 709.0).floor()
  hDay = l2 - ((709 * hMonth) / 24.0).floor()
  hYear = 30 * n + j - 30
  return mkMap([ "y", hYear, "m", hMonth, "d", hDay, "name", hijriMonthNameAr(hMonth) ])

hijriToJdn(hYear: int, hMonth: int, hDay: int) -> int:
  return ((11 * hYear + 3) / 30.0).floor() + 354 * hYear + 30 * hMonth - ((hMonth - 1) / 2.0).floor() + hDay + 1948440 - 385

jdnToGreg(jdn: int) -> Map:
  l = jdn + 68569
  n = ((4 * l) / 146097.0).floor()
  l2 = l - ((146097 * n + 3) / 4.0).floor()
  i = ((4000 * (l2 + 1)) / 1461001.0).floor()
  l3 = l2 - ((1461 * i) / 4.0).floor() + 31
  j = ((80 * l3) / 2447.0).floor()
  d = l3 - ((2447 * j) / 80.0).floor()
  l4 = (j / 11.0).floor()
  m = j + 2 - 12 * l4
  y = 100 * (n - 49) + i + l4
  return mkMap([ "y", y, "m", m, "d", d ])

daysInGregMonth(y: int, m: int) -> int:
  if m == 2:
    isLeap = (y % 4 == 0 and y % 100 != 0) or (y % 400 == 0)
    if isLeap:
      return 29
    return 28
  if m == 4 or m == 6 or m == 9 or m == 11:
    return 30
  return 31

formatHijriDate(year: int, month: int, day: int, hijriOffset: int) -> String:
  h = gregToHijri(year, month, day, hijriOffset)
  return "{h['d']} {h['name']} {h['y']} هـ"

weekdayAr(wd: int) -> String:
  if wd == 1:
    return "الإثنين"
  if wd == 2:
    return "الثلاثاء"
  if wd == 3:
    return "الأربعاء"
  if wd == 4:
    return "الخميس"
  if wd == 5:
    return "الجمعة"
  if wd == 6:
    return "السبت"
  return "الأحد"

weekdayShortAr(wd: int) -> String:
  if wd == 1:
    return "إثنين"
  if wd == 2:
    return "ثلاثاء"
  if wd == 3:
    return "أربعاء"
  if wd == 4:
    return "خميس"
  if wd == 5:
    return "جمعة"
  if wd == 6:
    return "سبت"
  return "أحد"

gregMonthAr(m: int) -> String:
  names = [
    "يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو",
    "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"
  ]
  if m >= 1 and m <= 12:
    return names[m - 1]
  return "{m}"

# =============================================================================
# 2. BUILT-IN CITIES, ADHKAR & DAILY WISDOM CATALOGS
# =============================================================================
cityCatalog() -> List:
  return [
    mkMap([ "id", "jerusalem", "name", "القدس الشريف", "country", "فلسطين", "lat", 31.7683, "lng", 35.2137, "tz", 2.0, "method", "palestine" ]),
    mkMap([ "id", "gaza", "name", "غزة", "country", "فلسطين", "lat", 31.5017, "lng", 34.4668, "tz", 2.0, "method", "palestine" ]),
    mkMap([ "id", "khan_yunis", "name", "خان يونس", "country", "فلسطين", "lat", 31.3462, "lng", 34.3063, "tz", 2.0, "method", "palestine" ]),
    mkMap([ "id", "rafah", "name", "رفح", "country", "فلسطين", "lat", 31.2969, "lng", 34.2436, "tz", 2.0, "method", "palestine" ]),
    mkMap([ "id", "ramallah", "name", "رام الله", "country", "فلسطين", "lat", 31.9038, "lng", 35.2034, "tz", 2.0, "method", "palestine" ]),
    mkMap([ "id", "nablus", "name", "نابلس", "country", "فلسطين", "lat", 32.2211, "lng", 35.2544, "tz", 2.0, "method", "palestine" ]),
    mkMap([ "id", "hebron", "name", "الخليل", "country", "فلسطين", "lat", 31.5326, "lng", 35.0998, "tz", 2.0, "method", "palestine" ]),
    mkMap([ "id", "jenin", "name", "جنين", "country", "فلسطين", "lat", 32.4607, "lng", 35.3027, "tz", 2.0, "method", "palestine" ]),
    mkMap([ "id", "haifa", "name", "حيفا", "country", "فلسطين", "lat", 32.7940, "lng", 34.9896, "tz", 2.0, "method", "palestine" ]),
    mkMap([ "id", "makkah", "name", "مكة المكرمة", "country", "السعودية", "lat", 21.4225, "lng", 39.8262, "tz", 3.0, "method", "umm_al_qura" ]),
    mkMap([ "id", "madinah", "name", "المدينة المنورة", "country", "السعودية", "lat", 24.4672, "lng", 39.6111, "tz", 3.0, "method", "umm_al_qura" ]),
    mkMap([ "id", "riyadh", "name", "الرياض", "country", "السعودية", "lat", 24.7136, "lng", 46.6753, "tz", 3.0, "method", "umm_al_qura" ]),
    mkMap([ "id", "jeddah", "name", "جدة", "country", "السعودية", "lat", 21.4858, "lng", 39.1925, "tz", 3.0, "method", "umm_al_qura" ]),
    mkMap([ "id", "dammam", "name", "الدمام", "country", "السعودية", "lat", 26.4207, "lng", 50.0888, "tz", 3.0, "method", "umm_al_qura" ]),
    mkMap([ "id", "cairo", "name", "القاهرة", "country", "مصر", "lat", 30.0444, "lng", 31.2357, "tz", 2.0, "method", "egypt" ]),
    mkMap([ "id", "alexandria", "name", "الإسكندرية", "country", "مصر", "lat", 31.2001, "lng", 29.9187, "tz", 2.0, "method", "egypt" ]),
    mkMap([ "id", "amman", "name", "عمّان", "country", "الأردن", "lat", 31.9539, "lng", 35.9106, "tz", 3.0, "method", "jordan" ]),
    mkMap([ "id", "irbid", "name", "إربد", "country", "الأردن", "lat", 32.5568, "lng", 35.8469, "tz", 3.0, "method", "jordan" ]),
    mkMap([ "id", "damascus", "name", "دمشق", "country", "سوريا", "lat", 33.5138, "lng", 36.2765, "tz", 3.0, "method", "levant" ]),
    mkMap([ "id", "aleppo", "name", "حلب", "country", "سوريا", "lat", 36.2021, "lng", 37.1343, "tz", 3.0, "method", "levant" ]),
    mkMap([ "id", "beirut", "name", "بيروت", "country", "لبنان", "lat", 33.8938, "lng", 35.5018, "tz", 2.0, "method", "levant" ]),
    mkMap([ "id", "baghdad", "name", "بغداد", "country", "العراق", "lat", 33.3152, "lng", 44.3661, "tz", 3.0, "method", "mwl" ]),
    mkMap([ "id", "basra", "name", "البصرة", "country", "العراق", "lat", 30.5085, "lng", 47.7804, "tz", 3.0, "method", "mwl" ]),
    mkMap([ "id", "erbil", "name", "أربيل", "country", "العراق", "lat", 36.1911, "lng", 44.0092, "tz", 3.0, "method", "mwl" ]),
    mkMap([ "id", "dubai", "name", "دبي", "country", "الإمارات", "lat", 25.2048, "lng", 55.2708, "tz", 4.0, "method", "umm_al_qura" ]),
    mkMap([ "id", "abudhabi", "name", "أبوظبي", "country", "الإمارات", "lat", 24.4539, "lng", 54.3773, "tz", 4.0, "method", "umm_al_qura" ]),
    mkMap([ "id", "doha", "name", "الدوحة", "country", "قطر", "lat", 25.2854, "lng", 51.5310, "tz", 3.0, "method", "umm_al_qura" ]),
    mkMap([ "id", "kuwait", "name", "الكويت", "country", "الكويت", "lat", 29.3759, "lng", 47.9774, "tz", 3.0, "method", "umm_al_qura" ]),
    mkMap([ "id", "manama", "name", "المنامة", "country", "البحرين", "lat", 26.2285, "lng", 50.5860, "tz", 3.0, "method", "umm_al_qura" ]),
    mkMap([ "id", "muscat", "name", "مسقط", "country", "عُمان", "lat", 23.5880, "lng", 58.3829, "tz", 4.0, "method", "umm_al_qura" ]),
    mkMap([ "id", "sanaa", "name", "صنعاء", "country", "اليمن", "lat", 15.3694, "lng", 44.1910, "tz", 3.0, "method", "umm_al_qura" ]),
    mkMap([ "id", "rabat", "name", "الرباط", "country", "المغرب", "lat", 34.0209, "lng", -6.8416, "tz", 1.0, "method", "mwl" ]),
    mkMap([ "id", "casablanca", "name", "الدار البيضاء", "country", "المغرب", "lat", 33.5731, "lng", -7.5898, "tz", 1.0, "method", "mwl" ]),
    mkMap([ "id", "algiers", "name", "الجزائر", "country", "الجزائر", "lat", 36.7538, "lng", 3.0588, "tz", 1.0, "method", "mwl" ]),
    mkMap([ "id", "tunis", "name", "تونس", "country", "تونس", "lat", 36.8065, "lng", 10.1815, "tz", 1.0, "method", "mwl" ]),
    mkMap([ "id", "tripoli", "name", "طرابلس", "country", "ليبيا", "lat", 32.8872, "lng", 13.1913, "tz", 2.0, "method", "egypt" ]),
    mkMap([ "id", "khartoum", "name", "الخرطوم", "country", "السودان", "lat", 15.5007, "lng", 32.5599, "tz", 2.0, "method", "egypt" ]),
    mkMap([ "id", "istanbul", "name", "إسطنبول", "country", "تركيا", "lat", 41.0082, "lng", 28.9784, "tz", 3.0, "method", "mwl" ]),
    mkMap([ "id", "ankara", "name", "أنقرة", "country", "تركيا", "lat", 39.9334, "lng", 32.8597, "tz", 3.0, "method", "mwl" ]),
    mkMap([ "id", "london", "name", "لندن", "country", "بريطانيا", "lat", 51.5072, "lng", -0.1276, "tz", 0.0, "method", "mwl" ]),
    mkMap([ "id", "paris", "name", "باريس", "country", "فرنسا", "lat", 48.8566, "lng", 2.3522, "tz", 1.0, "method", "mwl" ]),
    mkMap([ "id", "berlin", "name", "برلين", "country", "ألمانيا", "lat", 52.5200, "lng", 13.4050, "tz", 1.0, "method", "mwl" ]),
    mkMap([ "id", "new_york", "name", "نيويورك", "country", "أمريكا", "lat", 40.7128, "lng", -74.0060, "tz", -5.0, "method", "isna" ]),
    mkMap([ "id", "toronto", "name", "تورونتو", "country", "كندا", "lat", 43.6532, "lng", -79.3832, "tz", -5.0, "method", "isna" ]),
    mkMap([ "id", "kuala_lumpur", "name", "كوالالمبور", "country", "ماليزيا", "lat", 3.1390, "lng", 101.6869, "tz", 8.0, "method", "mwl" ]),
    mkMap([ "id", "jakarta", "name", "جاكرتا", "country", "إندونيسيا", "lat", -6.2088, "lng", 106.8456, "tz", 7.0, "method", "mwl" ])
  ]

findCity(id: String) -> Map:
  for c in cityCatalog():
    if c["id"] == id:
      return c
  return cityCatalog()[0]

nearestCityInfo(lat: double, lng: double) -> Map:
  var best = cityCatalog()[0]
  var bestDist = 999999.0
  for c in cityCatalog():
    dLat = (c["lat"] as num).toDouble() - lat
    dLng = (c["lng"] as num).toDouble() - lng
    d2 = dLat * dLat + dLng * dLng
    if d2 < bestDist:
      bestDist = d2
      best = c
  return map:
    "city": best
    "dist2": bestDist

formatLocationLabel(st: Map) -> String:
  city = "{st['cityName'] ?? ''}".trim()
  rawC = "{st['countryName'] ?? ''}".trim()
  if rawC.isEmpty or rawC == "موقع GPS" or rawC.contains(",") or rawC == city:
    return city
  return "{city} · {rawC}"

hijriOffsetLabelAr(off: int) -> String:
  if off == 1:
    return "زيادة يوم (+1)"
  if off == 2:
    return "زيادة يومين (+2)"
  if off == -1:
    return "نقصان يوم (-1)"
  if off == -2:
    return "نقصان يومين (-2)"
  return "بلا تعديل (0)"

adjMinLabelAr(adj: int) -> String:
  if adj == 0:
    return "بلا تعديل (0 دقيقة)"
  if adj > 0:
    return "+{adj} دقيقة"
  return "{adj} دقيقة"

clockStyleNameAr(cs: String) -> String:
  if cs == "analog":
    return "عقارب كلاسيكية"
  if cs == "orbital":
    return "مدارية فلكية"
  if cs == "crescent":
    return "هلالية إسلامية"
  return "رقمية مضيئة"

tabTransitionNameAr(tr: String) -> String:
  if tr == "curtain":
    return "ستارة"
  if tr == "dissolve":
    return "ذوبان"
  if tr == "iris":
    return "قزحية"
  if tr == "wave":
    return "موجة"
  if tr == "flip3d":
    return "تقليب 3D"
  return "انزلاق سلس"

dailyWisdomList() -> List:
  return [
    mkMap([ "txt", "﴿ إِنَّ الصَّلَاةَ كَانَتْ عَلَى الْمُؤْمِنِينَ كِتَابًا مَّوْقُوتًا ﴾", "src", "سورة النساء — آية 103" ]),
    mkMap([ "txt", "﴿ حَافِظُوا عَلَى الصَّلَوَاتِ وَالصَّلَاةِ الْوُسْطَىٰ وَقُومُوا لِلَّهِ قَانِتِينَ ﴾", "src", "سورة البقرة — آية 238" ]),
    mkMap([ "txt", "﴿ أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ ﴾", "src", "سورة الرعد — آية 28" ]),
    mkMap([ "txt", "«أحبُّ الأعمالِ إلى اللهِ الصلاةُ على وقتِها»", "src", "متفق عليه" ]),
    mkMap([ "txt", "﴿ وَأَقِمِ الصَّلَاةَ طَرَفَيِ النَّهَارِ وَزُلَفًا مِّنَ اللَّيْلِ ﴾", "src", "سورة هود — آية 114" ]),
    mkMap([ "txt", "«من صلّى البردين دخل الجنة» — أي الفجر والعصر", "src", "متفق عليه" ])
  ]

adhkarCatalog(cat: String) -> List:
  if cat == "evening":
    return [
      mkMap([ "id", "ev1", "txt", "أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ.", "src", "أذكار المساء — مرة واحدة", "target", 1 ]),
      mkMap([ "id", "ev2", "txt", "بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ.", "src", "ثلاث مرات مساءً", "target", 3 ]),
      mkMap([ "id", "ev3", "txt", "أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ.", "src", "ثلاث مرات مساءً", "target", 3 ]),
      mkMap([ "id", "ev4", "txt", "اللَّهُمَّ بِكَ أَمْسَيْنَا وَبِكَ أَصْبَحْنَا وَبِكَ نَحْيَا وَبِكَ نَمُوتُ وَإِلَيْكَ الْمَصِيرُ.", "src", "مرة واحدة مساءً", "target", 1 ])
    ]
  if cat == "after_prayer":
    return [
      mkMap([ "id", "ap1", "txt", "أَسْتَغْفِرُ اللَّهَ (ثلاثاً) .. اللَّهُمَّ أَنْتَ السَّلَامُ وَمِنْكَ السَّلَامُ، تَبَارَكْتَ يَا ذَا الْجَلَالِ وَالْإِكْرَامِ.", "src", "بعد السلام مباشرة", "target", 3 ]),
      mkMap([ "id", "ap2", "txt", "سُبْحَانَ اللَّهِ، وَالْحَمْدُ لِلَّهِ، وَاللَّهُ أَكْبَرُ (ثلاثاً وثلاثين).", "src", "تُغفر بها الخطايا", "target", 33 ]),
      mkMap([ "id", "ap3", "txt", "لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ.", "src", "تمام المائة بعد الصلاة", "target", 1 ]),
      mkMap([ "id", "ap4", "txt", "آيَةُ الْكُرْسِيِّ: ﴿ اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ ﴾.", "src", "دبر كل صلاة مكتوبة", "target", 1 ])
    ]
  if cat == "sleep":
    return [
      mkMap([ "id", "sl1", "txt", "بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا.", "src", "عند النوم — مرة واحدة", "target", 1 ]),
      mkMap([ "id", "sl2", "txt", "اللَّهُمَّ قِنِي عَذَابَكَ يَوْمَ تَبْعَثُ عِبَادَكَ.", "src", "ثلاث مرات عند النوم", "target", 3 ]),
      mkMap([ "id", "sl3", "txt", "سُبْحَانَ اللَّهِ (33)، الْحَمْدُ لِلَّهِ (33)، اللَّهُ أَكْبَرُ (34).", "src", "وصية النبي ﷺ قبل النوم", "target", 3 ])
    ]
  return [
    mkMap([ "id", "mo1", "txt", "أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ.", "src", "أذكار الصباح — مرة واحدة", "target", 1 ]),
    mkMap([ "id", "mo2", "txt", "اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ ..", "src", "سيد الاستغفار — صباحاً", "target", 1 ]),
    mkMap([ "id", "mo3", "txt", "بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ.", "src", "ثلاث مرات صباحاً", "target", 3 ]),
    mkMap([ "id", "mo4", "txt", "رَضِيتُ بِاللَّهِ رَبًّا، وَبِالْإِسْلَامِ دِينًا، وَبِمُحَمَّدٍ ﷺ نَبِيًّا.", "src", "ثلاث مرات صباحاً", "target", 3 ])
  ]

tasbihPhrases() -> List:
  return [
    "سبحان الله",
    "الحمد لله",
    "الله أكبر",
    "لا إله إلا الله",
    "أستغفر الله العظيم",
    "اللهم صلّ على محمد"
  ]

# =============================================================================
# 3. AUTHENTIC ISLAMIC HERITAGE PALETTES (4 CURATED THEMES)
# =============================================================================
paletteFor(theme: String) -> Map:
  if theme == "night" or theme == "qadr":
    return map:
      "name": "ليلة القدر"
      "banner": "assets/banner_qadr.jpg"
      "bg": "#060D1A"
      "surface": "#0E1B2E"
      "surfaceAlt": "#15263F"
      "border": "#223A5C"
      "text": "#F8FAFC"
      "sub": "#94A3B8"
      "accent": "#14B8A6"
      "accentDeep": "#0D9488"
      "accentSoft": "#0E2E36"
      "gold": "#F59E0B"
      "goldLight": "#FDE68A"
      "goldSoft": "#2D210B"
      "heroA": "#061A2C"
      "heroB": "#0D3A45"
      "heroC": "#115E59"
      "ornament": "#FBBF24"
      "ok": "#34D399"
      "okBg": "#082C22"
      "warn": "#FBBF24"
      "warnBg": "#2B1F0A"
      "danger": "#FB7185"
      "dangerBg": "#2D1119"
      "isDark": true
  if theme == "sky" or theme == "dome":
    return map:
      "name": "قبة الصخرة"
      "banner": "assets/banner_dome.jpg"
      "bg": "#F2F6FB"
      "surface": "#FFFFFF"
      "surfaceAlt": "#EBF2FA"
      "border": "#CFE0F2"
      "text": "#0C1E33"
      "sub": "#4E6A85"
      "accent": "#0E5A8A"
      "accentDeep": "#083D61"
      "accentSoft": "#E0F2FE"
      "gold": "#C98A1C"
      "goldLight": "#FDE68A"
      "goldSoft": "#FEF3C7"
      "heroA": "#0A2B4C"
      "heroB": "#0E4C75"
      "heroC": "#166996"
      "ornament": "#F5B841"
      "ok": "#059669"
      "okBg": "#ECFDF5"
      "warn": "#B45309"
      "warnBg": "#FFFBEB"
      "danger": "#DC2626"
      "dangerBg": "#FEF2F2"
      "isDark": false
  if theme == "sand" or theme == "andalus":
    return map:
      "name": "الرقّ الأندلسي"
      "banner": "assets/banner_andalus.jpg"
      "bg": "#FAF6EE"
      "surface": "#FFFDF9"
      "surfaceAlt": "#F4ECDC"
      "border": "#E5D3B3"
      "text": "#2A1E10"
      "sub": "#755E42"
      "accent": "#8F5110"
      "accentDeep": "#6B3B09"
      "accentSoft": "#FCEFD4"
      "gold": "#B9750A"
      "goldLight": "#FDE68A"
      "goldSoft": "#FEF3C7"
      "heroA": "#4B2B0D"
      "heroB": "#6E3F13"
      "heroC": "#96581A"
      "ornament": "#F6C453"
      "ok": "#047857"
      "okBg": "#ECFDF5"
      "warn": "#B45309"
      "warnBg": "#FFFBEB"
      "danger": "#DC2626"
      "dangerBg": "#FEF2F2"
      "isDark": false
  return map:
    "name": "الزمرد المكي"
    "banner": "assets/banner_emerald.jpg"
    "bg": "#F2F7F3"
    "surface": "#FFFFFF"
    "surfaceAlt": "#E9F3EE"
    "border": "#CDE2D7"
    "text": "#0B221A"
    "sub": "#47675C"
    "accent": "#047857"
    "accentDeep": "#065F46"
    "accentSoft": "#DCF4E9"
    "gold": "#C7830E"
    "goldLight": "#FDE68A"
    "goldSoft": "#FEF3C7"
    "heroA": "#043324"
    "heroB": "#06553E"
    "heroC": "#0C7D68"
    "ornament": "#F5C451"
    "ok": "#059669"
    "okBg": "#ECFDF5"
    "warn": "#B45309"
    "warnBg": "#FFFBEB"
    "danger": "#DC2626"
    "dangerBg": "#FEF2F2"
    "isDark": false

# =============================================================================
# 4. STATE INITIALIZATION, PERSISTENCE, SENSORS & LOCATION-KEYED 7-DAY SCHEDULER
# =============================================================================
ensureState(st: Map) -> void:
  if st["inited"] == true:
    return
  st["inited"] = true
  st["loadedPrefs"] = false
  st["showOnboarding"] = true
  st["onboardStep"] = 0
  st["tab"] = 0
  st["dayOffset"] = 0
  st["cityId"] = "jerusalem"
  st["cityName"] = "القدس الشريف"
  st["countryName"] = "فلسطين"
  st["lat"] = 31.7683
  st["lng"] = 35.2137
  st["tz"] = 2.0
  st["gpsDetected"] = false
  st["method"] = "palestine"
  st["hanafi"] = false
  st["use12h"] = true
  st["dst"] = false
  st["adjMin"] = 0
  st["hijriOffset"] = 0
  st["theme"] = "emerald"
  st["clockStyle"] = "digital"
  st["tabTransition"] = "slide"
  st["alertsMaster"] = true
  st["alertFajr"] = true
  st["alertSunrise"] = false
  st["alertDhuhr"] = true
  st["alertAsr"] = true
  st["alertMaghrib"] = true
  st["alertIsha"] = true
  st["preReminder"] = true
  st["leadMin"] = 10
  st["alertMode"] = "adhan"
  st["adhanVoice"] = "imadi"
  st["locPermGranted"] = false
  st["notifPermGranted"] = false
  st["alarmsPermGranted"] = false
  st["sensorsPermGranted"] = false
  st["batteryUnrestricted"] = true
  st["waitingBatteryCheck"] = false
  st["autoScheduledOnce"] = false
  st["lastScheduledDay"] = ""
  st["scheduledCityKey"] = ""
  st["schedVer"] = ""
  st["scheduledCount"] = 0
  st["scheduledDays"] = 7
  st["adhanPlaying"] = false
  st["hasCompass"] = false
  st["hasCompassReading"] = false
  st["compassHeading"] = 0.0
  st["compassAccuracy"] = 0
  st["manualHeading"] = 0.0
  st["wasAligned"] = false
  st["adhkarCat"] = "morning"
  st["adhkarDone"] = mkMap([])
  st["tasbihIdx"] = 0
  st["tasbihCount"] = 0
  st["tasbihTarget"] = 33
  st["tasbihTotal"] = 0
  st["wisdomIdx"] = 0
  st["latInput"] = "31.7683"
  st["lngInput"] = "35.2137"
  st["tzInput"] = "2.0"
  st["locMode"] = "auto"
  st["cityQuery"] = ""
  st["showCustomCoords"] = false
  st["openCombo"] = ""
  st["timesView"] = "daily"
  st["calType"] = "hijri"
  st["calCityId"] = ""
  st["calCitySearch"] = ""
  st["calCombo"] = ""
  st["calGregYear"] = 0
  st["calGregMonth"] = 0
  st["calHijriYear"] = 0
  st["calHijriMonth"] = 0
  st["tickSeq"] = 0
  st["toast"] = ""
  st["toastTone"] = "info"

resolveCalendarCity(st: Map) -> Map:
  cid = "{st['calCityId'] ?? ''}"
  if cid.isNotEmpty:
    c = findCity(cid)
    return mkMap([
      "id", "{c['id']}",
      "name", "{c['name']}",
      "country", "{c['country']}",
      "lat", (c["lat"] as num).toDouble(),
      "lng", (c["lng"] as num).toDouble(),
      "tz", (c["tz"] as num).toDouble(),
      "method", "{c['method']}",
      "isOwn", false
    ])
  return mkMap([
    "id", "{st['cityId']}",
    "name", "{st['cityName']}",
    "country", "{st['countryName']}",
    "lat", (st["lat"] as num).toDouble(),
    "lng", (st["lng"] as num).toDouble(),
    "tz", (st["tz"] as num).toDouble(),
    "method", "{st['method']}",
    "isOwn", true
  ])

ensureCalendarMonthInit(st: Map, now: DateTime) -> void:
  tzEff = (st["tz"] as num).toDouble() + (if st["dst"] == true: 1.0 else: 0.0)
  cityNow = DateTime.fromMillisecondsSinceEpoch(now.millisecondsSinceEpoch + (tzEff * 3600000.0).round(), isUtc: true)
  hijriOff = (st["hijriOffset"] as num).toInt()
  hNow = gregToHijri(cityNow.year, cityNow.month, cityNow.day, hijriOff)
  if (st["calGregYear"] as num).toInt() <= 0:
    st["calGregYear"] = cityNow.year
  if (st["calGregMonth"] as num).toInt() <= 0:
    st["calGregMonth"] = cityNow.month
  if (st["calHijriYear"] as num).toInt() <= 0:
    st["calHijriYear"] = (hNow["y"] as num).toInt()
  if (st["calHijriMonth"] as num).toInt() <= 0:
    st["calHijriMonth"] = (hNow["m"] as num).toInt()

buildMonthlyCalendarData(st: Map, now: DateTime) -> Map:
  ensureCalendarMonthInit(st, now)
  calCity = resolveCalendarCity(st)
  calType = "{st['calType']}"
  hijriOff = (st["hijriOffset"] as num).toInt()
  dstAdd = if st["dst"] == true: 1.0 else: 0.0
  tzEff = (calCity["tz"] as num).toDouble() + dstAdd
  lat = (calCity["lat"] as num).toDouble()
  lng = (calCity["lng"] as num).toDouble()
  method = "{calCity['method']}"
  hanafi = st["hanafi"] == true
  adjMin = (st["adjMin"] as num).toDouble()

  cityNow = DateTime.fromMillisecondsSinceEpoch(now.millisecondsSinceEpoch + (tzEff * 3600000.0).round(), isUtc: true)
  todayY = cityNow.year
  todayM = cityNow.month
  todayD = cityNow.day

  var entries = []
  var title = ""
  var badge = ""
  var rangeLine = ""

  if calType == "greg":
    gy = (st["calGregYear"] as num).toInt()
    gm = (st["calGregMonth"] as num).toInt()
    nDays = daysInGregMonth(gy, gm)
    baseMs = DateTime.utc(gy, gm, 1).millisecondsSinceEpoch
    var d = 0
    while d < nDays:
      dt = DateTime.fromMillisecondsSinceEpoch(baseMs + d * 86400000, isUtc: true)
      hInfo = gregToHijri(dt.year, dt.month, dt.day, hijriOff)
      t = computePrayerHours(dt.year, dt.month, dt.day, lat, lng, tzEff, method, hanafi, adjMin)
      item = map:
        "wd": dt.weekday
        "wdName": weekdayAr(dt.weekday)
        "wdShort": weekdayShortAr(dt.weekday)
        "gY": dt.year
        "gM": dt.month
        "gD": dt.day
        "gMonthName": gregMonthAr(dt.month)
        "hY": (hInfo["y"] as num).toInt()
        "hM": (hInfo["m"] as num).toInt()
        "hD": (hInfo["d"] as num).toInt()
        "hMonthName": "{hInfo['name']}"
        "isFriday": dt.weekday == 5
        "isToday": dt.year == todayY and dt.month == todayM and dt.day == todayD
        "fajr": (t["fajr"] as num).toDouble()
        "sunrise": (t["sunrise"] as num).toDouble()
        "dhuhr": (t["dhuhr"] as num).toDouble()
        "asr": (t["asr"] as num).toDouble()
        "maghrib": (t["maghrib"] as num).toDouble()
        "isha": (t["isha"] as num).toDouble()
      entries.add(item)
      d += 1
    mAr = gregMonthAr(gm)
    title = "{mAr} {gy} م"
    badge = "رزنامة {mAr} {gy} م"
    if entries.length > 0:
      firstE = entries[0]
      lastE = entries[entries.length - 1]
      if "{firstE['hMonthName']}" == "{lastE['hMonthName']}":
        rangeLine = "{firstE['hD']} – {lastE['hD']} {lastE['hMonthName']} {lastE['hY']} هـ"
      else:
        rangeLine = "{firstE['hD']} {firstE['hMonthName']} – {lastE['hD']} {lastE['hMonthName']} {lastE['hY']} هـ"
  else:
    hy = (st["calHijriYear"] as num).toInt()
    hm = (st["calHijriMonth"] as num).toInt()
    jdn0 = hijriToJdn(hy, hm, 1) - hijriOff
    gApprox = jdnToGreg(jdn0)
    approxMs = DateTime.utc((gApprox["y"] as num).toInt(), (gApprox["m"] as num).toInt(), (gApprox["d"] as num).toInt()).millisecondsSinceEpoch
    var startMs = approxMs
    var off = -4
    var foundStart = false
    while off <= 4 and not foundStart:
      cand = DateTime.fromMillisecondsSinceEpoch(approxMs + off * 86400000, isUtc: true)
      ch = gregToHijri(cand.year, cand.month, cand.day, hijriOff)
      if (ch["y"] as num).toInt() == hy and (ch["m"] as num).toInt() == hm and (ch["d"] as num).toInt() == 1:
        startMs = cand.millisecondsSinceEpoch
        foundStart = true
      off += 1
    var step = 0
    while step < 31:
      dt = DateTime.fromMillisecondsSinceEpoch(startMs + step * 86400000, isUtc: true)
      hInfo = gregToHijri(dt.year, dt.month, dt.day, hijriOff)
      if step > 0 and (hInfo["m"] as num).toInt() != hm:
        step = 99
      else:
        t = computePrayerHours(dt.year, dt.month, dt.day, lat, lng, tzEff, method, hanafi, adjMin)
        item = map:
          "wd": dt.weekday
          "wdName": weekdayAr(dt.weekday)
          "wdShort": weekdayShortAr(dt.weekday)
          "gY": dt.year
          "gM": dt.month
          "gD": dt.day
          "gMonthName": gregMonthAr(dt.month)
          "hY": (hInfo["y"] as num).toInt()
          "hM": (hInfo["m"] as num).toInt()
          "hD": (hInfo["d"] as num).toInt()
          "hMonthName": "{hInfo['name']}"
          "isFriday": dt.weekday == 5
          "isToday": dt.year == todayY and dt.month == todayM and dt.day == todayD
          "fajr": (t["fajr"] as num).toDouble()
          "sunrise": (t["sunrise"] as num).toDouble()
          "dhuhr": (t["dhuhr"] as num).toDouble()
          "asr": (t["asr"] as num).toDouble()
          "maghrib": (t["maghrib"] as num).toDouble()
          "isha": (t["isha"] as num).toDouble()
        entries.add(item)
        step += 1
    hmAr = hijriMonthNameAr(hm)
    title = "{hmAr} {hy} هـ"
    badge = "رزنامة شهر {hmAr} {hy} هـ"
    if entries.length > 0:
      firstE = entries[0]
      lastE = entries[entries.length - 1]
      if "{firstE['gMonthName']}" == "{lastE['gMonthName']}":
        rangeLine = "{firstE['gD']} – {lastE['gD']} {lastE['gMonthName']} {lastE['gY']} م"
      else:
        rangeLine = "{firstE['gD']} {firstE['gMonthName']} – {lastE['gD']} {lastE['gMonthName']} {lastE['gY']} م"

  cName = "{calCity['name']}"
  cCountry = "{calCity['country']}"
  locLabel = if cCountry.isNotEmpty: "{cName} · {cCountry}" else: cName
  mMeta = methodMeta(method)
  resMap = map:
    "entries": entries
    "title": title
    "badge": badge
    "rangeLine": rangeLine
    "city": calCity
    "locLabel": locLabel
    "methodName": "{mMeta['name']}"
    "calType": calType
  return resMap

buildScheduleKey(st: Map) -> String:
  latS = (st["lat"] as num).toDouble().toStringAsFixed(4)
  lngS = (st["lng"] as num).toDouble().toStringAsFixed(4)
  tzS = (st["tz"] as num).toDouble().toStringAsFixed(2)
  fBit = if st["alertFajr"] == true: "1" else: "0"
  sBit = if st["alertSunrise"] == true: "1" else: "0"
  dBit = if st["alertDhuhr"] == true: "1" else: "0"
  aBit = if st["alertAsr"] == true: "1" else: "0"
  mBit = if st["alertMaghrib"] == true: "1" else: "0"
  iBit = if st["alertIsha"] == true: "1" else: "0"
  return "{st['cityName']}|{latS}|{lngS}|{tzS}|{st['dst']}|{st['method']}|{st['hanafi']}|{st['adjMin']}|{st['alertMode']}|{st['adhanVoice']}|{st['preReminder']}|{st['leadMin']}|{fBit}{sBit}{dBit}{aBit}{mBit}{iBit}"

savePrefs(st: Map) async -> void:
  await prefs.setBool("pt_onboarded", st["showOnboarding"] != true)
  await prefs.setString("pt_cityId", "{st['cityId']}")
  await prefs.setString("pt_cityName", "{st['cityName']}")
  await prefs.setString("pt_countryName", "{st['countryName']}")
  await prefs.setString("pt_lat", "{st['lat']}")
  await prefs.setString("pt_lng", "{st['lng']}")
  await prefs.setString("pt_tz", "{st['tz']}")
  await prefs.setBool("pt_gpsDetected", st["gpsDetected"] == true)
  await prefs.setString("pt_locMode", "{st['locMode']}")
  await prefs.setString("pt_method", "{st['method']}")
  await prefs.setBool("pt_hanafi", st["hanafi"] == true)
  await prefs.setBool("pt_use12h", st["use12h"] == true)
  await prefs.setBool("pt_dst", st["dst"] == true)
  await prefs.setInt("pt_adjMin", (st["adjMin"] as num).toInt())
  await prefs.setInt("pt_hijriOffset", (st["hijriOffset"] as num).toInt())
  await prefs.setString("pt_theme", "{st['theme']}")
  await prefs.setString("pt_clockStyle", "{st['clockStyle']}")
  await prefs.setString("pt_tabTransition", "{st['tabTransition']}")
  await prefs.setBool("pt_alertsMaster", st["alertsMaster"] == true)
  await prefs.setBool("pt_alertFajr", st["alertFajr"] == true)
  await prefs.setBool("pt_alertSunrise", st["alertSunrise"] == true)
  await prefs.setBool("pt_alertDhuhr", st["alertDhuhr"] == true)
  await prefs.setBool("pt_alertAsr", st["alertAsr"] == true)
  await prefs.setBool("pt_alertMaghrib", st["alertMaghrib"] == true)
  await prefs.setBool("pt_alertIsha", st["alertIsha"] == true)
  await prefs.setBool("pt_preReminder", st["preReminder"] == true)
  await prefs.setInt("pt_leadMin", (st["leadMin"] as num).toInt())
  await prefs.setString("pt_alertMode", "{st['alertMode']}")
  await prefs.setString("pt_adhanVoice", "{st['adhanVoice']}")
  await prefs.setString("pt_lastScheduledDay", "{st['lastScheduledDay']}")
  await prefs.setString("pt_scheduledCityKey", "{st['scheduledCityKey']}")
  await prefs.setString("pt_schedVer", "{st['schedVer']}")
  await prefs.setInt("pt_scheduledCount", (st["scheduledCount"] as num).toInt())
  await prefs.setInt("pt_tasbihTotal", (st["tasbihTotal"] as num).toInt())
  await prefs.setInt("pt_tasbihTarget", (st["tasbihTarget"] as num).toInt())
  await rt.refreshHomeWidgets()

loadPrefsIfNeeded(st: Map) async -> void:
  if st["loadedPrefs"] == true:
    return
  st["loadedPrefs"] = true
  bOnb = await prefs.getBool("pt_onboarded")
  if bOnb != null:
    st["showOnboarding"] = bOnb != true
  sCityId = await prefs.getString("pt_cityId")
  if sCityId != null:
    st["cityId"] = "{sCityId}"
  sCityName = await prefs.getString("pt_cityName")
  if sCityName != null:
    st["cityName"] = "{sCityName}"
  sCountry = await prefs.getString("pt_countryName")
  if sCountry != null:
    st["countryName"] = "{sCountry}"
  sLat = await prefs.getString("pt_lat")
  if sLat != null:
    dLat = double.tryParse("{sLat}")
    if dLat != null:
      st["lat"] = dLat
      st["latInput"] = "{dLat}"
  sLng = await prefs.getString("pt_lng")
  if sLng != null:
    dLng = double.tryParse("{sLng}")
    if dLng != null:
      st["lng"] = dLng
      st["lngInput"] = "{dLng}"
  sTz = await prefs.getString("pt_tz")
  if sTz != null:
    dTz = double.tryParse("{sTz}")
    if dTz != null:
      st["tz"] = dTz
      st["tzInput"] = "{dTz}"
  bGps = await prefs.getBool("pt_gpsDetected")
  if bGps != null:
    st["gpsDetected"] = bGps == true
  sLocMode = await prefs.getString("pt_locMode")
  if sLocMode != null:
    st["locMode"] = "{sLocMode}"
  else:
    st["locMode"] = if st["gpsDetected"] == true: "auto" else: "manual"
  sMethod = await prefs.getString("pt_method")
  if sMethod != null:
    st["method"] = "{sMethod}"
  # Auto-heal legacy GPS saves and one-time upgrade for Palestine/Jordan official methods
  nearInfo = nearestCityInfo((st["lat"] as num).toDouble(), (st["lng"] as num).toDouble())
  nearCity = nearInfo["city"] as Map
  nearDist = (nearInfo["dist2"] as num).toDouble()
  if "{st['countryName']}" == "موقع GPS":
    st["countryName"] = if nearDist < 4.0: "{nearCity['country']}" else: ""
    if nearDist < 4.0 and "{st['method']}" == "umm_al_qura" and "{nearCity['method']}" != "umm_al_qura":
      st["method"] = "{nearCity['method']}"
    await savePrefs(st)
  bPalMig = await prefs.getBool("pt_pal_v55_done")
  if bPalMig != true:
    await prefs.setBool("pt_pal_v55_done", true)
    if "{st['method']}" == "levant" and nearDist < 4.0 and ("{nearCity['method']}" == "palestine" or "{nearCity['method']}" == "jordan"):
      st["method"] = "{nearCity['method']}"
      await savePrefs(st)
  bHan = await prefs.getBool("pt_hanafi")
  if bHan != null:
    st["hanafi"] = bHan == true
  b12 = await prefs.getBool("pt_use12h")
  if b12 != null:
    st["use12h"] = b12 == true
  bDst = await prefs.getBool("pt_dst")
  if bDst != null:
    st["dst"] = bDst == true
  iAdj = await prefs.getInt("pt_adjMin")
  if iAdj != null:
    st["adjMin"] = iAdj
  iHij = await prefs.getInt("pt_hijriOffset")
  if iHij != null:
    st["hijriOffset"] = iHij
  sTheme = await prefs.getString("pt_theme")
  if sTheme != null:
    st["theme"] = "{sTheme}"
  sClock = await prefs.getString("pt_clockStyle")
  if sClock != null:
    st["clockStyle"] = "{sClock}"
  sTrans = await prefs.getString("pt_tabTransition")
  if sTrans != null:
    st["tabTransition"] = "{sTrans}"
  bMas = await prefs.getBool("pt_alertsMaster")
  if bMas != null:
    st["alertsMaster"] = bMas == true
  bF = await prefs.getBool("pt_alertFajr")
  if bF != null:
    st["alertFajr"] = bF == true
  bSr = await prefs.getBool("pt_alertSunrise")
  if bSr != null:
    st["alertSunrise"] = bSr == true
  bDh = await prefs.getBool("pt_alertDhuhr")
  if bDh != null:
    st["alertDhuhr"] = bDh == true
  bAs = await prefs.getBool("pt_alertAsr")
  if bAs != null:
    st["alertAsr"] = bAs == true
  bMg = await prefs.getBool("pt_alertMaghrib")
  if bMg != null:
    st["alertMaghrib"] = bMg == true
  bIs = await prefs.getBool("pt_alertIsha")
  if bIs != null:
    st["alertIsha"] = bIs == true
  iLead = await prefs.getInt("pt_leadMin")
  if iLead != null:
    st["leadMin"] = iLead
  bPre = await prefs.getBool("pt_preReminder")
  if bPre != null:
    st["preReminder"] = bPre == true
  sMode = await prefs.getString("pt_alertMode")
  if sMode != null:
    mStr = "{sMode}"
    st["alertMode"] = if mStr == "adhan_short": "takbir" else: mStr
  sVoice = await prefs.getString("pt_adhanVoice")
  if sVoice != null:
    st["adhanVoice"] = "{sVoice}"
  sDay = await prefs.getString("pt_lastScheduledDay")
  if sDay != null:
    st["lastScheduledDay"] = "{sDay}"
  sKey = await prefs.getString("pt_scheduledCityKey")
  if sKey != null:
    st["scheduledCityKey"] = "{sKey}"
  sVer = await prefs.getString("pt_schedVer")
  if sVer != null:
    st["schedVer"] = "{sVer}"
  iCnt = await prefs.getInt("pt_scheduledCount")
  if iCnt != null:
    st["scheduledCount"] = iCnt
  iTas = await prefs.getInt("pt_tasbihTotal")
  if iTas != null:
    st["tasbihTotal"] = iTas
  iTarg = await prefs.getInt("pt_tasbihTarget")
  if iTarg != null:
    st["tasbihTarget"] = iTarg

refreshPerms(st: Map) async -> void:
  pLoc = await permHandler.status("location.foreground")
  pNot = await permHandler.status("notifications")
  pAlm = await permHandler.status("alarms")
  pSen = await permHandler.status("sensors")
  bOpt = await rt.batteryOptimizationStatus()
  st["locPermGranted"] = pLoc["granted"] == true
  st["notifPermGranted"] = pNot["granted"] == true
  st["alarmsPermGranted"] = pAlm["granted"] == true
  st["sensorsPermGranted"] = pSen["granted"] == true
  st["batteryUnrestricted"] = bOpt["unrestricted"] == true
  if st["alarmsPermGranted"] == true:
    lst = await rt.listAlarms()
    if lst["ok"] == true:
      cnt = (lst["count"] as num?)?.toInt() ?? ((lst["alarms"] as List?)?.length ?? 0)
      if cnt > 0:
        st["scheduledCount"] = cnt

pollCompassIfPermitted(st: Map) async -> void:
  if st["sensorsPermGranted"] != true:
    return
  hw = await rt.hardwareStatus("sensors")
  if hw["ok"] == true:
    st["hasCompass"] = hw["hasCompass"] == true
    st["hasCompassReading"] = hw["hasCompassReading"] == true
    if hw["hasCompassReading"] == true:
      hdg = (hw["heading"] as num).toDouble()
      st["compassHeading"] = hdg
      st["compassAccuracy"] = (hw["compassAccuracy"] as num?)?.toInt() ?? 2
      qDeg = computeQiblaDeg((st["lat"] as num).toDouble(), (st["lng"] as num).toDouble())
      nowAligned = signedAngleDiff(qDeg, hdg).abs() <= 7.0
      if nowAligned and st["wasAligned"] != true:
        await rt.haptic("selection")
      st["wasAligned"] = nowAligned

ensureAlarmsPermission(st: Map, reason: String) async -> bool:
  chk = await permHandler.status("alarms")
  if chk["granted"] == true:
    st["alarmsPermGranted"] = true
    return true
  req = await permHandler.request("alarms", reason)
  await refreshPerms(st)
  if req["granted"] == true:
    return true
  st["toast"] = "يرجى قبول صلاحية «المنبّهات والأذان» في النافذة التي ظهرت، ثم أعد المحاولة."
  st["toastTone"] = "info"
  return false

ensureNotificationsPermission(st: Map, reason: String) async -> bool:
  chk = await permHandler.status("notifications")
  if chk["granted"] == true:
    st["notifPermGranted"] = true
    return true
  req = await permHandler.request("notifications", reason)
  await refreshPerms(st)
  if req["granted"] == true:
    return true
  st["toast"] = "يرجى قبول صلاحية «الإشعارات» في النافذة التي ظهرت لتصلك تنبيهات الصلاة."
  st["toastTone"] = "info"
  return false

isPrayerAlertEnabled(st: Map, key: String) -> bool:
  if st["alertsMaster"] != true:
    return false
  if key == "fajr":
    return st["alertFajr"] == true
  if key == "sunrise":
    return st["alertSunrise"] == true
  if key == "dhuhr":
    return st["alertDhuhr"] == true
  if key == "asr":
    return st["alertAsr"] == true
  if key == "maghrib":
    return st["alertMaghrib"] == true
  if key == "isha":
    return st["alertIsha"] == true
  return false

prayerNameAr(key: String) -> String:
  if key == "fajr":
    return "الفجر"
  if key == "sunrise":
    return "الشروق"
  if key == "dhuhr":
    return "الظهر"
  if key == "asr":
    return "العصر"
  if key == "maghrib":
    return "المغرب"
  return "العشاء"

voiceNameAr(voice: String) -> String:
  if voice == "hamathani":
    return "ماجد الهمذاني"
  return "أحمد العمادي"

alertModeNameAr(mode: String) -> String:
  if mode == "takbir" or mode == "adhan_short":
    return "تكبير (الله أكبر)"
  if mode == "silent":
    return "تنبيه صامت بدون صوت"
  if mode == "pre_only":
    return "تذكير مسبق فقط"
  return "أذان كامل بصوت نقي"

soundFileForState(st: Map, overrideVariant: String) -> String:
  mode = "{st['alertMode']}"
  voice = "{st['adhanVoice']}"
  fullFile = if voice == "hamathani": "assets/adhan_hamathani.mp3" else: "assets/adhan_imadi.mp3"
  if overrideVariant == "takbir":
    return "assets/adhan_takbir.mp3"
  if overrideVariant == "full":
    return fullFile
  if mode == "takbir" or mode == "adhan_short":
    return "assets/adhan_takbir.mp3"
  if mode == "silent" or mode == "pre_only":
    return ""
  return fullFile

buildPrayerNotifActions() -> List:
  a1 = map:
    "id": "snooze_5m"
    "label": "تأجيل 5 دقائق"
    "action": "snooze_5m"
  a2 = map:
    "id": "open_times"
    "label": "عرض المواقيت"
    "action": "open_times"
  return [a1, a2]

# Exact UTC epoch timestamp for a prayer local hour on (year, month, day) in city timezone tzEff
prayerUtcEpochMs(year: int, month: int, day: int, localHour: double, tzEff: double) -> int:
  utcMidnight = DateTime.utc(year, month, day).millisecondsSinceEpoch
  return utcMidnight + ((localHour - tzEff) * 3600000.0).round()

# 7-Day Rolling Exact Astronomical Scheduler — UTC-exact, location-keyed, with 30-min pre-Adhan live countdown & 30-min post-Adhan live elapsed notifications!
scheduleRollingWeekAlarms(st: Map, requestIfMissing: bool, forceRebuild: bool) async -> int:
  chk = await permHandler.status("alarms")
  if chk["granted"] != true:
    st["alarmsPermGranted"] = false
    if requestIfMissing:
      ok = await ensureAlarmsPermission(
        st,
        "يحتاج التطبيق صلاحية المنبّهات لجدولة أسبوع كامل من مواقيت الأذان الدقيقة تلقائياً في الخلفية."
      )
      if not ok:
        return -1
    else:
      return 0
  else:
    st["alarmsPermGranted"] = true

  now = DateTime.now()
  nowMs = now.millisecondsSinceEpoch
  tzEff = (st["tz"] as num).toDouble() + (if st["dst"] == true: 1.0 else: 0.0)
  cityNow = DateTime.fromMillisecondsSinceEpoch(nowMs + (tzEff * 3600000.0).round(), isUtc: true)
  todayStamp = "{cityNow.year}-{cityNow.month}-{cityNow.day}"
  curCityKey = buildScheduleKey(st)

  if (not forceRebuild) and st["alertsMaster"] == true:
    lst = await rt.listAlarms()
    realCnt = (lst["count"] as num?)?.toInt() ?? 0
    sameDay = "{st['lastScheduledDay']}" == todayStamp
    sameKey = "{st['scheduledCityKey']}" == curCityKey
    sameVer = "{st['schedVer']}" == "v6"
    if realCnt >= 5 and sameDay and sameKey and sameVer:
      st["scheduledCount"] = realCnt
      st["autoScheduledOnce"] = true
      return realCnt

  # Always purge ALL old alarms from Android OS (and bump alarmGen) before writing the active location's 7-day schedule!
  await rt.cancelAllAlarms()

  if st["alertsMaster"] != true:
    st["scheduledCount"] = 0
    st["lastScheduledDay"] = ""
    st["scheduledCityKey"] = ""
    st["schedVer"] = "v6"
    await savePrefs(st)
    return 0

  lat = (st["lat"] as num).toDouble()
  lng = (st["lng"] as num).toDouble()
  method = "{st['method']}"
  hanafi = st["hanafi"] == true
  adjMin = (st["adjMin"] as num).toDouble()
  use12h = st["use12h"] == true
  leadMin = (st["leadMin"] as num).toInt()
  usePre = st["preReminder"] == true and leadMin > 0
  mode = "{st['alertMode']}"
  adhanFile = soundFileForState(st, "")
  stopTxt = if mode == "takbir": "إيقاف التكبير" else: "إيقاف الأذان"
  pKeys = ["fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha"]
  adhanOrder = ["fajr", "dhuhr", "asr", "maghrib", "isha"]
  halfHourMs = 1800000

  var count = 0
  var liveNowPosted = false
  for dayIdx in 0..<7:
    dDate = DateTime.fromMillisecondsSinceEpoch(cityNow.millisecondsSinceEpoch + dayIdx * 86400000, isUtc: true)
    times = computePrayerHours(dDate.year, dDate.month, dDate.day, lat, lng, tzEff, method, hanafi, adjMin)
    nextDate = DateTime.fromMillisecondsSinceEpoch(cityNow.millisecondsSinceEpoch + (dayIdx + 1) * 86400000, isUtc: true)
    nextTimes = computePrayerHours(nextDate.year, nextDate.month, nextDate.day, lat, lng, tzEff, method, hanafi, adjMin)
    isLastDay = dayIdx == 6
    for k in pKeys:
      if not isPrayerAlertEnabled(st, k):
        continue
      pHour = (times[k] as num).toDouble()
      pUtcMs = prayerUtcEpochMs(dDate.year, dDate.month, dDate.day, pHour, tzEff)
      pTitle = prayerNameAr(k)
      pTimeStr = formatPrayerHour(pHour, use12h)

      # Next prayer metadata for post-Adhan live elapsed notification
      var nextName = "الفجر"
      var nextTimeStr = formatPrayerHour((nextTimes["fajr"] as num).toDouble(), use12h)
      if k == "fajr":
        nextName = "الظهر"
        nextTimeStr = formatPrayerHour((times["dhuhr"] as num).toDouble(), use12h)
      else if k == "dhuhr":
        nextName = "العصر"
        nextTimeStr = formatPrayerHour((times["asr"] as num).toDouble(), use12h)
      else if k == "asr":
        nextName = "المغرب"
        nextTimeStr = formatPrayerHour((times["maghrib"] as num).toDouble(), use12h)
      else if k == "maghrib":
        nextName = "العشاء"
        nextTimeStr = formatPrayerHour((times["isha"] as num).toDouble(), use12h)

      isAdhanPrayer = k != "sunrise"

      if mode != "pre_only":
        delta = ((pUtcMs - nowMs) / 1000.0).round()
        if delta > 5:
          pay = map:
            "prayer": k
            "name": pTitle
            "time": pTimeStr
            "city": "{st['cityName']}"
            "kind": "adhan"
            "persistent": true
            "repeatDaily": isLastDay
            "title": "حان الآن موعد صلاة {pTitle} — {st['cityName']}"
            "body": "الله أكبر — موعد صلاة {pTitle} الساعة {pTimeStr}"
            "soundFile": if isAdhanPrayer: adhanFile else: ""
            "stopLabel": stopTxt
            "afterTitle": if isAdhanPrayer: "مضى على أذان {pTitle} — {st['cityName']}" else: ""
            "afterBody": if isAdhanPrayer: "أذان {pTitle} ({pTimeStr}) · الصلاة القادمة: {nextName} ({nextTimeStr})" else: ""
            "afterSubText": if isAdhanPrayer: "أذان {pTitle} السابق" else: ""
            "afterTimeoutMs": if isAdhanPrayer: halfHourMs else: 0
          res = await rt.scheduleAlarm("p_d{dayIdx}_{k}", delta, "fire_prayer_alert", pay)
          if res["ok"] == true:
            count += 1

      # 30-minute Pre-Adhan dynamic live countdown notification (next 3 days, 5 daily prayers)
      if isAdhanPrayer and dayIdx < 3:
        live30Delta = ((pUtcMs - halfHourMs - nowMs) / 1000.0).round()
        if live30Delta > 5:
          payLive30 = map:
            "prayer": k
            "name": pTitle
            "time": pTimeStr
            "city": "{st['cityName']}"
            "kind": "live_pre30"
            "persistent": true
            "liveChronometer": true
            "chronometerCountDown": true
            "chronometerBaseEpochMs": pUtcMs
            "timeoutMs": halfHourMs
            "subText": "متبقي على صلاة {pTitle}"
            "title": "اقترب موعد صلاة {pTitle} — {st['cityName']}"
            "body": "أذان {pTitle} الساعة {pTimeStr} · استعد للصلاة"
            "soundFile": ""
          resL30 = await rt.scheduleAlarm("p_live30_d{dayIdx}_{k}", live30Delta, "fire_prayer_alert", payLive30)
          if resL30["ok"] == true:
            count += 1

        # If currently inside the 30-min pre-Adhan OR 30-min post-Adhan window today, activate live notification right away!
        if dayIdx == 0 and (not liveNowPosted):
          if nowMs >= pUtcMs - halfHourMs and nowMs < pUtcMs - 5000:
            remPreMs = pUtcMs - nowMs
            payNowPre = map:
              "kind": "live_now_pre"
              "persistent": true
              "liveChronometer": true
              "chronometerCountDown": true
              "chronometerBaseEpochMs": pUtcMs
              "timeoutMs": remPreMs
              "subText": "متبقي على صلاة {pTitle}"
              "title": "اقترب موعد صلاة {pTitle} — {st['cityName']}"
              "body": "أذان {pTitle} الساعة {pTimeStr} · استعد للصلاة"
              "soundFile": ""
            await rt.scheduleAlarm("p_live_now", 1, "fire_prayer_alert", payNowPre)
            liveNowPosted = true
          else if nowMs >= pUtcMs and nowMs < pUtcMs + halfHourMs - 5000:
            remPostMs = (pUtcMs + halfHourMs) - nowMs
            payNowPost = map:
              "kind": "live_now_post"
              "persistent": true
              "liveChronometer": true
              "chronometerCountDown": false
              "chronometerBaseEpochMs": pUtcMs
              "timeoutMs": remPostMs
              "subText": "أذان {pTitle} السابق"
              "title": "مضى على أذان {pTitle} — {st['cityName']}"
              "body": "أذان {pTitle} ({pTimeStr}) · الصلاة القادمة: {nextName} ({nextTimeStr})"
              "soundFile": ""
            await rt.scheduleAlarm("p_live_now", 1, "fire_prayer_alert", payNowPost)
            liveNowPosted = true

      if (usePre or mode == "pre_only") and leadMin > 0 and dayIdx < 3:
        preDelta = ((pUtcMs - leadMin * 60000 - nowMs) / 1000.0).round()
        if preDelta > 5:
          payPre = map:
            "prayer": k
            "name": pTitle
            "time": pTimeStr
            "city": "{st['cityName']}"
            "kind": "pre"
            "leadMin": leadMin
            "persistent": true
            "repeatDaily": false
            "title": "تذكير قبل صلاة {pTitle} بـ {leadMin} دقيقة"
            "body": "استعد لصلاة {pTitle} ({pTimeStr}) — {st['cityName']}"
            "soundFile": ""
            "stopLabel": "تمّ"
          resPre = await rt.scheduleAlarm("p_pre_d{dayIdx}_{k}", preDelta, "fire_prayer_alert", payPre)
          if resPre["ok"] == true:
            count += 1

  st["scheduledCount"] = count
  st["lastScheduledDay"] = todayStamp
  st["scheduledCityKey"] = curCityKey
  st["schedVer"] = "v6"
  st["autoScheduledOnce"] = true
  await savePrefs(st)
  return count

# =============================================================================
# 5. LIFECYCLE HOOK (AUTO-RECHECKS PERMS + BATTERY + SILENT 7-DAY AUTO-SCHEDULE)
# =============================================================================
onLifecycle(event: String, st: Map, payload: Map) async -> Map:
  ensureState(st)
  await loadPrefsIfNeeded(st)
  if event == "resume" or event == "resumed" or event == "start" or event == "started":
    wasBattOk = st["batteryUnrestricted"] == true
    wasAlarmsOk = st["alarmsPermGranted"] == true
    await refreshPerms(st)
    if st["waitingBatteryCheck"] == true:
      st["waitingBatteryCheck"] = false
      if st["batteryUnrestricted"] == true:
        st["toast"] = "تم التحقق: استثناء البطارية مفعّل بنجاح — سيعمل الأذان 24/7 بدون تأخير!"
        st["toastTone"] = "success"
      else:
        st["toast"] = "تم الفحص: ما زال التطبيق تحت تحسين البطارية — اضغط «استثناء البطارية» واختر السماح."
        st["toastTone"] = "info"
    else if (not wasBattOk) and st["batteryUnrestricted"] == true:
      st["toast"] = "تم تفعيل استثناء البطارية بنجاح!"
      st["toastTone"] = "success"
    if st["alarmsPermGranted"] == true and st["alertsMaster"] == true:
      cnt = await scheduleRollingWeekAlarms(st, false, false)
      if (not wasAlarmsOk) and cnt > 0:
        st["toast"] = "تم تفعيل المنبّهات وجدولة 7 أيام لموقع «{st['cityName']}» ({cnt} منبّه)!"
        st["toastTone"] = "success"
    await pollCompassIfPermitted(st)
  return st

# =============================================================================
# 6. INTERACTIVE ACTIONS HANDLER (HAPTICS + ONBOARDING + ALL FEATURES)
# =============================================================================
onAction(action: String, st: Map, payload: Map) async -> Map:
  ensureState(st)
  await loadPrefsIfNeeded(st)

  if action == "tick":
    st["tickSeq"] = (st["tickSeq"] as num).toInt() + 1
    seq = (st["tickSeq"] as num).toInt()
    curT = (st["tab"] as num).toInt()
    if st["autoScheduledOnce"] != true:
      await refreshPerms(st)
      if st["alarmsPermGranted"] == true and st["alertsMaster"] == true:
        await scheduleRollingWeekAlarms(st, false, false)
      else:
        st["autoScheduledOnce"] = true
    else if (curT == 1 and seq % 60 == 0) or (curT != 1 and seq % 8 == 0):
      await refreshPerms(st)
    if curT == 1 and st["showOnboarding"] != true:
      await pollCompassIfPermitted(st)
    return st

  if action == "pin_home_widget":
    await rt.haptic("selection")
    res = await rt.pinHomeWidget(mkMap(["theme", "{st['theme']}"]))
    if (res is Map) and (res as Map)["requested"] == true:
      st["toast"] = "أكّد إضافة ودجت مواقيت الصلاة على الشاشة الرئيسية ثم اضبط إعداداته."
      st["toastTone"] = "success"
    else:
      st["toast"] = "يمكنك إضافة الودجت بالضغط المطوّل على الشاشة الرئيسية ← الودجت ← مشغّل قدس."
      st["toastTone"] = "info"
    return st

  # --- Guided Setup Wizard (Onboarding) ---
  if action == "onb_next":
    await rt.haptic("selection")
    step = (st["onboardStep"] as num).toInt()
    if step < 3:
      st["onboardStep"] = step + 1
    else:
      st["showOnboarding"] = false
      st["onboardStep"] = 0
      await savePrefs(st)
      if st["alarmsPermGranted"] == true and st["alertsMaster"] == true:
        cnt = await scheduleRollingWeekAlarms(st, false, true)
        st["toast"] = "أهلاً بك! تم إعداد «{st['cityName']}» وجدولة 7 أيام ({cnt} منبّه) بنجاح."
      else:
        st["toast"] = "أهلاً بك في مواقيت الصلاة برو — تم حفظ إعدادات «{st['cityName']}»!"
      st["toastTone"] = "success"
    return st

  if action == "onb_prev":
    await rt.haptic("selection")
    step = (st["onboardStep"] as num).toInt()
    if step > 0:
      st["onboardStep"] = step - 1
    return st

  if action == "onb_finish" or action == "onb_skip":
    await rt.haptic("light")
    st["showOnboarding"] = false
    st["onboardStep"] = 0
    await savePrefs(st)
    if st["alarmsPermGranted"] == true and st["alertsMaster"] == true:
      await scheduleRollingWeekAlarms(st, false, true)
    st["toast"] = "تم حفظ إعداداتك لموقع «{st['cityName']}» — يمكنك إعادة الدليل من الإعدادات بأي وقت."
    st["toastTone"] = "success"
    return st

  if action == "reopen_onboarding":
    await rt.haptic("selection")
    st["showOnboarding"] = true
    st["onboardStep"] = 0
    await refreshPerms(st)
    return st

  # --- Tabs & Navigation ---
  if action == "set_tab":
    await rt.haptic("selection")
    st["tab"] = (payload["index"] as num).toInt()
    await refreshPerms(st)
    if (st["tab"] as num).toInt() == 1:
      if st["sensorsPermGranted"] != true:
        await permHandler.request("sensors", "يحتاج التطبيق صلاحية الحساسات لتشغيل بوصلة القبلة الحية بسلاسة.")
        await refreshPerms(st)
      await pollCompassIfPermitted(st)
    return st

  if action == "open_times" or action == "_notification_tap":
    st["showOnboarding"] = false
    st["tab"] = 0
    st["dayOffset"] = 0
    return st

  if action == "open_alerts":
    await rt.haptic("selection")
    st["tab"] = 2
    await refreshPerms(st)
    return st

  if action == "open_qibla":
    await rt.haptic("selection")
    st["tab"] = 1
    await refreshPerms(st)
    if st["sensorsPermGranted"] != true:
      await permHandler.request("sensors", "يحتاج التطبيق صلاحية الحساسات لتشغيل بوصلة القبلة الحية بسلاسة.")
      await refreshPerms(st)
    await pollCompassIfPermitted(st)
    return st

  # --- Clock Style & Tab Transition Style ---
  if action == "set_clock_style":
    await rt.haptic("selection")
    st["clockStyle"] = "{payload['value'] ?? payload['style']}"
    st["openCombo"] = ""
    await savePrefs(st)
    return st

  if action == "set_tab_transition":
    await rt.haptic("selection")
    st["tabTransition"] = "{payload['value'] ?? payload['preset']}"
    st["openCombo"] = ""
    await savePrefs(st)
    st["toast"] = "تم تحديث حركة الانتقال بين التبويبات!"
    st["toastTone"] = "success"
    return st

  if action == "day_prev":
    await rt.haptic("selection")
    cur = (st["dayOffset"] as num).toInt()
    if cur > -15:
      st["dayOffset"] = cur - 1
    return st

  if action == "day_next":
    await rt.haptic("selection")
    cur = (st["dayOffset"] as num).toInt()
    if cur < 30:
      st["dayOffset"] = cur + 1
    return st

  if action == "day_today":
    await rt.haptic("selection")
    st["dayOffset"] = 0
    return st

  if action == "next_wisdom":
    await rt.haptic("selection")
    wLen = dailyWisdomList().length
    st["wisdomIdx"] = ((st["wisdomIdx"] as num).toInt() + 1) % wLen
    return st

  if action == "enable_compass":
    req = await permHandler.request(
      "sensors",
      "يحتاج التطبيق صلاحية الحساسات لقراءة البوصلة المغناطيسية الحية وتوجيهك نحو القبلة بدقة."
    )
    await refreshPerms(st)
    await pollCompassIfPermitted(st)
    if req["granted"] == true:
      if st["hasCompass"] == true:
        st["toast"] = "البوصلة المغناطيسية الحية نشطة — أدر هاتفك بهدوء نحو القبلة."
      else:
        st["toast"] = "تم تفعيل الحساسات — يمكنك استخدام شريط التوجيه أدناه إن لم يتوفر مغناطيس."
      st["toastTone"] = "success"
    else:
      st["toast"] = "يرجى قبول صلاحية الحساسات لتشغيل البوصلة الحية."
      st["toastTone"] = "info"
    return st

  if action == "set_manual_heading":
    st["manualHeading"] = (payload["value"] as num).toDouble()
    return st

  if action == "set_adhkar_cat":
    await rt.haptic("selection")
    st["adhkarCat"] = "{payload['cat']}"
    return st

  if action == "tap_dhikr":
    dId = "{payload['id']}"
    dTarg = (payload["target"] as num).toInt()
    doneMap = mkMap([])
    rawMap = st["adhkarDone"] as Map
    for dk in rawMap.keys:
      doneMap[dk] = rawMap[dk]
    curC = (doneMap[dId] as num?)?.toInt() ?? 0
    if curC < dTarg:
      nextC = curC + 1
      doneMap[dId] = nextC
      st["adhkarDone"] = doneMap
      if nextC >= dTarg:
        await rt.haptic("medium")
        st["toast"] = "تقبّل الله طاعتك — أتممت هذا الذكر!"
        st["toastTone"] = "success"
      else:
        await rt.haptic("light")
    else:
      await rt.haptic("selection")
      doneMap[dId] = 0
      st["adhkarDone"] = doneMap
    return st

  if action == "tasbih_tap":
    tCnt = (st["tasbihCount"] as num).toInt() + 1
    tTarg = (st["tasbihTarget"] as num).toInt()
    st["tasbihTotal"] = (st["tasbihTotal"] as num).toInt() + 1
    if tTarg > 0 and tCnt >= tTarg:
      await rt.haptic("heavy")
      st["tasbihCount"] = 0
      pList = tasbihPhrases()
      nextIdx = ((st["tasbihIdx"] as num).toInt() + 1) % pList.length
      st["tasbihIdx"] = nextIdx
      st["toast"] = "أتممت {tTarg} تسبيحة! الانتقال إلى «{pList[nextIdx]}»"
      st["toastTone"] = "success"
    else:
      await rt.haptic("light")
      st["tasbihCount"] = tCnt
    await savePrefs(st)
    return st

  if action == "tasbih_reset":
    await rt.haptic("medium")
    st["tasbihCount"] = 0
    st["toast"] = "تم تصفير عدّاد التسبيح الحالي"
    st["toastTone"] = "info"
    return st

  if action == "tasbih_phrase":
    await rt.haptic("selection")
    st["tasbihIdx"] = (payload["idx"] as num).toInt()
    st["tasbihCount"] = 0
    return st

  if action == "tasbih_target":
    await rt.haptic("selection")
    st["tasbihTarget"] = (payload["target"] as num).toInt()
    st["tasbihCount"] = 0
    await savePrefs(st)
    return st

  if action == "set_loc_mode":
    await rt.haptic("selection")
    st["locMode"] = "{payload['mode']}"
    st["openCombo"] = ""
    await savePrefs(st)
    return st

  if action == "search_city":
    st["cityQuery"] = "{payload['value']}"
    return st

  if action == "toggle_custom_coords":
    await rt.haptic("selection")
    st["showCustomCoords"] = st["showCustomCoords"] != true
    return st

  if action == "toggle_combo":
    await rt.haptic("selection")
    cid = "{payload['id']}"
    st["openCombo"] = if "{st['openCombo']}" == cid: "" else: cid
    return st

  if action == "detect_gps":
    req = await permHandler.request(
      "location.foreground",
      "يحتاج التطبيق صلاحية الموقع لحساب مواقيت الصلاة واتجاه القبلة بدقة حسب موقعك الحالي."
    )
    await refreshPerms(st)
    if req["granted"] != true:
      st["toast"] = "يرجى قبول صلاحية «الموقع الجغرافي» في النافذة التي ظهرت لتحديد مدينتك تلقائياً."
      st["toastTone"] = "info"
      return st
    var pos = await rt.hardwareStatus("location.foreground")
    if pos["latitude"] == null or pos["longitude"] == null:
      pos = await geo.getCurrentPosition()
    if pos["ok"] == true and pos["latitude"] != null and pos["longitude"] != null:
      lat = (pos["latitude"] as num).toDouble()
      lng = (pos["longitude"] as num).toDouble()
      st["lat"] = lat
      st["lng"] = lng
      st["latInput"] = "{lat.toStringAsFixed(4)}"
      st["lngInput"] = "{lng.toStringAsFixed(4)}"
      st["gpsDetected"] = true
      st["locMode"] = "auto"
      tzVal = (pos["utcOffsetHours"] as num?)?.toDouble()
      if tzVal != null:
        st["tz"] = tzVal
        st["tzInput"] = "{tzVal}"
      rawCity = "{pos['city'] ?? ''}".trim()
      rawCountry = "{pos['country'] ?? ''}".trim()
      nInfo = nearestCityInfo(lat, lng)
      best = nInfo["city"] as Map
      bestDist = (nInfo["dist2"] as num).toDouble()
      if bestDist < 4.0:
        st["method"] = "{best['method']}"
      if rawCity.isNotEmpty:
        st["cityName"] = rawCity
        if rawCountry.isNotEmpty:
          st["countryName"] = rawCountry
        else if bestDist < 4.0:
          st["countryName"] = "{best['country']}"
        else:
          st["countryName"] = ""
        st["cityId"] = if bestDist < 1.0: "{best['id']}" else: "gps_live"
      else if bestDist < 2.25:
        st["cityId"] = best["id"]
        st["cityName"] = best["name"]
        st["countryName"] = best["country"]
      else:
        st["cityId"] = "gps_live"
        st["cityName"] = "موقعك الحالي"
        st["countryName"] = ""
      await savePrefs(st)
      await rt.haptic("medium")
      cnt = await scheduleRollingWeekAlarms(st, false, true)
      if cnt > 0:
        st["toast"] = "تم تحديد «{formatLocationLabel(st)}» وجدولة 7 أيام ({cnt} منبّه)!"
      else:
        st["toast"] = "تم تحديد موقعك بدقة: {formatLocationLabel(st)}"
      st["toastTone"] = "success"
    else:
      st["toast"] = "تعذّر قراءة إحداثيات GPS — تأكد من تفعيل خدمة الموقع في الهاتف."
      st["toastTone"] = "info"
    return st

  if action == "select_city":
    await rt.haptic("selection")
    c = findCity("{payload['id']}")
    st["cityId"] = c["id"]
    st["cityName"] = c["name"]
    st["countryName"] = c["country"]
    st["lat"] = (c["lat"] as num).toDouble()
    st["lng"] = (c["lng"] as num).toDouble()
    st["tz"] = (c["tz"] as num).toDouble()
    st["method"] = c["method"]
    st["gpsDetected"] = false
    st["locMode"] = "manual"
    st["cityQuery"] = ""
    st["openCombo"] = ""
    st["latInput"] = "{st['lat']}"
    st["lngInput"] = "{st['lng']}"
    st["tzInput"] = "{st['tz']}"
    await savePrefs(st)
    await scheduleRollingWeekAlarms(st, false, true)
    st["toast"] = "تم اختيار «{c['name']}» وتحديث جدولة الأسبوع تلقائياً"
    st["toastTone"] = "success"
    return st

  if action == "set_method":
    await rt.haptic("selection")
    st["method"] = "{payload['value'] ?? payload['id']}"
    st["openCombo"] = ""
    await savePrefs(st)
    await scheduleRollingWeekAlarms(st, false, true)
    st["toast"] = "طريقة الحساب: {methodMeta(st['method'])['name']}"
    st["toastTone"] = "info"
    return st

  if action == "set_madhhab":
    await rt.haptic("selection")
    rawHan = payload["value"] ?? payload["hanafi"]
    st["hanafi"] = rawHan == true or "{rawHan}" == "hanafi" or "{rawHan}" == "true"
    st["openCombo"] = ""
    await savePrefs(st)
    await scheduleRollingWeekAlarms(st, false, true)
    st["toast"] = if st["hanafi"] == true: "المذهب الحنفي" else: "مذهب الجمهور"
    st["toastTone"] = "info"
    return st

  if action == "toggle_h12":
    st["use12h"] = payload["value"] == true
    await savePrefs(st)
    return st

  if action == "toggle_dst":
    st["dst"] = payload["value"] == true
    await savePrefs(st)
    await scheduleRollingWeekAlarms(st, false, true)
    st["toast"] = if st["dst"] == true: "التوقيت الصيفي (+1 ساعة)" else: "التوقيت القياسي"
    st["toastTone"] = "info"
    return st

  if action == "set_adj":
    await rt.haptic("selection")
    st["adjMin"] = (payload["value"] as num).round()
    st["openCombo"] = ""
    await savePrefs(st)
    await scheduleRollingWeekAlarms(st, false, true)
    return st

  if action == "set_hijri_offset":
    await rt.haptic("selection")
    st["hijriOffset"] = (payload["value"] as num).round()
    st["openCombo"] = ""
    await savePrefs(st)
    st["toast"] = "الهجري: {hijriOffsetLabelAr((st['hijriOffset'] as num).toInt())}"
    st["toastTone"] = "success"
    return st

  if action == "set_theme":
    await rt.haptic("selection")
    st["theme"] = "{payload['value'] ?? payload['id']}"
    st["openCombo"] = ""
    await savePrefs(st)
    return st

  if action == "edit_lat":
    st["latInput"] = "{payload['value']}"
    return st

  if action == "edit_lng":
    st["lngInput"] = "{payload['value']}"
    return st

  if action == "edit_tz":
    st["tzInput"] = "{payload['value']}"
    return st

  if action == "apply_coords":
    pLat = double.tryParse("{st['latInput']}".trim())
    pLng = double.tryParse("{st['lngInput']}".trim())
    pTz = double.tryParse("{st['tzInput']}".trim())
    if pLat == null or pLng == null or pTz == null:
      st["toast"] = "أدخل أرقاماً صحيحة لخط العرض والطول وفارق التوقيت."
      st["toastTone"] = "info"
      return st
    st["lat"] = pLat
    st["lng"] = pLng
    st["tz"] = pTz
    st["cityId"] = "custom"
    st["cityName"] = "إحداثيات مخصصة"
    st["countryName"] = ""
    st["gpsDetected"] = false
    st["locMode"] = "manual"
    st["showCustomCoords"] = false
    await savePrefs(st)
    await scheduleRollingWeekAlarms(st, false, true)
    st["toast"] = "تم تطبيق الإحداثيات وتحديث جدولة الأسبوع"
    st["toastTone"] = "success"
    return st

  if action == "check_all_status":
    await refreshPerms(st)
    await pollCompassIfPermitted(st)
    if st["alarmsPermGranted"] == true and st["alertsMaster"] == true:
      await scheduleRollingWeekAlarms(st, false, false)
    if st["notifPermGranted"] == true and st["alarmsPermGranted"] == true and st["batteryUnrestricted"] == true:
      st["toast"] = "ممتاز! جميع الصلاحيات واستثناء البطارية مفعّلة — جدولة 7 أيام لموقع «{st['cityName']}» تعمل 24/7."
      st["toastTone"] = "success"
    else:
      st["toast"] = "تم تحديث الحالة — اضغط على أي بطاقة صفراء لإكمال تفعيلها."
      st["toastTone"] = "info"
    return st

  if action == "request_notif_perm":
    ok = await ensureNotificationsPermission(
      st,
      "يحتاج التطبيق صلاحية الإشعارات لإظهار تنبيهات الصلاة والأذان."
    )
    if ok:
      st["toast"] = "تم تفعيل صلاحية الإشعارات بنجاح!"
      st["toastTone"] = "success"
    return st

  if action == "request_alarms_perm":
    ok = await ensureAlarmsPermission(
      st,
      "يحتاج التطبيق صلاحية المنبّهات الدقيقة لجدولة أذان 7 أيام قادمة في الخلفية."
    )
    if ok:
      cnt = await scheduleRollingWeekAlarms(st, false, true)
      st["toast"] = "تم تفعيل صلاحية المنبّهات وجدولة 7 أيام لموقع «{st['cityName']}» ({cnt} منبّه)!"
      st["toastTone"] = "success"
    return st

  if action == "request_battery_opt":
    await refreshPerms(st)
    if st["batteryUnrestricted"] == true:
      st["toast"] = "استثناء البطارية مفعّل بالفعل — الأذان يعمل بالخلفية بدون قيود!"
      st["toastTone"] = "success"
      return st
    st["waitingBatteryCheck"] = true
    res = await rt.requestBatteryOptimizationExemption()
    await refreshPerms(st)
    if st["batteryUnrestricted"] == true:
      st["waitingBatteryCheck"] = false
      st["toast"] = "تم تفعيل استثناء البطارية بنجاح — الأذان يعمل 24/7!"
      st["toastTone"] = "success"
    else if res["ok"] == true:
      st["toast"] = "اختر «السماح» في نافذة البطارية — سيتم الفحص تلقائياً فور عودتك."
      st["toastTone"] = "info"
    else:
      st["waitingBatteryCheck"] = false
      st["toast"] = "افتح إعدادات الهاتف > التطبيقات > Quds Player > البطارية > بدون قيود."
      st["toastTone"] = "info"
    return st

  if action == "set_adhan_voice":
    await rt.haptic("selection")
    st["adhanVoice"] = "{payload['voice']}"
    await savePrefs(st)
    await scheduleRollingWeekAlarms(st, false, true)
    st["toast"] = "تم اختيار صوت المؤذن: {voiceNameAr(st['adhanVoice'])}"
    st["toastTone"] = "success"
    return st

  if action == "play_adhan_now":
    ok = await ensureAlarmsPermission(
      st,
      "يحتاج التطبيق صلاحية المنبّهات والأذان لتشغيل صوت الأذان النقي."
    )
    if not ok:
      return st
    variant = "{payload['variant'] ?? ''}"
    var sound = soundFileForState(st, variant)
    if sound.isEmpty:
      sound = soundFileForState(st, "full")
    isTak = variant == "takbir" or (variant.isEmpty and "{st['alertMode']}" == "takbir")
    tHeading = if isTak: "تكبير الصلاة (الله أكبر)" else: "الأذان النقي — {voiceNameAr(st['adhanVoice'])}"
    stopTxt = if isTak: "إيقاف التكبير" else: "إيقاف الأذان"
    res = await rt.playSoundFile(sound, tHeading, "الله أكبر — معاينة الصوت ({st['cityName']})", stopTxt)
    if res["ok"] == true:
      st["adhanPlaying"] = true
      st["toast"] = if isTak: "جاري تشغيل صوت التكبير النقي..." else: "جاري تشغيل الأذان النقي ({voiceNameAr(st['adhanVoice'])})..."
      st["toastTone"] = "success"
    else:
      st["toast"] = "تعذّر تشغيل الصوت: {res['error'] ?? ''}"
      st["toastTone"] = "info"
    return st

  if action == "stop_adhan_now":
    ok = await ensureAlarmsPermission(
      st,
      "يحتاج التطبيق صلاحية المنبّهات لإيقاف خدمة صوت الأذان."
    )
    if not ok:
      return st
    await rt.stopSoundFile()
    st["adhanPlaying"] = false
    st["toast"] = "تم إيقاف الصوت"
    st["toastTone"] = "info"
    return st

  if action == "test_adhan_10s":
    okA = await ensureAlarmsPermission(
      st,
      "يحتاج التطبيق صلاحية المنبّهات لتجربة الأذان الحقيقي في الخلفية بعد 10 ثوانٍ."
    )
    if not okA:
      return st
    await ensureNotificationsPermission(
      st,
      "يحتاج التطبيق صلاحية الإشعارات لإظهار إشعار الأذان وزر الإيقاف على شاشة القفل."
    )
    var sound = soundFileForState(st, "")
    if sound.isEmpty:
      sound = soundFileForState(st, "full")
    isTak = "{st['alertMode']}" == "takbir"
    pay = map:
      "kind": "test_adhan"
      "persistent": true
      "repeatDaily": false
      "title": if isTak: "تجربة التكبير بالخلفية — {st['cityName']}" else: "تجربة الأذان بالخلفية — {st['cityName']}"
      "body": "الله أكبر — يعمل بنجاح لموقع {st['cityName']} حتى والتطبيق مقفل!"
      "soundFile": sound
      "stopLabel": if isTak: "إيقاف التكبير" else: "إيقاف الأذان"
      "afterTitle": "مضى على الأذان التجريبي — {st['cityName']}"
      "afterBody": "أذان تجريبي · {st['cityName']}"
      "afterSubText": "بعد الأذان"
      "afterTimeoutMs": 1800000
    res = await rt.scheduleAlarm("adhan_test_10s", 10, "fire_prayer_alert", pay)
    if res["ok"] == true:
      st["toast"] = "سيصدح الصوت خلال 10 ثوانٍ"
      st["toastTone"] = "success"
    else:
      st["toast"] = "تأكّد من صلاحية المنبّهات"
      st["toastTone"] = "info"
    return st

  if action == "set_alert_mode":
    await rt.haptic("selection")
    st["alertMode"] = "{payload['mode']}"
    await savePrefs(st)
    cnt = await scheduleRollingWeekAlarms(st, true, true)
    if cnt >= 0:
      st["toast"] = "{alertModeNameAr(st['alertMode'])}"
      st["toastTone"] = "success"
    return st

  if action == "toggle_master_alert":
    val = payload["value"] == true
    if val:
      okA = await ensureAlarmsPermission(
        st,
        "صلاحية المنبّهات لتشغيل الأذان التلقائي."
      )
      if not okA:
        return st
      await ensureNotificationsPermission(
        st,
        "صلاحية الإشعارات لتنبيهات الصلاة."
      )
    st["alertsMaster"] = val
    await savePrefs(st)
    cnt = await scheduleRollingWeekAlarms(st, false, true)
    st["toast"] = if val: "تم تفعيل الأذان ({cnt})" else: "تم إيقاف التنبيهات"
    st["toastTone"] = if val: "success" else: "info"
    return st

  if action == "toggle_prayer_alert" or action == "quick_toggle_prayer":
    await rt.haptic("selection")
    k = "{payload['prayer']}"
    var val = false
    if action == "quick_toggle_prayer":
      val = not isPrayerAlertEnabled(st, k)
    else:
      val = payload["value"] == true
    if val:
      okA = await ensureAlarmsPermission(
        st,
        "صلاحية المنبّهات لتنبيه صلاة {prayerNameAr(k)}."
      )
      if not okA:
        return st
      st["alertsMaster"] = true
    if k == "fajr":
      st["alertFajr"] = val
    else if k == "sunrise":
      st["alertSunrise"] = val
    else if k == "dhuhr":
      st["alertDhuhr"] = val
    else if k == "asr":
      st["alertAsr"] = val
    else if k == "maghrib":
      st["alertMaghrib"] = val
    else if k == "isha":
      st["alertIsha"] = val
    await savePrefs(st)
    await scheduleRollingWeekAlarms(st, false, true)
    st["toast"] = if val: "تم تفعيل تنبيه {prayerNameAr(k)}" else: "تم كتم تنبيه {prayerNameAr(k)}"
    st["toastTone"] = if val: "success" else: "info"
    return st

  if action == "toggle_pre_reminder":
    st["preReminder"] = payload["value"] == true
    await savePrefs(st)
    await scheduleRollingWeekAlarms(st, false, true)
    return st

  if action == "set_lead_min":
    st["leadMin"] = (payload["value"] as num).round()
    return st

  if action == "commit_lead_min":
    await rt.haptic("selection")
    st["leadMin"] = (payload["value"] as num).round()
    await savePrefs(st)
    await scheduleRollingWeekAlarms(st, false, true)
    st["toast"] = "التذكير المسبق: {st['leadMin']} دقيقة"
    st["toastTone"] = "success"
    return st

  if action == "schedule_today":
    cnt = await scheduleRollingWeekAlarms(st, true, true)
    if cnt < 0:
      return st
    if cnt > 0:
      st["toast"] = "تم التحديث ({cnt} منبّه)"
      st["toastTone"] = "success"
    else:
      st["toast"] = "فعّل التنبيهات أولاً"
      st["toastTone"] = "info"
    return st

  if action == "test_notify":
    okN = await ensureNotificationsPermission(
      st,
      "صلاحية الإشعارات لإرسال تنبيه تجريبي."
    )
    if not okN:
      return st
    res = await rt.notify(
      "مواقيت الصلاة — {st['cityName']}",
      "{alertModeNameAr(st['alertMode'])}",
      7701,
      action: "open_times",
      actions: buildPrayerNotifActions()
    )
    st["toast"] = if res["ok"] == true: "تم إرسال إشعار تجريبي" else: "تعذّر الإرسال"
    st["toastTone"] = if res["ok"] == true: "success" else: "info"
    return st

  if action == "snooze_5m":
    okA = await ensureAlarmsPermission(
      st,
      "صلاحية المنبّهات لتأجيل التنبيه."
    )
    if not okA:
      return st
    pay = map:
      "kind": "snooze"
      "persistent": true
      "repeatDaily": false
      "title": "تذكير بالصلاة — {st['cityName']}"
      "body": "حان وقت الصلاة"
      "soundFile": soundFileForState(st, "")
      "stopLabel": "إيقاف"
    await rt.scheduleAlarm("prayer_snooze", 300, "fire_prayer_alert", pay)
    st["toast"] = "تم التأجيل 5 دقائق"
    st["toastTone"] = "success"
    return st

  if action == "share_times":
    await rt.haptic("medium")
    now = DateTime.now()
    tzEff = (st["tz"] as num).toDouble() + (if st["dst"] == true: 1.0 else: 0.0)
    dayOff = (st["dayOffset"] as num).toInt()
    cityNow = DateTime.fromMillisecondsSinceEpoch(now.millisecondsSinceEpoch + (tzEff * 3600000.0).round() + dayOff * 86400000, isUtc: true)
    lat = (st["lat"] as num).toDouble()
    lng = (st["lng"] as num).toDouble()
    times = computePrayerHours(
      cityNow.year, cityNow.month, cityNow.day,
      lat, lng,
      tzEff, "{st['method']}", st["hanafi"] == true, (st["adjMin"] as num).toDouble()
    )
    u12 = st["use12h"] == true
    hijri = formatHijriDate(cityNow.year, cityNow.month, cityNow.day, (st["hijriOffset"] as num).toInt())
    wdName = weekdayAr(cityNow.weekday)
    mName = gregMonthAr(cityNow.month)
    pal = paletteFor("{st['theme']}")
    locLabel = formatLocationLabel(st)

    pSpecs = [
      mkMap([ "k", "fajr", "name", "الفجر" ]),
      mkMap([ "k", "sunrise", "name", "الشروق" ]),
      mkMap([ "k", "dhuhr", "name", "الظهر" ]),
      mkMap([ "k", "asr", "name", "العصر" ]),
      mkMap([ "k", "maghrib", "name", "المغرب" ]),
      mkMap([ "k", "isha", "name", "العشاء" ])
    ]
    rows = []
    for ps in pSpecs:
      pk = "{ps['k']}"
      rowItem = map:
        "label": "{ps['name']}"
        "sub": ""
        "value": formatPrayerHour((times[pk] as num).toDouble(), u12)
        "highlight": false
        "badge": ""
      rows.add(rowItem)

    pills = [
      mkMap([ "label", "الإمساك", "value", formatPrayerHour((times["imsak"] as num).toDouble(), u12) ]),
      mkMap([ "label", "الضحى", "value", formatPrayerHour((times["duha"] as num).toDouble(), u12) ]),
      mkMap([ "label", "منتصف الليل", "value", formatPrayerHour((times["midnight"] as num).toDouble(), u12) ]),
      mkMap([ "label", "الثلث الأخير", "value", formatPrayerHour((times["lastThird"] as num).toDouble(), u12) ])
    ]

    wList = dailyWisdomList()
    wItem = wList[((st["wisdomIdx"] as num).toInt()) % wList.length]
    caption = "مواقيت الصلاة — {locLabel} ({hijri})"

    posterSpec = map:
      "fileName": "prayer_times_{st['cityId']}.png"
      "shareTitle": "مواقيت الصلاة — {locLabel}"
      "caption": caption
      "width": 1080
      "height": 1520
      "rtl": true
      "fontFamily": "Cairo"
      "bgGradient": [pal["heroA"], pal["heroB"], pal["heroC"], pal["heroA"]]
      "goldColor": pal["ornament"]
      "accentColor": pal["accent"]
      "headerImage": pal["banner"]
      "badge": hijri
      "title": "مواقيت الصلاة"
      "subtitle": locLabel
      "metaLine": "{wdName} {cityNow.day} {mName} {cityNow.year}"
      "rows": rows
      "pills": pills
      "quote": "{wItem['txt']}"
      "quoteSource": "{wItem['src']}"
      "footer": "مواقيت الصلاة والأذان برو"

    imgRes = await rt.shareImageCard(posterSpec)
    if imgRes["ok"] == true:
      st["toast"] = "تم تجهيز صورة المواقيت"
      st["toastTone"] = "success"
      return st

    var summary = "مواقيت الصلاة — {st['cityName']} ({hijri})\n"
    summary += "الفجر: {formatPrayerHour(times['fajr'], u12)}\n"
    summary += "الشروق: {formatPrayerHour(times['sunrise'], u12)}\n"
    summary += "الظهر: {formatPrayerHour(times['dhuhr'], u12)}\n"
    summary += "العصر: {formatPrayerHour(times['asr'], u12)}\n"
    summary += "المغرب: {formatPrayerHour(times['maghrib'], u12)}\n"
    summary += "العشاء: {formatPrayerHour(times['isha'], u12)}"
    await sharePlus.share(summary, subject: "مواقيت الصلاة — {st['cityName']}")
    st["toast"] = "تمت المشاركة"
    st["toastTone"] = "success"
    return st

  if action == "set_times_view":
    await rt.haptic("selection")
    st["timesView"] = "{payload['view']}"
    st["calCombo"] = ""
    ensureCalendarMonthInit(st, DateTime.now())
    return st

  if action == "set_cal_type":
    await rt.haptic("selection")
    st["calType"] = "{payload['type']}"
    st["calCombo"] = ""
    ensureCalendarMonthInit(st, DateTime.now())
    return st

  if action == "cal_prev_month":
    await rt.haptic("selection")
    ensureCalendarMonthInit(st, DateTime.now())
    if "{st['calType']}" == "greg":
      var m = (st["calGregMonth"] as num).toInt() - 1
      var y = (st["calGregYear"] as num).toInt()
      if m < 1:
        m = 12
        y -= 1
      st["calGregMonth"] = m
      st["calGregYear"] = y
    else:
      var m = (st["calHijriMonth"] as num).toInt() - 1
      var y = (st["calHijriYear"] as num).toInt()
      if m < 1:
        m = 12
        y -= 1
      st["calHijriMonth"] = m
      st["calHijriYear"] = y
    return st

  if action == "cal_next_month":
    await rt.haptic("selection")
    ensureCalendarMonthInit(st, DateTime.now())
    if "{st['calType']}" == "greg":
      var m = (st["calGregMonth"] as num).toInt() + 1
      var y = (st["calGregYear"] as num).toInt()
      if m > 12:
        m = 1
        y += 1
      st["calGregMonth"] = m
      st["calGregYear"] = y
    else:
      var m = (st["calHijriMonth"] as num).toInt() + 1
      var y = (st["calHijriYear"] as num).toInt()
      if m > 12:
        m = 1
        y += 1
      st["calHijriMonth"] = m
      st["calHijriYear"] = y
    return st

  if action == "cal_current_month":
    await rt.haptic("selection")
    st["calGregYear"] = 0
    st["calGregMonth"] = 0
    st["calHijriYear"] = 0
    st["calHijriMonth"] = 0
    st["calCombo"] = ""
    ensureCalendarMonthInit(st, DateTime.now())
    return st

  if action == "cal_jump_ramadan":
    await rt.haptic("selection")
    ensureCalendarMonthInit(st, DateTime.now())
    st["calType"] = "hijri"
    st["calHijriMonth"] = 9
    st["calCombo"] = ""
    return st

  if action == "cal_toggle_combo":
    cid = "{payload['id']}"
    st["calCombo"] = if "{st['calCombo']}" == cid: "" else: cid
    return st

  if action == "cal_search_city":
    st["calCitySearch"] = "{payload['value'] ?? ''}"
    return st

  if action == "cal_select_city":
    await rt.haptic("selection")
    st["calCityId"] = "{payload['id'] ?? ''}"
    st["calCitySearch"] = ""
    st["calCombo"] = ""
    return st

  if action == "cal_select_month":
    await rt.haptic("selection")
    mVal = ((payload["value"] ?? payload["month"]) as num).toInt()
    if "{st['calType']}" == "greg":
      st["calGregMonth"] = mVal
    else:
      st["calHijriMonth"] = mVal
    st["calCombo"] = ""
    return st

  if action == "cal_select_year":
    await rt.haptic("selection")
    yVal = ((payload["value"] ?? payload["year"]) as num).toInt()
    if "{st['calType']}" == "greg":
      st["calGregYear"] = yVal
    else:
      st["calHijriYear"] = yVal
    st["calCombo"] = ""
    return st

  if action == "share_monthly_calendar":
    await rt.haptic("medium")
    now = DateTime.now()
    calData = buildMonthlyCalendarData(st, now)
    entries = calData["entries"] as List
    calType = "{calData['calType']}"
    calTitle = "{calData['title']}"
    calBadge = "{calData['badge']}"
    calRange = "{calData['rangeLine']}"
    calLoc = "{calData['locLabel']}"
    calMethod = "{calData['methodName']}"
    calCity = calData["city"] as Map
    u12 = st["use12h"] == true
    pal = paletteFor("{st['theme']}")

    isHijri = calType != "greg"
    var cols = ["اليوم", "ميلادي", "هجري", "الفجر", "الشروق", "الظهر", "العصر", "المغرب", "العشاء"]
    if isHijri:
      cols = ["اليوم", "هجري", "ميلادي", "الفجر", "الشروق", "الظهر", "العصر", "المغرب", "العشاء"]

    var tRows = []
    for e in entries:
      hCell = "{e['hD']} {e['hMonthName']}"
      gCell = "{e['gD']} {e['gMonthName']}"
      c1 = if isHijri: hCell else: gCell
      c2 = if isHijri: gCell else: hCell
      rowCells = [
        "{e['wdName']}",
        c1,
        c2,
        formatPrayerHour((e["fajr"] as num).toDouble(), u12),
        formatPrayerHour((e["sunrise"] as num).toDouble(), u12),
        formatPrayerHour((e["dhuhr"] as num).toDouble(), u12),
        formatPrayerHour((e["asr"] as num).toDouble(), u12),
        formatPrayerHour((e["maghrib"] as num).toDouble(), u12),
        formatPrayerHour((e["isha"] as num).toDouble(), u12)
      ]
      rowObj = map:
        "cells": rowCells
        "highlight": e["isFriday"] == true
        "accent": false
      tRows.add(rowObj)

    tableSpec = map:
      "columns": cols
      "weights": [1.05, 1.18, 1.18, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
      "boldColumns": [0, 1]
      "rows": tRows

    posterSpec = map:
      "fileName": "prayer_calendar_{calCity['id']}_{calType}.png"
      "shareTitle": "رزنامة مواقيت الصلاة — {calTitle} ({calLoc})"
      "caption": "رزنامة مواقيت الصلاة · {calTitle} — {calLoc}"
      "width": 1440
      "rtl": true
      "fontFamily": "Cairo"
      "bgGradient": [pal["heroA"], pal["heroB"], pal["heroC"], pal["heroA"]]
      "goldColor": pal["ornament"]
      "accentColor": pal["accent"]
      "headerImage": pal["banner"]
      "badge": calBadge
      "title": "مواقيت الصلاة · {calTitle}"
      "subtitle": calLoc
      "metaLine": "{calRange} · {calMethod}"
      "table": tableSpec
      "footer": "مواقيت الصلاة والأذان برو"

    imgRes = await rt.shareImageCard(posterSpec)
    if imgRes["ok"] == true:
      st["toast"] = "تم تصدير الرزنامة كصورة"
      st["toastTone"] = "success"
      return st
    st["toast"] = "تعذّر تصدير الصورة"
    st["toastTone"] = "info"
    return st

  return st

# =============================================================================
# 7. BESPOKE ISLAMIC UI COMPONENTS & ORNAMENTS
# =============================================================================
actionBtn(txt: String, iconName: String, bgHex: String, fgHex: String, borderHex: String, actName: String, pay: Map) -> Map:
  return ui.box(
    bg: bgHex,
    radius: 14.0,
    px: 11.0,
    py: 10.5,
    borderColor: borderHex,
    borderWidth: 1.2,
    onTap: actName,
    payload: pay,
    child: ui.row(
      align: "center",
      crossAlign: "center",
      gap: 6.0,
      children: [
        ui.icon(iconName, size: 17.5, color: fgHex),
        ui.text(txt, size: 12.6, bold: true, color: fgHex, maxLines: 1)
      ]
    )
  )

pillButton(txt: String, active: bool, pal: Map, actName: String, pay: Map) -> Map:
  return ui.box(
    bg: if active: pal["accent"] else: pal["surfaceAlt"],
    radius: 12.0,
    px: 10.0,
    py: 8.0,
    borderColor: if active: pal["gold"] else: pal["border"],
    borderWidth: if active: 1.3 else: 1.0,
    onTap: actName,
    payload: pay,
    child: ui.text(
      txt,
      size: 11.8,
      bold: active,
      color: if active: "#FFFFFF" else: pal["text"],
      align: "center",
      maxLines: 1
    )
  )

heroChip(txt: String, active: bool, actName: String, pay: Map) -> Map:
  return ui.box(
    bg: if active: "#38F5C451" else: "#16FFFFFF",
    radius: 11.0,
    px: 9.0,
    py: 6.0,
    borderColor: if active: "#F5C451" else: "#33FFFFFF",
    borderWidth: if active: 1.3 else: 0.9,
    onTap: actName,
    payload: pay,
    child: ui.text(
      txt,
      size: 11.0,
      bold: active,
      color: if active: "#FDE68A" else: "#E2E8F0",
      align: "center",
      maxLines: 1
    )
  )

islamicDivider(pal: Map) -> Map:
  return ui.row(
    align: "center",
    crossAlign: "center",
    gap: 8.0,
    children: [
      ui.expanded(child: ui.box(height: 1.2, bg: pal["border"])),
      ui.text("✦ ❖ ✦", size: 11.0, bold: true, color: pal["gold"]),
      ui.expanded(child: ui.box(height: 1.2, bg: pal["border"]))
    ]
  )

statusTile(title: String, stateText: String, iconName: String, isOk: bool, pal: Map, actName: String) -> Map:
  bgC = if isOk: pal["okBg"] else: pal["warnBg"]
  bdC = if isOk: pal["ok"] else: pal["warn"]
  fgC = if isOk: pal["ok"] else: pal["warn"]
  return ui.box(
    bg: bgC,
    radius: 15.0,
    padding: 11.0,
    borderColor: bdC,
    borderWidth: 1.1,
    onTap: actName,
    child: ui.column(
      crossAlign: "start",
      gap: 5.0,
      children: [
        ui.row(
          align: "spaceBetween",
          crossAlign: "center",
          children: [
            ui.icon(iconName, size: 19.0, color: fgC),
            ui.icon(if isOk: "check" else: "warning", size: 17.0, color: fgC)
          ]
        ),
        ui.text(title, size: 12.4, bold: true, color: pal["text"], maxLines: 1),
        ui.text(stateText, size: 11.0, bold: true, color: fgC, maxLines: 1)
      ]
    )
  )

comboBox(id: String, titleTxt: String, currentValue: String, hintSub: String, isOpen: bool, options: List, pal: Map) -> Map:
  var menuItems = []
  if isOpen:
    for opt in options:
      sel = opt["selected"] == true
      menuItems.add(ui.box(
        bg: if sel: pal["accentSoft"] else: pal["surface"],
        radius: 11.0,
        px: 12.0,
        py: 9.5,
        borderColor: if sel: pal["accent"] else: pal["border"],
        borderWidth: if sel: 1.2 else: 0.7,
        onTap: "{opt['action']}",
        payload: opt["payload"] as Map,
        child: ui.row(
          align: "spaceBetween",
          crossAlign: "center",
          children: [
            ui.expanded(child: ui.text("{opt['label']}", size: 12.6, bold: sel, color: if sel: pal["accent"] else: pal["text"])),
            if sel:
              ui.icon("check", size: 17.0, color: pal["accent"])
          ]
        )
      ))

  return ui.column(
    crossAlign: "stretch",
    gap: 6.0,
    children: [
      ui.box(
        bg: pal["surfaceAlt"],
        radius: 14.0,
        px: 12.0,
        py: 10.0,
        borderColor: if isOpen: pal["accent"] else: pal["border"],
        borderWidth: if isOpen: 1.4 else: 1.0,
        onTap: "toggle_combo",
        payload: mkMap([ "id", id ]),
        child: ui.row(
          align: "spaceBetween",
          crossAlign: "center",
          gap: 8.0,
          children: [
            ui.expanded(child: ui.column(
              crossAlign: "start",
              gap: 2.0,
              children: [
                ui.text(titleTxt, size: 11.0, color: pal["sub"]),
                ui.text(currentValue, size: 13.4, bold: true, color: pal["text"], maxLines: 1),
                if hintSub.isNotEmpty:
                  ui.text(hintSub, size: 10.6, bold: true, color: pal["accent"], maxLines: 1)
              ]
            )),
            ui.box(
              bg: pal["surface"],
              radius: 9.0,
              padding: 4.0,
              rotateDeg: if isOpen: 90.0 else: -90.0,
              rotateDurationMs: 180,
              child: ui.icon("left", size: 18.0, color: if isOpen: pal["accent"] else: pal["sub"])
            )
          ]
        )
      ),
      if isOpen:
        ui.box(
          bg: pal["surfaceAlt"],
          radius: 14.0,
          padding: 7.0,
          borderColor: pal["accent"],
          borderWidth: 1.0,
          child: ui.column(crossAlign: "stretch", gap: 5.0, children: menuItems)
        )
    ]
  )

# =============================================================================
# 8. MUSEUM-GRADE ISLAMIC ARTWORK, GEOMETRIC CRESCENT & LIVE CLOCKS
# =============================================================================
buildIslamicArtHeroHeader(st: Map, pal: Map, hijriView: String, gregView: String, coordsLabel: String) -> Map:
  locLabel = formatLocationLabel(st)
  return ui.box(
    radius: 22.0,
    borderColor: "#66FDE68A",
    borderWidth: 1.2,
    shadowColor: pal["heroA"],
    shadowBlur: 14.0,
    child: ui.stack(
      children: [
        ui.image(asset: "{pal['banner']}", height: 180.0, radius: 21.0, fit: "cover"),
        ui.positioned(
          top: 0.0,
          bottom: 0.0,
          left: 0.0,
          right: 0.0,
          child: ui.box(
            radius: 21.0,
            gradient: ["#18000000", "#55000000", "#D406100D"]
          )
        ),
        ui.positioned(
          bottom: 12.0,
          left: 12.0,
          right: 12.0,
          child: ui.row(
            align: "spaceBetween",
            crossAlign: "end",
            children: [
              ui.expanded(child: ui.column(
                crossAlign: "start",
                gap: 3.0,
                children: [
                  ui.row(
                    gap: 5.0,
                    crossAlign: "center",
                    children: [
                      ui.icon(if st["gpsDetected"] == true: "target" else: "mosque", size: 15.0, color: "#FDE68A"),
                      ui.text(locLabel, size: 14.8, bold: true, color: "#FFFFFF", maxLines: 1)
                    ]
                  ),
                  ui.text("{hijriView}", size: 16.0, bold: true, color: "#FDE68A", maxLines: 1),
                  ui.text("{gregView}", size: 11.4, color: "#E2F5EE", maxLines: 1)
                ]
              )),
              ui.box(
                bg: "#AA0B1F19",
                radius: 13.0,
                px: 10.5,
                py: 7.5,
                borderColor: "#99FDE68A",
                borderWidth: 1.1,
                onTap: "detect_gps",
                child: ui.row(
                  gap: 5.0,
                  crossAlign: "center",
                  children: [
                    ui.icon("target", size: 14.5, color: "#FDE68A"),
                    ui.text("موقعي", size: 11.8, bold: true, color: "#FFFFFF")
                  ]
                )
              )
            ]
          )
        )
      ]
    )
  )

# Clock Style 1: Live Animated Islamic Analog Clock
buildAnalogIslamicClockCanvas(now: DateTime, pal: Map) -> Map:
  var shapes = []
  orn = "{pal['ornament']}"
  shapes.add(ui.drawCircle(cx: 0.0, cy: 0.0, radius: 4.35, color: orn, fill: pal["heroA"], strokeWidth: 2.6, glow: true, glowRadius: 12.0))
  shapes.add(ui.drawCircle(cx: 0.0, cy: 0.0, radius: 3.62, color: "#44FDE68A", fill: pal["heroB"], strokeWidth: 1.1))

  # 8-point Rub el Hizb rosette inside dial
  var r = 0
  while r < 8:
    ra = dtr(r * 45.0)
    rb = dtr(r * 45.0 + 135.0)
    shapes.add(ui.drawLine(
      x1: 2.25 * cos(ra), y1: 2.25 * sin(ra),
      x2: 2.25 * cos(rb), y2: 2.25 * sin(rb),
      color: "#33FDE68A", strokeWidth: 1.0
    ))
    r += 1

  # 12 golden hour markers + 60 minute ticks
  var t = 0
  while t < 60:
    ang = dtr(90.0 - t * 6.0)
    isHr = (t % 5) == 0
    rIn = if isHr: 3.55 else: 3.92
    rOut = 4.18
    shapes.add(ui.drawLine(
      x1: rIn * cos(ang), y1: rIn * sin(ang),
      x2: rOut * cos(ang), y2: rOut * sin(ang),
      color: if isHr: "#FDE68A" else: "#55FFFFFF",
      strokeWidth: if isHr: 2.5 else: 0.9
    ))
    t += 1

  # Cardinal numerals 12, 3, 6, 9
  shapes.add(ui.drawText(x: 0.0, y: 2.98, text: "12", color: "#FDE68A", size: 12.5, align: "center", bold: true))
  shapes.add(ui.drawText(x: 3.05, y: 0.0, text: "3", color: "#E2E8F0", size: 11.5, align: "center", bold: true))
  shapes.add(ui.drawText(x: 0.0, y: -3.05, text: "6", color: "#E2E8F0", size: 11.5, align: "center", bold: true))
  shapes.add(ui.drawText(x: -3.05, y: 0.0, text: "9", color: "#E2E8F0", size: 11.5, align: "center", bold: true))

  # Live Hour, Minute, and Glowing Golden Second Hands
  secVal = now.second.toDouble()
  minVal = now.minute.toDouble() + secVal / 60.0
  hrVal = (now.hour % 12).toDouble() + minVal / 60.0

  hrAng = dtr(90.0 - hrVal * 30.0)
  minAng = dtr(90.0 - minVal * 6.0)
  secAng = dtr(90.0 - secVal * 6.0)

  shapes.add(ui.drawLine(x1: 0.0, y1: 0.0, x2: 2.15 * cos(hrAng), y2: 2.15 * sin(hrAng), color: "#FFFFFF", strokeWidth: 4.4))
  shapes.add(ui.drawLine(x1: 0.0, y1: 0.0, x2: 3.10 * cos(minAng), y2: 3.10 * sin(minAng), color: "#CCFBF1", strokeWidth: 3.0))
  shapes.add(ui.drawLine(x1: -0.75 * cos(secAng), y1: -0.75 * sin(secAng), x2: 3.55 * cos(secAng), y2: 3.55 * sin(secAng), color: orn, strokeWidth: 1.8, glow: true))
  shapes.add(ui.drawCircle(cx: 3.55 * cos(secAng), cy: 3.55 * sin(secAng), radius: 0.16, color: "#FDE68A", fill: orn, glow: true))
  shapes.add(ui.drawCircle(cx: 0.0, cy: 0.0, radius: 0.30, color: orn, fill: "#FFFFFF", strokeWidth: 2.2))

  return ui.canvas(
    height: 158.0,
    bg: "#00000000",
    xMin: -4.8,
    xMax: 4.8,
    yMin: -4.8,
    yMax: 4.8,
    showGrid: false,
    showAxes: false,
    interactive: false,
    showControls: false,
    lockAspect: true,
    allowTrace: false,
    shapes: shapes
  )

# Clock Style 2: Astronomical 3-Ring Orbital Clock
buildOrbitalClockCanvas(now: DateTime, progressFrac: double, remText: String, nextName: String, pal: Map) -> Map:
  var shapes = []
  orn = "{pal['ornament']}"

  # Track circles (Prayer Progress, Minutes, Seconds)
  shapes.add(ui.drawCircle(cx: 0.0, cy: 0.0, radius: 4.15, color: "#30FFFFFF", strokeWidth: 2.6))
  shapes.add(ui.drawCircle(cx: 0.0, cy: 0.0, radius: 3.30, color: "#28FFFFFF", strokeWidth: 2.2))
  shapes.add(ui.drawCircle(cx: 0.0, cy: 0.0, radius: 2.48, color: "#22FFFFFF", strokeWidth: 1.8))

  # Outer arc: Prayer interval progress
  pSteps = (progressFrac * 44.0).round()
  if pSteps >= 1:
    var pPts = []
    var i = 0
    while i <= pSteps:
      a = dtr(90.0 - (i / 44.0) * 360.0)
      pPts.add([4.15 * cos(a), 4.15 * sin(a)])
      i += 1
    shapes.add(ui.drawPolyline(points: pPts, color: orn, strokeWidth: 4.2, glow: true))
    pa = dtr(90.0 - progressFrac * 360.0)
    shapes.add(ui.drawCircle(cx: 4.15 * cos(pa), cy: 4.15 * sin(pa), radius: 0.25, color: "#FFFFFF", fill: orn, glow: true))

  # Middle arc: Minutes of current hour
  mFrac = (now.minute + now.second / 60.0) / 60.0
  mSteps = (mFrac * 36.0).round()
  if mSteps >= 1:
    var mPts = []
    var j = 0
    while j <= mSteps:
      a = dtr(90.0 - (j / 36.0) * 360.0)
      mPts.add([3.30 * cos(a), 3.30 * sin(a)])
      j += 1
    shapes.add(ui.drawPolyline(points: mPts, color: "#2DD4BF", strokeWidth: 3.2, glow: true))
  ma = dtr(90.0 - mFrac * 360.0)
  shapes.add(ui.drawCircle(cx: 3.30 * cos(ma), cy: 3.30 * sin(ma), radius: 0.20, color: "#FFFFFF", fill: "#2DD4BF", glow: true))

  # Inner orbiting seconds luminous pearl
  sFrac = now.second / 60.0
  sSteps = (sFrac * 30.0).round()
  if sSteps >= 1:
    var sPts = []
    var k = 0
    while k <= sSteps:
      a = dtr(90.0 - (k / 30.0) * 360.0)
      sPts.add([2.48 * cos(a), 2.48 * sin(a)])
      k += 1
    shapes.add(ui.drawPolyline(points: sPts, color: "#FDE68A", strokeWidth: 2.2, glow: true))
  sa = dtr(90.0 - sFrac * 360.0)
  shapes.add(ui.drawCircle(cx: 2.48 * cos(sa), cy: 2.48 * sin(sa), radius: 0.17, color: "#FDE68A", fill: "#FFFFFF", glow: true))

  shapes.add(ui.drawText(x: 0.0, y: 0.65, text: nextName, color: "#FDE68A", size: 12.5, align: "center", bold: true))
  shapes.add(ui.drawText(x: 0.0, y: -0.35, text: remText, color: "#FFFFFF", size: 18.0, align: "center", bold: true))

  return ui.canvas(
    height: 162.0,
    bg: "#00000000",
    xMin: -4.8,
    xMax: 4.8,
    yMin: -4.8,
    yMax: 4.8,
    showGrid: false,
    showAxes: false,
    interactive: false,
    showControls: false,
    lockAspect: true,
    allowTrace: false,
    shapes: shapes
  )

# Clock Style 3: True Mathematical Golden Crescent Medallion (Zero fake masking circles, 1:1 Aspect Ratio)
buildCrescentMedallionCanvas(now: DateTime, pal: Map) -> Map:
  var shapes = []
  orn = "{pal['ornament']}"

  shapes.add(ui.drawCircle(cx: 0.0, cy: 0.0, radius: 4.25, color: "#55FDE68A", fill: pal["heroA"], strokeWidth: 1.6, glow: true, glowRadius: 10.0))
  shapes.add(ui.drawCircle(cx: 0.0, cy: 0.0, radius: 3.65, color: "#30FDE68A", strokeWidth: 1.0))

  # Compute exact geometric crescent polygon from outer circular arc + inner concave circular arc
  var crescentPts = []
  var i = 0
  while i <= 28:
    a = dtr(-112.0 + (i / 28.0) * 238.0)
    crescentPts.add([0.25 + 2.45 * cos(a), -0.05 + 2.45 * sin(a)])
    i += 1
  var j = 28
  while j >= 0:
    b = dtr(-92.0 + (j / 28.0) * 198.0)
    crescentPts.add([-0.42 + 1.96 * cos(b), 0.22 + 1.96 * sin(b)])
    j -= 1
  shapes.add(ui.drawPolygon(points: crescentPts, color: orn, fill: "#FDE68A", strokeWidth: 1.6, glow: true, glowRadius: 12.0))

  # Crisp 8-point golden star nestled inside the crescent hollow
  pulse = (now.second % 2) == 0
  stR = if pulse: 0.62 else: 0.50
  var starPts = []
  var s = 0
  while s < 16:
    sa = dtr(90.0 + s * 22.5)
    rad = if (s % 2) == 0: stR else: (stR * 0.42)
    starPts.add([-1.15 + rad * cos(sa), 0.55 + rad * sin(sa)])
    s += 1
  shapes.add(ui.drawPolygon(points: starPts, color: orn, fill: "#FEF3C7", strokeWidth: 1.0, glow: true, glowRadius: 8.0))

  shapes.add(ui.drawCircle(cx: -2.15, cy: 1.95, radius: if pulse: 0.14 else: 0.09, color: "#FDE68A", fill: "#FFFFFF", glow: true))
  shapes.add(ui.drawCircle(cx: -2.45, cy: -1.25, radius: if pulse: 0.09 else: 0.14, color: "#99F6E4", fill: "#99F6E4", glow: true))

  return ui.canvas(
    height: 138.0,
    bg: "#00000000",
    xMin: -4.6,
    xMax: 4.6,
    yMin: -4.6,
    yMax: 4.6,
    showGrid: false,
    showAxes: false,
    interactive: false,
    showControls: false,
    lockAspect: true,
    allowTrace: false,
    shapes: shapes
  )

buildSolarArcCanvas(sr: double, mg: double, nowH: double, isNight: bool, pal: Map) -> Map:
  var shapes = []
  shapes.add(ui.drawLine(x1: -4.8, y1: -1.1, x2: 4.8, y2: -1.1, color: pal["border"], strokeWidth: 1.6))

  var fullPts = []
  var i = 0
  while i <= 40:
    a = pi * (1.0 - i / 40.0)
    fullPts.add([4.0 * cos(a), -1.1 + 2.8 * sin(a)])
    i += 1
  shapes.add(ui.drawPolyline(points: fullPts, color: pal["border"], strokeWidth: 2.2, dashed: true))

  var progress = 0.0
  if nowH <= sr:
    progress = 0.0
  else if nowH >= mg:
    progress = 1.0
  else:
    progress = (nowH - sr) / (mg - sr)

  steps = (progress * 40.0).round()
  if steps >= 1:
    var litPts = []
    var j = 0
    while j <= steps:
      a = pi * (1.0 - j / 40.0)
      litPts.add([4.0 * cos(a), -1.1 + 2.8 * sin(a)])
      j += 1
    shapes.add(ui.drawPolyline(points: litPts, color: pal["gold"], strokeWidth: 3.6, glow: true))

  ang = pi * (1.0 - progress)
  sx = 4.0 * cos(ang)
  sy = -1.1 + 2.8 * sin(ang)
  if isNight:
    shapes.add(ui.drawCircle(cx: sx, cy: sy, radius: 0.34, color: pal["accent"], fill: pal["accent"], glow: true, glowRadius: 12.0))
  else:
    shapes.add(ui.drawCircle(cx: sx, cy: sy, radius: 0.40, color: pal["gold"], fill: "#FEF3C7", strokeWidth: 2.6, glow: true, glowRadius: 14.0))

  shapes.add(ui.drawCircle(cx: -4.0, cy: -1.1, radius: 0.14, color: pal["gold"], fill: pal["gold"]))
  shapes.add(ui.drawCircle(cx: 0.0, cy: 1.7, radius: 0.12, color: pal["accent"], fill: pal["accent"]))
  shapes.add(ui.drawCircle(cx: 4.0, cy: -1.1, radius: 0.14, color: "#F97316", fill: "#F97316"))
  shapes.add(ui.drawText(x: -4.0, y: -1.65, text: "الشروق", color: pal["sub"], size: 10.5, align: "center"))
  shapes.add(ui.drawText(x: 0.0, y: -1.65, text: "الزوال", color: pal["accent"], size: 10.5, align: "center"))
  shapes.add(ui.drawText(x: 4.0, y: -1.65, text: "الغروب", color: pal["sub"], size: 10.5, align: "center"))

  return ui.canvas(
    height: 122.0,
    bg: pal["surfaceAlt"],
    xMin: -5.2,
    xMax: 5.2,
    yMin: -2.1,
    yMax: 2.3,
    showGrid: false,
    showAxes: false,
    interactive: false,
    showControls: false,
    allowTrace: false,
    shapes: shapes
  )

buildLiveQiblaCompassCanvas(qiblaDeg: double, headingDeg: double, isAligned: bool, pal: Map) -> Map:
  var shapes = []
  outerGlowColor = if isAligned: "#10B981" else: pal["gold"]

  shapes.add(ui.drawCircle(cx: 0.0, cy: 0.0, radius: 4.65, color: outerGlowColor, strokeWidth: if isAligned: 4.0 else: 2.4, glow: true, glowRadius: if isAligned: 18.0 else: 9.0))
  shapes.add(ui.drawCircle(cx: 0.0, cy: 0.0, radius: 3.45, color: "#66FDE68A", strokeWidth: 1.1))

  var t = 0
  while t < 72:
    degWorld = t * 5.0
    ang = dtr(90.0 - degWorld)
    isCard = (t % 18) == 0
    isMajor = (t % 6) == 0
    rIn = if isCard: 3.62 else if isMajor: 3.92 else: 4.16
    rOut = 4.46
    tCol = if t == 0: "#FB7185" else if isCard: "#FDE68A" else if isMajor: "#CCFBF1" else: "#77FDE68A"
    tWid = if isCard: 3.0 else if isMajor: 1.8 else: 0.9
    shapes.add(ui.drawLine(
      x1: rIn * cos(ang), y1: rIn * sin(ang),
      x2: rOut * cos(ang), y2: rOut * sin(ang),
      color: tCol, strokeWidth: tWid
    ))
    t += 1

  rLbl = 2.95
  shapes.add(ui.drawText(x: 0.0, y: rLbl, text: "ش", color: "#FB7185", size: 14.5, align: "center", bold: true))
  shapes.add(ui.drawText(x: rLbl, y: 0.0, text: "ق", color: "#FDE68A", size: 13.5, align: "center", bold: true))
  shapes.add(ui.drawText(x: 0.0, y: -rLbl, text: "ج", color: "#ECFDF5", size: 13.5, align: "center", bold: true))
  shapes.add(ui.drawText(x: -rLbl, y: 0.0, text: "غ", color: "#ECFDF5", size: 13.5, align: "center", bold: true))

  shapes.add(ui.drawCircle(cx: 0.0, cy: 3.62, radius: 0.16, color: "#FB7185", fill: "#FB7185", glow: true))

  qAng = dtr(90.0 - qiblaDeg)
  qx = 3.58 * cos(qAng)
  qy = 3.58 * sin(qAng)
  shapes.add(ui.drawLine(x1: -1.35 * cos(qAng), y1: -1.35 * sin(qAng), x2: 0.0, y2: 0.0, color: "#94A3B8", strokeWidth: 2.4))
  shapes.add(ui.drawArrow(
    x1: 0.0, y1: 0.0,
    x2: qx, y2: qy,
    color: if isAligned: "#34D399" else: "#FBBF24",
    strokeWidth: 4.6,
    headSize: 13.5,
    glow: true
  ))

  kx = 4.02 * cos(qAng)
  ky = 4.02 * sin(qAng)
  shapes.add(ui.drawCircle(cx: kx, cy: ky, radius: 0.56, color: if isAligned: "#34D399" else: "#FBBF24", fill: if isAligned: "#065F46" else: "#78350F", strokeWidth: 1.8, glow: true, glowRadius: 10.0))
  shapes.add(ui.drawRect(x: kx - 0.34, y: ky - 0.34, width: 0.68, height: 0.68, radius: 0.12, color: "#FBBF24", fill: "#0B1120", strokeWidth: 1.8))
  shapes.add(ui.drawLine(x1: kx - 0.27, y1: ky + 0.11, x2: kx + 0.27, y2: ky + 0.11, color: "#FBBF24", strokeWidth: 2.2))

  shapes.add(ui.drawCircle(cx: 0.0, cy: 0.0, radius: 0.44, color: if isAligned: "#34D399" else: "#FBBF24", fill: "#FFFFFF", strokeWidth: 2.8, glow: true))
  shapes.add(ui.drawCircle(cx: 0.0, cy: 0.0, radius: 0.15, color: pal["heroA"], fill: pal["heroA"]))

  roseCanvas = ui.canvas(
    height: 256.0,
    bg: "#00000000",
    xMin: -5.1,
    xMax: 5.1,
    yMin: -5.1,
    yMax: 5.1,
    showGrid: false,
    showAxes: false,
    interactive: false,
    showControls: false,
    lockAspect: true,
    allowTrace: false,
    shapes: shapes
  )

  return ui.column(
    crossAlign: "center",
    gap: 10.0,
    children: [
      ui.box(
        bg: if isAligned: pal["ok"] else: pal["gold"],
        radius: 10.0,
        px: 12.0,
        py: 3.5,
        shadowColor: if isAligned: pal["ok"] else: pal["gold"],
        shadowBlur: 10.0,
        child: ui.row(
          mainSize: "min",
          crossAlign: "center",
          gap: 5.0,
          children: [
            ui.icon("navigation", size: 14.0, color: "#FFFFFF"),
            ui.text(if isAligned: "القبلة أمامك تماماً ✓" else: "أعلى الهاتف · {ltr(headingDeg.toStringAsFixed(0) + '°')}", size: 11.4, bold: true, color: "#FFFFFF")
          ]
        )
      ),
      ui.box(
        key: "qibla_rose_gpu",
        width: 264.0,
        height: 264.0,
        radius: 132.0,
        align: "center",
        rotateDeg: -headingDeg,
        rotateDurationMs: 135,
        curve: "easeOutCubic",
        child: ui.stack(
          children: [
            ui.image(asset: "assets/qibla_medallion.jpg", width: 264.0, height: 264.0, radius: 132.0, fit: "cover", opacity: 0.90),
            ui.positioned(
              top: 0.0,
              bottom: 0.0,
              left: 0.0,
              right: 0.0,
              child: ui.box(radius: 132.0, bg: "#44061510")
            ),
            ui.center(child: roseCanvas)
          ]
        )
      )
    ]
  )

# Directly Tappable Tasbih Ring (wrapped in tactile ui.box so every tap on the circle fires + vibrates!)
buildTasbihRingWidget(count: int, target: int, pal: Map) -> Map:
  var shapes = []
  shapes.add(ui.drawCircle(cx: 0.0, cy: 0.0, radius: 3.55, color: pal["accent"], fill: pal["accentSoft"], strokeWidth: 1.6))
  shapes.add(ui.drawCircle(cx: 0.0, cy: 0.0, radius: 2.38, color: pal["gold"], fill: pal["heroA"], strokeWidth: 2.4, glow: true, glowRadius: 12.0))

  totalBeads = 33
  var frac = 0.0
  if target > 0:
    frac = count / target
    if frac > 1.0:
      frac = 1.0
  else:
    frac = (count % 33) / 33.0
  litBeads = (frac * totalBeads).round()

  var b = 0
  while b < totalBeads:
    ang = dtr(90.0 - b * (360.0 / totalBeads))
    bx = 2.98 * cos(ang)
    by = 2.98 * sin(ang)
    isLit = b < litBeads
    shapes.add(ui.drawCircle(
      cx: bx, cy: by,
      radius: if isLit: 0.22 else: 0.13,
      color: if isLit: "#F59E0B" else: pal["border"],
      fill: if isLit: "#FBBF24" else: pal["surface"],
      glow: isLit,
      glowRadius: 7.0
    ))
    b += 1

  shapes.add(ui.drawText(x: 0.0, y: 0.35, text: ltr("{count}"), color: "#FFFFFF", size: 32.0, align: "center", bold: true))
  targTxt = if target > 0: "/ {target}" else: "مفتوح"
  shapes.add(ui.drawText(x: 0.0, y: -0.82, text: ltr(targTxt), color: "#FDE68A", size: 13.0, align: "center", bold: true))

  return ui.box(
    bg: "#00000000",
    align: "center",
    radius: 100.0,
    onTap: "tasbih_tap",
    child: ui.box(
      width: 196.0,
      height: 196.0,
      bg: "#00000000",
      align: "center",
      child: ui.canvas(
        height: 192.0,
        bg: "#00000000",
        xMin: -4.1,
        xMax: 4.1,
        yMin: -4.1,
        yMax: 4.1,
        showGrid: false,
        showAxes: false,
        interactive: false,
        showControls: false,
        lockAspect: true,
        allowTrace: false,
        shapes: shapes
      )
    )
  )

# =============================================================================
# 9. FIRST-RUN INTERACTIVE GUIDED SETUP WIZARD (4 STEPS)
# =============================================================================
renderOnboardingWizard(st: Map, pal: Map, now: DateTime) -> Map:
  step = (st["onboardStep"] as num).toInt()
  var dots = []
  for di in 0..<4:
    dots.add(ui.box(
      width: if di == step: 26.0 else: 9.0,
      height: 8.0,
      radius: 4.0,
      bg: if di == step: pal["gold"] else: "#55FFFFFF"
    ))

  var stepBody = []
  if step == 0:
    var quickCities = []
    for cid in ["jerusalem", "gaza", "khan_yunis", "makkah", "madinah", "riyadh", "cairo", "amman", "istanbul"]:
      c = findCity(cid)
      quickCities.add(pillButton("{c['name']}", "{st['cityId']}" == cid, pal, "select_city", mkMap([ "id", cid ])))
    stepBody = [
      ui.row(
        gap: 8.0,
        crossAlign: "center",
        children: [
          ui.icon("location", size: 22.0, color: pal["accent"]),
          ui.text("1 · الموقع الجغرافي", size: 16.0, bold: true, color: pal["text"])
        ]
      ),
      ui.box(
        bg: pal["accentSoft"],
        radius: 14.0,
        padding: 12.0,
        borderColor: pal["accent"],
        borderWidth: 1.2,
        child: ui.row(
          align: "spaceBetween",
          crossAlign: "center",
          children: [
            ui.row(
              gap: 8.0,
              crossAlign: "center",
              children: [
                ui.icon("mosque", size: 20.0, color: pal["accent"]),
                ui.text(formatLocationLabel(st), size: 14.5, bold: true, color: pal["accent"])
              ]
            ),
            ui.icon("check", size: 20.0, color: pal["ok"])
          ]
        )
      ),
      actionBtn("تحديد تلقائي (GPS)", "target", pal["accent"], "#FFFFFF", pal["accent"], "detect_gps", mkMap([])),
      ui.row(wrap: true, gap: 6.0, children: quickCities)
    ]
  else if step == 1:
    mCode = "{st['method']}"
    stepBody = [
      ui.row(
        gap: 8.0,
        crossAlign: "center",
        children: [
          ui.icon("schedule", size: 22.0, color: pal["accent"]),
          ui.text("2 · طريقة الحساب والمذهب", size: 16.0, bold: true, color: pal["text"])
        ]
      ),
      ui.row(wrap: true, gap: 6.0, children: [
        pillButton("فلسطين · الأقصى", mCode == "palestine", pal, "set_method", mkMap([ "id", "palestine" ])),
        pillButton("الأردن · الأوقاف", mCode == "jordan", pal, "set_method", mkMap([ "id", "jordan" ])),
        pillButton("بلاد الشام · فلكي", mCode == "levant", pal, "set_method", mkMap([ "id", "levant" ])),
        pillButton("أم القرى (مكة)", mCode == "umm_al_qura", pal, "set_method", mkMap([ "id", "umm_al_qura" ])),
        pillButton("الهيئة المصرية", mCode == "egypt", pal, "set_method", mkMap([ "id", "egypt" ])),
        pillButton("رابطة العالم الإسلامي", mCode == "mwl", pal, "set_method", mkMap([ "id", "mwl" ])),
        pillButton("جامعة كراتشي", mCode == "karachi", pal, "set_method", mkMap([ "id", "karachi" ])),
        pillButton("أمريكا الشمالية", mCode == "isna", pal, "set_method", mkMap([ "id", "isna" ]))
      ]),
      ui.row(
        gap: 8.0,
        children: [
          ui.expanded(child: pillButton("العصر: جمهور", st["hanafi"] != true, pal, "set_madhhab", mkMap([ "hanafi", false ]))),
          ui.expanded(child: pillButton("العصر: حنفي", st["hanafi"] == true, pal, "set_madhhab", mkMap([ "hanafi", true ])))
        ]
      ),
      ui.switchTile("نظام 12 ساعة (ص / م)", value: st["use12h"] == true, activeColor: pal["accent"], onChanged: "toggle_h12")
    ]
  else if step == 2:
    mode = "{st['alertMode']}"
    voice = "{st['adhanVoice']}"
    stepBody = [
      ui.row(
        gap: 8.0,
        crossAlign: "center",
        children: [
          ui.icon("notifications", size: 22.0, color: pal["accent"]),
          ui.text("3 · الأذان والتنبيهات", size: 16.0, bold: true, color: pal["text"])
        ]
      ),
      ui.row(
        gap: 6.0,
        children: [
          ui.expanded(child: pillButton("أذان كامل", mode == "adhan", pal, "set_alert_mode", mkMap([ "mode", "adhan" ]))),
          ui.expanded(child: pillButton("تكبير", mode == "takbir", pal, "set_alert_mode", mkMap([ "mode", "takbir" ]))),
          ui.expanded(child: pillButton("صامت", mode == "silent", pal, "set_alert_mode", mkMap([ "mode", "silent" ])))
        ]
      ),
      ui.row(
        gap: 6.0,
        children: [
          ui.expanded(child: pillButton("أحمد العمادي", voice == "imadi", pal, "set_adhan_voice", mkMap([ "voice", "imadi" ]))),
          ui.expanded(child: pillButton("ماجد الهمذاني", voice == "hamathani", pal, "set_adhan_voice", mkMap([ "voice", "hamathani" ])))
        ]
      ),
      ui.row(
        gap: 6.0,
        children: [
          ui.expanded(child: actionBtn("أذان", "volume_up", pal["accentSoft"], pal["accent"], pal["accent"], "play_adhan_now", mkMap([ "variant", "full" ]))),
          ui.expanded(child: actionBtn("تكبير", "play", pal["goldSoft"], pal["gold"], pal["gold"], "play_adhan_now", mkMap([ "variant", "takbir" ]))),
          ui.expanded(child: actionBtn("إيقاف", "stop", pal["dangerBg"], pal["danger"], pal["danger"], "stop_adhan_now", mkMap([])))
        ]
      ),
      ui.row(
        gap: 6.0,
        children: [
          ui.expanded(child: statusTile("الإشعارات", if st["notifPermGranted"] == true: "مفعّلة ✓" else: "تفعيل", "notifications", st["notifPermGranted"] == true, pal, "request_notif_perm")),
          ui.expanded(child: statusTile("المنبّهات", if st["alarmsPermGranted"] == true: "مفعّلة ✓" else: "تفعيل", "alarm", st["alarmsPermGranted"] == true, pal, "request_alarms_perm")),
          ui.expanded(child: statusTile("البطارية", if st["batteryUnrestricted"] == true: "ممتاز ✓" else: "استثناء", "power", st["batteryUnrestricted"] == true, pal, "request_battery_opt"))
        ]
      )
    ]
  else:
    th = "{st['theme']}"
    cs = "{st['clockStyle']}"
    stepBody = [
      ui.row(
        gap: 8.0,
        crossAlign: "center",
        children: [
          ui.icon("auto_awesome", size: 22.0, color: pal["gold"]),
          ui.text("4 · المظهر والساعة", size: 16.0, bold: true, color: pal["text"])
        ]
      ),
      ui.row(
        gap: 6.0,
        children: [
          ui.expanded(child: pillButton("الزمرد المكي", th == "emerald", pal, "set_theme", mkMap([ "id", "emerald" ]))),
          ui.expanded(child: pillButton("قبة الصخرة", th == "dome" or th == "sky", pal, "set_theme", mkMap([ "id", "dome" ])))
        ]
      ),
      ui.row(
        gap: 6.0,
        children: [
          ui.expanded(child: pillButton("الرقّ الأندلسي", th == "andalus" or th == "sand", pal, "set_theme", mkMap([ "id", "andalus" ]))),
          ui.expanded(child: pillButton("ليلة القدر", th == "qadr" or th == "night", pal, "set_theme", mkMap([ "id", "qadr" ])))
        ]
      ),
      ui.row(
        gap: 6.0,
        children: [
          ui.expanded(child: pillButton("رقمية", cs == "digital", pal, "set_clock_style", mkMap([ "style", "digital" ]))),
          ui.expanded(child: pillButton("عقارب", cs == "analog", pal, "set_clock_style", mkMap([ "style", "analog" ]))),
          ui.expanded(child: pillButton("مدارية", cs == "orbital", pal, "set_clock_style", mkMap([ "style", "orbital" ]))),
          ui.expanded(child: pillButton("هلالية", cs == "crescent", pal, "set_clock_style", mkMap([ "style", "crescent" ])))
        ]
      )
    ]

  var toastW = []
  tTxt = "{st['toast']}".trim()
  if tTxt.isNotEmpty:
    isSuc = "{st['toastTone']}" == "success"
    toastW.add(ui.box(
      bg: if isSuc: pal["okBg"] else: pal["accentSoft"],
      radius: 13.0,
      padding: 10.0,
      borderColor: if isSuc: pal["ok"] else: pal["accent"],
      borderWidth: 1.0,
      child: ui.text(tTxt, size: 12.0, bold: true, color: pal["text"])
    ))

  var navBtns = []
  if step > 0:
    navBtns.add(ui.expanded(child: actionBtn("السابق", "right", pal["surfaceAlt"], pal["text"], pal["border"], "onb_prev", mkMap([]))))
  navBtns.add(ui.expanded(child: actionBtn(if step < 3: "التالي" else: "ابدأ", if step < 3: "left" else: "verified", pal["accent"], "#FFFFFF", pal["gold"], "onb_next", mkMap([]))))

  var wizardCols = [
    ui.box(
      gradient: [pal["heroA"], pal["heroB"], pal["heroC"]],
      radius: 24.0,
      padding: 16.0,
      borderColor: pal["ornament"],
      borderWidth: 1.3,
      shadowColor: pal["heroA"],
      shadowBlur: 18.0,
      child: ui.column(
        crossAlign: "stretch",
        gap: 8.0,
        children: [
          ui.row(
            align: "spaceBetween",
            crossAlign: "center",
            children: [
              ui.row(
                gap: 6.0,
                crossAlign: "center",
                children: [
                  ui.icon("mosque", size: 22.0, color: "#FDE68A"),
                  ui.text("الدليل الإرشادي", size: 14.5, bold: true, color: "#FDE68A")
                ]
              ),
              ui.box(
                bg: "#1AFFFFFF",
                radius: 10.0,
                px: 10.0,
                py: 5.0,
                onTap: "onb_skip",
                child: ui.text("تخطّي", size: 11.5, bold: true, color: "#FFFFFF")
              )
            ]
          ),
          ui.image(asset: "{pal['banner']}", height: 118.0, radius: 18.0, fit: "cover"),
          ui.text("بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ", size: 17.5, bold: true, color: "#FFFFFF", align: "center"),
          ui.row(align: "center", gap: 6.0, children: dots)
        ]
      )
    )
  ]
  for tw in toastW:
    wizardCols.add(tw)

  wizardCols.add(ui.transition(
    routeKey: "onb_step_{step}",
    type: "slide",
    durationMs: 280,
    child: ui.box(
      bg: pal["surface"],
      radius: 22.0,
      padding: 16.0,
      borderColor: pal["border"],
      borderWidth: 1.2,
      child: ui.column(crossAlign: "stretch", gap: 12.0, children: stepBody)
    )
  ))
  wizardCols.add(ui.row(gap: 8.0, children: navBtns))

  return ui.page(
    title: "الدليل الإرشادي — مواقيت الصلاة",
    subtitle: "خطوة {step + 1} من 4",
    rtl: true,
    dark: pal["isDark"] == true,
    bg: pal["bg"],
    body: ui.ticker(
      intervalMs: 1000,
      running: true,
      onTick: "tick",
      child: ui.column(
        scroll: true,
        padding: 14.0,
        crossAlign: "stretch",
        gap: 12.0,
        children: wizardCols
      )
    )
  )

# =============================================================================
# 9B. MONTHLY GREGORIAN / HIJRI PRAYER CALENDAR STUDIO
# =============================================================================
renderMonthlyCalendarWidgets(st: Map, pal: Map, now: DateTime, u12: bool) -> List:
  calData = buildMonthlyCalendarData(st, now)
  entries = calData["entries"] as List
  calType = "{calData['calType']}"
  isHijri = calType != "greg"
  calTitle = "{calData['title']}"
  calRange = "{calData['rangeLine']}"
  calLoc = "{calData['locLabel']}"
  calMethod = "{calData['methodName']}"
  calCity = calData["city"] as Map
  openC = "{st['calCombo'] ?? ''}"

  var out = []

  # 1. Mode + City + Month/Year + Export Controls Card
  var ctrlChildren = [
    ui.row(
      gap: 6.0,
      children: [
        ui.expanded(child: pillButton("هجري", isHijri, pal, "set_cal_type", mkMap([ "type", "hijri" ]))),
        ui.expanded(child: pillButton("ميلادي", not isHijri, pal, "set_cal_type", mkMap([ "type", "greg" ]))),
        if isHijri:
          pillButton("رمضان", (st["calHijriMonth"] as num).toInt() == 9, pal, "cal_jump_ramadan", mkMap([])),
        ui.box(
          bg: pal["surfaceAlt"],
          radius: 12.0,
          paddingH: 10.0,
          paddingV: 8.0,
          borderColor: pal["border"],
          borderWidth: 1.0,
          onTap: "cal_current_month",
          child: ui.text("الحالي", size: 11.4, bold: true, color: pal["accent"])
        )
      ]
    )
  ]

  # City Selector ComboBox (independent of alarm city!)
  cityOpen = openC == "city"
  var cityBoxKids = [
    ui.box(
      bg: if cityOpen: pal["accentSoft"] else: pal["surfaceAlt"],
      radius: 14.0,
      paddingH: 12.0,
      paddingV: 10.0,
      borderColor: if cityOpen: pal["accent"] else: pal["border"],
      borderWidth: 1.0,
      onTap: "cal_toggle_combo",
      payload: mkMap([ "id", "city" ]),
      child: ui.row(
        align: "spaceBetween",
        crossAlign: "center",
        children: [
          ui.row(
            gap: 8.0,
            crossAlign: "center",
            children: [
              ui.icon("location", size: 17.0, color: pal["accent"]),
              ui.column(
                crossAlign: "start",
                gap: 1.0,
                children: [
                  ui.text("المدينة", size: 10.4, color: pal["sub"]),
                  ui.text(calLoc, size: 13.0, bold: true, color: pal["text"], maxLines: 1)
                ]
              )
            ]
          ),
          ui.icon(if cityOpen: "expand_less" else: "expand_more", size: 20.0, color: pal["accent"])
        ]
      )
    )
  ]

  if cityOpen:
    cQuery = "{st['calCitySearch'] ?? ''}".trim()
    cityBoxKids.add(ui.textField(
      "بحث عن مدينة",
      value: "{st['calCitySearch'] ?? ''}",
      hint: "خان يونس، مكة، القدس...",
      onChanged: "cal_search_city"
    ))
    var pickRows = []
    if cQuery.isEmpty:
      isOwnSel = "{st['calCityId'] ?? ''}".isEmpty
      pickRows.add(ui.box(
        bg: if isOwnSel: pal["accentSoft"] else: pal["surface"],
        radius: 10.0,
        paddingH: 11.0,
        paddingV: 8.0,
        borderColor: if isOwnSel: pal["accent"] else: pal["border"],
        borderWidth: 1.0,
        onTap: "cal_select_city",
        payload: mkMap([ "id", "" ]),
        child: ui.row(
          align: "spaceBetween",
          crossAlign: "center",
          children: [
            ui.expanded(child: ui.text("موقعي الحالي ({st['cityName']})", size: 12.4, bold: isOwnSel, color: if isOwnSel: pal["accent"] else: pal["text"], maxLines: 1)),
            if isOwnSel:
              ui.icon("check", size: 16.0, color: pal["accent"])
          ]
        )
      ))
    allCities = cityCatalog()
    var shown = 0
    for c in allCities:
      cName = "{c['name']}"
      cCountry = "{c['country']}"
      cId = "{c['id']}"
      matched = cQuery.isEmpty or cName.contains(cQuery) or cCountry.contains(cQuery)
      if matched and shown < 10:
        isSel = "{st['calCityId'] ?? ''}" == cId
        pickRows.add(ui.box(
          bg: if isSel: pal["accentSoft"] else: pal["surface"],
          radius: 10.0,
          paddingH: 11.0,
          paddingV: 8.0,
          borderColor: if isSel: pal["accent"] else: pal["border"],
          borderWidth: 1.0,
          onTap: "cal_select_city",
          payload: mkMap([ "id", cId ]),
          child: ui.row(
            align: "spaceBetween",
            crossAlign: "center",
            children: [
              ui.expanded(child: ui.text("{cName} · {cCountry}", size: 12.4, bold: isSel, color: if isSel: pal["accent"] else: pal["text"], maxLines: 1)),
              if isSel:
                ui.icon("check", size: 16.0, color: pal["accent"])
            ]
          )
        ))
        shown += 1
    if shown == 0:
      pickRows.add(ui.text("لا توجد نتائج", size: 11.5, color: pal["sub"]))
    cityBoxKids.add(ui.column(crossAlign: "stretch", gap: 5.0, children: pickRows))

  ctrlChildren.add(ui.column(crossAlign: "stretch", gap: 6.0, children: cityBoxKids))

  # Month & Year Native Dropdowns + Prev/Next Arrows
  curM = if isHijri: (st["calHijriMonth"] as num).toInt() else: (st["calGregMonth"] as num).toInt()
  curY = if isHijri: (st["calHijriYear"] as num).toInt() else: (st["calGregYear"] as num).toInt()
  var monthDdOpts = []
  var mi = 1
  while mi <= 12:
    mLbl = if isHijri: hijriMonthNameAr(mi) else: gregMonthAr(mi)
    monthDdOpts.add(mkMap([ "value", mi, "title", mLbl ]))
    mi += 1
  var yearDdOpts = []
  var yi = curY - 2
  while yi <= curY + 5:
    yearDdOpts.add(mkMap([ "value", yi, "title", "{yi}" ]))
    yi += 1

  ctrlChildren.add(ui.row(
    gap: 6.0,
    crossAlign: "center",
    children: [
      ui.box(
        bg: pal["surfaceAlt"],
        radius: 12.0,
        padding: 10.0,
        borderColor: pal["border"],
        borderWidth: 1.0,
        onTap: "cal_prev_month",
        child: ui.icon("chevron_right", size: 20.0, color: pal["text"])
      ),
      ui.expanded(
        flex: 3,
        child: ui.dropdown(
          title: "الشهر",
          value: curM,
          options: monthDdOpts,
          dense: true,
          bg: pal["surfaceAlt"],
          menuColor: pal["surface"],
          borderColor: pal["border"],
          accentColor: pal["accent"],
          textColor: pal["text"],
          subColor: pal["sub"],
          onChanged: "cal_select_month"
        )
      ),
      ui.expanded(
        flex: 2,
        child: ui.dropdown(
          title: "السنة",
          value: curY,
          options: yearDdOpts,
          dense: true,
          bg: pal["surfaceAlt"],
          menuColor: pal["surface"],
          borderColor: pal["border"],
          accentColor: pal["accent"],
          textColor: pal["text"],
          subColor: pal["sub"],
          onChanged: "cal_select_year"
        )
      ),
      ui.box(
        bg: pal["surfaceAlt"],
        radius: 12.0,
        padding: 10.0,
        borderColor: pal["border"],
        borderWidth: 1.0,
        onTap: "cal_next_month",
        child: ui.icon("chevron_left", size: 20.0, color: pal["text"])
      )
    ]
  ))
  ctrlChildren.add(ui.text("{calRange} · {calMethod}", size: 11.0, color: pal["sub"], align: "center", maxLines: 1))

  ctrlChildren.add(actionBtn("تصدير الرزنامة كصورة", "share", pal["accent"], "#FFFFFF", pal["accent"], "share_monthly_calendar", mkMap([])))

  out.add(ui.box(
    bg: pal["surface"],
    radius: 20.0,
    padding: 13.0,
    borderColor: pal["border"],
    borderWidth: 1.0,
    child: ui.column(crossAlign: "stretch", gap: 10.0, children: ctrlChildren)
  ))

  # 2. Full Monthly Timetable Card
  var tableRows = [
    ui.box(
      bg: pal["heroA"],
      radius: 12.0,
      paddingH: 6.0,
      paddingV: 8.0,
      borderColor: pal["ornament"],
      borderWidth: 1.0,
      child: ui.row(
        crossAlign: "center",
        children: [
          ui.expanded(flex: 2, child: ui.text("اليوم", size: 10.6, bold: true, color: "#FDE68A", align: "center", maxLines: 1)),
          ui.expanded(flex: 1, child: ui.text("فجر", size: 10.4, bold: true, color: "#FDE68A", align: "center", maxLines: 1)),
          ui.expanded(flex: 1, child: ui.text("شروق", size: 10.4, bold: true, color: "#FDE68A", align: "center", maxLines: 1)),
          ui.expanded(flex: 1, child: ui.text("ظهر", size: 10.4, bold: true, color: "#FDE68A", align: "center", maxLines: 1)),
          ui.expanded(flex: 1, child: ui.text("عصر", size: 10.4, bold: true, color: "#FDE68A", align: "center", maxLines: 1)),
          ui.expanded(flex: 1, child: ui.text("مغرب", size: 10.4, bold: true, color: "#FDE68A", align: "center", maxLines: 1)),
          ui.expanded(flex: 1, child: ui.text("عشاء", size: 10.4, bold: true, color: "#FDE68A", align: "center", maxLines: 1))
        ]
      )
    )
  ]

  var rIdx = 0
  for e in entries:
    isFri = e["isFriday"] == true
    isTod = e["isToday"] == true
    rowBg = if isFri: pal["goldSoft"] else if isTod: pal["accentSoft"] else if rIdx % 2 == 0: pal["surface"] else: pal["surfaceAlt"]
    rowBorder = if isFri: pal["gold"] else if isTod: pal["accent"] else: "#00000000"
    pDay = if isHijri: "{e['hD']}" else: "{e['gD']}"
    sDate = if isHijri: "{e['gD']}/{e['gM']}" else: "{e['hD']}/{e['hM']}"
    dayColor = if isFri: pal["gold"] else if isTod: pal["accent"] else: pal["text"]
    tColor = if isFri or isTod: pal["text"] else: pal["text"]
    tableRows.add(ui.box(
      bg: rowBg,
      radius: 9.0,
      paddingH: 5.0,
      paddingV: 6.0,
      borderColor: rowBorder,
      borderWidth: if isFri or isTod: 1.0 else: 0.0,
      child: ui.row(
        crossAlign: "center",
        children: [
          ui.expanded(
            flex: 2,
            child: ui.column(
              crossAlign: "center",
              gap: 1.0,
              children: [
                ui.text("{pDay} {e['wdShort']}", size: 10.4, bold: true, color: dayColor, align: "center", maxLines: 1),
                ui.text(ltr(sDate), size: 9.0, color: pal["sub"], align: "center", maxLines: 1)
              ]
            )
          ),
          ui.expanded(flex: 1, child: ui.text(formatPrayerHourCompact((e["fajr"] as num).toDouble(), u12), size: 10.0, bold: isFri or isTod, color: tColor, align: "center", maxLines: 1)),
          ui.expanded(flex: 1, child: ui.text(formatPrayerHourCompact((e["sunrise"] as num).toDouble(), u12), size: 10.0, color: pal["sub"], align: "center", maxLines: 1)),
          ui.expanded(flex: 1, child: ui.text(formatPrayerHourCompact((e["dhuhr"] as num).toDouble(), u12), size: 10.0, bold: isFri or isTod, color: tColor, align: "center", maxLines: 1)),
          ui.expanded(flex: 1, child: ui.text(formatPrayerHourCompact((e["asr"] as num).toDouble(), u12), size: 10.0, bold: isFri or isTod, color: tColor, align: "center", maxLines: 1)),
          ui.expanded(flex: 1, child: ui.text(formatPrayerHourCompact((e["maghrib"] as num).toDouble(), u12), size: 10.0, bold: isFri or isTod, color: tColor, align: "center", maxLines: 1)),
          ui.expanded(flex: 1, child: ui.text(formatPrayerHourCompact((e["isha"] as num).toDouble(), u12), size: 10.0, bold: isFri or isTod, color: tColor, align: "center", maxLines: 1))
        ]
      )
    ))
    rIdx += 1

  out.add(ui.box(
    bg: pal["surface"],
    radius: 18.0,
    padding: 8.0,
    borderColor: pal["border"],
    borderWidth: 1.0,
    child: ui.column(crossAlign: "stretch", gap: 3.0, children: tableRows)
  ))

  return out

# =============================================================================
# 10. MAIN RENDERING ENGINE (ISLAMIC HERITAGE + 4 CLOCKS + ANIMATED TABS)
# =============================================================================
render(st: Map) -> Map:
  ensureState(st)
  pal = paletteFor("{st['theme']}")
  now = DateTime.now()

  if st["showOnboarding"] == true:
    return renderOnboardingWizard(st, pal, now)

  nowMs = now.millisecondsSinceEpoch
  tzEff = (st["tz"] as num).toDouble() + (if st["dst"] == true: 1.0 else: 0.0)
  cityNow = DateTime.fromMillisecondsSinceEpoch(nowMs + (tzEff * 3600000.0).round(), isUtc: true)
  dayOff = (st["dayOffset"] as num).toInt()
  viewDate = DateTime.fromMillisecondsSinceEpoch(cityNow.millisecondsSinceEpoch + dayOff * 86400000, isUtc: true)

  lat = (st["lat"] as num).toDouble()
  lng = (st["lng"] as num).toDouble()
  u12 = st["use12h"] == true
  hijriOff = (st["hijriOffset"] as num).toInt()

  todayTimes = computePrayerHours(cityNow.year, cityNow.month, cityNow.day, lat, lng, tzEff, "{st['method']}", st["hanafi"] == true, (st["adjMin"] as num).toDouble())
  viewTimes = if dayOff == 0: todayTimes else: computePrayerHours(viewDate.year, viewDate.month, viewDate.day, lat, lng, tzEff, "{st['method']}", st["hanafi"] == true, (st["adjMin"] as num).toDouble())

  nowSec = cityNow.hour * 3600 + cityNow.minute * 60 + cityNow.second
  nowH = nowSec / 3600.0
  qiblaDeg = computeQiblaDeg(lat, lng)
  qiblaDir = qiblaCardinalAr(qiblaDeg)
  kaabaKm = computeDistanceToKaabaKm(lat, lng)

  pList = [
    mkMap([ "key", "fajr", "name", "الفجر", "sub", "أذان الفجر الصادق", "icon", "wb_twilight", "tint", "#6366F1", "hour", (viewTimes["fajr"] as num).toDouble(), "todayHour", (todayTimes["fajr"] as num).toDouble() ]),
    mkMap([ "key", "sunrise", "name", "الشروق", "sub", "طلوع الشمس", "icon", "wb_sunny", "tint", "#F59E0B", "hour", (viewTimes["sunrise"] as num).toDouble(), "todayHour", (todayTimes["sunrise"] as num).toDouble() ]),
    mkMap([ "key", "dhuhr", "name", "الظهر", "sub", "زوال الشمس", "icon", "light_mode", "tint", "#EA580C", "hour", (viewTimes["dhuhr"] as num).toDouble(), "todayHour", (todayTimes["dhuhr"] as num).toDouble() ]),
    mkMap([ "key", "asr", "name", "العصر", "sub", if st["hanafi"] == true: "المذهب الحنفي" else: "مذهب الجمهور", "icon", "schedule", "tint", "#D97706", "hour", (viewTimes["asr"] as num).toDouble(), "todayHour", (todayTimes["asr"] as num).toDouble() ]),
    mkMap([ "key", "maghrib", "name", "المغرب", "sub", "غروب الشمس", "icon", "nights_stay", "tint", "#E11D48", "hour", (viewTimes["maghrib"] as num).toDouble(), "todayHour", (todayTimes["maghrib"] as num).toDouble() ]),
    mkMap([ "key", "isha", "name", "العشاء", "sub", "غياب الشفق", "icon", "bedtime", "tint", "#0D9488", "hour", (viewTimes["isha"] as num).toDouble(), "todayHour", (todayTimes["isha"] as num).toDouble() ])
  ]

  var nextKey = "fajr"
  var nextName = "الفجر"
  var nextTimeStr = formatPrayerHour((todayTimes["fajr"] as num).toDouble(), u12)
  var remSec = 0
  var prevSec = ((todayTimes["isha"] as num).toDouble() * 3600.0).round() - 86400
  var nextSec = ((todayTimes["fajr"] as num).toDouble() * 3600.0).round() + 86400
  var foundNext = false

  for idx in 0..<pList.length:
    item = pList[idx]
    pSec = ((item["todayHour"] as num).toDouble() * 3600.0).round()
    if pSec > nowSec and not foundNext:
      foundNext = true
      nextKey = "{item['key']}"
      nextName = "{item['name']}"
      nextTimeStr = formatPrayerHour((item["todayHour"] as num).toDouble(), u12)
      remSec = pSec - nowSec
      nextSec = pSec
      if idx > 0:
        prevSec = ((pList[idx - 1]["todayHour"] as num).toDouble() * 3600.0).round()
      else:
        prevSec = ((todayTimes["isha"] as num).toDouble() * 3600.0).round() - 86400

  if not foundNext:
    nextKey = "fajr"
    nextName = "الفجر (غداً)"
    nextTimeStr = formatPrayerHour((todayTimes["fajr"] as num).toDouble(), u12)
    remSec = ((todayTimes["fajr"] as num).toDouble() * 3600.0).round() + 86400 - nowSec
    prevSec = ((todayTimes["isha"] as num).toDouble() * 3600.0).round()
    nextSec = ((todayTimes["fajr"] as num).toDouble() * 3600.0).round() + 86400

  var spanSec = nextSec - prevSec
  if spanSec <= 0:
    spanSec = 3600
  var progressFrac = (nowSec - prevSec) / spanSec
  if progressFrac < 0.0:
    progressFrac = 0.0
  if progressFrac > 1.0:
    progressFrac = 1.0
  pctInt = (progressFrac * 100.0).round()

  hijriView = formatHijriDate(viewDate.year, viewDate.month, viewDate.day, hijriOff)
  gregView = "{weekdayAr(viewDate.weekday)} · {viewDate.day} {gregMonthAr(viewDate.month)} {viewDate.year}"
  tzSign = if tzEff >= 0.0: "+" else: ""
  coordsLabel = ltr("UTC{tzSign}{tzEff.toStringAsFixed(0)} · {lat.toStringAsFixed(2)}°N, {lng.toStringAsFixed(2)}°E")
  curTab = (st["tab"] as num).toInt()
  needsSetup = (st["alarmsPermGranted"] != true) or (st["notifPermGranted"] != true) or (st["batteryUnrestricted"] != true)
  liveClockStr = formatLiveClock(cityNow, u12)
  remHms = formatDurationHms(remSec)

  var bodyWidgets = []

  # ===========================================================================
  # TAB 0: ISLAMIC HERITAGE PRAYER TIMES + 4 ANIMATED CLOCKS + MONTHLY CALENDAR
  # ===========================================================================
  if curTab == 0:
    isMonthly = "{st['timesView'] ?? 'daily'}" == "monthly"
    bodyWidgets.add(ui.row(
      gap: 8.0,
      children: [
        ui.expanded(child: pillButton("اليومي", not isMonthly, pal, "set_times_view", mkMap([ "view", "daily" ]))),
        ui.expanded(child: pillButton("الرزنامة الشهرية", isMonthly, pal, "set_times_view", mkMap([ "view", "monthly" ])))
      ]
    ))
  if curTab == 0 and "{st['timesView'] ?? 'daily'}" == "monthly":
    for mw in renderMonthlyCalendarWidgets(st, pal, now, u12):
      bodyWidgets.add(mw)
  else if curTab == 0:
    cStyle = "{st['clockStyle']}"
    var clockVisual = ui.box(
      bg: "#2605110E",
      radius: 18.0,
      padding: 14.0,
      borderColor: "#44FDE68A",
      borderWidth: 1.0,
      child: ui.column(
        crossAlign: "stretch",
        gap: 9.0,
        children: [
          ui.row(
            align: "spaceBetween",
            crossAlign: "center",
            children: [
              ui.column(
                crossAlign: "start",
                gap: 2.0,
                children: [
                  ui.text("الصلاة القادمة", size: 11.2, color: "#A7F3D0"),
                  ui.text(nextName, size: 22.0, bold: true, color: "#FFFFFF")
                ]
              ),
              ui.column(
                crossAlign: "end",
                gap: 2.0,
                children: [
                  ui.text("توقيت {st['cityName']} {liveClockStr}", size: 11.2, bold: true, color: "#FDE68A"),
                  ui.text(remHms, size: 25.0, bold: true, color: "#FFFFFF")
                ]
              )
            ]
          ),
          ui.progress(value: progressFrac, tone: "warning"),
          ui.row(
            align: "spaceBetween",
            children: [
              ui.text("الموعد {nextTimeStr} · انقضى {pctInt}%", size: 10.8, color: "#CCFBF1"),
              ui.text(if (st["scheduledCount"] as num).toInt() > 0: "7 أيام نشط ({st['scheduledCount']})" else: alertModeNameAr("{st['alertMode']}"), size: 10.8, bold: true, color: "#FDE68A")
            ]
          )
        ]
      )
    )

    if cStyle == "analog":
      clockVisual = ui.box(
        bg: "#2605110E",
        radius: 18.0,
        padding: 12.0,
        borderColor: "#44FDE68A",
        borderWidth: 1.0,
        child: ui.row(
          crossAlign: "center",
          gap: 10.0,
          children: [
            ui.box(width: 156.0, height: 156.0, align: "center", bg: "#00000000", child: buildAnalogIslamicClockCanvas(cityNow, pal)),
            ui.expanded(child: ui.column(
              crossAlign: "start",
              gap: 6.0,
              children: [
                ui.text("الساعة الآن", size: 10.8, color: "#A7F3D0"),
                ui.text(liveClockStr, size: 14.5, bold: true, color: "#FDE68A"),
                ui.text("القادمة: {nextName}", size: 16.5, bold: true, color: "#FFFFFF"),
                ui.text("المتبقي {remHms}", size: 15.5, bold: true, color: "#FDE68A"),
                ui.text("الأذان: {nextTimeStr}", size: 11.2, color: "#CCFBF1"),
                ui.progress(value: progressFrac, tone: "warning")
              ]
            ))
          ]
        )
      )
    else if cStyle == "orbital":
      clockVisual = ui.box(
        bg: "#2605110E",
        radius: 18.0,
        padding: 10.0,
        borderColor: "#44FDE68A",
        borderWidth: 1.0,
        child: ui.column(
          crossAlign: "center",
          gap: 6.0,
          children: [
            buildOrbitalClockCanvas(cityNow, progressFrac, remHms, nextName, pal),
            ui.text("الساعة الآن {liveClockStr} · موعد {nextName} {nextTimeStr}", size: 11.2, bold: true, color: "#CCFBF1", align: "center")
          ]
        )
      )
    else if cStyle == "crescent":
      clockVisual = ui.box(
        bg: "#2605110E",
        radius: 18.0,
        padding: 12.0,
        borderColor: "#44FDE68A",
        borderWidth: 1.0,
        child: ui.row(
          crossAlign: "center",
          gap: 12.0,
          children: [
            ui.box(width: 138.0, height: 138.0, align: "center", bg: "#00000000", child: buildCrescentMedallionCanvas(cityNow, pal)),
            ui.expanded(child: ui.column(
              crossAlign: "start",
              gap: 5.0,
              children: [
                ui.text(liveClockStr, size: 14.0, bold: true, color: "#FDE68A"),
                ui.text(remHms, size: 22.0, bold: true, color: "#FFFFFF"),
                ui.text("المتبقي لـ {nextName}", size: 12.4, bold: true, color: "#A7F3D0"),
                ui.text("موعد الأذان: {nextTimeStr}", size: 11.0, color: "#CCFBF1"),
                ui.progress(value: progressFrac, tone: "warning")
              ]
            ))
          ]
        )
      )

    heroCard = ui.box(
      gradient: [pal["heroA"], pal["heroB"], pal["heroC"]],
      radius: 26.0,
      padding: 14.0,
      borderColor: pal["ornament"],
      borderWidth: 1.2,
      shadowColor: pal["heroA"],
      shadowBlur: 18.0,
      child: ui.column(
        crossAlign: "stretch",
        gap: 10.0,
        children: [
          buildIslamicArtHeroHeader(st, pal, hijriView, gregView, coordsLabel),
          ui.transition(
            routeKey: "clock_{cStyle}",
            type: "fadeThrough",
            durationMs: 300,
            child: clockVisual
          ),
          ui.row(
            gap: 5.0,
            children: [
              ui.expanded(child: heroChip("رقمية", cStyle == "digital", "set_clock_style", mkMap([ "style", "digital" ]))),
              ui.expanded(child: heroChip("عقارب", cStyle == "analog", "set_clock_style", mkMap([ "style", "analog" ]))),
              ui.expanded(child: heroChip("مدارية", cStyle == "orbital", "set_clock_style", mkMap([ "style", "orbital" ]))),
              ui.expanded(child: heroChip("هلالية", cStyle == "crescent", "set_clock_style", mkMap([ "style", "crescent" ])))
            ]
          ),
          ui.row(
            gap: 6.0,
            children: [
              ui.expanded(child: ui.box(
                bg: "#18FFFFFF",
                radius: 12.0,
                padding: 8.0,
                borderColor: "#26FDE68A",
                borderWidth: 0.8,
                child: ui.column(
                  crossAlign: "center",
                  gap: 2.0,
                  children: [
                    ui.text("الإمساك", size: 10.2, color: "#A7F3D0"),
                    ui.text(formatPrayerHour((viewTimes["imsak"] as num).toDouble(), u12), size: 11.4, bold: true, color: "#FFFFFF", maxLines: 1)
                  ]
                )
              )),
              ui.expanded(child: ui.box(
                bg: "#18FFFFFF",
                radius: 12.0,
                padding: 8.0,
                borderColor: "#26FDE68A",
                borderWidth: 0.8,
                child: ui.column(
                  crossAlign: "center",
                  gap: 2.0,
                  children: [
                    ui.text("الضحى", size: 10.2, color: "#FDE68A"),
                    ui.text(formatPrayerHour((viewTimes["duha"] as num).toDouble(), u12), size: 11.4, bold: true, color: "#FFFFFF", maxLines: 1)
                  ]
                )
              )),
              ui.expanded(child: ui.box(
                bg: "#18FFFFFF",
                radius: 12.0,
                padding: 8.0,
                borderColor: "#26FDE68A",
                borderWidth: 0.8,
                child: ui.column(
                  crossAlign: "center",
                  gap: 2.0,
                  children: [
                    ui.text("منتصف الليل", size: 9.8, color: "#A7F3D0", maxLines: 1),
                    ui.text(formatPrayerHour((viewTimes["midnight"] as num).toDouble(), u12), size: 11.4, bold: true, color: "#FFFFFF", maxLines: 1)
                  ]
                )
              )),
              ui.expanded(child: ui.box(
                bg: "#18FFFFFF",
                radius: 12.0,
                padding: 8.0,
                borderColor: "#26FDE68A",
                borderWidth: 0.8,
                child: ui.column(
                  crossAlign: "center",
                  gap: 2.0,
                  children: [
                    ui.text("الثلث الأخير", size: 9.8, color: "#FDE68A", maxLines: 1),
                    ui.text(formatPrayerHour((viewTimes["lastThird"] as num).toDouble(), u12), size: 11.4, bold: true, color: "#FFFFFF", maxLines: 1)
                  ]
                )
              ))
            ]
          )
        ]
      )
    )
    bodyWidgets.add(heroCard)

    if needsSetup:
      bodyWidgets.add(ui.box(
        bg: pal["warnBg"],
        radius: 16.0,
        padding: 12.0,
        borderColor: pal["warn"],
        borderWidth: 1.2,
        onTap: "open_alerts",
        child: ui.row(
          crossAlign: "center",
          gap: 10.0,
          children: [
            ui.icon("notifications", size: 22.0, color: pal["warn"]),
            ui.expanded(child: ui.text("تفعيل الأذان بالخلفية", size: 13.0, bold: true, color: pal["text"])),
            ui.icon("left", size: 20.0, color: pal["warn"])
          ]
        )
      ))

    dayTitle = if dayOff == 0: "مواقيت اليوم" else if dayOff == 1: "مواقيت غداً" else if dayOff == -1: "مواقيت الأمس" else if dayOff > 0: "بعد {dayOff} يوم" else: "قبل {-dayOff} يوم"
    bodyWidgets.add(ui.box(
      bg: pal["surface"],
      radius: 17.0,
      padding: 10.0,
      borderColor: pal["border"],
      borderWidth: 1.1,
      child: ui.row(
        align: "spaceBetween",
        crossAlign: "center",
        gap: 8.0,
        children: [
          ui.box(
            bg: pal["surfaceAlt"],
            radius: 11.0,
            padding: 8.0,
            onTap: "day_prev",
            child: ui.icon("right", size: 20.0, color: pal["accent"])
          ),
          ui.expanded(child: ui.column(
            crossAlign: "center",
            gap: 2.0,
            children: [
              ui.text("{dayTitle} · {hijriView}", size: 12.8, bold: true, color: pal["text"], maxLines: 1),
              ui.text("طول النهار: {formatDurationHmAr((viewTimes['daylight'] as num).toDouble())}", size: 11.0, color: pal["sub"])
            ]
          )),
          if dayOff != 0:
            ui.box(
              bg: pal["accentSoft"],
              radius: 10.0,
              px: 9.0,
              py: 6.0,
              onTap: "day_today",
              child: ui.text("اليوم", size: 11.2, bold: true, color: pal["accent"])
            ),
          ui.box(
            bg: pal["surfaceAlt"],
            radius: 11.0,
            padding: 8.0,
            onTap: "day_next",
            child: ui.icon("left", size: 20.0, color: pal["accent"])
          )
        ]
      )
    ))

    var prayerCards = []
    for item in pList:
      k = "{item['key']}"
      isNext = dayOff == 0 and k == nextKey
      pHour = (item["hour"] as num).toDouble()
      pStr = formatPrayerHour(pHour, u12)
      alertOn = isPrayerAlertEnabled(st, k)
      tint = "{item['tint']}"
      pPassed = dayOff == 0 and (pHour * 3600.0) < nowSec

      cardBg = if isNext: pal["accentSoft"] else: pal["surface"]
      cardBorder = if isNext: pal["gold"] else: pal["border"]

      prayerCards.add(ui.box(
        bg: cardBg,
        radius: 18.0,
        padding: 12.0,
        borderColor: cardBorder,
        borderWidth: if isNext: 1.8 else: 1.0,
        shadowColor: if isNext: pal["gold"] else: "#0D000000",
        shadowBlur: if isNext: 10.0 else: 4.0,
        child: ui.row(
          align: "spaceBetween",
          crossAlign: "center",
          gap: 10.0,
          children: [
            ui.box(
              bg: if isNext: pal["accent"] else: pal["surfaceAlt"],
              radius: 13.0,
              padding: 10.0,
              borderColor: if isNext: pal["gold"] else: pal["border"],
              borderWidth: 0.9,
              child: ui.icon("{item['icon']}", size: 21.0, color: if isNext: "#FDE68A" else: tint)
            ),
            ui.expanded(child: ui.row(
              gap: 6.0,
              crossAlign: "center",
              children: [
                ui.text("{item['name']}", size: 15.8, bold: true, color: if pPassed: pal["sub"] else: pal["text"]),
                if isNext:
                  ui.box(
                    bg: pal["gold"],
                    radius: 8.0,
                    px: 7.0,
                    py: 3.0,
                    child: ui.text("القادمة", size: 10.0, bold: true, color: "#FFFFFF")
                  )
              ]
            )),
            ui.text(pStr, size: 17.5, bold: true, color: if isNext: pal["accent"] else if pPassed: pal["sub"] else: pal["text"]),
            ui.box(
              bg: if alertOn: pal["okBg"] else: pal["surfaceAlt"],
              radius: 11.0,
              padding: 8.0,
              borderColor: if alertOn: pal["ok"] else: pal["border"],
              borderWidth: 1.0,
              onTap: "quick_toggle_prayer",
              payload: mkMap([ "prayer", k ]),
              child: ui.icon(if alertOn: "notifications" else: "notifications_off", size: 18.0, color: if alertOn: pal["ok"] else: pal["sub"])
            )
          ]
        )
      ))

    bodyWidgets.add(ui.column(crossAlign: "stretch", gap: 9.0, children: prayerCards))
    bodyWidgets.add(islamicDivider(pal))

    isNightNow = nowH < (todayTimes["sunrise"] as num).toDouble() or nowH > (todayTimes["maghrib"] as num).toDouble()
    bodyWidgets.add(ui.box(
      bg: pal["surface"],
      radius: 20.0,
      padding: 14.0,
      borderColor: pal["border"],
      borderWidth: 1.1,
      child: ui.column(
        crossAlign: "stretch",
        gap: 10.0,
        children: [
          ui.row(
            align: "spaceBetween",
            crossAlign: "center",
            children: [
              ui.row(
                gap: 6.0,
                crossAlign: "center",
                children: [
                  ui.icon("wb_sunny", size: 18.0, color: pal["gold"]),
                  ui.text("مسار الشمس", size: 14.0, bold: true, color: pal["text"])
                ]
              ),
              ui.box(
                bg: pal["accentSoft"],
                radius: 10.0,
                px: 9.0,
                py: 5.0,
                onTap: "open_qibla",
                child: ui.row(
                  gap: 4.0,
                  crossAlign: "center",
                  children: [
                    ui.icon("explore", size: 15.0, color: pal["accent"]),
                    ui.text("القبلة {ltr(qiblaDeg.toStringAsFixed(0) + '°')}", size: 11.2, bold: true, color: pal["accent"])
                  ]
                )
              )
            ]
          ),
          buildSolarArcCanvas((todayTimes["sunrise"] as num).toDouble(), (todayTimes["maghrib"] as num).toDouble(), nowH, isNightNow, pal),
          ui.row(
            align: "spaceBetween",
            children: [
              ui.text("الشروق {formatPrayerHour((todayTimes['sunrise'] as num).toDouble(), u12)}", size: 11.2, color: pal["sub"]),
              ui.text("للكعبة {ltr(kaabaKm.toString() + ' كم')}", size: 11.2, bold: true, color: pal["accent"]),
              ui.text("الغروب {formatPrayerHour((todayTimes['maghrib'] as num).toDouble(), u12)}", size: 11.2, color: pal["sub"])
            ]
          )
        ]
      )
    ))

    wList = dailyWisdomList()
    wItem = wList[((st["wisdomIdx"] as num).toInt() + now.day) % wList.length]
    bodyWidgets.add(ui.box(
      bg: pal["surface"],
      radius: 20.0,
      padding: 15.0,
      borderColor: pal["gold"],
      borderWidth: 1.0,
      onTap: "next_wisdom",
      child: ui.column(
        crossAlign: "stretch",
        gap: 6.0,
        children: [
          ui.text("{wItem['txt']}", size: 14.0, bold: true, color: pal["text"]),
          ui.text("{wItem['src']}", size: 11.0, color: pal["sub"])
        ]
      )
    ))

    bodyWidgets.add(ui.row(
      gap: 8.0,
      children: [
        ui.expanded(child: actionBtn("مشاركة المواقيت", "share", pal["accent"], "#FFFFFF", pal["accent"], "share_times", mkMap([]))),
        ui.expanded(child: actionBtn(if st["adhanPlaying"] == true: "إيقاف الصوت" else: "سماع الأذان", if st["adhanPlaying"] == true: "stop" else: "volume_up", pal["surface"], pal["accent"], pal["border"], if st["adhanPlaying"] == true: "stop_adhan_now" else: "play_adhan_now", mkMap([])))
      ]
    ))

  # ===========================================================================
  # TAB 1: LIVE QIBLA COMPASS + HAPTIC TASBIH CIRCLE + HAPTIC ADHKAR
  # ===========================================================================
  else if curTab == 1:
    hasLive = st["sensorsPermGranted"] == true and st["hasCompassReading"] == true
    activeHeading = if hasLive: (st["compassHeading"] as num).toDouble() else: (st["manualHeading"] as num).toDouble()
    angDiff = signedAngleDiff(qiblaDeg, activeHeading)
    isAligned = angDiff.abs() <= 7.0
    turnHint = if isAligned: "باتجاه القبلة ✓" else if angDiff > 0.0: "يميناً {ltr(angDiff.abs().toStringAsFixed(0) + '°')}" else: "يساراً {ltr(angDiff.abs().toStringAsFixed(0) + '°')}"

    bodyWidgets.add(ui.box(
      bg: pal["surface"],
      radius: 22.0,
      padding: 16.0,
      borderColor: if isAligned: pal["ok"] else: pal["gold"],
      borderWidth: if isAligned: 1.8 else: 1.1,
      shadowColor: if isAligned: pal["ok"] else: "#0D000000",
      shadowBlur: 10.0,
      child: ui.column(
        crossAlign: "stretch",
        gap: 12.0,
        children: [
          ui.row(
            align: "spaceBetween",
            crossAlign: "center",
            children: [
              ui.row(
                gap: 7.0,
                crossAlign: "center",
                children: [
                  ui.icon("explore", size: 22.0, color: pal["accent"]),
                  ui.text("بوصلة القبلة", size: 15.5, bold: true, color: pal["text"])
                ]
              ),
              ui.box(
                bg: if hasLive: pal["okBg"] else: pal["accentSoft"],
                radius: 11.0,
                px: 10.0,
                py: 7.0,
                onTap: "enable_compass",
                child: ui.row(
                  gap: 4.0,
                  crossAlign: "center",
                  children: [
                    ui.icon(if hasLive: "sensors" else: "target", size: 15.0, color: if hasLive: pal["ok"] else: pal["accent"]),
                    ui.text(if hasLive: "نشط" else: "تفعيل", size: 11.2, bold: true, color: if hasLive: pal["ok"] else: pal["accent"])
                  ]
                )
              )
            ]
          ),
          buildLiveQiblaCompassCanvas(qiblaDeg, activeHeading, isAligned, pal),
          ui.box(
            bg: if isAligned: pal["okBg"] else: pal["surfaceAlt"],
            radius: 14.0,
            padding: 11.0,
            borderColor: if isAligned: pal["ok"] else: pal["border"],
            borderWidth: 1.0,
            child: ui.row(
              align: "center",
              crossAlign: "center",
              gap: 7.0,
              children: [
                ui.icon(if isAligned: "verified" else: "navigation", size: 18.0, color: if isAligned: pal["ok"] else: pal["gold"]),
                ui.text(turnHint, size: 13.0, bold: true, color: if isAligned: pal["ok"] else: pal["text"])
              ]
            )
          ),
          ui.row(
            gap: 8.0,
            children: [
              ui.expanded(child: ui.box(
                bg: pal["surfaceAlt"],
                radius: 13.0,
                padding: 10.0,
                child: ui.column(
                  crossAlign: "center",
                  gap: 2.0,
                  children: [
                    ui.text("زاوية القبلة", size: 10.8, color: pal["sub"]),
                    ui.text("{ltr(qiblaDeg.toStringAsFixed(1) + '°')} {qiblaDir}", size: 13.0, bold: true, color: pal["accent"])
                  ]
                )
              )),
              ui.expanded(child: ui.box(
                bg: pal["surfaceAlt"],
                radius: 13.0,
                padding: 10.0,
                child: ui.column(
                  crossAlign: "center",
                  gap: 2.0,
                  children: [
                    ui.text("المسافة للكعبة", size: 10.8, color: pal["sub"]),
                    ui.text("{ltr(kaabaKm.toString())} كم", size: 13.0, bold: true, color: pal["gold"])
                  ]
                )
              ))
            ]
          ),
          if not hasLive:
            ui.slider(value: activeHeading, min: 0.0, max: 359.0, activeColor: pal["accent"], onChanged: "set_manual_heading")
        ]
      )
    ))

    bodyWidgets.add(islamicDivider(pal))

    tPhrases = tasbihPhrases()
    tIdx = (st["tasbihIdx"] as num).toInt() % tPhrases.length
    tCount = (st["tasbihCount"] as num).toInt()
    tTarg = (st["tasbihTarget"] as num).toInt()
    tTotal = (st["tasbihTotal"] as num).toInt()

    var phrasePills = []
    for pIdx in 0..<tPhrases.length:
      phrasePills.add(pillButton("{tPhrases[pIdx]}", pIdx == tIdx, pal, "tasbih_phrase", mkMap([ "idx", pIdx ])))

    bodyWidgets.add(ui.box(
      bg: pal["surface"],
      radius: 22.0,
      padding: 16.0,
      borderColor: pal["gold"],
      borderWidth: 1.1,
      child: ui.column(
        crossAlign: "stretch",
        gap: 11.0,
        children: [
          ui.row(
            align: "spaceBetween",
            crossAlign: "center",
            children: [
              ui.row(
                gap: 7.0,
                crossAlign: "center",
                children: [
                  ui.icon("spa", size: 21.0, color: pal["accent"]),
                  ui.text("المسبحة", size: 15.0, bold: true, color: pal["text"])
                ]
              ),
              ui.box(
                bg: pal["goldSoft"],
                radius: 10.0,
                px: 9.0,
                py: 5.0,
                child: ui.text("المجموع: {ltr(tTotal.toString())}", size: 11.2, bold: true, color: pal["gold"])
              )
            ]
          ),
          ui.text("{tPhrases[tIdx]}", size: 17.5, bold: true, color: pal["accent"], align: "center"),
          buildTasbihRingWidget(tCount, tTarg, pal),
          ui.row(
            gap: 8.0,
            children: [
              ui.expanded(child: actionBtn("سبّح (+1)", "touch_app", pal["accent"], "#FFFFFF", pal["accent"], "tasbih_tap", mkMap([]))),
              ui.box(
                bg: pal["surfaceAlt"],
                radius: 14.0,
                px: 13.0,
                py: 10.5,
                borderColor: pal["border"],
                borderWidth: 1.0,
                onTap: "tasbih_reset",
                child: ui.row(
                  gap: 4.0,
                  crossAlign: "center",
                  children: [
                    ui.icon("refresh", size: 16.0, color: pal["sub"]),
                    ui.text("تصفير", size: 12.0, bold: true, color: pal["sub"])
                  ]
                )
              )
            ]
          ),
          ui.row(
            gap: 6.0,
            children: [
              ui.expanded(child: pillButton("33", tTarg == 33, pal, "tasbih_target", mkMap([ "target", 33 ]))),
              ui.expanded(child: pillButton("99", tTarg == 99, pal, "tasbih_target", mkMap([ "target", 99 ]))),
              ui.expanded(child: pillButton("100", tTarg == 100, pal, "tasbih_target", mkMap([ "target", 100 ]))),
              ui.expanded(child: pillButton("مفتوح", tTarg == 0, pal, "tasbih_target", mkMap([ "target", 0 ])))
            ]
          ),
          ui.row(wrap: true, gap: 6.0, children: phrasePills)
        ]
      )
    ))

    bodyWidgets.add(islamicDivider(pal))

    aCat = "{st['adhkarCat']}"
    doneMap = st["adhkarDone"] as Map
    var dhikrCards = []
    for dk in adhkarCatalog(aCat):
      dId = "{dk['id']}"
      dTarg = (dk["target"] as num).toInt()
      dCur = (doneMap[dId] as num?)?.toInt() ?? 0
      dDone = dCur >= dTarg
      dFrac = if dTarg > 0: dCur / dTarg else: 1.0
      dhikrCards.add(ui.box(
        bg: if dDone: pal["okBg"] else: pal["surfaceAlt"],
        radius: 16.0,
        padding: 12.0,
        borderColor: if dDone: pal["ok"] else: pal["border"],
        borderWidth: 1.1,
        onTap: "tap_dhikr",
        payload: mkMap([ "id", dId, "target", dTarg ]),
        child: ui.row(
          crossAlign: "center",
          gap: 11.0,
          children: [
            ui.expanded(child: ui.column(
              crossAlign: "stretch",
              gap: 6.0,
              children: [
                ui.text("{dk['txt']}", size: 13.6, bold: true, color: pal["text"]),
                ui.progress(value: if dFrac > 1.0: 1.0 else: dFrac, tone: if dDone: "success" else: "primary")
              ]
            )),
            ui.box(
              width: 56.0,
              height: 56.0,
              circle: true,
              align: "center",
              bg: if dDone: pal["ok"] else: pal["accent"],
              borderColor: if dDone: "#A7F3D0" else: pal["gold"],
              borderWidth: 2.0,
              shadowColor: if dDone: pal["ok"] else: pal["accent"],
              shadowBlur: 8.0,
              onTap: "tap_dhikr",
              payload: mkMap([ "id", dId, "target", dTarg ]),
              child: ui.column(
                mainSize: "min",
                crossAlign: "center",
                gap: 1.0,
                children: [
                  ui.text(if dDone: "✓" else: ltr("{dCur}"), size: 16.5, bold: true, color: "#FFFFFF"),
                  ui.text(if dDone: "تمّ" else: ltr("/{dTarg}"), size: 9.8, bold: true, color: "#FDE68A")
                ]
              )
            )
          ]
        )
      ))

    bodyWidgets.add(ui.box(
      bg: pal["surface"],
      radius: 22.0,
      padding: 15.0,
      borderColor: pal["border"],
      borderWidth: 1.1,
      child: ui.column(
        crossAlign: "stretch",
        gap: 10.0,
        children: [
          ui.row(
            gap: 7.0,
            crossAlign: "center",
            children: [
              ui.icon("menu_book", size: 21.0, color: pal["accent"]),
              ui.text("الأذكار", size: 15.0, bold: true, color: pal["text"])
            ]
          ),
          ui.row(
            gap: 6.0,
            children: [
              ui.expanded(child: pillButton("الصباح", aCat == "morning", pal, "set_adhkar_cat", mkMap([ "cat", "morning" ]))),
              ui.expanded(child: pillButton("المساء", aCat == "evening", pal, "set_adhkar_cat", mkMap([ "cat", "evening" ]))),
              ui.expanded(child: pillButton("بعد الصلاة", aCat == "after_prayer", pal, "set_adhkar_cat", mkMap([ "cat", "after_prayer" ]))),
              ui.expanded(child: pillButton("النوم", aCat == "sleep", pal, "set_adhkar_cat", mkMap([ "cat", "sleep" ])))
            ]
          ),
          ui.column(crossAlign: "stretch", gap: 8.0, children: dhikrCards)
        ]
      )
    ))

  # ===========================================================================
  # TAB 2: BACKGROUND ADHAN, VOICES & TAKBIR
  # ===========================================================================
  else if curTab == 2:
    notifOk = st["notifPermGranted"] == true
    alarmsOk = st["alarmsPermGranted"] == true
    battOk = st["batteryUnrestricted"] == true
    schedCnt = (st["scheduledCount"] as num).toInt()
    schedOk = schedCnt > 0

    bodyWidgets.add(ui.box(
      bg: pal["surface"],
      radius: 20.0,
      padding: 15.0,
      borderColor: pal["gold"],
      borderWidth: 1.1,
      shadowColor: "#0D000000",
      shadowBlur: 6.0,
      child: ui.column(
        crossAlign: "stretch",
        gap: 12.0,
        children: [
          ui.row(
            align: "spaceBetween",
            crossAlign: "center",
            children: [
              ui.row(
                gap: 7.0,
                crossAlign: "center",
                children: [
                  ui.icon("verified", size: 20.0, color: pal["accent"]),
                  ui.text("الأذان بالخلفية", size: 15.0, bold: true, color: pal["text"])
                ]
              ),
              ui.box(
                bg: pal["accentSoft"],
                radius: 10.0,
                px: 10.0,
                py: 6.0,
                onTap: "check_all_status",
                child: ui.row(
                  gap: 4.0,
                  crossAlign: "center",
                  children: [
                    ui.icon("refresh", size: 15.0, color: pal["accent"]),
                    ui.text("فحص", size: 11.5, bold: true, color: pal["accent"])
                  ]
                )
              )
            ]
          ),
          ui.row(
            gap: 8.0,
            children: [
              ui.expanded(child: statusTile("الإشعارات", if notifOk: "مفعّلة" else: "تفعيل", "notifications", notifOk, pal, "request_notif_perm")),
              ui.expanded(child: statusTile("المنبّهات", if alarmsOk: "مفعّلة" else: "تفعيل", "alarm", alarmsOk, pal, "request_alarms_perm"))
            ]
          ),
          ui.row(
            gap: 8.0,
            children: [
              ui.expanded(child: statusTile("البطارية", if battOk: "بدون قيود" else: "تفعيل", "power", battOk, pal, "request_battery_opt")),
              ui.expanded(child: statusTile("{st['cityName']}", if schedOk: "نشط ({schedCnt})" else: "تحديث", "verified", schedOk, pal, "schedule_today"))
            ]
          )
        ]
      )
    ))

    voice = "{st['adhanVoice']}"
    bodyWidgets.add(ui.box(
      bg: pal["surface"],
      radius: 20.0,
      padding: 15.0,
      borderColor: pal["border"],
      borderWidth: 1.0,
      child: ui.column(
        crossAlign: "stretch",
        gap: 11.0,
        children: [
          ui.row(
            gap: 7.0,
            crossAlign: "center",
            children: [
              ui.icon("volume_up", size: 20.0, color: pal["accent"]),
              ui.text("صوت الأذان", size: 14.8, bold: true, color: pal["text"])
            ]
          ),
          ui.row(
            gap: 6.0,
            children: [
              ui.expanded(child: pillButton("الشيخ أحمد العمادي", voice == "imadi", pal, "set_adhan_voice", mkMap([ "voice", "imadi" ]))),
              ui.expanded(child: pillButton("الشيخ ماجد الهمذاني", voice == "hamathani", pal, "set_adhan_voice", mkMap([ "voice", "hamathani" ])))
            ]
          ),
          ui.row(
            gap: 8.0,
            children: [
              ui.expanded(child: actionBtn("أذان كامل", "volume_up", pal["accent"], "#FFFFFF", pal["accent"], "play_adhan_now", mkMap([ "variant", "full" ]))),
              ui.expanded(child: actionBtn("تكبير", "play", pal["goldSoft"], pal["gold"], pal["gold"], "play_adhan_now", mkMap([ "variant", "takbir" ]))),
              ui.expanded(child: actionBtn("إيقاف", "stop", pal["dangerBg"], pal["danger"], pal["danger"], "stop_adhan_now", mkMap([])))
            ]
          ),
          actionBtn("تجربة بعد 10 ثوانٍ", "alarm", pal["heroB"], "#FFFFFF", pal["gold"], "test_adhan_10s", mkMap([]))
        ]
      )
    ))

    mode = "{st['alertMode']}"
    bodyWidgets.add(ui.box(
      bg: pal["surface"],
      radius: 20.0,
      padding: 15.0,
      borderColor: pal["border"],
      borderWidth: 1.0,
      child: ui.column(
        crossAlign: "stretch",
        gap: 12.0,
        children: [
          ui.switchTile(
            "الأذان التلقائي",
            value: st["alertsMaster"] == true,
            activeColor: pal["accent"],
            onChanged: "toggle_master_alert"
          ),
          ui.text("نمط التنبيه", size: 12.8, bold: true, color: pal["text"]),
          ui.row(
            gap: 6.0,
            children: [
              ui.expanded(child: pillButton("أذان كامل", mode == "adhan", pal, "set_alert_mode", mkMap([ "mode", "adhan" ]))),
              ui.expanded(child: pillButton("تكبير", mode == "takbir", pal, "set_alert_mode", mkMap([ "mode", "takbir" ])))
            ]
          ),
          ui.row(
            gap: 6.0,
            children: [
              ui.expanded(child: pillButton("تنبيه صامت", mode == "silent", pal, "set_alert_mode", mkMap([ "mode", "silent" ]))),
              ui.expanded(child: pillButton("تذكير مسبق فقط", mode == "pre_only", pal, "set_alert_mode", mkMap([ "mode", "pre_only" ])))
            ]
          ),
          ui.switchTile(
            "تذكير مسبق ({st['leadMin']} دقيقة)",
            value: st["preReminder"] == true,
            activeColor: pal["accent"],
            onChanged: "toggle_pre_reminder"
          ),
          if st["preReminder"] == true:
            ui.slider(
              value: (st["leadMin"] as num).toDouble(),
              min: 5.0,
              max: 30.0,
              divisions: 25,
              activeColor: pal["accent"],
              onChanged: "set_lead_min",
              onChangeEnd: "commit_lead_min"
            ),
          actionBtn("إشعار تجريبي", "notifications", pal["surfaceAlt"], pal["text"], pal["border"], "test_notify", mkMap([]))
        ]
      )
    ))

    var alertRows = []
    for item in pList:
      k = "{item['key']}"
      alertRows.add(ui.switchTile(
        "{item['name']}",
        subtitle: "{formatPrayerHour((item['todayHour'] as num).toDouble(), u12)}",
        value: isPrayerAlertEnabled(st, k),
        activeColor: pal["accent"],
        onChanged: "toggle_prayer_alert",
        payload: mkMap([ "prayer", k ])
      ))

    bodyWidgets.add(ui.box(
      bg: pal["surface"],
      radius: 20.0,
      padding: 14.0,
      borderColor: pal["border"],
      borderWidth: 1.0,
      child: ui.column(
        crossAlign: "stretch",
        gap: 4.0,
        children: [
          ui.text("تنبيهات الصلوات", size: 14.5, bold: true, color: pal["text"]),
          ui.column(crossAlign: "stretch", gap: 2.0, children: alertRows)
        ]
      )
    ))

  # ===========================================================================
  # TAB 3: LIVE PREVIEW + NATIVE DROPDOWN SETTINGS & SEARCHABLE LOCATION
  # ===========================================================================
  else:
    locMode = "{st['locMode']}"
    locLabel = formatLocationLabel(st)
    mCode = "{st['method']}"
    hOff = (st["hijriOffset"] as num).toInt()
    curAdj = (st["adjMin"] as num).toInt()
    th = "{st['theme']}"
    cs = "{st['clockStyle']}"
    tr = "{st['tabTransition']}"

    # --- Card 0: Live Instant Prayer Times Preview (Updates immediately!) ---
    bodyWidgets.add(ui.box(
      bg: pal["heroA"],
      radius: 20.0,
      padding: 13.0,
      borderColor: pal["ornament"],
      borderWidth: 1.2,
      child: ui.column(
        crossAlign: "stretch",
        gap: 9.0,
        children: [
          ui.row(
            align: "spaceBetween",
            crossAlign: "center",
            children: [
              ui.expanded(child: ui.text("{locLabel} · {hijriView}", size: 12.2, bold: true, color: "#FDE68A", maxLines: 1)),
              ui.text("{methodMeta(mCode)['name']}", size: 10.4, color: "#A7F3D0", maxLines: 1)
            ]
          ),
          ui.row(
            gap: 6.0,
            children: [
              ui.expanded(child: ui.box(
                bg: "#1FFFFFFF",
                radius: 11.0,
                paddingV: 7.0,
                paddingH: 4.0,
                child: ui.column(
                  crossAlign: "center",
                  gap: 2.0,
                  children: [
                    ui.text("الفجر", size: 10.2, color: "#A7F3D0"),
                    ui.text(formatPrayerHour((todayTimes["fajr"] as num).toDouble(), u12), size: 12.0, bold: true, color: "#FFFFFF", maxLines: 1)
                  ]
                )
              )),
              ui.expanded(child: ui.box(
                bg: "#1FFFFFFF",
                radius: 11.0,
                paddingV: 7.0,
                paddingH: 4.0,
                child: ui.column(
                  crossAlign: "center",
                  gap: 2.0,
                  children: [
                    ui.text("الشروق", size: 10.2, color: "#FDE68A"),
                    ui.text(formatPrayerHour((todayTimes["sunrise"] as num).toDouble(), u12), size: 12.0, bold: true, color: "#FFFFFF", maxLines: 1)
                  ]
                )
              )),
              ui.expanded(child: ui.box(
                bg: "#1FFFFFFF",
                radius: 11.0,
                paddingV: 7.0,
                paddingH: 4.0,
                child: ui.column(
                  crossAlign: "center",
                  gap: 2.0,
                  children: [
                    ui.text("الظهر", size: 10.2, color: "#A7F3D0"),
                    ui.text(formatPrayerHour((todayTimes["dhuhr"] as num).toDouble(), u12), size: 12.0, bold: true, color: "#FFFFFF", maxLines: 1)
                  ]
                )
              ))
            ]
          ),
          ui.row(
            gap: 6.0,
            children: [
              ui.expanded(child: ui.box(
                bg: "#1FFFFFFF",
                radius: 11.0,
                paddingV: 7.0,
                paddingH: 4.0,
                child: ui.column(
                  crossAlign: "center",
                  gap: 2.0,
                  children: [
                    ui.text("العصر", size: 10.2, color: "#FDE68A"),
                    ui.text(formatPrayerHour((todayTimes["asr"] as num).toDouble(), u12), size: 12.0, bold: true, color: "#FFFFFF", maxLines: 1)
                  ]
                )
              )),
              ui.expanded(child: ui.box(
                bg: "#1FFFFFFF",
                radius: 11.0,
                paddingV: 7.0,
                paddingH: 4.0,
                child: ui.column(
                  crossAlign: "center",
                  gap: 2.0,
                  children: [
                    ui.text("المغرب", size: 10.2, color: "#A7F3D0"),
                    ui.text(formatPrayerHour((todayTimes["maghrib"] as num).toDouble(), u12), size: 12.0, bold: true, color: "#FFFFFF", maxLines: 1)
                  ]
                )
              )),
              ui.expanded(child: ui.box(
                bg: "#1FFFFFFF",
                radius: 11.0,
                paddingV: 7.0,
                paddingH: 4.0,
                child: ui.column(
                  crossAlign: "center",
                  gap: 2.0,
                  children: [
                    ui.text("العشاء", size: 10.2, color: "#FDE68A"),
                    ui.text(formatPrayerHour((todayTimes["isha"] as num).toDouble(), u12), size: 12.0, bold: true, color: "#FFFFFF", maxLines: 1)
                  ]
                )
              ))
            ]
          )
        ]
      )
    ))

    # --- Card 1: Location (Auto GPS vs. Searchable Manual City Picker) ---
    var locChildren = [
      ui.row(
        align: "spaceBetween",
        crossAlign: "center",
        children: [
          ui.row(
            gap: 7.0,
            crossAlign: "center",
            children: [
              ui.icon("location", size: 20.0, color: pal["accent"]),
              ui.text("الموقع", size: 14.8, bold: true, color: pal["text"])
            ]
          ),
          ui.box(
            bg: pal["accentSoft"],
            radius: 10.0,
            px: 9.0,
            py: 4.5,
            child: ui.text(locLabel, size: 11.4, bold: true, color: pal["accent"], maxLines: 1)
          )
        ]
      ),
      ui.row(
        gap: 6.0,
        children: [
          ui.expanded(child: pillButton("تلقائي (GPS)", locMode == "auto", pal, "set_loc_mode", mkMap([ "mode", "auto" ]))),
          ui.expanded(child: pillButton("يدوي (بحث)", locMode != "auto", pal, "set_loc_mode", mkMap([ "mode", "manual" ])))
        ]
      )
    ]

    if locMode == "auto":
      locChildren.add(actionBtn("تحديث الموقع (GPS)", "target", pal["accent"], "#FFFFFF", pal["accent"], "detect_gps", mkMap([])))
    else:
      qRaw = "{st['cityQuery']}".trim()
      qLow = qRaw.toLowerCase()
      locChildren.add(ui.textField("بحث عن مدينة", value: "{st['cityQuery']}", hint: "خان يونس، القدس، عمّان...", onChanged: "search_city"))
      var matchedRows = []
      var shownCnt = 0
      for c in cityCatalog():
        cName = "{c['name']}"
        cCountry = "{c['country']}"
        cId = "{c['id']}"
        isMatch = qLow.isEmpty or cName.toLowerCase().contains(qLow) or cCountry.toLowerCase().contains(qLow) or cId.toLowerCase().contains(qLow)
        if isMatch and shownCnt < 6:
          isSel = cId == "{st['cityId']}"
          matchedRows.add(ui.box(
            bg: if isSel: pal["accentSoft"] else: pal["surfaceAlt"],
            radius: 11.0,
            px: 12.0,
            py: 9.0,
            borderColor: if isSel: pal["accent"] else: pal["border"],
            borderWidth: if isSel: 1.2 else: 0.7,
            onTap: "select_city",
            payload: mkMap([ "id", cId ]),
            child: ui.row(
              align: "spaceBetween",
              crossAlign: "center",
              children: [
                ui.expanded(child: ui.text("{cName} · {cCountry}", size: 12.6, bold: isSel, color: if isSel: pal["accent"] else: pal["text"], maxLines: 1)),
                if isSel:
                  ui.icon("check", size: 17.0, color: pal["accent"])
              ]
            )
          ))
          shownCnt += 1
      if matchedRows.isEmpty:
        locChildren.add(ui.text("لا توجد نتائج", size: 11.5, color: pal["sub"]))
      else:
        locChildren.add(ui.column(crossAlign: "stretch", gap: 5.0, children: matchedRows))
      showCoords = st["showCustomCoords"] == true
      locChildren.add(ui.box(
        bg: pal["surfaceAlt"],
        radius: 11.0,
        px: 11.0,
        py: 8.0,
        borderColor: pal["border"],
        borderWidth: 0.8,
        onTap: "toggle_custom_coords",
        child: ui.row(
          align: "spaceBetween",
          crossAlign: "center",
          children: [
            ui.text("إحداثيات مخصصة", size: 11.8, bold: true, color: pal["sub"]),
            ui.box(
              bg: "#00000000",
              rotateDeg: if showCoords: 90.0 else: -90.0,
              rotateDurationMs: 180,
              child: ui.icon("left", size: 16.0, color: pal["sub"])
            )
          ]
        )
      ))
      if showCoords:
        locChildren.add(ui.row(
          gap: 6.0,
          children: [
            ui.expanded(child: ui.textField("العرض", value: "{st['latInput']}", hint: "31.7683", onChanged: "edit_lat")),
            ui.expanded(child: ui.textField("الطول", value: "{st['lngInput']}", hint: "35.2137", onChanged: "edit_lng")),
            ui.expanded(child: ui.textField("UTC", value: "{st['tzInput']}", hint: "2.0", onChanged: "edit_tz"))
          ]
        ))
        locChildren.add(actionBtn("تطبيق", "check", pal["accentSoft"], pal["accent"], pal["accent"], "apply_coords", mkMap([])))

    bodyWidgets.add(ui.box(
      bg: pal["surface"],
      radius: 20.0,
      padding: 15.0,
      borderColor: pal["border"],
      borderWidth: 1.0,
      child: ui.column(crossAlign: "stretch", gap: 10.0, children: locChildren)
    ))

    # --- Card 2: Astronomical Calculation & Hijri Date (Native Dropdowns) ---
    methodDdOpts = [
      mkMap([ "value", "palestine", "title", "فلسطين · دار الإفتاء / المسجد الأقصى" ]),
      mkMap([ "value", "jordan", "title", "الأردن · وزارة الأوقاف" ]),
      mkMap([ "value", "levant", "title", "بلاد الشام · فلكي (18° / 18°)" ]),
      mkMap([ "value", "umm_al_qura", "title", "أم القرى (مكة المكرمة)" ]),
      mkMap([ "value", "egypt", "title", "الهيئة المصرية العامة" ]),
      mkMap([ "value", "mwl", "title", "رابطة العالم الإسلامي" ]),
      mkMap([ "value", "karachi", "title", "جامعة كراتشي" ]),
      mkMap([ "value", "isna", "title", "أمريكا الشمالية (ISNA)" ])
    ]
    madhhabDdOpts = [
      mkMap([ "value", false, "title", "مذهب الجمهور (الشافعي / المالكي / الحنبلي)" ]),
      mkMap([ "value", true, "title", "المذهب الحنفي" ])
    ]
    hijriDdOpts = [
      mkMap([ "value", 0, "title", "بلا تعديل (0)" ]),
      mkMap([ "value", 1, "title", "زيادة يوم (+1)" ]),
      mkMap([ "value", 2, "title", "زيادة يومين (+2)" ]),
      mkMap([ "value", -1, "title", "نقصان يوم (-1)" ]),
      mkMap([ "value", -2, "title", "نقصان يومين (-2)" ])
    ]
    adjDdOpts = [
      mkMap([ "value", 0, "title", "بلا تعديل (0)" ]),
      mkMap([ "value", 1, "title", "+1 دقيقة" ]),
      mkMap([ "value", 2, "title", "+2 دقيقة" ]),
      mkMap([ "value", 5, "title", "+5 دقائق" ]),
      mkMap([ "value", -1, "title", "-1 دقيقة" ]),
      mkMap([ "value", -2, "title", "-2 دقيقة" ]),
      mkMap([ "value", -5, "title", "-5 دقائق" ])
    ]

    bodyWidgets.add(ui.box(
      bg: pal["surface"],
      radius: 20.0,
      padding: 15.0,
      borderColor: pal["border"],
      borderWidth: 1.0,
      child: ui.column(
        crossAlign: "stretch",
        gap: 10.0,
        children: [
          ui.text("الحساب والتقويم", size: 14.8, bold: true, color: pal["text"]),
          ui.dropdown(
            title: "طريقة الحساب",
            value: mCode,
            options: methodDdOpts,
            bg: pal["surfaceAlt"],
            menuColor: pal["surface"],
            borderColor: pal["border"],
            accentColor: pal["accent"],
            textColor: pal["text"],
            subColor: pal["sub"],
            onChanged: "set_method"
          ),
          ui.dropdown(
            title: "مذهب العصر",
            value: st["hanafi"] == true,
            options: madhhabDdOpts,
            bg: pal["surfaceAlt"],
            menuColor: pal["surface"],
            borderColor: pal["border"],
            accentColor: pal["accent"],
            textColor: pal["text"],
            subColor: pal["sub"],
            onChanged: "set_madhhab"
          ),
          ui.dropdown(
            title: "التاريخ الهجري ({hijriView})",
            value: hOff,
            options: hijriDdOpts,
            bg: pal["surfaceAlt"],
            menuColor: pal["surface"],
            borderColor: pal["border"],
            accentColor: pal["accent"],
            textColor: pal["text"],
            subColor: pal["sub"],
            onChanged: "set_hijri_offset"
          ),
          ui.dropdown(
            title: "تعديل الدقائق",
            value: curAdj,
            options: adjDdOpts,
            bg: pal["surfaceAlt"],
            menuColor: pal["surface"],
            borderColor: pal["border"],
            accentColor: pal["accent"],
            textColor: pal["text"],
            subColor: pal["sub"],
            onChanged: "set_adj"
          ),
          ui.switchTile("نظام 12 ساعة (ص / م)", value: u12, activeColor: pal["accent"], onChanged: "toggle_h12"),
          ui.switchTile("التوقيت الصيفي (+1 ساعة)", value: st["dst"] == true, activeColor: pal["accent"], onChanged: "toggle_dst")
        ]
      )
    ))

    # --- Card 3: Appearance, Clock & Transitions (Native Dropdowns) + Guide ---
    normTh = if th == "sky": "dome" else if th == "sand": "andalus" else if th == "night": "qadr" else: th
    themeDdOpts = [
      mkMap([ "value", "emerald", "title", "الزمرد المكي" ]),
      mkMap([ "value", "dome", "title", "قبة الصخرة" ]),
      mkMap([ "value", "andalus", "title", "الرقّ الأندلسي" ]),
      mkMap([ "value", "qadr", "title", "ليلة القدر" ])
    ]
    clockDdOpts = [
      mkMap([ "value", "digital", "title", "رقمية" ]),
      mkMap([ "value", "analog", "title", "عقارب" ]),
      mkMap([ "value", "orbital", "title", "مدارية" ]),
      mkMap([ "value", "crescent", "title", "هلالية" ])
    ]
    transDdOpts = [
      mkMap([ "value", "slide", "title", "انزلاق" ]),
      mkMap([ "value", "curtain", "title", "ستارة" ]),
      mkMap([ "value", "dissolve", "title", "ذوبان" ]),
      mkMap([ "value", "iris", "title", "قزحية" ]),
      mkMap([ "value", "wave", "title", "موجة" ]),
      mkMap([ "value", "flip3d", "title", "تقليب 3D" ])
    ]

    bodyWidgets.add(ui.box(
      bg: pal["surface"],
      radius: 20.0,
      padding: 15.0,
      borderColor: pal["border"],
      borderWidth: 1.0,
      child: ui.column(
        crossAlign: "stretch",
        gap: 10.0,
        children: [
          ui.text("المظهر", size: 14.8, bold: true, color: pal["text"]),
          ui.dropdown(
            title: "السمة",
            value: normTh,
            options: themeDdOpts,
            bg: pal["surfaceAlt"],
            menuColor: pal["surface"],
            borderColor: pal["border"],
            accentColor: pal["accent"],
            textColor: pal["text"],
            subColor: pal["sub"],
            onChanged: "set_theme"
          ),
          ui.dropdown(
            title: "الساعة",
            value: cs,
            options: clockDdOpts,
            bg: pal["surfaceAlt"],
            menuColor: pal["surface"],
            borderColor: pal["border"],
            accentColor: pal["accent"],
            textColor: pal["text"],
            subColor: pal["sub"],
            onChanged: "set_clock_style"
          ),
          ui.dropdown(
            title: "الانتقال",
            value: tr,
            options: transDdOpts,
            bg: pal["surfaceAlt"],
            menuColor: pal["surface"],
            borderColor: pal["border"],
            accentColor: pal["accent"],
            textColor: pal["text"],
            subColor: pal["sub"],
            onChanged: "set_tab_transition"
          ),
          actionBtn("إضافة ودجت للشاشة الرئيسية", "dashboard", pal["accentSoft"], pal["accent"], pal["accent"], "pin_home_widget", mkMap([])),
          actionBtn("الدليل الإرشادي", "auto_awesome", pal["goldSoft"], pal["gold"], pal["gold"], "reopen_onboarding", mkMap([]))
        ]
      )
    ))

  var toastWidgets = []
  toastTxt = "{st['toast']}".trim()
  if toastTxt.isNotEmpty:
    isSuc = "{st['toastTone']}" == "success"
    toastWidgets.add(ui.box(
      bg: if isSuc: pal["okBg"] else: pal["accentSoft"],
      radius: 14.0,
      padding: 11.0,
      borderColor: if isSuc: pal["ok"] else: pal["accent"],
      borderWidth: 1.0,
      child: ui.row(
        crossAlign: "center",
        gap: 8.0,
        children: [
          ui.icon(if isSuc: "check" else: "info", size: 18.0, color: if isSuc: pal["ok"] else: pal["accent"]),
          ui.expanded(child: ui.text(toastTxt, size: 12.2, bold: true, color: pal["text"]))
        ]
      )
    ))

  var tabContentChildren = []
  for tw in toastWidgets:
    tabContentChildren.add(tw)
  for bw in bodyWidgets:
    tabContentChildren.add(bw)

  tabsNav = ui.segmentedTabs(
    key: "pt_main_tabs_v4",
    tabs: [
      mkMap([ "title", "المواقيت", "icon", "mosque" ]),
      mkMap([ "title", "القبلة", "icon", "explore" ]),
      mkMap([ "title", "الأذان", "icon", "notifications" ]),
      mkMap([ "title", "الإعدادات", "icon", "tune" ])
    ],
    activeIndex: curTab,
    onChanged: "set_tab",
    accentColor: pal["accent"],
    bg: pal["surfaceAlt"],
    pillBg: pal["surface"],
    swipeable: true,
    draggable: true,
    transitionType: "{st['tabTransition']}",
    durationMs: 340,
    gap: 12.0,
    body: ui.column(
      crossAlign: "stretch",
      gap: 12.0,
      children: tabContentChildren
    )
  )

  return ui.page(
    title: "مواقيت الصلاة والأذان",
    subtitle: "{st['cityName']} · {pal['name']}",
    rtl: true,
    dark: pal["isDark"] == true,
    bg: pal["bg"],
    body: ui.ticker(
      intervalMs: if curTab == 1: 80 else: 1000,
      running: true,
      onTick: "tick",
      child: ui.column(
        scroll: true,
        padding: 14.0,
        crossAlign: "stretch",
        gap: 10.0,
        children: [tabsNav]
      )
    )
  )

# =============================================================================
# 11. ANDROID HOME SCREEN WIDGET SCHEMA & RESPONSIVE FLUTTER RENDERER
# =============================================================================
homeWidgetConfigSchema() -> Map:
  return mkMap([
    "title", "ودجت مواقيت الصلاة",
    "subtitle", "يعرض الصلوات الخمس والعدّاد التنازلي للصلاة القادمة بتحديث تلقائي",
    "defaultRefreshMinutes", 15,
    "fields", [
      mkMap([
        "key", "theme",
        "label", "المظهر",
        "type", "select",
        "default", "emerald",
        "options", [
          mkMap(["value", "emerald", "label", "زمردي إسلامي"]),
          mkMap(["value", "night", "label", "ليلي ذهبي"]),
          mkMap(["value", "warm", "label", "أندلسي دافئ"]),
          mkMap(["value", "light", "label", "فاتح نقي"])
        ]
      ]),
      mkMap([
        "key", "style",
        "label", "نمط العرض",
        "type", "select",
        "default", "full",
        "options", [
          mkMap(["value", "full", "label", "الصلوات الخمس + العدّاد"]),
          mkMap(["value", "next_only", "label", "الصلاة القادمة فقط"]),
          mkMap(["value", "strip", "label", "شريط أفقي مدمج"])
        ]
      ]),
      mkMap([
        "key", "showHijri",
        "label", "إظهار التاريخ الهجري",
        "type", "bool",
        "default", true
      ]),
      mkMap([
        "key", "showSunrise",
        "label", "إظهار وقت الشروق",
        "type", "bool",
        "default", false
      ]),
      mkMap([
        "key", "refreshMinutes",
        "label", "معدل التحديث التلقائي",
        "type", "select",
        "default", "15",
        "options", [
          mkMap(["value", "5", "label", "كل ٥ دقائق"]),
          mkMap(["value", "15", "label", "كل ١٥ دقيقة"]),
          mkMap(["value", "30", "label", "كل ٣٠ دقيقة"]),
          mkMap(["value", "60", "label", "كل ساعة"])
        ]
      ])
    ]
  ])

formatWidgetRemAr(remSec: int) -> String:
  var s = remSec
  if s < 0:
    s = 0
  totMin = (s + 59) ~/ 60
  h = totMin ~/ 60
  m = totMin % 60
  if h <= 0:
    return "بعد {m} د"
  if m == 0:
    return "بعد {h} س"
  return "بعد {h} س {m} د"

widgetPaletteFor(th: String) -> Map:
  if th == "night":
    return mkMap([
      "isDark", true,
      "grad", ["#070E1F", "#0E1F3D", "#152E54"],
      "border", "#55F5C451",
      "text", "#F8FAFC",
      "sub", "#CBD5E1",
      "gold", "#FDE68A",
      "accent", "#38BDF8",
      "cellBg", "#1AFFFFFF",
      "activeBg", "#38F5C451",
      "activeBorder", "#F5C451",
      "progBg", "#26FFFFFF"
    ])
  if th == "warm":
    return mkMap([
      "isDark", true,
      "grad", ["#2A170A", "#4A2711", "#693818"],
      "border", "#66F5C451",
      "text", "#FFFBEB",
      "sub", "#FDE68A",
      "gold", "#FCD34D",
      "accent", "#F59E0B",
      "cellBg", "#1AFFFFFF",
      "activeBg", "#38F59E0B",
      "activeBorder", "#FCD34D",
      "progBg", "#26FFFFFF"
    ])
  if th == "light":
    return mkMap([
      "isDark", false,
      "grad", ["#FDFBF5", "#F5EFE0"],
      "border", "#C9A86A",
      "text", "#1A1610",
      "sub", "#64563F",
      "gold", "#9A6700",
      "accent", "#0D6B4B",
      "cellBg", "#120D6B4B",
      "activeBg", "#240D6B4B",
      "activeBorder", "#0D6B4B",
      "progBg", "#1E0D6B4B"
    ])
  return mkMap([
    "isDark", true,
    "grad", ["#04261B", "#084231", "#0D5E46"],
    "border", "#66F5C451",
    "text", "#FFFFFF",
    "sub", "#D1FAE5",
    "gold", "#FDE68A",
    "accent", "#34D399",
    "cellBg", "#1AFFFFFF",
    "activeBg", "#36F5C451",
    "activeBorder", "#FDE68A",
    "progBg", "#26FFFFFF"
  ])

renderHomeWidget(st: Map, info: Map) async -> Future<Map>:
  ensureState(st)
  await loadPrefsIfNeeded(st)

  rawCfg = info["config"]
  cfg = if (rawCfg is Map): rawCfg as Map else: mkMap([])
  th = "{cfg['theme'] ?? 'emerald'}"
  style = "{cfg['style'] ?? 'full'}"
  showHijri = cfg["showHijri"] != false
  showSunrise = cfg["showSunrise"] == true
  refMin = int.tryParse("{cfg['refreshMinutes'] ?? '15'}") ?? 15
  if refMin < 1:
    refMin = 15

  wDp = (info["width"] as num? ?? 320.0).toDouble()
  hDp = (info["height"] as num? ?? 160.0).toDouble()
  sizeClass = "{info['sizeClass'] ?? 'medium'}"
  wp = widgetPaletteFor(th)

  now = DateTime.now()
  nowMs = now.millisecondsSinceEpoch
  tzEff = (st["tz"] as num).toDouble() + (if st["dst"] == true: 1.0 else: 0.0)
  cityNow = DateTime.fromMillisecondsSinceEpoch(nowMs + (tzEff * 3600000.0).round(), isUtc: true)
  lat = (st["lat"] as num).toDouble()
  lng = (st["lng"] as num).toDouble()
  u12 = st["use12h"] == true
  hijriOff = (st["hijriOffset"] as num).toInt()
  todayTimes = computePrayerHours(cityNow.year, cityNow.month, cityNow.day, lat, lng, tzEff, "{st['method']}", st["hanafi"] == true, (st["adjMin"] as num).toDouble())
  nowSec = cityNow.hour * 3600 + cityNow.minute * 60 + cityNow.second

  allEntries = [
    mkMap(["key", "fajr", "name", "الفجر", "hour", (todayTimes["fajr"] as num).toDouble()]),
    mkMap(["key", "sunrise", "name", "الشروق", "hour", (todayTimes["sunrise"] as num).toDouble()]),
    mkMap(["key", "dhuhr", "name", "الظهر", "hour", (todayTimes["dhuhr"] as num).toDouble()]),
    mkMap(["key", "asr", "name", "العصر", "hour", (todayTimes["asr"] as num).toDouble()]),
    mkMap(["key", "maghrib", "name", "المغرب", "hour", (todayTimes["maghrib"] as num).toDouble()]),
    mkMap(["key", "isha", "name", "العشاء", "hour", (todayTimes["isha"] as num).toDouble()])
  ]

  var nextKey = "fajr"
  var nextName = "الفجر"
  var nextTimeStr = formatPrayerHour((todayTimes["fajr"] as num).toDouble(), u12)
  var remSec = 0
  var prevSec = ((todayTimes["isha"] as num).toDouble() * 3600.0).round() - 86400
  var nextSec = ((todayTimes["fajr"] as num).toDouble() * 3600.0).round() + 86400
  var foundNext = false

  for idx in 0..<allEntries.length:
    item = allEntries[idx] as Map
    pSec = ((item["hour"] as num).toDouble() * 3600.0).round()
    if pSec > nowSec and not foundNext:
      foundNext = true
      nextKey = "{item['key']}"
      nextName = "{item['name']}"
      nextTimeStr = formatPrayerHour((item["hour"] as num).toDouble(), u12)
      remSec = pSec - nowSec
      nextSec = pSec
      if idx > 0:
        prevSec = (((allEntries[idx - 1] as Map)["hour"] as num).toDouble() * 3600.0).round()
      else:
        prevSec = ((todayTimes["isha"] as num).toDouble() * 3600.0).round() - 86400

  if not foundNext:
    nextKey = "fajr"
    nextName = "الفجر"
    nextTimeStr = formatPrayerHour((todayTimes["fajr"] as num).toDouble(), u12)
    remSec = ((todayTimes["fajr"] as num).toDouble() * 3600.0).round() + 86400 - nowSec
    prevSec = ((todayTimes["isha"] as num).toDouble() * 3600.0).round()
    nextSec = ((todayTimes["fajr"] as num).toDouble() * 3600.0).round() + 86400

  var spanSec = nextSec - prevSec
  if spanSec <= 0:
    spanSec = 3600
  var prog = (nowSec - prevSec) / spanSec
  if prog < 0.0:
    prog = 0.0
  if prog > 1.0:
    prog = 1.0

  remLabel = formatWidgetRemAr(remSec)
  cityName = "{st['cityName']}"
  hijriStr = formatHijriDate(cityNow.year, cityNow.month, cityNow.day, hijriOff)
  gregStr = "{weekdayAr(cityNow.weekday)} · {cityNow.day} {gregMonthAr(cityNow.month)}"
  exactNextPrayerEpochMs = nowMs + (remSec * 1000) + 1500

  var shownPrayers = []
  for it in allEntries:
    m = it as Map
    k = "{m['key']}"
    if k == "sunrise" and not showSunrise:
      continue
    shownPrayers.add(m)

  var tree: Map = mkMap([])

  # 1. SMALL (2x1 / 2x2) OR next_only style: Focused Next Prayer Spotlight
  if sizeClass == "small" or style == "next_only":
    compactH = hDp < 118.0
    var kids = [
      ui.row(mainSize: "max", align: "between", gap: 4.0, children: [
        ui.expanded(
          child: ui.row(mainSize: "max", gap: 3.0, children: [
            ui.icon("mosque", size: if compactH: 11.0 else: 13.0, color: "{wp['gold']}"),
            ui.expanded(
              child: ui.text(cityName, size: if compactH: 9.5 else: 11.0, bold: true, color: "{wp['sub']}", maxLines: 1)
            )
          ])
        ),
        ui.box(
          bg: "{wp['activeBg']}",
          borderColor: "{wp['activeBorder']}",
          borderWidth: 0.9,
          radius: 7.0,
          px: 5.0,
          py: 1.5,
          child: ui.text(remLabel, size: if compactH: 8.5 else: 9.5, bold: true, color: "{wp['gold']}", maxLines: 1)
        )
      ]),
      ui.column(gap: 0.0, crossAlign: "center", children: [
        ui.text(if compactH: nextName else: "الصلاة القادمة · {nextName}", size: if compactH: 10.0 else: 11.5, bold: true, color: "{wp['sub']}", align: "center", maxLines: 1),
        ui.text(ltr(nextTimeStr), size: if compactH: 15.0 else: 22.0, bold: true, color: "{wp['text']}", align: "center", maxLines: 1)
      ]),
      ui.progress(value: prog, color: "{wp['gold']}", bg: "{wp['progBg']}", height: if compactH: 3.5 else: 4.5)
    ]
    if showHijri and hDp >= 130.0:
      kids.add(ui.text(hijriStr, size: 10.0, color: "{wp['sub']}", align: "center", maxLines: 1))
    tree = ui.box(
      gradient: wp["grad"],
      borderColor: "{wp['border']}",
      borderWidth: 1.2,
      radius: if compactH: 16.0 else: 20.0,
      px: if compactH: 9.0 else: 12.0,
      py: if compactH: 6.0 else: 10.0,
      child: ui.column(mainSize: "max", align: "between", crossAlign: "stretch", children: kids)
    )

  # 2. WIDE STRIP (4x1) OR strip style: Compact horizontal 5-prayer bar
  else if sizeClass == "wide" or style == "strip":
    var cols = []
    for it in shownPrayers:
      m = it as Map
      k = "{m['key']}"
      isNx = k == nextKey
      tStr = formatPrayerHour((m["hour"] as num).toDouble(), u12)
      cols.add(
        ui.expanded(
          child: ui.box(
            bg: if isNx: "{wp['activeBg']}" else: "{wp['cellBg']}",
            borderColor: if isNx: "{wp['activeBorder']}" else: "transparent",
            borderWidth: if isNx: 1.0 else: 0.0,
            radius: 9.0,
            px: 2.0,
            py: 4.0,
            child: ui.column(gap: 1.0, crossAlign: "center", children: [
              ui.text("{m['name']}", size: 8.8, bold: true, color: if isNx: "{wp['gold']}" else: "{wp['sub']}", maxLines: 1),
              ui.text(ltr(tStr), size: 9.2, bold: true, color: "{wp['text']}", maxLines: 1)
            ])
          )
        )
      )
    tree = ui.box(
      gradient: wp["grad"],
      borderColor: "{wp['border']}",
      borderWidth: 1.2,
      radius: 18.0,
      px: 9.0,
      py: 7.0,
      child: ui.column(mainSize: "max", align: "between", crossAlign: "stretch", children: [
        ui.row(mainSize: "max", align: "between", gap: 6.0, children: [
          ui.expanded(
            child: ui.row(mainSize: "max", gap: 4.0, children: [
              ui.icon("mosque", size: 12.0, color: "{wp['gold']}"),
              ui.expanded(
                child: ui.text(cityName, size: 10.8, bold: true, color: "{wp['text']}", maxLines: 1)
              )
            ])
          ),
          ui.text("{nextName} {remLabel}", size: 10.0, bold: true, color: "{wp['gold']}", maxLines: 1)
        ]),
        ui.row(gap: 3.5, mainSize: "max", children: cols)
      ])
    )

  # 3. LARGE (4x3 / 4x4): Full Luxury Islamic Dashboard Card
  else if sizeClass == "large":
    var rows = []
    for it in shownPrayers:
      m = it as Map
      k = "{m['key']}"
      isNx = k == nextKey
      tStr = formatPrayerHour((m["hour"] as num).toDouble(), u12)
      rows.add(
        ui.box(
          bg: if isNx: "{wp['activeBg']}" else: "{wp['cellBg']}",
          borderColor: if isNx: "{wp['activeBorder']}" else: "transparent",
          borderWidth: if isNx: 1.1 else: 0.0,
          radius: 10.0,
          px: 10.0,
          py: 5.0,
          child: ui.row(mainSize: "max", align: "between", gap: 6.0, children: [
            ui.expanded(
              child: ui.row(mainSize: "max", gap: 6.0, children: [
                ui.icon(if isNx: "notifications_active" else: "schedule", size: 13.0, color: if isNx: "{wp['gold']}" else: "{wp['sub']}"),
                ui.expanded(
                  child: ui.text("{m['name']}", size: 11.8, bold: true, color: if isNx: "{wp['gold']}" else: "{wp['text']}", maxLines: 1)
                )
              ])
            ),
            ui.text(ltr(tStr), size: 11.8, bold: true, color: if isNx: "{wp['gold']}" else: "{wp['text']}", maxLines: 1)
          ])
        )
      )
    var topSub = if showHijri: "{hijriStr} · {gregStr}" else: gregStr
    tree = ui.box(
      gradient: wp["grad"],
      borderColor: "{wp['border']}",
      borderWidth: 1.3,
      radius: 20.0,
      px: 12.0,
      py: 10.0,
      child: ui.column(mainSize: "max", align: "between", crossAlign: "stretch", children: [
        ui.row(mainSize: "max", align: "between", gap: 8.0, children: [
          ui.expanded(
            child: ui.column(gap: 1.0, crossAlign: "stretch", children: [
              ui.row(mainSize: "max", gap: 5.0, children: [
                ui.icon("mosque", size: 14.0, color: "{wp['gold']}"),
                ui.expanded(
                  child: ui.text(cityName, size: 13.5, bold: true, color: "{wp['text']}", maxLines: 1)
                )
              ]),
              ui.text(topSub, size: 10.0, color: "{wp['sub']}", maxLines: 1)
            ])
          ),
          ui.box(
            bg: "{wp['activeBg']}",
            borderColor: "{wp['activeBorder']}",
            borderWidth: 1.0,
            radius: 11.0,
            px: 8.0,
            py: 4.5,
            child: ui.column(gap: 0.0, crossAlign: "center", children: [
              ui.text(nextName, size: 10.0, bold: true, color: "{wp['gold']}", maxLines: 1),
              ui.text(remLabel, size: 10.8, bold: true, color: "{wp['text']}", maxLines: 1)
            ])
          )
        ]),
        ui.progress(value: prog, color: "{wp['gold']}", bg: "{wp['progBg']}", height: 4.0),
        ui.column(gap: 4.0, crossAlign: "stretch", children: rows)
      ])
    )

  # 4. MEDIUM (4x2 default): Classic Luxury 5-Prayer Grid + Next Countdown Header
  else:
    var cols = []
    for it in shownPrayers:
      m = it as Map
      k = "{m['key']}"
      isNx = k == nextKey
      tStr = formatPrayerHour((m["hour"] as num).toDouble(), u12)
      cols.add(
        ui.expanded(
          child: ui.box(
            bg: if isNx: "{wp['activeBg']}" else: "{wp['cellBg']}",
            borderColor: if isNx: "{wp['activeBorder']}" else: "transparent",
            borderWidth: if isNx: 1.1 else: 0.0,
            radius: 11.0,
            px: 2.0,
            py: 6.5,
            child: ui.column(gap: 2.0, crossAlign: "center", children: [
              ui.text("{m['name']}", size: 9.5, bold: true, color: if isNx: "{wp['gold']}" else: "{wp['sub']}", maxLines: 1),
              ui.text(ltr(tStr), size: 9.8, bold: true, color: "{wp['text']}", maxLines: 1)
            ])
          )
        )
      )
    tree = ui.box(
      gradient: wp["grad"],
      borderColor: "{wp['border']}",
      borderWidth: 1.3,
      radius: 20.0,
      px: 11.0,
      py: 9.0,
      child: ui.column(mainSize: "max", align: "between", crossAlign: "stretch", children: [
        ui.row(mainSize: "max", align: "between", gap: 8.0, children: [
          ui.expanded(
            child: ui.column(gap: 1.0, crossAlign: "stretch", children: [
              ui.row(mainSize: "max", gap: 4.5, children: [
                ui.icon("mosque", size: 14.0, color: "{wp['gold']}"),
                ui.expanded(
                  child: ui.text(cityName, size: 13.0, bold: true, color: "{wp['text']}", maxLines: 1)
                )
              ]),
              if showHijri:
                ui.text(hijriStr, size: 9.8, color: "{wp['sub']}", maxLines: 1)
              else:
                ui.text(gregStr, size: 9.8, color: "{wp['sub']}", maxLines: 1)
            ])
          ),
          ui.box(
            bg: "{wp['activeBg']}",
            borderColor: "{wp['activeBorder']}",
            borderWidth: 1.0,
            radius: 10.0,
            px: 8.0,
            py: 4.5,
            child: ui.column(gap: 0.0, crossAlign: "center", children: [
              ui.text("{nextName} · {ltr(nextTimeStr)}", size: 10.0, bold: true, color: "{wp['gold']}", maxLines: 1),
              ui.text(remLabel, size: 10.5, bold: true, color: "{wp['text']}", maxLines: 1)
            ])
          )
        ]),
        ui.progress(value: prog, color: "{wp['gold']}", bg: "{wp['progBg']}", height: 4.0),
        ui.row(gap: 4.0, mainSize: "max", children: cols)
      ])
    )

  return mkMap([
    "ui", tree,
    "refreshMinutes", refMin,
    "nextUpdateMs", exactNextPrayerEpochMs,
    "rtl", true,
    "isDark", wp["isDark"] == true
  ])
''');

Future<void> main() async {
  const scratch =
      '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13/scratch';

  stdout.writeln(
      'Bundling pub.dev platform-channel shims for Prayer Times Pro Qapp v6.0.0...');
  final pubRes = await bundleQappPubDependencies(
    {
      'shared_preferences': '^2.3.0',
      'flutter_local_notifications': '^17.2.0',
      'geolocator': '^13.0.0',
      'permission_handler': '^11.3.0',
      'share_plus': '^10.0.0',
    },
    offlineFirst: true,
  );

  final v4IconFile = File('$scratch/icon_prayer_times_v4_256.png');
  final iconBytes = (v4IconFile.existsSync()
          ? v4IconFile
          : File('$scratch/icon_prayer_times_256.png'))
      .readAsBytesSync();
  final adhanImadiBytes =
      File('$scratch/audio/adhan_imadi.mp3').readAsBytesSync();
  final adhanHamathaniBytes =
      File('$scratch/audio/adhan_hamathani.mp3').readAsBytesSync();
  final adhanTakbirBytes =
      File('$scratch/audio/adhan_takbir.mp3').readAsBytesSync();
  final bannerEmeraldBytes =
      File('$scratch/prayer_art/banner_emerald.jpg').readAsBytesSync();
  final bannerAndalusBytes =
      File('$scratch/prayer_art/banner_andalus.jpg').readAsBytesSync();
  final bannerQadrBytes =
      File('$scratch/prayer_art/banner_qadr.jpg').readAsBytesSync();
  final bannerDomeBytes =
      File('$scratch/prayer_art/banner_dome.jpg').readAsBytesSync();
  final qiblaMedallionBytes =
      File('$scratch/prayer_art/qibla_medallion.jpg').readAsBytesSync();
  final kp = generateEd25519KeyPair();

  final allCaps = <String>{
    'quds:ui@1',
    'alarms',
    'sensors',
    ...pubRes.autoRequiredCapabilities,
  }.toList()
    ..sort();

  final manifest = QudsAppManifest(
    id: 'org.quds.prayer_times',
    name: 'مواقيت الصلاة والأذان برو',
    nameAr: 'مواقيت الصلاة والأذان برو',
    version: '6.0.0',
    author: 'Quds Team',
    description:
        'Flagship Islamic Prayer Times Pro v6.0: Full Android Home Screen Widget support rendered by Flutter with automatic continuous updates & exact prayer-transition refresh, 4 responsive sizes (2x1, 4x1, 4x2, 4x4), 4 Islamic themes, configurable display modes & Hijri/Sunrise toggles, plus official Palestine & Jordan calculation methods, Monthly Hijri/Gregorian Calendar, Shamsa Qibla compass, 4 animated clocks, and live Adhan alarms.',
    descriptionAr:
        'مواقيت الصلاة والأذان برو v6.0 — يدعم الآن ودجت الشاشة الرئيسية التفاعلي (مرسوم بفلاتر بالكامل، متجاوب مع كل الأحجام 2×1 و4×1 و4×2 و4×4، يتحدث تلقائياً ومستمراً مع كل صلاة، وبإعدادات واضحة للمظهر ونمط العرض والتاريخ الهجري)، مع تقويم فلسطين والأردن الرسمي والرزنامة الشهرية والأذان.',
    category: 'utilities',
    entryPoint: 'main.quds',
    hostType: QudsRuntimeType.ui,
    requiredCapabilities: allCaps,
    optionalCapabilities: const [
      'location.foreground',
      'notifications',
      'alarms',
      'sensors',
    ],
    tags: QudsAppManifest.normalizeTags(
        ['صلاة', 'أذان', 'ودجت', 'رزنامة', 'رمضان', 'مواقيت', 'قبلة', 'إسلامي']),
    iconPath: 'assets/icon.png',
  );

  final allFiles = <String, String>{
    ...pubRes.files,
    'main.quds': prayerTimesMainSource,
  };

  final pkg = QappPackage.build(
    manifest: manifest,
    files: allFiles,
    assets: {
      'assets/adhan_imadi.mp3': adhanImadiBytes,
      'assets/adhan_hamathani.mp3': adhanHamathaniBytes,
      'assets/adhan_takbir.mp3': adhanTakbirBytes,
      'assets/banner_emerald.jpg': bannerEmeraldBytes,
      'assets/banner_andalus.jpg': bannerAndalusBytes,
      'assets/banner_qadr.jpg': bannerQadrBytes,
      'assets/banner_dome.jpg': bannerDomeBytes,
      'assets/qibla_medallion.jpg': qiblaMedallionBytes,
    },
    iconPng: iconBytes,
    includeBytecode: true,
    includeSourceFallback: true,
  );
  final encoded = QappCodec.encode(pkg, signingSeed: kp.seed);
  final outPath = '$scratch/quds_prayer_times_v6.0.0.qapp';
  final latestPath = '$scratch/quds_prayer_times.qapp';
  File(outPath).writeAsBytesSync(encoded);
  File(latestPath).writeAsBytesSync(encoded);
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

  final tmpDir = Directory.systemTemp.createTempSync('prayer_times_v60_verify_');
  try {
    final ws = decoded.package.toWorkspace();
    final requestedCaps = <String>[];
    final hapticStyles = <String>[];
    final richAlarms = <String, Map<String, Object?>>{};
    var cancelAllCalls = 0;
    var scheduleRichCalls = 0;
    var refreshWidgetCalls = 0;
    var pinWidgetCalls = 0;
    Map<String, Object?>? sharedPosterSpec;
    QappHostCapabilityBridge.setPlatformDelegate(
      QappPlatformCapabilityDelegate(
        onHaptic: (style) async {
          hapticStyles.add(style);
          return true;
        },
        onScheduleOsAlarmRich: (pkgId, instId, alarmId, triggerMs, title, body,
            soundPath, stopLabel, repeatDaily, extras) async {
          scheduleRichCalls++;
          richAlarms[alarmId] = {
            'triggerMs': triggerMs,
            'title': title,
            'body': body,
            'soundPath': soundPath,
            ...extras,
          };
          return {'ok': true, 'osScheduled': true};
        },
        onCancelAllOsAlarms: (pkgId) async {
          cancelAllCalls++;
          final n = richAlarms.length;
          richAlarms.clear();
          return n;
        },
        onListOsAlarms: (pkgId) async => [
          for (final e in richAlarms.entries) {'id': e.key, ...e.value},
        ],
        onShareImageCard: (pkgId, workDir, spec) async {
          sharedPosterSpec = spec;
          return {'ok': true, 'shared': true, 'bytes': 123456};
        },
        onRefreshHomeWidgets: (pkgId) async {
          refreshWidgetCalls++;
          return {'ok': true, 'refreshed': true};
        },
        onPinHomeWidget: (pkgId, config) async {
          pinWidgetCalls++;
          return {'ok': true, 'pinned': true};
        },
      ),
    );
    final runner = await QappIsolatedRunner.spawn(
      workspace: ws,
      workDirPath: tmpDir.path,
      deniedCapabilities: const {'alarms', 'notifications'},
      onPermissionRequested: (ev) => requestedCaps.add(ev.capability),
    );
    try {
      // 1. Verify First-Run Onboarding Wizard + automatic permission prompt
      var st = <String, Object?>{};
      final r0 = await runner.render(st);
      if (!r0.ok) throw StateError('Initial render failed: ${r0.error}');
      final initTitle = '${(r0.uiTree as Map?)?['title'] ?? ''}';
      if (!initTitle.contains('الدليل الإرشادي')) {
        throw StateError(
            'Expected first-run onboarding wizard UI, got title="$initTitle"');
      }

      final rOnb1 = await runner.dispatchAction('onb_next', st, {});
      if (!rOnb1.ok) throw StateError('onb_next(1) failed: ${rOnb1.error}');
      st = rOnb1.state ?? st;
      if (st['showOnboarding'] != true || st['onboardStep'] != 1) {
        throw StateError(
            'Expected onboarding step 1, got show=${st['showOnboarding']} step=${st['onboardStep']}');
      }
      final rOnb2 = await runner.dispatchAction('onb_next', st, {});
      if (!rOnb2.ok) throw StateError('onb_next(2) failed: ${rOnb2.error}');
      st = rOnb2.state ?? st;

      final rDeniedPlay = await runner.dispatchAction('play_adhan_now', st, {});
      if (!rDeniedPlay.ok) {
        throw StateError('Denied play_adhan_now failed: ${rDeniedPlay.error}');
      }
      st = rDeniedPlay.state ?? st;
      if (!requestedCaps.contains('alarms')) {
        throw StateError('Expected auto-request for "alarms", got $requestedCaps');
      }
      final rOnb3 = await runner.dispatchAction('onb_next', st, {});
      if (!rOnb3.ok) throw StateError('onb_next(3) failed: ${rOnb3.error}');
      st = rOnb3.state ?? st;
      final rOnbDone = await runner.dispatchAction('onb_next', st, {});
      if (!rOnbDone.ok) throw StateError('onb_next(finish) failed: ${rOnbDone.error}');
      st = rOnbDone.state ?? st;
      if (st['showOnboarding'] == true) {
        throw StateError('Expected onboarding to close after step 4');
      }
      stdout.writeln(
          '  1/7 First-run 4-step guided wizard + auto-permission prompt verified!');

      // 2. Grant permissions & verify location-keyed 7-day rolling schedule + exact Palestine method
      runner.updateDeniedCapabilities(const {});
      final rRes = await runner.dispatchLifecycle(
        QappLifecycleState.resumed,
        state: st,
        reason: 'foreground',
      );
      if (!rRes.ok) throw StateError('onLifecycle(resumed) failed: ${rRes.error}');
      st = rRes.state ?? st;
      final schedCnt = (st['scheduledCount'] as num?)?.toInt() ?? 0;
      if (schedCnt < 40) {
        throw StateError('Expected >= 40 alarms (with live30 countdowns), got $schedCnt');
      }
      final adhanWithAfter = richAlarms.entries.where((e) =>
          e.key.startsWith('p_d') &&
          e.value['afterTimeoutMs'] == 1800000 &&
          '${e.value['afterTitle'] ?? ''}'.isNotEmpty);
      final livePre30 = richAlarms.entries.where((e) =>
          e.key.startsWith('p_live30_') &&
          e.value['liveChronometer'] == true &&
          e.value['chronometerCountDown'] == true &&
          e.value['timeoutMs'] == 1800000);
      if (adhanWithAfter.length < 25 || livePre30.length < 10) {
        throw StateError(
            'Expected >=25 Adhan follow-ups and >=10 live30 countdowns, got ${adhanWithAfter.length} / ${livePre30.length}');
      }
      final keyBefore = '${st['scheduledCityKey']}';
      final rKhan =
          await runner.dispatchAction('select_city', st, {'id': 'khan_yunis'});
      if (!rKhan.ok) throw StateError('select_city(khan_yunis) failed: ${rKhan.error}');
      st = rKhan.state ?? st;
      final keyAfter = '${st['scheduledCityKey']}';
      if (keyBefore == keyAfter ||
          !keyAfter.startsWith('خان يونس|') ||
          st['method'] != 'palestine') {
        throw StateError(
            'Expected palestine method & reschedule for خان يونس, got method=${st['method']} key="$keyAfter"');
      }
      stdout.writeln(
          '  2/7 Official Palestine Awqaf method + 7-day scheduler (${adhanWithAfter.length} post / ${livePre30.length} pre) verified!');

      // 3. Verify pre-reminder slider drag does ZERO alarm cancel/reschedule until commit_lead_min!
      final rPreOn = await runner.dispatchAction('toggle_pre_reminder', st, {'value': true});
      if (!rPreOn.ok) throw StateError('toggle_pre_reminder failed: ${rPreOn.error}');
      st = rPreOn.state ?? st;
      final cancelsBeforeDrag = cancelAllCalls;
      final schedsBeforeDrag = scheduleRichCalls;
      for (final dragVal in [12.0, 14.0, 16.0, 18.0, 20.0]) {
        final rDrag = await runner.dispatchAction('set_lead_min', st, {'value': dragVal});
        if (!rDrag.ok) throw StateError('set_lead_min($dragVal) failed: ${rDrag.error}');
        st = rDrag.state ?? st;
      }
      if (st['leadMin'] != 20) {
        throw StateError('Expected leadMin == 20 after drag, got ${st['leadMin']}');
      }
      if (cancelAllCalls != cancelsBeforeDrag || scheduleRichCalls != schedsBeforeDrag) {
        throw StateError(
            'Regression: set_lead_min rescheduled alarms during drag! cancels=${cancelAllCalls - cancelsBeforeDrag}, scheds=${scheduleRichCalls - schedsBeforeDrag}');
      }
      final rCommit = await runner.dispatchAction('commit_lead_min', st, {'value': 20.0});
      if (!rCommit.ok) throw StateError('commit_lead_min failed: ${rCommit.error}');
      st = rCommit.state ?? st;
      if (cancelAllCalls != cancelsBeforeDrag + 1 || scheduleRichCalls <= schedsBeforeDrag) {
        throw StateError(
            'Expected commit_lead_min to cancel once & reschedule alarms, cancels=${cancelAllCalls - cancelsBeforeDrag}, scheds=${scheduleRichCalls - schedsBeforeDrag}');
      }
      stdout.writeln(
          '  3/7 Pre-reminder slider drag (0 alarm I/O across 5 moves) + commit_lead_min (1 reschedule on release) verified!');

      // 4. Verify Haptic Tasbih & Haptic Adhkar counting reliability
      hapticStyles.clear();
      final rT1 = await runner.dispatchAction('tasbih_tap', st, {});
      st = rT1.state ?? st;
      final rT2 = await runner.dispatchAction('tasbih_tap', st, {});
      st = rT2.state ?? st;
      if (st['tasbihCount'] != 2) {
        throw StateError('Expected tasbihCount == 2, got ${st['tasbihCount']}');
      }
      final rD1 = await runner.dispatchAction(
          'tap_dhikr', st, {'id': 'mo1', 'target': 1});
      st = rD1.state ?? st;
      if (!hapticStyles.contains('light') || !hapticStyles.contains('medium')) {
        throw StateError(
            'Expected light + medium haptic feedback on Tasbih & Adhkar, got $hapticStyles');
      }
      stdout.writeln(
          '  4/7 Tactile Haptic Tasbih & Adhkar counting verified ($hapticStyles)!');

      // 5. Verify Monthly Gregorian & Hijri Calendar Studio (any city + exact Dec 24, 2026 Khan Yunis match!)
      final calSteps = <(String, Map<String, Object?>)>[
        ('set_times_view', {'view': 'monthly'}),
        ('cal_toggle_combo', {'id': 'city'}),
        ('cal_search_city', {'value': 'مكة'}),
        ('cal_select_city', {'id': 'makkah'}),
        ('cal_jump_ramadan', {}),
        ('share_monthly_calendar', {}),
      ];
      for (final (act, pay) in calSteps) {
        final r = await runner.dispatchAction(act, st, pay);
        if (!r.ok || r.uiTree is! Map) {
          throw StateError('Monthly calendar action "$act" failed: ${r.error}');
        }
        st = r.state ?? st;
      }
      if (st['cityId'] != 'khan_yunis') {
        throw StateError('Calendar city selection mutated personal alarm city: ${st['cityId']}');
      }
      final hijriTable = sharedPosterSpec?['table'] as Map?;
      final hijriRows = hijriTable?['rows'] as List?;
      final hijriCols = hijriTable?['columns'] as List?;
      if (hijriTable == null ||
          hijriCols?.length != 9 ||
          hijriCols?[1] != 'هجري' ||
          hijriRows == null ||
          hijriRows.length < 29 ||
          hijriRows.length > 30 ||
          !'${sharedPosterSpec?['subtitle']}'.contains('مكة المكرمة') ||
          !'${sharedPosterSpec?['title']}'.contains('رمضان')) {
        throw StateError('Invalid Hijri monthly poster spec: $sharedPosterSpec');
      }

      // Now switch to Gregorian Dec 2026 for Khan Yunis and verify Dec 24 matches Salatuk 6/6 to the exact minute!
      final gregSteps = <(String, Map<String, Object?>)>[
        ('cal_select_city', {'id': ''}),
        ('set_cal_type', {'type': 'greg'}),
        ('cal_select_month', {'value': 12}),
        ('cal_select_year', {'value': 2026}),
        ('toggle_h12', {'value': false}),
        ('share_monthly_calendar', {}),
        ('toggle_h12', {'value': true}),
        ('cal_next_month', {}),
        ('cal_prev_month', {}),
        ('cal_current_month', {}),
        ('set_times_view', {'view': 'daily'}),
      ];
      for (final (act, pay) in gregSteps) {
        final r = await runner.dispatchAction(act, st, pay);
        if (!r.ok || r.uiTree is! Map) {
          throw StateError('Gregorian calendar action "$act" failed: ${r.error}');
        }
        st = r.state ?? st;
      }
      final gregTable = sharedPosterSpec?['table'] as Map?;
      final gregRows = gregTable?['rows'] as List?;
      final dec24Cells = (gregRows?[23] as Map?)?['cells'] as List?;
      final stripLtr = (Object? o) =>
          '$o'.replaceAll(RegExp('[\u200E\u2066\u2069]'), '').trim();
      final dec24Times = dec24Cells == null
          ? <String>[]
          : [for (var i = 3; i < 9; i++) stripLtr(dec24Cells[i])];
      const expectedSalatuk = ['05:02', '06:33', '11:42', '14:27', '16:51', '18:12'];
      if (dec24Times.join(',') != expectedSalatuk.join(',')) {
        throw StateError(
            'Khan Yunis Dec 24 2026 mismatch! expected=$expectedSalatuk got=$dec24Times');
      }
      stdout.writeln(
          '  5/7 Monthly Calendar + EXACT 6/6 Khan Yunis Dec 24 local timetable match verified: $dec24Times!');

      // 6. Verify Tab 3 native ui.dropdown popup nodes, live preview card, and all actions!
      int countDropdowns(Object? node) {
        if (node is Map) {
          var c = node['type'] == 'dropdown' ? 1 : 0;
          for (final v in node.values) {
            c += countDropdowns(v);
          }
          return c;
        }
        if (node is List) {
          var c = 0;
          for (final item in node) {
            c += countDropdowns(item);
          }
          return c;
        }
        return 0;
      }

      final rTab3 = await runner.dispatchAction('set_tab', st, {'index': 3});
      if (!rTab3.ok) throw StateError('set_tab(3) failed: ${rTab3.error}');
      st = rTab3.state ?? st;
      final ddCount = countDropdowns(rTab3.uiTree);
      if (ddCount != 7) {
        throw StateError('Expected 7 native ui.dropdown controls in Settings Tab 3, got $ddCount');
      }

      final actions = <(String, Map<String, Object?>)>[
        ('set_loc_mode', {'mode': 'manual'}),
        ('search_city', {'value': 'خان'}),
        ('select_city', {'id': 'khan_yunis'}),
        ('toggle_custom_coords', {}),
        ('toggle_custom_coords', {}),
        ('set_loc_mode', {'mode': 'auto'}),
        ('set_method', {'value': 'umm_al_qura'}),
        ('set_method', {'value': 'jordan'}),
        ('set_method', {'value': 'palestine'}),
        ('set_madhhab', {'value': true}),
        ('set_madhhab', {'value': false}),
        ('set_hijri_offset', {'value': 1}),
        ('set_hijri_offset', {'value': 2}),
        ('set_hijri_offset', {'value': -1}),
        ('set_hijri_offset', {'value': -2}),
        ('set_hijri_offset', {'value': 0}),
        ('set_adj', {'value': 2}),
        ('set_adj', {'value': 0}),
        ('toggle_h12', {'value': false}),
        ('toggle_h12', {'value': true}),
        ('toggle_dst', {'value': true}),
        ('toggle_dst', {'value': false}),
        ('set_theme', {'value': 'qadr'}),
        ('set_theme', {'value': 'dome'}),
        ('set_theme', {'value': 'andalus'}),
        ('set_theme', {'value': 'emerald'}),
        ('set_clock_style', {'value': 'orbital'}),
        ('set_clock_style', {'value': 'analog'}),
        ('set_clock_style', {'value': 'crescent'}),
        ('set_clock_style', {'value': 'digital'}),
        ('set_tab_transition', {'value': 'curtain'}),
        ('set_tab_transition', {'value': 'dissolve'}),
        ('set_tab_transition', {'value': 'iris'}),
        ('set_tab_transition', {'value': 'wave'}),
        ('set_tab_transition', {'value': 'flip3d'}),
        ('set_tab_transition', {'value': 'slide'}),
        ('tick', {}),
        ('day_next', {}),
        ('day_prev', {}),
        ('day_today', {}),
        ('next_wisdom', {}),
        ('quick_toggle_prayer', {'prayer': 'sunrise'}),
        ('quick_toggle_prayer', {'prayer': 'sunrise'}),
        ('open_qibla', {}),
        ('enable_compass', {}),
        ('set_manual_heading', {'value': 155.0}),
        ('tasbih_target', {'target': 99}),
        ('tasbih_phrase', {'idx': 1}),
        ('tasbih_reset', {}),
        ('set_adhkar_cat', {'cat': 'evening'}),
        ('tap_dhikr', {'id': 'ev1', 'target': 1}),
        ('set_adhkar_cat', {'cat': 'after_prayer'}),
        ('set_adhkar_cat', {'cat': 'sleep'}),
        ('set_adhkar_cat', {'cat': 'morning'}),
        ('open_alerts', {}),
        ('check_all_status', {}),
        ('request_notif_perm', {}),
        ('request_alarms_perm', {}),
        ('request_battery_opt', {}),
        ('set_adhan_voice', {'voice': 'hamathani'}),
        ('play_adhan_now', {'variant': 'full'}),
        ('play_adhan_now', {'variant': 'takbir'}),
        ('stop_adhan_now', {}),
        ('set_adhan_voice', {'voice': 'imadi'}),
        ('set_alert_mode', {'mode': 'takbir'}),
        ('test_adhan_10s', {}),
        ('set_alert_mode', {'mode': 'adhan'}),
        ('schedule_today', {}),
        ('toggle_master_alert', {'value': true}),
        ('toggle_prayer_alert', {'prayer': 'fajr', 'value': true}),
        ('toggle_pre_reminder', {'value': true}),
        ('set_lead_min', {'value': 15}),
        ('commit_lead_min', {'value': 15}),
        ('test_notify', {}),
        ('snooze_5m', {}),
        ('detect_gps', {}),
        ('select_city', {'id': 'khan_yunis'}),
        ('reopen_onboarding', {}),
        ('onb_skip', {}),
        ('share_times', {}),
        ('pin_home_widget', {}),
        ('set_tab', {'index': 0}),
      ];

      for (final (act, pay) in actions) {
        final res = await runner.dispatchAction(act, st, pay);
        if (!res.ok || res.uiTree is! Map) {
          throw StateError('Action "$act" failed: ${res.error}');
        }
        st = res.state ?? st;
      }

      final rows = sharedPosterSpec?['rows'] as List?;
      final hasHighlight =
          rows?.any((r) => r is Map && (r['highlight'] == true || '${r['badge'] ?? ''}'.isNotEmpty)) ?? true;
      final subTxt = '${sharedPosterSpec?['subtitle'] ?? ''}';
      final footTxt = '${sharedPosterSpec?['footer'] ?? ''}';
      if (sharedPosterSpec == null ||
          '${sharedPosterSpec!['headerImage']}'.isEmpty ||
          rows?.length != 6 ||
          (sharedPosterSpec!['pills'] as List?)?.length != 4 ||
          hasHighlight ||
          subTxt.contains('GPS') ||
          footTxt.contains('أم القرى')) {
        throw StateError('Invalid clean poster share spec: $sharedPosterSpec');
      }
      if (refreshWidgetCalls < 1 || pinWidgetCalls < 1) {
        throw StateError(
            'Expected home widget refresh ($refreshWidgetCalls) and pin ($pinWidgetCalls) calls!');
      }

      // 7. Verify Home Screen Widget Schema & 4 Responsive Sizes
      final schemaRes = await runner.getHomeWidgetConfigSchema();
      if (!schemaRes.ok || schemaRes.extra == null) {
        throw StateError('homeWidgetConfigSchema failed: ${schemaRes.error}');
      }
      final schemaMap = schemaRes.extra!;
      final schemaFields = schemaMap['fields'] as List?;
      if (schemaFields == null || schemaFields.length < 5) {
        throw StateError('Expected >=5 home widget config fields, got $schemaMap');
      }

      final widgetCases = [
        (160.0, 90.0, 'small', 'emerald', 'full'),
        (330.0, 95.0, 'wide', 'night', 'strip'),
        (330.0, 175.0, 'medium', 'warm', 'full'),
        (330.0, 320.0, 'large', 'light', 'full'),
        (330.0, 175.0, 'medium', 'emerald', 'next_only'),
      ];
      for (final (w, h, sc, th, style) in widgetCases) {
        final wRes = await runner.renderHomeWidget(
          <String, Object?>{},
          {
            'widgetId': 77,
            'widthDp': w,
            'heightDp': h,
            'sizeClass': sc,
            'isDark': th != 'light',
            'config': {
              'theme': th,
              'style': style,
              'showHijri': true,
              'showSunrise': true,
              'refreshMinutes': '15',
            },
          },
        );
        if (!wRes.ok || wRes.uiTree is! Map) {
          throw StateError('renderHomeWidget($sc/$th/$style) failed: ${wRes.error}');
        }
        final wMap = wRes.uiTree as Map;
        if (wMap['ui'] is! Map) {
          throw StateError('renderHomeWidget($sc/$th/$style) missing ui: $wMap');
        }
        final nextMs = (wMap['nextUpdateMs'] as num?)?.toInt() ?? 0;
        if (nextMs <= DateTime.now().millisecondsSinceEpoch) {
          throw StateError('renderHomeWidget($sc) invalid nextUpdateMs=$nextMs');
        }
      }
      stdout.writeln(
          '  6/7 Settings live preview + $ddCount native ui.dropdown controls + daily PNG poster verified!');
      stdout.writeln(
          '  7/7 Home Widget schema (${schemaFields.length} fields) + 5 responsive layouts + refresh($refreshWidgetCalls)/pin($pinWidgetCalls) verified!');
      stdout.writeln(
          '  ALL LIVE VERIFIED org.quds.prayer_times v6.0.0 — ${actions.length + calSteps.length + gregSteps.length} ACTIONS + 5 WIDGET MODES PASSED!');
    } finally {
      await runner.dispose();
    }
  } finally {
    tmpDir.deleteSync(recursive: true);
  }
}
