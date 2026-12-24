import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app.dart';
import '../../core/lines.dart';
import '../../core/models.dart';
import '../../core/sfx.dart';
import '../../core/tokens.dart';
import '../../ui/kit.dart';
import '../../ui/share_card.dart' show renderShareCard, shareLink;
import 'chewed_screen.dart' show letterStyle;
import 'game_kit.dart';
import 'game_share.dart';

/// Quiz: the questions pets with a Quiz trait ask, one after another for as
/// long as you like. Not daily: LinePicker.quiz picks them, with the same
/// memory of what you've seen as everywhere else.
class QuizScreen extends StatefulWidget {
  final Pet host;
  const QuizScreen({super.key, required this.host});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  Pet get host => widget.host;
  late Line _q = Pp.picker.quiz();

  /// Null while asking, 0 to 2 for the answer tapped, -1 when the pet told you.
  int? _pick;
  int _live = 0;

  bool get _asking => _pick == null;
  bool get _right => _pick == _q.correct;

  @override
  void initState() {
    super.initState();
    if (!Pp.state.knowsGame('quiz')) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Pp.state.learnGame('quiz');
        _help();
      });
    }
  }

  /// A, B, C or 1, 2, 3 to answer; Enter for the next one.
  bool _key(KeyEvent e, bool free) {
    if (e is! KeyDownEvent) return false;
    if (e.logicalKey == LogicalKeyboardKey.enter && free && !_asking) {
      _next();
      return true;
    }
    final c = GamePage.typed(e);
    if (c == null) return false;
    final i = max('abc'.indexOf(c), '123'.indexOf(c));
    if (i < 0) return false;
    _answer(i);
    return true;
  }

  void _answer(int i) {
    if (!_asking) return;
    setState(() {
      _pick = i;
      _live++;
    });
    Sfx.i.tick();
    if (i < 0) return;
    Sfx.i.play(_right ? 'combo' : 'thud', volume: _right ? .5 : .4);
  }

  void _next() => setState(() {
        _q = Pp.picker.quiz();
        _pick = null;
      });

  String get _mood => _asking ? Mood.happy : (_right ? Mood.excited : (_pick == -1 ? Mood.joy : Mood.surprised));

  @override
  Widget build(BuildContext context) => GamePage(
        title: 'Quiz',
        onHelp: _help,
        onKey: _key,
        layouts: GameLayouts(
          stacked: [
            _column(w: 640, stage: 570, pet: 256, fs: 34, foot: 44, h: 84, g: 14, afs: 24, btn: 64, gaps: const [28, 32], grow: 0),
            _column(w: 370, stage: 384, pet: 160, fs: 24, foot: 28, h: 60, g: 10, afs: 18, btn: 56, gaps: const [18, 20], grow: 50),
            _column(w: 370, stage: 322, pet: 112, fs: 22, foot: 20, h: 56, g: 10, afs: 18, btn: 54, gaps: const [16, 18], grow: 50),
            _column(w: 434, stage: 290, pet: 112, fs: 20, foot: 14, h: 52, g: 8, afs: 17, btn: 52, gaps: const [16, 16], grow: 10),
          ],
          beside: [
            _sides(w: 500, h: 580, rw: 490, gap: 65, pet: 240, fs: 32, foot: 58, ah: 84, g: 14, afs: 22, btn: 64),
            _sides(w: 436, h: 540, rw: 436, gap: 40, pet: 192, fs: 28, foot: 52, ah: 72, g: 12, afs: 20, btn: 60),
            _sides(w: 436, h: 330, rw: 436, gap: 40, pet: 112, fs: 22, foot: 18, ah: 60, g: 10, afs: 18, btn: 54),
          ],
          fold: (
            GameLayout(const Size(629, 364), (_) => _stage(629, 364, 160, 26, 28)),
            GameLayout(const Size(501, 340), (_) => Column(children: [_answers(72, 12, 20), const SizedBox(height: 32), _buttons(60)])),
          ),
        ),
      );

  GameLayout _column({
    required double w,
    required double stage,
    required double pet,
    required double fs,
    required double foot,
    required double h,
    required double g,
    required double afs,
    required double btn,
    required List<double> gaps,
    required double grow,
  }) =>
      GameLayout(
        Size(w, stage + gaps[0] + 3 * h + 2 * g + gaps[1] + btn),
        grow: grow,
        (extra) => Column(children: [
          _stage(w, stage + extra, pet, fs, foot),
          SizedBox(height: gaps[0]),
          _answers(h, g, afs),
          SizedBox(height: gaps[1]),
          _buttons(btn),
        ]),
      );

  GameLayout _sides({
    required double w,
    required double h,
    required double rw,
    required double gap,
    required double pet,
    required double fs,
    required double foot,
    required double ah,
    required double g,
    required double afs,
    required double btn,
  }) =>
      GameLayout.beside(
        gap: gap,
        left: Size(w, h),
        right: Size(rw, 3 * ah + 2 * g + 26 + btn),
        leftSide: () => _stage(w, h, pet, fs, foot),
        rightSide: () => Column(children: [_answers(ah, g, afs), const SizedBox(height: 26), _buttons(btn)]),
      );

  /// The pet in its habitat, asking.
  Widget _stage(double w, double h, double pet, double fs, double foot) {
    final (tag, ink) = _asking
        ? ('Quiz', const Color(0xFF6A5F85))
        : _right
            ? ('You got it!', const Color(0xFF0F6B48))
            : _pick == -1
                ? ('Now you know', const Color(0xFF6A5F85))
                : ('Not quite', const Color(0xFFA02548));
    final tagSize = fs > 22 ? (fs * .68).roundToDouble() : 15.0;
    return SizedBox(
      width: w,
      height: h,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(children: [
          Positioned.fill(child: SceneView(habitat: host.habitat, horizon: 1 - (foot + pet * .42) / h)),
          Positioned(
            left: 16,
            right: 16,
            top: 12,
            bottom: foot,
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              Flexible(
                child: Semantics(
                  liveRegion: true,
                  container: true,
                  child: Container(
                    padding: EdgeInsets.fromLTRB(fs * .85, fs * .6, fs * .85, fs * .72),
                    decoration: BoxDecoration(color: C.bubble, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: C.edge, offset: Offset(0, 5))]),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(width: 9, height: 9, color: G.teal),
                        const SizedBox(width: 8),
                        Text(tag, style: px(tagSize, w: 700, color: ink, height: 1.2)),
                      ]),
                      const SizedBox(height: 6),
                      Flexible(child: FitText(_q.text, size: fs, weight: 700, color: C.onBubble, height: 1.28, maxLines: 4, align: TextAlign.center)),
                    ]),
                  ),
                ),
              ),
              const BubbleTail(width: 28),
              const SizedBox(height: 6),
              Semantics(
                label: _asking ? 'Ask ${Pp.state.nameOf(host.id, host.name)} for the answer' : Pp.state.nameOf(host.id, host.name),
                button: _asking,
                excludeSemantics: true,
                onTap: _asking ? () => _answer(-1) : null,
                child: GestureDetector(
                  onTap: _asking ? () => _answer(-1) : null,
                  child: Jiggle(kind: !_asking && _right ? JiggleKind.bob : JiggleKind.none, child: MoodSprite(host, mood: _mood, size: pet)),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _answers(double h, double g, double fs) => Column(children: [
        for (final (i, t) in _q.options!.indexed) ...[if (i > 0) SizedBox(height: g), _option(i, t, h, fs)],
      ]);

  Widget _option(int i, String text, double h, double fs) {
    final right = !_asking && i == _q.correct, wrong = !_asking && i == _pick && !right;
    final b = h < 70 ? 34.0 : 42.0;
    final mark = right ? G.right : (wrong ? G.wrong : C.bar);
    return Jiggle(
      kind: wrong ? JiggleKind.shake : JiggleKind.pop,
      run: right || wrong ? _live : null,
      child: TapTile(
        label: '$text${right ? ', the right answer' : wrong ? ', your answer, not right' : ''}',
        onTap: _asking ? () => _answer(i) : null,
        radius: 18,
        child: Opacity(
          opacity: _asking || right || wrong ? 1 : .45,
          child: Container(
            height: h,
            padding: EdgeInsets.symmetric(horizontal: (h - b) / 2 + 2),
            decoration: BoxDecoration(
              color: right ? G.rightBg : (wrong ? G.wrongBg : G.tile),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: right ? G.right : (wrong ? G.wrong : C.line), width: 2),
              boxShadow: _asking ? const [BoxShadow(color: C.surfaceShadow, offset: Offset(0, 3))] : null,
            ),
            child: Row(children: [
              Container(
                width: b,
                height: b,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: mark, borderRadius: BorderRadius.circular(11)),
                child: right || wrong
                    ? PxIcon(right ? 'check' : 'close', size: 16, color: C.bg)
                    : Text('ABC'[i], textScaler: TextScaler.noScaling, style: letterStyle(24, const Color(0xFF8FF0E4))),
              ),
              const SizedBox(width: 14),
              Expanded(child: FitText(text, size: fs, weight: 700, height: 1.15, maxLines: 2)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _buttons(double h) => _asking
      ? GameButton('I don’t know', height: h, size: 17, onTap: () => _answer(-1))
      : Row(children: [
          SizedBox(
            width: 68,
            child: Pressable(
              onTap: _share,
              height: h,
              radius: 18,
              color: G.tile,
              padding: EdgeInsets.zero,
              semanticLabel: 'Share this question',
              child: const PxIcon('share', size: 20),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: GameButton.main('Next question', height: h, onTap: _next)),
        ]);

  void _share() {
    final name = Pp.state.nameOf(host.id, host.name);
    showShareSheet(
      context,
      title: 'Share this question',
      note: 'The answer isn’t in the picture, so your friends can have a go.',
      fileName: 'quippets-quiz.png',
      message: '$name has a question for you. Answer it in Quippets:',
      link: shareLink(host),
      picture: renderShareCard(host, name, _q, mood: Mood.curious),
    );
  }

  void _help() {
    Widget pic(Color bg, Widget child) => Container(width: 56, height: 56, alignment: Alignment.center, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)), child: child);
    showHowTo(
      context,
      title: 'Quiz time',
      intro: 'General knowledge, asked by your pet. It’s always open, so play as many as you like.',
      rows: [
        HelpRow(picture: pic(G.rightBg, const PxIcon('check', size: 24, color: G.right)), title: 'Tap an answer', text: 'You’ll see straight away if it’s right'),
        HelpRow(picture: pic(G.tile, Text('?', style: px(26, w: 700, height: 1))), title: 'No idea?', text: 'Tap “I don’t know” and your pet tells you'),
        HelpRow(picture: pic(const Color(0xFF1B5A54), const PxIcon('again', size: 24, color: Color(0xFF8FF0E4))), title: 'Fresh questions', text: 'None come back until you’ve seen them all'),
      ],
      button: 'Got it',
    );
  }
}
