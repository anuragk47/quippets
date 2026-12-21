
import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../stage/pet_stage.dart' show paintPetPose;
import '../stage/wear.dart';

export '../stage/wear.dart' show wearPixels, WearPx, Wear;

/// The pet beside a personality in the sheet: the face that goes with it and,
/// for some, something to wear. Drawn on a 24×24-cell box: the sprite in the
/// middle with room above for a hat and room below for a chain.
class PersonalityFace extends StatelessWidget {
  final Pet pet;
  final String mood;
  final String? wear;
  final double size;
  const PersonalityFace(this.pet, {super.key, required this.mood, this.wear, this.size = 48});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _FacePainter(pet, mood, wear)),
      );
}

class _FacePainter extends CustomPainter {
  final Pet pet;
  final String mood;
  final String? wear;
  _FacePainter(this.pet, this.mood, this.wear);

  @override
  void paint(Canvas canvas, Size size) => paintPersonalityFace(canvas, size, pet, mood, wear);

  @override
  bool shouldRepaint(covariant _FacePainter old) => old.pet.id != pet.id || old.mood != mood || old.wear != wear;
}

/// Draws the pet, its face and what it wears into a [size] box.
void paintPersonalityFace(Canvas canvas, Size size, Pet pet, String mood, String? wear) {
  final cell = (size.width / 24).floorToDouble().clamp(1.0, 100.0).toDouble();
  final ox = ((size.width - cell * 24) / 2).roundToDouble() + cell * 4;
  final oy = ((size.height - cell * 24) / 2).roundToDouble() + cell * 5;
  paintPetPose(canvas, pet, cell, Offset(ox + cell * pet.gridW / 2, oy + cell * pet.gridH), mood, upright: true);
  if (wear == null) return;
  canvas.save();
  canvas.translate(ox, oy);
  for (final head in const [false, true]) {
    final pic = recordWear(pet, wear, cell, .3, head: head);
    canvas.drawPicture(pic);
    pic.dispose();
  }
  canvas.restore();
}

