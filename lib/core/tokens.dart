import 'package:material_ui/material_ui.dart';

/// Colour tokens from the Foundations board.
class C {
  static const bg = Color(0xFF15112A);
  static const surface = Color(0xFF221C3C);
  static const raised = Color(0xFF2F2752);
  static const raisedPressed = Color(0xFF3A3066);
  static const bar = Color(0xFF1D1836);
  static const scrim = Color(0xCC0B0918);
  static const line = Color(0xFF4A4170);
  static const ink = Color(0xFFF4EFFC);
  static const mute = Color(0xFFA79FC4);
  static const accent = Color(0xFFFFCF4A);
  static const onAccent = Color(0xFF2A1A00);
  static const sky = Color(0xFF7CD4FF);
  static const onSky = Color(0xFF06263A);
  static const disabled = Color(0xFF3A3354);
  static const onDisabled = Color(0xFF8D86A8);
  static const error = Color(0xFFFF5C8A);
  static const titleShadow = Color(0xFF5B2A86);
  static const bubble = Color(0xFFF4EFFC);
  static const onBubble = Color(0xFF1A1430);
  static const onBubbleMute = Color(0xA61A1430);
  static const edge = Color(0x40000000);
  static const shadow = Color(0x55000000);

  /// Floating surfaces (a pet's card, the navigation pill, onboarding's
  /// footer) and sheets: their edge and the hard shadow under them.
  static const surfaceEdge = Color(0xFF3A3066);
  static const surfaceShadow = Color(0x59000000);
  static const quietEdge = Color(0xFF5D5288);
}

/// The corners shared by a pet's card, sheets, pop-ups and first-run tips.
const cardRadius = 32.0;

/// A surface that floats over the page.
BoxDecoration floating(double radius) => BoxDecoration(
      color: C.bar,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: C.surfaceEdge),
      boxShadow: const [BoxShadow(color: C.surfaceShadow, offset: Offset(0, 5))],
    );

const habitats = <String, String>{
  'land': 'Land',
  'sea': 'Sea',
  'sky': 'Sky',
  'space': 'Space',
  'snow': 'Snow',
};

Color habitatColor(String h) {
  switch (h) {
    case 'sea':
      return const Color(0xFF1D3760);
    case 'sky':
      return const Color(0xFF3A2C66);
    case 'space':
      return const Color(0xFF4A1F4F);
    case 'snow':
      return const Color(0xFF34405E);
    default:
      return const Color(0xFF25402F);
  }
}

/// Pixelify Sans is a variable font: weight goes through the wght axis,
/// not FontWeight, so the engine never fakes a bold on top of it.
TextStyle px(double size, {double w = 400, Color color = C.ink, double? height}) {
  // Numbers come from a digits-only Silkscreen cut; everything else falls
  // back to Pixelify.
  return TextStyle(
    fontFamily: w >= 600 ? 'QuippetsDigitsBold' : 'QuippetsDigits',
    fontFamilyFallback: const ['Pixelify'],
    fontSize: size,
    color: color,
    height: height,
    fontVariations: [FontVariation('wght', w)],
  );
}

/// Page headings ("All pets", "Settings", a pet's name): plain white, so
/// only the Quippets wordmark wears the yellow and the drop shadow.
TextStyle pageTitleStyle([double size = 28]) => px(size, w: 700, height: 1.05);

/// The Quippets wordmark and the onboarding hero titles.
TextStyle titleStyle(double size) => px(size, w: 700, color: C.accent, height: 1.05).copyWith(
      shadows: const [Shadow(color: C.titleShadow, offset: Offset(3, 3))],
    );

Color hex(String s) {
  var h = s.replaceAll('#', '');
  if (h.length == 6) h = 'FF$h';
  return Color(int.parse(h, radix: 16));
}
