import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app.dart';
import '../core/models.dart';
import '../core/sfx.dart';
import '../core/tokens.dart';
import 'kit.dart';

/// All pets: showcases (e.g. Christmas specials) on top, filters, grid.
class AllScreen extends StatefulWidget {
  final ValueChanged<String> onOpen;
  final bool wide;
  const AllScreen({super.key, required this.onOpen, this.wide = false});

  @override
  State<AllScreen> createState() => _AllScreenState();
}

class _AllScreenState extends State<AllScreen> {
  String _filter = 'all';
  final Map<String, int> _hops = {};
  final Map<String, String> _chat = {};
  final List<Timer> _timers = [];
  int _wakeSeq = 0;

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  /// Everyone on screen hops and pipes up, one after another.
  void _wakeAll(List<Pet> pets) {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    final seq = ++_wakeSeq;
    final reduce = MediaQuery.of(context).disableAnimations;
    var sounds = 0;
    for (var i = 0; i < pets.length; i++) {
      final p = pets[i];
      _timers.add(Timer(Duration(milliseconds: i * 70), () {
        if (!mounted || seq != _wakeSeq) return;
        // A few voices, not a wall of noise.
        if (i % 4 == 0 && sounds < 6) {
          sounds++;
          Sfx.i.play(p.sound, volume: .45);
        }
        setState(() {
          if (!reduce) _hops[p.id] = (_hops[p.id] ?? 0) + 1;
          _chat[p.id] = p.soundLine;
        });
        _timers.add(Timer(const Duration(milliseconds: 1700), () {
          if (!mounted || seq != _wakeSeq) return;
          setState(() => _chat.remove(p.id));
        }));
      }));
    }
    Sfx.i.tick();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Pp.state,
      builder: (context, _) {
        final now = DateTime.now();
        final s = Pp.state;
        final mine = s.adopted.toSet();
        final visible = Pp.reg.visible(now, mine);
        final habs = habitats.keys.where((h) => visible.any((p) => p.habitat == h)).toList();
        final list = visible.where((p) {
          if (_filter == 'all') return true;
          if (_filter == 'mine') return mine.contains(p.id);
          return p.habitat == _filter;
        }).toList();
        final showcases = Pp.reg.activeShowcases(now);
        final pad = widget.wide ? 32.0 : 20.0;

        return CustomScrollView(slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(pad, 8, pad, 0),
            sliver: SliverToBoxAdapter(
              child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('All pets', style: titleStyle(30)),
                    const SizedBox(height: 2),
                    Text('${mine.length} of 3 adopted', style: px(14, color: C.mute)),
                  ]),
                ),
                Semantics(
                  button: true,
                  child: Material(
                    color: C.accent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: () => _wakeAll(list),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        child: Text('Wake everyone', style: px(14, w: 700, color: C.onAccent)),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ),
          for (final c in showcases)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(pad, 16, pad, 0),
              sliver: SliverToBoxAdapter(child: _Showcase(collection: c, onOpen: widget.onOpen)),
            ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(pad, 16, pad, 12),
            sliver: SliverToBoxAdapter(
              child: PxTabs(
                tabs: [('all', 'Everyone'), ('mine', 'Mine'), for (final h in habs) (h, habitats[h]!)],
                selected: _filter,
                onSelect: (k) => setState(() => _filter = k),
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(pad, 0, pad, 24),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 132,
                mainAxisExtent: 116,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, i) => PetCard(
                  pet: list[i],
                  mine: mine.contains(list[i].id),
                  onTap: () => widget.onOpen(list[i].id),
                  hopSeq: _hops[list[i].id] ?? 0,
                  chat: _chat[list[i].id],
                ),
                childCount: list.length,
              ),
            ),
          ),
          if (list.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('No pets here yet.', textAlign: TextAlign.center, style: px(15, color: C.mute)),
              ),
            ),
        ]);
      },
    );
  }
}

