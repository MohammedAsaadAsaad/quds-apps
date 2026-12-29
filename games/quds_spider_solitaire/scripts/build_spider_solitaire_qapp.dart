import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

double _colCenterX(int col) => 1.5 + col * 9.8 + 4.4;

double _cardCenterY(List colCards, int idx) {
  final n = colCards.length;
  var faceDownCount = 0;
  for (final c in colCards) {
    if ((c as num).toInt() < 104) faceDownCount++;
  }
  final faceUpCount = n - faceDownCount;
  var upStep = 6.2;
  final rawSpan = faceDownCount * 2.2 + (faceUpCount > 1 ? faceUpCount - 1 : 0) * upStep;
  if (rawSpan > 80.0 && faceUpCount > 1) {
    final avail = 80.0 - faceDownCount * 2.2;
    upStep = (avail / (faceUpCount - 1)).clamp(3.3, 6.2);
  }
  var y = 126.5;
  for (var i = 0; i < idx; i++) {
    final isUp = ((colCards[i] as num).toInt() >= 104);
    y -= isUp ? upStep : 2.2;
  }
  return idx == n - 1 ? (y + 7.5) : (y + 15.0 - 1.5);
}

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
    version: '2.0.0',
    description:
        'Authentic Windows 7 Spider Solitaire crafted 100% in pure Quds! Features crisp glossy Win7 cards on emerald baize felt, true finger drag-and-drop and 100% manual card placement (zero unwanted auto-move), smooth curved card-flight animations between columns, flying 10-card Stock Deck cascade, sequential 13-card K-to-A run collection flying into the Foundation Area (+100 pts) + Win7 Fireworks victory, glowing hints, unlimited Undo, 3 felt themes, 3 card backs, auto-resume, and full AR RTL / EN LTR UI.',
    descriptionAr:
        'سوليتير العنكبوت برونق وحركات ويندوز 7 الأصلية (100% بلغة قدس الخالصة)! سحب وإفلات حقيقي للأوراق باليد عبر طاولة الزمرد، تحكم يدوي كامل 100% بدون أي نقل تلقائي مفاجئ، حركة طيران سلسة وانسيابية للأوراق بين الأعمدة وعند سحب 10 أوراق من الكومة، وتجميع متسلسل لـ13 ورقة (K→A) تطير واحدة تلو الأخرى لمنطقة الكروت الجاهزة (+100 نقطة) مع ألعاب ويندوز 7 النارية عند الفوز، تراجع غير محدود، 3 طاولات و3 ظهور كلاسيكية، وحفظ تلقائي.',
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
    'Packing org.quds.spider_solitaire v2.0.0 (100% pure Quds Win7 Spider Solitaire with true drag & flights)...',
  );
  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': mainSrc},
    assets: {'assets/banner.jpg': bannerJpg},
    iconPng: iconPng,
  );
  final rawQapp = QappCodec.encode(pkg, signingSeed: seed);
  final outPath = '$projectRoot/dist/quds_spider_solitaire_v2.0.0.qapp';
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

  // 2. Pure-Quds Spider Rules + Sequential 13-Card K->A Foundation Collection Flight Verification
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

# K->A complete Spades run sequential 13-card collection flight into Foundation Area (+100 & flips hidden card beneath)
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

started = startCompletedRunCollection(stTest, 0)
firstFlightKind = (stTest["flight"] as Map)["kind"]
var _fCount = 1
while asList(stTest["collectQueue"]).length > 0:
  launchNextCollectCard(stTest)
  _fCount = _fCount + 1
finishCollectedSuit(stTest)
c0After = asList(asList(stTest["columns"])[0])
flippedBeneath = c0After.length == 1 and isFaceUp(asInt(c0After[0], 0))

