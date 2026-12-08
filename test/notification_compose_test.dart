import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:m_admin/data/repositories/notifications_repository.dart';
import 'package:m_admin/features/notifications/controllers/notifications_controller.dart';
import 'package:m_admin/features/notifications/models/admin_notification_model.dart';
import 'package:m_admin/features/notifications/screens/notification_compose_screen.dart';
import 'package:m_admin/features/notifications/services/admin_notification_link_parser.dart';
import 'package:m_admin/features/users/models/admin_user_model.dart';

class _FakeNotificationsController extends GetxController
    implements NotificationsController {
  @override
  final isSending = false.obs;
  @override
  final isLoading = false.obs;
  @override
  final isDeleting = false.obs;
  @override
  final isSelecting = false.obs;
  @override
  final rows = <AdminNotificationModel>[].obs;
  @override
  final selectedIds = <int>{}.obs;
  @override
  final typeFilter = RxnString();
  @override
  final errorMessage = RxnString();
  @override
  final draft = Rxn<NotificationDraft>();
  @override
  bool get hasDraft => draft.value?.hasContent ?? false;
  @override
  bool get allSelected => false;

  int sendCalls = 0;

  @override
  void saveDraft({
    required String title,
    required String body,
    required String type,
    required String audience,
    AdminUserModel? selectedUser,
    DateTime? scheduledAt,
    bool wasSent = false,
  }) {
    final next = NotificationDraft(
      title: title,
      body: body,
      type: type,
      audience: audience,
      selectedUser: selectedUser,
      scheduledAt: scheduledAt,
      wasSent: wasSent,
    );
    draft.value = next.hasContent ? next : null;
  }

  @override
  void clearDraft() {
    draft.value = null;
  }

  @override
  Future<bool> send({
    required String title,
    required String body,
    required String type,
    required String audience,
    DateTime? scheduledAt,
  }) async {
    sendCalls++;
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
  });

  tearDown(() {
    Get.reset();
  });

  group('AdminNotificationLinkParser Action Button Labels', () {
    test('resolves Play Store link to Update MatricET', () {
      const link = AdminNotificationLink(
        text: '',
        url: 'https://play.google.com/store/apps/details?id=com.abopia.matricet',
      );
      expect(link.actionButtonLabel, equals('Update MatricET'));
    });

    test('resolves Telegram support bot link to Contact Support', () {
      const link = AdminNotificationLink(
        text: '',
        url: 'https://t.me/matricetbot',
      );
      expect(link.actionButtonLabel, equals('Contact Support'));
    });

    test('resolves Telegram channel link to Join Channel', () {
      const link = AdminNotificationLink(
        text: '',
        url: 'https://t.me/MatricET',
      );
      expect(link.actionButtonLabel, equals('Join Channel'));
    });

    test('resolves Challenge link to Join Challenge', () {
      const link = AdminNotificationLink(
        text: '',
        url: 'challenge:c-1234',
      );
      expect(link.actionButtonLabel, equals('Join Challenge'));
    });

    test('resolves premium route links to Activate Premium', () {
      const routeLink = AdminNotificationLink(text: '', url: '/premium');
      expect(routeLink.isPremiumUpgrade, isTrue);
      expect(routeLink.actionButtonLabel, equals('Activate Premium'));

      const aliasLink = AdminNotificationLink(text: '', url: 'pricing');
      expect(aliasLink.isPremiumUpgrade, isTrue);
      expect(aliasLink.actionButtonLabel, equals('Activate Premium'));

      const schemeLink = AdminNotificationLink(
        text: '',
        url: 'matricet://premium',
      );
      expect(schemeLink.isPremiumUpgrade, isTrue);
      expect(schemeLink.actionButtonLabel, equals('Activate Premium'));
    });
  });

  group('NotificationComposeScreen UI & Zero Overflow', () {
    testWidgets('renders cleanly on narrow screen (360x640) with no TabBar and no overflows', (tester) async {
      final fakeController = _FakeNotificationsController();

      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationComposeScreen(controller: fakeController),
        ),
      );
      await tester.pumpAndSettle();

      // No overflows should have occurred
      expect(tester.takeException(), isNull);

      // Verify top Compose and Sent tabs are removed
      expect(find.byType(TabBar), findsNothing);
      expect(find.text('Sent'), findsNothing);

      // Verify Compose title in AppBar
      expect(find.text('Compose Notification'), findsWidgets);

      // Verify Compose notification header box is removed
      expect(find.text('Send a push notification to students'), findsNothing);

      // Verify Type and Audience are DropdownButtonFormField widgets in a row
      expect(find.byType(DropdownButtonFormField<String>), findsNWidgets(2));
      expect(find.text('Type'), findsOneWidget);
      expect(find.text('Audience'), findsOneWidget);
      expect(find.text('Announcement'), findsOneWidget);
      expect(find.text('All students'), findsOneWidget);

      // Verify invalid 'Pricing Promo' is NOT present
      expect(find.text('Pricing Promo'), findsNothing);
      expect(find.text('Upgrade to Premium'), findsNothing);

      // Verify requested action chips are present
      expect(find.text('Activate Premium'), findsOneWidget);
      expect(find.text('Play Store'), findsOneWidget);
      expect(find.text('Telegram Channel'), findsOneWidget);
      expect(find.text('Telegram Support'), findsOneWidget);
      expect(find.text('Challenge'), findsOneWidget);
    });

    testWidgets('Quick tags insert exact requested URLs and message typing section is enlarged without leading icon', (tester) async {
      final fakeController = _FakeNotificationsController();

      tester.view.physicalSize = const Size(600, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationComposeScreen(controller: fakeController),
        ),
      );
      await tester.pumpAndSettle();

      // Tap Play Store chip
      await tester.ensureVisible(find.text('Play Store'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Play Store'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('https://play.google.com/store/apps/details?id=com.abopia.matricet'),
        findsWidgets,
      );

      // Tap Telegram Channel chip
      await tester.ensureVisible(find.text('Telegram Channel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Telegram Channel'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('https://t.me/MatricET'),
        findsWidgets,
      );

      // Tap Telegram Support chip
      await tester.ensureVisible(find.text('Telegram Support'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Telegram Support'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('https://t.me/matricetbot'),
        findsWidgets,
      );

      // Tap Activate Premium chip
      await tester.ensureVisible(find.text('Activate Premium').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Activate Premium').first);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('[a href="/premium"]Activate Premium[/a]'),
        findsWidgets,
      );

      // Verify Message TextField is larger (minLines: 8, maxLines: 16) and has NO leading icon
      final textFields = tester.widgetList<TextField>(find.byType(TextField));
      final messageTextField = textFields.firstWhere(
        (tf) => tf.decoration?.labelText == 'Message Body',
      );
      expect(messageTextField.minLines, equals(8));
      expect(messageTextField.maxLines, equals(16));
      expect(messageTextField.decoration?.prefixIcon, isNull);
    });

    testWidgets('displays Schedule button in action buttons row', (tester) async {
      final fakeController = _FakeNotificationsController();

      tester.view.physicalSize = const Size(600, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationComposeScreen(controller: fakeController),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Schedule'), findsOneWidget);
      expect(find.text('Send Notification'), findsOneWidget);
      expect(find.text('Clear'), findsOneWidget);
    });
  });

  group('Status-Targeted Notification Payload & Model Tests', () {
    test('buildBroadcastRequestBody embeds target_status in top-level and payload for status:inactive', () {
      final body = NotificationsRepository.buildBroadcastRequestBody(
        title: 'Unlock Full Access',
        body: 'Upgrade today to unlock all exams.',
        type: 'announcement',
        audience: 'status:inactive',
      );

      expect(body['audience'], equals('status'));
      expect(body['target_status'], equals('inactive'));
      expect(body['target_stream'], isNull);
      expect(body['user_id'], isNull);
      final payload = body['payload'] as Map<String, dynamic>;
      expect(payload['target_status'], equals('inactive'));
    });

    test('buildBroadcastRequestBody handles stream and all audiences without target_status', () {
      final streamBody = NotificationsRepository.buildBroadcastRequestBody(
        title: 'Natural Exam',
        body: 'Check Physics exam.',
        type: 'new_content',
        audience: 'stream:Natural',
      );
      expect(streamBody['audience'], equals('stream'));
      expect(streamBody['target_stream'], equals('natural'));
      expect(streamBody.containsKey('target_status'), isFalse);
      expect((streamBody['payload'] as Map<String, dynamic>).containsKey('target_status'), isFalse);

      final allBody = NotificationsRepository.buildBroadcastRequestBody(
        title: 'Maintenance Notice',
        body: 'Scheduled maintenance tonight.',
        type: 'announcement',
        audience: 'all',
      );
      expect(allBody['audience'], equals('all'));
      expect(allBody.containsKey('target_status'), isFalse);
    });

    test('AdminNotificationModel parses target_status from column or payload and shows accurate audienceLabel', () {
      final fromCol = AdminNotificationModel.fromJson({
        'id': 101,
        'user_id': null,
        'title': 'Promo',
        'body': 'For inactive students only',
        'type': 'announcement',
        'is_read': false,
        'target_status': 'inactive',
        'payload': <String, dynamic>{},
      });
      expect(fromCol.targetStatus, equals('inactive'));
      expect(fromCol.audienceLabel, equals('Inactive users'));

      final fromPayload = AdminNotificationModel.fromJson({
        'id': 102,
        'user_id': null,
        'title': 'Premium Perk',
        'body': 'Thank you for subscribing',
        'type': 'announcement',
        'is_read': false,
        'payload': {'target_status': 'active'},
      });
      expect(fromPayload.targetStatus, equals('active'));
      expect(fromPayload.audienceLabel, equals('Active (premium)'));

      final global = AdminNotificationModel.fromJson({
        'id': 103,
        'user_id': null,
        'title': 'General',
        'body': 'For everyone',
        'type': 'announcement',
        'is_read': false,
        'payload': <String, dynamic>{},
      });
      expect(global.targetStatus, isNull);
      expect(global.audienceLabel, equals('All students'));
    });
  });

  group('Session Notification Draft Tests', () {
    testWidgets('keeps unsent draft on back and restores when reopened', (tester) async {
      final fakeController = _FakeNotificationsController();

      tester.view.physicalSize = const Size(700, 950);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        GetMaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            NotificationComposeScreen(controller: fakeController),
                      ),
                    );
                  },
                  child: const Text('Open Compose'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Compose'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Reminder Title',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Message Body'),
        'Finish today practice',
      );
      await tester.pump();

      expect(fakeController.hasDraft, isTrue);
      expect(fakeController.draft.value?.wasSent, isFalse);

      // Navigate back without sending
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();

      expect(fakeController.draft.value?.title, equals('Reminder Title'));
      expect(fakeController.draft.value?.body, equals('Finish today practice'));
      expect(fakeController.draft.value?.wasSent, isFalse);

      // Reopen compose screen -> fields should be pre-filled
      await tester.tap(find.text('Open Compose'));
      await tester.pumpAndSettle();

      expect(find.text('Reminder Title'), findsWidgets);
      expect(find.text('Finish today practice'), findsWidgets);
    });

    testWidgets('keeps sent notification as reusable draft until Clear is pressed', (tester) async {
      Get.testMode = true;
      addTearDown(() => Get.testMode = false);
      final fakeController = _FakeNotificationsController();

      tester.view.physicalSize = const Size(700, 950);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        GetMaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            NotificationComposeScreen(controller: fakeController),
                      ),
                    );
                  },
                  child: const Text('Open Compose'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Compose'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Exam Update',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Message Body'),
        'Mock challenge opens tonight.',
      );
      await tester.pump();

      await tester.ensureVisible(find.text('Send Notification'));
      await tester.tap(find.text('Send Notification'));
      await tester.pumpAndSettle();

      expect(fakeController.sendCalls, equals(1));
      expect(fakeController.hasDraft, isTrue);
      expect(fakeController.draft.value?.wasSent, isTrue);
      expect(fakeController.draft.value?.title, equals('Exam Update'));
      expect(
        fakeController.draft.value?.body,
        equals('Mock challenge opens tonight.'),
      );

      // Reopen compose screen -> sent draft should load and show banner
      await tester.tap(find.text('Open Compose'));
      await tester.pumpAndSettle();

      expect(find.text('Exam Update'), findsWidgets);
      expect(find.text('Mock challenge opens tonight.'), findsWidgets);
      expect(
        find.textContaining('Session draft from last sent notification'),
        findsOneWidget,
      );

      // Tapping Clear clears both inputs and session draft
      await tester.ensureVisible(find.text('Clear'));
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();

      expect(fakeController.hasDraft, isFalse);
      expect(fakeController.draft.value, isNull);
    });
  });
}
