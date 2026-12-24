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
import 'package:quippets/stage/pet_stage.dart';
import 'package:quippets/ui/all_screen.dart';
import 'package:quippets/ui/kit.dart';
import 'package:quippets/ui/onboarding.dart';
import 'package:quippets/ui/pet_layout.dart';
import 'package:quippets/ui/pickers.dart';
import 'package:quippets/ui/shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Walks through the app's pages at the size of each device, with its safe
/// areas. Anything that overflows fails the test. With SHARE_SHOTS=<dir>,
/// every page is also saved there as a picture (see preview.yml).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final out = Platform.environment['SHARE_SHOTS'];
  const ios = TargetPlatform.iOS, android = TargetPlatform.android;
  const devices = <String, (Size, EdgeInsets, TargetPlatform)>{
    'iphone': (Size(402, 874), EdgeInsets.only(top: 59, bottom: 34), ios),
    'iphone-se': (Size(375, 667), EdgeInsets.only(top: 20), ios),
    'iphone-landscape': (Size(874, 402), EdgeInsets.only(left: 59, right: 59, bottom: 21), ios),
    'duo-closed': (Size(466, 678), EdgeInsets.only(top: 20, bottom: 20), ios),
    'duo-open': (Size(951, 669), EdgeInsets.only(top: 20, bottom: 20), ios),
    'duo-upright': (Size(669, 951), EdgeInsets.only(top: 32, bottom: 20), ios),
    'android': (Size(412, 915), EdgeInsets.only(top: 36, bottom: 24), android),
    'android-small-buttons': (Size(360, 640), EdgeInsets.only(top: 24, bottom: 48), android),
    'ipad': (Size(1210, 834), EdgeInsets.only(top: 24, bottom: 20), ios),
    'ipad-portrait': (Size(834, 1210), EdgeInsets.only(top: 24, bottom: 20), ios),
    'android-tablet': (Size(1280, 800), EdgeInsets.only(top: 24, bottom: 24), android),
  };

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
    Pp.reg = await PetRegistry.load();
    Pp.lib = await LineLibrary.load();
    Pp.state = await AppState.load();
    Pp.picker = LinePicker(Pp.lib, Pp.state, petById: Pp.reg.byId);
  });

  final shotKey = GlobalKey();
  Future<void> settle(WidgetTester tester, [int frames = 12]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Finder icon(String name) => find.byWidgetPredicate((w) => w is PxIcon && w.name == name);

  devices.forEach((name, d) {
    final (size, pad, platform) = d;

    Future<void> show(WidgetTester tester, Widget page) async {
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

    Future<void> shot(WidgetTester tester, String what) async {
      if (out == null) return;
      await tester.runAsync(() async {
        final img = await (shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        img.dispose();
        Directory(out).createSync(recursive: true);
        File('$out/app-$name-$what.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
    }

    Future<void> leave(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 4));
      debugDefaultTargetPlatformOverride = null;
    }

    void pets(List<String> ids, {bool tips = false}) {
      Pp.state
        ..adopted = ids
        ..pickedPets = true
        ..sawGetApp = true
        ..tipsPending = tips
        ..hideHomeOffer = false
        ..boops = {'cat': 128, 'whale': 62, 'alien': 39}
        ..lastPet = ids.first;
    }

    testWidgets('$name: pages', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      pets(['cat', 'whale', 'alien']);
      await show(tester, const Shell());
      await shot(tester, 'pet');

      // Boop the pet. It stays put, then moves down when the row under Personality goes away.
      StageFrame frame() => tester.widget<PetStage>(find.byType(PetStage)).frame!;
      final stage = frame();
      await tester.tapAt(Offset(stage.centerX, size.height - stage.feet - stage.pet / 2));
      await settle(tester);
      expect(Pp.state.boops['cat'], 129);
      await shot(tester, 'boop');
      expect(frame(), stage);
      // Only the pet boops: the count on its card is just a count.
      await tester.tap(find.text('129'));
      await settle(tester);
      expect(Pp.state.boops['cat'], 129);
      expect(icon('close'), findsOneWidget);
      await tester.tap(icon('close'));
      await settle(tester);
      expect(icon('close'), findsNothing);
      final low = PetLayout.of(size, pad: pad).low;
      expect(frame().feet, closeTo(stage.feet - low, .01));
      expect((frame().pet, frame().horizon), (stage.pet, stage.horizon));
      await shot(tester, 'dismissed');

      await tester.tap(find.text('Personality'));
      await settle(tester);
      expect(find.text('Or build a personality'), findsOneWidget);
      await shot(tester, 'personality');
      await tester.ensureVisible(find.text('Done'));
      await settle(tester);
      await tester.tap(find.text('Done'));
      await settle(tester);

      await tester.tap(icon('grid'));
      await settle(tester);
      await shot(tester, 'all');
      // The first pet that isn't yours.
      final card = tester.widgetList<PetCard>(find.byType(PetCard)).firstWhere((c) => !c.mine).pet;
      await tester.tap(find.text(card.name).first);
      await settle(tester);
      expect(find.text('Not adopted yet'), findsOneWidget);
      await shot(tester, 'view');
      await tester.tap(find.text('Adopt ${card.name}'));
      await settle(tester);
      expect(find.text('Who goes back?'), findsOneWidget);
      await shot(tester, 'swap');
      await tester.tap(find.text('Not now'));
      await settle(tester);
      // Swipe back from the left edge.
      await tester.flingFrom(Offset(12, size.height * .3), Offset(size.width * .6, 0), 1200);
      await settle(tester);
      expect(find.text('Not adopted yet'), findsNothing);
      await tester.tap(icon('gear'));
      await settle(tester);
      expect(find.text('Change my pets'), findsOneWidget);
      await shot(tester, 'settings');

      // Add a widget asks whose it is; on iOS the steps follow your pick.
      await tester.ensureVisible(find.text('Add a widget'));
      await settle(tester);
      await tester.tap(find.text('Add a widget'));
      await settle(tester);
      expect(find.text('Who goes on your home screen?'), findsOneWidget);
      final choice = find.byWidgetPredicate((w) => w is PetChoice && w.pet.id == 'whale');
      await tester.ensureVisible(choice);
      await settle(tester);
      await tester.tap(choice);
      await settle(tester);
      expect(find.textContaining(platform == ios ? 'and pick Whale.' : 'Add Whale to home screen'), findsOneWidget);
      await shot(tester, 'add-widget');
      await leave(tester);
    });

    testWidgets('$name: one pet, tips and onboarding', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      pets(['cat'], tips: true);
      await show(tester, const Shell());
      expect(find.text('Next'), findsOneWidget);
      await shot(tester, 'tip1');
      await tester.tap(find.text('Next'));
      await settle(tester);
      await shot(tester, 'tip2');
      await tester.tap(find.text('Got it'));
      await settle(tester);
      expect(Pp.state.tipsPending, isFalse);

      // The nickname sheet stays above the keyboard.
      await tester.tap(icon('pencil'));
      await settle(tester);
      if (size.height >= 600) {
        tester.view.viewInsets = FakeViewPadding(bottom: size.height * .38);
        await settle(tester);
        expect(tester.getBottomLeft(find.text('Cancel')).dy, lessThan(size.height * .62));
      }
      await shot(tester, 'nickname');
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.ensureVisible(find.text('Cancel'));
      await settle(tester);
      await tester.tap(find.text('Cancel'));
      await settle(tester);

      // A free spot: adopts straight away, says so, and opens the new pet.
      await tester.tap(icon('grid'));
      await settle(tester);
      final next = tester.widgetList<PetCard>(find.byType(PetCard)).firstWhere((c) => !c.mine).pet;
      await tester.tap(find.text(next.name).first);
      await settle(tester);
      await tester.tap(find.text('Adopt ${next.name}'));
      await settle(tester);
      expect(Pp.state.adopted, ['cat', next.id]);
      expect(find.text('${next.name} joined your pets'), findsOneWidget);
      await shot(tester, 'adopted');

      await show(tester, const PickScreen());
      await shot(tester, 'pick');
      // Picking a pet makes it say hello; nothing else on the page moves.
      final title = tester.getTopLeft(find.text('Pick your pets'));
      final footer = tester.getRect(find.byType(PrimaryButton));
      await tester.tap(find.byType(PetCard).first);
      await settle(tester, 6);
      expect(find.text('Adopt 1 pet'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Pick your pets')), title);
      expect(tester.getRect(find.byType(PrimaryButton)), footer);
      await shot(tester, 'picked');
      pets(['cat', 'whale', 'alien']);
      await show(tester, const GetAppScreen());
      expect(find.text('Maybe later'), findsOneWidget);
      await shot(tester, 'getapp');
      await leave(tester);
    });
  });

  testWidgets('big text still fits on a phone', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    tester.view
      ..physicalSize = const Size(360, 740)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Pp.state
      ..adopted = ['cat']
      ..nicknames = {'cat': 'Mochimochima'}
      ..tipsPending = false
      ..hideHomeOffer = false
      ..lastPet = 'cat';
    await tester.pumpWidget(const MaterialApp(home: Shell()));
    await settle(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
    Pp.state.nicknames = {};
    debugDefaultTargetPlatformOverride = null;
  });
}
