import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quippets/core/app.dart';
import 'package:quippets/core/lines.dart';
import 'package:quippets/core/registry.dart';
import 'package:quippets/core/sfx.dart';
import 'package:quippets/core/state.dart';
import 'package:quippets/core/tokens.dart';
import 'package:quippets/games/day.dart';
import 'package:quippets/games/packs.dart';
import 'package:quippets/games/rules.dart';
import 'package:quippets/games/ui/confetti.dart';
import 'package:quippets/games/ui/game_kit.dart';
import 'package:quippets/games/ui/game_share.dart';
import 'package:quippets/games/ui/lineup_screen.dart';
import 'package:quippets/games/ui/quiz_screen.dart';
import 'package:quippets/games/ui/seating_screen.dart';
import 'package:quippets/games/ui/walk_screen.dart';
import 'package:quippets/ui/shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Plays every game on every device. Anything that overflows fails. With
/// SHARE_SHOTS=<dir> each step is saved there as a picture.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final out = Platform.environment['SHARE_SHOTS'];
  const ios = TargetPlatform.iOS, android = TargetPlatform.android;
  const devices = <String, (Size, EdgeInsets, TargetPlatform)>{
    'iphone': (Size(402, 874), EdgeInsets.only(top: 59, bottom: 34), ios),
    'iphone-se': (Size(375, 667), EdgeInsets.only(top: 20), ios),
    'iphone-landscape': (Size(874, 402), EdgeInsets.only(left: 59, right: 59, bottom: 21), ios),
    // The strip with the camera, time and status is a right safe area.
    'duo-closed': (Size(466, 678), EdgeInsets.only(top: 20, right: 84, bottom: 20), ios),
    'duo-open': (Size(951, 669), EdgeInsets.only(top: 20, right: 84, bottom: 20), ios),
    'duo-upright': (Size(669, 951), EdgeInsets.only(top: 32, bottom: 20), ios),
    'android': (Size(412, 915), EdgeInsets.only(top: 36, bottom: 24), android),
    'android-360': (Size(360, 780), EdgeInsets.only(top: 28, bottom: 24), android),
    'android-small-buttons': (Size(360, 640), EdgeInsets.only(top: 24, bottom: 48), android),
    'ipad': (Size(1210, 834), EdgeInsets.only(top: 24, bottom: 20), ios),
    'ipad-portrait': (Size(834, 1210), EdgeInsets.only(top: 24, bottom: 20), ios),
    'desktop': (Size(1440, 900), EdgeInsets.zero, android),
  };

  late Packs packs;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    for (final (family, file) in [
      ('Pixelify', 'PixelifySans'),
      ('QuippetsDigits', 'QuippetsDigits-Regular'),
      ('QuippetsDigitsBold', 'QuippetsDigits-Bold'),
      ('QuippetsLetters', 'QuippetsLetters-Regular'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load('assets/fonts/$file.ttf'))).load();
    }
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('quippets/widget'), (call) async => call.method == 'widgets' ? <Object?>[] : null);
    Sfx.i
      ..enabled = false
      ..haptics = false;
    GameDay.clock = () => DateTime(2026, 12, 24, 12);
    Today.i.check();
    Pp.reg = await PetRegistry.load();
    Pp.lib = await LineLibrary.load();
    Pp.state = await AppState.load();
    Pp.picker = LinePicker(Pp.lib, Pp.state, petById: Pp.reg.byId);
    packs = await Packs.load();
  });

  final shotKey = GlobalKey();
  Future<void> settle(WidgetTester tester, [int frames = 12]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Finder labelled(Pattern p) => find.bySemanticsLabel(p);

  Future<void> save(WidgetTester tester, String name) async {
    if (out == null) return;
    await tester.runAsync(() async {
      final img = await (shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      Directory(out).createSync(recursive: true);
      File('$out/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
  }

  Future<void> show(WidgetTester tester, Size size, EdgeInsets pad, {Widget page = const Shell(), Set<String>? known, String pet = 'cat'}) async {
    Pp.state
      ..adopted = [pet, 'whale', 'alien']
      ..pickedPets = true
      ..sawGetApp = true
      ..tipsPending = false
      ..hideHomeOffer = true
      ..boops = {'cat': 128, 'whale': 62, 'alien': 39}
      ..games = {}
      ..gamesKnown = known ?? {'lineup', 'walk', 'seating', 'chewed', 'quiz'}
      ..lastPet = pet;
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..padding = FakeViewPadding(left: pad.left, top: pad.top, right: pad.right, bottom: pad.bottom)
      ..viewPadding = FakeViewPadding(left: pad.left, top: pad.top, right: pad.right, bottom: pad.bottom);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepaintBoundary(
      key: shotKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(brightness: Brightness.dark).copyWith(scaffoldBackgroundColor: C.bg, splashFactory: NoSplash.splashFactory),
        home: page,
      ),
    ));
    await settle(tester);
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
    debugDefaultTargetPlatformOverride = null;
  }

  Future<void> pick(WidgetTester tester, String game) async {
    await tester.ensureVisible(find.text(game));
    await settle(tester, 4);
    await tester.tap(find.text(game));
    await settle(tester);
  }

  /// Taps something by what a screen reader calls it.
  Future<void> tapOn(WidgetTester tester, Pattern label) async {
    await tester.tapAt(tester.getCenter(labelled(label).first));
    await tester.pump(const Duration(milliseconds: 60));
  }

  Future<void> back(WidgetTester tester) async {
    await tapOn(tester, 'Back to Play');
    await settle(tester);
    expect(find.text('New games at midnight'), findsOneWidget);
  }

  devices.forEach((name, d) {
    final (size, pad, platform) = d;
    testWidgets('$name: a whole day of games', (tester) async {
      final semantics = tester.ensureSemantics();
      debugDefaultTargetPlatformOverride = platform;
      Future<void> shot(String what) => save(tester, 'games-$name-$what');
      await show(tester, size, pad);
      expect(find.text('4 new'), findsOneWidget);
      await shot('0-new');
      await tester.tap(find.text('4 new'));
      await settle(tester);
      expect(find.text('New today'), findsNWidgets(4));
      await shot('0-sheet');

      // Chewed word: one burp, then the word.
      await pick(tester, 'Chewed word');
      final word = packs.chewedOn(1);
      await tapOn(tester, 'Z');
      await tapOn(tester, word.eaten[0].toUpperCase());
      await settle(tester);
      await shot('chewed-play');
      for (final c in word.eaten.split('').skip(1)) {
        await tapOn(tester, c.toUpperCase());
      }
      for (var i = 0; i < 14; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(find.byType(Confetti), findsOneWidget);
      await shot('chewed-confetti');
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(find.byType(Confetti), findsNothing); // it clears itself
      expect(find.text('Word rescued!'), findsOneWidget);
      await shot('chewed-won');
      await back(tester);
      expect(find.text('1 of 4 solved'), findsOneWidget);

      // Secret line-up: a wrong guess, half of another, then the answer.
      await pick(tester, 'Secret line-up');
      final line = packs.lineupOn(1);
      Future<void> guess(List<String> pets) async {
        for (final p in pets) {
          await tapOn(tester, RegExp('^${kindOf(p)}(, (hiding|right|not).*)?\$'));
        }
        await tester.tap(find.text('Guess'));
        await settle(tester, 26);
      }

      final h = line.hidden, others = line.pets.where((p) => !h.contains(p)).toList();
      await guess([h[0], h[2], others[0], h[1]]);
      expect(find.textContaining('1 in the right spot, 2 in a different one.'), findsOneWidget);
      await tapOn(tester, RegExp('^${kindOf(others[1])}\$'));
      await settle(tester);
      await shot('lineup-play');
      await back(tester);
      expect(find.text('Continue'), findsOneWidget);
      await shot('1-part');
      await pick(tester, 'Secret line-up'); // picks up where it was
      await tapOn(tester, 'Remove the last pet');
      await guess(h);
      expect(find.text('Solved in 2 tries'), findsOneWidget);
      await shot('lineup-won');
      await back(tester);

      // Seating plan: a full bus in the wrong seats, then the right ones.
      await pick(tester, 'Seating plan');
      final seats = packs.seatingOn(1).seats;
      Future<void> seat(String pet, int k) async {
        await tapOn(tester, RegExp('^${kindOf(pet)} wants'));
        final names = ['Front window seat, behind', 'Front middle seat', 'Front window seat, by', 'Back window seat', 'Back middle seat', 'Back window seat'];
        final at = labelled(RegExp('^${names[k]}'));
        await tester.tapAt(tester.getCenter(k == 5 ? at.last : at.first));
        await tester.pump(const Duration(milliseconds: 60));
      }

      await seat(seats[1], 0);
      await seat(seats[0], 1);
      await shot('seating-play');
      for (var k = 2; k < 6; k++) {
        await seat(seats[k], k);
      }
      await tester.tap(find.text('All aboard!'));
      await settle(tester);
      expect(find.text('Move someone'), findsOneWidget);
      await shot('seating-cross');
      // Drag them the right way round: they swap.
      final from = tester.getCenter(labelled(RegExp('^Front middle seat'))), to = tester.getCenter(labelled(RegExp('^Front window seat, behind')));
      final g = await tester.startGesture(from);
      for (var i = 1; i <= 6; i++) {
        await g.moveTo(Offset.lerp(from, to, i / 6)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await shot('seating-drag');
      await g.up();
      await settle(tester);
      await tester.tap(find.text('All aboard!'));
      await settle(tester);
      expect(find.text('Everyone’s happy!'), findsOneWidget);
      await shot('seating-won');
      await back(tester);

      // One long walk: drag half way, sniff, drag home.
      await pick(tester, 'One long walk');
      final route = packs.walkOn(1).route;
      Offset at(int t) => tester.getCenter(labelled(RegExp('^Row ${WalkGame.row(t) + 1}, column ${WalkGame.col(t) + 1}:')));
      Future<void> walk(int a, int b) async {
        final g = await tester.startGesture(at(route[a]));
        for (var i = a + 1; i <= b; i++) {
          await g.moveTo(at(route[i]));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await g.up();
        await settle(tester, 4);
      }

      await walk(0, 15);
      await tester.tap(find.textContaining('Sniff'));
      await settle(tester);
      expect(find.text('Sniff · 2 left'), findsOneWidget);
      await shot('walk-play');
      await walk(15, 35);
      await settle(tester);
      expect(find.text('Every treat eaten!'), findsOneWidget);
      await shot('walk-won');
      await back(tester);
      expect(find.text('All solved for today'), findsOneWidget);
      await shot('2-done');

      // The quiz never runs out.
      await pick(tester, 'Quiz');
      await shot('quiz-ask');
      await tester.tap(find.text('I don’t know'));
      await settle(tester);
      expect(find.text('Now you know'), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('Next question'));
        await settle(tester);
        final o = tester.widgetList<TapTile>(find.byType(TapTile)).toList();
        expect(o.length, 3);
        await tapOn(tester, o[i].label);
        await settle(tester);
      }
      await shot('quiz-answered');
      await back(tester);

      // Closing the sheet: the tile points at the quiz.
      await tester.tapAt(const Offset(4, 4));
      await settle(tester);
      expect(find.text('Quiz time'), findsOneWidget);
      await shot('3-tile-done');
      semantics.dispose();
      await leave(tester);
    });

    testWidgets('$name: how to play and sharing', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      await show(tester, size, pad, known: {});
      await tester.tap(find.text('4 new'));
      await settle(tester);
      for (final (game, title, go) in [
        ('Secret line-up', 'Who’s behind the curtain?', 'Let’s play'),
        ('One long walk', 'One walk, every treat', 'Let’s walk'),
        ('Seating plan', 'Who sits where?', 'Let’s go'),
        ('Chewed word', 'I was hungry', 'Let’s play'),
        ('Quiz', 'Quiz time', 'Got it'),
      ]) {
        await pick(tester, game);
        expect(find.text(title), findsWidgets);
        if (name == 'iphone' || name == 'desktop') await save(tester, 'games-$name-help-${game.split(' ').first.toLowerCase()}');
        await tester.ensureVisible(find.text(go));
        await settle(tester, 4);
        await tester.tap(find.text(go));
        await settle(tester);
        await tester.tap(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Back to Play'));
        await settle(tester);
      }
      await leave(tester);
    });
  });

  for (final (n, size) in [('se', const Size(375, 667)), ('360', const Size(360, 780))]) {
    testWidgets('large text on a small phone: $n', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await show(tester, size, const EdgeInsets.only(top: 24, bottom: 24));
      await save(tester, 'games-large-$n-card');
      await tester.tap(find.text('4 new'));
      await settle(tester);
      await save(tester, 'games-large-$n-sheet');
      for (final game in ['Secret line-up', 'One long walk', 'Seating plan', 'Chewed word', 'Quiz']) {
        await pick(tester, game);
        await save(tester, 'games-large-$n-${game.split(' ').first.toLowerCase()}');
        await tester.tap(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'How to play'));
        await settle(tester);
        await save(tester, 'games-large-$n-${game.split(' ').first.toLowerCase()}-help');
        await tester.tapAt(const Offset(4, 4));
        await settle(tester);
        await tester.tap(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Back to Play'));
        await settle(tester);
      }
      await leave(tester);
    });
  }

  testWidgets('keyboards: letters, arrows and quiz answers', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await show(tester, const Size(1440, 900), EdgeInsets.zero);
    await tester.tap(find.text('4 new'));
    await settle(tester);
    await pick(tester, 'Chewed word');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(find.text('4 burps left'), findsOneWidget); // Ctrl+Z isn't a guess
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit4);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyL); // already showing
    await tester.pump();
    expect(find.text('3 burps left'), findsOneWidget);
    for (final k in [LogicalKeyboardKey.keyA, LogicalKeyboardKey.keyE, LogicalKeyboardKey.keyF]) {
      await tester.sendKeyEvent(k);
    }
    await settle(tester);
    expect(find.text('Word rescued!'), findsOneWidget);
    await tester.tap(find.text('More games'));
    await settle(tester);

    await pick(tester, 'One long walk');
    final r = packs.walkOn(1).route;
    for (var i = 1; i < 10; i++) {
      await tester.sendKeyEvent(switch (r[i] - r[i - 1]) { 1 => LogicalKeyboardKey.arrowRight, -1 => LogicalKeyboardKey.arrowLeft, 6 => LogicalKeyboardKey.arrowDown, _ => LogicalKeyboardKey.arrowUp });
    }
    await tester.pump();
    expect(Pp.state.games['walk']!['note'], '9 of 34 treats eaten');
    await tester.tap(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Back to Play'));
    await settle(tester);

    await pick(tester, 'Quiz');
    final seen = Pp.state.seenN;
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await settle(tester);
    expect(find.text('Next question'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect(find.text('I don’t know'), findsOneWidget);
    expect(Pp.state.seenN, seen + 1); // one question on, not two
    await leave(tester);
  });

  testWidgets('a line-up lost, all five habitats, the longest question', (tester) async {
    final line = packs.lineupOn(1), h = line.hidden;
    const pad = EdgeInsets.only(top: 59, bottom: 34);
    await show(tester, const Size(402, 874), pad);
    Pp.state.games = {
      'lineup': {'day': 1, 'moves': {'past': [for (var i = 0; i < 5; i++) [h[1], h[0], h[3], h[2]]], 'now': [null, null, null, null]}},
      'walk': {'day': 1, 'moves': {'path': packs.walkOn(1).route.take(20).toList(), 'sniffs': 0, 'scent': []}},
    };
    await tester.pumpWidget(RepaintBoundary(key: shotKey, child: MaterialApp(debugShowCheckedModeBanner: false, home: LineupScreen(host: Pp.reg.byId('cat')!))));
    await settle(tester, 20);
    expect(find.text('They got away this time'), findsOneWidget);
    await save(tester, 'games-lineup-lost');
    for (final p in ['whale', 'alien', 'bee', 'polar-bear']) {
      final pet = Pp.reg.byId(p) ?? Pp.reg.byId('bird')!;
      await tester.pumpWidget(RepaintBoundary(key: shotKey, child: MaterialApp(debugShowCheckedModeBanner: false, home: WalkScreen(key: ValueKey(p), host: pet))));
      await settle(tester);
      await save(tester, 'games-walk-$p');
      await tester.pumpWidget(RepaintBoundary(key: shotKey, child: MaterialApp(debugShowCheckedModeBanner: false, home: QuizScreen(key: ValueKey(p), host: pet))));
      await settle(tester);
      await save(tester, 'games-quiz-$p');
    }
    await tester.pumpWidget(RepaintBoundary(key: shotKey, child: MaterialApp(debugShowCheckedModeBanner: false, home: SeatingScreen(host: Pp.reg.byId('dog')!))));
    await settle(tester);
    await leave(tester);
  });

  testWidgets('shared pictures', (tester) async {
    final cat = Pp.reg.byId('cat')!;
    await show(tester, const Size(402, 874), const EdgeInsets.only(top: 59, bottom: 34));
    await tester.tap(find.text('4 new'));
    await settle(tester);
    await pick(tester, 'Chewed word');
    for (final c in ['a', 'e', 'q', 'f']) {
      await tester.tap(find.text(c.toUpperCase()).last);
      await tester.pump();
    }
    await settle(tester);
    await tester.tap(find.text('Share'));
    await settle(tester);
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200))); // drawing, then decoding
      await tester.pump();
    }
    expect(find.text('Share picture'), findsOneWidget);
    await save(tester, 'games-share-sheet');
    await tester.tap(find.text('Not now'));
    await settle(tester);

    // Each game's own picture.
    final route = packs.walkOn(1).route, line = packs.lineupOn(1), h = line.hidden, seats = packs.seatingOn(1).seats;
    Pp.state.games = {
      'lineup': {'day': 1, 'moves': {'past': [[h[1], h[0], line.pets.firstWhere((p) => !h.contains(p)), h[3]], h], 'now': [null, null, null, null]}},
      'walk': {'day': 1, 'moves': {'path': route, 'sniffs': 1, 'scent': []}},
      'seating': {'day': 1, 'moves': {'where': {for (var i = 0; i < 6; i++) seats[i]: i}, 'belts': [], 'tries': 2, 'checked': true}},
    };
    for (final (n, page) in [('lineup', LineupScreen(host: cat)), ('walk', WalkScreen(host: cat)), ('seating', SeatingScreen(host: cat))]) {
      await tester.pumpWidget(RepaintBoundary(key: shotKey, child: MaterialApp(key: ValueKey(n), home: page)));
      await settle(tester);
      final s = tester.state(find.byWidget(page)) as dynamic;
      await tester.runAsync(() async {
        final png = await renderGameCard(title: s.title as String, day: '24 Dec', score: s.game.score as String, pet: cat, name: 'Mochi', mood: 'love', picture: s.picture as GamePicture);
        if (out != null) File('$out/games-share-$n.png').writeAsBytesSync(png);
        expect(png.length, greaterThan(1000));
      });
    }
    await leave(tester);
  });
}
