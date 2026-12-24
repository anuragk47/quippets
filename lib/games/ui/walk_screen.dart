import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../../core/sfx.dart';
import '../../core/tokens.dart';
import '../packs.dart';
import '../rules.dart';
import 'game_kit.dart';
import 'game_share.dart';
import 'game_state.dart';

/// A garden's colours, and those of each thing in it.
class _Theme {
  final Color tileA, tileB, rim, trail, edge;
  final Map<String, Map<String, Color>> art;
  const _Theme(this.tileA, this.tileB, this.rim, this.trail, this.edge, this.art);

  /// Sky and snow aren't drawn yet, so those pets walk on land.
  static _Theme of(String habitat) => _themes[habitat] ?? _themes['land']!;
}

const _maps = <String, List<String>>{
  'pond': ['............', '...wwwwww...', '..wWWWWWWw..', '.wWWLLWWWWw.', '.wWWWWWWWWw.', '.wWWWWWLWWw.', '.wWWWWLLWWw.', '.wWLWWWWWWw.', '..wWWWWWWw..', '...wwwwww...', '............', '............'],
  'bush': ['............', '....gggg....', '..ggGGGGgg..', '.gGGLGGGGGg.', '.gGLGGGFGGg.', 'gGGGGGGGGGGg', 'gGFGGGGGLGGg', 'gGGGGGGLGGGg', '.gGGGFGGGGg.', '.ggGGGGGGgg.', '..gggggggg..', '............'],
  'rock': ['............', '............', '....kkkk....', '..kkRRRRkk..', '.kRRLLRRRRk.', '.kRLRRRRRRk.', 'kRRRRRRRRRRk', 'kRRRRRRSSRRk', 'kRRRRRSSSSRk', '.kkkkkkkkkk.', '............', '............'],
  'house': ['.....kk.....', '....krrk....', '...krrrrk...', '..krrrrrrk..', '.krrRRRRrrk.', 'krrrrrrrrrrk', '.khhhhhhhhk.', '.khhddddhhk.', '.khddddddhk.', '.khddddddhk.', '.khddddddhk.', '.kkkkkkkkkk.'],
  'cookie': ['..oooo..', '.occcco.', 'occccbco', 'ocbcccco', 'occcccco', 'occcbcco', '.occcco.', '..oooo..'],
};

const _themes = <String, _Theme>{
  'land': _Theme(Color(0xFF3A7A4F), Color(0xFF347047), Color(0xFF25503A), Color(0xFFE2BB78), Color(0xFFA4783C), {
    'pond': {'w': Color(0xFF2A6F9E), 'W': Color(0xFF4AA3D8), 'L': Color(0xFFA5DCF7)},
    'bush': {'g': Color(0xFF1C4A2E), 'G': Color(0xFF2F8A4A), 'L': Color(0xFF5CBB6C), 'F': Color(0xFFFF8FB0)},
    'rock': {'k': Color(0xFF3D3A4D), 'R': Color(0xFF8D8AA0), 'L': Color(0xFFC4C1D4), 'S': Color(0xFF6D6A80)},
    'house': {'k': C.bg, 'r': Color(0xFFC23B4E), 'R': Color(0xFFE0606F), 'h': Color(0xFFFFE9B0), 'd': Color(0xFF3B2440)},
    'cookie': {'o': Color(0xFF7A4A1E), 'c': Color(0xFFF0C078), 'b': Color(0xFF7A4A1E)},
  }),
  'sea': _Theme(Color(0xFF8A7A55), Color(0xFF7F704D), Color(0xFF5B5038), Color(0xFF6CC4E8), Color(0xFF2A759C), {
    'pond': {'w': Color(0xFF1D4F78), 'W': Color(0xFF2F7DB0), 'L': Color(0xFF8FD4F2)},
    'bush': {'g': Color(0xFF8F2F55), 'G': Color(0xFFE0608A), 'L': Color(0xFFFF9CB8), 'F': Color(0xFFFFD9A0)},
    'rock': {'k': Color(0xFF33404F), 'R': Color(0xFF6F8296), 'L': Color(0xFFA9BCCD), 'S': Color(0xFF54667A)},
    'house': {'k': C.bg, 'r': Color(0xFF2F7DB0), 'R': Color(0xFF6CC4E8), 'h': Color(0xFFFFE9B0), 'd': Color(0xFF3B2440)},
    'cookie': {'o': Color(0xFF7A4A1E), 'c': Color(0xFFF0C078), 'b': Color(0xFF7A4A1E)},
  }),
  'space': _Theme(Color(0xFF625991), Color(0xFF594F85), Color(0xFF3F3766), Color(0xFFCDBCFF), Color(0xFF7D66C9), {
    'pond': {'w': Color(0xFF3A3163), 'W': Color(0xFF483E75), 'L': Color(0xFF7568A8)},
    'bush': {'g': Color(0xFF1F6B6A), 'G': Color(0xFF3FC2B4), 'L': Color(0xFFA5F5E6), 'F': Color(0xFFFFFFFF)},
    'rock': {'k': Color(0xFF2F2850), 'R': Color(0xFF8A7FB8), 'L': Color(0xFFBDB3E6), 'S': Color(0xFF6A5F98)},
    'house': {'k': C.bg, 'r': Color(0xFF5A8F3A), 'R': Color(0xFF9BE06A), 'h': Color(0xFFFFE9B0), 'd': Color(0xFF3B2440)},
    'cookie': {'o': Color(0xFF7A4A1E), 'c': Color(0xFFF0C078), 'b': Color(0xFF7A4A1E)},
  }),
};

