/// Store links for the 'Get the app' buttons. Leave null to show
/// 'Coming soon'. Fill these in when the apps go live (v1, v2).
class StoreLinks {
  static const String? android = null; // e.g. 'https://play.google.com/store/apps/details?id=...'
  static const String? ios = null; // e.g. 'https://apps.apple.com/app/id...'
}

/// Interaction tuning. Changing these changes the feel everywhere.
class Tuning {
  static const burstTaps = 5; // taps on the same pet...
  static const burstWindowMs = 1700; // ...within this window = pixel burst
  static const comboGapMs = 1000; // boops closer than this build a combo
  static const comboEvery = 10; // celebrate every N combo boops
  static const sleepAfterMs = 30000; // idle time before a pet dozes off
}
