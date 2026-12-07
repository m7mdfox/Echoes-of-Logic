/// Approved community post returned by the backend.
final class CommunityPost {
  const CommunityPost({
    required this.id,
    required this.authorUsername,
    required this.regionId,
    required this.title,
    required this.body,
    required this.createdAtUtc,
    required this.moderationStatus,
  });

  final String id;
  final String authorUsername;
  final String regionId;
  final String title;
  final String body;
  final DateTime createdAtUtc;
  final String moderationStatus;
}

/// Offline-queued community post draft.
final class QueuedCommunityDraft {
  const QueuedCommunityDraft({
    required this.regionId,
    required this.title,
    required this.body,
    required this.createdAtUtc,
  });

  final String regionId;
  final String title;
  final String body;
  final DateTime createdAtUtc;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'regionId': regionId,
    'title': title,
    'body': body,
    'createdAtUtc': createdAtUtc.toUtc().toIso8601String(),
  };

  factory QueuedCommunityDraft.fromJson(Map<String, dynamic> json) {
    return QueuedCommunityDraft(
      regionId: json['regionId'] as String,
      title: json['title'] as String,
      body: json['body'] as String,
      createdAtUtc: DateTime.parse(json['createdAtUtc'] as String).toUtc(),
    );
  }
}
