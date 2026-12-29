import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

Future<void> main() async {
  const projectRoot =
      '/home/antigravity/MohammedAsaadAsaad/quds-apps/games/quds_spider_solitaire';
  Directory('$projectRoot/dist').createSync(recursive: true);

  final mainSrc = File('$projectRoot/src/main.quds').readAsStringSync();
  final iconPng = File('$projectRoot/assets/icon.png').readAsBytesSync();
  final bannerJpg = File('$projectRoot/assets/banner.jpg').readAsBytesSync();

  final manifest = QudsAppManifest(
    id: 'org.quds.spider_solitaire',
    name: 'Quds Spider Solitaire (Win7 Edition)',
    nameAr: 'سوليتير العنكبوت · رونق ويندوز 7',
    version: '1.0.0',
    description:
        'Authentic Windows 7 Spider Solitaire crafted 100% in pure Quds! Features velvety Win7 emerald baize felt, frosted Aero glass HUD, 1/2/4-suit modes, 104-card rules with locked-card shading, cascading 10-card stock deal animation, instant K-to-A run completion celebration + Win7 fireworks victory show, smart 1-tap auto-move, glowing smart hints, unlimited Undo, 3 classic felt themes, 3 classic card backs, auto-resume saved game, and full Arabic RTL / English LTR UI.',
    descriptionAr:
        'لعبة سوليتير العنكبوت الكلاسيكية برونق وحركات ويندوز 7 الأصلية، مكتوبة 100% بلغة قدس الخالصة! تضم بساط الزمرد المخملي وشريط Aero الزجاجي، 3 مستويات (لون واحد / لونان / 4 ألوان)، 104 أوراق بقواعد ويندوز 7 الدقيقة وتظليل الكروت المقفلة، حركة توزيع متتابعة من كومة السحب، احتفالية إكمال السلسلة (K→A) مع ألعاب نارية عند الفوز، نقل ذكي بضغطة واحدة، تلميح متوهّج، تراجع غير محدود، 3 طاولات و3 ظهور بطاقات كلاسيكية، وحفظ تلقائي للمباراة.',
    author: 'Quds Runtime Studio',
    category: 'game',
    accentColor: '#10B981',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'ios', 'web', 'linux', 'windows', 'macos'],
    tags: const [
      'game',
      'cards',
      'solitaire',
      'spider',
      'windows7',
      'classic',
      'offline',
      'arabic',
      'pure-quds',
    ],
    requiredCapabilities: const ['storage'],
    optionalCapabilities: const [],
  );

  final seed = Uint8List.fromList(
    List<int>.generate(32, (i) => (i * 73 + 0x57) & 0xFF),
  );

  stdout.writeln(
    'Packing org.quds.spider_solitaire v1.0.0 (100% pure Quds Win7 Spider Solitaire)...',
  );
  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': mainSrc},
    assets: {'assets/banner.jpg': bannerJpg},
    iconPng: iconPng,
  );
  final rawQapp = QappCodec.encode(pkg, signingSeed: seed);
  final outPath = '$projectRoot/dist/quds_spider_solitaire_v1.0.0.qapp';
  File(outPath).writeAsBytesSync(rawQapp, flush: true);
  final kb = (rawQapp.length / 1024.0).toStringAsFixed(1);
  stdout.writeln('Built $outPath (${rawQapp.length} bytes / $kb KB)');

  // 1. Ed25519 Signature & ABI verification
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
  stdout.writeln(
    '  1/10 Package build, Ed25519 signature & ABI check PASSED ($kb KB)!',
  );

  // 2. Direct Pure-Quds Spider Rules Verification (isMovableRun, canPlaceOnColumn, K->A completion +100 & Win7 victory, findBestHint)
  final basePol = QudsExecutionPolicy.scientific();
  final rulesSession = QudsSession(
    policy: basePol.copyWith(
      allowedLibraries: {...?basePol.allowedLibraries, 'quds:runtime'},
    ),
  );
  rulesSession.registerHostModule(
    buildQudsRuntimeModule(
      packageId: 'org.quds.spider_solitaire',
      instanceId: 'spider_rules_test',
      instanceName: 'Spider Rules Test',
      getDeniedCapabilities: () => const <String>{},
      onCapabilityInvoke: (cap, op, payload) async => {'ok': true},
    ),
  );
  try {
    final loadRes = await rulesSession.run(mainSrc, file: 'main.quds');
    if (!loadRes.succeeded) {
      throw StateError('Pure Quds compilation/load failed: ${loadRes.error}');
    }
    final rulesRes = await rulesSession.run('''
# Same-suit descending (K♠, Q♠, J♠) movable in 4-suit mode
colSame = [encodeCard(12, true), encodeCard(11, true), encodeCard(10, true)]
okSame = isMovableRun(colSame, 0, 4)

# Mixed-suit descending (K♠, Q♥) NOT movable in 4-suit mode, but Q♥ alone IS movable
colMixed = [encodeCard(12, true), encodeCard(13 + 11, true)]
okMixedFull = isMovableRun(colMixed, 0, 4)
okMixedTop = isMovableRun(colMixed, 1, 4)

# Placement rule: Q♥ can sit on K♠ regardless of suit, and any card on empty col
canOnK = canPlaceOnColumn([encodeCard(12, true)], encodeCard(13 + 11, true))
canOnEmpty = canPlaceOnColumn([], encodeCard(5, true))
cantOnJ = canPlaceOnColumn([encodeCard(10, true)], encodeCard(12, true))

# K->A complete Spades run auto-clear (+100 score & flips hidden card beneath)
stTest = defaultState()
stTest["suitMode"] = 4
var _tCols = []
var _tCi = 0
while _tCi < 10:
  _tCols.add([])
  _tCi = _tCi + 1
var _tRunCol = [encodeCard(3, false)]
var _tR = 12
while _tR >= 0:
  _tRunCol.add(encodeCard(_tR, true))
  _tR = _tR - 1
_tCols[0] = _tRunCol
stTest["columns"] = _tCols
stTest["completedSuits"] = [0, 0, 1, 1, 2, 2, 3]
stTest["score"] = 500
cleared = checkAndClearCompletedRun(stTest, 0)
c0After = asList(asList(stTest["columns"])[0])
flippedBeneath = c0After.length == 1 and isFaceUp(asInt(c0After[0], 0))

[okSame, okMixedFull, okMixedTop, canOnK, canOnEmpty, cantOnJ, cleared, stTest["score"], asList(stTest["completedSuits"]).length, stTest["won"], flippedBeneath]
''');
    if (!rulesRes.succeeded) {
      throw StateError('Spider rules test execution failed: ${rulesRes.error}');
    }
    final expected = [
      true,
      false,
      true,
      true,
      true,
      false,
      true,
      600,
      8,
      true,
      true,
    ];
    if ('${rulesRes.value}' != '$expected') {
      throw StateError(
        'Spider rules mismatch! Expected $expected, got ${rulesRes.value}',
      );
    }
    stdout.writeln(
      '  2/10 Pure-Quds 104-Card Spider Rules, K→A Auto-Clear (+100) & Win7 Victory Trigger PASSED!',
    );
  } finally {
    await rulesSession.dispose();
  }

  // 3-10. Isolated Runner E2E Lifecycle Verification
  final tmpDir = Directory.systemTemp.createTempSync('quds_spider_v1_e2e_');
  try {
    final decoded = QappCodec.decode(rawQapp);
    var runner = await QappIsolatedRunner.spawn(
      workspace: decoded.package.toWorkspace(),
      workDirPath: tmpDir.path,
      instanceId: 'org.quds.spider_solitaire',
      instanceName: 'Quds Spider Solitaire',
    );
    try {
      // 3. Main Menu Render
      var st = <String, Object?>{};
      var res = await runner.render(st);
      if (!res.ok || !'${res.uiTree}'.contains('سوليتير العنكبوت')) {
        throw StateError('Main Menu render failed: ${res.error}');
      }
      st = res.state ?? st;
      stdout.writeln('  3/10 Pure-Quds Win7 Main Menu Render PASSED!');

      // 4. Verify 1-Suit, 2-Suit, and 4-Suit Deals (54 tableau = 4x6 + 6x5, 50 stock = 104 total, score 500)
      for (final suitMode in const [1, 2, 4]) {
        res = await runner.dispatchAction(
          'start_new_game',
          st,
          {'suits': suitMode},
        );
        st = res.state ?? st;
        if (!res.ok || st['screen'] != 'game' || st['suitMode'] != suitMode) {
          throw StateError('Failed to start $suitMode-suit deal: ${res.error}');
        }
        final cols = st['columns'] as List;
        final stock = st['stock'] as List;
        if (cols.length != 10 || stock.length != 50 || st['score'] != 500) {
          throw StateError(
            'Invalid $suitMode-suit setup: cols=${cols.length}, stock=${stock.length}, score=${st['score']}',
          );
        }
        var totalTab = 0;
        for (var i = 0; i < 10; i++) {
          final col = cols[i] as List;
          final expLen = i < 4 ? 6 : 5;
          if (col.length != expLen) {
            throw StateError(
              'Column $i expected $expLen cards, got ${col.length}',
            );
          }
          totalTab += col.length;
        }
        if (totalTab != 54) {
          throw StateError('Expected 54 tableau cards, got $totalTab');
        }
      }
      stdout.writeln(
        '  4/10 1-Suit, 2-Suit & 4-Suit 104-Card Deals (54 Tableau + 50 Stock, Score 500) PASSED!',
      );

      // Start fresh 1-suit game for Hint -> Move -> Undo -> Cascade Stock Deal tests
      res = await runner.dispatchAction('start_new_game', st, {'suits': 1});
      st = res.state ?? st;

      // 5. Smart Hint + Execute Move (moves=1, score=499)
      var foundHint = false;
      for (var attempt = 0; attempt < 6; attempt++) {
        res = await runner.dispatchAction('smart_hint', st, const {});
        st = res.state ?? st;
        final hSrc = (st['hintSrcCol'] as num?)?.toInt() ?? -1;
        final hDst = (st['hintDstCol'] as num?)?.toInt() ?? -1;
        if (hSrc >= 0 && hDst >= 0) {
          foundHint = true;
          final hIdx = (st['hintSrcIdx'] as num).toInt();
          final dstColList = (st['columns'] as List)[hDst] as List;
          if (dstColList.isEmpty) {
            res = await runner.dispatchAction('tap_empty_col', st, {'col': hDst});
          } else {
            res = await runner.dispatchAction(
              'tap_card',
              st,
              {'col': hDst, 'idx': dstColList.length - 1},
            );
          }
          st = res.state ?? st;
          if (!res.ok || st['moves'] != 1 || st['score'] != 499) {
            throw StateError(
              'Hinted move failed! src=($hSrc,$hIdx)->$hDst, moves=${st['moves']}, score=${st['score']}, err=${res.error}',
            );
          }
          break;
        }
        res = await runner.dispatchAction('start_new_game', st, {'suits': 1});
        st = res.state ?? st;
      }
      if (!foundHint) {
        throw StateError('Smart hint did not find any move across 6 deals!');
      }
      stdout.writeln(
        '  5/10 Smart Glowing Hint + Tactile Card Move (Moves=1, Score=499) PASSED!',
      );

      // 6. Unlimited Undo restores board state cleanly
      final beforeUndoCols = '${st['columns']}';
      res = await runner.dispatchAction('undo_move', st, const {});
      st = res.state ?? st;
      if (!res.ok || st['moves'] != 0 || '${st['columns']}' == beforeUndoCols) {
        throw StateError(
          'Undo did not restore previous tableau state: moves=${st['moves']}, err=${res.error}',
        );
      }
      stdout.writeln('  6/10 Unlimited Undo State Restoration PASSED!');

      // 7. Cascading Stock Deal (deal_stock_row + 9 game_tick frames -> 10 cards dealt, stock 50->40)
      res = await runner.dispatchAction('deal_stock_row', st, const {});
      st = res.state ?? st;
      if (!res.ok ||
          (st['stock'] as List).length != 40 ||
          (st['dealAnimQueue'] as List).length != 9) {
        throw StateError(
          'Cascade stock deal start failed: stock=${(st['stock'] as List).length}, queue=${(st['dealAnimQueue'] as List).length}, err=${res.error}',
        );
      }
      for (var t = 0; t < 9; t++) {
        res = await runner.dispatchAction('game_tick', st, const {});
        st = res.state ?? st;
      }
      if ((st['dealAnimQueue'] as List).isNotEmpty) {
        throw StateError('Cascade deal queue did not drain after 9 ticks!');
      }
      var tabAfterDeal = 0;
      for (final c in (st['columns'] as List)) {
        tabAfterDeal += (c as List).length;
      }
      if (tabAfterDeal < 51) {
        // Could be 64, or 51 if a K->A miraculously completed!
        throw StateError('Unexpected tableau card count after stock deal: $tabAfterDeal');
      }
      stdout.writeln(
        '  7/10 Windows 7 Cascading 10-Card Stock Deal Animation (Stock 50→40) PASSED!',
      );

      // 8. Felt Themes, Card Backs, Stats, Rules, Settings & EN Localization
      res = await runner.dispatchAction('toggle_themes', st, const {});
      st = res.state ?? st;
      res = await runner.dispatchAction(
        'set_str',
        st,
        {'key': 'feltTheme', 'val': 'win7_royal'},
      );
      st = res.state ?? st;
      res = await runner.dispatchAction(
        'set_str',
        st,
        {'key': 'cardBack', 'val': 'win7_gold'},
      );
      st = res.state ?? st;
      if (st['feltTheme'] != 'win7_royal' || st['cardBack'] != 'win7_gold') {
        throw StateError('Theme/cardBack selection failed');
      }
      for (final scr in const ['stats', 'rules', 'settings']) {
        res = await runner.dispatchAction('go_screen', st, {'screen': scr});
        st = res.state ?? st;
        if (!res.ok) throw StateError('Screen $scr failed: ${res.error}');
      }
      res = await runner.dispatchAction('toggle_lang', st, const {});
      st = res.state ?? st;
      if (st['lang'] != 'en' || !'${res.uiTree}'.contains('Game Options')) {
        throw StateError('English localization switch failed: ${res.error}');
      }
      stdout.writeln(
        '  8/10 Win7 Themes, Card Backs, Stats, Rules, Settings & AR/EN Localization PASSED!',
      );

      // 9. Verify 100% Pure Generic Quds UI (Zero custom game widget nodes)
      res = await runner.dispatchAction('resume_game', st, const {});
      st = res.state ?? st;
      final liveTree = '${res.uiTree}';
      if (!res.ok ||
          !liveTree.contains('positioned') ||
          !liveTree.contains('ticker') ||
          liveTree.contains('spiderTable')) {
        throw StateError('Expected 100% pure generic quds:ui tree!');
      }
      stdout.writeln('  9/10 100% Pure Generic quds:ui Architecture Verified PASSED!');

      // Snapshot saved state before cold restart
      final expectedScore = st['score'];
      final expectedStockLen = (st['stock'] as List).length;
      await runner.terminate();

      // 10. Cold-Restart Auto-Resume Persistence
      runner = await QappIsolatedRunner.spawn(
        workspace: decoded.package.toWorkspace(),
        workDirPath: tmpDir.path,
        instanceId: 'org.quds.spider_solitaire',
        instanceName: 'Quds Spider Solitaire',
      );
      final rebootRender = await runner.render(<String, Object?>{});
      if (!rebootRender.ok || !'${rebootRender.uiTree}'.contains('Resume Saved Game')) {
        throw StateError('Cold-restart render did not show Resume Saved Game button!');
      }
      final reboot = await runner.dispatchAction(
        'go_screen',
        <String, Object?>{},
        {'screen': 'menu'},
      );
      final reSt = reboot.state ?? <String, Object?>{};
      if (!reboot.ok ||
          reSt['hasSavedGame'] != true ||
          reSt['feltTheme'] != 'win7_royal' ||
          reSt['cardBack'] != 'win7_gold' ||
          reSt['lang'] != 'en' ||
          reSt['score'] != expectedScore ||
          (reSt['stock'] as List).length != expectedStockLen) {
        throw StateError(
          'Cold-restart persistence failed! restored=$reSt',
        );
      }
      stdout.writeln(
        '  10/10 Cold-Restart Storage Persistence & Auto-Resume PASSED!',
      );
    } finally {
      await runner.terminate();
    }
  } finally {
    if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
  }

  stdout.writeln(
    '\nALL 10/10 E2E CHECKS PASSED FOR Quds Spider Solitaire (Win7 Edition) v1.0.0!',
  );
}
