/// Not on the web: the app uses audioplayers (see sfx.dart).
class WebSfx {
  static bool get supported => false;
  static void preload(Iterable<String> names) {}
  static void play(String name, double volume) {}
}
