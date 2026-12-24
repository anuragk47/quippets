import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app.dart';
import '../../core/models.dart';
import '../../core/tokens.dart';
import '../../ui/kit.dart';
import '../day.dart';
import '../packs.dart';
import '../rules.dart';
import '../today.dart';
import 'chewed_screen.dart';
import 'game_kit.dart';
import 'lineup_screen.dart';
import 'quiz_screen.dart';
import 'seating_screen.dart';
import 'walk_screen.dart';

/// Where today's games stand, rebuilt when one moves on or the day changes.
class PlayBuilder extends StatelessWidget {
  final Widget Function(BuildContext context, PlayToday today) builder;
  const PlayBuilder({super.key, required this.builder});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Pp.state.gamesTick, Today.i]),
        builder: (context, _) => builder(context, PlayToday.of(Pp.state.games, Today.i.value)),
      );
}

/// The Play tile in a pet's card. Gold while a daily game is waiting; quiet
/// once they're all done, when it points at the quiz.
class PlayTile extends StatelessWidget {
  final Pet pet;
  const PlayTile({super.key, required this.pet});

  @override
  Widget build(BuildContext context) => PlayBuilder(builder: (context, today) {
        final hot = today.waiting;
        return Pressable(
          onTap: () => openPlay(context, pet),
          height: 52,
          radius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          color: hot ? C.accent : C.raised,
          pressedColor: hot ? const Color(0xFFF0BD34) : C.raisedPressed,
          semanticLabel: today.spoken,
          child: ExcludeSemantics(
            child: Row(children: [
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(today.tileLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: px(12, color: hot ? const Color(0xFF5A4000) : G.right, height: 1.1)),
                  const SizedBox(height: 3),
                  Text(today.tileValue, maxLines: 1, overflow: TextOverflow.ellipsis, style: px(15, w: 700, color: hot ? C.onAccent : C.ink, height: 1.15)),
                ]),
              ),
              const SizedBox(width: 8),
              PxIcon('pad', size: 20, color: hot ? C.onAccent : C.ink),
            ]),
          ),
        );
      });
}

/// Whose Play is open, if any.
NavigatorState? _open;
bool _leave = false;

/// Closes Play and whatever game is open, e.g. when a widget's link opens a pet.
void leavePlay() {
  final nav = _open;
  if (nav == null || !nav.mounted) return;
  _leave = true;
  nav.popUntil((r) => r.isFirst);
}

/// Opens the Play sheet with [host], the pet you play with. Leaving a game
/// comes back to the sheet, so you can see how you've done and pick another.
Future<void> openPlay(BuildContext context, Pet host) async {
  if (_open?.mounted ?? false) return;
  _open = Navigator.of(context);
  _leave = false;
  try {
    unawaited(Packs.load().then((_) {}, onError: (_) {})); // ready by the time you pick
    while (context.mounted && !_leave) {
      final pick = await showPxSheet<String>(
        context,
        title: 'Play',
        side: 20,
        maxText: 1.3, // as on the pet's card
        trailing: PlayBuilder(builder: (context, today) => Text(today.heading, style: px(14, color: G.mute))),
        body: (ctx) => PlayBuilder(builder: (ctx, today) => _PlayList(today)),
      );
      if (pick == null || !context.mounted) return;
      if (pick != 'quiz' && Packs.now == null) {
        try {
          await Packs.load();
        } catch (_) {
          if (context.mounted) toast(context, 'Couldn’t load today’s games. Try again?');
          return;
        }
        if (!context.mounted) return;
      }
      await Navigator.of(context).push<void>(_route(context, switch (pick) {
        'lineup' => LineupScreen(host: host),
        'walk' => WalkScreen(host: host),
        'seating' => SeatingScreen(host: host),
        'chewed' => ChewedScreen(host: host),
        _ => QuizScreen(host: host),
      }));
    }
  } finally {
    _open = null;
  }
}

