import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';

import '../games/packs.dart';
import '../stage/reactions.dart';
import 'app.dart';
import 'lines.dart';
import 'models.dart';
import 'widget_art.dart';
import 'widget_bridge.dart';

/// Keeps the home-screen widgets fed. The app owns every line-picking rule
/// (Random, what's been seen, riddles, new words); it writes the next lines
/// for each pet into a queue that the widget simply pops.
class WidgetSync with WidgetsBindingObserver {
  WidgetSync._();
  static final WidgetSync i = WidgetSync._();

  /// Lines queued per pet and "They say" choice. Big enough that the widget
  /// rarely runs dry between app opens (it falls back to the pet's own sounds
  /// when it does); ~10 KB per queue. Queued lines are only set aside
  /// ([LinePicker.reserved]); they count as seen when the widget shows them,
  /// so a queue thrown away doesn't use any lines up.
  static const queueSize = 100;

  /// Part of every queue's signature: bump it to rebuild all queues once
  /// (v2: lines carry their fingerprint; v3: and the pose to show, 21 Dec 2026;
  /// v4: no history on Random and no boop counts, 25 Dec 2026).
  static const _queueFormat = 'v4';
  Timer? _debounce;
  bool _running = false;
  bool _again = false; // asked to sync while one was running
  final Map<String, String> _pushed = {}; // last values sent, to skip no-op writes and redraws

