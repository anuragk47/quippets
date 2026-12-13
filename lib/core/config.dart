/// Store links for the 'Get the app' buttons. Leave null to show
/// 'Coming soon'. Fill these in when the apps go live (v1, v2).
class StoreLinks {
  /// The latest APK, published by the Android workflow to the
  /// android-latest release. When the Play Store listing is live, put its
  /// link here and set [androidIsApk] to false.
  static const String? android = 'https://github.com/anuragk47/quippets/releases/download/android-latest/quippets.apk';
  static const bool androidIsApk = true;
  static const String? ios = null; // e.g. 'https://apps.apple.com/app/id...'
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