/// One long walk: every tile once, then home. There's only one way.
class WalkScreen extends StatefulWidget {
  final Pet host;
  const WalkScreen({super.key, required this.host});

  @override
  State<WalkScreen> createState() => _WalkScreenState();
}

class _WalkScreenState extends DayGameState<WalkScreen, WalkGame> {
  @override
  Pet get host => widget.host;
  @override
  GameId get gameId => GameId.walk;
  @override
  WalkGame open(Packs packs, int day, Map<String, dynamic>? moves) => WalkGame(day, packs.walkOn(day), moves);

  final _board = GlobalKey();
  Offset? _last; // where the finger was, in tiles
  int? _pointer;

  _Theme get _theme => _Theme.of(host.habitat);

  /// Arrow keys walk; walking back over the last tile undoes it.
  bool _key(KeyEvent e, bool free) {
    if (game.won) return false;
    final d = switch (e.logicalKey) {
      LogicalKeyboardKey.arrowLeft => (-1, 0),
      LogicalKeyboardKey.arrowRight => (1, 0),
      LogicalKeyboardKey.arrowUp => (0, -1),
      LogicalKeyboardKey.arrowDown => (0, 1),
      _ => null,
    };
    if (d == null) return false;
    final x = WalkGame.col(game.at) + d.$1, y = WalkGame.row(game.at) + d.$2;
    if (x < 0 || y < 0 || x >= WalkPuzzle.cols || y >= WalkPuzzle.rows) return true;
    _move(() => game.slide(y * WalkPuzzle.cols + x));
    return true;
  }

  void _move(bool Function() move) {
    final n = game.eaten;
    if (play(move) && game.eaten > n) Sfx.i.tick();
  }

  Offset? _spot(PointerEvent e) {
    final box = _board.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final p = box.globalToLocal(e.position);
    return Offset(p.dx / box.size.width * WalkPuzzle.cols, p.dy / box.size.height * WalkPuzzle.rows);
  }

  static int? _tile(Offset p) => p.dx < 0 || p.dy < 0 || p.dx >= WalkPuzzle.cols || p.dy >= WalkPuzzle.rows ? null : p.dy.floor() * WalkPuzzle.cols + p.dx.floor();

  void _down(PointerDownEvent e) {
    if (_pointer != null) return;
    final p = _spot(e);
    if (p == null) return;
    _pointer = e.pointer;
    _last = p;
    final t = _tile(p);
    if (t != null) _move(() => game.press(t));
  }

