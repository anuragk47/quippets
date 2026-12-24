import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'lines.dart';

/// Talks to the native home-screen widget (Android and iOS) over one channel.
///
/// Data contract, all strings in the app's "quippets_widget" preferences:
/// - `state`: JSON of adopted pets, nicknames, what each pet says, last pet,
///   widgetSound and widgetHaptics (written by the app).
/// - `queue.<petId>.<category>`: JSON list of upcoming lines (written by the
///   app, popped by the widget). Each line is {tag, dot, text, answer?, id?};
///   id is the line's fingerprint (see lineId in lines.dart).
/// - `boopTotals`: {pet: boops counted by the app}; a widget adds its own
///   untaken `boops.<pet>` and shows the total.
/// - `lastActive`: {pet: epoch ms the app last saw it booped}; widgets also
///   keep their own `lastTap.<pet>` and get bored or doze off without either.
/// - Queued lines also carry `face` and `wear`, the pose the pet reacts with
///   (pictures drawn by the app: lib/core/widget_art.dart).
/// - `seen`: fingerprints of queued lines the widget showed, space-separated
///   (written by the widget, taken and reset by the app: they count as seen).
/// - `cfg.<widgetId>`: JSON {pet} for one widget (who lives there; Android.
///   On iOS each widget's pet comes from its own configuration).
/// - `line.<owner>` and `answer.<owner>`: the line on show and a riddle's
///   waiting answer (owner: widget id on Android, pet id on iOS). Written by
///   the widget on a tap, and by the app when the pet spoke there last.
/// - `boops.<petId>`: boops made on widgets, merged into the app and reset.
class WidgetBridge {
  static const _ch = MethodChannel('quippets/widget');

  /// Home-screen widgets exist in the Android and iOS apps.
  static bool get supported =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  /// iOS: apps can't add widgets or make widgets play sounds or buzz, so the
  /// app shows how to add one and has no Widgets column in Settings.
  static bool get isIOS => supported && defaultTargetPlatform == TargetPlatform.iOS;

  /// Bumped whenever widgets may have changed (added, removed, configured),
  /// so screens that show "Add to home screen" can rebuild.
  static final ValueNotifier<int> changes = ValueNotifier(0);

  /// Links opened from a widget (quippets://pet/<id>, quippets://customise/<widgetId>,
  /// quippets://home).
  static final ValueNotifier<Uri?> link = ValueNotifier(null);

  /// The line a widget was showing when it opened the app (pet id, line), so
  /// the pet page can carry on saying it (and share it).
  static final ValueNotifier<(String, Line)?> openedLine = ValueNotifier(null);

  /// The phone's quiet modes (Android; iOS mutes with the silent switch): sound is off on Vibrate, Silent and
  /// Do Not Disturb; haptics are off on Silent and with touch feedback off.
  static final ValueNotifier<({bool sound, bool haptics})> phoneQuiet =
      ValueNotifier((sound: true, haptics: true));

  static void _setQuiet(Object? raw) {
    if (raw is! Map) return;
    phoneQuiet.value = (sound: raw['sound'] != false, haptics: raw['haptics'] != false);
  }

  static bool _listening = false;

  static Future<void> init() async {
    if (!supported || _listening) return;
    _listening = true;
    _ch.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'link':
          final s = call.arguments as String?;
          if (s != null) link.value = Uri.tryParse(s);
          break;
        case 'widgetsChanged':
          changes.value++;
          break;
        case 'phoneQuiet':
          _setQuiet(call.arguments);
          break;
      }
      return null;
    });
    _setQuiet(await _safe(() => _ch.invokeMethod<Object?>('phoneQuiet')));
    final first = await _safe(() => _ch.invokeMethod<String>('initialLink'));
    if (first != null) link.value = Uri.tryParse(first);
  }

  static Future<T?> _safe<T>(Future<T?> Function() f) async {
    try {
      return await f();
    } catch (_) {
      return null;
    }
  }

  static Future<void> put(Map<String, String> values) async {
    if (!supported) return;
    await _safe(() => _ch.invokeMethod<void>('put', values));
  }

  static Future<String?> get(String key) async {
    if (!supported) return null;
    return _safe(() => _ch.invokeMethod<String>('get', key));
  }

  /// Redraw every widget with the latest data.
  static Future<void> refresh() async {
    if (!supported) return;
    await _safe(() => _ch.invokeMethod<void>('refresh'));
  }

  static Future<bool> pinSupported() async {
    if (!supported) return false;
    return (await _safe(() => _ch.invokeMethod<bool>('pinSupported'))) ?? false;
  }

  /// Asks the launcher to add a Wide widget showing [petId].
  static Future<bool> requestPin(String petId) async {
    if (!supported) return false;
    return (await _safe(() => _ch.invokeMethod<bool>('requestPin', petId))) ?? false;
  }

  /// The widgets on the home screen and the pet each one shows.
  static Future<List<({int id, String? pet})>> widgets() async {
    if (!supported) return const [];
    final raw = await _safe(() => _ch.invokeMethod<List<Object?>>('widgets')) ?? const [];
    return raw.whereType<Map>().map((m) => (id: (m['id'] as num).toInt(), pet: m['pet'] as String?)).toList();
  }

  /// Boops made on widgets since the last call (and resets them).
  static Future<Map<String, int>> takeBoops() async {
    if (!supported) return const {};
    final raw = await _safe(() => _ch.invokeMethod<Map<Object?, Object?>>('takeBoops')) ?? const {};
    return raw.map((k, v) => MapEntry(k as String, (v as num).toInt()));
  }

  /// Where widgets look for the app-drawn pet pictures (WidgetArt):
  /// Android: the app's files; iOS: the App Group container.
  static Future<String?> artDir() async {
    if (!supported) return null;
    return _safe(() => _ch.invokeMethod<String>('artDir'));
  }

  /// Fingerprints of queued lines that widgets showed since the last call
  /// (and resets them), so they count as seen.
  static Future<List<String>> takeSeen() async {
    if (!supported) return const [];
    final raw = await _safe(() => _ch.invokeMethod<List<Object?>>('takeSeen')) ?? const [];
    return raw.whereType<String>().toList();
  }

  /// Opens the system "save file" screen for a backup.
  static Future<bool> saveFile(String name, String text) async {
    return (await _ch.invokeMethod<bool>('saveFile', {'name': name, 'text': text})) ?? false;
  }

  /// Opens the system file picker; returns the file's text or null.
  static Future<String?> openFile() => _ch.invokeMethod<String>('openFile');
}
