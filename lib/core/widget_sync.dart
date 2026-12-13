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

  static const queueSize = 20;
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
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) sync();
    if (s == AppLifecycleState.paused) sync();
  }

  void _soon() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 1500), sync);
  }

  static String _hex(Color c) => '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}';

  Map<String, Object?> _lineJson(Line l) => {
        'tag': l.tag,
        'dot': _hex(l.dot),
        'text': l.text,
        if (l.answer != null) 'answer': l.answer,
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
        need(id, s.says[id] ?? Cat.random.name);
      }
      for (final w in widgets) {
        final cfgRaw = await WidgetBridge.get('cfg.${w.id}');
        if (cfgRaw == null) continue;
        final cfg = jsonDecode(cfgRaw) as Map<String, dynamic>;
        final pet = cfg['pet'] as String?;
        if (pet == null || !s.isAdopted(pet)) continue;
        need(pet, s.says[pet] ?? Cat.random.name); // same setting as the app
      }

      // 3. Top up queues to [queueSize].
      final out = <String, String>{};
      for (final e in needs.entries) {
        final pet = Pp.reg.byId(e.key);
        if (pet == null) continue;
        for (final cat in e.value) {
          final key = 'queue.${pet.id}.$cat';
          final existing = await WidgetBridge.get(key);
          final list = existing == null ? <Object?>[] : (jsonDecode(existing) as List).toList();
          final mode = catFromName(cat);
          while (list.length < queueSize) {
            list.add(_lineJson(Pp.picker.next(pet, mode, s.nameOf(pet.id, pet.name))));
          }
          out[key] = jsonEncode(list);
        }
      }

      // 4. The state the widget needs to draw.
      out['state'] = jsonEncode({
        'adopted': s.adopted,
        'nicknames': s.nicknames,
        'says': s.says,
        'lastPet': s.lastPet,
        'sound': s.sound,
        'haptics': s.haptics,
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

  /// Saves one widget's settings from the Customise screen.
  Future<void> saveConfig(int widgetId, {required String pet, required bool sound, required bool haptics}) async {
    await WidgetBridge.put({
      'cfg.$widgetId': jsonEncode({'pet': pet, 'sound': sound, 'haptics': haptics}),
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
