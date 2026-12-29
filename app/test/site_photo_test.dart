import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_magasin/core/photos.dart';
import 'package:image/image.dart' as img;

void main() {
  test('photo du site déjà bonne : envoyée telle quelle', () {
    final jpeg = img.encodeJpg(img.Image(width: 800, height: 600), quality: 95);
    expect(identical(compressSitePhoto(jpeg), jpeg), isTrue);
  });

  test('grande photo : réduite à 2 400 px au plus, format gardé', () {
    final big = img.encodeJpg(img.Image(width: 4000, height: 3000));
    final out = img.decodeImage(compressSitePhoto(big)!)!;
    expect(out.width, 2400);
    expect(out.height, 1800);
  });
}
