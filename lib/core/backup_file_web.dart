import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

bool get backupSupported => true;

/// Downloads [text] as a file called [name].
Future<bool> saveTextFile(String name, String text) async {
  final blob = web.Blob([text.toJS].toJS, web.BlobPropertyBag(type: 'application/json'));
  final url = web.URL.createObjectURL(blob);
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = name
    ..style.display = 'none';
  web.document.body!.appendChild(a);
  a.click();
  a.remove();
  Timer(const Duration(seconds: 2), () => web.URL.revokeObjectURL(url));
  return true;
}

/// Opens the file picker and returns the chosen file's text, or null if the
/// person cancels.
Future<String?> pickTextFile() {
  final done = Completer<String?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = '.json,application/json';
  input.addEventListener(
    'change',
    ((web.Event _) async {
      final f = input.files?.item(0);
      if (f == null) {
        if (!done.isCompleted) done.complete(null);
        return;
      }
      try {
        final t = await f.text().toDart;
        if (!done.isCompleted) done.complete(t.toDart);
      } catch (e) {
        if (!done.isCompleted) done.completeError(e);
      }
    }).toJS,
  );
  input.addEventListener(
    'cancel',
    ((web.Event _) {
      if (!done.isCompleted) done.complete(null);
    }).toJS,
  );
  input.click();
  return done.future;
}
