/// Where a tapped push notification should take the user, parsed from the
/// FCM data payload sent by backoffice campaigns
/// (`{"link_type": "dongeng", "link_id": "<uuid>"}`).
enum PushLinkType { none, arCard, dongeng, report, momen }

class PushLink {
  final PushLinkType type;
  final String id;

  /// For a report link: the ISO week it is about.
  final String? week;

  /// For a momen link: where it lands (monthly, letters, timeline, storage).
  final String? target;

  /// The stored notification, marked read when the push is opened.
  final String? notificationId;

  const PushLink(this.type, this.id, {this.week, this.target, this.notificationId});

  static const none = PushLink(PushLinkType.none, '');

  factory PushLink.fromData(Map<String, dynamic> data) {
    final id = (data['link_id'] as String? ?? '').trim();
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

  bool get isNone => type == PushLinkType.none;
}
