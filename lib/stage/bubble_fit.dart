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

  const BubbleFit(this.fs, this.tagFs, this.pad, this.maxW, this.maxLines);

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
}) {
  final top = min(34.0, base + bubbleBoost(text.characters.length));
  final tagBase = max(10.0, (base * 0.72).roundToDouble());
  final tagFs = scaler.scale(tagBase);
  final tagP = TextPainter(text: TextSpan(text: tag, style: px(tagFs, w: 700)), textDirection: TextDirection.ltr, maxLines: 1)..layout();
  final tagH = tagP.height;
  tagP.dispose();

  BubbleFit at(double size, {int? maxLines}) {
    final fs = scaler.scale(size);
    final pad = scaler.scale((size + base) / 2);
    final maxW = min(roomW, min(stageW * 0.82, fs * 20));
    return BubbleFit(fs, tagFs, pad, maxW, maxLines);
  }

  double textHeight(BubbleFit f, {int? maxLines}) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: px(f.fs, w: 600, height: 1.3)),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: maxLines,
      ellipsis: maxLines == null ? null : '…',
    )..layout(maxWidth: max(1.0, f.maxW - f.pad * 1.7));
    final h = tp.height;
    tp.dispose();
    return h;
  }

  for (var size = top; size >= _floor; size -= 2) {
    final f = at(size);
    if (BubbleFit.heightFor(f.fs, f.pad, tagH, textHeight(f)) <= roomH) return f;
  }
  // Still too tall at the smallest size: keep as many lines as fit.
  final f = at(_floor);
  final lineH = f.fs * 1.3;
  final spare = roomH - BubbleFit.heightFor(f.fs, f.pad, tagH, 0);
  return at(_floor, maxLines: max(1, (spare / lineH).floor()));
}
