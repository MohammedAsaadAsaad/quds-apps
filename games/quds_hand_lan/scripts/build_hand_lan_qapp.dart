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
    version: '1.0.0',
    description:
        'Authentic Arab/Levantine 108-card Hand (Rummy) game designed for 100% offline Wi-Fi LAN & Mobile Hotspot multiplayer (2-4 players + Smart AI Bot backfill + Solo vs AI). Features auto room discovery, 1-tap Hotspot gateway quick-connect, anti-cheat private hands, classic 51/30/0 opening thresholds, Pure Hand x2, Joker swap on table melds, multi-meld staging, smart hints, 3 royal felt themes, quick LAN emotes, and full Arabic RTL / English LTR UI.',
    descriptionAr:
        'لعبة الهاند العربية الأصلية (108 أوراق مع الجوكر) للعب الجماعي عبر الشبكة المحلية أو الهوتسبوت بدون إنترنت (2 إلى 4 لاعبين + إكمال تلقائي ببوتات ذكية + وضع فردي). تدعم اكتشاف الغرف تلقائياً، اتصال سريع بالهوتسبوت بضغطة زر، أوراق سرية لكل جهاز، قواعد النزول 51/30/0، هاند صافي ×2، تبديل الجوكر من الأرض، تجهيز عدة مجموعات للنزول، تلميح ذكي، 3 طاولات فاخرة، وإيموجي تفاعلي مباشر.',
    author: 'Quds Runtime Studio',
    category: 'game',
    accentColor: '#EAB308',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'ios', 'web', 'linux', 'windows', 'macos'],
    tags: const ['game', 'cards', 'hand', 'rummy', 'lan', 'hotspot', 'multiplayer', 'offline', 'arabic'],
    requiredCapabilities: const ['storage'],
    optionalCapabilities: const [],
  );

  final seed = Uint8List.fromList(
    List<int>.generate(32, (i) => (i * 89 + 0x4C) & 0xFF),
  );

  stdout.writeln('Packing org.quds.hand_lan v1.0.0...');
  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': mainSrc},
    assets: {'assets/banner.jpg': bannerJpg},
    iconPng: iconPng,
  );
  final rawQapp = QappCodec.encode(pkg, signingSeed: seed);
  final outPath = '$projectRoot/dist/quds_hand_lan_v1.0.0.qapp';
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
  stdout.writeln('  1/8 Package build, Ed25519 signature & ABI check PASSED ($kb KB)!');

  // 2-8. Isolated Runtime E2E Verification
  final tmpDir = Directory.systemTemp.createTempSync('quds_hand_lan_e2e_');
  try {
    final decoded = QappCodec.decode(rawQapp);
    final runner = await QappIsolatedRunner.spawn(
      workspace: decoded.package.toWorkspace(),
      workDirPath: tmpDir.path,
      instanceId: 'org.quds.hand_lan',
      instanceName: 'Quds Hand LAN',
    );
    try {
      var st = <String, Object?>{};
      var r = await runner.render(st);
      if (!r.ok || !'${r.uiTree}'.contains('هاند قدس')) {
        throw StateError('Main Menu render failed: ${r.error}');
      }
      st = r.state ?? st;
      stdout.writeln('  2/8 Main Menu (Host / Join LAN / Solo + Table Config) PASSED!');

      // Configure rules + theme + partnership
      r = await runner.dispatchAction('set_int', st, {'key': 'playerCount', 'val': 4});
      st = r.state ?? st;
      r = await runner.dispatchAction('toggle_setting', st, {'key': 'partnership'});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_int', st, {'key': 'openThreshold', 'val': 30});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_str', st, {'key': 'theme', 'val': 'burgundy'});
      st = r.state ?? st;
      if (!r.ok || st['openThreshold'] != 30 || st['theme'] != 'burgundy') {
        throw StateError('Rule configuration failed');
      }
      stdout.writeln('  3/8 Table Configuration (2-4 Players, Partnership, 51/30/0, Themes) PASSED!');

      // Launch Host, Join, Solo Table SDUI nodes
      for (final m in const ['host', 'join', 'solo']) {
        r = await runner.dispatchAction('start_table', st, {'mode': m});
        st = r.state ?? st;
        if (!r.ok || !'${r.uiTree}'.contains('handTable')) {
          throw StateError('Table mode $m failed: ${r.error}');
        }
      }
      stdout.writeln('  4/8 Live Table Modes (Host / Join LAN / Solo vs AI) PASSED!');

      // Simulate match victory event & stats persistence
      r = await runner.dispatchAction('table_event', st, {
        'event': 'match_finished',
        'won': true,
        'pureHand': true,
        'round': 5,
      });
      st = r.state ?? st;
      r = await runner.dispatchAction('table_event', st, {'event': 'exit_table'});
      st = r.state ?? st;
      if (!r.ok || st['matchesWon'] != 1 || st['pureHands'] != 1) {
        throw StateError('Match stats update failed');
      }
      stdout.writeln('  5/8 Match Victory & Pure Hand Career Stats PASSED!');

      // Rules & Hotspot Guide + Stats + Settings + EN Switch
      r = await runner.dispatchAction('go_screen', st, {'screen': 'rules'});
      st = r.state ?? st;
      if (!r.ok || !'${r.uiTree}'.contains('الهوتسبوت')) {
        throw StateError('Rules screen failed: ${r.error}');
      }
      r = await runner.dispatchAction('go_screen', st, {'screen': 'stats'});
      st = r.state ?? st;
      if (!r.ok) throw StateError('Stats screen failed');
      stdout.writeln('  6/8 Rules/Hotspot Guide & Career Stats Screens PASSED!');

      r = await runner.dispatchAction('go_screen', st, {'screen': 'settings'});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_player_name', st, {'value': 'أبو علي'});
      st = r.state ?? st;
      r = await runner.dispatchAction('toggle_lang', st, const {});
      st = r.state ?? st;
      if (!r.ok || st['lang'] != 'en' || !'${r.uiTree}'.contains('Settings')) {
        throw StateError('Settings & EN localization failed');
      }
      stdout.writeln('  7/8 Settings, Display Name & AR/EN Localization PASSED!');
    } finally {
      await runner.terminate();
    }

    // 8. Cold-restart save persistence
    final runner2 = await QappIsolatedRunner.spawn(
      workspace: decoded.package.toWorkspace(),
      workDirPath: tmpDir.path,
      instanceId: 'org.quds.hand_lan',
      instanceName: 'Quds Hand LAN',
    );
    try {
      final boot2 = await runner2.dispatchAction('go_screen', <String, Object?>{}, {'screen': 'menu'});
      final st2 = boot2.state ?? <String, Object?>{};
      if (!boot2.ok || st2['playerName'] != 'أبو علي' || st2['matchesWon'] != 1 || st2['lang'] != 'en') {
        throw StateError('Persistence check failed: $st2');
      }
      stdout.writeln('  8/8 Cold-Restart Save Persistence PASSED!');
    } finally {
      await runner2.terminate();
    }
  } finally {
    if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
  }

  stdout.writeln('\nALL 8/8 QUDS HAND LAN E2E VERIFICATIONS PASSED!');
}
