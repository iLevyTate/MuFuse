// A2UI v1.0 cards, the messages (034, https://a2ui.org): the cards in the chat by surface id,
// changed by createSurface / updateComponents / updateDataModel / deleteSurface, and values bound
// to a card's data model with {"@path": "/a/b"}. Pure Dart; a2ui.dart draws them.

const a2uiVersion = '1.0';

/// One card: its components by id and its data model.
class A2uiSurface {
  const A2uiSurface(this.id, this.components, this.data);
  final String id;
  final Map<String, Map<String, dynamic>> components;
  final Map<String, dynamic> data;
}

/// The cards after one A2UI message; another version, or a card not known, changes nothing.
Map<String, A2uiSurface> reduceA2ui(Map<String, A2uiSurface> cards, Map<String, dynamic> m) {
  if (m['version'] != a2uiVersion) return cards;
  Map<String, dynamic>? body(String key) => m[key] is Map ? Map<String, dynamic>.from(m[key] as Map) : null;
  final create = body('createSurface');
  if (create != null) {
    final id = '${create['surfaceId']}';
    final comps = {
      for (final c in (create['components'] as List? ?? const []))
        if (c is Map) '${c['id']}': Map<String, dynamic>.from(c),
    };
    final data = create['dataModel'] is Map ? Map<String, dynamic>.from(create['dataModel'] as Map) : <String, dynamic>{};
    return {...cards, id: A2uiSurface(id, comps, data)};
  }
  final update = body('updateComponents');
  if (update != null) {
    final card = cards['${update['surfaceId']}'];
    if (card == null) return cards;
    final comps = {...card.components};
    for (final c in (update['components'] as List? ?? const [])) {
      if (c is Map) comps['${c['id']}'] = Map<String, dynamic>.from(c);
    }
    return {...cards, card.id: A2uiSurface(card.id, comps, card.data)};
  }
  final data = body('updateDataModel');
  if (data != null) {
    final card = cards['${data['surfaceId']}'];
    if (card == null) return cards;
    final path = '${data['path'] ?? '/'}';
    return {...cards, card.id: A2uiSurface(card.id, card.components, _put(card.data, path, data['value']))};
  }
  final delete = body('deleteSurface');
  if (delete != null) return {...cards}..remove('${delete['surfaceId']}');
  return cards;
}

/// The data model with `value` at the JSON Pointer `path` (null removes it; "/" replaces all).
Map<String, dynamic> _put(Map<String, dynamic> data, String path, Object? value) {
  final keys = [for (final k in path.split('/')) if (k.isNotEmpty) k.replaceAll('~1', '/').replaceAll('~0', '~')];
  if (keys.isEmpty) return value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
  Map<String, dynamic> into(Map<String, dynamic> m, int i) {
    final out = {...m};
    if (i == keys.length - 1) {
      value == null ? out.remove(keys[i]) : out[keys[i]] = value;
    } else {
      final next = out[keys[i]] is Map ? Map<String, dynamic>.from(out[keys[i]] as Map) : <String, dynamic>{};
      out[keys[i]] = into(next, i + 1);
    }
    return out;
  }

  return into(data, 0);
}

/// A literal, or the value at {"@path": "/a/b"} in the data model.
Object? resolveValue(Object? v, Map<String, dynamic> data) {
  if (v is Map && v['@path'] is String) {
    Object? at = data;
    for (final k in (v['@path'] as String).split('/')) {
      if (k.isEmpty) continue;
      at = at is Map ? at[k.replaceAll('~1', '/').replaceAll('~0', '~')] : null;
    }
    return at;
  }
  return v;
}
