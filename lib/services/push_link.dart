/// Where a tapped push notification should take the user, parsed from the
/// FCM data payload sent by backoffice campaigns
/// (`{"link_type": "dongeng", "link_id": "<uuid>"}`).
enum PushLinkType { none, arCard, dongeng, report, momen, pp }

class PushLink {
  final PushLinkType type;
  final String id;

  /// For a report link: the ISO week it is about.
  final String? week;

  /// For a momen link: where it lands (monthly, letters, timeline, storage).
  /// For a pp link: share, received, hunt or pack.
  final String? target;

  /// The stored notification, marked read when the push is opened.
  final String? notificationId;

  const PushLink(
    this.type,
    this.id, {
    this.week,
    this.target,
    this.notificationId,
  });

  static const none = PushLink(PushLinkType.none, '');

  factory PushLink.fromData(Map<String, dynamic> data) {
    final id = (data['link_id'] as String? ?? '').trim();
    if (data['link_type'] == 'pp') return _pp(data, id);
    if (id.isEmpty) return none;
    switch (data['link_type']) {
      case 'report':
        return PushLink(
          PushLinkType.report,
          id,
          week: data['week'] as String?,
          notificationId: data['notification_id'] as String?,
        );
      case 'momen':
        return PushLink(
          PushLinkType.momen,
          id,
          target: data['target'] as String? ?? 'timeline',
          notificationId: data['notification_id'] as String?,
        );
      case 'ar_card':
        return PushLink(PushLinkType.arCard, id);
      case 'dongeng':
        return PushLink(PushLinkType.dongeng, id);
      default:
        return none;
    }
  }

  /// Peta Petualangan. The silent `pack` message carries no id.
  static PushLink _pp(Map<String, dynamic> data, String id) {
    final target = data['target'] as String?;
    final valid = switch (target) {
      'pack' => true,
      'share' || 'received' || 'hunt' => _uuid.hasMatch(id),
      _ => false,
    };
    if (!valid) return none;
    return PushLink(
      PushLinkType.pp,
      id,
      target: target,
      notificationId: data['notification_id'] as String?,
    );
  }

  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );

  bool get isNone => type == PushLinkType.none;
}
