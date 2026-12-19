import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quippets/stage/bubble_fit.dart';

void main() {
  BubbleFit fit(String text, {double roomH = 400, double roomW = 366, double base = 16, TextScaler scaler = TextScaler.noScaling}) =>
      fitBubble(text: text, tag: 'fun fact', base: base, roomW: roomW, roomH: roomH, stageW: roomW + 24, scaler: scaler);

  const long = 'Octopuses have three hearts: two pump blood to the gills, one to the body, and that one stops beating when they swim.';

  test('short lines get bigger text than long ones', () {
    final short = fit('Meow!');
    final mid = fit('I knead you more than you know, honestly.');
    final big = fit(long);
    expect(short.fs, 26);
    expect(mid.fs, greaterThan(big.fs));
    expect(big.fs, greaterThanOrEqualTo(16));
    expect(short.maxLines, isNull);
  });

  test('long lines step down to fit the room, never below 12', () {
    final roomy = fit(long);
    final tight = fit(long, roomH: 120);
    expect(tight.fs, lessThan(roomy.fs));
    expect(tight.fs, greaterThanOrEqualTo(12));
  });

  test('cut with … only when even 12px does not fit', () {
    final f = fit(long, roomH: 70);
    expect(f.fs, 12);
    expect(f.maxLines, isNotNull);
    expect(f.maxLines, greaterThanOrEqualTo(1));
  });

  test('sizes stay even and follow the font-size setting', () {
    for (final t in ['Hi', 'A medium sort of line here', long]) {
      expect(fit(t).fs % 2, 0);
    }
    expect(fit('Meow!', scaler: const TextScaler.linear(1.3)).fs, closeTo(26 * 1.3, 0.01));
  });

  test('widget sizes step down with length', () {
    expect(widgetLineSize('Meow!'), 20);
    expect(widgetLineSize(long), 14);
  });

  test('quiz answer buttons get room too', () {
    const q = 'Which is the deepest lake in the world?';
    const opts = ['Lake Baikal', 'Lake Tanganyika', 'Lake Superior'];
    BubbleFit quiz(double roomH) =>
        fitBubble(text: q, tag: 'quiz · tap an answer', base: 16, roomW: 366, roomH: roomH, stageW: 390, options: opts);
    final plain = fit(q, roomH: 180);
    final withChips = quiz(180);
    expect(withChips.chipsHeight(opts), greaterThan(0));
    expect(withChips.fs, lessThanOrEqualTo(plain.fs));
    expect(withChips.chipFs, greaterThanOrEqualTo(withChips.tagFs));
    expect(quiz(400).chipsHeight(null), 0);
  });
}