class _Showcase extends StatelessWidget {
  final PetCollection collection;
  final ValueChanged<String> onOpen;
  const _Showcase({required this.collection, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final pets = collection.petIds.map((id) => Pp.reg.byId(id)).whereType<Pet>().toList();
    final mine = Pp.state.adopted.toSet();
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 0, 16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2350),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: C.accent.withAlpha(90), width: 2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: Row(children: [
            Expanded(child: Text(collection.name, style: px(22, w: 700, color: C.accent))),
            if (collection.badge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: C.accent, borderRadius: BorderRadius.circular(8)),
                child: Text(collection.badge!, style: px(12, w: 700, color: C.onAccent)),
              ),
          ]),
        ),
        if (collection.blurb.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 16),
            child: Text(collection.blurb, style: px(14, color: C.mute, height: 1.35)),
          ),
        const SizedBox(height: 12),
        SizedBox(
          height: 116,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(right: 16),
            itemCount: pets.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) => SizedBox(
              width: 112,
              child: PetCard(pet: pets[i], mine: mine.contains(pets[i].id), onTap: () => onOpen(pets[i].id), hideBadge: true),
            ),
          ),
        ),
      ]),
    );
  }
}

class PetCard extends StatelessWidget {
  final Pet pet;
  final bool mine;
  final VoidCallback onTap;
  final bool hideBadge;
  final bool showMineTag;
  final int hopSeq; // bump to make the pet hop
  final String? chat; // short bubble over the tile
  const PetCard({super.key, required this.pet, required this.mine, required this.onTap, this.hideBadge = false, this.showMineTag = true, this.hopSeq = 0, this.chat});

  @override
  Widget build(BuildContext context) {
    final badge = hideBadge ? null : Pp.reg.badgeFor(pet, DateTime.now());
    final name = Pp.state.nameOf(pet.id, pet.name);
    return Semantics(
      button: true,
      label: '$name, ${mine ? 'adopted' : 'not adopted'}',
      child: Pressable(
        onTap: onTap,
        radius: 14,
        padding: EdgeInsets.zero,
        color: C.surface,
        border: mine ? Border.all(color: C.accent, width: 2) : null,
        child: Stack(children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Column(children: [
                const Expanded(flex: 68, child: SizedBox.expand()),
                Expanded(flex: 32, child: Container(color: habitatColor(pet.habitat))),
              ]),
            ),
          ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                _hop(PetSprite(pet, size: 64)),
                const SizedBox(height: 4),
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: px(13)),
              ]),
            ),
          ),
          if (mine && showMineTag && chat == null)
            Positioned(top: 6, right: 6, child: _tag('Mine')),
          if (!mine && badge != null && chat == null)
            Positioned(top: 6, right: 6, child: _tag(badge)),
          if (chat != null)
            Positioned(
              top: 5,
              left: 4,
              right: 4,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(color: C.bubble, borderRadius: BorderRadius.circular(7), boxShadow: const [BoxShadow(color: C.edge, offset: Offset(0, 2))]),
                  child: Text(chat!, maxLines: 1, overflow: TextOverflow.ellipsis, style: px(12, w: 600, color: C.onBubble)),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  /// A quick hop with a squash on landing, replayed whenever hopSeq changes.
  Widget _hop(Widget child) {
    if (hopSeq == 0) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey(hopSeq),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 520),
      child: child,
      builder: (context, t, c) {
        final lift = t < .7 ? sin(t / .7 * pi) * 16 : 0.0;
        final squash = t >= .7 ? sin((t - .7) / .3 * pi) * .14 : 0.0;
        return Transform.translate(
          offset: Offset(0, -lift),
          child: Transform.scale(scaleX: 1 + squash, scaleY: 1 - squash, alignment: Alignment.bottomCenter, child: c),
        );
      },
    );
  }

  Widget _tag(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: C.accent, borderRadius: BorderRadius.circular(6)),
        child: Text(t, style: px(11, w: 700, color: C.onAccent)),
      );
}
