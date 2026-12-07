import 'package:arunika_app/core/storage/LocalProfileStorage.dart';
import 'package:arunika_app/data/models/response/user_response.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'map_store.dart';

/// Who is playing, read from the cached profile and local settings.
class PpFamily {
  final String? accountId;
  final String? childId;
  final String nickname;

  /// "Ayah" or "Ibu" on this phone (design G23).
  final String parentLabel;
  final bool premium;
  final int? childAge;

  const PpFamily({
    this.accountId,
    this.childId,
    this.nickname = 'Si kecil',
    this.parentLabel = 'Ayah',
    this.premium = false,
    this.childAge,
  });

  /// Riddle clues allowed besides the treasure (design D-LIMITS).
  int get maxClues => premium ? 10 : 3;
}

/// Makes sure the local data belongs to the signed-in account, wiping what
/// another account left. False while the account is unknown: nothing local may
/// be shown or sent then.
Future<bool> claimPp(PpFamilySource families, MapStore store) async {
  final id = (await families.load()).accountId;
  if (id == null || id.isEmpty) return false;
  await store.claim(id);
  return true;
}

class PpFamilySource {
  static const parentLabelKey = 'pp_parent_label';

  final Future<UserResponse?> Function() profile;
  final DateTime Function() clock;

  PpFamilySource({
    Future<UserResponse?> Function()? profile,
    this.clock = DateTime.now,
  }) : profile = profile ?? LocalProfileStorage.get;

  Future<PpFamily> load() async {
    final user = await profile();
    final prefs = await SharedPreferences.getInstance();
    final child = user == null || user.children.isEmpty
        ? null
        : user.children.first;
    final first = child?.name.trim().split(RegExp(r'\s+')).first ?? '';
    final born = DateTime.tryParse(child?.dateOfBirth ?? '');
    int? age;
    if (born != null) {
      final now = clock();
      age = now.year - born.year;
      if (now.month < born.month ||
          (now.month == born.month && now.day < born.day)) {
        age--;
      }
      age = age.clamp(2, 12);
    }
    return PpFamily(
      accountId: user?.id,
      childId: child?.id.isEmpty == true ? null : child?.id,
      nickname: first.isEmpty ? 'Si kecil' : first,
      parentLabel: prefs.getString(parentLabelKey) ?? 'Ayah',
      premium: user?.isSubscribed ?? false,
      childAge: age,
    );
  }

  Future<void> setParentLabel(String label) async =>
      (await SharedPreferences.getInstance()).setString(parentLabelKey, label);
}
