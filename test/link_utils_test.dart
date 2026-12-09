import 'package:erasmus_hub/core/utils/link_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a full https address is kept as typed', () {
    expect(
      webUri('https://www.linkedin.com/in/ada-lovelace'),
      Uri.parse('https://www.linkedin.com/in/ada-lovelace'),
    );
  });

  test('a missing scheme becomes https and spaces around are trimmed', () {
    expect(
      webUri('  linkedin.com/in/ada  '),
      Uri.parse('https://linkedin.com/in/ada'),
    );
  });

  test('http links are allowed', () {
    expect(webUri('http://example.com/ada'), isNotNull);
  });

  test('empty text, free text and spaces are not links', () {
    expect(webUri(''), isNull);
    expect(webUri('   '), isNull);
    expect(webUri('ada lovelace'), isNull);
    expect(webUri('linkedin'), isNull);
  });

  test('other schemes are refused', () {
    expect(webUri('javascript:alert(1)'), isNull);
    expect(webUri('ftp://example.com/file'), isNull);
    expect(webUri('mailto:ada@example.com'), isNull);
    expect(webUri('tel:+905551112233'), isNull);
  });

  group('instagramUri', () {
    final expected = Uri.parse('https://www.instagram.com/onurutku_batmaz');

    test('a handle with or without @ becomes the profile link', () {
      expect(instagramUri('@onurutku_batmaz'), expected);
      expect(instagramUri('onurutku_batmaz'), expected);
      expect(instagramUri('  @onurutku_batmaz '), expected);
    });

    test('a full Instagram address is kept', () {
      expect(
        instagramUri('https://www.instagram.com/onurutku_batmaz'),
        expected,
      );
      expect(
        instagramUri('instagram.com/onurutku_batmaz'),
        Uri.parse('https://instagram.com/onurutku_batmaz'),
      );
    });

    test('empty text, spaces, long names and other sites are refused', () {
      expect(instagramUri(''), isNull);
      expect(instagramUri('two words'), isNull);
      expect(instagramUri('a' * 31), isNull);
      expect(instagramUri('https://example.com/onur'), isNull);
      expect(instagramUri('javascript:alert(1)'), isNull);
    });
  });

  test('instagramHandle drops a leading @ and spaces', () {
    expect(instagramHandle('@onurutku_batmaz'), 'onurutku_batmaz');
    expect(instagramHandle('  onurutku_batmaz '), 'onurutku_batmaz');
    expect(instagramHandle(''), '');
  });

  test('validateInstagramHandle allows empty and real usernames only', () {
    expect(validateInstagramHandle(null), isNull);
    expect(validateInstagramHandle(''), isNull);
    expect(validateInstagramHandle('onurutku_batmaz'), isNull);
    expect(validateInstagramHandle('@onur.batmaz'), isNull);
    expect(validateInstagramHandle('two words'), isNotNull);
    expect(validateInstagramHandle('a' * 31), isNotNull);
    expect(validateInstagramHandle('onur/batmaz'), isNotNull);
  });

  group('validatePhoneNumber', () {
    test('empty is allowed, the field is optional', () {
      expect(validatePhoneNumber(null), isNull);
      expect(validatePhoneNumber('  '), isNull);
    });

    test('numbers with a country code are accepted', () {
      expect(validatePhoneNumber('+90 555 111 22 33'), isNull);
      expect(validatePhoneNumber('+905551112233'), isNull);
      expect(validatePhoneNumber('+1 (415) 555-0100'), isNull);
      expect(validatePhoneNumber('+49-30-1234567'), isNull);
    });

    test('a number without the + country code is refused', () {
      expect(validatePhoneNumber('0555 111 22 33'), contains('country code'));
      expect(validatePhoneNumber('5551112233'), contains('country code'));
    });

    test('too short, too long, letters and a leading 0 are refused', () {
      expect(validatePhoneNumber('+90 5'), isNotNull);
      expect(validatePhoneNumber('+1234567890123456'), isNotNull);
      expect(validatePhoneNumber('+90 abc 111 22 33'), isNotNull);
      expect(validatePhoneNumber('+0 555 111 22 33'), isNotNull);
    });
  });

  group('linkedin', () {
    final expected = Uri.parse('https://www.linkedin.com/in/onur-utku-batmaz');

    test('a username or a full address gives the same username', () {
      expect(linkedinHandle('onur-utku-batmaz'), 'onur-utku-batmaz');
      expect(
        linkedinHandle('https://www.linkedin.com/in/onur-utku-batmaz/?x=1'),
        'onur-utku-batmaz',
      );
      expect(
        linkedinHandle('linkedin.com/in/onur-utku-batmaz'),
        'onur-utku-batmaz',
      );
    });

    test('a username becomes the profile link', () {
      expect(linkedinUri('onur-utku-batmaz'), expected);
      expect(linkedinUri('linkedin.com/in/onur-utku-batmaz'), expected);
    });

    test('text that is not a username or link gives no link', () {
      expect(linkedinUri(''), isNull);
      expect(linkedinUri('my linkedin'), isNull);
    });

    test('validation accepts usernames and refuses the rest', () {
      expect(validateLinkedinHandle(''), isNull);
      expect(validateLinkedinHandle('onur-utku-batmaz'), isNull);
      expect(validateLinkedinHandle('two words'), isNotNull);
      expect(validateLinkedinHandle('ab'), isNotNull);
      expect(validateLinkedinHandle('a_b.c'), isNotNull);
    });
  });
}
