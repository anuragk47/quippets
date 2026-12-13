import 'package:flutter/material.dart';

import '../core/app.dart';
import '../core/models.dart';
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
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(child: Text('All pets', style: titleStyle(30))),
                Text('${mine.length} of 3 adopted', style: px(14, color: C.mute)),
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
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                PxChip('Everyone', selected: _filter == 'all', onTap: () => setState(() => _filter = 'all')),
                PxChip('Mine', selected: _filter == 'mine', onTap: () => setState(() => _filter = 'mine')),
                for (final h in habs) PxChip(habitats[h]!, selected: _filter == h, onTap: () => setState(() => _filter = h)),
              ]),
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
                (context, i) => PetCard(pet: list[i], mine: mine.contains(list[i].id), onTap: () => widget.onOpen(list[i].id)),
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
  const PetCard({super.key, required this.pet, required this.mine, required this.onTap, this.hideBadge = false, this.showMineTag = true});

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
                PetSprite(pet, size: 64),
                const SizedBox(height: 4),
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: px(13)),
              ]),
            ),
          ),
          if (mine && showMineTag)
            Positioned(top: 6, right: 6, child: _tag('Mine')),
          if (!mine && badge != null)
            Positioned(top: 6, right: 6, child: _tag(badge)),
        ]),
      ),
    );
  }

  Widget _tag(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: C.accent, borderRadius: BorderRadius.circular(6)),
        child: Text(t, style: px(11, w: 700, color: C.onAccent)),
      );
}
