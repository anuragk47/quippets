import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../../core/sfx.dart';
import '../../core/tokens.dart';
import '../../ui/kit.dart';
import '../packs.dart';
import '../rules.dart';
import 'game_kit.dart';
import 'game_share.dart';
import 'game_state.dart';

/// Letters in a clear cut: Pixelify's C reads as an O.
TextStyle letterStyle(double size, Color color) => TextStyle(fontFamily: 'QuippetsLetters', fontSize: size, color: color, height: 1);

const _page = Color(0xFFFFF3D6), _pageInk = Color(0xFF2A1A3A);
const _hole = ['..XXX..XX.', '.XXXXXXXX.', 'XXXXXXXXXX', 'XXXXXXXXXX', 'XXXXXXXXXX', 'XXXXXXXXXX', '.XXXXXXXX.', '.XXXXXXXX.', '.XXXXXXXXX', 'XXXXXXXXXX', 'XXXXXXXXXX', 'XXXXXXXXXX', '.XXXXXXXX.', '.XX..XX...'];
const _bite = ['XXXXXXXXXXXX', 'XXXXXXXXXXXX', 'XXXXXXXXXXXX', 'XXXXXXXXXXX.', 'XXXXXXXXXX..', 'XXXXXXXX....', 'XXXXXXXXX...', 'XXXXXXXX....', 'XXXXXXX.....', 'XX.XX.......', 'X...........', '............'];

/// Chewed word: the pet ate some letters. Work them out from the meaning.
class ChewedScreen extends StatefulWidget {
  final Pet host;
  const ChewedScreen({super.key, required this.host});

  @override
  State<ChewedScreen> createState() => _ChewedScreenState();
}

class _ChewedScreenState extends DayGameState<ChewedScreen, ChewedGame> {
  @override
  Pet get host => widget.host;
  @override
  GameId get gameId => GameId.chewed;
  @override
  ChewedGame open(Packs packs, int day, Map<String, dynamic>? moves) => ChewedGame(day, packs.chewedOn(day), moves);

  int _live = 0; // letters tried on this visit

  String get _word => game.puzzle.word;
  String? get _last => game.said.lastOrNull;

  /// A real keyboard works the same keys. Shortcuts are left alone.
  bool _key(KeyEvent e, bool free) {
    if (e is! KeyDownEvent) return false;
    final c = GamePage.typed(e);
    if (c == null || !RegExp(r'^[a-z]$').hasMatch(c)) return false;
    _say(c);
    return true;
  }

  void _say(String c) {
    if (!game.canSay(c)) return;
    _live++;
    play(() => game.say(c));
    if (game.over) return;
    if (game.isEaten(c)) {
      Sfx.i.play('click', volume: .5);
    } else {
      Sfx.i.play('bloop', volume: .5);
      Sfx.i.thump();
    }
  }

  (String, String) get _says {
    if (game.won) return ('Fine, have it back. It was a bit chewy.', Mood.happy);
    if (game.lost) return ('Oops. I ate the lot. Sorry. Not sorry.', Mood.asleep);
    final l = _last;
    if (l == null) return ('I ate some of your word. Can you fix it?', Mood.neutral);
    final c = l.toUpperCase();
    if (game.isEaten(l)) {
      final n = l.allMatches(_word).length;
      return (n == 1 ? 'One $c. Bit soggy, sorry.' : '${n == 2 ? 'Two' : n == 3 ? 'Three' : '$n'} $c’s! They were delicious.', Mood.joy);
    }
    if (ChewedGame.maxBurps - game.burps == 1) return ('BURP. No $c. One more and it’s gone!', Mood.dizzy);
    return ('Burp. I never ate ${'AEFHILMNORSX'.contains(c) ? 'an' : 'a'} $c.', Mood.surprised);
  }

