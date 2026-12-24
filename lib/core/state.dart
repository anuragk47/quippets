import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

String dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// A boop count as shown on the pet's card and widgets: exact up to 9,999, then
/// short (10k, 12.3k, 123k, 1.2M), rounded down so it never runs ahead. Same
/// rules in WidgetRenderer.kt and WideWidgetView.swift.
String shortCount(int n) {
  if (n < 10000) return '$n';
  final (unit, mark) = n < 1000000 ? (1000, 'k') : (1000000, 'M');
  final tenths = n ~/ (unit ~/ 10);
  return tenths >= 1000 || tenths % 10 == 0 ? '${tenths ~/ 10}$mark' : '${tenths ~/ 10}.${tenths % 10}$mark';
}

/// A saved "says" with Quiz added if it has the rest of Brainy (facts, new
/// words, history) but no quiz yet. Quiz is the last kind of line, so it goes
/// at the end and the string stays in the same order the app saves it in.
String withQuiz(String says) {
  final parts = says.split('+');
  if (parts.contains('quiz') || !['fact', 'word', 'day'].every(parts.contains)) return says;
  return '$says+quiz';
}

/// Everything the person owns, saved locally (localStorage on web).
/// Keys follow the App logic board on the design canvas.
class AppState extends ChangeNotifier {
  static const _key = 'quippets.v1';
  static const maxPets = 3;

  final SharedPreferences _prefs;
  Timer? _saveTimer;

  List<String> adopted = [];
  Map<String, String> nicknames = {};
  Map<String, int> boops = {};
  Map<String, int> boopsToday = {};
  String boopsDay = '';
  Map<String, String> says = {}; // pet id -> category name
  String? lastPet;
  // Settings > Sound & feel: sound and haptics in the app and on widgets.
  bool sound = true;
  bool haptics = true;
  bool widgetSound = true;
  bool widgetHaptics = true;
  bool pickedPets = false;
  bool sawGetApp = false;
  // First-run tips on the pet page: set when onboarding step 2 finishes,
  // cleared when the tips are done or skipped. Older saves never get them.
  bool tipsPending = false;
  // "Add to home screen" on pet pages, dismissed with its ×. For every pet,
  // for good; "Add a widget" stays in Settings.
  bool hideHomeOffer = false;
  // Quiz joined Brainy (19 Dec 2026). Pets already on all of Brainy get it
  // once, on the first load after the update; after that it's their choice.
  bool quizAdded = true;

  // Play: each daily game's go, saved with the day it belongs to (see
  // DayGame.toJson). Only the current one is kept: no history, no streaks.
  Map<String, Map<String, dynamic>> games = {};

  /// Games whose how-to has been shown. After that it's behind the ? button.
  Set<String> gamesKnown = {};

  /// Bumped when a game moves on. The Play tile and sheet listen to it, so a
  /// move doesn't rebuild the rest of the app.
  final ValueNotifier<int> gamesTick = ValueNotifier(0);

  // Line memory, shared by everything that picks lines (see LinePicker).
  // seen: a line's fingerprint -> when it was last shown, counted in lines
  // shown ([seenN] goes up by one each time). Lines are found by what they
  // say, not where they sit in a file, so new, moved or deleted lines don't
  // disturb it.
  Map<String, int> seen = {};
  int seenN = 0;
  // Shuffle bags from before 21 Dec 2026, only read so LinePicker can turn
  // them into [seen] once (also when an old backup is loaded). Then emptied.
  Map<String, List<int>> bags = {};
  Map<String, int> lastIdx = {};
  Map<String, int> bagN = {};
  Map<String, String> lastCat = {}; // pet id -> last category shown in Random
  Map<String, String> shownOn = {}; // 'day:pet' -> day shown

  AppState._(this._prefs);

