import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../stage/pet_stage.dart';

/// Where everything goes for a window size: the navigation pill, and on a
/// pet's page the pet, its card and its habitat's floor.
///
/// Three arrangements:
/// - stacked (phones, tablets, desktop): pill at the bottom, the card above
///   it, the pet above the card, all centred;
/// - closed iPhone Duo: the same, with the pill on the right;
/// - beside (open iPhone Duo, phones on their side): the pet on the left,
///   the card on the right, the pill on the right edge.
///
/// iPhone Duo keeps a strip down its right side for the camera, the time and
/// its status mark, and reports it as a right safe area (see [hasStrip]). The
/// pill goes in that strip, under the status, where iOS puts its own bars.
///
/// The pet stands just above its card: lower when the card has no row under
/// Personality ([low]), higher when it does. Its size and the floor depend
/// only on the window, so nothing else changes with the card.
@immutable
class PetLayout {
  final Size size;

  /// The navigation pill is on the right edge instead of the bottom.
  final bool side;

  /// The pet stands left of the card instead of above it.
  final bool beside;

  /// The pill shows names next to its icons (iPad, desktop).
  final bool labels;

  /// The web shows Android and iOS buttons at the top right (900 and up).
  /// Narrower web windows get "Get the app" instead.
  final bool storeButtons;

  /// The pill's distance from the bottom, and from the right when [side].
  /// [navTop]: a pill on the right never reaches above this.
  final double navBottom, navRight, navTop;

  /// Space on the right taken by the pill, for pages that scroll. On top of
  /// the safe area, which those pages already keep clear of.
  final double listRight;

  /// The card.
  final double cardLeft, cardWidth, cardBottom;

  /// The pet: feet above the bottom, sprite size, and its middle.
  final double feet, pet, centerX;

  /// How much lower the pet stands when the card has no extra row.
  final double low;

  /// Where the pet's speech may start, from the top.
  final double top;

  /// The floor's edge, as a fraction of the height.
  final double horizon;

  const PetLayout._({
    required this.size,
    required this.side,
    required this.beside,
    required this.labels,
    required this.storeButtons,
    required this.navBottom,
    required this.navRight,
    required this.navTop,
    required this.listRight,
    required this.cardLeft,
    required this.cardWidth,
    required this.cardBottom,
    required this.feet,
    required this.pet,
    required this.centerX,
    required this.low,
    required this.top,
    required this.horizon,
  });

  static const sideNavSpace = 90.0;

  /// iPhone Duo's strip for its camera and status: 84 wide, or a little more.
  /// The notch or island of an iPhone on its side takes about 60.
  static bool hasStrip(EdgeInsets pad) => pad.right >= 72;

  /// Where the camera, time and status mark in the strip end.
  static const stripTop = 160.0;

  /// The card's row under Personality, with the space above it.
  static const extraRow = 60.0;
  static double navHeight(bool labels) => labels ? 74 : 62;

  /// Space at the end of lists, so the last row can clear the pill.
  double get listBottom => side ? 24 : navBottom + navHeight(labels) + 30;

  /// Where the pet stands: [down] is 0 above a card with an extra row (add to
  /// home screen, get the app, adopt), 1 above one without, or in between.
  StageFrame frameAt(double down) => StageFrame(feet: feet - low * down, pet: pet, centerX: centerX, top: top, horizon: horizon);

  static double _snap(double v) => (v / 16).floorToDouble() * 16;

  /// [pad] is the system's safe area, [textScale] the person's text size.
  factory PetLayout.of(Size size, {EdgeInsets pad = EdgeInsets.zero, double textScale = 1, bool web = false}) {
    final w = size.width, h = size.height;
    final beside = w > h * 1.3 && h < (web ? 600 : 740);
    final closed = !web && !beside && w >= 440 && w < 600 && h < 720;
    final side = beside || closed;
    final labels = !side && w >= (web ? 900 : 740);

    // Gesture bars fit under the pill; a tall system bar pushes it up.
    final lift = pad.bottom > 40 ? pad.bottom - 16 : 0.0;
    final navBottom = (beside ? 20.0 : 24.0) + lift;
    final strip = !web && side && hasStrip(pad);
    final navRight = strip ? (pad.right - navHeight(false)) / 2 : 8 + pad.right;
    // From the right edge: the pill (or the whole strip) and a gap.
    final taken = strip ? max(sideNavSpace, pad.right + 6) : sideNavSpace + pad.right;

    // The card grows a little with the person's text size.
    final grow = (textScale - 1).clamp(0.0, .3) * 110;

    final double cardWidth, cardLeft, cardBottom, centerX;
    if (beside) {
      cardWidth = min(368.0, w * .42);
      cardLeft = w - taken - cardWidth;
      cardBottom = 20 + lift;
      centerX = pad.left + (cardLeft - 18 - pad.left) / 2;
    } else if (closed) {
      cardLeft = pad.left + 16;
      cardWidth = min(360.0, w - taken - cardLeft);
      cardBottom = 20 + lift;
      centerX = cardLeft + cardWidth / 2;
    } else {
      cardWidth = w < 600 ? min(344.0, w - 32) : 400;
      cardLeft = (w - cardWidth) / 2;
      cardBottom = navBottom + navHeight(labels) + (labels ? 14 : 12);
      centerX = w / 2;
    }

    final top = web ? 56.0 : pad.top + 8;
    var cap = 176.0;
    var low = 0.0; // beside the card, or above a fold, it stays put
    double feet;
    if (beside) {
      feet = h >= 600 ? 130 : 48;
      if (h < 600) cap = min(cap, max(96, _snap(h * .42)));
    } else if (closed) {
      feet = 250 + grow;
      cap = 160;
      low = extraRow;
    } else {
      feet = (labels ? 348.0 : 336.0) + grow;
      if (labels) cap = w >= 1200 && h >= 850 ? 256 : 240;
      if (labels && h > w && h > 1000) feet += ((h - 900) * .34).clamp(0.0, 110.0);
      // iPhone Duo held upright: the pet stands on the top half, above the fold.
      final upright = !web && w >= 600 && w < 740 && h / w > 1.35 && h / w < 1.5;
      if (upright) feet = max(feet, h / 2 + 12);
      if (!upright) low = extraRow;
    }
    if (!beside) feet += lift;

    // Leave room above the pet for a quiz; on short screens settle for less
    // (a long quiz then comes down over the pet a little).
    final room = h - top - feet;
    final pet = min(cap, max(96.0, max(_snap(room - 190), min(160.0, _snap(room - 135)))));
    final ground = max(feet + 20, h * (beside ? .25 : .38));

    return PetLayout._(
      size: size,
      side: side,
      beside: beside,
      labels: labels,
      storeButtons: web && w >= 900,
      navBottom: navBottom,
      navRight: navRight,
      navTop: strip ? stripTop : 8,
      listRight: side ? taken - pad.right : 0,
      cardLeft: cardLeft,
      cardWidth: cardWidth,
      cardBottom: cardBottom,
      feet: feet,
      pet: pet,
      centerX: centerX,
      low: low,
      top: top,
      horizon: 1 - ground / h,
    );
  }

  /// The person's text size, as a factor, capped where layouts still hold.
  static double textScaleOf(BuildContext context) => (MediaQuery.textScalerOf(context).scale(24) / 24).clamp(1.0, 1.3);
}