  @override
  Widget build(BuildContext context) => GamePage(
        title: title,
        onHelp: help,
        onKey: _key,
        layouts: GameLayouts(
          stacked: [
            _column(w: 640, paper: 360, fs: 36, cell: 80, maxCell: 66, pet: 192, petFs: 24, kw: 56, kh: 76, kg: 8, gaps: const [36, 28, 16], grow: 40),
            _column(w: 370, paper: 284, fs: 24, cell: 54, maxCell: 38, pet: 128, petFs: 18, kw: 32.5, kh: 52, kg: 5, gaps: const [16, 18, 18], grow: 60),
            _column(w: 370, paper: 256, fs: 24, cell: 54, maxCell: 38, pet: 112, petFs: 18, kw: 32.5, kh: 48, kg: 5, gaps: const [12, 10, 10], grow: 24),
            _column(w: 434, paper: 226, fs: 24, cell: 54, maxCell: 44, pet: 96, petFs: 17, kw: 38, kh: 50, kg: 5, gaps: const [10, 10, 6]),
          ],
          beside: [
            _sides(w: 500, h: 500, rw: 490, gap: 65, fs: 36, cell: 72, maxCell: 54, pet: 176, petFs: 22, kw: 44, kh: 64),
            _sides(w: 436, h: 440, rw: 436, gap: 40, fs: 30, cell: 70, maxCell: 46, pet: 160, petFs: 20, kw: 38, kh: 58),
          ],
          fold: (
            GameLayout(const Size(629, 364), (_) => Column(children: [_paper(629, 220, 28, 64, 60), const SizedBox(height: 14), SizedBox(height: 128, width: 500, child: _speaker(128, 20))])),
            GameLayout(const Size(603, 300), (_) => _controls(603, 500, 54, 68, 7, 12)),
          ),
        ),
      );

  static double _keysH(double kh, double g) => 3 * kh + 2 * (g + 4);

  GameLayout _column({
    required double w,
    required double paper,
    required double fs,
    required double cell,
    required double maxCell,
    required double pet,
    required double petFs,
    required double kw,
    required double kh,
    required double kg,
    required List<double> gaps,
    double grow = 0,
  }) {
    final controls = 32 + gaps[2] + _keysH(kh, kg);
    return GameLayout(
      Size(w, paper + gaps[0] + pet + gaps[1] + controls),
      grow: grow,
      (extra) => Column(children: [
        _paper(w, paper + extra, fs, cell, maxCell),
        SizedBox(height: gaps[0]),
        SizedBox(height: pet, width: min(w - 8, 560), child: _speaker(pet, petFs)),
        SizedBox(height: gaps[1]),
        SizedBox(height: controls, child: _controls(w, min(w, 500), kw, kh, kg, gaps[2])),
      ]),
    );
  }

