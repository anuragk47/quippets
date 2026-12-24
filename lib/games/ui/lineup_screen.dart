import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/app.dart';
import '../../core/models.dart';
import '../../core/sfx.dart';
import '../../core/tokens.dart';
import '../../ui/kit.dart';
import '../packs.dart';
import '../rules.dart';
import 'game_kit.dart';
import 'game_share.dart';
import 'game_state.dart';

/// Secret line-up: four of today's eight pets are hiding behind the curtain.
class LineupScreen extends StatefulWidget {
  final Pet host;
  const LineupScreen({super.key, required this.host});

  @override
  State<LineupScreen> createState() => _LineupScreenState();
}

/// How a pet looks after a guess.
({Color bg, Color edge, String mood, double fade, String say}) _look(Clue c) => switch (c) {
      Clue.right => (bg: G.rightBg, edge: G.right, mood: Mood.love, fade: 1, say: 'right spot'),
      Clue.near => (bg: G.nearBg, edge: G.near, mood: Mood.surprised, fade: 1, say: 'hiding in a different spot'),
      Clue.no => (bg: C.bar, edge: C.surfaceEdge, mood: Mood.asleep, fade: .55, say: 'not hiding today'),
    };

class _LineupScreenState extends DayGameState<LineupScreen, LineupGame> {
  @override
  Pet get host => widget.host;
  @override
  GameId get gameId => GameId.lineup;
  @override
  LineupGame open(Packs packs, int day, Map<String, dynamic>? moves) => LineupGame(day, packs.lineupOn(day), moves);

  /// How many pets of the last guess have shown their clue.
  int _shown = LineupGame.spots;
  Timer? _peek;
  int _shake = 0;
  int _live = 0; // guesses made on this visit, to pop their clues

  bool get _busy => _shown < LineupGame.spots;
  int get _known => game.past.length - (_busy ? 1 : 0);
  bool get _over => game.over && !_busy;
  bool get _won => game.won && !_busy;

  @override
  void dispose() {
    _peek?.cancel();
    super.dispose();
  }

  Pet _pet(String id) => Pp.reg.byId(id) ?? host;

  void _pick(String id) {
    if (_busy) return;
    play(() {
      game.pick(id);
      return true;
    });
    Sfx.i.tick();
  }

  void _undo() {
    if (_busy) return;
    play(() {
      game.undo();
      return true;
    });
  }

  void _guess() {
    if (_busy || game.over) return;
    if (!game.full) {
      setState(() => _shake++);
      return;
    }
    final still = calm(context);
    _live++;
    _shown = still ? LineupGame.spots : 0;
    play(game.guess);
    if (still) return;
    _peek?.cancel();
    _peek = Timer.periodic(const Duration(milliseconds: 300), (t) {
      setState(() => _shown++);
      final c = game.cluesFor(game.past.last)[_shown - 1];
      Sfx.i.play(c == Clue.no ? 'pop' : 'click', volume: c == Clue.right ? .6 : .35);
      if (!_busy) {
        t.cancel();
        if (game.over) super.ended();
      }
    });
  }

  @override
  void ended() {
    if (!_busy) super.ended(); // otherwise once the last clue is out
  }

