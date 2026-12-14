import 'dart:convert';
import 'dart:ui' show Color;

import 'package:flutter/services.dart';

import '../stage/face.dart';
import 'models.dart';

/// Loads assets/pets/index.json and every pet file it lists.
class PetRegistry {
  final List<PetCollection> collections;
  final Map<String, Pet> _pets; // insertion order = display order

  PetRegistry(this.collections, this._pets);

  static Future<PetRegistry> load() async {
    final idx = jsonDecode(await rootBundle.loadString('assets/pets/index.json')) as Map<String, dynamic>;
    final cols = <PetCollection>[];
    final pets = <String, Pet>{};
    final rawCols = (idx['collections'] as List).cast<Map<String, dynamic>>();
    // Fetch every pet file at once: one round trip instead of one per pet.
    final files = [for (final c in rawCols) ...(c['pets'] as List).cast<String>()];
    final loaded = await Future.wait([
      ...files.map((f) => rootBundle.loadString('assets/pets/$f')),
      rootBundle.loadString('assets/pets/faces.json'),
    ]);
    FaceGlyphs.load(jsonDecode(loaded.last) as Map<String, dynamic>);
    final byFile = Map.fromIterables(files, loaded.sublist(0, files.length));
    for (final c in rawCols) {
      final ids = <String>[];
      for (final f in (c['pets'] as List).cast<String>()) {
        final p = Pet.fromJson(jsonDecode(byFile[f]!) as Map<String, dynamic>, c['id'] as String);
        pets[p.id] = p;
        ids.add(p.id);
      }
      cols.add(PetCollection(
        id: c['id'] as String,
        name: c['name'] as String,
        blurb: (c['blurb'] as String?) ?? '',
        showcase: (c['showcase'] as bool?) ?? false,
        from: c['from'] as String?,
        to: c['to'] as String?,
        hideOutsideWindow: (c['hideOutsideWindow'] as bool?) ?? false,
        badge: c['badge'] as String?,
        color: _hex(c['badgeColor'] as String?),
        icon: c['badgeIcon'] as String?,
        petIds: ids,
      ));
    }
    return PetRegistry(cols, pets);
  }

  Pet? byId(String id) => _pets[id];
  Iterable<Pet> get all => _pets.values;

  PetCollection collectionOf(Pet p) => collections.firstWhere((c) => c.id == p.collectionId);

  /// Pets that can be shown and adopted right now. Seasonal pets outside
  /// their window are hidden, unless already adopted.
  List<Pet> visible(DateTime now, Set<String> adopted) {
    return _pets.values.where((p) {
      final c = collectionOf(p);
      return !c.hideOutsideWindow || c.isActive(now) || adopted.contains(p.id);
    }).toList();
  }

  List<PetCollection> activeShowcases(DateTime now) =>
      collections.where((c) => c.showcase && c.isActive(now)).toList();

  /// Badge for a pet card: the collection's badge while showcased, or 'New'.
  /// The showcase collection whose badge this pet wears right now, if any.
  PetCollection? badgeCollection(Pet p, DateTime now) {
    final c = collectionOf(p);
    return c.showcase && c.isActive(now) && c.badge != null ? c : null;
  }

  String? badgeFor(Pet p, DateTime now) {
    final c = collectionOf(p);
    if (c.showcase && c.isActive(now) && c.badge != null) return c.badge;
    return p.isNew ? 'New' : null;
  }
}

Color? _hex(String? h) {
  if (h == null) return null;
  final v = int.tryParse(h.replaceFirst('#', ''), radix: 16);
  if (v == null) return null;
  return Color(h.length <= 7 ? 0xFF000000 | v : v);
}
