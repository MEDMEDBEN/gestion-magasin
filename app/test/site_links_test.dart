import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_magasin/features/site/presentation/site_links_tab.dart';

void main() {
  test('adresse de catégorie : même règle que le site', () {
    expect(siteCategorySlug('Éclairage LED & Spots'), 'eclairage-led-spots');
    expect(
      siteCategorySlug('  Rails magnétiques 48V '),
      'rails-magnetiques-48v',
    );
    expect(
      siteCategoryUrl('Appliques'),
      'https://lookman-elec.com/boutique/appliques',
    );
  });
}
