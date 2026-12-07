/// A row of `GET /categories` — the Belajar menu. [key] names the Belajar
/// hub card it configures (`kartu_ar`, `dongeng`, `angka`, `huruf`); [name],
/// [description] and [imageUrl] override that card's built-in title, subtitle
/// and icon when set.
class CategoryItem {
  final String id;
  final String key;
  final String name;
  final String description;
  final String imageUrl;
  final String emoji;
  final String slug;

  const CategoryItem({
    required this.id,
    this.key = '',
    required this.name,
    this.description = '',
    this.imageUrl = '',
    required this.emoji,
    required this.slug,
  });

  factory CategoryItem.fromJson(Map<String, dynamic> json) {
    return CategoryItem(
      id: json['id'] as String,
      key: (json['key'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      imageUrl: (json['image_url'] as String?) ?? '',
      emoji: (json['emoji'] as String?) ?? '🐾',
      slug: (json['slug'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'key': key,
    'name': name,
    'description': description,
    'image_url': imageUrl,
  };

  static List<CategoryItem> fromJsonList(List<dynamic> list) {
    return list
        .map((e) => CategoryItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
