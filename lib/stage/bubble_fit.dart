import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/tokens.dart';

/// How much bigger than the base size a line's text starts, by its length.
/// Short lines ("Meow!") get big text; long ones (facts, history) start
/// near the base and only shrink if they still don't fit.
/// The Android widget uses the same length steps (WidgetRenderer.kt).
double bubbleBoost(int length) {
  if (length <= 20) return 10;
  if (length <= 45) return 6;
  if (length <= 90) return 4;
  return 2;
}

/// Line text size on the home-screen widget (and onboarding's preview of
/// it), by length. Keep in step with WidgetRenderer.kt, which also shrinks
/// a line further, down to 12, when it doesn't fit.
double widgetLineSize(String text) {
  final n = text.characters.length;
  if (n <= 20) return 20;
  if (n <= 45) return 17;
  if (n <= 90) return 15;
  return 14;
}

/// The size a speech bubble settles on.
class BubbleFit {
  /// Line text size, already scaled for the phone's font-size setting.
  final double fs;

  /// Tag ("puns", "fun fact") size, scaled too.
  final double tagFs;

  /// Padding, corner and tail unit: between the base and [fs], so a big
  /// short line doesn't get a huge empty bubble.
  final double pad;

  /// Bubble width limit.
  final double maxW;

  /// Only set when even the smallest size doesn't fit: cut with "…".
  final int? maxLines;

  /// Quiz answer buttons: text size, padding and gaps.
  double get chipFs => max(tagFs, (fs * 0.8).roundToDouble());
  double get chipPadH => chipFs * 0.6;
  double get chipPadV => chipFs * 0.3;
  double get chipGap => chipFs * 0.5;
  double get chipsTop => fs * 0.45;

  /// Height of the whole bubble, tail included, at this size.
  final double height;

  const BubbleFit(this.fs, this.tagFs, this.pad, this.maxW, this.maxLines, [this.height = 0]);

  /// Width the line and the answer buttons can use inside the bubble.
  double get innerW => max(1.0, maxW - pad * 1.7);

  /// How tall the answer buttons are, wrapped into rows like the Wrap on the
  /// pet page lays them out (each button: its text, padding, a 2px border
  /// all round and a 3px shadow below).
  double chipsHeight(List<String>? options) {
    if (options == null || options.isEmpty) return 0;
    final w = innerW;
    final rows = <double>[]; // height of each row
    var rowW = 0.0, rowH = 0.0;
    for (final o in options) {
      final tp = TextPainter(text: TextSpan(text: o, style: px(chipFs, w: 700, height: 1.2)), textAlign: TextAlign.center, textDirection: TextDirection.ltr)
        ..layout(maxWidth: max(1.0, w - chipPadH * 2 - 4));
      final cw = tp.width + chipPadH * 2 + 4, ch = tp.height + chipPadV * 2 + 4 + 3;
      tp.dispose();
      if (rowW > 0 && rowW + chipGap + cw > w) {
        rows.add(rowH);
        rowW = 0;
        rowH = 0;
      }
      rowW += (rowW > 0 ? chipGap : 0) + cw;
      rowH = max(rowH, ch);
    }
    rows.add(rowH);
    return chipsTop + rows.fold(0.0, (a, b) => a + b) + chipGap * 0.9 * (rows.length - 1);
  }

  /// Height of the whole bubble, tail included, for [textH] and [tagH].
  static double heightFor(double fs, double pad, double tagH, double textH) => pad * 0.45 + tagH + fs * 0.12 + textH + pad * 0.6 + pad * 0.5;
}

const double _floor = 12;

/// Picks the biggest text size for [text] that fits in [roomW] x [roomH]:
/// starts at [base] + [bubbleBoost] and steps down 2px at a time (Pixelify
/// is crisper at even sizes), never below 12px. [stageW] is the pet stage
/// width (the bubble is at most 82% of it).
BubbleFit fitBubble({
  required String text,
  required String tag,
  required double base,
  required double roomW,
  required double roomH,
  required double stageW,
  TextScaler scaler = TextScaler.noScaling,
  List<String>? options,
  double? maxSize,
}) {
  final top = min(maxSize ?? 34.0, min(34.0, base + bubbleBoost(text.characters.length)));
  // A quiz bubble may be a little wider, so its buttons fit on fewer rows.
  final quiz = options != null;
  final tagBase = max(10.0, (base * 0.72).roundToDouble());
  final tagFs = scaler.scale(tagBase);
  final tagP = TextPainter(text: TextSpan(text: tag, style: px(tagFs, w: 700)), textDirection: TextDirection.ltr, maxLines: 1)..layout();
  final tagH = tagP.height;
  tagP.dispose();

  BubbleFit at(double size, {int? maxLines}) {
    final fs = scaler.scale(size);
    final pad = scaler.scale((size + base) / 2);
    final maxW = min(roomW, quiz ? min(stageW * 0.92, fs * 26) : min(stageW * 0.82, fs * 20));
    return BubbleFit(fs, tagFs, pad, maxW, maxLines);
  }

  double textHeight(BubbleFit f, {int? maxLines}) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: px(f.fs, w: 600, height: 1.3)),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: maxLines,
      ellipsis: maxLines == null ? null : '…',
    )..layout(maxWidth: f.innerW);
    final h = tp.height;
    tp.dispose();
    return h;
  }

  BubbleFit sized(BubbleFit f, double h) => BubbleFit(f.fs, f.tagFs, f.pad, f.maxW, f.maxLines, h);
  for (var size = top; size >= _floor; size -= 2) {
    final f = at(size);
    final h = BubbleFit.heightFor(f.fs, f.pad, tagH, textHeight(f) + f.chipsHeight(options));
    if (h <= roomH || size - 2 < _floor && maxSize != null) return sized(f, h);
  }
  // Still too tall at the smallest size: keep as many lines as fit.
  final f = at(_floor);
  final lineH = f.fs * 1.3;
  final spare = roomH - BubbleFit.heightFor(f.fs, f.pad, tagH, f.chipsHeight(options));
  final cut = at(_floor, maxLines: max(1, (spare / lineH).floor()));
  return sized(cut, BubbleFit.heightFor(cut.fs, cut.pad, tagH, textHeight(cut, maxLines: cut.maxLines) + cut.chipsHeight(options)));
}
