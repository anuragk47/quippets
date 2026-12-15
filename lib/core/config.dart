/// Store links for the 'Get the app' buttons. Leave null to show
/// 'Coming soon'. Fill these in when the apps go live (v1, v2).
class StoreLinks {
  /// The Play Store listing. Used once [androidBeta] is false.
  static const String android = 'https://play.google.com/store/apps/details?id=com.anuragk.quippets';

  /// While Quippets is in closed testing on Google Play, the Android button
  /// opens a sheet with the two steps to join the test instead of the
  /// listing (which only testers can see). Set to false on launch day.
  static const bool androidBeta = true;

  /// Step 1: the Google Group whose members are the closed-test testers.
  static const String androidTesterGroup = 'https://groups.google.com/g/quippetstesters';

  /// Step 2: the closed test's opt-in page (Play Console > Closed testing >
  /// Testers > How testers join your test).
  static const String androidOptIn = 'https://play.google.com/apps/testing/com.anuragk.quippets';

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
