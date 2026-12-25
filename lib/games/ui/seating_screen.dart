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

/// A demand, as the passenger puts it.
String demandText(Demand d) {
  final o = d.other == null ? '' : kindOf(d.other!);
  return switch (d.kind) {
    'window' => 'A window seat',
    'middle' => 'A middle seat',
    'front' => 'In the front row',
    'back' => 'In the back row',
    'driver' => 'Right behind the driver',
    'door' => 'Right by the door',
    'next' => 'Next to $o',
    'notnext' => 'Not next to $o',
    'behind' => 'Right behind $o',
    'infront' => 'Right in front of $o',
    _ => 'Not in $o’s row',
  };
}

const _seatNames = [('Front', 'window'), ('Front', 'middle'), ('Front', 'window'), ('Back', 'window'), ('Back', 'middle'), ('Back', 'window')];

/// Seating plan: six pets, six seats, six demands.
class SeatingScreen extends StatefulWidget {
  final Pet host;
  const SeatingScreen({super.key, required this.host});

  @override
  State<SeatingScreen> createState() => _SeatingScreenState();
}

class _SeatingScreenState extends DayGameState<SeatingScreen, SeatingGame> {
  @override
  Pet get host => widget.host;

  /// Your pet drives, unless it has a seat today: then another of your pets
  /// does, or any that isn't on the bus.
  late final Pet _driver = [host.id, ...Pp.state.adopted, 'dog', ...Pp.reg.all.map((p) => p.id)]
          .where((id) => !game.puzzle.seats.contains(id))
          .map(Pp.reg.byId)
          .whereType<Pet>()
          .firstOrNull ??
      host;
  String get _driverName => Pp.state.nameOf(_driver.id, _driver.name);

  @override
  GameId get gameId => GameId.seating;
  @override
  SeatingGame open(Packs packs, int day, Map<String, dynamic>? moves) => SeatingGame(day, packs.seatingOn(day), moves);

  String? _held; // picked by a tap, waiting for a seat
  String? _helped; // who the driver just seated
  int _checks = 0;

  // Dragging: touches are followed across the whole game, so a pet can go
  // from its card to a seat, seat to seat, or back off the bus.
  final _area = GlobalKey();
  final _seatKeys = List.generate(SeatingGame.seats, (_) => GlobalKey());
  final _cardKeys = List.generate(SeatingGame.seats, (_) => GlobalKey());
  int? _pointer;
  Offset _from = Offset.zero;
  String? _dragPet;
  int? _downSeat, _downCard;
  bool _dragging = false;
  final ValueNotifier<Offset> _ghost = ValueNotifier(Offset.zero);

  @override
  void dispose() {
    _ghost.dispose();
    super.dispose();
  }

  Pet _pet(String id) => Pp.reg.byId(id) ?? host;

  int? _hit(List<GlobalKey> keys, Offset global, {double slack = 0}) {
    for (final (i, k) in keys.indexed) {
      final box = k.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;
      if ((Offset.zero & box.size).inflate(slack).contains(box.globalToLocal(global))) return i;
    }
    return null;
  }