[okSame, okMixedFull, okMixedTop, canOnK, canOnEmpty, cantOnJ, started, firstFlightKind, _fCount, stTest["score"], asList(stTest["completedSuits"]).length, stTest["won"], flippedBeneath]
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
      'collect',
      13,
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
      '  2/10 Pure-Quds 104-Card Rules + Sequential 13-Card K→A Foundation Flight (+100 & Victory) PASSED!',
    );
  } finally {
    await rulesSession.dispose();
  }

  // 3-10. Isolated Runner E2E Lifecycle Verification
  final tmpDir = Directory.systemTemp.createTempSync('quds_spider_v2_e2e_');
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

      // Start fresh 1-suit game & locate a valid move using smart_hint
      res = await runner.dispatchAction('start_new_game', st, {'suits': 1});
      st = res.state ?? st;
      var hSrc = -1;
      var hIdx = -1;
      var hDst = -1;
      for (var attempt = 0; attempt < 8; attempt++) {
        res = await runner.dispatchAction('smart_hint', st, const {});
        st = res.state ?? st;
        hSrc = (st['hintSrcCol'] as num?)?.toInt() ?? -1;
        hIdx = (st['hintSrcIdx'] as num?)?.toInt() ?? -1;
        hDst = (st['hintDstCol'] as num?)?.toInt() ?? -1;
        if (hSrc >= 0 && hDst >= 0) break;
        res = await runner.dispatchAction('start_new_game', st, {'suits': 1});
        st = res.state ?? st;
      }
      if (hSrc < 0 || hDst < 0) {
        throw StateError('Smart hint did not find any move across 8 deals!');
      }

      // 5. Verify 100% Manual Placement (NO auto-move on single board_tap!) + Smooth Curved Flight on Destination Tap
      final srcColBefore = (st['columns'] as List)[hSrc] as List;
      final dstColBeforeLen = ((st['columns'] as List)[hDst] as List).length;
      final srcX = _colCenterX(hSrc);
      final srcY = _cardCenterY(srcColBefore, hIdx);
      final dstX = _colCenterX(hDst);
      final dstY = 120.0;

      // Single tap MUST ONLY select — ZERO auto-move!
      res = await runner.dispatchAction('board_tap', st, {'x': srcX, 'y': srcY});
      st = res.state ?? st;
      if (!res.ok ||
          st['moves'] != 0 ||
          st['flight'] != null ||
          st['selCol'] != hSrc ||
          st['selIdx'] != hIdx) {
        throw StateError(
          'Single tap should ONLY select (no auto-move)! sel=(${st['selCol']},${st['selIdx']}), moves=${st['moves']}, flight=${st['flight']}',
        );
      }

      // Second tap on chosen destination column launches smooth curved card flight!
      res = await runner.dispatchAction('board_tap', st, {'x': dstX, 'y': dstY});
      st = res.state ?? st;
      final moveFl = st['flight'] as Map?;
      if (!res.ok ||
          moveFl == null ||
          moveFl['kind'] != 'move' ||
          moveFl['dstCol'] != hDst ||
          st['moves'] != 1 ||
          st['score'] != 499) {
        throw StateError(
          'Destination tap did not launch smooth flight! flight=$moveFl, moves=${st['moves']}, score=${st['score']}, err=${res.error}',
        );
      }
      // Step game_tick until flight lands cleanly!
      var ticks = 0;
      while (st['flight'] != null && ticks < 20) {
        res = await runner.dispatchAction('game_tick', st, const {});
        st = res.state ?? st;
        ticks++;
      }
      final dstColAfterLen = ((st['columns'] as List)[hDst] as List).length;
      if (st['flight'] != null || dstColAfterLen <= dstColBeforeLen) {
        throw StateError(
          'Card flight did not land cleanly! ticks=$ticks, dstLen=$dstColAfterLen vs $dstColBeforeLen',
        );
      }
      stdout.writeln(
        '  5/10 Zero Auto-Move Selection + Smooth Curved Card-Flight Landing ($ticks ticks, Moves=1, Score=499) PASSED!',
      );

      // 6. Undo + True Finger Drag-and-Drop (down -> move -> up) + Invalid Drop Snap-Back!
      final colsBeforeUndo = '${st['columns']}';
      res = await runner.dispatchAction('undo_move', st, const {});
      st = res.state ?? st;
      if (!res.ok || st['moves'] != 0 || '${st['columns']}' == colsBeforeUndo) {
        throw StateError('Undo failed before drag test: moves=${st['moves']}');
      }

      // Drag from source card to invalid column (same column) -> smooth snap-back flight!
      res = await runner.dispatchAction(
        'board_drag',
        st,
        {'phase': 'down', 'x': srcX, 'y': srcY},
      );
      st = res.state ?? st;
      res = await runner.dispatchAction(
        'board_drag',
        st,
        {'phase': 'move', 'x': srcX + 2.0, 'y': srcY - 10.0},
      );
      st = res.state ?? st;
      if (st['dragActive'] != true || st['dragPendingCol'] != hSrc) {
        throw StateError('Drag did not lift card stack cleanly!');
      }
      res = await runner.dispatchAction(
        'board_drag',
        st,
        {'phase': 'up', 'x': srcX, 'y': srcY - 10.0},
      );
      st = res.state ?? st;
      if ((st['flight'] as Map?)?['kind'] != 'snap') {
        throw StateError('Invalid drag drop did not trigger smooth snap-back flight!');
      }
      while (st['flight'] != null) {
        res = await runner.dispatchAction('game_tick', st, const {});
        st = res.state ?? st;
      }

      // Now drag from source card -> valid destination column hDst!
      res = await runner.dispatchAction(
        'board_drag',
        st,
        {'phase': 'down', 'x': srcX, 'y': srcY},
      );
      st = res.state ?? st;
      res = await runner.dispatchAction(
        'board_drag',
        st,
        {'phase': 'move', 'x': dstX, 'y': dstY},
      );
      st = res.state ?? st;
      res = await runner.dispatchAction(
        'board_drag',
        st,
        {'phase': 'up', 'x': dstX, 'y': dstY},
      );
      st = res.state ?? st;
      if ((st['flight'] as Map?)?['kind'] != 'move' || st['moves'] != 1) {
        throw StateError('Drag-and-drop onto valid column did not launch move flight!');
      }
      while (st['flight'] != null) {
        res = await runner.dispatchAction('game_tick', st, const {});
        st = res.state ?? st;
      }
      stdout.writeln(
        '  6/10 True Finger Drag-and-Drop (Lift, Hover, Snap-Back & Glide-In Landing) PASSED!',
      );

      // 7. Unlimited Undo restores exact board state cleanly
      final beforeUndo2 = '${st['columns']}';
      res = await runner.dispatchAction('undo_move', st, const {});
      st = res.state ?? st;
      if (!res.ok || st['moves'] != 0 || '${st['columns']}' == beforeUndo2) {
        throw StateError('Unlimited Undo failed to restore board state!');
      }
      stdout.writeln('  7/10 Unlimited Undo State Restoration PASSED!');

      // 8. Flying 10-Card Stock Deal Cascade (tap bottom-right stock OR deal_stock_row -> 10 flying cards -> stock 50->40)
      res = await runner.dispatchAction('board_tap', st, {'x': 88.0, 'y': 10.0});
      st = res.state ?? st;
      if (!res.ok ||
          (st['stock'] as List).length != 40 ||
          (st['dealQueue'] as List).length != 9 ||
          (st['flight'] as Map?)?['kind'] != 'deal') {
        throw StateError(
          'Flying stock deal start failed: stock=${(st['stock'] as List).length}, queue=${(st['dealQueue'] as List).length}, flight=${st['flight']}',
        );
      }
      var dealTicks = 0;
      while ((st['flight'] != null || (st['dealQueue'] as List).isNotEmpty) &&
          dealTicks < 120) {
        res = await runner.dispatchAction('game_tick', st, const {});
        st = res.state ?? st;
        dealTicks++;
      }
      if (st['flight'] != null || (st['dealQueue'] as List).isNotEmpty) {
        throw StateError('Flying 10-card deal cascade did not complete in $dealTicks ticks!');
      }
      var tabAfterDeal = 0;
      for (final c in (st['columns'] as List)) {
        tabAfterDeal += (c as List).length;
      }
      if (tabAfterDeal < 51) {
        throw StateError('Unexpected tableau card count after flying deal: $tabAfterDeal');
      }
      stdout.writeln(
        '  8/10 Flying 10-Card Stock Deal Cascade (Stock 50→40 in $dealTicks ticks) PASSED!',
      );

      // 9. Felt Themes, Card Backs, Stats, Rules, Settings, EN Localization & 100% Pure Generic ui.canvas Architecture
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
      res = await runner.dispatchAction('resume_game', st, const {});
      st = res.state ?? st;
      final liveTree = '${res.uiTree}';
      if (!res.ok ||
          !liveTree.contains('canvas') ||
          !liveTree.contains('board_drag') ||
          !liveTree.contains('board_tap') ||
          !liveTree.contains('ticker') ||
          liveTree.contains('spiderTable')) {
        throw StateError('Expected 100% pure generic ui.canvas + ui.ticker tree!');
      }
      stdout.writeln(
        '  9/10 Win7 Themes, Card Backs, Screens, AR/EN Localization & Pure Generic ui.canvas PASSED!',
      );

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
    '\nALL 10/10 E2E CHECKS PASSED FOR Quds Spider Solitaire (Win7 Edition) v2.0.0!',
  );
}
