import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quippets/core/lines.dart';
import 'package:quippets/core/models.dart';
import 'package:quippets/core/sfx.dart';
import 'package:quippets/core/state.dart';
import 'package:quippets/stage/face.dart';
import 'package:quippets/stage/pet_stage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Quiz lines: answer buttons on the pet page, riddle-style everywhere else.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FaceGlyphs.load(jsonDecode(File('assets/pets/faces.json').readAsStringSync()) as Map<String, dynamic>);
  final cat = Pet.fromJson(jsonDecode(File('assets/pets/core/cat.json').readAsStringSync()) as Map<String, dynamic>, 'core');
  Sfx.i
    ..enabled = false
    ..haptics = false;

  const quiz = Line('quiz', Color(0xFF4FD1C5), 'What is the capital of Norway?',
      cat: Cat.quiz, options: ['Bergen', 'Oslo', 'Stockholm'], correct: 1);

  test('widgets and share cards get the choices written out', () {
    expect(quiz.isQuiz, isTrue);
    expect(quiz.flatText, 'What is the capital of Norway?\nA) Bergen · B) Oslo · C) Stockholm');
    expect(quiz.flatAnswer, 'B) Oslo');
    const plain = Line('pun', Color(0xFFFFCF4A), 'Hi');
    expect(plain.flatText, 'Hi');
    expect(plain.flatAnswer, isNull);
  });

  test('pets saved on all of Brainy get the quiz once, then it is their choice', () async {
    SharedPreferences.setMockInitialValues({
      'quippets.v1': '{"adopted":["cat","frog"],"says":{"cat":"fact+word+day","frog":"pun"},"pickedPets":true}',
    });
    final s = await AppState.load();
    expect(s.says['cat'], 'fact+word+day+quiz');
    expect(s.says['frog'], 'pun');
    // Turned off again: stays off after a restart.
    s.says['cat'] = 'fact+word+day';
    final saved = s.exportJson();
    SharedPreferences.setMockInitialValues({});
    final t = await AppState.load();
    t.importJson(saved);
    expect(t.says['cat'], 'fact+word+day');
  });

  Future<void> boopInto(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 390,
            height: 640,
            child: PetStage(pet: cat, displayName: 'Cat', nextLine: () => quiz, cheesyLine: () => quiz, onBoop: () {}),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    // Boop the pet (bottom half of the stage).
    await tester.tapAt(tester.getCenter(find.byType(PetStage)) + const Offset(0, 200));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> done(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('a boop asks; tapping the right answer cheers', (tester) async {
    await boopInto(tester);
    expect(find.text('Oslo'), findsOneWidget);
    expect(find.text('Bergen'), findsOneWidget);
    expect(find.textContaining('tap an answer'), findsOneWidget);
    await tester.tap(find.text('Oslo'));
    await settle(tester);
    expect(find.textContaining('you got it!'), findsOneWidget);
    await done(tester);
  });

  testWidgets('a wrong answer says so', (tester) async {
    await boopInto(tester);
    await tester.tap(find.text('Stockholm'));
    await settle(tester);
    expect(find.textContaining('not quite'), findsOneWidget);
    await done(tester);
  });

  testWidgets('booping instead of answering shows the answer', (tester) async {
    await boopInto(tester);
    await tester.tapAt(tester.getCenter(find.byType(PetStage)) + const Offset(0, 200));
    await settle(tester);
    expect(find.textContaining('quiz · answer'), findsOneWidget);
    expect(find.text('Oslo'), findsOneWidget);
    await done(tester);
  });

  // Short stages (small phones, landscape) and long questions: the whole
  // question shows, the buttons stay inside the bubble and a tap answers.
  const long = Line('quiz', Color(0xFF4FD1C5), 'Who was the main author of the US Declaration of Independence?',
      cat: Cat.quiz, options: ['Benjamin Franklin', 'Thomas Jefferson', 'George Washington'], correct: 1);
  const smallest = Line('quiz', Color(0xFF4FD1C5), 'Which is the smallest country in the world?',
      cat: Cat.quiz, options: ['Vatican City', 'Monaco', 'San Marino'], correct: 0);
  for (final (w, h) in [(360.0, 300.0), (360.0, 380.0), (390.0, 420.0), (412.0, 340.0), (900.0, 320.0)]) {
    for (final q in [long, smallest]) {
      testWidgets('fits and answers on a ${w.toInt()}x${h.toInt()} stage: ${q.options![q.correct]}', (tester) async {
        await tester.binding.setSurfaceSize(Size(w + 40, h + 40));
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: w,
                height: h,
                child: PetStage(pet: cat, displayName: 'Cat', nextLine: () => q, cheesyLine: () => q, onBoop: () {}),
              ),
            ),
          ),
        ));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tapAt(tester.getCenter(find.byType(PetStage)) + Offset(0, h * 0.35));
        await settle(tester);
        // Not cut short: the question's Text has no line limit.
        final text = tester.widget<Text>(find.text(q.text));
        expect(text.maxLines, isNull, reason: 'question cut with …');
        await tester.tap(find.text(q.options![q.correct]));
        await settle(tester);
        expect(find.textContaining('you got it!'), findsOneWidget);
        await done(tester);
        await tester.binding.setSurfaceSize(null);
      });
    }
  }

  // The first answer used to never turn green or red: "unanswered" (null) and
  // "picked answer 0" hash the same, so the stage thought nothing changed.
  // Wait in real time first, so the bubble's pop-in is over and can't cause
  // the redraw by chance.
  testWidgets('picking the first answer shows the result', (tester) async {
    const first = Line('quiz', Color(0xFF4FD1C5), 'What is the capital of Norway?',
        cat: Cat.quiz, options: ['Oslo', 'Bergen', 'Stockholm'], correct: 0);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(width: 390, height: 640, child: PetStage(pet: cat, displayName: 'Cat', nextLine: () => first, cheesyLine: () => first, onBoop: () {})),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(tester.getCenter(find.byType(PetStage)) + const Offset(0, 200));
    await settle(tester);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await settle(tester);
    expect(find.textContaining('tap an answer'), findsOneWidget);
    await tester.tap(find.text('Oslo'));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.textContaining('you got it!'), findsOneWidget);
    await done(tester);
  });

  // On a phone-sized stage the quiz sits above the pet, not over it.
  // (Widget tests draw text in a font with wide square letters, so the longest
  // question gets the roomier stages; CI's web run checks real text.)
  for (final (w, h, qs) in [(372.0, 385.0, [smallest]), (390.0, 420.0, [long, smallest]), (412.0, 460.0, [long, smallest])]) {
    for (final q in qs) {
      testWidgets('stays above the pet on a ${w.toInt()}x${h.toInt()} stage: ${q.options![q.correct]}', (tester) async {
        await tester.binding.setSurfaceSize(Size(w + 40, h + 40));
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(width: w, height: h, child: PetStage(pet: cat, displayName: 'Cat', nextLine: () => q, cheesyLine: () => q, onBoop: () {})),
            ),
          ),
        ));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tapAt(tester.getCenter(find.byType(PetStage)) + Offset(0, h * 0.35));
        await settle(tester);
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
        await settle(tester);
        // Where the pet's head rests (same maths as the stage).
        final cell = ((w * 0.46 < h * 0.42 ? w * 0.46 : h * 0.42) / 16).floorToDouble().clamp(3.0, 999.0);
        final pivotY = h - (h * 0.09 > 18 ? h * 0.09 : 18);
        final stageTop = tester.getTopLeft(find.byType(PetStage)).dy;
        final headY = stageTop + pivotY - cell * cat.gridH;
        var lowest = 0.0;
        for (final o in q.options!) {
          final b = tester.getRect(find.text(o)).bottom;
          if (b > lowest) lowest = b;
        }
        expect(lowest, lessThanOrEqualTo(headY), reason: 'answer buttons over the pet');
        expect(tester.widget<Text>(find.text(q.text)).maxLines, isNull);
        await done(tester);
        await tester.binding.setSurfaceSize(null);
      });
    }
  }
}

