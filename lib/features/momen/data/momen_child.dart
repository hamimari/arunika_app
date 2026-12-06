import 'package:arunika_app/core/storage/LocalProfileStorage.dart';
import 'package:arunika_app/data/models/response/user_response.dart';
import 'package:arunika_app/presentation/screens/growth/growth_cubit.dart';

/// The child Momen works with: the account's first child (design Q12).
class MomenChild {
  final String id;
  final String name;
  final DateTime birth;
  const MomenChild(this.id, this.name, this.birth);

  static Future<MomenChild?> first() async {
    final UserResponse? profile = await LocalProfileStorage.get();
    final id = await GrowthCubit.firstChildId();
    if (id == null || profile == null) return null;
    for (final c in profile.children) {
      if (c.id != id) continue;
      final b = DateTime.tryParse(c.dateOfBirth);
      if (b == null) return null;
      return MomenChild(c.id, c.name, DateTime(b.year, b.month, b.day));
    }
    return null;
  }

  /// Birth date of any child of the signed-in account.
  static Future<DateTime> birthOf(String childId) async {
    final profile = await LocalProfileStorage.get();
    for (final c in profile?.children ?? const []) {
      if (c.id == childId) {
        final b = DateTime.tryParse(c.dateOfBirth);
        if (b != null) return DateTime(b.year, b.month, b.day);
      }
    }
    return DateTime.now();
  }

  static Future<bool> isPremium() async =>
      (await LocalProfileStorage.get())?.isSubscribed ?? false;
}
