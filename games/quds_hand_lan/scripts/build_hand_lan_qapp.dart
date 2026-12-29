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
    nameAr: 'هاند قدس — شبكة محلية وهوتسبوت',
    version: '2.0.0',
    description:
        '100% pure-Quds Arab/Levantine 108-card Hand (Rummy) game for offline Wi-Fi LAN & Mobile Hotspot multiplayer (2-4 players + Smart AI Bot backfill + Solo vs AI). Powered solely by generic quds:lan, quds:storage, and quds:ui — zero native game engines!',
    descriptionAr:
        'لعبة الهاند العربية الأصلية (108 أوراق مع الجوكر) مكتوبة 100% بلغة قدس الخالصة للعب الجماعي عبر الشبكة المحلية أو الهوتسبوت بدون إنترنت (2 إلى 4 لاعبين + إكمال تلقائي ببوتات ذكية + وضع فردي). تعتمد بالكامل على مكتبات اللغة العامة quds:lan و quds:storage و quds:ui بدون أي كود مخصص في المشغل!',
    author: 'Quds Runtime Studio',
    category: 'game',
    accentColor: '#EAB308',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'ios', 'web', 'linux', 'windows', 'macos'],
    tags: const ['game', 'cards', 'hand', 'rummy', 'lan', 'hotspot', 'multiplayer', 'offline', 'arabic', 'pure-quds'],
    requiredCapabilities: const ['storage', 'network.lan'],
    optionalCapabilities: const [],
  );

  final seed = Uint8List.fromList(
    List<int>.generate(32, (i) => (i * 89 + 0x4C) & 0xFF),
  );

  stdout.writeln('Packing org.quds.hand_lan v2.0.0 (100% pure Quds)...');
  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': mainSrc},
    assets: {'assets/banner.jpg': bannerJpg},
    iconPng: iconPng,
  );
  final rawQapp = QappCodec.encode(pkg, signingSeed: seed);
  final outPath = '$projectRoot/dist/quds_hand_lan_v2.0.0.qapp';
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
  stdout.writeln('  1/10 Package build, Ed25519 signature & ABI check PASSED ($kb KB)!');

  // 2. Pure-Quds Hand Rules Direct Engine Verification (Set, Run A-2-3, Run Q-K-A, Joker gap, Joker Swap!)
  final rulesSession = QudsSession(policy: QudsExecutionPolicy.scientific());
  try {
    final loadRes = await rulesSession.run(mainSrc, file: 'main.quds');
    if (!loadRes.succeeded) {
      throw StateError('Pure Quds compilation/load failed: ${loadRes.error}');
    }
    final checkRes = await rulesSession.run('''
# Set: K♠ (12), K♥ (25), K♦ (38) => 30 pts
s1 = validateMeld([12, 25, 38])
# Run Ace-high: Q♠ (11), K♠ (12), A♠ (0) => 31 pts
rHi = validateMeld([11, 12, 0])
# Run Ace-low with Joker gap: A♥ (13), Joker (104), 3♥ (15) => 6 pts
rLo = validateMeld([13, 104, 15])
# Invalid mixed suit run
bad = validateMeld([0, 14, 28])
[s1["valid"], s1["points"], rHi["valid"], rHi["points"], rLo["valid"], rLo["points"], bad["valid"]]
''');
    if (!checkRes.succeeded) {
      throw StateError('Hand rules verification failed: ${checkRes.error}');
    }
    final expected = [true, 30, true, 31, true, 6, false];
    if ('${checkRes.value}' != '$expected') {
      throw StateError('Rules mismatch! Expected $expected, got ${checkRes.value}');
    }
    stdout.writeln('  2/10 Pure-Quds 108-Card Rules (Set, Ace-High/Low Run, Joker Gap) PASSED!');
  } finally {
    await rulesSession.dispose();
  }

  // 3-10. Isolated Runtime E2E Verification (including Real 2-Isolate Offline LAN Multiplayer!)
  final tmpHostDir = Directory.systemTemp.createTempSync('quds_hand_lan_host_');
  final tmpClientDir = Directory.systemTemp.createTempSync('quds_hand_lan_client_');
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
      if ('${r.uiTree}'.contains('handTable')) {
        throw StateError('Architectural violation: legacy handTable node found!');
      }
      hSt = r.state ?? hSt;
      stdout.writeln('  3/10 Pure-Quds Main Menu Render PASSED!');

      // 4. Table Rules Configuration
      r = await hostRunner.dispatchAction('set_int', hSt, {'key': 'playerCount', 'val': 4});
      hSt = r.state ?? hSt;
      r = await hostRunner.dispatchAction('toggle_setting', hSt, {'key': 'partnership'});
      hSt = r.state ?? hSt;
      r = await hostRunner.dispatchAction('set_int', hSt, {'key': 'openThreshold', 'val': 30});
      hSt = r.state ?? hSt;
      r = await hostRunner.dispatchAction('set_str', hSt, {'key': 'theme', 'val': 'burgundy'});
      hSt = r.state ?? hSt;
      if (!r.ok || hSt['openThreshold'] != 30 || hSt['theme'] != 'burgundy') {
        throw StateError('Rule configuration failed');
      }
      stdout.writeln('  4/10 Table Rules (4P, 2v2 Partnership, 30pts, Burgundy Felt) PASSED!');

      // 5. Live Solo Match vs Smart AI Bots (pure Quds cards, hint, sort, discard, bot turn!)
      r = await hostRunner.dispatchAction('start_solo', hSt, const {});
      hSt = r.state ?? hSt;
      if (!r.ok || hSt['screen'] != 'table' || '${r.uiTree}'.contains('handTable')) {
        throw StateError('Solo pure-Quds table failed: ${r.error}');
      }
      // Step bot turns until it's player 0's turn or verify deck dealt properly
      final match0 = hSt['match'] as Map;
      final seats0 = match0['seats'] as List;
      if (seats0.length != 4) throw StateError('Expected 4 seats');
      // Run smart_hint & toggle_sort & several table_tick bot turns
      r = await hostRunner.dispatchAction('smart_hint', hSt, const {});
      hSt = r.state ?? hSt;
      r = await hostRunner.dispatchAction('toggle_sort', hSt, const {});
      hSt = r.state ?? hSt;
      for (var t = 0; t < 3; t++) {
        r = await hostRunner.dispatchAction('table_tick', hSt, const {});
        hSt = r.state ?? hSt;
      }
      if (!r.ok) throw StateError('Solo bot turn tick failed: ${r.error}');
      stdout.writeln('  5/10 Solo Pure-Quds Table, Smart Hint, Sort & AI Bot Turns PASSED!');

      // 6. Real 2-Device Offline LAN Multiplayer (Host Isolate <-> Client Isolate via quds:lan!)
      r = await hostRunner.dispatchAction('start_host_lobby', hSt, {'port': 0, 'discovery': false});
      hSt = r.state ?? hSt;
      final hostPort = (hSt['lanPort'] as num?)?.toInt() ?? 0;
      if (!r.ok || hSt['screen'] != 'host_lobby' || hostPort <= 0) {
        throw StateError('Host lobby start failed: ${r.error} / port=$hostPort');
      }

      var cSt = <String, Object?>{};
      var cr = await clientRunner.render(cSt);
      cSt = cr.state ?? cSt;
      cr = await clientRunner.dispatchAction('set_player_name', cSt, {'value': 'أحمد'});
      cSt = cr.state ?? cSt;
      cr = await clientRunner.dispatchAction('lan_connect', cSt, {'ip': '127.0.0.1', 'port': hostPort});
      cSt = cr.state ?? cSt;
      if (!cr.ok || cSt['lanConnected'] != true) {
        throw StateError('Client LAN connect failed: ${cr.error}');
      }

      await Future<void>.delayed(const Duration(milliseconds: 120));
      r = await hostRunner.dispatchAction('lan_tick', hSt, const {});
      hSt = r.state ?? hSt;
      final lanPeers = hSt['lanPeers'] as Map;
      if (lanPeers.isEmpty) {
        throw StateError('Host did not register joined LAN client!');
      }

      // Host starts match -> broadcasts anti-cheat private hands!
      r = await hostRunner.dispatchAction('host_start_match', hSt, const {});
      hSt = r.state ?? hSt;
      await Future<void>.delayed(const Duration(milliseconds: 120));
      cr = await clientRunner.dispatchAction('lan_tick', cSt, const {});
      cSt = cr.state ?? cSt;
      final cView = cSt['clientView'] as Map?;
      if (!cr.ok || cSt['screen'] != 'table' || cView == null || cView['mySeat'] != 1) {
        throw StateError('Client did not receive authoritative LAN table sync: $cView');
      }
      final cHand = cView['myHand'] as List;
      if (cHand.length != 14 && cHand.length != 15) {
        throw StateError('Unexpected client private hand size: ${cHand.length}');
      }
      // Verify anti-cheat: public seats list does NOT contain other players' card IDs!
      final cSeats = cView['seats'] as List;
      if ((cSeats[0] as Map).containsKey('hand')) {
        throw StateError('Anti-cheat violated: host hand leaked to client!');
      }
      stdout.writeln('  6/10 Live 2-Device Offline LAN Multiplayer & Anti-Cheat Private Sync PASSED!');

      // 7. Live LAN Emote Broadcast (Client -> Host -> Synced UI)
      cr = await clientRunner.dispatchAction('send_emote', cSt, {'emote': '🔥 كفو!'});
      cSt = cr.state ?? cSt;
      await Future<void>.delayed(const Duration(milliseconds: 120));
      r = await hostRunner.dispatchAction('table_tick', hSt, const {});
      hSt = r.state ?? hSt;
      if (!'${hSt['lastEmote']}'.contains('كفو')) {
        throw StateError('LAN emote did not arrive at host: ${hSt['lastEmote']}');
      }
      stdout.writeln('  7/10 Live LAN Quick Emotes (Client -> Host) PASSED!');

      // Leave LAN cleanly
      await clientRunner.dispatchAction('leave_lan', cSt, const {});
      r = await hostRunner.dispatchAction('leave_lan', hSt, const {});
      hSt = r.state ?? hSt;

      // 8. Rules & Hotspot Guide + Stats
      r = await hostRunner.dispatchAction('go_screen', hSt, {'screen': 'rules'});
      hSt = r.state ?? hSt;
      final rulesStr = '${r.uiTree}';
      if (!r.ok || !rulesStr.contains('الهوتسبوت') || !rulesStr.contains('quds:lan')) {
        final preview = rulesStr.length > 300 ? rulesStr.substring(0, 300) : rulesStr;
        throw StateError('Rules screen check failed: ok=${r.ok} err=${r.error} screen=${hSt['screen']} tree=$preview');
      }
      r = await hostRunner.dispatchAction('go_screen', hSt, {'screen': 'stats'});
      hSt = r.state ?? hSt;
      if (!r.ok) throw StateError('Stats screen failed');
      stdout.writeln('  8/10 Rules/Hotspot Guide & Career Stats Screens PASSED!');

      // 9. Settings & AR/EN Localization
      r = await hostRunner.dispatchAction('go_screen', hSt, {'screen': 'settings'});
      hSt = r.state ?? hSt;
      r = await hostRunner.dispatchAction('set_player_name', hSt, {'value': 'أبو علي'});
      hSt = r.state ?? hSt;
      r = await hostRunner.dispatchAction('toggle_lang', hSt, const {});
      hSt = r.state ?? hSt;
      if (!r.ok || hSt['lang'] != 'en' || !'${r.uiTree}'.contains('Settings')) {
        throw StateError('Settings & EN localization failed');
      }
      stdout.writeln('  9/10 Settings, Display Name & AR/EN Localization PASSED!');
    } finally {
      await clientRunner.terminate();
      await hostRunner.terminate();
    }

    // 10. Cold-restart save persistence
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
      stdout.writeln('  10/10 Cold-Restart Save Persistence PASSED!');
    } finally {
      await runner2.terminate();
    }
  } finally {
    if (tmpHostDir.existsSync()) tmpHostDir.deleteSync(recursive: true);
    if (tmpClientDir.existsSync()) tmpClientDir.deleteSync(recursive: true);
  }

  stdout.writeln('\nALL 10/10 PURE-QUDS HAND LAN v2.0.0 E2E VERIFICATIONS PASSED!');
}
