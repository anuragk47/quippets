import 'dart:math';
import 'dart:ui' show SemanticsAction;

import 'package:flutter/foundation.dart';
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
import 'package:quippets/games/ui/game_kit.dart' show MoodSprite;
import 'package:quippets/games/ui/seating_screen.dart';
import 'package:quippets/stage/pet_stage.dart';
import 'package:quippets/ui/all_screen.dart';
import 'package:quippets/ui/kit.dart';
import 'package:quippets/ui/pet_screen.dart';
import 'package:quippets/ui/settings_screen.dart';
import 'package:quippets/ui/shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the 25 Dec 2026 QA round found, so it doesn't come back.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Packs packs;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    for (final (family, file) in [('Pixelify', 'PixelifySans'), ('QuippetsDigits', 'QuippetsDigits-Regular'), ('QuippetsDigitsBold', 'QuippetsDigits-Bold')]) {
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

  Future<void> settle(WidgetTester tester, [int frames = 12]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> show(WidgetTester tester, Widget page, [Size size = const Size(412, 915)]) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: Brightness.dark).copyWith(scaffoldBackgroundColor: C.bg, splashFactory: NoSplash.splashFactory),
      home: page,
    ));
    await settle(tester);
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  }

  void pets(List<String> ids) => Pp.state
    ..adopted = ids
    ..nicknames = {}
    ..pickedPets = true
    ..sawGetApp = true
    ..tipsPending = false
    ..hideHomeOffer = true
    ..lastPet = ids.first;

  Finder icon(String name) => find.byWidgetPredicate((w) => w is PxIcon && w.name == name);

  testWidgets('Back closes a viewed pet, then goes to your pet, then leaves', (tester) async {
    pets(['cat', 'whale']);
    var left = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.pop') left++;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await settle(tester);
    }

    await show(tester, const Shell());
    await tester.tap(icon('grid'));
    await settle(tester);
    final other = tester.widgetList<PetCard>(find.byType(PetCard)).firstWhere((c) => !c.mine).pet;
    await tester.tap(find.text(other.name).first);
    await settle(tester);
    expect(find.text('Not adopted yet'), findsOneWidget);

    await back();
    expect(find.text('Not adopted yet'), findsNothing);
    expect(find.byType(AllScreen), findsOneWidget);
    await back();
    expect(find.byType(AllScreen), findsNothing);
    expect(find.byType(PetScreen), findsOneWidget);
    expect(left, 0);

    await tester.tap(icon('gear'));
    await settle(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
    await back();
    expect(find.byType(PetScreen), findsOneWidget);
    expect(left, 0);
    await back();
    expect(left, 1);
    await leave(tester);
  });

  testWidgets('screen readers skip the list behind a viewed pet', (tester) async {
    final semantics = tester.ensureSemantics();
    pets(['cat']);
    await show(tester, const Shell());
    await tester.tap(icon('grid'));
    await settle(tester);
    expect(find.semantics.byLabel(RegExp('not adopted')), findsWidgets);
    final other = tester.widgetList<PetCard>(find.byType(PetCard)).firstWhere((c) => !c.mine).pet;
    await tester.tap(find.text(other.name).first);
    await settle(tester);
    expect(find.semantics.byLabel(RegExp('not adopted')), findsNothing);
    await leave(tester);
    semantics.dispose();
  });

  for (final (name, size) in [('phone', const Size(412, 915)), ('desktop', const Size(1280, 800))]) {
    testWidgets('$name: a pop-up\'s title and button are read on their own', (tester) async {
      final semantics = tester.ensureSemantics();
      await show(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => showPxSheet<void>(context, title: 'The title', body: (_) => const Text('The body'), footer: (ctx) => PrimaryButton('Done', onTap: () => Navigator.of(ctx).pop())),
                child: const Text('open'),
              ),
            ),
          ),
        ),
        size,
      );
      await tester.tap(find.text('open'));
      await settle(tester);
      expect(tester.getSemantics(find.text('The title')).label, 'The title');
      final done = tester.getSemantics(find.text('Done'));
      expect(done.label, 'Done');
      expect(done.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      await leave(tester);
      semantics.dispose();
    });
  }

  testWidgets('the nickname box: no error for a long name, and empty goes back to it', (tester) async {
    pets(['gingerbread-man']);
    await show(tester, const Shell());
    await tester.tap(icon('pencil'));
    await settle(tester);
    TextField box() => tester.widget<TextField>(find.byType(TextField));
    expect(box().controller!.text, isEmpty);
    expect(box().decoration!.errorText, isNull);
    await tester.enterText(find.byType(TextField), 'Crumbs');
    await settle(tester);
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(Pp.state.nicknames['gingerbread-man'], 'Crumbs');

    await tester.tap(icon('pencil'));
    await settle(tester);
    expect(box().controller!.text, 'Crumbs');
    await tester.enterText(find.byType(TextField), '');
    await settle(tester);
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(Pp.state.nicknames, isEmpty);
    await leave(tester);
  });

  group('the stage', () {
    final said = <Line>[];
    const riddle = Line('riddle', Color(0xFFC9A9FF), 'What has keys?', cat: Cat.riddle, answer: 'A piano.');
    const pun = Line('pun', Color(0xFFFFCF4A), 'Hi', cat: Cat.pun);
    late List<Line> next;

    Future<void> stage(WidgetTester tester) async {
      said.clear();
      await show(
        tester,
        Scaffold(
          body: Center(
            child: SizedBox(
              width: 390,
              height: 640,
              child: PetStage(
                pet: Pp.reg.byId('cat')!,
                displayName: 'Cat',
                nextLine: () => next.length > 1 ? next.removeAt(0) : next.first,
                cheesyLine: () => pun,
                onBoop: () {},
                onSaid: said.add,
              ),
            ),
          ),
        ),
      );
    }

    Offset pet(WidgetTester tester) => tester.getCenter(find.byType(PetStage)) + const Offset(0, 200);

    testWidgets('a riddle\'s answer comes on the next boop', (tester) async {
      next = [riddle, pun];
      await stage(tester);
      await tester.tapAt(pet(tester));
      await settle(tester);
      await tester.tapAt(pet(tester));
      await settle(tester);
      expect([for (final l in said) l.text], ['What has keys?', 'A piano.']);
      await leave(tester);
    });

    testWidgets('but not once the pet has said something else', (tester) async {
      next = [riddle, pun];
      await stage(tester);
      await tester.tapAt(pet(tester));
      await settle(tester);
      final hold = await tester.startGesture(pet(tester));
      await settle(tester, 30);
      await hold.up();
      await settle(tester);
      expect(said.last.text, 'Hi');
      await tester.tapAt(pet(tester));
      await settle(tester);
      expect([for (final l in said) l.tag], isNot(contains('answer')));
      await leave(tester);
    });

    testWidgets('Enter boops, however it arrives', (tester) async {
      next = [pun];
      await stage(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await settle(tester);
      final at = primaryFocus!.context!;
      Actions.invoke(at, const ActivateIntent());
      await settle(tester);
      expect(said.length, 1);
      Actions.invoke(at, const ButtonActivateIntent()); // Enter on the web
      await settle(tester);
      expect(said.length, 2);
      await leave(tester);
    });

    testWidgets('keyboard focus doesn\'t shrink the drawing', (tester) async {
      next = [pun];
      await stage(tester);
      Size drawing() => tester.getSize(find.descendant(of: find.byType(PetStage), matching: find.byType(CustomPaint)).first);
      final before = drawing();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await settle(tester);
      expect(drawing(), before);
      await leave(tester);
    });
  });

  group('widget queues', () {
    test('Random never queues history, and the app keeps its own for today', () async {
      SharedPreferences.setMockInitialValues({});
      final s = await AppState.load();
      final p = LinePicker(Pp.lib, s, rng: Random(1), petById: Pp.reg.byId);
      final cat = Pp.reg.byId('cat')!;
      final queued = [for (var i = 0; i < 400; i++) p.next(cat, Says.random, 'Cat', reserve: true)];
      expect(queued.where((l) => l.cat == Cat.day), isEmpty);
      expect(s.shownOn, isEmpty);
      final app = [for (var i = 0; i < 400; i++) p.next(cat, Says.random, 'Cat')];
      expect(app.where((l) => l.cat == Cat.day).length, 1);
    });

    test('lines with a boop count stay in the app', () async {
      SharedPreferences.setMockInitialValues({});
      final s = await AppState.load();
      LinePicker picker(int seed) => LinePicker(
          LineLibrary({
            Cat.roast: ['{boops} boops today.', '{total} boops so far.', 'You again, {pet}?', 'Hm.'],
          }, const [], const [], const [], const []),
          s,
          rng: Random(seed));
      final cat = Pp.reg.byId('cat')!;
      const roasts = Says({Cat.roast});
      final p = picker(2);
      final queued = {for (var i = 0; i < 20; i++) p.next(cat, roasts, 'Mochi', reserve: true).text};
      expect(queued, {'You again, Mochi?', 'Hm.'});

      s.boop('cat');
      final app = {for (var i = 0; i < 20; i++) picker(i).next(cat, roasts, 'Mochi').text};
      expect(app, containsAll(['1 boop today.', '1 boop so far.']));
    });
  });

  testWidgets('Seating plan: a pet with a seat doesn\'t drive too', (tester) async {
    final today = packs.seatingOn(Today.i.value).seats;
    pets([today.first, 'whale']);
    Pp.state
      ..games = {}
      ..gamesKnown = {'seating'};
    await show(tester, SeatingScreen(host: Pp.reg.byId(today.first)!));
    // Everyone on today's list once, and a driver who isn't one of them.
    final drawn = [for (final m in tester.widgetList<MoodSprite>(find.byType(MoodSprite))) m.pet.id];
    expect(drawn.where(today.contains).toSet(), today.toSet());
    expect(drawn.where((id) => id == today.first).length, 1);
    expect(drawn.where((id) => !today.contains(id)).length, 1);
    await leave(tester);
  });

  testWidgets('closed iPhone Duo: a game\'s buttons keep off the top edge', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    pets(['cat']);
    Pp.state
      ..games = {}
      ..gamesKnown = {'seating'};
    // What the simulator reports: nothing kept clear at the top.
    tester.view
      ..padding = const FakeViewPadding(right: 84, bottom: 34)
      ..viewPadding = const FakeViewPadding(right: 84, bottom: 34);
    await show(tester, SeatingScreen(host: Pp.reg.byId('cat')!), const Size(466, 678));
    final back = tester.getRect(find.ancestor(of: icon('back'), matching: find.byType(Pressable)).first);
    expect(back.top, greaterThanOrEqualTo(12));
    await leave(tester);
    debugDefaultTargetPlatformOverride = null;
  });
}
