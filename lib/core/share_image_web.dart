import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui';

import 'package:web/web.dart' as web;

import 'share_image.dart' show ShareOutcome;

Future<ShareOutcome> shareImage(Uint8List png,
    {required String fileName, required String text, required String link, Rect? origin, bool retryOnTap = false}) async {
  final file = web.File([png.toJS].toJS, fileName, web.FilePropertyBag(type: 'image/png'));
  final data = web.ShareData(files: [file].toJS, text: text);
  var can = false;
  try {
    can = web.window.navigator.canShare(data);
  } catch (_) {
    can = false; // older browsers have no canShare
  }
  if (can) {
    try {
      await web.window.navigator.share(data).toDart;
      return ShareOutcome.shared;
    } catch (e) {
      if ('$e'.contains('AbortError')) return ShareOutcome.cancelled;
      if (retryOnTap && '$e'.contains('NotAllowedError')) return ShareOutcome.needsTap;
      // Anything else (e.g. NotAllowedError): fall through to download.
    }
  }

  // Desktop browsers mostly can't share pictures: save it and copy the link.
  final blob = web.Blob([png.toJS].toJS, web.BlobPropertyBag(type: 'image/png'));
  final url = web.URL.createObjectURL(blob);
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName
    ..style.display = 'none';
  web.document.body!.appendChild(a);
  a.click();
  a.remove();
  Timer(const Duration(seconds: 5), () => web.URL.revokeObjectURL(url));
  try {
    await web.window.navigator.clipboard.writeText(link).toDart;
  } catch (_) {}
  return ShareOutcome.downloaded;
}
