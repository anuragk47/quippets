import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/app.dart';
import '../core/config.dart';
import '../core/lines.dart';
import '../core/models.dart';
import '../core/share_image.dart';
import '../core/tokens.dart';
import '../stage/scene.dart';
import 'kit.dart';

/// Share card: 4:5 portrait, 1080 × 1350.
const _cardW = 1080.0;
const _cardH = 1350.0;

/// The link a share points to. Opens the shared pet for whoever taps it.
String shareLink(Pet pet) => '${ShareLinks.app}?pet=${pet.id}';

/// The pet in a shared link (?pet=fox), handed out once per visit and only
/// if that pet exists and is showing right now.
bool _sharedTaken = false;
Pet? takeSharedPet() {
  if (!kIsWeb || _sharedTaken) return null;
  _sharedTaken = true;
  final id = Uri.base.queryParameters['pet'];
  if (id == null) return null;
  final now = DateTime.now();
  return Pp.reg.visible(now, Pp.state.adopted.toSet()).where((p) => p.id == id).firstOrNull;
}

/// The last line each pet said on its page (null = hasn't said anything yet).
final Map<String, ValueNotifier<Line?>> _lastLines = {};
ValueNotifier<Line?> lastLineOf(String petId) => _lastLines.putIfAbsent(petId, () => ValueNotifier<Line?>(null));

