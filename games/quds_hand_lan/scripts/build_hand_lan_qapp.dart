import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

Future<void> main() async {
  const projectRoot =
      '/home/antigravity/MohammedAsaadAsaad/quds-apps/games/quds_hand_lan';
  Directory('$projectRoot/dist').createSync(recursive: true);

  final mainSrc = File('$projectRoot/src/main.quds').readAsStringSync();
  final iconPng = File('$projectRoot/assets/icon.png').readAsBytesSync();
  final bannerJpg = File('$projectRoot/assets/banner.jpg').readAsBytesSync();

  final manifest = QudsAppManifest(
    id: 'org.quds.hand_lan',
    name: 'Quds Hand LAN',
    nameAr: 'هاند قدس — QR وهوتسبوت',
    version: '4.0.0',
    description:
        '100% pure-Quds Arab/Levantine 108-card Hand (Rummy) game with iconic Jawaker-style chrome-bezeled casino green table, 4-edge seated players, large crisp overlapping hand cards, smooth drag-left/right card arranging, automatic contiguous meld detection with color-coded ribbons & 1-tap dissolve/break chips, 1-tap Auto-Group, upward flick-to-discard to center, instant offline QR & Hotspot LAN pairing, Pure Hand x2, Joker swap, and Smart AI bots.',
    descriptionAr:
        'لعبة الهاند العربية الأصلية (108 أوراق مع الجوكر) مكتوبة 100% بلغة قدس الخالصة بطاولة خضراء احترافية بإطار معدني على طراز جواكر و4 لاعبين حول الطاولة! سحب سلس للكروت يميناً ويساراً للترتيب، اكتشاف تلقائي فوري للتجميعات المتجاورة مع شريط ملوّن موحّد وإمكانية فك أي تجميعة بضغطة، زر تجميع تلقائي، رمي الكرت في الوسط بالسحب للأعلى، ربط فوري بـ QR والهوتسبوت بدون إنترنت، هاند صافي ×2، وتبديل الجوكر.',
    author: 'Quds Runtime Studio',
    category: 'game',
    accentColor: '#EAB308',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'ios', 'web', 'linux', 'windows', 'macos'],
    tags: const ['game', 'cards', 'hand', 'rummy', 'lan', 'hotspot', 'qr', 'multiplayer', 'offline', 'arabic', 'pure-quds'],
    requiredCapabilities: const ['storage', 'network.lan'],
    optionalCapabilities: const ['camera'],
  );

  final seed = Uint8List.fromList(
    List<int>.generate(32, (i) => (i * 89 + 0x4C) & 0xFF),
  );

  stdout.writeln('Packing org.quds.hand_lan v4.0.0 (100% pure Quds + Jawaker Table + Auto Meld Detection)...');
  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': mainSrc},
    assets: {'assets/banner.jpg': bannerJpg},
    iconPng: iconPng,
  );
  final rawQapp = QappCodec.encode(pkg, signingSeed: seed);
  final outPath = '$projectRoot/dist/quds_hand_lan_v4.0.0.qapp';
  File(outPath).writeAsBytesSync(rawQapp, flush: true);
  final kb = (rawQapp.length / 1024.0).toStringAsFixed(1);
  stdout.writeln('Built $outPath (${rawQapp.length} bytes / $kb KB)');

  // 1. Signature & ABI verification
  final info = QappCodec.inspect(rawQapp);
  if (!info.isSigned || !info.signatureVerified) {
    throw StateError('Signature verification failed!');
  }
  final compat = QappCodec.checkCompatibility(
    info.manifest,
    QudsRuntimeInfo.currentPlayer.withPlatform('android'),
    hasSourceFallback: info.hasSourceFallback,
  );
  if (!compat.compatible) {
    throw StateError('Compatibility check failed: ${compat.userMessage()}');
  }
  stdout.writeln('  1/12 Package build, Ed25519 signature & ABI check PASSED ($kb KB)!');

  // 2. Pure-Quds Hand Rules + Automatic Contiguous Meld Detection + Break Group + QR Parser Verification
  final basePol = QudsExecutionPolicy.scientific();
  final rulesSession = QudsSession(
    policy: basePol.copyWith(
      allowedLibraries: {...?basePol.allowedLibraries, 'quds:runtime'},
    ),
  );
  rulesSession.registerHostModule(
    buildQudsRuntimeModule(
      packageId: 'org.quds.hand_lan',
      instanceId: 'rules_test',
      instanceName: 'Rules Test',
      getDeniedCapabilities: () => const <String>{},
      onCapabilityInvoke: (cap, op, payload) async => {'ok': true},
    ),
  );
  try {
    final loadRes = await rulesSession.run(mainSrc, file: 'main.quds');
    if (!loadRes.succeeded) {
      throw StateError('Pure Quds compilation/load failed: ${loadRes.error}');
    }
    final checkRes = await rulesSession.run('''
_s1 = validateMeld([12, 25, 38])
_rHi = validateMeld([11, 12, 0])
_rLo = validateMeld([13, 104, 15])
_qrUrl = buildQrConnectUrl("192.168.43.1", 41975, "Room1")
_qrParsed = parseQrConnectPayload(_qrUrl)
_reord = reorderIntList([10, 20, 30, 40], 0, 2)
# Auto contiguous meld detection: [K♠, K♥, K♦, 2♣, 4♥, 5♥, 6♥] => 2 groups (30 + 15 = 45 pts)
_det = detectOrderedHandGroups([12, 25, 38, 40, 16, 17, 18], [])
_detGroups = asList(_det["groups"])
_firstKey = "{(_detGroups[0] as Map)['key']}"
# Breaking the first group dissolves it leaving only the second group (15 pts)!
_detBroken = detectOrderedHandGroups([12, 25, 38, 40, 16, 17, 18], [_firstKey])
[_s1["valid"], _s1["points"], _rHi["valid"], _rHi["points"], _rLo["valid"], _rLo["points"], _qrParsed["ok"], _qrParsed["ip"], _qrParsed["port"], _reord[2], _detGroups.length, _det["totalPoints"], asList(_detBroken["groups"]).length, _detBroken["totalPoints"]]
''');
    if (!checkRes.succeeded) {
      throw StateError('Rules/AutoMeld/QR check failed: ${checkRes.error}');
    }
    final expected = [true, 30, true, 31, true, 6, true, '192.168.43.1', 41975, 10, 2, 45, 1, 15];
    if ('${checkRes.value}' != '$expected') {
      throw StateError('Checks mismatch! Expected $expected, got ${checkRes.value}');
    }
    stdout.writeln('  2/12 Pure-Quds 108-Card Rules, Auto Contiguous Meld Detection, Break Group & QR Parser PASSED!');
  } finally {
    await rulesSession.dispose();
  }

  // 3-12. Isolated Runtime E2E Verification (including QR Pairing + Drag Reorder + Flick Discard!)
  final tmpHostDir = Directory.systemTemp.createTempSync('quds_hand_v3_host_');
  final tmpClientDir = Directory.systemTemp.createTempSync('quds_hand_v3_client_');
  try {
    final decoded = QappCodec.decode(rawQapp);
    final hostRunner = await QappIsolatedRunner.spawn(
      workspace: decoded.package.toWorkspace(),
      workDirPath: tmpHostDir.path,
      instanceId: 'org.quds.hand_lan',
      instanceName: 'Quds Hand LAN Host',
    );
    final clientRunner = await QappIsolatedRunner.spawn(
      workspace: decoded.package.toWorkspace(),
      workDirPath: tmpClientDir.path,
      instanceId: 'org.quds.hand_lan',
      instanceName: 'Quds Hand LAN Client',
    );

    try {
      // 3. Main Menu render
      var hSt = <String, Object?>{};
      var r = await hostRunner.render(hSt);
      if (!r.ok || !'${r.uiTree}'.contains('هاند قدس')) {
        throw StateError('Main Menu render failed: ${r.error}');
      }
      hSt = r.state ?? hSt;
      stdout.writeln('  3/12 Pure-Quds Main Menu Render PASSED!');

      // 4. Live Solo Table + Drag-to-Reorder + Flick-Up Center Discard!
      r = await hostRunner.dispatchAction('start_solo', hSt, const {});
      hSt = r.state ?? hSt;
      final treeStr = '${r.uiTree}';
      if (!r.ok || hSt['screen'] != 'table' || !treeStr.contains('reorderableRow')) {
        throw StateError('Solo full-screen reorderable table failed: ${r.error}');
      }
      stdout.writeln('  4/12 Full-Screen Felt Table with Interactive Reorderable Hand PASSED!');

      // Drag card 0 -> 3 and verify custom handOrder persisted
      final beforeHand = List<int>.from(((hSt['match'] as Map)['seats'] as List)[0]['hand'] as List);
      final movedCard = beforeHand[0];
      r = await hostRunner.dispatchAction('reorder_hand_card', hSt, {'oldIndex': 0, 'newIndex': 3});
      hSt = r.state ?? hSt;
      final handOrder = List<int>.from(hSt['handOrder'] as List);
      if (!r.ok || handOrder[3] != movedCard) {
        throw StateError('Manual drag-to-group reorder failed! Expected $movedCard at index 3, got $handOrder');
      }
      stdout.writeln('  5/12 Smooth Drag-Left/Right Card Grouping (handOrder) PASSED!');

      // Step AI bot turns until Seat 0's turn, then draw & flick-up discard into Center Pile!
      for (var t = 0; t < 4; t++) {
        final gm = hSt['match'] as Map;
        if (gm['turn'] == 0) break;
        r = await hostRunner.dispatchAction('table_tick', hSt, const {});
        hSt = r.state ?? hSt;
      }
      if ((hSt['match'] as Map)['turn'] != 0) {
        throw StateError('Expected Seat 0 turn after bot turns');
      }
      if ((hSt['match'] as Map)['phase'] == 'draw') {
        r = await hostRunner.dispatchAction('draw_stock', hSt, const {});
        hSt = r.state ?? hSt;
      }
      final discBefore = ((hSt['match'] as Map)['discard'] as List).length;
      r = await hostRunner.dispatchAction('flick_discard_card', hSt, {'index': 0});
      hSt = r.state ?? hSt;
      final discAfter = ((hSt['match'] as Map)['discard'] as List).length;
      if (!r.ok || discAfter != discBefore + 1) {
        throw StateError('Flick-up discard into center pile failed: before=$discBefore after=$discAfter err=${r.error}');
      }
      stdout.writeln('  6/12 Flick-Up Card Throw Straight to Center Discard Pile PASSED!');

      // 7. Host Lobby renders real scannable ui.qrCode + Hotspot setup button!
      r = await hostRunner.dispatchAction('start_host_lobby', hSt, {'port': 0, 'discovery': false});
      hSt = r.state ?? hSt;
      final hostPort = (hSt['lanPort'] as num?)?.toInt() ?? 0;
      if (!r.ok || hSt['screen'] != 'host_lobby' || hostPort <= 0 || !'${r.uiTree}'.contains('qrCode')) {
        throw StateError('Host QR lobby failed: ${r.error} / port=$hostPort');
      }
      stdout.writeln('  7/12 Host Lobby Scannable QR Code + Hotspot Setup PASSED!');

      // 8. Client Joins Instantly via QR Payload (`scan_qr_join`)!
      var cSt = <String, Object?>{};
      var cr = await clientRunner.render(cSt);
      cSt = cr.state ?? cSt;
      cr = await clientRunner.dispatchAction('set_player_name', cSt, {'value': 'خالد'});
      cSt = cr.state ?? cSt;
      final qrPayload = 'quds-hand://connect?ip=127.0.0.1&port=$hostPort&room=Diwaniya';
      cr = await clientRunner.dispatchAction('scan_qr_join', cSt, {'qrText': qrPayload});
      cSt = cr.state ?? cSt;
      if (!cr.ok || cSt['lanConnected'] != true) {
        throw StateError('Client QR-based LAN connect failed: ${cr.error}');
      }

      await Future<void>.delayed(const Duration(milliseconds: 120));
      r = await hostRunner.dispatchAction('lan_tick', hSt, const {});
      hSt = r.state ?? hSt;
      if ((hSt['lanPeers'] as Map).isEmpty) {
        throw StateError('Host did not register QR-joined client!');
      }

      r = await hostRunner.dispatchAction('host_start_match', hSt, const {});
      hSt = r.state ?? hSt;
      await Future<void>.delayed(const Duration(milliseconds: 120));
      cr = await clientRunner.dispatchAction('lan_tick', cSt, const {});
      cSt = cr.state ?? cSt;
      final cView = cSt['clientView'] as Map?;
      if (!cr.ok || cSt['screen'] != 'table' || cView == null || cView['mySeat'] != 1) {
        throw StateError('Client did not receive authoritative LAN table sync after QR join: $cView');
      }
      stdout.writeln('  8/12 Instant QR Code Pairing -> 2-Device Offline LAN Match PASSED!');

      // 9. Live LAN Emote Broadcast
      cr = await clientRunner.dispatchAction('send_emote', cSt, {'emote': '🔥 كفو!'});
      cSt = cr.state ?? cSt;
      await Future<void>.delayed(const Duration(milliseconds: 120));
      r = await hostRunner.dispatchAction('table_tick', hSt, const {});
      hSt = r.state ?? hSt;
      if (!'${hSt['lastEmote']}'.contains('كفو')) {
        throw StateError('LAN emote did not arrive at host');
      }
      stdout.writeln('  9/12 Live LAN Emotes PASSED!');

      await clientRunner.dispatchAction('leave_lan', cSt, const {});
      r = await hostRunner.dispatchAction('leave_lan', hSt, const {});
      hSt = r.state ?? hSt;

      // 10. Rules & Stats
      r = await hostRunner.dispatchAction('go_screen', hSt, {'screen': 'rules'});
      hSt = r.state ?? hSt;
      if (!r.ok || !'${r.uiTree}'.contains('الهوتسبوت')) {
        throw StateError('Rules screen failed: ${r.error}');
      }
      r = await hostRunner.dispatchAction('go_screen', hSt, {'screen': 'stats'});
      hSt = r.state ?? hSt;
      if (!r.ok) throw StateError('Stats screen failed');
      stdout.writeln('  10/12 Rules & Stats Screens PASSED!');

      // 11. Settings & AR/EN Localization
      r = await hostRunner.dispatchAction('go_screen', hSt, {'screen': 'settings'});
      hSt = r.state ?? hSt;
      r = await hostRunner.dispatchAction('set_player_name', hSt, {'value': 'أبو علي'});
      hSt = r.state ?? hSt;
      r = await hostRunner.dispatchAction('toggle_lang', hSt, const {});
      hSt = r.state ?? hSt;
      if (!r.ok || hSt['lang'] != 'en' || !'${r.uiTree}'.contains('Settings')) {
        throw StateError('Settings & EN switch failed');
      }
      stdout.writeln('  11/12 Settings & AR/EN Localization PASSED!');
    } finally {
      await clientRunner.terminate();
      await hostRunner.terminate();
    }

    // 12. Cold-restart persistence
    final runner2 = await QappIsolatedRunner.spawn(
      workspace: decoded.package.toWorkspace(),
      workDirPath: tmpHostDir.path,
      instanceId: 'org.quds.hand_lan',
      instanceName: 'Quds Hand LAN',
    );
    try {
      final boot2 = await runner2.dispatchAction('go_screen', <String, Object?>{}, {'screen': 'menu'});
      final st2 = boot2.state ?? <String, Object?>{};
      if (!boot2.ok || st2['playerName'] != 'أبو علي' || st2['lang'] != 'en') {
        throw StateError('Persistence check failed: $st2');
      }
      stdout.writeln('  12/12 Cold-Restart Persistence PASSED!');
    } finally {
      await runner2.terminate();
    }
  } finally {
    if (tmpHostDir.existsSync()) tmpHostDir.deleteSync(recursive: true);
    if (tmpClientDir.existsSync()) tmpClientDir.deleteSync(recursive: true);
  }

  stdout.writeln('\nALL 12/12 PURE-QUDS HAND LAN v4.0.0 E2E VERIFICATIONS PASSED!');
}
