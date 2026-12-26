import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quippets/core/app.dart';
import 'package:quippets/core/lines.dart';
import 'package:quippets/core/models.dart';
import 'package:quippets/core/registry.dart';
import 'package:quippets/core/sfx.dart';
import 'package:quippets/core/state.dart';
import 'package:quippets/core/tokens.dart';
import 'package:quippets/games/day.dart';
import 'package:quippets/games/packs.dart';
import 'package:quippets/games/rules.dart';
import 'package:quippets/games/ui/game_kit.dart';
import 'package:quippets/games/ui/lineup_screen.dart';
import 'package:quippets/stage/pet_stage.dart';
import 'package:quippets/ui/personality_face.dart';
import 'package:quippets/ui/shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sharp captures of the app for the store listings, at each store device's
/// size. Only runs with STORE_SHOTS=<dir> (see store-shots.yml).
/// The workflow sets TZ so the habitats' clock says noon.

/// Says one chosen line.
class _Says extends LinePicker {
  _Says(super.lib, super.s, {super.petById});
  Line? line;
  @override
  Line next(Pet pet, Says mode, String displayName, {bool reserve = false}) => line ?? super.next(pet, mode, displayName, reserve: reserve);
}

Line _l(Cat c, String t) => Line(catMeta[c]!.tag, catMeta[c]!.dot, t, cat: c);

