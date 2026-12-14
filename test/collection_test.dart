import 'package:flutter_test/flutter_test.dart';
import 'package:quippets/core/models.dart';

void main() {
  test('Christmas window wraps the new year', () {
    final c = PetCollection(
      id: 'christmas', name: 'Christmas specials', blurb: '', showcase: true,
      from: '12-01', to: '01-06', hideOutsideWindow: true, badge: 'Limited', petIds: const [],
    );
    expect(c.isActive(DateTime(2026, 12, 12)), isTrue);
    expect(c.isActive(DateTime(2027, 1, 3)), isTrue);
    expect(c.isActive(DateTime(2027, 3, 1)), isFalse);
  });
}
