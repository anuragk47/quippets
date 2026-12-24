import 'dart:async';

import 'package:flutter/widgets.dart';

/// Which puzzle belongs to which date.
///
/// Day 1 is [launch]. A day number comes from the calendar date alone (never
/// from hours), so clocks going forward or back can't skip or repeat a day,
/// and everyone on the same date gets the same number.
abstract class GameDay {
  /// Day 1. Never change this once the games are out: it would move every
  /// puzzle to another date.
  static final DateTime launch = DateTime.utc(2026, 12, 24);

  /// The phone's clock. Tests set their own.
  static DateTime Function() clock = DateTime.now;

  static int numberOf(DateTime date) => DateTime.utc(date.year, date.month, date.day).difference(launch).inDays + 1;

  /// Today's number.
  static int today() => asked(Uri.base) ?? numberOf(clock());

  /// `?day=5` in the address shows another day, for testing. Only when the
  /// site runs on this computer: on the real one it would give answers away.
  static int? asked(Uri u) => const {'localhost', '127.0.0.1'}.contains(u.host) ? int.tryParse(u.queryParameters['day'] ?? '') : null;

  /// The row of a list of [length] puzzles for a day. After the last one the
  /// list starts again.
  static int row(int day, int length) => (day - 1) % length;

  /// How long until the date changes here.
  static Duration untilMidnight(DateTime now) => DateTime(now.year, now.month, now.day + 1).difference(now);

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  /// "24 Dec", for sharing.
  static String label(int day) {
    final d = launch.add(Duration(days: day - 1));
    return '${d.day} ${_months[d.month - 1]}';
  }
}

/// Today's day number, kept right while the app is open: checked at midnight
/// and whenever the app comes back to the front.
class Today extends ValueNotifier<int> with WidgetsBindingObserver {
  Today._() : super(GameDay.today());
  static final Today i = Today._();

  Timer? _timer;
  bool _watching = false;

  void watch() {
    if (_watching) return;
    _watching = true;
    WidgetsBinding.instance.addObserver(this);
    check();
  }

  void check() {
    value = GameDay.today();
    if (!_watching) return;
    _timer?.cancel();
    // A second late, so the date has surely changed.
    _timer = Timer(GameDay.untilMidnight(GameDay.clock()) + const Duration(seconds: 1), check);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) check();
  }
}
