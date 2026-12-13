import 'dart:js_interop';

@JS('ppReady')
external JSFunction? get _ppReady;

/// Calls window.ppReady() from web/index.html, which fades the loader out.
void signalReady() {
  _ppReady?.callAsFunction();
}
