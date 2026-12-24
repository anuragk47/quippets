import 'package:flutter_test/flutter_test.dart';
import 'package:quippets/core/models.dart';
import 'package:quippets/core/registry.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Christmas pets are here all year, tagged Christmas', () async {
    final reg = await PetRegistry.load();
    for (final now in [DateTime(2026, 12, 24), DateTime(2027, 1, 7), DateTime(2027, 7, 1)]) {
      final pets = reg.visible(now, const <String>{});
      expect(pets.length, reg.all.length);
      final xmas = pets.where((p) => p.collectionId == 'christmas').toList();
      expect(xmas.length, 5);
      for (final p in xmas) {
        expect(reg.badgeFor(p, now), 'Christmas');
      }
    }
  });

  test('a date window can wrap the new year', () {
    final c = PetCollection(
      id: 'winter', name: 'Winter specials', blurb: '', showcase: true,
      from: '12-01', to: '01-06', hideOutsideWindow: true, badge: 'Limited', petIds: const [],
    );
    expect(c.isActive(DateTime(2026, 12, 12)), isTrue);
    expect(c.isActive(DateTime(2027, 1, 3)), isTrue);
    expect(c.isActive(DateTime(2027, 3, 1)), isFalse);
  });
}
