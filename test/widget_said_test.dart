import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quippets/core/app.dart';
import 'package:quippets/core/lines.dart';
import 'package:quippets/core/registry.dart';
import 'package:quippets/core/state.dart';
import 'package:quippets/core/widget_sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What a pet last said in the app carries over to its widgets, once.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final store = <String, String>{};
  var refreshes = 0;
  Completer<void>? hold;
  var onHome = <Map<String, Object?>>[];

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('quippets/widget'), (call) async {
      switch (call.method) {
        case 'put':
          await hold?.future;
          (call.arguments as Map).cast<String, String>().forEach((k, v) => v.isEmpty ? store.remove(k) : store[k] = v);
        case 'get':
          return store[call.arguments];
        case 'widgets':
          return onHome;
        case 'refresh':
          refreshes++;
      }
      return null;
    });
    Pp.reg = await PetRegistry.load();
    Pp.lib = await LineLibrary.load();
    Pp.state = await AppState.load();
    Pp.picker = LinePicker(Pp.lib, Pp.state, petById: Pp.reg.byId);
    Pp.state
      ..adopted = ['cat', 'whale']
      ..lastPet = 'cat';
  });

  const pun = Line('pun', Color(0xFFFFCF4A), 'Hi', cat: Cat.pun);
  const riddle = Line('riddle', Color(0xFFC9A9FF), 'What has keys?', cat: Cat.riddle, answer: 'A piano.');
  String? text(String key) => store[key] == null ? null : (jsonDecode(store[key]!) as Map)['text'] as String;

  test('Android: goes to every widget with that pet, once, in one redraw', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    onHome = [
      {'id': 7, 'pet': 'cat'},
      {'id': 8, 'pet': 'whale'},
      {'id': 9, 'pet': 'cat'},
    ];
    await WidgetSync.i.sync();

    // Nothing new: nothing redrawn.
    refreshes = 0;
    await WidgetSync.i.sync();
    expect(refreshes, 0);

    // Booping: nothing is sent until the sync, then one redraw covers the
    // boop count and the line.
    for (var i = 0; i < 5; i++) {
      Pp.state.addBoops('cat', 1);
      WidgetSync.i.said('cat', i == 4 ? riddle : pun);
    }
    expect(store['line.7'], isNull);
    await WidgetSync.i.sync();
    expect(refreshes, 1);
    expect(text('line.7'), 'What has keys?');
    expect(text('line.9'), 'What has keys?');
    expect((jsonDecode(store['line.7']!) as Map)['tag'], 'riddle · tap to answer');
    expect(store['answer.7'], 'A piano.');
    expect(store['line.8'], isNull);

    // Then the widget says something else: the app doesn't put the old line back.
    store['line.7'] = jsonEncode({'tag': 'pun', 'dot': '#FFFFFF', 'text': 'New'});
    await WidgetSync.i.sync();
    expect(text('line.7'), 'New');

    // A plain line clears a riddle's waiting answer.
    WidgetSync.i.said('cat', pun);
    await WidgetSync.i.sync();
    expect(text('line.7'), 'Hi');
    expect(store['answer.7'], isNull);
  });

  test('iOS keeps lines per pet, and a line said mid-sync still goes out', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    onHome = [
      {'id': 0, 'pet': 'whale'},
    ];
    WidgetSync.i.said('whale', pun);
    hold = Completer();
    final first = WidgetSync.i.sync();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    WidgetSync.i.said('whale', riddle);
    await WidgetSync.i.sync(); // leaving the app while the first one runs
    hold!.complete();
    hold = null;
    await first;
    expect(text('line.whale'), 'What has keys?');
    expect(store['answer.whale'], 'A piano.');
  });

  test('a quiz goes over as a riddle', () {
    const quiz = Line('quiz', Color(0xFF4FD1C5), 'Capital of Norway?', cat: Cat.quiz, options: ['Bergen', 'Oslo'], correct: 1);
    final e = WidgetSync.saidEntries('cat', quiz);
    expect((jsonDecode(e['line.cat']!) as Map)['text'], 'Capital of Norway?\nA) Bergen · B) Oslo');
    expect(e['answer.cat'], 'B) Oslo');
  });
}
