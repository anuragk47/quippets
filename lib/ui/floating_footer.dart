import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/tokens.dart';

/// Fades the end of a scrolling page into its background, under whatever
/// floats at the bottom.
class BottomFade extends StatelessWidget {
  const BottomFade({super.key});

  @override
  Widget build(BuildContext context) => const IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x0015112A), C.bg], stops: [0, .7]),
          ),
          child: SizedBox.expand(),
        ),
      );
}

/// Onboarding's buttons: they float over the bottom of the page, as wide as
/// the navigation pill, while the page scrolls underneath and fades out.
class FloatingFooter extends StatelessWidget {
  final double height;
  final Widget child;
  const FloatingFooter({super.key, required this.height, required this.child});

  static double _gap(BuildContext context) {
    final b = MediaQuery.viewPaddingOf(context).bottom;
    return b > 40 ? b + 8 : 24;
  }

  /// Space the page needs at its end to clear a footer this tall.
  static double space(BuildContext context, double height) => height + _gap(context) + 24;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final gap = _gap(context);
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: height + gap + 44,
      child: Stack(children: [
        const Positioned.fill(child: BottomFade()),
        Positioned(
          left: 0,
          right: 0,
          bottom: gap,
          child: Center(heightFactor: 1, child: SizedBox(width: w < 600 ? min(344, w - 32) : 400, child: child)),
        ),
      ]),
    );
  }
}