  (String, String) get _says {
    if (_busy) return ('Let me peek…', Mood.surprised);
    final n = game.past.length;
    if (_won) {
      return (
        const ['First try?! You peeked.', 'Two tries. Show-off.', 'Found them! They never stood a chance.', 'Found them! They’ve been giggling for ages.', 'Phew! Right at the last second.'][n - 1],
        Mood.love,
      );
    }
    if (_over) return ('So close! They’re very good at this.', Mood.happy);
    if (n == 0) {
      return puzzleHasHost ? ('Four pets are hiding. Not me, though.', Mood.neutral) : ('Four pets are hiding. Who, and where?', Mood.neutral);
    }
    final c = game.cluesFor(game.past.last);
    final r = c.where((x) => x == Clue.right).length, w = c.where((x) => x == Clue.near).length;
    final t = r + w == 4
        ? 'That’s all four! Now shuffle them.'
        : r + w == 0
            ? 'Nobody! Which means it’s the other four.'
            : r > 0 && w > 0
                ? '$r in the right spot, $w in a different one.'
                : r > 0
                    ? '$r in the right spot. The rest are asleep.'
                    : w == 1
                        ? '1 is hiding, but not there.'
                        : '$w are hiding, but not there.';
    final last = LineupGame.tries - n == 1;
    return (last ? 'Last try! ${r > 0 && w > 0 ? '$r right, $w in the wrong spot.' : t}' : t, r > 1 ? Mood.excited : (r + w > 0 ? Mood.joy : Mood.surprised));
  }

  /// The pet you're playing with is one of today's eight, but isn't hiding.
  bool get puzzleHasHost => game.puzzle.pets.contains(host.id) && !game.puzzle.hidden.contains(host.id);

