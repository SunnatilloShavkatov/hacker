import 'package:flutter_test/flutter_test.dart';
import 'package:hacker/card_scan_parser.dart';

void main() {
  group('extractCardScanResult', () {
    test('extracts card number and expiry date from OCR text', () {
      const rawText = '''
        CARD
        4242 4242 4242 4242
        VALID THRU 09/27
      ''';

      final result = extractCardScanResult(rawText);

      expect(result.cardNumber, '4242424242424242');
      expect(result.expiryDate, '09/27');
    });

    test('normalizes common OCR mistakes', () {
      const rawText = '''
        VISA
        4111 1111 1111 1111
        VALID THRU O8/2B
      ''';

      final result = extractCardScanResult(rawText);

      expect(result.cardNumber, '4111111111111111');
      expect(result.expiryDate, '08/28');
    });

    test('returns empty match when text has no card details', () {
      const rawText = 'HELLO WORLD';

      final result = extractCardScanResult(rawText);

      expect(result.hasMatch, isFalse);
      expect(result.cardNumber, isNull);
      expect(result.expiryDate, isNull);
    });
  });
}
