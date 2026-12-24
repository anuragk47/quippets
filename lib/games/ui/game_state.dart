import 'package:material_ui/material_ui.dart';

import '../../core/app.dart';
import '../../core/models.dart';
import '../../core/sfx.dart';
import '../day.dart';
import '../packs.dart';
import '../rules.dart';
import '../today.dart';
import 'confetti.dart';
import 'game_share.dart';

/// What every daily game's screen does: open the day's puzzle where you left
/// it, save after each move, explain itself the first time, share the result.
///
/// The puzzle stays the one it opened with: a game left open past midnight
/// can still be finished and shared under its own date.
abstract class DayGameState<W extends StatefulWidget, T extends DayGame> extends State<W> {
  Pet get host;
  GameId get gameId;
  T open(Packs packs, int day, Map<String, dynamic>? moves);

  late final int day = Today.i.value;
  late final T game = open(Packs.now!, day, movesOf(Pp.state.games[gameId.name], day));

  String get title => gameNames[gameId]!.$1;
  String get hostName => Pp.state.nameOf(host.id, host.name);

  @override
  void initState() {
    super.initState();
    // Nothing done yet today: how to play comes first, once per person.
    if (!Pp.state.knowsGame(gameId.name)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Pp.state.learnGame(gameId.name);
        help();
      });
    }
  }

  void help();

  /// Runs a move; if it did something, saves and redraws.
  bool play(bool Function() move) {
    final was = game.over;
    if (!move()) return false;
    setState(() {});
    Pp.state.saveGame(gameId.name, game.toJson());
    if (!was && game.over) ended();
    return true;
  }

  /// Just finished.
  void ended() {
    Sfx.i.play(game.won ? 'combo' : 'thud', volume: .5);
    if (game.won) _confetti = Confetti.over(context);
  }

  OverlayEntry? _confetti;

  @override
  void dispose() {
    if (_confetti?.mounted ?? false) _confetti!.remove(); // left while it was still falling
    super.dispose();
  }

  GamePicture get picture;
  String get spoiler;

  void share() => showShareSheet(
        context,
        title: 'Share your result',
        note: spoiler,
        fileName: 'quippets-${gameId.name}-$day.png',
        message: '$title, ${GameDay.label(day)}: ${game.score}. Same puzzle for everyone today:',
        picture: renderGameCard(
          title: title,
          day: GameDay.label(day),
          score: game.score,
          pet: host,
          name: hostName,
          mood: game.won ? 'love' : 'happy',
          picture: picture,
        ),
      );
}
