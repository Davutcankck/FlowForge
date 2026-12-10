import 'package:flutter_test/flutter_test.dart';

import 'package:flowforge/core/ai/response_parser.dart';

void main() {
  const parser = ResponseParser();

  group('ResponseParser.parseOptionIndex', () {
    test('yalın geçerli indeksleri ayrıştırır', () {
      expect(parser.parseOptionIndex('0', optionCount: 3), 0);
      expect(parser.parseOptionIndex('  2 \n', optionCount: 3), 2);
    });

    test('açıklamalı model çıktısından ilk tamsayıyı ayıklar', () {
      expect(
        parser.parseOptionIndex('En uygun seçenek 1 numaralı adımdır (0 değil).',
            optionCount: 4),
        1,
      );
      expect(parser.parseOptionIndex('Seçenek: 3)', optionCount: 5), 3);
    });

    test('negatif veya üst sınır dışı indekslerde null döner (çökmez)', () {
      expect(parser.parseOptionIndex('-1', optionCount: 3), isNull);
      expect(parser.parseOptionIndex('3', optionCount: 3), isNull);
      expect(parser.parseOptionIndex('99', optionCount: 3), isNull);
      expect(parser.parseOptionIndex('0', optionCount: 0), isNull);
    });

    test('boş veya sayı içermeyen anlamsız cevaplarda null döner', () {
      expect(parser.parseOptionIndex('', optionCount: 3), isNull);
      expect(parser.parseOptionIndex('   ', optionCount: 3), isNull);
      expect(
        parser.parseOptionIndex('Emin değilim, tekrar sorar mısınız?',
            optionCount: 3),
        isNull,
      );
    });
  });
}
