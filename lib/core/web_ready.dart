// Tells the web page's pixel loader that the app is ready to show.
// A no-op on Android and iOS.
export 'web_ready_stub.dart' if (dart.library.js_interop) 'web_ready_web.dart';
