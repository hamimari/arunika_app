import 'package:arunika_app/core/utils/price_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('displayPriceIdr', () {
    test('prefers the synced Google Play gross price', () {
      expect(displayPriceIdr(5000, 4999), 4999);
    });

    test('falls back to the backoffice price when no Play price', () {
      expect(displayPriceIdr(5000, null), 5000);
      expect(displayPriceIdr(5000, 0), 5000);
    });

    test('formats the shown price', () {
      expect(formatIdr(displayPriceIdr(5000, 4999)), 'Rp 4.999');
    });
  });
}
