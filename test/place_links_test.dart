import 'package:erasmus_hub/features/places/place_links.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('googleMapsUri', () {
    test('accepts google.com/maps and maps.app.goo.gl over https', () {
      for (final link in [
        'https://www.google.com/maps/place/Delft',
        'https://google.com/maps/search/?api=1&query=Dok+Coffee',
        'https://maps.app.goo.gl/abc123',
        '  https://maps.app.goo.gl/abc123  ',
      ]) {
        expect(googleMapsUri(link), isNotNull, reason: link);
      }
    });

    test('rejects other hosts, http and look-alikes', () {
      for (final link in [
        '',
        'http://maps.app.goo.gl/abc',
        'https://maps.app.goo.gl/',
        'https://evil.com/maps',
        'https://google.com.evil.com/maps',
        'https://www.google.com/search?q=maps',
        'https://user@google.com/maps',
        'google.com/maps',
        'https://maps.app.goo.gl/a b',
      ]) {
        expect(googleMapsUri(link), isNull, reason: link);
      }
    });
  });

  test('validateMapsUrl allows empty and explains a wrong link', () {
    expect(validateMapsUrl(null), isNull);
    expect(validateMapsUrl('  '), isNull);
    expect(validateMapsUrl('https://maps.app.goo.gl/x1'), isNull);
    expect(validateMapsUrl('https://bing.com/maps'), mapsUrlError);
  });

  test('validatePhotoUrl needs an https link', () {
    expect(validatePhotoUrl(''), isNull);
    expect(validatePhotoUrl('https://picsum.photos/200'), isNull);
    expect(validatePhotoUrl('http://picsum.photos/200'), photoUrlError);
    expect(validatePhotoUrl('https://'), photoUrlError);
    expect(validatePhotoUrl('photo.jpg'), photoUrlError);
  });
}
