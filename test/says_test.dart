import 'package:flutter_test/flutter_test.dart';
import 'package:quippets/core/lines.dart';

void main() {
  test('every kind of line is in exactly one personality', () {
    final all = personalities.expand((p) => p.cats).toList();
    expect(all.toSet().length, all.length);
    expect(all.toSet(), Cat.values.where((c) => c != Cat.random).toSet());
  });

  test('old saves still load, and picks save the same way every time', () {
    expect(Says.parse(null).isRandom, isTrue);
    expect(Says.parse('random').isRandom, isTrue);
    expect(Says.parse('pun').cats, {Cat.pun});
    expect(Says.parse('pun').encode(), 'pun');
    expect(const Says({Cat.fact, Cat.roast, Cat.take}).encode(), 'roast+take+fact');
    expect(Says.parse('fact+roast+take'), Says.parse('roast+take+fact'));
    expect(Says.parse('pun+nonsense').cats, {Cat.pun});
    expect(Says.random.encode(), 'random');
    expect(const Says({Cat.office, Cat.rap, Cat.pun}).encode(), 'pun+office+rap');
    expect(Says.parse('rap+office'), const Says({Cat.office, Cat.rap}));
  });

  test('labels name whole personalities, or say custom', () {
    expect(Says.random.label, 'Random');
    expect(const Says({Cat.pun}).label, 'Puns');
    expect(const Says({Cat.roast, Cat.take}).label, 'Sassy');
    expect(const Says({Cat.roast, Cat.take, Cat.fact, Cat.word, Cat.day}).label, 'Sassy + Brainy');
    expect(const Says({Cat.pun, Cat.take}).label, 'Puns + Hot takes');
    expect(const Says({Cat.roast, Cat.take, Cat.fact}).label, 'Sassy + Fun facts');
    expect(const Says({Cat.pun, Cat.take, Cat.fact}).label, 'Custom mix');
    expect(const Says({Cat.office}).label, 'Office memes');
    expect(const Says({Cat.rap, Cat.roast, Cat.take}).label, 'Sassy + Rap verses');
    expect(const Says({Cat.roast, Cat.take, Cat.pun, Cat.riddle, Cat.cheesy, Cat.pep}).label, 'Custom mix');
  });
}
