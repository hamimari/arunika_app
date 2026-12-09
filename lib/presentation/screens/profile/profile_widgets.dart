// The parts of the parent profile page ("Profil v2" design): colours and
// sizes follow the designer's export.
import 'package:arunika_app/constants/app_colors.dart';
import 'package:arunika_app/data/models/response/child_response.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';

const profileAccent = Color(0xFFC8581A);
const _ink = Color(0xFF231F1C);
const _inkSoft = Color(0xFF6B6158);
const _brown = Color(0xFF8A3A0E);
const _peach = Color(0xFFFDEBDD);
const _line = Color(0xFFF1E8DE);

TextStyle profileText(
  double size, {
  FontWeight weight = FontWeight.w400,
  Color color = _ink,
  double height = 1.3,
}) => GoogleFonts.poppins(
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
);

/// "5 bulan" under a year old, "4 tahun" after.
String childAgeText(String dateOfBirth, {DateTime? now}) {
  final born = DateTime.tryParse(dateOfBirth);
  if (born == null) return '';
  final today = now ?? DateTime.now();
  var months = (today.year - born.year) * 12 + today.month - born.month;
  if (today.day < born.day) months--;
  if (months < 0) months = 0;
  return months < 12 ? '$months bulan' : '${months ~/ 12} tahun';
}

String _initial(String? name) {
  final text = name?.trim() ?? '';
  return text.isEmpty
      ? '?'
      : String.fromCharCode(text.runes.first).toUpperCase();
}

/// White rounded card of the page.
class ProfileCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const ProfileCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x145A3A1E),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// The parent: round initial, name, e-mail and the edit button.
class ProfileHeader extends StatelessWidget {
  final String name;
  final String email;
  final VoidCallback onEdit;

  const ProfileHeader({
    super.key,
    required this.name,
    required this.email,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 72,
          height: 72,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _peach,
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFF5C27A), width: 2),
          ),
          child: Text(
            _initial(name),
            style: profileText(28, weight: FontWeight.w700, color: _brown),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: profileText(24, weight: FontWeight.w700, height: 1.2),
              ),
              if (email.isNotEmpty)
                Text(
                  email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: profileText(13, color: _inkSoft),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Semantics(
          button: true,
          label: 'Ubah profil',
          child: Material(
            key: const ValueKey('edit-profile'),
            color: AppColors.white,
            shape: const CircleBorder(),
            elevation: 2,
            shadowColor: const Color(0x335A3A1E),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onEdit,
              child: const SizedBox(
                width: 48,
                height: 48,
                child: Icon(Iconsax.edit_2, size: 20, color: profileAccent),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// "Keluarga": the children, with "Kelola" to change them.
class FamilyCard extends StatelessWidget {
  final List<ChildResponse> children;
  final VoidCallback onManage;

  const FamilyCard({super.key, required this.children, required this.onManage});

  @override
  Widget build(BuildContext context) {
    return ProfileCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Keluarga',
                  style: profileText(18, weight: FontWeight.w700),
                ),
              ),
              if (children.isNotEmpty)
                InkWell(
                  key: const ValueKey('manage-family'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: onManage,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: 44,
                      minWidth: 44,
                    ),
                    child: Center(
                      child: Text(
                        'Kelola',
                        style: profileText(
                          15,
                          weight: FontWeight.w600,
                          color: _brown,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (children.isEmpty)
            Text(
              'Belum ada data anak.',
              style: profileText(14, color: _inkSoft),
            )
          else
            Wrap(
              spacing: 20,
              runSpacing: 12,
              children: [
                for (final (i, child) in children.indexed)
                  _ChildAvatar(child: child, selected: i == 0),
              ],
            ),
        ],
      ),
    );
  }
}

class _ChildAvatar extends StatelessWidget {
  final ChildResponse child;
  final bool selected;
  const _ChildAvatar({required this.child, required this.selected});

  @override
  Widget build(BuildContext context) {
    final age = childAgeText(child.dateOfBirth);
    return SizedBox(
      width: 84,
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? _peach : const Color(0xFFE3EEFA),
              shape: BoxShape.circle,
              border: selected
                  ? Border.all(color: profileAccent, width: 2)
                  : null,
            ),
            child: Text(
              _initial(child.name),
              style: profileText(
                24,
                weight: FontWeight.w700,
                color: selected ? _brown : const Color(0xFF33506E),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            child.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: profileText(14, weight: FontWeight.w600),
          ),
          if (age.isNotEmpty)
            Text(age, style: profileText(12, color: _inkSoft)),
        ],
      ),
    );
  }
}

/// "Akses Premium": its state, and the button for what can be done now.
class PremiumCard extends StatelessWidget {
  /// The plan name when subscribed, otherwise null.
  final String? planName;
  final String message;

  /// The button, or null when there is nothing to do.
  final String? action;
  final VoidCallback? onAction;

  const PremiumCard({
    super.key,
    required this.planName,
    required this.message,
    this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      key: const ValueKey('premium-card'),
      decoration: BoxDecoration(
        color: _peach,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: profileAccent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_outlined,
                    size: 24,
                    color: AppColors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Akses Premium',
                            style: profileText(
                              17,
                              weight: FontWeight.w700,
                              color: const Color(0xFF7A2E0A),
                            ),
                          ),
                          if (planName != null)
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: AppColors.white,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: Text(
                                  planName!,
                                  style: profileText(
                                    12,
                                    weight: FontWeight.w600,
                                    color: _brown,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        message,
                        style: profileText(
                          13,
                          color: const Color(0xFF5A2A10),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (action != null) ...[
              const SizedBox(height: 14),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: 52,
                  minWidth: double.infinity,
                ),
                child: ElevatedButton(
                  onPressed: onAction,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: profileAccent,
                    foregroundColor: AppColors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    action!,
                    style: profileText(
                      16,
                      weight: FontWeight.w700,
                      color: AppColors.white,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A small heading above a group of rows.
class ProfileSectionLabel extends StatelessWidget {
  final String text;
  const ProfileSectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
    child: Text(
      text,
      style: profileText(14, weight: FontWeight.w600, color: _inkSoft),
    ),
  );
}

/// The colours of a row's icon tile.
enum RowTint {
  peach(_peach, _brown),
  blue(Color(0xFFE3EEFA), Color(0xFF33506E)),
  yellow(Color(0xFFFFF3D1), Color(0xFF8A6400)),
  green(Color(0xFFE6F2D8), Color(0xFF3F7A1F));

  final Color background;
  final Color foreground;
  const RowTint(this.background, this.foreground);
}

/// Rows in one white card, with a line between them.
class ProfileRows extends StatelessWidget {
  final List<ProfileRow> rows;
  const ProfileRows({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    return ProfileCard(
      child: Column(
        children: [
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: _line),
            row,
          ],
        ],
      ),
    );
  }
}

class ProfileRow extends StatelessWidget {
  final IconData icon;
  final RowTint tint;
  final String title;
  final String subtitle;

  /// When set the row is a button with a chevron.
  final VoidCallback? onTap;

  const ProfileRow({
    super.key,
    required this.icon,
    required this.tint,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: tint.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 20, color: tint.foreground),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: profileText(15, weight: FontWeight.w600)),
                  Text(
                    subtitle,
                    style: profileText(13, color: _inkSoft, height: 1.35),
                  ),
                ],
              ),
            ),
            if (onTap != null)
              const Icon(Icons.chevron_right_rounded, color: _inkSoft),
          ],
        ),
      ),
    );
    if (onTap == null) return row;
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: row,
    );
  }
}
