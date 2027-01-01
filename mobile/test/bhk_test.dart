import 'package:easydeals/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('BHK choices are grouped', () {
    const m = {
      '2 bhk': '2 BHK', "It's 2.5 BHK": '2.5 BHK', 'ITS 2.5 BHK': '2.5 BHK', 'Its 2.5 bhk BHK': '2.5 BHK', 'Its 5  BHK': '5 BHK', '5 bhk BHK': '5 BHK',
      'Its 5 BHK Villa': '5 BHK', "It's 2.5 BHK Bungalow": '2.5 BHK', '4+ BHK': '4+ BHK', '1 RK': '1 RK', '-': 'Other', ' ': 'Other',
      'LESIURE TOWN ( 1, 2 & 3 BHK FLATS)': 'Other', 'There is 2+2 BHK Combined Flat as Duplex.': 'Other',
    };
    m.forEach((k, v) => expect(bhkName(k), v, reason: k));
    final l = ['Other', '4.5 BHK', '4+ BHK', '1.5 BHK', '1 BHK', '4 BHK', '1 RK']..sort((a, b) => bhkRank(a).compareTo(bhkRank(b)));
    expect(l, ['1 RK', '1 BHK', '1.5 BHK', '4 BHK', '4+ BHK', '4.5 BHK', 'Other']);
  });
}
