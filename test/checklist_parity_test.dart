import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_holiday/checklist/checklist_builder.dart';

// The app must build exactly the website's checklist: the ticks are saved under the item keys
// and shown on both. test/fixtures/checklist_expected.json is what the website's
// travel-checklist.js builds for a few plans (tools/gen_checklist_fixture.js).
void main() {
  final expected = (jsonDecode(File('test/fixtures/checklist_expected.json').readAsStringSync()) as Map).cast<String, dynamic>();

  for (final entry in expected.entries) {
    group('checklist "${entry.key}"', () {
      final want = (entry.value as Map).cast<String, dynamic>();
      final got = buildChecklist((want['plan'] as Map).cast<String, dynamic>());

      test('same groups, in the same order', () {
        expect(got.groups.map((g) => g.name).toList(), [for (final g in want['groups'] as List) g['name']]);
      });

      test('same items, keys, texts and reasons', () {
        for (final (i, g) in (want['groups'] as List).indexed) {
          final mine = got.groups[i];
          expect(
            [for (final it in mine.items) [it.key, it.text, it.why]],
            [for (final it in g['items'] as List) [it['key'], it['text'], it['why']]],
            reason: 'group ${g['name']}',
          );
        }
      });

      test('same shopping searches', () {
        for (final (i, g) in (want['groups'] as List).indexed) {
          expect([for (final it in got.groups[i].items) it.shop], [for (final it in g['items'] as List) it['shop']], reason: 'group ${g['name']}');
        }
      });

      test('same facts, travellers, days, home and stores', () {
        expect(got.facts, want['facts']);
        expect(got.who, want['who']);
        expect(got.days, want['days']);
        expect(got.home, want['home']);
        expect(got.stores.map((s) => s.name).toList(), want['stores']);
      });
    });
  }

  test('own items get "my:" keys and land in their group', () {
    final c = buildChecklist({'trip': <String, dynamic>{}});
    final st = ChecklistState(custom: [const CustomItem(cat: 'Money', item: 'Travel card', id: 'abc'), const CustomItem(cat: 'My items', item: 'Kite', id: 'k1')]);
    final groups = groupsWithCustom(c, st);
    expect(groups.firstWhere((g) => g.name == 'Money').items.last.key, 'my:abc');
    expect(groups.last.name, 'My items');
    expect(groups.last.items.single.customId, 'k1');
  });

  test('checklist state round-trips the website format', () {
    final st = ChecklistState.fromJson({
      'done': {'documents:passport': true, 'money:cash': false},
      'custom': [
        {'cat': 'Money', 'item': ' Travel card ', 'id': 'x1'},
        {'cat': 'Money', 'item': '', 'id': 'x2'},
      ],
    });
    expect(st.done, {'documents:passport': true});
    expect(st.custom.single.item, 'Travel card');
    expect(st.toJson(), {
      'done': {'documents:passport': true},
      'custom': [
        {'cat': 'Money', 'item': 'Travel card', 'id': 'x1'},
      ],
    });
  });
}
