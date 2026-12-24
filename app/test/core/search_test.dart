import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_magasin/core/search.dart';

void main() {
  const lampe = 'Lampe LED 12W E27 LMP-012 6130000000012';
  const cable = 'Câble rigide 3G2,5 rouleau 100 m';

  test('une lettre, mots dans le désordre, sans accents', () {
    expect(matchesSearch(lampe, 'l'), isTrue);
    expect(matchesSearch(lampe, 'led lampe'), isTrue);
    expect(matchesSearch(cable, 'cable'), isTrue);
    expect(matchesSearch(cable, '3g2.5'), isTrue);
    expect(matchesSearch(lampe, '0012'), isTrue);
  });

  test('faute de frappe tolérée dès 4 lettres, pas avant', () {
    expect(matchesSearch(lampe, 'lanpe'), isTrue);
    expect(matchesSearch(cable, 'rouleu'), isTrue);
    expect(matchesSearch(lampe, 'xed'), isFalse);
    expect(matchesSearch(lampe, 'spot'), isFalse);
  });

  test('classement : début de mot avant le reste', () {
    final found = searchFilter(
      ['Interrupteur blanc', 'Lampe LED', 'Applique murale'],
      'la',
      (s) => s,
    );
    expect(found.first, 'Lampe LED');
    expect(searchFilter(['a', 'b'], '  ', (s) => s), ['a', 'b']);
  });
}