  @override
  Widget build(BuildContext context) => GamePage(
        title: title,
        onHelp: help,
        layouts: GameLayouts(
          stacked: [
            _column(w: 560, stage: 204, cw: 104, cg: 10, peek: 96, hostSize: 64, tw: 104, th: 88, g: 10, sp: 80, gaps: const [16, 20, 24, 14], undo: 104, btn: 60, grow: 60),
            _column(w: 370, stage: 132, tw: 68, th: 56, g: 6, sp: 48, gaps: const [12, 14, 18, 14], undo: 68, btn: 52, grow: 60),
            _column(w: 370, stage: 112, tw: 68, th: 52, g: 6, sp: 48, gaps: const [8, 10, 14, 10], undo: 68, btn: 52, grow: 20),
            _column(w: 434, stage: 92, tw: 68, th: 52, g: 6, sp: 48, gaps: const [8, 10, 18, 16], undo: 68, btn: 54, oneRow: true),
          ],
          beside: [
            _sides(lw: 480, gap: 82, stage: 220, cw: 104, peek: 96, hostSize: 64, tw: 112, th: 104, g: 12, sp: 96, ttw: 112, tth: 86, tsp: 80),
            _sides(lw: 436, gap: 68, stage: 170, cw: 84, peek: 64, hostSize: 48, tw: 86, th: 96, g: 10, sp: 80, ttw: 101, tth: 72, tsp: 64),
          ],
          fold: (
            GameLayout(
              const Size(629, 364),
              (_) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: 260,
                  child: Column(children: [
                    _curtain(260, 196, 56, 6, 48),
                    const SizedBox(height: 20),
                    SizedBox(height: 120, child: _speaker(48, 16)),
                  ]),
                ),
                const SizedBox(width: 57),
                _board(72, 64, 8, 48),
              ]),
            ),
            GameLayout(
              const Size(521, 300),
              (_) => _controls(521, Column(children: [_tray(122, 104, 11, 96), const SizedBox(height: 19), _buttons(521, 60, 122)])),
            ),
          ),
        ),
      );

  GameLayout _column({
    required double w,
    required double stage,
    double cw = 68,
    double cg = 8,
    double peek = 64,
    double hostSize = 48,
    required double tw,
    required double th,
    required double g,
    required double sp,
    required List<double> gaps,
    required double undo,
    required double btn,
    bool oneRow = false,
    double grow = 0,
  }) {
    final bw = 4 * tw + 3 * (tw < 100 ? 8 : 10);
    final board = 5 * th + 4 * g;
    final trayH = oneRow ? 52.0 : 2 * th + (tw < 100 ? 8 : 10);
    final controls = trayH + gaps[3] + btn;
    return GameLayout(
      Size(w, stage + gaps[0] + hostSize + gaps[1] + board + gaps[2] + controls),
      grow: grow,
      (extra) => Column(children: [
        _curtain(w, stage + extra, cw, cg, peek),
        SizedBox(height: gaps[0]),
        SizedBox(width: w, height: hostSize, child: _speaker(hostSize, hostSize > 48 ? 20 : 15)),
        SizedBox(height: gaps[1]),
        _board(tw, th, g, sp),
        SizedBox(height: gaps[2]),
        SizedBox(
          height: controls,
          child: _controls(
            w,
            Column(children: [
              oneRow ? _tray(50, 52, 4, 48, cols: 8) : _tray(tw, th, tw < 100 ? 8 : 10, sp),
              SizedBox(height: gaps[3]),
              _buttons(oneRow ? w : bw, btn, undo),
            ]),
          ),
        ),
      ]),
    );
  }

  GameLayout _sides({
    required double lw,
    required double gap,
    required double stage,
    required double cw,
    required double peek,
    required double hostSize,
    required double tw,
    required double th,
    required double g,
    required double sp,
    required double ttw,
    required double tth,
    required double tsp,
  }) {
    final controls = 2 * tth + 10 + 14 + 56;
    return GameLayout.beside(
      gap: gap,
      left: Size(lw, stage + 14 + hostSize + 16 + controls),
      right: Size(4 * tw + 3 * (tw < 100 ? 8 : 10) + 30, 5 * th + 4 * g),
      leftSide: () => Column(children: [
        _curtain(lw, stage, cw, 10, peek),
        const SizedBox(height: 14),
        SizedBox(height: hostSize, child: _speaker(hostSize, hostSize > 48 ? 20 : 16)),
        const SizedBox(height: 16),
        SizedBox(height: controls, child: _controls(lw, Column(children: [_tray(ttw, tth, 10, tsp), const SizedBox(height: 14), _buttons(4 * ttw + 30, 56, ttw)]))),
      ]),
      rightSide: () => Align(alignment: Alignment.topRight, child: _board(tw, th, g, sp)),
    );
  }

  /// The tray and buttons, or the result once it's over.
  Widget _controls(double w, Widget playing) => _over
      ? ResultSlot(
          width: min(w, 500),
          card: ResultCard(title: _won ? game.note : 'They got away this time', sub: 'New line-up at midnight', won: _won, onShare: share),
        )
      : playing;

  Widget _speaker(double size, double fs) {
    final (text, mood) = _says;
    return Row(children: [
      MoodSprite(host, mood: mood, size: size),
      Expanded(child: Align(alignment: Alignment.centerLeft, child: SideBubble(text, size: fs))),
    ]);
  }

  Widget _curtain(double w, double h, double cw, double g, double peek) {
    final found = game.found(_known);
    if (_busy) {
      // Those already checked in this guess peek out straight away.
      final c = game.cluesFor(game.past.last);
      for (var i = 0; i < _shown; i++) {
        if (c[i] == Clue.right) found[i] = game.past.last[i];
      }
    }
    final u = w < 450 ? 4.0 : 6.0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(
        width: w,
        height: h,
        child: Stack(children: [
          Positioned.fill(child: SceneView(habitat: host.habitat, horizon: .62)),
          if (_over)
            Positioned(
              left: 0,
              right: 0,
              bottom: 12,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final (i, p) in game.puzzle.hidden.indexed) ...[
                  if (i > 0) SizedBox(width: g),
                  SizedBox(
                    width: cw,
                    child: Center(
                      child: Semantics(
                        label: kindOf(p),
                        image: true,
                        child: Jiggle(kind: JiggleKind.bob, phase: i * .25, child: MoodSprite(_pet(p), mood: _won && i.isEven ? Mood.happy : Mood.joy, size: peek)),
                      ),
                    ),
                  ),
                ],
              ]),
            ),
          for (final left in const [true, false])
            AnimatedPositioned(
              duration: calm(context) ? Duration.zero : const Duration(milliseconds: 900),
              curve: Curves.easeInOutCubic,
              top: 0,
              bottom: 16,
              width: w / 2,
              left: left ? (_over ? -w * .46 : 0) : null,
              right: left ? null : (_over ? -w * .46 : 0),
              child: const CustomPaint(painter: _DrapePainter()),
            ),
          Positioned(left: 0, right: 0, top: 0, height: 6 * u, child: CustomPaint(painter: _ScallopPainter(u))),
          if (!_over)
            Positioned(
              left: 0,
              right: 0,
              top: 6 * u,
              bottom: 20,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < LineupGame.spots; i++) ...[
                  if (i > 0) SizedBox(width: g),
                  Semantics(
                    label: 'Spot ${i + 1}: ${found[i] == null ? 'not found yet' : kindOf(found[i]!)}',
                    child: ExcludeSemantics(
                      child: SizedBox(
                        width: cw,
                        child: Center(
                          child: found[i] == null
                              ? Text('?',
                                  style: px(peek < 80 ? 34 : 48, w: 700, color: const Color(0xFFFFE9B0), height: 1)
                                      .copyWith(shadows: const [Shadow(color: Color(0xFF5F1428), offset: Offset(0, 4))]))
                              : Jiggle(kind: JiggleKind.pop, run: '${found[i]}$_live', child: MoodSprite(_pet(found[i]!), mood: Mood.love, size: peek)),
                        ),
                      ),
                    ),
                  ),
                ],
              ]),
            ),
        ]),
      ),
    );
  }

  Widget _board(double tw, double th, double g, double sp) {
    final gap = tw < 100 ? 8.0 : 10.0;
    final r = tw < 80 ? 14.0 : 18.0;
    final bigMark = tw >= 80;
    Widget tile({Pet? pet, String mood = Mood.neutral, double fade = 1, required Color bg, required Color edge, bool dashed = false, Clue? clue, required String label, VoidCallback? onTap}) {
      final box = Container(
        width: tw,
        height: th,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(r), border: dashed ? null : Border.all(color: edge, width: 2)),
        child: pet == null ? null : MoodSprite(pet, mood: mood, size: sp, opacity: fade),
      );
      return TapTile(
        label: label,
        onTap: onTap,
        radius: r,
        child: Stack(clipBehavior: Clip.none, children: [
          dashed ? DashedEdge(color: edge, radius: r, child: box) : box,
          if (clue == Clue.right || clue == Clue.near)
            Positioned(top: bigMark ? -7 : -5, right: bigMark ? -7 : -5, child: CornerMark(clue == Clue.right ? 'check' : 'swap', edge, size: bigMark ? 28 : 20)),
        ]),
      );
    }

    final next = game.now.indexOf(null);
    return SizedBox(
      width: 4 * tw + 3 * gap,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (var row = 0; row < LineupGame.tries; row++)
          Padding(
            padding: EdgeInsets.only(top: row == 0 ? 0 : g),
            child: Builder(builder: (context) {
              final past = row < game.past.length;
              final current = row == game.past.length && !_over && !_busy;
              final clues = past ? game.cluesFor(game.past[row]) : null;
              final line = Stack(clipBehavior: Clip.none, children: [
                Positioned(
                  left: -29,
                  top: 0,
                  bottom: 0,
                  width: 16,
                  child: ExcludeSemantics(
                    child: Center(child: Text('${row + 1}', style: px(tw < 80 ? 15 : 18, w: 700, color: current ? C.accent : (past ? G.mute : G.faint), height: 1))),
                  ),
                ),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  for (var i = 0; i < LineupGame.spots; i++) ...[
                    if (i > 0) SizedBox(width: gap),
                    if (past && _busy && row == game.past.length - 1 && i >= _shown)
                      tile(pet: _pet(game.past[row][i]), bg: G.tile, edge: const Color(0xFF7A6FA8), label: 'Try ${row + 1}, spot ${i + 1}: ${kindOf(game.past[row][i])}')
                    else if (past)
                      Builder(builder: (context) {
                        final l = _look(clues![i]);
                        final t = tile(
                          pet: _pet(game.past[row][i]),
                          mood: l.mood,
                          fade: l.fade,
                          bg: l.bg,
                          edge: l.edge,
                          clue: clues[i],
                          label: 'Try ${row + 1}, spot ${i + 1}: ${kindOf(game.past[row][i])}, ${l.say}',
                        );
                        return Jiggle(kind: JiggleKind.pop, run: row == game.past.length - 1 && _live > 0 ? 'shown$_live' : null, child: t);
                      })
                    else if (current)
                      tile(
                        pet: game.now[i] == null ? null : _pet(game.now[i]!),
                        bg: G.tile,
                        edge: game.now[i] == null && i == next ? C.accent : const Color(0xFF7A6FA8),
                        dashed: game.now[i] == null,
                        label: game.now[i] == null ? 'Spot ${i + 1}, empty' : 'Remove ${kindOf(game.now[i]!)}',
                        onTap: game.now[i] == null ? null : () => _pick(game.now[i]!),
                      )
                    else
                      tile(bg: C.bar, edge: C.bar, label: 'Try ${row + 1}, empty'),
                  ],
                ]),
              ]);
              return Jiggle(kind: JiggleKind.shake, run: current && _shake > 0 ? _shake : null, child: line);
            }),
          ),
      ]),
    );
  }

  Widget _tray(double tw, double th, double g, double sp, {int cols = 4}) {
    final known = game.known(_known);
    final r = tw < 80 ? 14.0 : 18.0;
    final pets = game.puzzle.pets;
    Widget one(String id) {
      final k = known[id], used = game.now.contains(id);
      final l = k == null ? null : _look(k);
      final no = k == Clue.no;
      final edge = l != null ? l.edge : (used ? C.surfaceEdge : G.tile);
      return TapTile(
        label: '${kindOf(id)}${used ? ', in your guess' : ''}${l == null ? '' : ', ${l.say}'}',
        onTap: () => _pick(id),
        radius: r,
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            width: tw,
            height: th,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: used || no ? C.bar : G.tile,
              borderRadius: BorderRadius.circular(r),
              border: Border.all(color: edge, width: 2),
              boxShadow: const [BoxShadow(color: C.surfaceShadow, offset: Offset(0, 3))],
            ),
            child: MoodSprite(_pet(id), mood: no ? Mood.asleep : Mood.neutral, size: sp, opacity: used ? .22 : (no ? .5 : 1)),
          ),
          if (!used && (k == Clue.right || k == Clue.near))
            Positioned(top: -5, right: -5, child: CornerMark(k == Clue.right ? 'check' : 'swap', edge, size: tw >= 80 ? 26 : 20)),
        ]),
      );
    }

    return Column(mainAxisSize: MainAxisSize.min, children: [
      for (var y = 0; y * cols < pets.length; y++) ...[
        if (y > 0) SizedBox(height: g),
        Row(mainAxisSize: MainAxisSize.min, children: [
          for (var x = 0; x < cols; x++) ...[if (x > 0) SizedBox(width: g), one(pets[y * cols + x])],
        ]),
      ],
    ]);
  }

  Widget _buttons(double w, double h, double undo) {
    final n = game.now.where((p) => p != null).length, left = LineupGame.spots - n;
    return SizedBox(
      width: w,
      child: Row(children: [
        SizedBox(
          width: undo,
          child: Pressable(
            onTap: _undo,
            height: h,
            radius: 18,
            color: G.tile,
            padding: EdgeInsets.zero,
            semanticLabel: 'Remove the last pet',
            child: PxIcon('del', size: 22, color: n > 0 ? C.ink : G.faint),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: GameButton.main(
            game.full ? 'Guess' : (_busy ? 'Checking…' : 'Pick $left ${n > 0 ? 'more' : 'pets'}'),
            height: h,
            on: game.full,
            onTap: _guess,
          ),
        ),
      ]),
    );
  }

  @override
  void help() {
    Widget ex(String pet, Clue c) {
      final l = _look(c);
      return Stack(clipBehavior: Clip.none, children: [
        Container(
          width: 68,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: l.bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: l.edge, width: 2)),
          child: MoodSprite(_pet(pet), mood: l.mood, opacity: l.fade),
        ),
        if (c != Clue.no) Positioned(top: -5, right: -5, child: CornerMark(c == Clue.right ? 'check' : 'swap', l.edge)),
      ]);
    }

    showHowTo(
      context,
      title: 'Who’s behind the curtain?',
      intro: 'Four of today’s eight pets are hiding. Work out who they are and where they’re standing. You get 5 tries.\n\nAfter each guess, the pets give you clues:',
      rows: [
        HelpRow(picture: ex('penguin', Clue.right), title: 'Heart eyes', text: 'Right pet, right spot'),
        HelpRow(picture: ex('alien', Clue.near), title: 'Surprised', text: 'Hiding, but in a different spot'),
        HelpRow(picture: ex('frog', Clue.no), title: 'Asleep', text: 'Not hiding today'),
      ],
      button: game.started ? 'Got it' : 'Let’s play',
    );
  }

  @override
  String get spoiler => 'No spoilers. It shows how you did, not who was hiding.';

  @override
  GamePicture get picture => (c, box) {
        const n = LineupGame.tries;
        final cell = min(box.width / 4.6, box.height / (n + .6)) * .88, gap = cell * .14;
        final rows = game.past.length;
        final x0 = box.center.dx - (4 * cell + 3 * gap) / 2, y0 = box.center.dy - (rows * cell + (rows - 1) * gap) / 2;
        for (final (y, g) in game.past.indexed) {
          for (final (x, clue) in game.cluesFor(g).indexed) {
            final r = Rect.fromLTWH(x0 + x * (cell + gap), y0 + y * (cell + gap), cell, cell);
            c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(cell * .27)),
                Paint()..color = switch (clue) { Clue.right => G.right, Clue.near => G.near, Clue.no => C.line });
            if (clue != Clue.no) {
              paintArt(c, Rect.fromCenter(center: r.center, width: cell * .5, height: cell * .5), PxIcon.masks[clue == Clue.right ? 'check' : 'swap']!, const {'X': C.bg});
            }
          }
        }
      };
}