void main() {
  final out = Platform.environment['STORE_SHOTS'];
  if (out == null) {
    test('store shots', () {}, skip: 'set STORE_SHOTS');
    return;
  }
  TestWidgetsFlutterBinding.ensureInitialized();
  const ios = TargetPlatform.iOS, android = TargetPlatform.android;
  const devices = <String, (Size, double, EdgeInsets, TargetPlatform)>{
    'iphone-large': (Size(440, 956), 3, EdgeInsets.only(top: 62, bottom: 34), ios),
    'iphone-medium': (Size(402, 874), 3, EdgeInsets.only(top: 62, bottom: 34), ios),
    // iPhone Duo reports the strip with its camera and status as a right inset.
    // The closed one's are measured on the simulator (iOS 27.2).
    'duo-outer': (Size(466, 678), 3, EdgeInsets.only(right: 84, bottom: 34), ios),
    'duo-inner': (Size(951, 669), 3, EdgeInsets.only(top: 24, right: 84, bottom: 24), ios),
    'ipad': (Size(1376, 1032), 2, EdgeInsets.only(top: 32, bottom: 20), ios),
    'android': (Size(412, 860), 3, EdgeInsets.only(top: 44, bottom: 24), android),
    // A small folding phone, closed, with a plain status bar (promo pictures).
    'compact': (Size(466, 678), 3, EdgeInsets.only(top: 40, bottom: 24), android),
    'tablet-7': (Size(600, 960), 2.5, EdgeInsets.only(top: 32, bottom: 24), android),
    'tablet-10': (Size(1280, 800), 2, EdgeInsets.only(top: 32, bottom: 24), android),
    // Android foldables, at the three shapes Play asks for: open and square
    // (1:1), open and wide (4:3), and the wide one closed (10:16).
    'fold-square': (Size(864, 864), 2.4375, EdgeInsets.only(top: 32, bottom: 24), android),
    'fold-wide': (Size(1024, 768), 2.625, EdgeInsets.only(top: 32, bottom: 24), android),
    'fold-outer': (Size(480, 768), 2.625, EdgeInsets.only(top: 44, bottom: 24), android),
    // Between the window's caption bar and the shelf.
    'chromebook': (Size(1440, 820), 2, EdgeInsets.zero, android),
    // Home Space's default panel.
    'xr': (Size(1024, 720), 3, EdgeInsets.zero, android),
  };

  late Packs packs;
  late _Says says;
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
    Pp.picker = says = _Says(Pp.lib, Pp.state, petById: Pp.reg.byId);
    packs = await Packs.load();
  });

  // Pets on a clear background, with the faces and outfits of the personality
  // sheet, for the personality and speech bubble pictures.
  testWidgets('avatars', (tester) async {
    Future<void> art(String as, String id, String mood, String? wear) async {
      await tester.runAsync(() async {
        const px = 720.0;
        final rec = ui.PictureRecorder();
        paintPersonalityFace(Canvas(rec), const Size(px, px), Pp.reg.byId(id)!, mood, wear);
        final img = await rec.endRecording().toImage(px.toInt(), px.toInt());
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        img.dispose();
        Directory('$out/art').createSync(recursive: true);
        File('$out/art/$as.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
    }

    for (final p in personalities) {
      await art('cat-${p.name.toLowerCase().replaceAll(' ', '-')}', 'cat', p.mood, p.wear);
    }
    for (final (id, mood, wear) in [
      ('reindeer', 'joy', null),
      ('whale', 'curious', null),
      ('frog', 'cool', 'shades_chain'),
      ('fox', 'excited', 'wizard_hat'),
      ('penguin', 'smug', 'badge'),
      ('owl', 'curious', 'grad_cap'),
      ('snowman', 'joy', null),
      ('koala', 'love', 'heart_shades'),
      ('dog', 'joy', 'party_hat'),
      ('elf', 'wink', null),
      ('turtle', 'curious', 'glasses'),
      ('bear', 'smug', 'crown'),
    ]) {
      await art('say-$id', id, mood, wear);
    }
  });

  final shotKey = GlobalKey();

  devices.forEach((name, d) {
    final (size, dpr, pad, platform) = d;

    Future<void> settle(WidgetTester tester, [int frames = 12]) async {
      for (var i = 0; i < frames; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
    }

    /// The pet's stage runs on a real clock, so really wait.
    Future<void> live(WidgetTester tester, int ms) async {
      for (var t = 0; t < ms; t += 40) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump(const Duration(milliseconds: 40));
      }
    }

    Future<void> save(WidgetTester tester, String what) async {
      await tester.runAsync(() async {
        final img = await (shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: dpr);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        img.dispose();
        Directory('$out/$name').createSync(recursive: true);
        File('$out/$name/$what.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
    }

    Future<void> show(WidgetTester tester, List<String> pets, {Map<String, String> modes = const {}, int boops = 128}) async {
      debugDefaultTargetPlatformOverride = platform;
      Pp.state
        ..adopted = pets
        ..says = Map.of(modes)
        ..pickedPets = true
        ..sawGetApp = true
        ..tipsPending = false
        ..hideHomeOffer = true
        ..boops = {pets[0]: boops, pets[1]: 62, pets[2]: 39}
        ..games = {}
        ..gamesKnown = {'lineup', 'walk', 'seating', 'chewed', 'quiz'}
        ..lastPet = pets.first;
      final p = FakeViewPadding(left: pad.left * dpr, top: pad.top * dpr, right: pad.right * dpr, bottom: pad.bottom * dpr);
      tester.view
        ..physicalSize = size * dpr
        ..devicePixelRatio = dpr
        ..padding = p
        ..viewPadding = p;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(RepaintBoundary(
        key: shotKey,
        child: MaterialApp(
          key: UniqueKey(),
          debugShowCheckedModeBanner: false,
          theme: ThemeData(brightness: Brightness.dark).copyWith(scaffoldBackgroundColor: C.bg, splashFactory: NoSplash.splashFactory),
          home: const Shell(),
        ),
      ));
      await settle(tester);
    }

    Future<void> leave(WidgetTester tester) async {
      says.line = null;
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
      debugDefaultTargetPlatformOverride = null;
    }

    /// Boops until the pet pulls one of [moods] and wears [wear], then saves
    /// a few moments of it.
    Future<void> boop(WidgetTester tester, String pet, Line line, {required Set<String> moods, String? wear, required String as}) async {
      says.line = line;
      final f = tester.widget<PetStage>(find.byType(PetStage)).frame!;
      final at = Offset(f.centerX, size.height - f.feet - f.pet / 2);
      final want = Pp.state.boops[pet]!;
      for (var i = 0; i < 150; i++) {
        Pp.state.boops[pet] = want - 1;
        await tester.tapAt(at);
        await live(tester, 160);
        bool good() => moods.contains(shareMoodOf(pet)) && shareWearOf(pet) == wear;
        if (good()) {
          await live(tester, 200);
          if (good()) break;
        }
        await live(tester, 1000);
      }
      expect(shareWearOf(pet), wear);
      await save(tester, '$as-a');
      await live(tester, 280);
      await save(tester, '$as-b');
      await live(tester, 900);
      await save(tester, '$as-c');
    }

    testWidgets('$name: pets', (tester) async {
      await show(tester, ['cat', 'whale', 'alien']);
      await boop(tester, 'cat', _l(Cat.pun, 'That boop was purr-fect.'), moods: {'joy', 'laugh'}, as: 'cat');
      await show(tester, ['whale', 'cat', 'alien'], boops: 262);
      await boop(tester, 'whale', _l(Cat.pun, 'Whale hello there!'), moods: {'joy', 'laugh'}, as: 'whale');
      await leave(tester);
    }, timeout: const Timeout(Duration(minutes: 15)));

    testWidgets('$name: personality and all pets', (tester) async {
      await show(tester, ['cat', 'whale', 'alien'], modes: {'cat': 'rap'});
      await tester.tap(find.text('Personality'));
      await settle(tester);
      await save(tester, 'personality-top');
      await tester.ensureVisible(find.text('Brainy'));
      await settle(tester);
      await save(tester, 'personality-low');
      await tester.tap(find.text('Done'));
      await settle(tester);
      await tester.tap(find.byWidgetPredicate((w) => w.runtimeType.toString() == 'PxIcon' && (w as dynamic).name == 'grid').first);
      await settle(tester, 45); // until the pill's highlight has stopped
      await save(tester, 'all');
      await tester.tap(find.text('Wake everyone'));
      await settle(tester, 20);
      await save(tester, 'all-awake');
      await leave(tester);
    });

    testWidgets('$name: games', (tester) async {
      final semantics = tester.ensureSemantics();
      await show(tester, ['cat', 'whale', 'alien']);
      Finder labelled(Pattern p) => find.bySemanticsLabel(p);
      Future<void> tapOn(Pattern label) async {
        await tester.tapAt(tester.getCenter(labelled(label).first));
        await tester.pump(const Duration(milliseconds: 60));
      }

      Future<void> pick(String game) async {
        await tester.ensureVisible(find.text(game));
        await settle(tester, 4);
        await tester.tap(find.text(game));
        await settle(tester);
      }

      Future<void> back() async {
        await tapOn('Back to Play');
        await settle(tester);
      }

      await tester.tap(find.text('4 new'));
      await settle(tester);
      await save(tester, 'play');

      await pick('Chewed word');
      final word = packs.chewedOn(1);
      await tapOn('Z');
      await tapOn(word.eaten[0].toUpperCase());
      await settle(tester);
      await save(tester, 'chewed');
      await back();

      await pick('Secret line-up');
      final line = packs.lineupOn(1);
      final h = line.hidden, others = line.pets.where((p) => !h.contains(p)).toList();
      for (final guess in [
        [h[0], h[2], others[0], h[1]],
        [h[0], h[1], others[1], h[2]],
      ]) {
        for (final p in guess) {
          await tapOn(RegExp('^${kindOf(p)}(, .*)?\$'));
        }
        await tester.tap(find.text('Guess'));
        await settle(tester, 26);
      }
      await tapOn(RegExp('^${kindOf(h[0])}(, .*)?\$'));
      await settle(tester);
      await save(tester, 'lineup');
      await back();

      await pick('Seating plan');
      final seats = packs.seatingOn(1).seats;
      const names = ['Front window seat, behind', 'Front middle seat', 'Front window seat, by', 'Back window seat'];
      for (final (pet, k) in [(seats[0], 0), (seats[1], 1), (seats[2], 2), (seats[3], 3)]) {
        await tapOn(RegExp('^${kindOf(pet)} wants'));
        await tester.tapAt(tester.getCenter(labelled(RegExp('^${names[k]}')).first));
        await tester.pump(const Duration(milliseconds: 60));
      }
      await settle(tester);
      await save(tester, 'seating');
      await back();

      await pick('One long walk');
      final route = packs.walkOn(1).route;
      Offset at(int t) => tester.getCenter(labelled(RegExp('^Row ${WalkGame.row(t) + 1}, column ${WalkGame.col(t) + 1}:')));
      final g = await tester.startGesture(at(route[0]));
      for (var i = 1; i <= 19; i++) {
        await g.moveTo(at(route[i]));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await settle(tester);
      await save(tester, 'walk');
      await back();

      await pick('Quiz');
      await save(tester, 'quiz');
      semantics.dispose();
      await leave(tester);
    });
  });
}
