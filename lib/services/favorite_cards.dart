import 'package:shared_preferences/shared_preferences.dart';

/// Favourite AR cards, kept on this phone only.
class FavoriteCards {
  FavoriteCards._();

  static const _key = 'favorite_ar_cards';

  static Future<bool> contains(String cardId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_key)?.contains(cardId) ?? false;
  }

  static Future<void> set(String cardId, {required bool favorite}) async {
    final prefs = await SharedPreferences.getInstance();
    final ids = {...?prefs.getStringList(_key)};
    favorite ? ids.add(cardId) : ids.remove(cardId);
    await prefs.setStringList(_key, ids.toList());
  }
}
