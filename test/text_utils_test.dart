import 'package:erasmus_hub/core/utils/text_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('capitalizeWords', () {
    test('capitalizes the first letter of each word', () {
      expect(
        capitalizeWords('mehmet eren adiyaman'),
        'Mehmet Eren Adiyaman',
      );
    });

    test('leaves the rest of each word as typed', () {
      expect(capitalizeWords('Ibrahim Halil aydn'), 'Ibrahim Halil Aydn');
      expect(capitalizeWords("o'neil McDonald"), "O'neil McDonald");
    });

    test('uses the Turkish capital for a leading i', () {
      expect(capitalizeWords('ibrahim ilker'), 'İbrahim İlker');
    });

    test('trims and collapses extra spaces', () {
      expect(capitalizeWords('  ada   lovelace '), 'Ada Lovelace');
    });

    test('keeps an empty text empty', () {
      expect(capitalizeWords(''), '');
      expect(capitalizeWords('   '), '');
    });
  });

  group('normalizeDepartment', () {
    test('writes every spelling of a department the same way', () {
      expect(normalizeDepartment('computer science'), 'Computer Science');
      expect(normalizeDepartment('Computer science'), 'Computer Science');
      expect(normalizeDepartment('COMPUTER SCIENCE'), 'Computer Science');
      expect(normalizeDepartment('  computer   science '), 'Computer Science');
    });

    test('keeps short all-capital words as acronyms', () {
      expect(normalizeDepartment('IE'), 'IE');
      expect(normalizeDepartment('cs and ee'), 'Cs And Ee');
    });

    test('uses a plain I for a leading i', () {
      expect(
        normalizeDepartment('industrial engineering'),
        'Industrial Engineering',
      );
      expect(normalizeDepartment('information systems'), 'Information Systems');
    });

    test('writes Turkish letters as English ones', () {
      expect(normalizeDepartment('İŞLETME'), 'Isletme');
      expect(normalizeDepartment('işletme'), 'Isletme');
      expect(normalizeDepartment('Endüstri Mühendisliği'), 'Endustri Muhendisligi');
      expect(normalizeDepartment('ÖĞRETMENLİK'), 'Ogretmenlik');
    });

    test('keeps an empty text empty', () {
      expect(normalizeDepartment(''), '');
    });
  });

  group('asciiOnly', () {
    test('replaces Turkish letters with English ones', () {
      expect(asciiOnly('Sabancı University'), 'Sabanci University');
      expect(asciiOnly('Boğaziçi Üniversitesi'), 'Bogazici Universitesi');
      expect(asciiOnly('İŞLETME'), 'ISLETME');
      expect(asciiOnly('TU Delft'), 'TU Delft');
    });
  });
}
