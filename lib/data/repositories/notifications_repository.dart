import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:m_admin/features/notifications/models/admin_notification_model.dart';
import 'package:m_admin/utils/helpers/ethiopian_time_helper.dart';
import 'package:m_admin/utils/constants/app_env.dart';
import 'package:m_admin/utils/exceptions/app_failure_model.dart';
import 'package:m_admin/utils/exceptions/exception_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationsRepository {
  final _sb = Supabase.instance.client;

  Future<List<AdminNotificationModel>> fetchRecent({
    int page = 0,
    int pageSize = 30,
    String? typeFilter,
  }) async {
    try {
      // Filters must be applied before .order()/.range() — the Supabase
      // Flutter client returns a PostgrestTransformBuilder after those calls,
      // which no longer exposes .eq().
      var q = _sb.from('notifications').select();

      if (typeFilter != null && typeFilter.isNotEmpty) {
        q = q.eq('type', typeFilter);
      }

      final rows = await q
          .order('created_at', ascending: false)
          .range(page * pageSize, (page + 1) * pageSize - 1);

      return rows
          .map(
            (r) => AdminNotificationModel.fromJson(
              Map<String, dynamic>.from(r),
            ),
          )
          .toList();
    } catch (e) {
      throw AppExceptionHandler.handle(e);
    }
  }

  Future<int> countAll() async {
    try {
      final r = await _sb
          .from('notifications')
          .select('id')
          .count(CountOption.exact);
      return r.count;
    } catch (e) {
      throw AppExceptionHandler.handle(e);
    }
  }

  /// [audience]: `'all'` | `'stream:<name>'` | `'status:<status>'` | `'user:<uid>'`
  static Map<String, dynamic> buildBroadcastRequestBody({
    required String title,
    required String body,
    required String type,
    required String audience,
    Map<String, dynamic> payload = const {},
    bool saveToDb = true,
    DateTime? scheduledAt,
  }) {
    final String edgeAudience;
    String? edgeTargetStream;
    String? edgeTargetStatus;
    String? edgeUserId;

    final aud = audience.trim().toLowerCase();
    if (aud == 'all') {
      edgeAudience = 'all';
    } else if (aud.startsWith('stream:')) {
      edgeAudience = 'stream';
      edgeTargetStream = aud.substring(7).trim().toLowerCase();
    } else if (aud.startsWith('status:')) {
      edgeAudience = 'status';
      final rawStatus = aud.substring(7).trim().toLowerCase();
      edgeTargetStatus =
          (rawStatus.isNotEmpty && rawStatus != 'all' && rawStatus != 'both')
              ? rawStatus
              : null;
    } else if (aud.startsWith('user:')) {
      edgeAudience = 'user';
      edgeUserId = audience.trim().substring(5).trim();
    } else {
      edgeAudience = 'all';
    }

    final effectivePayload = <String, dynamic>{
      ...payload,
      'target_status': ?edgeTargetStatus,
      if (scheduledAt != null)
        'scheduled_at': scheduledAt.toUtc().toIso8601String(),
      if (scheduledAt != null)
        'scheduled_at_eat':
            EthiopianTimeHelper.formatDateTimeWithEth(scheduledAt),
    };

    return {
      'event': 'announcement',
      'title': title,
      'body': body,
      'type': type,
      'audience': edgeAudience,
      'target_stream': ?edgeTargetStream,
      'target_status': ?edgeTargetStatus,
      'user_id': ?edgeUserId,
      if (scheduledAt != null)
        'scheduled_at': scheduledAt.toUtc().toIso8601String(),
      'payload': effectivePayload,
      'skip_db': !saveToDb,
    };
  }

  /// Sends a broadcast or user-targeted notification.
  ///
  /// Steps:
  ///   1. Calls the `send-push` edge function, which persists eligible rows
  ///      into `notifications` (with stream/status targeting) and dispatches
  ///      FCM delivery to matching student devices.
  ///
  /// The edge function sends a **data-only** FCM message (no system notification
  /// payload). The student app handles it in its background handler and shows
  /// a local notification itself.
  ///
  /// [audience]: `'all'` | `'stream:<name>'` | `'status:<status>'` | `'user:<uid>'`
  Future<void> sendBroadcast({
    required String title,
    required String body,
    required String type,
    required String audience,
    Map<String, dynamic> payload = const {},
    bool saveToDb = true,
    DateTime? scheduledAt,
  }) async {
    try {
      final requestBody = buildBroadcastRequestBody(
        title: title,
        body: body,
        type: type,
        audience: audience,
        payload: payload,
        saveToDb: saveToDb,
        scheduledAt: scheduledAt,
      );

      final response = await http
          .post(
            Uri.parse('${AppEnv.adminFunctionsBaseUrl}/send-push'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${AppEnv.supabaseApiKey}',
              'x-webhook-secret': AppEnv.pushWebhookSecret,
            },
            body: jsonEncode(requestBody),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 401) {
        throw const AppFailure(
          title: 'Not authorised',
          message: 'Push webhook secret rejected. Check PUSH_WEBHOOK_SECRET.',
        );
      }
      if (response.statusCode != 200) {
        debugPrint(
          '[NotificationsRepository] FCM push failed '
          '(${response.statusCode}): ${response.body}',
        );
      } else {
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['db_skipped'] == true) {
            debugPrint(
              '[NotificationsRepository] DB insert skipped by edge function: '
              '${decoded['db_skip_reason'] ?? 'unspecified'}',
            );
          }
        } catch (_) {}
      }
    } catch (e) {
      throw AppExceptionHandler.handle(e);
    }
  }

  /// Delete a notification by ID
  Future<void> delete(int id) async {
    try {
      await _sb.from('notifications').delete().eq('id', id);
    } catch (e) {
      throw AppExceptionHandler.handle(e);
    }
  }

  /// Delete multiple notifications by ID in a single round-trip.
  Future<void> deleteMany(List<int> ids) async {
    if (ids.isEmpty) return;
    try {
      await _sb.from('notifications').delete().inFilter('id', ids);
    } catch (e) {
      throw AppExceptionHandler.handle(e);
    }
  }

  /// Get notification statistics
  Future<Map<String, int>> getStats() async {
    try {
      final allCount = await _sb
          .from('notifications')
          .select('id')
          .count(CountOption.exact);

      final announcementCount = await _sb
          .from('notifications')
          .select('id')
          .eq('type', 'announcement')
          .count(CountOption.exact);

      final contentCount = await _sb
          .from('notifications')
          .select('id')
          .eq('type', 'new_content')
          .count(CountOption.exact);

      final paymentCount = await _sb
          .from('notifications')
          .select('id')
          .eq('type', 'payment')
          .count(CountOption.exact);

      return {
        'total': allCount.count,
        'announcement': announcementCount.count,
        'new_content': contentCount.count,
        'payment': paymentCount.count,
      };
    } catch (e) {
      throw AppExceptionHandler.handle(e);
    }
  }
}