/// Draws the share card: the pet in its habitat with its speech bubble,
/// its name, and the Quippets wordmark with the link.
Future<Uint8List> renderShareCard(Pet pet, String name, Line line) async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec, const Rect.fromLTWH(0, 0, _cardW, _cardH));
  c.drawRect(const Rect.fromLTWH(0, 0, _cardW, _cardH), Paint()..color = C.bg);

  // ---- Stage panel ----
  const panel = Rect.fromLTWH(54, 54, _cardW - 108, 1040);
  final size = panel.size;
  c.save();
  c.clipRRect(RRect.fromRectAndRadius(panel, const Radius.circular(44)));
  c.translate(panel.left, panel.top);
  final daylight = sceneDaylight();
  final scene = SceneFx()
    ..rasterize = false
    ..step(0, 0, size, pet.habitat, .74, true, daylight);
  scene.paint(c, size, pet.habitat, daylight, 0, reduce: true);

  // Pet, standing where it stands on its page.
  final cell = max(3.0, (min(size.height * 0.42, size.width * 0.46) / 16).floorToDouble());
  final sw = cell * pet.gridW, sh = cell * pet.gridH;
  final pivot = Offset(size.width / 2, size.height - max(18.0, size.height * 0.09));
  final paint = Paint()..isAntiAlias = false;
  paint.color = C.shadow;
  c.drawOval(Rect.fromCenter(center: Offset(pivot.dx, pivot.dy + 4), width: sw * .62, height: max(6.0, sw * .075)), paint);
  final ox = (pivot.dx - sw / 2).roundToDouble(), oy = (pivot.dy - sh).roundToDouble();
  for (final px_ in pet.cells) {
    paint.color = px_.color;
    c.drawRect(Rect.fromLTWH(ox + px_.x * cell, oy + px_.y * cell, cell, cell), paint);
  }

  // Speech bubble with a tail, just above the pet's head.
  final riddle = line.answer != null;
  final text = line.text;
  final fs = text.length > 160 ? 36.0 : (text.length > 90 ? 42.0 : 48.0);
  final tagFs = (fs * 0.66).roundToDouble();
  final maxBubbleW = size.width * 0.84;
  final padH = fs * 0.85, padT = fs * 0.5, padB = fs * 0.62;
  TextPainter tp(String t, TextStyle st, double maxW, {TextAlign align = TextAlign.center}) =>
      TextPainter(text: TextSpan(text: t, style: st), textAlign: align, textDirection: TextDirection.ltr)..layout(maxWidth: maxW);
  final innerMax = maxBubbleW - padH * 2;
  final tag = tp(riddle ? 'riddle' : line.tag, px(tagFs, w: 700, color: C.onBubbleMute), innerMax - tagFs);
  final body = tp(text, px(fs, w: 600, color: C.onBubble, height: 1.3), innerMax);
  final hint = riddle ? tp('Answer in Quippets', px(tagFs, w: 700, color: C.onBubbleMute), innerMax) : null;
  final dot = tagFs * 0.55, dotGap = tagFs * 0.45;
  final tagRowW = dot + dotGap + tag.width;
  final innerW = [tagRowW, body.width, hint?.width ?? 0].reduce(max);
  final bw = innerW + padH * 2;
  final bh = padT + tag.height + fs * 0.15 + body.height + (hint != null ? fs * 0.35 + hint.height : 0) + padB;
  final tailH = fs * 0.55, tailW = fs * 1.0;
  final gap = 32 * (sw / 160) + 8;
  final bottom = max(oy - gap - tailH, 36 + bh);
  final bubble = Rect.fromLTWH((size.width - bw) / 2, bottom - bh, bw, bh);
  final r = Radius.circular(fs * 0.6);
  c.drawRRect(RRect.fromRectAndRadius(bubble.shift(const Offset(0, 8)), r), Paint()..color = C.edge);
  c.drawRRect(RRect.fromRectAndRadius(bubble, r), Paint()..color = C.bubble);
  final tail = Paint()
    ..color = C.bubble
    ..isAntiAlias = false;
  for (var i = 0; i < 3; i++) {
    final w = tailW * (3 - i) / 3;
    c.drawRect(Rect.fromLTWH(size.width / 2 - w / 2, bubble.bottom - 1 + i * tailH / 3, w, tailH / 3 + 1), tail);
  }
  var y = bubble.top + padT;
  final tagX = (size.width - tagRowW) / 2;
  c.drawRect(Rect.fromLTWH(tagX, y + (tag.height - dot) / 2, dot, dot), Paint()..color = line.dot == C.bubble ? C.mute : line.dot);
  tag.paint(c, Offset(tagX + dot + dotGap, y));
  y += tag.height + fs * 0.15;
  body.paint(c, Offset((size.width - body.width) / 2, y));
  y += body.height;
  if (hint != null) hint.paint(c, Offset((size.width - hint.width) / 2, y + fs * 0.35));
  c.restore();

  // ---- Footer: name on the left, wordmark and link on the right ----
  const footTop = 1094.0;
  const footMid = footTop + (_cardH - footTop) / 2;
  final nameP = tp(name, px(60, w: 700, color: C.ink, height: 1.05), 560, align: TextAlign.left);
  final sub = name != pet.name ? 'the ${pet.name}' : null;
  final subP = sub == null ? null : tp(sub, px(32, color: C.mute), 560, align: TextAlign.left);
  final leftH = nameP.height + (subP != null ? 8 + subP.height : 0);
  nameP.paint(c, Offset(70, footMid - leftH / 2));
  subP?.paint(c, Offset(72, footMid - leftH / 2 + nameP.height + 8));

  final mark = tp('Quippets',
      px(64, w: 700, color: C.accent, height: 1.05).copyWith(shadows: const [Shadow(color: C.titleShadow, offset: Offset(5, 5))]), 500,
      align: TextAlign.right);
  final urlP = tp(ShareLinks.display, px(28, color: C.mute), 520, align: TextAlign.right);
  final rightH = mark.height + 10 + urlP.height;
  mark.paint(c, Offset(_cardW - 70 - mark.width, footMid - rightH / 2));
  urlP.paint(c, Offset(_cardW - 70 - urlP.width, footMid - rightH / 2 + mark.height + 10));

  final img = await rec.endRecording().toImage(_cardW.toInt(), _cardH.toInt());
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return data!.buffer.asUint8List();
}

/// A sound for the card when the pet hasn't said anything yet.
Line soundLineFor(Pet pet) {
  final options = pet.sounds.isEmpty ? [pet.soundLine] : pet.sounds;
  return Line(catMeta[Cat.sound]!.tag, catMeta[Cat.sound]!.dot, options[Random().nextInt(options.length)]);
}