  Future<void> start() async {
    if (!WidgetBridge.supported) return;
    await WidgetBridge.init();
    WidgetsBinding.instance.addObserver(this);
    Pp.state.addListener(_soon);
    await sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed || state == AppLifecycleState.paused) sync();
  }

  void _soon() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 1500), sync);
  }

  /// What each pet last said in the app since the last sync.
  final Map<String, Line> _said = {};

  /// A pet said [l] on its page. Its widgets say it too from the next sync
  /// (after a pause in booping, or on leaving the app), in the same write and
  /// redraw as the new boop count; nothing is sent while booping.
  void said(String petId, Line l) {
    if (WidgetBridge.supported) _said[petId] = l;
  }

  /// What to store so widgets say [l]: their own line and riddle answer keys
  /// (Android keeps them per widget, iOS per pet). An empty value removes a key.
  static Map<String, String> saidEntries(String owner, Line l) {
    final answer = l.flatAnswer;
    return {
      'line.$owner': jsonEncode({
        'tag': answer == null ? l.tag : '${l.tag} · tap to answer',
        'dot': _hex(l.dot),
        'text': l.flatText,
        if (answer != null) 'answer': answer,
      }),
      'answer.$owner': answer ?? '',
    };
  }

  static String _hex(Color c) => '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}';

  final _rng = Random();

  Map<String, Object?> _lineJson(Line l) {
    final face = moodFor(l, _rng);
    final wear = wearFor(l, face, _rng);
    return {
        'tag': l.tag,
        'dot': _hex(l.dot),
        // Widgets can't show answer buttons, so a quiz goes as a riddle:
        // the question with A) B) C) choices, and the right one on the next tap.
        'text': l.flatText,
        if (l.flatAnswer != null) 'answer': l.flatAnswer,
        if (l.id != null) 'id': l.id,
        // The pose the widget shows with it (pictures: WidgetArt).
        'face': face,
        if (wear != null) 'wear': wear,
      };
  }

  /// Pull widget boops in, then push state and top up every queue.
  Future<void> sync() async {
    if (_running) {
      _again = true; // e.g. leaving the app mid-sync: the last line still goes out
      return;
    }
    _running = true;
    try {
      final s = Pp.state;
      await Packs.loadWords(); // so queues don't give a coming Chewed word away

      // 1. Boops made on the home screen count like any other boop.
      final boops = await WidgetBridge.takeBoops();
      boops.forEach((id, n) {
        if (n > 0) s.addBoops(id, n);
      });
      // ...and lines a widget showed count as seen.
      final shown = await WidgetBridge.takeSeen();
      if (shown.isNotEmpty) Pp.picker.markSeen(shown);

      // 2. Which pets need lines, in which category.
      final widgets = await WidgetBridge.widgets();
      placed = _petsOf(widgets);
      final needs = <String, Set<String>>{};
      void need(String petId, String cat) => (needs[petId] ??= {}).add(cat);
      for (final id in s.adopted) {
        need(id, Says.parse(s.says[id]).encode());
      }
      final onWidgets = <String>{};
      final poses = <String, Set<(String, String?)>>{};
      for (final w in widgets) {
        // The native side reports who lives on each widget (Android: its
        // saved config; iOS: the widget's Edit Widget choice).
        final pet = w.pet;
        if (pet == null || !s.isAdopted(pet)) continue;
        onWidgets.add(pet);
        need(pet, Says.parse(s.says[pet]).encode()); // same setting as the app
      }

      // 3. Top up queues to [queueSize]. Each pet + "They say" choice has its
      // own queue, so changing either starts a fresh list. A queue is thrown
      // away and rebuilt when what's baked into its lines changed: the pet's
      // name (roasts and fortunes use it) or, for This week in history, the day.
      final out = <String, String>{};
      final now = DateTime.now();
      final today = '${now.year}-${now.month}-${now.day}';
      final active = <String>[];
      // First read what's still queued, so it's set aside again; lines in
      // queues that get rebuilt or dropped go back to the pool. Then top up.
      final reserved = <String>{};
      final todo = <({Pet pet, String cat, Says mode, String name, String sig, List<Object?> list})>[];
      for (final e in needs.entries) {
        final pet = Pp.reg.byId(e.key);
        if (pet == null) continue;
        final name = s.nameOf(pet.id, pet.name);
        for (final cat in e.value) {
          active.add('queue.${pet.id}.$cat');
          final mode = Says.parse(cat);
          final sig = '$_queueFormat|${mode.cats.contains(Cat.day) ? '$name|$today' : name}';
          final fresh = await WidgetBridge.get('qsig.${pet.id}.$cat') != sig;
          final existing = fresh ? null : await WidgetBridge.get('queue.${pet.id}.$cat');
          final list = existing == null ? <Object?>[] : (jsonDecode(existing) as List).toList();
          for (final l in list) {
            final id = (l as Map)['id'];
            if (id is String) reserved.add(id);
          }
          todo.add((pet: pet, cat: cat, mode: mode, name: name, sig: sig, list: list));
        }
      }
      Pp.picker.setReserved(reserved);
      for (final q in todo) {
        final list = q.list;
        // Small pools (a pet's sounds, this week's history) go round again,
        // least recently seen first; just never the same line twice in a row.
        while (list.length < queueSize) {
          var l = Pp.picker.next(q.pet, q.mode, q.name, reserve: true);
          final last = list.isEmpty ? null : (list.last as Map)['text'];
          if (l.text == last) l = Pp.picker.next(q.pet, q.mode, q.name, reserve: true);
          list.add(_lineJson(l));
        }
        out['queue.${q.pet.id}.${q.cat}'] = jsonEncode(list);
        out['qsig.${q.pet.id}.${q.cat}'] = q.sig;
        // Pictures for every pose in the queue, for pets that live on a widget.
        if (onWidgets.contains(q.pet.id)) {
          final set = poses[q.pet.id] ??= {};
          for (final l in list) {
            final m = l as Map;
            final face = m['face'];
            if (face is String) set.add((face, m['wear'] as String?));
          }
        }
      }
      // Drop queues nobody uses any more (pet swapped out, "They say" changed).
      final before = await WidgetBridge.get('queues');
      if (before != null) {
        for (final k in (jsonDecode(before) as List).cast<String>()) {
          if (active.contains(k)) continue;
          final sigKey = k.replaceFirst('queue.', 'qsig.');
          out[k] = '';
          out[sigKey] = '';
          _pushed.remove(k);
          _pushed.remove(sigKey);
        }
      }
      out['queues'] = jsonEncode(active);

      // Boops so far (the widget adds its own untaken ones), and when the app
      // last saw each pet booped, so widget pets get bored or doze off when
      // nobody's been round.
      out['boopTotals'] = jsonEncode(s.boops);
      final active0 = _lastActive ??= await _readLastActive();
      final nowMs = now.millisecondsSinceEpoch;
      for (final e in s.boops.entries) {
        if (_seenTotals[e.key] != null && e.value > _seenTotals[e.key]!) active0[e.key] = nowMs;
      }
      _seenTotals
        ..clear()
        ..addAll(s.boops);
      for (final p in s.adopted) {
        active0.putIfAbsent(p, () => nowMs); // just adopted: wide awake
      }
      out['lastActive'] = jsonEncode(active0);

      // 4. The state the widget needs to draw.
      out['state'] = jsonEncode({
        'adopted': s.adopted,
        'nicknames': s.nicknames,
        'says': s.says,
        'lastPet': s.lastPet,
        'widgetSound': s.widgetSound,
        'widgetHaptics': s.widgetHaptics,
        'names': {for (final p in Pp.reg.all) p.id: p.name},
      });
      // The last thing each pet said in the app, for the widgets it's on. Sent
      // once: after that the widget moves on by itself, and a later sync must
      // not put an old line back.
      final said = Map.of(_said);
      final lines = <String, String>{};
      for (final w in widgets) {
        final l = said[w.pet];
        if (l != null) lines.addAll(saidEntries(WidgetBridge.isIOS ? w.pet! : '${w.id}', l));
      }
      said.forEach((id, l) {
        if (identical(_said[id], l)) _said.remove(id);
      });
      // Only send what changed, and only redraw widgets when something they
      // show changed (booping in the app used to redraw every widget).
      final changed = {for (final e in out.entries) if (_pushed[e.key] != e.value) e.key: e.value};
      if (changed.isNotEmpty || lines.isNotEmpty) {
        await WidgetBridge.put({...changed, ...lines});
        _pushed.addAll(changed);
        if (lines.isNotEmpty || changed.containsKey('state') || changed.containsKey('boopTotals')) await WidgetBridge.refresh();
      }
      WidgetBridge.changes.value++;
      // Draw any new pet pictures after the queues are out (in the
      // background), then redraw the widgets with them.
      if (poses.isNotEmpty) {
        unawaited(WidgetArt.update(poses, Pp.reg.byId).then((drew) {
          if (drew) WidgetBridge.refresh();
        }));
      }
    } finally {
      _running = false;
    }
    if (_again) {
      _again = false;
      await sync();
    }
  }

  Map<String, int>? _lastActive;
  final Map<String, int> _seenTotals = {};

  Future<Map<String, int>> _readLastActive() async {
    try {
      final raw = await WidgetBridge.get('lastActive');
      if (raw == null || raw.isEmpty) return {};
      return (jsonDecode(raw) as Map).map((k, v) => MapEntry(k as String, (v as num).toInt()));
    } catch (_) {
      return {};
    }
  }

  /// Saves who lives on one widget (the Customise sheet).
  Future<void> saveConfig(int widgetId, {required String pet}) async {
    await WidgetBridge.put({
      'cfg.$widgetId': jsonEncode({'pet': pet}),
    });
    await sync();
  }

  Future<Map<String, dynamic>?> config(int widgetId) async {
    final raw = await WidgetBridge.get('cfg.$widgetId');
    return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
  }

  /// Pets on widgets when last asked, for drawing a page right away.
  Set<String>? placed;
  static Set<String> _petsOf(List<({int id, String? pet})> ws) => {for (final w in ws) if (w.pet != null) w.pet!};

  /// Pets currently shown on a home-screen widget.
  Future<Set<String>> petsOnWidgets() async {
    return placed = _petsOf(await WidgetBridge.widgets());
  }

  Future<bool> addToHomeScreen(Pet pet) => WidgetBridge.requestPin(pet.id);
}