/// One half of the curtain: folds, with a gold hem.
class _DrapePainter extends CustomPainter {
  const _DrapePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..isAntiAlias = false;
    for (var x = 0.0; x < size.width; x += 36) {
      for (final (a, b, c) in const [(0.0, 12.0, 0xFFB8324F), (12.0, 20.0, 0xFF9A2742), (20.0, 28.0, 0xFFCF4865), (28.0, 36.0, 0xFFB8324F)]) {
        canvas.drawRect(Rect.fromLTRB(min(x + a, size.width), 0, min(x + b, size.width), size.height), p..color = Color(c));
      }
    }
    canvas.drawRect(Rect.fromLTWH(0, size.height - 4, size.width, 4), p..color = C.accent);
  }

  @override
  bool shouldRepaint(covariant _DrapePainter old) => false;
}

/// The scalloped edge along the top.
class _ScallopPainter extends CustomPainter {
  final double u;
  _ScallopPainter(this.u);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    const shape = ['XXXXXXXX', 'XXXXXXXX', 'XXXXXXXX', '.XXXXXX.', '..XXXX..', '..yyyy..'];
    var i = 0;
    for (var x = 0.0; x < size.width; x += 8 * u, i++) {
      paintArt(canvas, Rect.fromLTWH(x, 0, 8 * u, 6 * u), shape, {'X': Color(i.isOdd ? 0xFF9A2742 : 0xFFCF4865), 'y': C.accent});
    }
  }

  @override
  bool shouldRepaint(covariant _ScallopPainter old) => old.u != u;
}
