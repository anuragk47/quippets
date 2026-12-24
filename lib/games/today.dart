import 'rules.dart';

/// Name and first line of each daily game, for the Play sheet.
const gameNames = <GameId, (String, String)>{
  GameId.lineup: ('Secret line-up', 'Four pets in hiding'),
  GameId.walk: ('One long walk', 'Eat every treat'),
  GameId.seating: ('Seating plan', 'Six pets, six demands'),
  GameId.chewed: ('Chewed word', 'Find missing letters'),
};

/// Where today's four games stand: what the Play tile and sheet say. The Quiz
/// is always open, so it never counts.
class PlayToday {
  final Map<GameId, (GameStatus, String)> games;
  const PlayToday._(this.games);

  /// [saved] is AppState.games. Anything saved on another day is new again.
  factory PlayToday.of(Map<String, Map<String, dynamic>> saved, int day) => PlayToday._({
        for (final id in GameId.values)
          id: switch (saved[id.name]) {
            final g? when g['day'] == day => (
                GameStatus.values.where((s) => s.name == g['status']).firstOrNull ?? GameStatus.fresh,
                (g['note'] as String?) ?? '',
              ),
            _ => (GameStatus.fresh, ''),
          },
      });

  GameStatus statusOf(GameId id) => games[id]!.$1;

  /// The line under a game's name: what it is, or how far you've got.
  String noteOf(GameId id) => statusOf(id) == GameStatus.fresh ? gameNames[id]!.$2 : games[id]!.$2;

  int _count(GameStatus s) => games.values.where((g) => g.$1 == s).length;
  int get total => games.length;
  int get fresh => _count(GameStatus.fresh);
  int get solved => _count(GameStatus.solved);
  int get lost => _count(GameStatus.lost);

  /// Not finished yet.
  int get left => total - solved - lost;

  /// Something's waiting: the tile is gold.
  bool get waiting => left > 0;

  /// The Play tile's two lines.
  String get tileLabel => waiting
      ? 'Play'
      : lost > 0
          ? 'All done'
          : 'All solved';
  String get tileValue => !waiting
      ? 'Quiz time'
      : fresh == total
          ? '$fresh new'
          : '$left left';

  /// Beside the sheet's title.
  String get heading => fresh == total
      ? '$fresh new today'
      : lost > 0
          ? (waiting ? '${solved + lost} of $total done' : 'All done for today')
          : (waiting ? '$solved of $total solved' : 'All solved for today');

  String get spoken => waiting
      ? 'Play. ${fresh == total ? '$fresh new games today' : '$left ${left == 1 ? 'game' : 'games'} left today'}'
      : 'Play. $tileLabel for today. The quiz is always open';
}
