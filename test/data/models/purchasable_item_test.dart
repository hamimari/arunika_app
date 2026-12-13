import 'package:arunika_app/data/models/purchasable_item.dart';
import 'package:arunika_app/data/static/premium_packs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PremiumPack.fromJson', () {
    test('parses a non-null play_product_id', () {
      final pack = PremiumPack.fromJson({
        'id': 'pkg-1',
        'name': 'Paket Hutan',
        'subtitle': '8 Hewan Hutan',
        'price_idr': 29000,
        'type': 'content',
        'play_product_id': 'pack_hutan_bundle',
      });

      expect(pack.playProductId, 'pack_hutan_bundle');
    });

    test('defaults play_product_id to null when absent', () {
      final pack = PremiumPack.fromJson({
        'id': 'pkg-1',
        'name': 'Paket Hutan',
        'subtitle': '8 Hewan Hutan',
        'price_idr': 29000,
        'type': 'content',
      });

      expect(pack.playProductId, isNull);
    });
  });

  group('PurchasableItem.isPlayBillingEligible', () {
    test('true for a package with a non-empty play_product_id', () {
      const pack = PremiumPack(
        id: 'pkg-1',
        name: 'Paket Hutan',
        subtitle: '8 Hewan Hutan',
        priceIdr: 29000,
        playProductId: 'pack_hutan_bundle',
      );
      final item = PurchasableItem.fromPackage(pack);

      expect(item.isPlayBillingEligible, isTrue);
    });

    test('false for a package with no play_product_id mapping', () {
      const pack = PremiumPack(
        id: 'pkg-1',
        name: 'Paket Hutan',
        subtitle: '8 Hewan Hutan',
        priceIdr: 29000,
      );
      final item = PurchasableItem.fromPackage(pack);

      expect(item.isPlayBillingEligible, isFalse);
    });

    test('false for a single-product purchase even if playProductId were set', () {
      final item = PurchasableItem.fromProduct(
        productId: 'prod-1',
        title: 'Singa',
        priceIdr: 5000,
        contentType: PurchasedContentType.arCard,
      );

      expect(item.isPlayBillingEligible, isFalse);
    });
  });

  group('PurchasableItem display price', () {
    PurchasableItem card({String? sku = 'card_duck', int? gross = 4999}) =>
        PurchasableItem.fromProduct(
          productId: 'prod-1',
          title: 'Bebek',
          priceIdr: 5000,
          contentType: PurchasedContentType.arCard,
          playProductId: sku,
          playPriceGrossIdr: gross,
          strikePriceIdr: 10000,
        );

    test('shows the Google Play checkout price when synced', () {
      final item = card();
      expect(item.displayPriceIdr, 4999);
      expect(item.priceLabel, 'Rp 4.999');
      expect(item.savingsIdr, 5001);
    });

    test('falls back to the backoffice price when Play has no price yet', () {
      expect(card(gross: null).displayPriceIdr, 5000);
      expect(card(gross: null).priceLabel, 'Rp 5.000');
    });

    test('uses the backoffice price when the item is not sold on Play', () {
      expect(card(sku: null).displayPriceIdr, 5000);
    });

    test('keeps the backoffice price as the payment API amount', () {
      expect(card().priceRaw, 5000);
    });
  });
}
