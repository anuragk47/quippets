// The app, driving itself through its pages for screenshots on a simulator
// (see tools/duo_ci.sh). Not part of any release:
//   flutter build ios --simulator --debug -t tools/duo/main.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:quippets/main.dart' as app;
import 'package:quippets/ui/kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ignore_for_file: invalid_use_of_visible_for_testing_member

Element? _find(bool Function(Widget w) test) {
  Element? hit;
  void visit(Element e) {
    if (test(e.widget)) hit = e; // the last one is on top
    e.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return hit;
}

int _pointer = 900;
Future<bool> _tap(String what) async {
  final e = _find((w) => (w is Text && w.data == what) || (w is PxIcon && 'icon:${w.name}' == what) || (w is Semantics && w.properties.label == what));
  final box = e?.findRenderObject();
  if (box is! RenderBox || !box.hasSize) {
    _tell('MISSING-${what.replaceAll(RegExp('[^A-Za-z0-9]+'), '-')}');
    return false;
  }
  final at = box.localToGlobal(box.size.center(Offset.zero));
  final p = _pointer++;
  GestureBinding.instance.handlePointerEvent(PointerDownEvent(pointer: p, position: at));
  await Future<void>.delayed(const Duration(milliseconds: 60));
  GestureBinding.instance.handlePointerEvent(PointerUpEvent(pointer: p, position: at));
  await Future<void>.delayed(const Duration(milliseconds: 1500));
  return true;
}

/// Where the script waits for news: a folder on the Mac (simulator apps can
/// write there). What the app prints doesn't reach the script.
final Directory _news = Directory(Platform.environment['DUO_DIR'] ?? Directory.systemTemp.path);
int _n = 0;

void _tell(String name, [String text = '']) {
  final f = File('${_news.path}/.new')..writeAsStringSync(text);
  f.renameSync('${_news.path}/${'${_n++}'.padLeft(2, '0')}-$name.txt');
}

/// Asks the script for a picture, and waits until it has taken it.
Future<void> _shot(String name) async {
  final v = WidgetsBinding.instance.platformDispatcher.views.first;
  final d = v.devicePixelRatio;
  _tell(name, 'window ${v.physicalSize / d} dpr $d, kept clear: left ${v.viewPadding.left / d} top ${v.viewPadding.top / d} right ${v.viewPadding.right / d} bottom ${v.viewPadding.bottom / d}');
  final done = File('${_news.path}/$name.done');
  for (var i = 0; i < 120 && !done.existsSync(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
}

Future<void> _tour() async {
  await Future<void>.delayed(const Duration(seconds: 6));
  await _shot('pet');
  await _tap('4 new');
  await _shot('play');
  await _tap('Secret line-up');
  await _shot('lineup');
  await _tap('Back to Play');
  await _tap('One long walk');
  await _shot('walk');
  await _tap('Back to Play');
  final nav = GestureBinding.instance;
  nav.handlePointerEvent(const PointerDownEvent(pointer: 899, position: Offset(4, 4)));
  nav.handlePointerEvent(const PointerUpEvent(pointer: 899, position: Offset(4, 4)));
  await Future<void>.delayed(const Duration(seconds: 1));
  await _tap('Personality');
  await _shot('personality');
  await _tap('Done');
  await _tap('icon:grid');
  await _shot('all');
  await _tap('icon:gear');
  await _shot('settings');
  _tell('DONE');
}

void main() {
  SharedPreferences.setMockInitialValues({
    'quippets.v1': jsonEncode({
      'adopted': ['cat', 'whale', 'alien'],
      'boops': {'cat': 128, 'whale': 62, 'alien': 39},
      'pickedPets': true,
      'sawGetApp': true,
      'hideHomeOffer': true,
      'lastPet': 'cat',
      'gamesKnown': ['lineup', 'walk', 'seating', 'chewed', 'quiz'],
      'sound': false,
    }),
  });
  app.main();
  _tell('STARTED', 'news goes to ${_news.path}');
  unawaited(_tour());
}
