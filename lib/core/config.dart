/// Store links for the 'Get the app' buttons.
class StoreLinks {
  /// The Play Store listing, public since 1 Jan 2027.
  static const String android = 'https://play.google.com/store/apps/details?id=com.anuragk.quippets';

  /// The App Store listing, live since 30 Dec 2026. No country in the link:
  /// iPhones and iPads open their own store; browsers may show the US page.
  static const String? ios = 'https://apps.apple.com/app/id6852423617';

  /// Settings > About the app > "Rate on Play Store". Opens the Play Store
  /// app straight on Quippets; [android] is the fallback if it can't.
  static const String androidRate = 'market://details?id=com.anuragk.quippets';

  /// "Rate on App Store": the listing with the review box open. Null (and the
  /// button hidden on iOS) if [ios] is null.
  static String? get iosRate => ios == null ? null : '$ios?action=write-review';
}

/// Where shared pictures point people.
class ShareLinks {
  static const app = 'https://anuragk47.github.io/quippets/';
  static const display = 'anuragk47.github.io/quippets'; // printed on the card
}

/// Interaction tuning. Changing these changes the feel everywhere.
class Tuning {
  static const burstTaps = 5; // taps on the same pet...
  static const burstWindowMs = 1700; // ...within this window = pixel burst
  static const comboGapMs = 1000; // boops closer than this build a combo
  static const comboEvery = 10; // celebrate every N combo boops
  static const sleepAfterMs = 30000; // idle time before a pet dozes off
}