  void _drag(PointerMoveEvent e) {
    final a = _last, b = _spot(e);
    if (e.pointer != _pointer || a == null || b == null) return;
    _last = b;
    // Every tile the finger crossed since the last event, however fast it went.
    final n = max(1, (max((b.dx - a.dx).abs(), (b.dy - a.dy).abs()) * 5).ceil());
    _move(() {
      var moved = false;
      for (var k = 1; k <= n; k++) {
        final t = _tile(Offset.lerp(a, b, k / n)!);
        if (t != null && game.slide(t)) moved = true;
      }
      return moved;
    });
  }

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    _last = null;
  }

  (String, String) get _says {
    final left = game.left, eaten = game.eaten;
    if (game.won) return ('All of them! I need a nap.', Mood.love);
    if (game.stuck) return ('Um. We’re stuck. Slide back a bit?', Mood.dizzy);
    if (game.early) return ('Not yet! $left ${left == 1 ? 'treat' : 'treats'} left.', Mood.surprised);
    if (game.scent.isNotEmpty) return ('Sniff sniff… this way!', Mood.surprised);
    if (game.old != null) return ('Fresh start. New smells!', Mood.neutral);
    if (eaten == 0) return ('Walk me! I want every treat.', Mood.neutral);
    return (
      left == 0
          ? 'I’m full. Home time!'
          : eaten < 12
              ? 'Nom. Nom. Nom.'
              : eaten < 24
                  ? 'Best walk ever. Keep going!'
                  : 'Nearly there. I can smell home!',
      Mood.joy,
    );
  }

  @override
  Widget build(BuildContext context) => GamePage(
        title: title,
        onHelp: help,
        onKey: _key,
        layouts: GameLayouts(
          stacked: [
            _column(tile: 108, pet: 96, home: 48, fs: 22, bubble: 64),
            _column(tile: 60, pet: 48, home: 32, fs: 17, bubble: 52),
            _column(tile: 60, pet: 48, home: 32, fs: 17, bubble: 50, w: 434, oneRow: true),
          ],
          beside: [
            _sides(w: 400, gap: 60, tile: 96, pet: 80, home: 48, speaker: 160, fs: 22),
            _sides(w: 400, gap: 48, tile: 72, pet: 64, home: 48, speaker: 128, fs: 20),
          ],
          fold: (
            GameLayout(const Size(500, 340), (_) => Column(children: [SizedBox(height: 128, child: _speaker(128, 20)), const SizedBox(height: 40), _controls(500)])),
            GameLayout(const Size(368, 428), (_) => _garden(60, 48, 32)),
          ),
        ),
      );

  static const _controlsH = 122.0;

  GameLayout _column({required double tile, required double pet, required double home, required double fs, required double bubble, double? w, bool oneRow = false}) {
    final m = tile >= 96 ? 8.0 : 4.0;
    final gw = tile * WalkPuzzle.cols + 2 * m, gh = tile * WalkPuzzle.rows + 2 * m;
    final width = max(gw, w ?? 370.0);
    final controls = oneRow ? 78.0 : _controlsH + 26;
    return GameLayout(
      Size(width, bubble + 10 + gh + 16 + controls),
      (_) => Column(children: [
        SizedBox(width: gw, height: bubble, child: _overhead(gw, tile, m, fs)),
        const SizedBox(height: 10),
        _garden(tile, pet, home),
        const SizedBox(height: 16),
        SizedBox(height: controls, child: Align(alignment: Alignment.topCenter, child: oneRow ? _controlsRow(width) : _controls(min(width, 500)))),
      ]),
    );
  }

  GameLayout _sides({required double w, required double gap, required double tile, required double pet, required double home, required double speaker, required double fs}) {
    final m = tile >= 96 ? 8.0 : 4.0;
    return GameLayout.beside(
      gap: gap,
      left: Size(w, speaker + 36 + _controlsH + 28),
      right: Size(tile * WalkPuzzle.cols + 2 * m, tile * WalkPuzzle.rows + 2 * m),
      leftSide: () => Column(children: [SizedBox(height: speaker, child: _speaker(speaker, fs)), const SizedBox(height: 36), _controls(w)]),
      rightSide: () => _garden(tile, pet, home),
    );
  }

  Widget _speaker(double size, double fs) {
    final (text, mood) = _says;
    return Row(children: [
      MoodSprite(host, mood: mood, size: size),
      Expanded(child: Align(alignment: Alignment.centerLeft, child: SideBubble(text, size: fs))),
    ]);
  }

  /// The bubble above the garden, over whichever column the pet is in.
  Widget _overhead(double w, double tile, double m, double fs) {
    final cx = m + (WalkGame.col(game.at) + .5) * tile;
    final f = cx / w;
    return Stack(clipBehavior: Clip.none, children: [
      Positioned.fill(
        bottom: 9,
        child: Align(alignment: Alignment(f < .36 ? -1 : (f > .64 ? 1 : 0), 1), child: BubbleBox(_says.$1, size: fs, maxLines: 1)),
      ),
      Positioned(bottom: 0, left: (cx - 9).clamp(14.0, w - 32), child: const BubbleTail()),
    ]);
  }

  Widget _garden(double tile, double pet, double home) {
    final w = tile * WalkPuzzle.cols, h = tile * WalkPuzzle.rows, m = tile >= 96 ? 8.0 : 4.0;
    final p = game.puzzle, won = game.won;
    final size = won ? home : pet;
    final at = game.at;
    String label(int t) =>
        'Row ${WalkGame.row(t) + 1}, column ${WalkGame.col(t) + 1}: ${p.blockAt(t) ?? (t == p.home ? 'home' : t == at ? 'your pet' : game.path.contains(t) ? 'paw prints' : 'treat')}';
    return Container(
      width: w + 2 * m,
      height: h + 2 * m,
      padding: EdgeInsets.all(m),
      decoration: BoxDecoration(color: _theme.rim, borderRadius: BorderRadius.circular(28)),
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _down,
        onPointerMove: _drag,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: MouseRegion(
          cursor: SystemMouseCursors.grab,
          child: ClipRRect(
            key: _board,
            borderRadius: BorderRadius.circular(24),
            child: Stack(children: [
              Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _GardenPainter(p, _theme, game.path.toSet())))),
              Positioned.fill(child: CustomPaint(painter: _TrailPainter(game.path, won, _theme))),
              for (final s in game.scent)
                Positioned(left: (WalkGame.col(s) + .07) * tile, top: (WalkGame.row(s) + .07) * tile, width: tile * .86, height: tile * .86, child: const _Glow()),
              // Screen readers walk tile by tile.
              for (var t = 0; t < WalkPuzzle.tiles; t++)
                Positioned(
                  left: WalkGame.col(t) * tile,
                  top: WalkGame.row(t) * tile,
                  width: tile,
                  height: tile,
                  child: Semantics(label: label(t), button: true, onTap: won ? null : () => _move(() => game.press(t)), child: const SizedBox.expand()),
                ),
              AnimatedPositioned(
                duration: calm(context) ? Duration.zero : const Duration(milliseconds: 100),
                left: WalkGame.col(at) * tile + (tile - size) / 2,
                top: WalkGame.row(at) * tile + (won ? tile - size : (tile - size) / 2),
                width: size,
                height: size,
                child: ExcludeSemantics(child: Jiggle(kind: won ? JiggleKind.bob : JiggleKind.none, child: MoodSprite(host, mood: _says.$2, size: size))),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _result(double w) => SizedBox(
      width: w, child: ResultCard(title: 'Every treat eaten!', sub: '${game.score} · New walk at midnight', won: true, onShare: share));

  Widget _progress({required bool bar}) => Semantics(
        label: '${game.eaten} of ${game.puzzle.treats} treats eaten',
        excludeSemantics: true,
        child: Row(children: [
          PixArt(_maps['cookie']!, _theme.art['cookie']!, size: 24),
          const SizedBox(width: 12),
          if (bar) ...[
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: SizedBox(
                  height: 14,
                  child: Stack(children: [
                    const Positioned.fill(child: ColoredBox(color: G.tile)),
                    AnimatedFractionallySizedBox(
                      duration: calm(context) ? Duration.zero : const Duration(milliseconds: 120),
                      alignment: Alignment.centerLeft,
                      widthFactor: game.eaten / game.puzzle.treats,
                      heightFactor: 1,
                      child: DecoratedBox(decoration: BoxDecoration(color: C.accent, borderRadius: BorderRadius.circular(7))),
                    ),
                  ]),
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Text('${game.eaten}', style: px(18, w: 700, color: C.accent, height: 1)),
          Text(' of ${game.puzzle.treats}', style: px(14, color: G.mute, height: 1)),
        ]),
      );

  Widget _again() => GameButton(
        game.old != null ? 'Undo' : 'Start again',
        ink: game.old != null || game.path.length > 1 ? C.ink : G.faint,
        onTap: () => _move(game.again),
      );

  Widget _sniff() {
    final left = WalkGame.maxSniffs - game.sniffs;
    final hint = left > 0 && game.stuck;
    return GameButton(
      left == 0 ? 'No sniffs left' : 'Sniff · $left left',
      icon: 'nose',
      weight: 700,
      color: hint ? C.accent : G.tile,
      ink: left == 0 ? G.faint : (hint ? C.onAccent : C.accent),
      onTap: () => _move(game.sniff),
    );
  }

  Widget _controls(double w) => game.won
      ? _result(w)
      : Container(
          width: w,
          padding: const EdgeInsets.all(18),
          decoration: floating(cardRadius),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: _progress(bar: true)),
            const SizedBox(height: 16),
            Row(children: [Expanded(child: _again()), const SizedBox(width: 8), Expanded(child: _sniff())]),
          ]),
        );

  /// One line, for the closed iPhone Duo.
  Widget _controlsRow(double w) => game.won
      ? SizedBox(height: 78, child: FittedBox(child: _result(w)))
      : Container(
          width: w,
          padding: const EdgeInsets.all(12),
          decoration: floating(28),
          child: Row(children: [
            const SizedBox(width: 6),
            Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: SizedBox(width: 110, child: _progress(bar: false)))),
            const SizedBox(width: 8),
            SizedBox(width: 124, child: _again()),
            const SizedBox(width: 8),
            SizedBox(width: 150, child: _sniff()),
          ]),
        );

  @override
  void help() {
    final th = _theme;
    Widget strip(double x, double w) => Positioned(
          left: x,
          top: 12,
          child: Container(width: w, height: 36, decoration: BoxDecoration(color: th.trail, borderRadius: BorderRadius.circular(18), border: Border.all(color: th.edge, width: 5))),
        );
    Widget paw(double x) => Positioned(left: x, top: 21, child: RotatedBox(quarterTurns: 1, child: PixArt(_paw, {'X': th.edge}, size: 18)));
    Widget pic(List<Widget> kids) => ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 90,
            height: 60,
            child: Stack(children: [
              Positioned.fill(child: Row(children: [Expanded(child: ColoredBox(color: th.tileA, child: const SizedBox.expand())), Expanded(child: ColoredBox(color: th.tileB, child: const SizedBox.expand()))])),
              ...kids,
            ]),
          ),
        );
    showHowTo(
      context,
      title: 'One walk, every treat',
      intro: 'Take your pet over every tile once, then head home. There’s only one way to do it.',
      rows: [
        HelpRow(picture: pic([strip(-20, 88), paw(4), Positioned(left: 30, top: 6, child: MoodSprite(host))]), title: 'Slide to walk', text: 'Or tap the next tile'),
        HelpRow(picture: pic([strip(-20, 130), paw(8), paw(36), paw(64)]), title: 'Paw prints are off limits', text: 'No crossing your own path'),
        HelpRow(
          picture: pic([
            Positioned(left: 4, top: 18, child: PixArt(_maps['cookie']!, th.art['cookie']!, size: 24)),
            Positioned(left: 30, top: 0, child: PixArt(_maps['house']!, th.art['house']!, size: 60)),
          ]),
          title: 'Home comes last',
          text: 'Eat all ${game.puzzle.treats} treats first',
        ),
      ],
      outro: 'Stuck? Slide back as often as you like. You can’t lose.',
      button: game.started ? 'Got it' : 'Let’s walk',
    );
  }

  @override
  String get spoiler => 'No spoilers. It shows the garden, not your route.';

  @override
  GamePicture get picture => (c, box) {
        final t = min(box.width / WalkPuzzle.cols, box.height / WalkPuzzle.rows).floorToDouble();
        final r = Rect.fromCenter(center: box.center, width: t * WalkPuzzle.cols, height: t * WalkPuzzle.rows);
        c.drawRRect(RRect.fromRectAndRadius(r.inflate(12), const Radius.circular(36)), Paint()..color = _theme.rim);
        c.save();
        c.clipRRect(RRect.fromRectAndRadius(r, const Radius.circular(26)));
        c.translate(r.left, r.top);
        _GardenPainter(game.puzzle, _theme, const {}).paint(c, r.size);
        c.restore();
      };
}

