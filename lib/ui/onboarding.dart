import 'package:flutter/material.dart';

import '../core/app.dart';
import '../core/models.dart';
import '../core/state.dart';
import '../core/tokens.dart';
import 'all_screen.dart';
import 'kit.dart';

/// Step 1: pick up to 3 pets.
class PickScreen extends StatefulWidget {
  const PickScreen({super.key});

  @override
  State<PickScreen> createState() => _PickScreenState();
}

class _PickScreenState extends State<PickScreen> {
  final List<String> _picked = [];
  String _filter = 'all';

  void _toggle(Pet p) {
    setState(() {
      if (_picked.contains(p.id)) {
        _picked.remove(p.id);
      } else if (_picked.length >= AppState.maxPets) {
        toast(context, 'You can adopt 3 pets. Tap one of yours to swap it out.');
      } else {
        _picked.add(p.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final pets = Pp.reg.visible(now, const <String>{});
    final habs = habitats.keys.where((h) => pets.any((p) => p.habitat == h)).toList();
    final list = pets.where((p) => _filter == 'all' || p.habitat == _filter).toList();
    final n = _picked.length;
    final wide = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: CustomScrollView(slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 32, 20, 0),
                    sliver: SliverToBoxAdapter(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Step 1 of 2', style: px(13, color: C.mute)),
                        const SizedBox(height: 6),
                        Text('Pick your pets', style: titleStyle(wide ? 48 : 36)),
                        const SizedBox(height: 8),
                        Text('Choose up to 3 to adopt. You can still meet the rest any time.', style: px(15, color: C.mute, height: 1.4)),
                      ]),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                    sliver: SliverToBoxAdapter(
                      child: Wrap(spacing: 8, runSpacing: 8, children: [
                        PxChip('Everyone', selected: _filter == 'all', onTap: () => setState(() => _filter = 'all')),
                        for (final h in habs) PxChip(habitats[h]!, selected: _filter == h, onTap: () => setState(() => _filter = h)),
                      ]),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 124, mainAxisExtent: 116, crossAxisSpacing: 10, mainAxisSpacing: 10),
                      delegate: SliverChildBuilderDelegate((context, i) {
                        final p = list[i];
                        final idx = _picked.indexOf(p.id);
                        final dim = n >= AppState.maxPets && idx < 0;
                        return Opacity(
                          opacity: dim ? .45 : 1,
                          child: Stack(children: [
                            Positioned.fill(child: PetCard(pet: p, mine: idx >= 0, onTap: () => _toggle(p), hideBadge: idx >= 0, showMineTag: false)),
                            if (idx >= 0)
                              Positioned(
                                top: 6,
                                right: 6,
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(color: C.accent, borderRadius: BorderRadius.circular(6)),
                                  child: Text('${idx + 1}', style: px(13, w: 700, color: C.onAccent)),
                                ),
                              ),
                          ]),
                        );
                      }, childCount: list.length),
                    ),
                  ),
                ]),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                decoration: const BoxDecoration(color: C.bar, border: Border(top: BorderSide(color: C.raised))),
                child: Row(children: [
                  for (var i = 0; i < AppState.maxPets; i++) ...[
                    Container(
                      width: 44,
                      height: 44,
                      margin: const EdgeInsets.only(right: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: C.raised,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: i < n ? C.accent : C.line, width: 2),
                      ),
                      child: i < n ? PetSprite(Pp.reg.byId(_picked[i])!, size: 32) : null,
                    ),
                  ],
                  const SizedBox(width: 6),
                  Expanded(
                    child: PrimaryButton(
                      n == 0 ? 'Pick a pet' : 'Adopt $n pet${n > 1 ? 's' : ''}',
                      height: 52,
                      onTap: n == 0 ? null : () => Pp.state.finishPick(List.of(_picked)),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Step 2 on the web: the app is where widgets live.
class GetAppScreen extends StatelessWidget {
  const GetAppScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final first = Pp.state.adopted.isEmpty ? null : Pp.reg.byId(Pp.state.adopted.first);
    final name = first == null ? 'your pet' : Pp.state.nameOf(first.id, first.name);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 32, 20, 24), children: [
              Text('Step 2 of 2', style: px(13, color: C.mute)),
              const SizedBox(height: 6),
              Text('Take them with you', style: titleStyle(36)),
              const SizedBox(height: 8),
              Text('In the app, $name can live on your home screen as a widget. Tap it there to boop, no need to open anything.',
                  style: px(15, color: C.mute, height: 1.4)),
              const SizedBox(height: 20),
              if (first != null) _WidgetPreview(pet: first),
              const SizedBox(height: 20),
              const StoreButtons(stacked: true),
              const SizedBox(height: 12),
              PrimaryButton('Continue on web', onTap: Pp.state.finishGetApp),
            ]),
          ),
        ),
      ),
    );
  }
}

class _WidgetPreview extends StatelessWidget {
  final Pet pet;
  const _WidgetPreview({required this.pet});

  @override
  Widget build(BuildContext context) {
    final line = pet.puns.isNotEmpty ? pet.puns.first : pet.soundLine;
    return Container(
      height: 230,
      decoration: BoxDecoration(color: const Color(0xFF0E2238), borderRadius: BorderRadius.circular(22)),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('9:41', style: px(28, color: const Color(0xFFE2E9F4))),
        const Spacer(),
        Container(
          height: 150,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [habitatColor(pet.habitat), habitatColor(pet.habitat), C.surface, C.surface],
              stops: const [0, .28, .28, 1],
            ),
          ),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            PetSprite(pet, size: 96),
            const SizedBox(width: 10),
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                  decoration: BoxDecoration(color: C.bubble, borderRadius: BorderRadius.circular(10), boxShadow: const [BoxShadow(color: C.edge, offset: Offset(0, 4))]),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(width: 6, height: 6, color: C.accent),
                      const SizedBox(width: 5),
                      Text('pun', style: px(11, w: 700, color: C.onBubbleMute)),
                    ]),
                    Text(line, maxLines: 3, overflow: TextOverflow.ellipsis, style: px(14, w: 600, color: C.onBubble, height: 1.3)),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}
