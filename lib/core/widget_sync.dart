import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

import 'app.dart';
import 'lines.dart';
import 'models.dart';
import 'widget_bridge.dart';

/// Keeps the home-screen widgets fed. The app owns every line-picking rule
/// (Random, shuffle bags, riddles, new words); it writes the next lines
/// for each pet into a queue that the widget simply pops.
class WidgetSync with WidgetsBindingObserver {
  WidgetSync._();
  static final WidgetSync i = WidgetSync._();

  /// Lines queued per pet and "They say" choice. Big enough that the widget
  /// rarely runs dry between app opens (it falls back to the pet's own sounds
  /// when it does); ~20 KB per queue.
  static const queueSize = 200;
  Timer? _debounce;
  bool _running = false;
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

  static String _hex(Color c) => '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}';

  Map<String, Object?> _lineJson(Line l) => {
        'tag': l.tag,
        'dot': _hex(l.dot),
        // Widgets can't show answer buttons, so a quiz goes as a riddle:
        // the question with A) B) C) choices, and the right one on the next tap.
        'text': l.flatText,
        if (l.flatAnswer != null) 'answer': l.flatAnswer,
      };

  /// Pull widget boops in, then push state and top up every queue.
  Future<void> sync() async {
    if (_running) return;
    _running = true;
    try {
      final s = Pp.state;

      // 1. Boops made on the home screen count like any other boop.
      final boops = await WidgetBridge.takeBoops();
      boops.forEach((id, n) {
        if (n > 0) s.addBoops(id, n);
      });

      // 2. Which pets need lines, in which category.
      final widgets = await WidgetBridge.widgets();
      final needs = <String, Set<String>>{};
      void need(String petId, String cat) => (needs[petId] ??= {}).add(cat);
      for (final id in s.adopted) {
        need(id, Says.parse(s.says[id]).encode());
      }
      for (final w in widgets) {
        // The native side reports who lives on each widget (Android: its
        // saved config; iOS: the widget's Edit Widget choice).
        final pet = w.pet;
        if (pet == null || !s.isAdopted(pet)) continue;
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
      for (final e in needs.entries) {
        final pet = Pp.reg.byId(e.key);
        if (pet == null) continue;
        final name = s.nameOf(pet.id, pet.name);
        for (final cat in e.value) {
          final key = 'queue.${pet.id}.$cat';
          active.add(key);
          final mode = Says.parse(cat);
          final sig = mode.cats.contains(Cat.day) ? '$name|$today' : name;
          final fresh = await WidgetBridge.get('qsig.${pet.id}.$cat') != sig;
          final existing = fresh ? null : await WidgetBridge.get(key);
          final list = existing == null ? <Object?>[] : (jsonDecode(existing) as List).toList();
          // The shuffle bags show every line once before any comes back, so
          // small pools (a pet's sounds, this week's history) go round again
          // in a new order, like in the app. Just never the same line twice
          // in a row where one round ends and the next begins.
          while (list.length < queueSize) {
            var l = Pp.picker.next(pet, mode, name);
            final last = list.isEmpty ? null : (list.last as Map)['text'];
            if (l.text == last) l = Pp.picker.next(pet, mode, name);
            list.add(_lineJson(l));
          }
          out[key] = jsonEncode(list);
          out['qsig.${pet.id}.$cat'] = sig;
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
      // Only send what changed, and only redraw widgets when something they
      // show changed (booping in the app used to redraw every widget).
      final changed = {for (final e in out.entries) if (_pushed[e.key] != e.value) e.key: e.value};
      if (changed.isNotEmpty) {
        await WidgetBridge.put(changed);
        _pushed.addAll(changed);
        if (changed.containsKey('state')) await WidgetBridge.refresh();
      }
      WidgetBridge.changes.value++;
    } finally {
      _running = false;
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

  /// Pets currently shown on a home-screen widget.
  Future<Set<String>> petsOnWidgets() async {
    final ws = await WidgetBridge.widgets();
    return {for (final w in ws) if (w.pet != null) w.pet!};
  }

  Future<bool> addToHomeScreen(Pet pet) => WidgetBridge.requestPin(pet.id);
}
