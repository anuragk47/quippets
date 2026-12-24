import 'package:flutter_test/flutter_test.dart';
import 'package:quippets/core/state.dart';

void main() {
  test('boop counts go short from 10,000, rounded down', () {
    const want = {
      0: '0',
      1234: '1234',
      9999: '9999',
      10000: '10k',
      10099: '10k',
      12345: '12.3k',
      99999: '99.9k',
      100000: '100k',
      123999: '123k',
      999999: '999k',
      1000000: '1M',
      1250000: '1.2M',
    };
    want.forEach((n, s) => expect(shortCount(n), s, reason: '$n'));
  });
}