  GameLayout _sides({
    required double w,
    required double h,
    required double rw,
    required double gap,
    required double fs,
    required double cell,
    required double maxCell,
    required double pet,
    required double petFs,
    required double kw,
    required double kh,
  }) {
    final controls = 32 + 24 + _keysH(kh, 5);
    return GameLayout.beside(
      gap: gap,
      left: Size(w, h),
      right: Size(rw, max(h, pet + 30 + controls)),
      leftSide: () => _paper(w, h, fs, cell, maxCell),
      rightSide: () => Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        SizedBox(height: pet, child: _speaker(pet, petFs)),
        SizedBox(height: controls, child: _controls(rw, rw, kw, kh, 5, 24)),
      ]),
    );
  }

  Widget _speaker(double size, double fs) {
    final (text, mood) = _says;
    final burp = _live > 0 && _last != null && !game.isEaten(_last!) && !game.over;
    return Row(children: [
      Jiggle(kind: JiggleKind.burp, run: burp ? _live : null, child: MoodSprite(host, mood: mood, size: size)),
      Expanded(child: Align(alignment: Alignment.centerLeft, child: SideBubble(text, size: fs))),
    ]);
  }

  /// The page from a dictionary, bitten at the corners.
  Widget _paper(double w, double h, double fs, double cellH, double maxCell) {
    final n = _word.length;
    const gap = 4.0;
    final cw = min(maxCell, ((w - 28 - (n - 1) * gap) / n).floorToDouble());
    final ls = min(cw * 1.02, cellH * .74);
    final spoken = game.over
        ? _word
        : [for (final c in _word.split('')) game.isEaten(c) && !game.said.contains(c) ? 'missing' : c].join(', ');
    return SizedBox(
      width: w,
      height: h,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: CustomPaint(
          painter: const _PaperPainter(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 18, 14, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Text('Today’s word means', style: px(fs < 30 ? 14 : 17, color: const Color(0xFF7A5A2E), height: 1.2))),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FitText('${game.puzzle.clue[0].toUpperCase()}${game.puzzle.clue.substring(1)}', size: fs, weight: 700, color: _pageInk, height: 1.3, maxLines: 5),
                  ),
                ),
              ),
              Semantics(
                label: spoken,
                excludeSemantics: true,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 0; i < n; i++) ...[if (i > 0) const SizedBox(width: gap), _letter(_word[i], cw, cellH, ls)],
                ]),
              ),
              SizedBox(height: h < 300 ? 54 : 72),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _letter(String c, double w, double h, double fs) {
    final eaten = game.isEaten(c), got = game.said.contains(c);
    if (eaten && !got && !game.lost) {
      return SizedBox(width: w, height: h, child: const CustomPaint(painter: _HolePainter(_hole)));
    }
    final ink = !eaten ? _pageInk : (got ? const Color(0xFF14533C) : const Color(0xFF8A1F3C));
    return Jiggle(
      kind: JiggleKind.pop,
      run: _live > 0 && eaten && (c == _last || game.lost) ? _live : null,
      child: Container(
        width: w,
        height: h,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: !eaten ? null : (got ? const Color(0xFFBFF0DA) : const Color(0xFFFFC9D3)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(c.toUpperCase(), textScaler: TextScaler.noScaling, style: letterStyle(fs, ink))),
      ),
    );
  }

  /// Burps left and the letters, or the result.
  Widget _controls(double w, double cardW, double kw, double kh, double kg, double gap) {
    if (game.over) {
      return ResultSlot(
        width: cardW,
        card: ResultCard(title: game.won ? 'Word rescued!' : 'Chewed to bits', sub: game.won ? '${game.score} · New word at midnight' : 'New word at midnight', won: game.won, onShare: share),
      );
    }
    final left = ChewedGame.maxBurps - game.burps;
    return Column(children: [
      SizedBox(
        height: 32,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < ChewedGame.maxBurps; i++)
            Padding(padding: const EdgeInsets.only(right: 6), child: PxIcon('burp', size: 24, color: i < game.burps ? G.wrong : C.line)),
          const SizedBox(width: 6),
          Text(left == 1 ? 'Last chance' : '$left burps left', style: px(15, w: 600, color: left == 1 ? G.wrong : G.mute)),
        ]),
      ),
      SizedBox(height: gap),
      for (final (y, row) in const ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'].indexed) ...[
        if (y > 0) SizedBox(height: kg + 4),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < row.length; i++) ...[if (i > 0) SizedBox(width: kg), _keyTile(row[i], kw, kh)],
        ]),
      ],
    ]);
  }

  Widget _keyTile(String c, double w, double h) {
    final said = game.said.contains(c), good = said && game.isEaten(c), bad = said && !good, showing = game.showing(c);
    final off = said || showing;
    final ink = good ? Colors.white : (bad ? G.wrong : (showing ? G.faint : C.ink));
    return TapTile(
      label: '${c.toUpperCase()}${good ? ', in the word' : bad ? ', not in the word' : showing ? ', already showing' : ''}',
      onTap: off ? null : () => _say(c),
      radius: 10,
      child: Container(
        width: w,
        height: h - 3,
        margin: const EdgeInsets.only(bottom: 3),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: good ? const Color(0xFF2F8A68) : (bad ? const Color(0xFF43203A) : (showing ? C.bar : C.raisedPressed)),
          borderRadius: BorderRadius.circular(10),
          boxShadow: off ? null : const [BoxShadow(color: C.surfaceShadow, offset: Offset(0, 3))],
        ),
        child: Stack(alignment: Alignment.center, children: [
          Text(c.toUpperCase(), textScaler: TextScaler.noScaling, style: letterStyle(w > 50 ? 30 : 24, ink)),
          if (bad) Container(width: w * .62, height: 3, color: G.wrong),
        ]),
      ),
    );
  }

  @override
  void help() {
    Widget l(String t, {Color bg = Colors.transparent, Color ink = _pageInk, bool hole = false}) => SizedBox(
          width: 26,
          height: 38,
          child: hole
              ? const CustomPaint(painter: _HolePainter(_hole))
              : DecoratedBox(
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(7)),
                  child: Center(child: Text(t, textScaler: TextScaler.noScaling, style: letterStyle(24, ink))),
                ),
        );
    Widget box(Color bg, List<Widget> kids) => Container(
          width: 96,
          height: 60,
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: kids),
        );
    showHowTo(
      context,
      title: 'I was hungry',
      intro: 'Your pet ate some of today’s word. Read what it means, then work out the missing letters.',
      rows: [
        HelpRow(picture: box(_page, [l('B'), l('', hole: true), l('A')]), title: 'Bites are missing letters', text: 'If a letter’s been eaten, every copy is gone'),
        HelpRow(
            picture: box(_page, [l('B'), l('O', bg: const Color(0xFFBFF0DA), ink: const Color(0xFF14533C)), l('A')]), title: 'Right letter', text: 'It goes back everywhere it belongs'),
        HelpRow(
            picture: box(G.card, [MoodSprite(host, mood: Mood.surprised), const SizedBox(width: 6), const PxIcon('burp', size: 24, color: G.wrong)]),
            title: 'Wrong letter',
            text: 'One burp. Four burps and the word’s gone'),
      ],
      button: game.started ? 'Got it' : 'Let’s play',
    );
  }

  @override
  String get spoiler => 'No spoilers. It shows how you did, not the word.';

  @override
  GamePicture get picture => (c, box) {
        // A chewed page and the burps it took: not even the word's length.
        final page = Rect.fromCenter(center: box.center.translate(0, -70), width: box.width * .8, height: box.height * .56);
        c.save();
        c.clipRRect(RRect.fromRectAndRadius(page, const Radius.circular(24)));
        c.translate(page.left, page.top);
        const _PaperPainter(scale: 2.4, cut: G.card).paint(c, page.size);
        c.restore();
        const holes = 3;
        for (var i = 0; i < holes; i++) {
          final r = Rect.fromCenter(center: page.center.translate((i - 1) * 130, 10), width: 100, height: 140);
          if (game.won) {
            c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(24)), Paint()..color = const Color(0xFFBFF0DA));
            paintArt(c, Rect.fromCenter(center: r.center, width: 56, height: 56), PxIcon.masks['check']!, const {'X': Color(0xFF14533C)});
          } else {
            paintArt(c, r, _hole, const {'X': G.card});
          }
        }
        for (var i = 0; i < ChewedGame.maxBurps; i++) {
          paintArt(c, Rect.fromCenter(center: Offset(box.center.dx + (i - 1.5) * 110, page.bottom + 86), width: 80, height: 80), PxIcon.masks['burp']!, {'X': i < game.burps ? G.wrong : C.line});
        }
      };
}

