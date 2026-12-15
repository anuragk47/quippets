import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quippets/core/lines.dart';
import 'package:quippets/core/models.dart';
import 'package:quippets/stage/face.dart';
import 'package:quippets/ui/share_card.dart';

/// The share card draws the pet with the face it has right now. Renders a
/// few pets × moods (all-head pets and pets whose head moves on its own).
/// With SHARE_SHOTS=<dir> set, the cards are also written there as PNGs
/// (the branch preview pushes them to ci/preview).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FaceGlyphs.load(jsonDecode(File('assets/pets/faces.json').readAsStringSync()) as Map<String, dynamic>);
  Pet load(String id) {
    final f = Directory('assets/pets').listSync(recursive: true).whereType<File>().firstWhere((f) => f.path.endsWith('/$id.json'));
    return Pet.fromJson(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>, 'test');
  }

  final out = Platform.environment['SHARE_SHOTS'];
  const cases = {
    'cat': [Mood.neutral, Mood.joy, Mood.love, Mood.dizzy],
    'giraffe': [Mood.joy, Mood.sad],
    'turtle': [Mood.scared, Mood.curious],
  };
  cases.forEach((id, moods) {
    for (final mood in moods) {
      testWidgets('share card: $id $mood', (tester) async {
        final pet = load(id);
        final png = await tester.runAsync(() => renderShareCard(pet, pet.name, Line('pun', catMeta[Cat.pun]!.dot, 'A test line.'), mood: mood));
        expect(png, isNotNull);
        expect(png!.length, greaterThan(1000));
        if (out != null) {
          Directory(out).createSync(recursive: true);
          File('$out/share-$id-$mood.png').writeAsBytesSync(png);
        }
      });
    }
  });
}
