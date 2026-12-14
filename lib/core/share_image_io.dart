import 'dart:typed_data';
import 'dart:ui';

import 'package:share_plus/share_plus.dart';

import 'share_image.dart' show ShareOutcome;

Future<ShareOutcome> shareImage(Uint8List png,
    {required String fileName, required String text, required String link, Rect? origin, bool retryOnTap = false}) async {
  final r = await SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(png, mimeType: 'image/png', name: fileName)],
    fileNameOverrides: [fileName],
    text: text,
    sharePositionOrigin: origin,
  ));
  return r.status == ShareResultStatus.dismissed ? ShareOutcome.cancelled : ShareOutcome.shared;
}
