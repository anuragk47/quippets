import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quippets/core/state.dart';
import 'package:quippets/ui/first_run_tips.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('who gets the tips', () {
    test('people who just went through steps 1 and 2', () async {
      SharedPreferences.setMockInitialValues({});
      final s = await AppState.load();
      expect(s.tipsPending, isFalse);
      s.finishPick(['cat']);
      expect(s.tipsPending, isFalse);
      s.finishGetApp();
      expect(s.tipsPending, isTrue);
      s.finishTips();
      expect(s.tipsPending, isFalse);
      // Only once, even if step 2 somehow finishes again.
      s.finishGetApp();
      expect(s.tipsPending, isFalse);
    });

    test('not people who adopted before the tips existed', () async {
      SharedPreferences.setMockInitialValues({
        'quippets.v1': '{"adopted":["cat"],"pickedPets":true,"sawGetApp":true}',
      });
      final s = await AppState.load();
      expect(s.tipsPending, isFalse);
    });

    test('pending tips survive a restart; start over clears them', () async {
      SharedPreferences.setMockInitialValues({});
      final s = await AppState.load();
      s.finishPick(['cat']);
      s.finishGetApp();
      final saved = s.exportJson();
      SharedPreferences.setMockInitialValues({});
      final t = await AppState.load();
      t.importJson(saved);
      expect(t.tipsPending, isTrue);
      await t.reset();
      expect(t.tipsPending, isFalse);
    });
  });

  group('spotlight', () {
    late GlobalKey stage;
    late GlobalKey card;
    late GlobalKey personality;
    late int stageTaps;
    late int rowTaps;
    late int pageTaps;
    late int done;

    Widget app() => MaterialApp(
          home: Scaffold(
            body: Stack(children: [
              Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => pageTaps++)),
              Positioned(
                left: 20,
                right: 20,
                top: 60,
                height: 720,
                child: GestureDetector(key: stage, behavior: HitTestBehavior.opaque, onTap: () => stageTaps++, child: const ColoredBox(color: Colors.green)),
              ),
              Positioned(left: 28, width: 344, top: 500, height: 184, child: ColoredBox(key: card, color: Colors.black)),
              Positioned(
                left: 46,
                width: 248,
                top: 564,
                height: 52,
                child: GestureDetector(key: personality, behavior: HitTestBehavior.opaque, onTap: () => rowTaps++, child: const ColoredBox(color: Colors.blue)),
              ),
              Positioned.fill(child: FirstRunTips(stageKey: stage, cardKey: card, personalityKey: personality, petName: 'Mochi', onDone: () => done++)),
            ]),
          ),
        );

    setUp(() {
      stage = GlobalKey();
      card = GlobalKey();
      personality = GlobalKey();
      stageTaps = rowTaps = pageTaps = done = 0;
    });

    Future<void> pumpApp(WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
    }

    testWidgets('the pet stays playable; the rest is blocked', (tester) async {
      await pumpApp(tester);
      expect(find.text('Play with Mochi'), findsOneWidget);
      await tester.tapAt(const Offset(200, 200)); // on the stage
      await tester.pumpAndSettle();
      expect(stageTaps, 1);
      expect(find.text('Nice boop!'), findsOneWidget);
      await tester.tapAt(const Offset(200, 780)); // below the card, outside the stage
      await tester.pumpAndSettle();
      expect(pageTaps, 0);
      expect(done, 0);
    });

    testWidgets('Next, then tapping the personality row ends the tips', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Give Mochi a personality'), findsOneWidget);
      await tester.tapAt(const Offset(170, 590)); // on the row
      await tester.pumpAndSettle();
      expect(rowTaps, 1);
      expect(done, 1);
    });

    testWidgets('Got it and Skip end the tips', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      expect(done, 1);

      done = 0;
      await tester.pumpWidget(const SizedBox());
      await pumpApp(tester);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(done, 1);
    });
  });
}