  void _down(PointerDownEvent e) {
    if (_pointer != null || game.won) return;
    final seat = _hit(_seatKeys, e.position), card = seat == null ? _hit(_cardKeys, e.position) : null;
    if (seat == null && card == null) return;
    _pointer = e.pointer;
    _from = e.position;
    _downSeat = seat;
    _downCard = card;
    _dragPet = card != null ? game.puzzle.demands[card].pet : game.whoIn(seat!);
    _dragging = false;
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer || _dragPet == null || game.belts.contains(_dragPet)) return;
    if (!_dragging) {
      if ((e.position - _from).distance < 8) return;
      setState(() {
        _dragging = true;
        _held = null;
      });
      Sfx.i.tick();
    }
    final box = _area.currentContext?.findRenderObject() as RenderBox?;
    if (box != null) _ghost.value = box.globalToLocal(e.position);
  }

  void _up(PointerUpEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    final pet = _dragPet;
    if (!_dragging) {
      if (_downCard != null) {
        _tapPet(pet!);
      } else {
        _tapSeat(_downSeat!);
      }
      return;
    }
    setState(() => _dragging = false);
    final seat = _hit(_seatKeys, e.position, slack: 5);
    if (seat != null) {
      _seat(pet!, seat);
    } else {
      play(() => game.leave(pet!));
    }
  }

  void _cancel(PointerCancelEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    if (_dragging) setState(() => _dragging = false);
  }

  void _tapPet(String pet) {
    if (game.won || game.belts.contains(pet)) return;
    setState(() => _held = _held == pet ? null : pet);
    Sfx.i.tick();
  }

  void _tapSeat(int seat) {
    if (game.won) return;
    final who = game.whoIn(seat), held = _held;
    if (held == null) {
      if (who != null) _tapPet(who);
    } else if (held == who) {
      setState(() => _held = null);
    } else {
      _seat(held, seat);
    }
  }

  void _seat(String pet, int seat) {
    if (play(() => game.seat(pet, seat))) {
      setState(() => _held = null);
      Sfx.i.play('pop', volume: .4);
      Sfx.i.tick();
    }
  }

  void _check() {
    if (!play(game.check)) return;
    setState(() {
      _held = null;
      _checks++;
    });
    if (!game.won) Sfx.i.play('thud', volume: .4);
  }

  void _ask() {
    String? who;
    if (play(() => (who = game.ask()) != null)) {
      setState(() {
        _held = null;
        _helped = who;
      });
      Sfx.i.play('pop', volume: .4);
    }
  }

  (String, String) get _says {
    if (game.won) return ('Everyone’s happy. Off we go!', Mood.love);
    final bad = game.cross, n = game.where.length, held = _held;
    if (bad.isNotEmpty) return (bad.length == 1 ? '${kindOf(bad.first)} isn’t happy.' : '${bad.length} of them are complaining.', Mood.surprised);
    final mood = n > 0 ? Mood.happy : Mood.neutral;
    if (held != null) return (game.where[held] == null ? 'Where does ${kindOf(held)} go?' : 'Moving ${kindOf(held)}. Where to?', mood);
    if (game.full) return ('All in? Let’s ask them.', mood);
    if (_helped != null && game.belts.lastOrNull == _helped) return ('Trust me. ${kindOf(_helped!)} sits there.', mood);
    return (n == 0 ? 'Fussy lot today. Seat them for me?' : '${SeatingGame.seats - n} still on the pavement.', mood);
  }

  @override
  Widget build(BuildContext context) => Stack(key: _area, children: [
        Listener(onPointerDown: _down, onPointerMove: _move, onPointerUp: _up, onPointerCancel: _cancel, child: _page()),
        if (_dragging && _dragPet != null)
          ValueListenableBuilder<Offset>(
            valueListenable: _ghost,
            // Above the finger, so it isn't covered.
            builder: (context, at, child) => Positioned(left: at.dx - 32, top: at.dy - 52, child: child!),
            child: IgnorePointer(child: MoodSprite(_pet(_dragPet!), mood: Mood.surprised, size: 64)),
          ),
      ]);

  Widget _page() => GamePage(
        title: title,
        onHelp: help,
        layouts: GameLayouts(
          stacked: [
            _column(w: 560, bus: (132, 124, 96), card: (274, 104, 12), petS: 64, fs: 18, bubble: 22, gap: 40, bubH: 64),
            _column(w: 376, bus: (92, 84, 64), card: (184, 70, 8), petS: 48, fs: 15, bubble: 17, gap: 20, bubH: 58),
            _column(w: 434, bus: (92, 62, 48), card: (213, 54, 8), petS: 48, fs: 15, bubble: 17, gap: 12, bubH: 54, names: false, tight: true),
          ],
          beside: [
            _sides(bus: (132, 128, 96), card: (234, 108, 12), petS: 48, fs: 18, bubble: 22, gap: 66),
            _sides(bus: (116, 112, 96), card: (213, 96, 10), petS: 48, fs: 16, bubble: 17, gap: 60),
          ],
          fold: (
            GameLayout(Size(501, _busH(84) + 58), (_) => Column(children: [_overhead(336, 17, 58), _bus(92, 84, 64)])),
            GameLayout(const Size(501, 356), (_) => _passengers(501, 246, 88, 9, 64, 16, true, 12)),
          ),
        ),
      );

  static double _busW(double sw) => 3 * sw + 20 + 40;
  static double _busH(double sh) => 2 * sh + 10 + 118;

  GameLayout _column({
    required double w,
    required (double, double, double) bus,
    required (double, double, double) card,
    required double petS,
    required double fs,
    required double bubble,
    required double gap,
    required double bubH,
    bool names = true,
    bool tight = false,
  }) {
    final bh = _busH(bus.$2), cardsH = 3 * card.$2 + 2 * card.$3 + (tight ? 10 : 18) + 52;
    final h = bubH + bh + gap + cardsH;
    return GameLayout(
      Size(w, h),
      (_) => Column(children: [
        _overhead(_busW(bus.$1), bubble, bubH),
        _bus(bus.$1, bus.$2, bus.$3),
        SizedBox(height: gap),
        SizedBox(height: cardsH, child: _passengers(w, card.$1, card.$2, card.$3, petS, fs, names, tight ? 10 : 18)),
      ]),
    );
  }

  GameLayout _sides({required (double, double, double) bus, required (double, double, double) card, required double petS, required double fs, required double bubble, required double gap}) {
    final w = 2 * card.$1 + card.$3, bh = _busH(bus.$2) + 66, ch = 3 * card.$2 + 2 * card.$3 + 24 + 52;
    return GameLayout.beside(
      gap: gap,
      left: Size(w, bh),
      right: Size(w, ch),
      leftSide: () => Column(children: [_overhead(_busW(bus.$1), bubble, 66), _bus(bus.$1, bus.$2, bus.$3)]),
      rightSide: () => _passengers(w, card.$1, card.$2, card.$3, petS, fs, true, 24),
    );
  }

  /// The driver's words, over the driver.
  Widget _overhead(double w, double fs, double h) => SizedBox(
        width: w,
        height: h,
        child: Stack(children: [
          Positioned.fill(bottom: 9, child: Align(alignment: Alignment.bottomLeft, child: BubbleBox(_says.$1, size: fs, maxLines: 1))),
          const Positioned(bottom: 0, left: 36, child: BubbleTail()),
        ]),
      );

  Widget _bus(double sw, double sh, double sp) {
    final w = _busW(sw), h = _busH(sh);
    return Jiggle(
      kind: game.won ? JiggleKind.bob : JiggleKind.none,
      child: SizedBox(
        width: w,
        height: h,
        child: CustomPaint(
          painter: _BusPainter(sh),
          child: Column(children: [
            const SizedBox(height: 38),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SizedBox(
                height: 52,
                child: Row(children: [
                  MoodSprite(_driver, mood: _says.$2),
                  const SizedBox(width: 8),
                  const PxIcon('wheel', size: 24, color: G.faint),
                  const SizedBox(width: 8),
                  Text('Driver', style: px(13, color: G.mute)),
                  const Spacer(),
                  Text('Door', style: px(13, color: G.mute)),
                ]),
              ),
            ),
            const SizedBox(height: 10),
            for (var r = 0; r < 2; r++) ...[
              if (r > 0) const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var c = 0; c < 3; c++) ...[if (c > 0) const SizedBox(width: 10), _seatTile(r * 3 + c, sw, sh, sp)],
              ]),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _seatTile(int k, double w, double h, double sp) {
    final who = game.whoIn(k);
    final cross = who != null && game.cross.contains(who);
    final happy = who != null && game.checked && !cross && !game.won;
    final belt = who != null && game.belts.contains(who) && !game.checked;
    final open = _held != null && who == null;
    final edge = (who != null && _held == who) || open ? C.accent : (cross ? G.wrong : (happy ? G.right : C.quietEdge));
    final low = h < 70;
    final name = _seatNames[k];
    final box = Container(
      width: w,
      height: h,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: cross ? G.wrongBg : (happy ? G.rightBg : (who != null ? C.line : const Color(0xFF352C5E))),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(children: [
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: low ? 14 : (h > 100 ? 28 : 22),
          child: ColoredBox(color: cross ? const Color(0xFF8A3A58) : (happy ? const Color(0xFF2F8A68) : const Color(0xFF6A5DA8))),
        ),
        Positioned.fill(
          bottom: low ? 8 : (h > 100 ? 20 : 16),
          child: Center(
            child: who == null
                ? Text('${name.$1}\n${name.$2}', textAlign: TextAlign.center, style: px(h > 100 ? 16 : 13, color: const Color(0xFFC3BBDD), height: 1.25))
                : Jiggle(
                    kind: game.won ? JiggleKind.bob : JiggleKind.shake,
                    run: cross && _checks > 0 ? _checks : null,
                    phase: k * .17,
                    child: MoodSprite(_pet(who), mood: _face(who), size: sp, opacity: _dragging && _dragPet == who ? .25 : 1),
                  ),
          ),
        ),
      ]),
    );
    return TapTile(
      key: _seatKeys[k],
      bare: true,
      radius: 16,
      label: '${name.$1} ${name.$2} seat${k == 0 ? ', behind the driver' : k == 2 ? ', by the door' : ''}: ${who == null ? 'empty' : '${kindOf(who)}${cross ? ', not happy' : happy ? ', happy' : ''}'}',
      onTap: () => _tapSeat(k),
      child: Stack(clipBehavior: Clip.none, children: [
        who == null
            ? DashedEdge(color: edge, radius: 16, child: box)
            : DecoratedBox(position: DecorationPosition.foreground, decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: edge, width: 2)), child: box),
        if (happy) const Positioned(top: -5, right: -5, child: CornerMark('check', G.right)),
        if (cross) const Positioned(top: -5, right: -5, child: CornerMark('bang', G.wrong)),
        if (belt) const Positioned(top: -5, right: -5, child: CornerMark('belt', C.sky)),
      ]),
    );
  }

  String _face(String pet) => game.won ? Mood.joy : (game.checked ? (game.cross.contains(pet) ? Mood.grumpy : Mood.happy) : Mood.neutral);

  Widget _passengers(double w, double cw, double ch, double g, double sp, double fs, bool names, double gap) {
    if (game.won) {
      return ResultSlot(
        width: min(w, 500),
        card: ResultCard(title: 'Everyone’s happy!', sub: '${game.score} · New bus at midnight', won: true, onShare: share),
      );
    }
    final d = game.puzzle.demands;
    final helps = SeatingGame.maxHelps - game.belts.length;
    final n = game.where.length, ready = game.full && !game.checked;
    return Column(children: [
      for (var r = 0; r < 3; r++) ...[
        if (r > 0) SizedBox(height: g),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [_card(r * 2, d[r * 2], cw, ch, sp, fs, names), SizedBox(width: g), _card(r * 2 + 1, d[r * 2 + 1], cw, ch, sp, fs, names)]),
      ],
      SizedBox(height: gap),
      Row(children: [
        Expanded(child: GameButton(helps > 0 ? 'Ask $_driverName · $helps left' : 'No help left', ink: helps > 0 ? C.accent : G.faint, onTap: _ask)),
        const SizedBox(width: 8),
        Expanded(
          child: GameButton.main(
            ready ? 'All aboard!' : (game.checked ? 'Move someone' : 'Seat ${SeatingGame.seats - n} ${n > 0 ? 'more' : 'pets'}'),
            on: ready,
            onTap: _check,
          ),
        ),
      ]),
    ]);
  }

  Widget _card(int i, Demand d, double w, double h, double sp, double fs, bool names) {
    final on = game.where.containsKey(d.pet), held = _held == d.pet;
    final cross = game.cross.contains(d.pet), happy = game.checked && !cross;
    final quiet = on && !game.checked && !held;
    return TapTile(
      key: _cardKeys[i],
      bare: true,
      radius: 18,
      label: '${kindOf(d.pet)} wants: ${demandText(d)}. ${on ? 'Seated' : 'Waiting'}${cross ? ', not happy' : ''}',
      onTap: () => _tapPet(d.pet),
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          width: w,
          height: h,
          padding: EdgeInsets.symmetric(horizontal: h > 90 ? 14 : 9),
          decoration: BoxDecoration(
            color: held ? C.raisedPressed : (cross ? const Color(0xFF43203A) : (on ? C.bar : G.card)),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: held ? C.accent : (cross ? G.wrong : (on ? G.tile : G.card)), width: 2),
          ),
          child: Row(children: [
            MoodSprite(_pet(d.pet), mood: cross ? Mood.grumpy : (happy ? Mood.happy : Mood.neutral), size: sp, opacity: quiet ? .35 : 1),
            SizedBox(width: h > 90 ? 12 : 8),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (names) ...[Text(kindOf(d.pet), maxLines: 1, style: px(13, color: G.mute, height: 1.1)), const SizedBox(height: 3)],
                Flexible(child: FitText(demandText(d), size: fs, height: 1.15, maxLines: 2)),
              ]),
            ),
          ]),
        ),
        if (happy) const Positioned(top: -5, right: -5, child: CornerMark('check', G.right)),
        if (cross) const Positioned(top: -5, right: -5, child: CornerMark('bang', G.wrong)),
      ]),
    );
  }

  @override
  void help() {
    Widget pic(List<Widget> kids) => ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(width: 84, height: 60, color: G.card, child: Stack(alignment: Alignment.center, children: kids)),
        );
    showHowTo(
      context,
      title: 'Who sits where?',
      intro: 'Everyone has one demand. Find the only seating plan that keeps all six happy.',
      rows: [
        HelpRow(
            picture: pic([Row(mainAxisAlignment: MainAxisAlignment.center, children: [MoodSprite(_pet('dog'), size: 32), const SizedBox(width: 2), MoodSprite(_pet('penguin'), size: 32)])]),
            title: '“Next to”',
            text: 'Side by side, in the same row'),
        HelpRow(
            picture: pic([Positioned(top: -3, child: MoodSprite(_pet('dog'), size: 32)), Positioned(bottom: -3, child: MoodSprite(_pet('frog'), size: 32))]),
            title: '“Right behind”',
            text: 'Same column, back row'),
        HelpRow(
            picture: pic([const Positioned(left: 0, top: 10, width: 8, height: 40, child: ColoredBox(color: Color(0xFFBFE9FF))), MoodSprite(_pet('snail'))]),
            title: '“Window seat”',
            text: 'Any seat on the left or right side'),
      ],
      outro: 'Drag pets to their seats, or tap a pet and then a seat. They only complain once the bus is full.',
      button: game.started ? 'Got it' : 'Let’s go',
    );
  }

  @override
  String get spoiler => 'No spoilers. It shows how you did, not who sat where.';

  @override
  GamePicture get picture => (c, box) {
        final r = Rect.fromCenter(center: box.center, width: min(box.width, 640), height: min(box.height, 440));
        c.drawRRect(RRect.fromRectAndCorners(r, topLeft: const Radius.circular(76), topRight: const Radius.circular(76), bottomLeft: const Radius.circular(40), bottomRight: const Radius.circular(40)), Paint()..color = const Color(0xFF2F8FC4));
        final inner = r.deflate(22);
        c.drawRRect(RRect.fromRectAndRadius(inner, const Radius.circular(44)), Paint()..color = C.bg);
        const g = 24.0;
        final area = inner.deflate(36), w = (area.width - 2 * g) / 3, h = (area.height - g) / 2;
        for (var i = 0; i < SeatingGame.seats; i++) {
          final s = Rect.fromLTWH(area.left + (i % 3) * (w + g), area.top + (i ~/ 3) * (h + g), w, h);
          c.drawRRect(RRect.fromRectAndRadius(s, const Radius.circular(28)), Paint()..color = G.right);
          paintArt(c, Rect.fromCenter(center: s.center, width: 64, height: 64), PxIcon.masks['check']!, const {'X': C.bg});
        }
      };
}