/// Always-visible share button on a pet's page. The card is drawn ahead of
/// time (whenever the pet says something), so tapping shares straight away:
/// Safari only allows sharing right after a tap.
class ShareButton extends StatefulWidget {
  final Pet pet;
  final String name;
  final double height;

  /// Full-width "Share" button with a label (wide layouts) instead of a
  /// square icon button.
  final bool labelled;
  const ShareButton({super.key, required this.pet, required this.name, this.height = 56, this.labelled = false});

  @override
  State<ShareButton> createState() => _ShareButtonState();
}

class _ShareButtonState extends State<ShareButton> {
  late ValueNotifier<Line?> _line;
  Line? _sound; // used while the pet hasn't said anything
  Uint8List? _png;
  String _pngKey = '';
  Timer? _debounce;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _line = lastLineOf(widget.pet.id);
    _line.value = null; // a fresh page: nothing said yet
    _line.addListener(_prepareSoon);
    _prepareSoon();
  }

  @override
  void didUpdateWidget(ShareButton old) {
    super.didUpdateWidget(old);
    if (old.pet.id != widget.pet.id) {
      _line.removeListener(_prepareSoon);
      _line = lastLineOf(widget.pet.id)..value = null;
      _line.addListener(_prepareSoon);
      _sound = null;
    }
    if (old.pet.id != widget.pet.id || old.name != widget.name) _prepareSoon();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _line.removeListener(_prepareSoon);
    super.dispose();
  }

  Line get _current => _line.value ?? (_sound ??= soundLineFor(widget.pet));
  String get _key => '${widget.pet.id}|${widget.name}|${_current.tag}|${_current.text}|${sceneDaylight() > .5}';

  // The card is drawn ahead of time so Share opens instantly, but only once
  // the pet has been quiet for a moment: drawing and encoding it is heavy,
  // and in the browser it runs on the same thread as the animations (doing
  // it after every boop made the bubble stutter on phones).
  void _prepareSoon() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 2500), _prepare);
  }

  Future<Uint8List> _prepare() async {
    final key = _key;
    if (_png != null && _pngKey == key) return _png!;
    final png = await renderShareCard(widget.pet, widget.name, _current);
    if (_key == key) {
      _png = png;
      _pngKey = key;
    }
    return png;
  }

  Future<void> _share() async {
    if (_busy) return;
    _busy = true;
    try {
      final png = (_png != null && _pngKey == _key) ? _png! : await _prepare();
      final link = shareLink(widget.pet);
      final box = context.findRenderObject() as RenderBox?;
      final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
      final res = await shareImage(
        png,
        fileName: 'quippets-${widget.pet.id}.png',
        text: '${widget.name} has something to say. Adopt your own pixel pet on Quippets: $link',
        link: link,
        origin: origin,
      );
      if (!mounted) return;
      if (res == ShareOutcome.downloaded) toast(context, 'Picture saved and link copied. Share away!');
    } catch (e) {
      if (kDebugMode) debugPrint('share failed: $e');
      if (mounted) toast(context, 'Couldn\'t share right now. Try again?');
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.labelled) {
      return Pressable(
        onTap: _share,
        height: widget.height,
        color: C.surface,
        semanticLabel: 'Share ${widget.name}',
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const PxIcon('share', size: 16, color: C.ink),
          const SizedBox(width: 10),
          Flexible(child: Text('Share ${widget.name}', overflow: TextOverflow.ellipsis, style: px(15, w: 600))),
        ]),
      );
    }
    return Tooltip(
      message: 'Share',
      child: Pressable(
        onTap: _share,
        height: widget.height,
        color: C.surface,
        padding: EdgeInsets.symmetric(horizontal: widget.height * 0.32),
        semanticLabel: 'Share ${widget.name}',
        child: const PxIcon('share', size: 18, color: C.ink),
      ),
    );
  }
}
