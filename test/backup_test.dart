import 'package:flutter_test/flutter_test.dart';
import 'package:quippets/core/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('backup round trip restores pets and boops', () async {
    SharedPreferences.setMockInitialValues({});
    final a = await AppState.load();
    a.finishPick(['cat', 'fish']);
    a.setNick('cat', 'Mochi', 'Ginger cat');
    a.boop('cat');
    a.boop('cat');
    a.boop('owl'); // not adopted, still counts
    final file = a.exportJson();

    SharedPreferences.setMockInitialValues({});
    final b = await AppState.load();
    b.importJson(file);
    expect(b.adopted, ['cat', 'fish']);
    expect(b.nicknames['cat'], 'Mochi');
    expect(b.boops['cat'], 2);
    expect(b.boops['owl'], 1);
    expect(b.petsBooped, 2);
    expect(b.totalBoops, 3);
  });

  test('rejects files that are not backups and changes nothing', () async {
    SharedPreferences.setMockInitialValues({});
    final s = await AppState.load();
    s.finishPick(['dog']);
    expect(() => s.importJson('hello'), throwsFormatException);
    expect(() => s.importJson('{"format":"other","data":{}}'), throwsFormatException);
    expect(s.adopted, ['dog']);
  });
}