/// Games slide up a little as they fade in.
Route<void> _route(BuildContext context, Widget page) {
  final still = calm(context);
  return PageRouteBuilder<void>(
    transitionDuration: Duration(milliseconds: still ? 0 : 220),
    reverseTransitionDuration: Duration(milliseconds: still ? 0 : 160),
    pageBuilder: (_, __, ___) => page,
    transitionsBuilder: (_, a, __, child) => FadeTransition(
      opacity: a,
      child: SlideTransition(position: Tween(begin: const Offset(0, .03), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: child),
    ),
  );
}

const _art = <String, (List<String>, Map<String, Color>)>{
  'lineup': (
    [
      'RrRrRrRrRrRrRrRr',
      'rRrRrRrRrRrRrRrR',
      'yyyyyyyyyyyyyyyy',
      'rRrkkkkkkkkkkrRr',
      'rRrkkkkkkkkkkrRr',
      'rRrkuukkkkuukrRr',
      'rRrkuuuuuuuukrRr',
      'rRrkuuuuuuuukrRr',
      'rRkuWWuuuuWWukRr',
      'rRkuWKuuuuWKukRr',
      'rRkuuuuuuuuuukRr',
      'yykuuuuPPuuuukyy',
      'rRrkuuuuuuuukrRr',
      'rRrssssssssssrRr',
      'ssssssssssssssss',
      'SSSSSSSSSSSSSSSS',
    ],
    {'K': Color(0xFF1A1230), 'P': Color(0xFFFF8FA3), 'R': Color(0xFFB93550), 'S': Color(0xFF8F5A2C), 'W': Color(0xFFFFFFFF), 'k': Color(0xFF2A1B4E), 'r': Color(0xFFE2566F), 's': Color(0xFFC98A4B), 'u': Color(0xFF8E6FE0), 'y': Color(0xFFFFCF4A)},
  ),
  'walk': (
    [
      'gggggggggggggggg',
      'gGggggggggggrrgg',
      'ggggggggggrrrrrg',
      'gtttttttgrrrrrrr',
      'gtTTTTTtggwwwwwg',
      'gtTtttTtggwwKKwg',
      'gtTtgtTttttwKKwg',
      'gtTtgtTTTTTTTTtg',
      'gtTtgttttttttttg',
      'gtTtgggggggggggg',
      'gtTtggggcccccggg',
      'gtTtgggcccckccgg',
      'gtTtggGcckcccCgg',
      'gtTtgggcccccCCgg',
      'gtttggggcccCCgGg',
      'gggggggggggggggg',
    ],
    {'C': Color(0xFFC67F2E), 'G': Color(0xFF2E6E3C), 'K': Color(0xFF5F1428), 'T': Color(0xFFF0C987), 'c': Color(0xFFE9A24B), 'g': Color(0xFF3F8A4B), 'k': Color(0xFF7A4A1A), 'r': Color(0xFFE2566F), 't': Color(0xFFB8803E), 'w': Color(0xFFFFF1DC)},
  ),
  'seating': (
    [
      'bbbbbbbbbbbbbbbb',
      'bbbbbbbbbbbwwbbb',
      'bbwwwbbbbbwwwwbb',
      'bbbbbbbbbbbbbbbb',
      'byyyyyyyyyyyyyyb',
      'yyyyyyyyyyyyyyyy',
      'yLLLLyLLLLyLLLLy',
      'yLooLyLeeLyLppLy',
      'yoooOyeeeEypppPy',
      'yKoKoyKeKeyKpKpy',
      'yyyyyyyyyyyyyyyy',
      'yYYYYYYYYYYYYYYr',
      'yyKKKyyyyyyKKKyy',
      'YYKwKYYYYYYKwKYY',
      'ddKKKddddddKKKdd',
      'dddddddddddddddd',
    ],
    {'E': Color(0xFF57B034), 'K': Color(0xFF1A1230), 'L': Color(0xFFBFE8FF), 'O': Color(0xFFD87A24), 'P': Color(0xFFE87894), 'Y': Color(0xFFE8A92C), 'b': Color(0xFF3D7FC4), 'd': Color(0xFF3A3458), 'e': Color(0xFF7ED957), 'o': Color(0xFFF59A3E), 'p': Color(0xFFFF9DB5), 'r': Color(0xFFE2566F), 'w': Color(0xFFFFFFFF), 'y': Color(0xFFFFCF4A)},
  ),
  'chewed': (
    [
      'GGGGGGGGGGGGGGGG',
      'GcccccccccGGGGGG',
      'GccccccccccGGGGG',
      'GccccccccccGGccG',
      'GcccnnnnccccccCG',
      'GccnnccnncccccCG',
      'GccnnccnncllllCG',
      'GccnnnnnncccccCG',
      'GccnnccnncccccCG',
      'GccnnccnncllllCG',
      'GccnnccnncccccCG',
      'GccccccccccccCCG',
      'GGGcclllllllcccG',
      'GGGGccccccccccCG',
      'GGGGGCCCCCCCCCCG',
      'GGGGGGGGGGGGGGGG',
    ],
    {'C': Color(0xFFE3CFA0), 'G': Color(0xFF2F7A57), 'c': Color(0xFFFFF1D2), 'l': Color(0xFFC9B27E), 'n': Color(0xFF3A2150)},
  ),
  'quiz': (
    [
      'tttttttttttttttt',
      'ttwwwwwwwwwwwwtt',
      'twwwwwwwwwwwwwwt',
      'twwwwnnnnnnwwwwt',
      'twwwnnnnnnnnwwwt',
      'twwwnnwwwwnnwwwt',
      'twwwwwwwwnnnwwwt',
      'twwwwwwwnnnwwwwt',
      'twwwwwwnnnwwwwwt',
      'twwwwwwwwwwwwwwt',
      'twwwwwwnnwwwwwwt',
      'twwwwwwnnwwwwwwt',
      'ttwwwwwwwwwwwwtt',
      'tttttwwwtttttTtt',
      'tttttwwttttttttt',
      'tttttwtttttttttt',
    ],
    {'T': Color(0xFF8FF0E4), 'n': Color(0xFF5A3FA0), 't': Color(0xFF1F8A80), 'w': Color(0xFFF3EEFF)},
  ),
};

class _PlayList extends StatelessWidget {
  final PlayToday today;
  const _PlayList(this.today);

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final id in GameId.values) ...[
          Builder(builder: (context) {
            final s = today.statusOf(id);
            final over = s == GameStatus.solved || s == GameStatus.lost;
            return _GameRow(
              id: id.name,
              name: gameNames[id]!.$1,
              note: today.noteOf(id),
              quiet: over,
              chip: switch (s) { GameStatus.fresh => 'New today', GameStatus.started => 'Continue', GameStatus.solved => 'Solved', GameStatus.lost => 'Done' },
              tick: s == GameStatus.solved,
              fill: s == GameStatus.fresh ? C.accent : null,
              edge: over ? null : C.accent,
              ink: switch (s) { GameStatus.fresh => C.onAccent, GameStatus.started => C.accent, GameStatus.solved => G.right, GameStatus.lost => G.mute },
            );
          }),
          const SizedBox(height: 8),
        ],
        const SizedBox(
          height: 36,
          child: Row(children: [_Rule(), SizedBox(width: 12), _Midnight(), SizedBox(width: 12), _Rule()]),
        ),
        const SizedBox(height: 8),
        _GameRow(
          id: 'quiz',
          name: 'Quiz',
          note: 'Play as many as you like',
          chip: 'Play',
          fill: today.waiting ? null : G.teal,
          edge: G.teal,
          ink: today.waiting ? G.teal : const Color(0xFF0C2B28),
        ),
      ]);
}

