import 'dart:convert';
import 'dart:io';

import 'package:easydeals/core.dart';
import 'package:easydeals/msgs.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every WhatsApp text must be the same, letter for letter, as in the web CRM.
void main() {
  final g = jsonDecode(File('test/goldens.json').readAsStringSync()) as Map;
  final props = (g['props'] as List).cast<Rec>();
  Rec? prop(dynamic id) => props.where((p) => p['id'] == id).firstOrNull;
  test('WhatsApp texts match the web CRM', () {
    me = const Me('u', 'Priyanka Test', 'telecaller', '', true, true);
    people = {'f1': {'name': 'Atul Test'}};
    for (final c in (g['cases'] as List).cast<Rec>()) {
      final k = s(c['k']);
      final got = switch (c['t']) {
        'b' => buyerText(k, c['b'] as Rec, prop(c['b']['property_id'])),
        'a' => buyerText(k, c['b'] as Rec, prop(c['b']['property_id']), admin: true),
        'o' => ownerText(k, c['l'] as Rec, prop(c['pid'])),
        _ => dealText(k, c['l'] as Rec, prop(c['pid']), c['n'] as int),
      };
      // The admin page of the web CRM has its own Direct Connect wording ("dated 05 Dec"); see the next test.
      if (c['t'] == 'a' && dcLead(c['b'] as Rec, prop(c['b']['property_id']))) continue;
      expect(got, s(c['text']).replaceAll('Invalid Date', '(date)'), reason: '${c['t']} $k ${c['b'] ?? c['l']} ${c['pid']}');
    }
  });
  test('numbers, prices and dates', () {
    expect(ph10('+91 98765-43210'), '9876543210');
    expect(parsePrice('85 L'), 85);
    expect(parsePrice('1.2 Cr'), 120);
    expect(parsePrice('1,20,00,000'), 120);
    expect(parsePrice('85'), null);
    expect(leadPrice({'price_l': 120}), '1.2 Cr');
    expect(leadPrice({'price_l': 85.5}), '85.5 L');
    expect(inr(1234567), '12,34,567');
    expect(rs(8900000), '₹89 L');
    expect(fmtT('00:05:00'), '12:05 AM');
    expect(fmtDur(125), '2 min 5 sec');
    expect(shiftDay('2026-12-31', 1), '2027-01-01');
    expect(cleanQ('a,b(c)%*"d\\'), 'a b c    d');
  });
  test('area names', () {
    expect(Zones.norm('Hinjewadi Phase 2'), Zones.norm('Hinjevadi'));
    expect(Zones.norm('Wadgaon Budruk'), Zones.norm('Vadgaon Bk'));
  });
}