class _HolePainter extends CustomPainter {
  final List<String> map;
  const _HolePainter(this.map);

  @override
  void paint(Canvas canvas, Size size) => paintArt(canvas, Offset.zero & size, map, const {'X': C.bg});

  @override
  bool shouldRepaint(covariant _HolePainter old) => old.map != map;
}

/// Ruled paper with a bite out of two corners.
class _PaperPainter extends CustomPainter {
  final double scale;
  final Color cut;
  const _PaperPainter({this.scale = 1, this.cut = C.bg});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..isAntiAlias = false;
    canvas.drawRect(Offset.zero & size, p..color = _page);
    p.color = const Color(0xFFF0DCAE);
    for (var y = 80.0 * scale; y < size.height; y += 36 * scale) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 2 * scale), p);
    }
    final b = 52.0 * scale;
    canvas.save();
    canvas.translate(size.width, 0);
    canvas.rotate(pi / 2);
    paintArt(canvas, Rect.fromLTWH(0, 0, b, b), _bite, {'X': cut});
    canvas.restore();
    canvas.save();
    canvas.translate(0, size.height);
    canvas.rotate(-pi / 2);
    paintArt(canvas, Rect.fromLTWH(0, 0, b, b), _bite, {'X': cut});
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PaperPainter old) => old.scale != scale || old.cut != cut;
}