const _paw = ['..XX.XX..', '..XX.XX..', 'XX.....XX', 'XX.XXX.XX', '..XXXXX..', '.XXXXXXX.', '.XXXXXXX.', '.XX...XX.', '.........'];

/// The next tiles after a sniff.
class _Glow extends StatefulWidget {
  const _Glow();

  @override
  State<_Glow> createState() => _GlowState();
}

class _GlowState extends State<_Glow> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 600), lowerBound: .7);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (calm(context)) {
      _c.value = 1;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _c,
        child: DecoratedBox(
          decoration: BoxDecoration(color: const Color(0x4DFFCF4A), borderRadius: BorderRadius.circular(16), border: Border.all(color: C.accent, width: 4)),
        ),
      );
}

/// Tiles, obstacles, home and the treats not eaten yet.
class _GardenPainter extends CustomPainter {
  final WalkPuzzle puzzle;
  final _Theme theme;
  final Set<int> walked;
  _GardenPainter(this.puzzle, this.theme, this.walked);

  @override
  void paint(Canvas canvas, Size size) {
    final t = size.width / WalkPuzzle.cols;
    final p = Paint()..isAntiAlias = false;
    final snack = t >= 108 ? 40.0 : (t >= 96 ? 32.0 : (t / 60 * 24).roundToDouble());
    for (var i = 0; i < WalkPuzzle.tiles; i++) {
      final r = Rect.fromLTWH(WalkGame.col(i) * t, WalkGame.row(i) * t, t, t);
      canvas.drawRect(r, p..color = (WalkGame.col(i) + WalkGame.row(i)).isEven ? theme.tileA : theme.tileB);
      final block = puzzle.blockAt(i);
      if (block != null) {
        paintArt(canvas, r, _maps[block]!, theme.art[block]!);
      } else if (i == puzzle.home) {
        paintArt(canvas, r, _maps['house']!, theme.art['house']!);
      } else if (i != puzzle.start && !walked.contains(i)) {
        paintArt(canvas, Rect.fromCenter(center: r.center, width: snack, height: snack), _maps['cookie']!, theme.art['cookie']!);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GardenPainter old) =>
      old.puzzle != puzzle || old.theme != theme || old.walked.length != walked.length || !old.walked.containsAll(walked);
}

/// The path walked so far, with paw prints.
class _TrailPainter extends CustomPainter {
  final List<int> path;
  final bool won;
  final _Theme theme;
  _TrailPainter(this.path, this.won, this.theme);

  @override
  void paint(Canvas canvas, Size size) {
    final t = size.width / WalkPuzzle.cols;
    Offset mid(int i) => Offset((WalkGame.col(i) + .5) * t, (WalkGame.row(i) + .5) * t);
    final line = Path()..moveTo(mid(path.first).dx, mid(path.first).dy);
    for (var i = 1; i < path.length; i++) {
      // On the way home it stops at the door, so the house stays in view.
      final to = won && i == path.length - 1 ? Offset.lerp(mid(path[i - 1]), mid(path[i]), .22)! : mid(path[i]);
      line.lineTo(to.dx, to.dy);
    }
    if (path.length == 1) line.lineTo(mid(path.first).dx + .1, mid(path.first).dy);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final edge = won ? const Color(0xFFB87A10) : theme.edge;
    canvas.drawPath(line, pen..color = edge..strokeWidth = t * .7);
    canvas.drawPath(line, pen..color = won ? C.accent : theme.trail..strokeWidth = t * .53);
    final s = t >= 96 ? 27.0 : 18.0;
    for (var i = 0; i < path.length - 1; i++) {
      final d = path[i + 1] - path[i];
      canvas.save();
      canvas.translate(mid(path[i]).dx, mid(path[i]).dy);
      canvas.rotate(switch (d) { 1 => pi / 2, -1 => -pi / 2, WalkPuzzle.cols => pi, _ => 0.0 });
      paintArt(canvas, Rect.fromCenter(center: Offset.zero, width: s, height: s), _paw, {'X': edge});
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _TrailPainter old) => old.path != path || old.won != won;
}
