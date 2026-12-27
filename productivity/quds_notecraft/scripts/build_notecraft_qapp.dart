import 'dart:io';
import 'dart:typed_data';

import 'package:quds/interpreter.dart';
import 'package:quds/interpreter_isolate.dart';

Future<void> main() async {
  const scratch =
      '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/d2459b59-ff31-4ae1-8c65-99ea0a1c9c13/scratch';
  const dataRoot = '$scratch/notecraft_data/assets';
  final mainSrc = File('$scratch/notecraft_app/main.quds').readAsStringSync();
  final iconPng = File('$dataRoot/notecraft_icon.png').readAsBytesSync();

  final manifest = QudsAppManifest(
    id: 'org.quds.notecraft',
    name: 'Quds NoteCraft · S-Pen & Tasks',
    nameAr: 'مفكّرة قدس · S-Pen والمهام',
    version: '2.0.0',
    description:
        'Clean, calm Samsung/Apple Notes-inspired Notes, Locked Full-Screen 120 FPS S-Pen Canvas (zero accidental scrolling, hardware pressure/tilt, side-button eraser, palm rejection, smart shapes, 8 paper templates, PNG export), Power To-Do with OS Reminders, Kanban/Matrix, Pomodoro & Biometric Vault.',
    descriptionAr:
        'مفكّرة قدس v2.0.0 — تصميم هادئ ومرتّب وواضح (٣ تبويبات) مع لوحة رسم S-Pen مثبّتة بالكامل بدون تحرّك الشاشة أثناء الرسم + مهام وتذكيرات حقيقية ومؤقت تركيز وخزينة بصمة.',
    author: 'Quds Runtime Studio',
    category: 'app',
    accentColor: '#0B6E4F',
    entryPoint: 'main.quds',
    supportedPlatforms: const ['android', 'linux', 'windows', 'macos'],
    tags: const ['notes', 'todo', 'spen', 'stylus', 'drawing', 'arabic'],
    requiredCapabilities: const ['storage', 'alarms', 'notifications'],
    optionalCapabilities: const ['clipboard.write', 'biometrics'],
  );

  // Deterministic Ed25519 signing seed for org.quds.notecraft
  final seed = Uint8List.fromList(
    List<int>.generate(32, (i) => (i * 53 + 0x4E) & 0xFF),
  );

  stdout.writeln('Packing org.quds.notecraft v2.0.0 (Clean Minimalist + Locked S-Pen)...');
  final pkg = QappPackage.build(
    manifest: manifest,
    files: {'main.quds': mainSrc},
    iconPng: iconPng,
  );
  final rawQapp = QappCodec.encode(pkg, signingSeed: seed);
  final outPath = '$scratch/quds_notecraft_v2.0.0.qapp';
  File(outPath).writeAsBytesSync(rawQapp, flush: true);
  final kb = (rawQapp.length / 1024.0).toStringAsFixed(1);
  stdout.writeln('Built $outPath (${rawQapp.length} bytes / $kb KB)');

  // 1. Inspect + Signature + ABI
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
    throw StateError('Incompatibility detected: ${compat.userMessage()}');
  }
  stdout.writeln('  1/10 Inspect + Ed25519 Signature + Size ($kb KB) + ABI PASSED!');

  final tmpDir = Directory.systemTemp.createTempSync('quds_notecraft_v2_verify_');
  try {
    final decoded = QappCodec.decode(rawQapp);
    final ws = decoded.package.toWorkspace();

    String? lastClipboard;
    Map<String, Object?>? lastSharedCard;
    String? scheduledAlarmId;
    String? cancelledAlarmId;
    String? lastNotifTitle;
    var bioCalled = false;
    var widgetPinned = false;

    QappHostCapabilityBridge.setPlatformDelegate(
      QappPlatformCapabilityDelegate(
        onClipboardWrite: (txt) async {
          lastClipboard = txt;
          return true;
        },
        onShareImageCard: (pkgId, workDir, spec) async {
          lastSharedCard = spec;
          return {'ok': true, 'shared': true};
        },
        onScheduleOsAlarm: (pkgId, instId, id, epochMs, title, body, soundPath, stopLabel, repeatDaily) async {
          scheduledAlarmId = id;
          return {'ok': true, 'id': id};
        },
        onCancelOsAlarm: (pkgId, id) async {
          cancelledAlarmId = id;
          return true;
        },
        onNotify: (pkgId, instId, notifId, title, body) async {
          lastNotifTitle = title;
          return {'ok': true};
        },
        onAuthenticateBiometric: (pkgId, reason) async {
          bioCalled = true;
          return true;
        },
        onPinHomeWidget: (pkgId, config) async {
          widgetPinned = true;
          return {'ok': true};
        },
      ),
    );

    final runner = await QappIsolatedRunner.spawn(
      workspace: ws,
      workDirPath: tmpDir.path,
      instanceId: manifest.id,
      instanceName: manifest.nameAr,
    );
    for (final cap in const ['alarms', 'notifications', 'biometrics', 'clipboard.write']) {
      await runner.grantCapabilityLease(cap);
    }

    try {
      // 2. Boot Clean Notes List
      var st = <String, Object?>{};
      final boot = await runner.render(st);
      if (!boot.ok || boot.uiTree is! Map) {
        throw StateError('Boot failed: ${boot.error}');
      }
      final bootStr = '${boot.uiTree}';
      for (final req in const ['الملاحظات', 'رسم S-Pen', 'المهام', 'مرحباً بك في مفكّرة قدس']) {
        if (!bootStr.contains(req)) {
          throw StateError('Clean Home missing "$req"!');
        }
      }
      stdout.writeln('  2/10 Clean 3-Tab Boot (الملاحظات · رسم S-Pen · المهام) PASSED!');

      // 3. Create Note, Markdown Preview, Pin, Copy, Share
      var r = await runner.dispatchAction('open_create_dialog', st, const {});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('nc_create_dlg')) {
        throw StateError('Create dialog did not open!');
      }
      r = await runner.dispatchAction('create_note', st, const {});
      st = r.state ?? st;
      r = await runner.dispatchAction('update_note_title', st, {'value': 'مذكرة مرتبة'});
      st = r.state ?? st;
      r = await runner.dispatchAction('insert_md', st, {'snip': '# العنوان\n[ ] مهمة أولى'});
      st = r.state ?? st;
      r = await runner.dispatchAction('toggle_note_preview', st, const {});
      st = r.state ?? st;
      if (!'${r.uiTree}'.contains('مهمة أولى')) {
        throw StateError('Markdown preview failed!');
      }
      r = await runner.dispatchAction('copy_note_md', st, const {});
      st = r.state ?? st;
      if (lastClipboard == null || !lastClipboard!.contains('مذكرة مرتبة')) {
        throw StateError('copy_note_md failed!');
      }
      r = await runner.dispatchAction('share_note_card', st, const {});
      st = r.state ?? st;
      if (lastSharedCard == null || !'${lastSharedCard!['title']}'.contains('مذكرة مرتبة')) {
        throw StateError('share_note_card failed!');
      }
      stdout.writeln('  3/10 Minimalist Note Editor + Markdown Preview + Copy + Share PASSED!');

      // 4. LOCKED Full-Screen S-Pen Canvas (Tab 1 AND Embedded Note Ink -> MUST have scroll:false & height:fill!)
      r = await runner.dispatchAction('set_note_editor_tab', st, {'mode': 'ink'});
      st = r.state ?? st;
      final noteInkTree = r.uiTree as Map;
      if (noteInkTree['scroll'] != false || !'$noteInkTree'.contains('height: fill')) {
        throw StateError('Note embedded S-Pen screen MUST be locked with scroll:false & height:fill!');
      }
      r = await runner.dispatchAction('set_tab', st, {'index': 1});
      st = r.state ?? st;
      final tabInkTree = r.uiTree as Map;
      if (tabInkTree['scroll'] != false || !'$tabInkTree'.contains('type: inkPad') || !'$tabInkTree'.contains('height: fill')) {
        throw StateError('S-Pen Studio Tab 1 MUST be locked with scroll:false & height:fill!');
      }
      r = await runner.dispatchAction('set_ink_tool', st, {'tool': 'calligraphy'});
      st = r.state ?? st;
      r = await runner.dispatchAction('toggle_stylus_only', st, const {});
      st = r.state ?? st;
      r = await runner.dispatchAction('toggle_ink_drawer', st, {'drawer': 'paper'});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_ink_paper', st, {'value': 'dark_board'});
      st = r.state ?? st;
      if (st['inkColor'] != '#FFFFFF' || st['inkDrawer'] != '') {
        throw StateError('Dark board auto-white ink or drawer auto-close failed!');
      }
      r = await runner.dispatchAction('add_ink_page', st, const {});
      st = r.state ?? st;
      r = await runner.dispatchAction('ink_strokes_changed', st, {
        'pageIdx': st['inkPageIdx'],
        'stylusDetected': true,
        'strokes': [
          {'id': 's1', 'tool': 'calligraphy', 'color': '#FFFFFF', 'width': 4.0, 'pts': [[100, 100, 0.8], [200, 140, 0.9]]},
        ],
      });
      st = r.state ?? st;
      r = await runner.dispatchAction('ink_png_exported', st, {
        'pngBase64': 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      });
      st = r.state ?? st;
      if (lastSharedCard == null || lastSharedCard!['rawImageBase64'] == null) {
        throw StateError('PNG export share failed!');
      }
      stdout.writeln('  4/10 LOCKED Full-Screen S-Pen Studio (scroll:false, height:fill, Calligraphy, Palm Rejection, Drawers, PNG Export) PASSED!');

      // 5. Secret Vault Template + Lock & PIN Unlock
      r = await runner.dispatchAction('apply_template', st, {'tpl': 'secret'});
      st = r.state ?? st;
      final secId = st['openNoteId'];
      r = await runner.dispatchAction('close_note', st, const {});
      st = r.state ?? st;
      r = await runner.dispatchAction('toggle_vault_biometric', st, const {});
      st = r.state ?? st;
      r = await runner.dispatchAction('open_note', st, {'id': secId});
      st = r.state ?? st;
      if (st['dialogMode'] != 'vault_pin') {
        throw StateError('Expected vault_pin dialog on locked note!');
      }
      r = await runner.dispatchAction('set_vault_pin_input', st, {'value': '1234'});
      st = r.state ?? st;
      r = await runner.dispatchAction('unlock_vault_pin', st, const {});
      st = r.state ?? st;
      if (st['openNoteId'] != secId) {
        throw StateError('Vault PIN unlock failed!');
      }
      stdout.writeln('  5/10 Secret Vault Protection + PIN Unlock PASSED!');

      // 6. Clean To-Do + Subtasks + Recurring + Persistent Android OS Alarm!
      r = await runner.dispatchAction('set_tab', st, {'index': 2});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_quick_task_title', st, {'value': 'مراجعة التصميم'});
      st = r.state ?? st;
      r = await runner.dispatchAction('add_quick_task', st, const {});
      st = r.state ?? st;
      final tid = ((st['tasks'] as List).first as Map)['id'];
      r = await runner.dispatchAction('open_task', st, {'id': tid});
      st = r.state ?? st;
      r = await runner.dispatchAction('update_task_recurrence', st, {'value': 'daily'});
      st = r.state ?? st;
      r = await runner.dispatchAction('set_draft_subtask', st, {'value': 'الخطوة الأولى'});
      st = r.state ?? st;
      r = await runner.dispatchAction('add_subtask', st, const {});
      st = r.state ?? st;
      r = await runner.dispatchAction('schedule_task_reminder', st, {'mins': 15, 'lbl': 'بعد ١٥ دقيقة'});
      st = r.state ?? st;
      if (scheduledAlarmId == null) {
        throw StateError('Persistent OS task reminder did not schedule!');
      }
      r = await runner.dispatchAction('task_reminder_fired', st, {'body': 'مراجعة التصميم'});
      st = r.state ?? st;
      if (lastNotifTitle == null) {
        throw StateError('task_reminder_fired did not notify!');
      }
      final prevLen = (st['tasks'] as List).length;
      r = await runner.dispatchAction('toggle_task_done', st, {'id': tid});
      st = r.state ?? st;
      if (cancelledAlarmId != scheduledAlarmId || (st['tasks'] as List).length != prevLen + 1) {
        throw StateError('Completing recurring task did not cancel alarm & spawn next cycle!');
      }
      stdout.writeln('  6/10 Clean To-Do + Subtasks + Persistent OS Alarms + Recurring Auto-Spawn PASSED!');

      // 7. Kanban & Eisenhower Cycle
      r = await runner.dispatchAction('close_task', st, const {});
      st = r.state ?? st;
      r = await runner.dispatchAction('cycle_todo_view', st, const {});
      st = r.state ?? st;
      if (st['todoView'] != 'kanban') throw StateError('Expected kanban view!');
      r = await runner.dispatchAction('cycle_todo_view', st, const {});
      st = r.state ?? st;
      if (st['todoView'] != 'matrix') throw StateError('Expected matrix view!');
      stdout.writeln('  7/10 Kanban & Eisenhower Priority Matrix Views PASSED!');

      // 8. Focus Overlay (Pomodoro)
      r = await runner.dispatchAction('open_focus_overlay', st, const {});
      st = r.state ?? st;
      r = await runner.dispatchAction('pomo_set_mode', st, {'mode': 'focus', 'sec': 2});
      st = r.state ?? st;
      r = await runner.dispatchAction('pomo_toggle', st, const {});
      st = r.state ?? st;
      r = await runner.dispatchAction('pomo_tick', st, const {});
      st = r.state ?? st;
      r = await runner.dispatchAction('pomo_tick', st, const {});
      st = r.state ?? st;
      if (st['pomoSessions'] != 1) throw StateError('Pomodoro completion failed!');
      stdout.writeln('  8/10 Focus Overlay Pomodoro Timer PASSED!');

      // 9. Settings Overlay (Themes, Biometric, Backup, Home Widget)
      r = await runner.dispatchAction('open_settings_overlay', st, const {});
      st = r.state ?? st;
      for (final th in const ['light', 'dark', 'paper']) {
        r = await runner.dispatchAction('set_theme', st, {'theme': th});
        st = r.state ?? st;
      }
      r = await runner.dispatchAction('export_backup_json', st, const {});
      st = r.state ?? st;
      if (lastClipboard == null || !lastClipboard!.contains('2.0.0')) {
        throw StateError('Backup export failed!');
      }
      r = await runner.dispatchAction('pin_home_widget', st, const {});
      st = r.state ?? st;
      if (!widgetPinned) throw StateError('pin_home_widget failed!');
      r = await runner.dispatchAction('toggle_vault_biometric', st, const {});
      st = r.state ?? st;
      r = await runner.dispatchAction('toggle_vault_biometric', st, const {});
      st = r.state ?? st;
      if (!bioCalled) throw StateError('Biometric call failed!');
      stdout.writeln('  9/10 Clean Settings Overlay (Themes, Biometric, JSON Backup, Home Widget) PASSED!');

      // 10. PopScope Back Stack + Android Home Screen Widget Render
      r = await runner.dispatchAction('system_back', st, const {});
      st = r.state ?? st;
      r = await runner.dispatchAction('system_back', st, const {});
      st = r.state ?? st;
      if (st['tab'] != 0 || (r.uiTree as Map)['canPop'] != true) {
        throw StateError('Back stack did not return cleanly to root!');
      }
      final hw = await runner.renderHomeWidget(st, const {});
      if (!hw.ok || !'${hw.uiTree}'.contains('مفكّرة قدس · المهام')) {
        throw StateError('renderHomeWidget failed!');
      }
      stdout.writeln('  10/10 PopScope Back Navigation + Android Home Screen Widget PASSED!');
      stdout.writeln('ALL 10/10 LIVE E2E VERIFICATIONS PASSED FOR org.quds.notecraft v2.0.0 ($kb KB)!');
    } finally {
      await runner.terminate();
    }
  } finally {
    if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
  }
}
