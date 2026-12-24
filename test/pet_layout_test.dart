import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quippets/ui/pet_layout.dart';

/// The sizes from the handoff notes, and that nothing collides in between.
void main() {
  const iPhone = EdgeInsets.only(top: 59, bottom: 34);

  test('phones: icons at the bottom, the card above, the pet above that', () {
    for (final (size, pad) in [(const Size(402, 874), iPhone), (const Size(412, 915), const EdgeInsets.only(top: 36, bottom: 24))]) {
      final l = PetLayout.of(size, pad: pad);
      expect((l.side, l.beside, l.labels), (false, false, false));
      expect((l.cardWidth, l.cardBottom, l.feet, l.pet), (344.0, 98.0, 322.0, 176.0));
      expect(l.centerX, size.width / 2);
    }
  });

  test('iPhone Duo: closed, open and held upright', () {
    final closed = PetLayout.of(const Size(466, 678));
    expect((closed.side, closed.beside), (true, false));
    expect((closed.cardWidth, closed.feet, closed.pet), (360.0, 238.0, 160.0));
    final open = PetLayout.of(const Size(951, 669));
    expect((open.side, open.beside), (true, true));
    expect(open.cardWidth, 368);
    expect(open.cardLeft, greaterThan(475.5)); // the right page
    expect(open.centerX + open.pet / 2, lessThan(475.5)); // the left page
    final upright = PetLayout.of(const Size(669, 951));
    expect((upright.side, upright.labels), (false, false));
    expect(upright.feet, greaterThan(951 / 2)); // above the fold
  });

  test('iPad and desktop: names in the pill, a 400 wide card', () {
    for (final (size, web) in [(const Size(1210, 834), false), (const Size(834, 1210), false), (const Size(1440, 900), true)]) {
      final l = PetLayout.of(size, pad: web ? EdgeInsets.zero : const EdgeInsets.only(top: 24, bottom: 20), web: web);
      expect(l.labels, isTrue);
      expect((l.cardWidth, l.cardBottom), (400.0, 112.0));
      expect(l.pet, greaterThanOrEqualTo(240));
      expect(l.storeButtons, web);
    }
  });

  test('narrow web windows get the phone arrangement', () {
    final l = PetLayout.of(const Size(820, 900), web: true);
    expect((l.labels, l.storeButtons), (false, false));
  });

  test('a tall system bar pushes everything up together', () {
    final a = PetLayout.of(const Size(412, 915));
    final b = PetLayout.of(const Size(412, 915), pad: const EdgeInsets.only(bottom: 48));
    final up = b.navBottom - a.navBottom;
    expect(up, greaterThan(24));
    expect((b.cardBottom - a.cardBottom, b.feet - a.feet), (up, up));
  });

  test('any window: whole pixels, pet clear of the card, all on screen', () {
    for (var w = 320.0; w <= 1920; w += 40) {
      for (var h = 360.0; h <= 1400; h += 40) {
        for (final web in [true, false]) {
          final l = PetLayout.of(Size(w, h), web: web);
          final why = '$w x $h web=$web';
          expect(l.pet % 16, 0, reason: why);
          expect(l.cardLeft, greaterThanOrEqualTo(0), reason: why);
          expect(l.cardLeft + l.cardWidth, lessThanOrEqualTo(w - l.listRight), reason: why);
          expect(l.centerX - l.pet / 2, greaterThanOrEqualTo(0), reason: why);
          if (l.beside) {
            expect(l.centerX + l.pet / 2, lessThanOrEqualTo(l.cardLeft), reason: why);
          } else {
            expect(l.feet, greaterThanOrEqualTo(l.cardBottom + 205), reason: why); // the tallest card
            expect(l.feet - l.low, greaterThanOrEqualTo(l.cardBottom + 145), reason: why); // without its last row
          }
          if (h >= 600) expect(l.feet + l.pet, lessThan(h - l.top), reason: why);
        }
      }
    }
  });
}
