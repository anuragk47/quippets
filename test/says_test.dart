import 'package:flutter_test/flutter_test.dart';
import 'package:quippets/core/lines.dart';
import 'package:quippets/core/state.dart';

void main() {
  test('every kind of line but Sounds is in exactly one personality', () {
    final all = personalities.expand((p) => p.cats).toList();
    expect(all.toSet().length, all.length);
    expect(all.toSet(), Cat.values.where((c) => c != Cat.random && c != Cat.sound).toSet());
  });

  test('old saves still load, and picks save the same way every time', () {
    expect(Says.parse(null).isRandom, isTrue);
    expect(Says.parse('random').isRandom, isTrue);
    expect(Says.parse('pun').cats, {Cat.pun});
    expect(Says.parse('pun').encode(), 'pun');
    expect(const Says({Cat.fact, Cat.roast, Cat.take}).encode(), 'roast+take+fact');
    expect(Says.parse('fact+roast+take'), Says.parse('roast+take+fact'));
    expect(Says.parse('pun+nonsense').cats, {Cat.pun});
    expect(Says.parse('sound').isRandom, isTrue);
    expect(Says.parse('sound+pun').cats, {Cat.pun});
    expect(Says.random.encode(), 'random');
    expect(const Says({Cat.office, Cat.rap, Cat.pun}).encode(), 'pun+office+rap');
    expect(Says.parse('rap+office'), const Says({Cat.office, Cat.rap}));
  });

  test('labels name whole personalities, or say custom', () {
    expect(Says.random.label, 'Random');
    expect(const Says({Cat.roast, Cat.take}).label, 'Sassy');
    expect(const Says({Cat.rap}).label, 'Rapper');
    expect(const Says({Cat.office}).label, 'Corporate buddy');
    expect(const Says({Cat.roast, Cat.take, Cat.fact, Cat.word, Cat.day, Cat.quiz}).label, 'Sassy + Brainy');
    expect(const Says({Cat.fact, Cat.word, Cat.day}).label, 'Custom');
    expect(const Says({Cat.office, Cat.rap}).label, 'Corporate buddy + Rapper');
    expect(const Says({Cat.pun}).label, 'Custom');
    expect(const Says({Cat.pun, Cat.take}).label, 'Custom');
    expect(const Says({Cat.roast, Cat.take, Cat.fact}).label, 'Custom');
    expect(const Says({Cat.rap, Cat.roast, Cat.take}).label, 'Sassy + Rapper');
    expect(const Says({Cat.roast, Cat.take, Cat.pun, Cat.riddle, Cat.cheesy, Cat.pep}).label, 'Custom');
  });

  test('pets on all of Brainy get the quiz once', () {
    expect(withQuiz('fact+word+day'), 'fact+word+day+quiz');
    expect(Says.parse(withQuiz('fact+word+day')).label, 'Brainy');
    expect(withQuiz('roast+take+fact+word+day'), 'roast+take+fact+word+day+quiz');
    expect(withQuiz('fact+word+day+quiz'), 'fact+word+day+quiz');
    expect(withQuiz('fact+word'), 'fact+word');
    expect(withQuiz('random'), 'random');
  });
}
