import 'package:arunika_app/features/momen/data/momen_models.dart';

/// Per-field last-writer-wins merge of two copies of one moment (design D4).
/// A tie goes to the server copy. [otherAuthor] is the author label of the
/// server copy's writer, shown as "diubah …" when any of its fields won.
MomentBody mergeMoments(
  MomentBody local,
  MomentBody server, {
  required AuthorLabel otherAuthor,
}) {
  final out = server.copy();
  var serverWon = false;
  var localWon = false;
  final stamps = <String, String>{...server.fieldUpdatedAt};
  for (final f in MomentBody.editable) {
    final l = DateTime.tryParse(local.fieldUpdatedAt[f] ?? '');
    final s = DateTime.tryParse(server.fieldUpdatedAt[f] ?? '');
    final localNewer = l != null && (s == null || l.isAfter(s));
    if (localNewer) {
      out.setField(f, local.field(f), at: l);
      stamps[f] = local.fieldUpdatedAt[f]!;
      localWon = true;
    } else if (s != null) {
      serverWon = true;
    }
  }
  out.fieldUpdatedAt = stamps;
  out.media = mergeMedia(local.media, server.media);
  if (localWon && serverWon || serverWon) {
    out.editedByLabel = otherAuthor;
  } else if (localWon) {
    out.editedByLabel = otherAuthor.other;
  } else {
    out.editedByLabel = server.editedByLabel;
  }
  return out;
}

/// Media by `n`; a Drive id from either side is kept.
List<MediaInfo> mergeMedia(List<MediaInfo> a, List<MediaInfo> b) {
  final byN = <int, MediaInfo>{for (final m in a) m.n: m};
  for (final m in b) {
    final mine = byN[m.n];
    byN[m.n] = mine == null
        ? m
        : m.driveFileId == null && mine.driveFileId != null
        ? m.copyWith(driveFileId: mine.driveFileId)
        : m;
  }
  return [for (final k in (byN.keys.toList()..sort())) byN[k]!];
}
