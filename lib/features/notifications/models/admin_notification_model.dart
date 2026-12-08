import 'package:m_admin/utils/helpers/helper_functions.dart';
import 'package:m_admin/utils/helpers/ethiopian_time_helper.dart';

/// A row from `public.notifications`, matching the schema verified by the
/// Supabase access catalogue:
///   id bigint PK
///   user_id text? (null = broadcast)
///   title text
///   body text
///   type text  (announcement | payment | new_content | challenge | challenge_round | challenge_reward)
///   payload jsonb
///   is_read bool
///   is_archived bool
///   created_at timestamptz
///   target_stream text? (null = global broadcast)
///   target_status text? (null = all subscription statuses)
class AdminNotificationModel {
  const AdminNotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.isRead,
    required this.payload,
    this.userId,
    this.targetStream,
    this.targetStatus,
    this.createdAt,
    this.isArchived = false,
  });

  final int id;
  final String? userId;
  final String title;
  final String body;
  final String type; // 'announcement' | 'payment' | 'new_content' | 'challenge' | 'challenge_round' | 'challenge_reward'
  final Map<String, dynamic> payload;
  final bool isRead;
  final bool isArchived;
  final String? targetStream;
  final String? targetStatus;
  final DateTime? createdAt;

  bool get isBroadcast => userId == null;

  bool get isChallenge =>
      type == 'challenge' ||
      type == 'challenge_round' ||
      type == 'challenge_reward' ||
      payload.containsKey('challenge_id');

  bool get isPayment => type == 'payment';

  bool get isNewContent => type == 'new_content';

  DateTime? get scheduledAt {
    final raw = payload['scheduled_at'];
    if (raw == null) return null;
    return EthiopianTimeHelper.parseToEastAfricaTime(raw);
  }

  bool get isScheduled =>
      scheduledAt != null && scheduledAt!.isAfter(DateTime.now());

  String get audienceLabel {
    if (userId != null) return 'User';
    if (targetStatus != null && targetStatus!.isNotEmpty) {
      return switch (targetStatus!.toLowerCase()) {
        'inactive' => 'Inactive users',
        'active' => 'Active (premium)',
        'pending' => 'Pending users',
        final s => 'Status: $s',
      };
    }
    if (targetStream != null && targetStream!.isNotEmpty) {
      return 'Stream: $targetStream';
    }
    return 'All students';
  }

  static String? _normalizeTargetStatus(dynamic raw) {
    final clean = raw?.toString().trim().toLowerCase() ?? '';
    if (clean.isEmpty || clean == 'all' || clean == 'both') return null;
    return clean;
  }

  factory AdminNotificationModel.fromJson(Map<String, dynamic> json) {
    final parsedPayload = json['payload'] is Map
        ? Map<String, dynamic>.from(json['payload'] as Map)
        : const <String, dynamic>{};

    return AdminNotificationModel(
      id: AppHelperFunctions.toInt(json['id']) ?? 0,
      userId: json['user_id']?.toString(),
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      type: json['type']?.toString() ?? 'announcement',
      payload: parsedPayload,
      isRead: json['is_read'] == true,
      isArchived: json['is_archived'] == true,
      targetStream: json['target_stream']?.toString(),
      targetStatus: _normalizeTargetStatus(
        json['target_status'] ?? parsedPayload['target_status'],
      ),
      createdAt: json['created_at'] == null
          ? null
          : EthiopianTimeHelper.parseToEastAfricaTime(json['created_at']),
    );
  }
}
