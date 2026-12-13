import 'lines.dart';
import 'registry.dart';
import 'state.dart';

/// App-wide services, created once at boot (see main.dart).
class Pp {
  static late PetRegistry reg;
  static late LineLibrary lib;
  static late AppState state;
  static late LinePicker picker;
}