  static Future<AppState> load() async {
    final prefs = await SharedPreferences.getInstance();
    final s = AppState._(prefs);
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        s._fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        // Corrupt or old data: start fresh rather than crash.
      }
    }
    return s;
  }

  void _fromJson(Map<String, dynamic> j) {
    Map<String, T> m<T>(String k) => ((j[k] as Map?) ?? {}).map((a, b) => MapEntry(a as String, b as T));
    adopted = ((j['adopted'] as List?) ?? []).cast<String>();
    nicknames = m<String>('nicknames');
    boops = m<int>('boops');
    boopsToday = m<int>('boopsToday');
    boopsDay = (j['boopsDay'] as String?) ?? '';
    // Sounds stopped being a choice (19 Dec 2026): those pets go back to Random.
    says = m<String>('says')..updateAll((_, v) => v == 'sound' ? 'random' : v);
    quizAdded = (j['quizAdded'] as bool?) ?? false;
    if (!quizAdded) {
      says.updateAll((_, v) => withQuiz(v));
      quizAdded = true;
    }
    lastPet = j['lastPet'] as String?;
    sound = (j['sound'] as bool?) ?? true;
    haptics = (j['haptics'] as bool?) ?? true;
    // Before the grid, one switch covered the app and widgets.
    widgetSound = (j['widgetSound'] as bool?) ?? sound;
    widgetHaptics = (j['widgetHaptics'] as bool?) ?? haptics;
    pickedPets = (j['pickedPets'] as bool?) ?? adopted.isNotEmpty;
    sawGetApp = (j['sawGetApp'] as bool?) ?? false;
    tipsPending = (j['tipsPending'] as bool?) ?? false;
    hideHomeOffer = (j['hideHomeOffer'] as bool?) ?? false;
    seen = m<int>('seen');
    seenN = (j['seenN'] as int?) ?? 0;
    bags = ((j['bags'] as Map?) ?? {}).map((a, b) => MapEntry(a as String, (b as List).cast<int>()));
    lastIdx = m<int>('lastIdx');
    bagN = m<int>('bagN');
    lastCat = m<String>('lastCat');
    shownOn = m<String>('shownOn');
    games = {
      for (final e in ((j['games'] as Map?) ?? {}).entries)
        if (e.value is Map) e.key as String: Map<String, dynamic>.from(e.value as Map),
    };
    gamesKnown = ((j['gamesKnown'] as List?) ?? []).cast<String>().toSet();
  }

  Map<String, dynamic> _toJson() => {
        'adopted': adopted,
        'nicknames': nicknames,
        'boops': boops,
        'boopsToday': boopsToday,
        'boopsDay': boopsDay,
        'says': says,
        'lastPet': lastPet,
        'sound': sound,
        'haptics': haptics,
        'widgetSound': widgetSound,
        'widgetHaptics': widgetHaptics,
        'pickedPets': pickedPets,
        'sawGetApp': sawGetApp,
        'tipsPending': tipsPending,
        'hideHomeOffer': hideHomeOffer,
        'quizAdded': quizAdded,
        'seen': seen,
        'seenN': seenN,
        if (bags.isNotEmpty) ...{'bags': bags, 'lastIdx': lastIdx, 'bagN': bagN},
        'lastCat': lastCat,
        'shownOn': shownOn,
        if (games.isNotEmpty) 'games': games,
        if (gamesKnown.isNotEmpty) 'gamesKnown': gamesKnown.toList(),
      };

  /// Saves soon, batching rapid changes (boops come fast).
  void touch({bool notify = true}) {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), () {
      _prefs.setString(_key, jsonEncode(_toJson()));
    });
    if (notify) notifyListeners();
  }

  /// Forgets adopted pets that were removed from the app.
  void dropMissing(bool Function(String id) exists) {
    final kept = adopted.where(exists).toList();
    if (kept.length == adopted.length) return;
    adopted = kept;
    if (lastPet != null && !exists(lastPet!)) lastPet = adopted.isEmpty ? null : adopted.first;
    if (adopted.isEmpty) pickedPets = false;
    touch(notify: false);
  }

  /// How many different pets have been booped, and how many boops in all.
  int get petsBooped => boops.values.where((n) => n > 0).length;
  int get totalBoops => boops.values.fold(0, (a, b) => a + b);

  // ---------- backup ----------

  static const backupFormat = 'quippets-backup';

  /// Everything needed to bring your pets back on another device or app.
  String exportJson() => const JsonEncoder.withIndent(' ').convert({
        'format': backupFormat,
        'version': 1,
        'exportedAt': DateTime.now().toUtc().toIso8601String(),
        'data': _toJson(),
      });

  /// Replaces everything with a backup. Throws [FormatException] if the file
  /// isn't a Quippets backup; nothing changes in that case.
  void importJson(String text) {
    final Object? root;
    try {
      root = jsonDecode(text);
    } catch (_) {
      throw const FormatException('That file isn\'t a Quippets backup.');
    }
    if (root is! Map || root['format'] != backupFormat || root['data'] is! Map) {
      throw const FormatException('That file isn\'t a Quippets backup.');
    }
    final next = AppState._(_prefs);
    try {
      next._fromJson(Map<String, dynamic>.from(root['data'] as Map));
    } catch (_) {
      throw const FormatException('That backup looks damaged.');
    }
    _fromJson(next._toJson());
    _saveTimer?.cancel();
    _prefs.setString(_key, jsonEncode(_toJson()));
    gamesTick.value++;
    notifyListeners();
  }

  String nameOf(String id, String fallback) => nicknames[id] ?? fallback;
  bool isAdopted(String id) => adopted.contains(id);
  bool get full => adopted.length >= maxPets;

  void _rollDay() {
    final today = dayKey(DateTime.now());
    if (boopsDay != today) {
      boopsDay = today;
      boopsToday = {};
    }
  }

  int todayBoops(String id) {
    _rollDay();
    return boopsToday[id] ?? 0;
  }

  /// Boops made somewhere else (a home-screen widget).
  void addBoops(String id, int n) {
    _rollDay();
    boops[id] = (boops[id] ?? 0) + n;
    boopsToday[id] = (boopsToday[id] ?? 0) + n;
    touch();
    boopTick.value++;
  }

  /// Bumped on every boop. Only boop counters listen to it: notifying the
  /// whole app state on each boop rebuilt every screen mid-animation.
  final ValueNotifier<int> boopTick = ValueNotifier(0);

  void boop(String id) {
    _rollDay();
    boops[id] = (boops[id] ?? 0) + 1;
    boopsToday[id] = (boopsToday[id] ?? 0) + 1;
    touch(notify: false);
    boopTick.value++;
  }

  /// Keeps a daily game's progress. Saved soon after every move.
  void saveGame(String id, Map<String, dynamic> game) {
    games[id] = game;
    touch(notify: false);
    gamesTick.value++;
  }

  bool knowsGame(String id) => gamesKnown.contains(id);
  void learnGame(String id) {
    if (gamesKnown.add(id)) touch(notify: false);
  }

  void finishPick(List<String> ids) {
    adopted = ids.take(maxPets).toList();
    pickedPets = true;
    lastPet = adopted.isEmpty ? null : adopted.first;
    touch();
  }

  /// The end of onboarding (step 2). Only people who just went through
  /// steps 1 and 2 get the first-run tips.
  void finishGetApp() {
    if (!sawGetApp) tipsPending = true;
    sawGetApp = true;
    touch();
  }

  void finishTips() {
    if (!tipsPending) return;
    tipsPending = false;
    touch();
  }

  void dismissHomeOffer() {
    hideHomeOffer = true;
    touch();
  }

  void adopt(String id) {
    if (full || adopted.contains(id)) return;
    adopted = [...adopted, id];
    lastPet = id;
    touch();
  }

  /// The new pet takes the swapped-out pet's slot in the nav.
  void swap(String outId, String inId) {
    final i = adopted.indexOf(outId);
    if (i < 0) return;
    adopted = [...adopted]..[i] = inId;
    lastPet = inId;
    touch();
  }

  void setNick(String id, String nick, String speciesName) {
    final t = nick.trim();
    if (t.isEmpty || t == speciesName) {
      nicknames.remove(id);
    } else {
      nicknames[id] = t;
    }
    touch();
  }

  void setSays(String id, String cat) {
    says[id] = cat;
    touch();
  }

  void setLastPet(String id) {
    lastPet = id;
    touch(notify: false);
  }

  void setSound(bool v) {
    sound = v;
    touch();
  }

  void setHaptics(bool v) {
    haptics = v;
    touch();
  }

  void setWidgetSound(bool v) {
    widgetSound = v;
    touch();
  }

  void setWidgetHaptics(bool v) {
    widgetHaptics = v;
    touch();
  }

  Future<void> reset() async {
    await _prefs.remove(_key);
    adopted = [];
    nicknames = {};
    boops = {};
    boopsToday = {};
    says = {};
    lastPet = null;
    pickedPets = false;
    sawGetApp = false;
    tipsPending = false;
    hideHomeOffer = false;
    quizAdded = true;
    seen = {};
    seenN = 0;
    bags = {};
    lastIdx = {};
    bagN = {};
    lastCat = {};
    shownOn = {};
    games = {};
    gamesKnown = {};
    gamesTick.value++;
    notifyListeners();
  }
}