class _Rule extends StatelessWidget {
  const _Rule();
  @override
  Widget build(BuildContext context) => const Expanded(child: SizedBox(height: 2, child: ColoredBox(color: C.surfaceEdge)));
}

class _Midnight extends StatelessWidget {
  const _Midnight();
  @override
  Widget build(BuildContext context) => Text('New games at midnight', style: px(13, color: G.mute));
}

class _GameRow extends StatelessWidget {
  final String id, name, note, chip;
  final bool quiet, tick;
  final Color? fill, edge;
  final Color ink;
  const _GameRow({required this.id, required this.name, required this.note, required this.chip, this.quiet = false, this.tick = false, this.fill, this.edge, required this.ink});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: () => Navigator.of(context).pop(id),
        radius: 18,
        flat: true,
        color: quiet ? C.bar : G.card,
        padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
        semanticLabel: '$name. $note. $chip',
        child: ExcludeSemantics(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Row(children: [
              Container(
                width: 48,
                height: 48,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(14)),
                child: PixArt(_art[id]!.$1, _art[id]!.$2, size: 48),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(fit: BoxFit.scaleDown, child: Text(name, style: px(17, w: 700, height: 1.2))),
                  const SizedBox(height: 2),
                  Text(note, style: px(13, color: G.mute, height: 1.3)),
                ]),
              ),
              const SizedBox(width: 8),
              Container(
                height: 28,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(14), border: Border.all(color: edge ?? Colors.transparent, width: 2)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (tick) ...[PxIcon('check', size: 10, color: ink), const SizedBox(width: 6)],
                  Text(chip, textScaler: TextScaler.noScaling, style: px(13, w: 700, color: ink, height: 1)),
                ]),
              ),
            ]),
          ),
        ),
      );
}
