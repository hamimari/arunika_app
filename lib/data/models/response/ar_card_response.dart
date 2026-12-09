import 'package:arunika_app/core/utils/price_format.dart';
import 'package:arunika_app/data/models/response/ar_card_category.dart';

/// One "Fakta seru" of a card.
class ArCardFact {
  final String text;
  final String icon;
  final String audioUrl;

  const ArCardFact({required this.text, this.icon = 'star', this.audioUrl = ''});

  /// The facts that can be shown; anything unreadable is skipped.
  static List<ArCardFact> listFromJson(Object? json) {
    if (json is! List) return const [];
    return [
      for (final item in json)
        if (item is Map && item['text'] is String)
          if ((item['text'] as String).trim().isNotEmpty)
            ArCardFact(
              text: (item['text'] as String).trim(),
              icon: item['icon'] is String ? item['icon'] as String : 'star',
              audioUrl: item['audio_url'] is String
                  ? item['audio_url'] as String
                  : '',
            ),
    ];
  }
}

class ArCardResponse {
  final String? id;
  final String? type;
  final String? title;
  final String? fileUrl;
  final String? shortCode;
  final String? audioUrl;
  final String? printableImg;
  // Legacy free-text (fallback when category FK not set)
  final String category;
  final String subCategory;
  final String imageUrl;
  final String emoji;
  final String bgColor;
  final bool isUnlocked;
  final String? productId;
  final int? priceIdr;
  // Google Play SKU of the linked product — needed to buy it via Play.
  final String? playProductId;
  // What Google Play charges, tax included, as last synced by the backend.
  final int? playPriceGrossIdr;
  // Display-only promotional strike price; null when no promo is running.
  final int? strikePriceIdr;
  final int? discountPercent;
  final DateTime? promoEndsAt;
  final String description;
  final String funFact;
  // Learning content of the card detail page; empty when not filled in.
  final String englishName;
  final String englishAudioUrl;
  final String habitat;
  final String food;
  final String height;
  final List<ArCardFact> facts;
  // Structured category refs (from V12)
  final String? categoryId;
  final String? subCategoryId;
  final ArCardCategory? categoryRef;
  final ArCardCategory? subCategoryRef;

  ArCardResponse({
    this.id,
    this.type,
    this.title,
    this.fileUrl,
    this.shortCode,
    this.audioUrl,
    this.printableImg,
    this.category = '',
    this.subCategory = '',
    this.imageUrl = '',
    this.emoji = '',
    this.bgColor = '#FFF3E0',
    this.isUnlocked = false,
    this.productId,
    this.priceIdr,
    this.playProductId,
    this.playPriceGrossIdr,
    this.strikePriceIdr,
    this.discountPercent,
    this.promoEndsAt,
    this.description = '',
    this.funFact = '',
    this.englishName = '',
    this.englishAudioUrl = '',
    this.habitat = '',
    this.food = '',
    this.height = '',
    this.facts = const [],
    this.categoryId,
    this.subCategoryId,
    this.categoryRef,
    this.subCategoryRef,
  });

  /// Resolved category name: prefers structured ref, falls back to legacy string
  String get resolvedCategoryName => categoryRef?.name ?? category;

  /// Resolved sub-category name: prefers structured ref, falls back to legacy string
  String get resolvedSubCategoryName => subCategoryRef?.name ?? subCategory;

  /// Card emoji, or a generic card when none is set.
  String get resolvedEmoji => emoji.isNotEmpty ? emoji : '🃏';

  factory ArCardResponse.fromJson(Map<String, dynamic> json) {
    final catJson = json['category_ref'] as Map<String, dynamic>?;
    final subCatJson = json['sub_category_ref'] as Map<String, dynamic>?;
    return ArCardResponse(
      id: json['id'] as String?,
      type: json['type'] as String?,
      title: json['title'] as String?,
      fileUrl: json['file_url'] as String?,
      shortCode: json['short_code'] as String?,
      audioUrl: json['sound_url'] as String?,
      printableImg: json['printable_img'] as String?,
      category: json['category'] as String? ?? '',
      subCategory: json['sub_category'] as String? ?? '',
      imageUrl: json['image_url'] as String? ?? '',
      emoji: json['emoji'] as String? ?? '',
      bgColor: json['bg_color'] as String? ?? '#FFF3E0',
      isUnlocked: json['is_unlocked'] as bool? ?? false,
      productId: json['product_id'] as String?,
      priceIdr: (json['price_idr'] as num?)?.toInt(),
      playProductId: json['play_product_id'] as String?,
      playPriceGrossIdr: (json['play_price_gross_idr'] as num?)?.toInt(),
      strikePriceIdr: (json['strike_price_idr'] as num?)?.toInt(),
      discountPercent: (json['discount_percent'] as num?)?.toInt(),
      promoEndsAt: parseOptionalDate(json['promo_ends_at']),
      description: json['description'] as String? ?? '',
      funFact: json['fun_fact'] as String? ?? '',
      englishName: json['english_name'] as String? ?? '',
      englishAudioUrl: json['english_audio_url'] as String? ?? '',
      habitat: json['habitat'] as String? ?? '',
      food: json['food'] as String? ?? '',
      height: json['height'] as String? ?? '',
      facts: ArCardFact.listFromJson(json['facts']),
      categoryId: json['category_id'] as String?,
      subCategoryId: json['sub_category_id'] as String?,
      categoryRef: catJson != null ? ArCardCategory.fromJson(catJson) : null,
      subCategoryRef: subCatJson != null
          ? ArCardCategory.fromJson(subCatJson)
          : null,
    );
  }
}
