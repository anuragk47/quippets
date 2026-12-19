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
}
