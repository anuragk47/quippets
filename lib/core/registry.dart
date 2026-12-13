import 'dart:convert';

import 'package:flutter/services.dart';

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
    for (final c in (idx['collections'] as List).cast<Map<String, dynamic>>()) {
      final files = (c['pets'] as List).cast<String>();
      final ids = <String>[];
      for (final f in files) {
        final j = jsonDecode(await rootBundle.loadString('assets/pets/$f')) as Map<String, dynamic>;
        final p = Pet.fromJson(j, c['id'] as String);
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
  String? badgeFor(Pet p, DateTime now) {
    final c = collectionOf(p);
    if (c.showcase && c.isActive(now) && c.badge != null) return c.badge;
    return p.isNew ? 'New' : null;
  }
}
