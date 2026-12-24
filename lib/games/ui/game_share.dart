import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/models.dart';
import '../../core/share_image.dart';
import '../../core/tokens.dart';
import '../../ui/kit.dart';
import '../../ui/share_card.dart' show paintShareFooter, shareCardSize;
import 'game_kit.dart';

/// Draws the middle of a game's shared picture into [box]. Never the answer.
typedef GamePicture = void Function(Canvas canvas, Rect box);

/// The picture of a finished game, 4:5 like the pets' own: the game, the day,
/// how it went, and the pet you played with.
Future<Uint8List> renderGameCard({
  required String title,
  required String day,
  required String score,
  required Pet pet,
  required String name,
  required String mood,
  required GamePicture picture,
}) async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec, Offset.zero & shareCardSize);
  c.drawRect(Offset.zero & shareCardSize, Paint()..color = C.bg);
  final panel = Rect.fromLTWH(54, 54, shareCardSize.width - 108, 1040);
  c.drawRRect(RRect.fromRectAndRadius(panel, const Radius.circular(44)), Paint()..color = G.card);

  void text(String t, double size, double w, Color color, double y) {
    var s = size;
    TextPainter tp() => TextPainter(text: TextSpan(text: t, style: px(s, w: w, color: color, height: 1.1)), textDirection: TextDirection.ltr)..layout();
    var p = tp();
    while (p.width > panel.width - 96 && s > 20) {
      p.dispose();
      s -= 2;
      p = tp();
    }
    p.paint(c, Offset(panel.center.dx - p.width / 2, y));
    p.dispose();
  }

  text(title, 76, 700, C.accent, panel.top + 48);
  text('$day · $score', 42, 400, C.ink, panel.top + 146);
  const petSize = 224.0;
  picture(c, Rect.fromLTRB(panel.left + 90, panel.top + 236, panel.right - 90, panel.bottom - petSize - 70));
  paintMood(c, Rect.fromLTWH(panel.center.dx - petSize / 2, panel.bottom - petSize - 34, petSize, petSize), pet, mood);
  paintShareFooter(c, name, name != pet.name ? 'the ${pet.name}' : null);

  final img = await rec.endRecording().toImage(shareCardSize.width.toInt(), shareCardSize.height.toInt());
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return data!.buffer.asUint8List();
}

/// "Share your result": shows the picture, then hands it to the system's
/// share sheet. It's drawn while the sheet opens, so the tap on Share can
/// share straight away (iPhones insist on that).
Future<void> showShareSheet(
  BuildContext context, {
  required String title,
  required String note,
  required Future<Uint8List> picture,
  required String fileName,
  required String message,
  String link = ShareLinks.app,
}) {
  var busy = false;
  return showPxSheet<void>(
    context,
    title: title,
    body: (ctx) => FutureBuilder<Uint8List>(
      future: picture,
      builder: (ctx, snap) {
        final png = snap.data;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * .44),
              child: AspectRatio(
                aspectRatio: shareCardSize.width / shareCardSize.height,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: png == null
                      ? ColoredBox(color: G.card, child: Center(child: Text(snap.hasError ? 'Couldn’t draw it' : '···', style: px(16, color: G.mute))))
                      : Image.memory(png, filterQuality: FilterQuality.medium, gaplessPlayback: true, semanticLabel: 'The picture you’re sharing'),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(note, style: px(14, color: G.mute, height: 1.35)),
        ]);
      },
    ),
    footer: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Builder(
        builder: (button) => PrimaryButton('Share picture', onTap: () async {
          if (busy) return;
          busy = true;
          final box = button.findRenderObject() as RenderBox?;
          final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
          try {
            final png = await picture;
            final res = await shareImage(png, fileName: fileName, text: '$message $link', link: link, origin: origin, retryOnTap: true);
            if (!ctx.mounted) return;
            switch (res) {
              case ShareOutcome.shared:
                Navigator.of(ctx).pop();
              case ShareOutcome.downloaded:
                toast(ctx, 'Picture saved and link copied. Share away!');
                Navigator.of(ctx).pop();
              case ShareOutcome.needsTap:
                toast(ctx, 'It’s ready. Tap Share once more.');
              case ShareOutcome.cancelled:
                break;
            }
          } catch (e) {
            if (kDebugMode) debugPrint('share failed: $e');
            if (ctx.mounted) toast(ctx, 'Couldn\'t share right now. Try again?');
          } finally {
            busy = false;
          }
        }),
      ),
      const SizedBox(height: 10),
      SecondaryButton('Not now', onTap: () => Navigator.of(ctx).pop()),
    ]),
  );
}