/// The bus from above: roof lights, windows and a door.
class _BusPainter extends CustomPainter {
  final double seat;
  _BusPainter(this.seat);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    RRect rr(Rect r, double top, double bottom) => RRect.fromRectAndCorners(r, topLeft: Radius.circular(top), topRight: Radius.circular(top), bottomLeft: Radius.circular(bottom), bottomRight: Radius.circular(bottom));
    final all = Offset.zero & size;
    canvas.drawRRect(rr(all, 40, 24), p..color = const Color(0xFF1B5C86));
    final body = Rect.fromLTRB(4, 4, size.width - 4, size.height - 10);
    canvas.drawRRect(rr(body, 36, 20), p..color = const Color(0xFF2F8FC4));
    canvas.save();
    canvas.clipRRect(rr(body, 36, 20));
    const glass = Color(0xFFBFE9FF);
    canvas.drawRRect(rr(Rect.fromLTWH(44, 10, size.width - 88, 18), 10, 4), p..color = glass);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(14, 34, size.width - 14, size.height - 16), const Radius.circular(18)), p..color = G.card);
    for (var r = 0; r < 2; r++) {
      final y = 100 + r * (seat + 10) + 8, h = seat - 16;
      for (final x in [4.0, size.width - 14]) {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, 10, h), const Radius.circular(4)), p..color = glass);
      }
    }
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(size.width - 18, 40, 14, 48), const Radius.circular(4)), p..color = C.accent);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BusPainter old) => old.seat != seat;
}
