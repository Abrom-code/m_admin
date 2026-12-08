import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:m_admin/features/challenges/controllers/challenges_list_controller.dart';
import 'package:m_admin/features/challenges/models/challenge_model.dart';

LeaderboardChallengeModel _challenge({
  required String id,
  String setId = 'set-1',
  int subjectId = 1,
  String? subjectName,
  String? setTitle,
  String audience = 'both',
  required String title,
  required String status,
  DateTime? startsAt,
  DateTime? endsAt,
  int durationSeconds = 1800,
  int questionCount = 20,
  bool isPremium = false,
  String reviewPolicy = 'on_completion',
}) {
  return LeaderboardChallengeModel(
    id: id,
    setId: setId,
    subjectId: subjectId,
    subjectName: subjectName,
    setTitle: setTitle,
    audience: audience,
    title: title,
    startsAt: startsAt,
    endsAt: endsAt,
    durationSeconds: durationSeconds,
    status: status,
    createdAt: DateTime(2026, 1, 1),
    questionCount: questionCount,
    isPremium: isPremium,
    reviewPolicy: reviewPolicy,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(Get.reset);
  tearDown(Get.reset);

  group('ChallengesListController Full Challenge Search & Filters', () {
    late ChallengesListController ctrl;
    final now = DateTime.now();

    setUp(() {
      ctrl = ChallengesListController();
      ctrl.subjects.value = [
        {'id': 1, 'name': 'Physics', 'is_natural': true, 'is_common': false},
        {'id': 2, 'name': 'History', 'is_natural': false, 'is_common': false},
        {'id': 3, 'name': 'English', 'is_natural': false, 'is_common': true},
      ];

      ctrl.challenges.value = [
        _challenge(
          id: 'ch-live-1',
          setId: 'set-phys-live',
          subjectId: 1,
          subjectName: 'Physics',
          setTitle: 'Mechanics Set A',
          audience: 'natural',
          title: 'Weekly Mechanics Live',
          status: 'live',
          startsAt: now.subtract(const Duration(hours: 1)),
          endsAt: now.add(const Duration(hours: 2)),
          questionCount: 25,
          isPremium: true,
        ),
        _challenge(
          id: 'ch-sched-2',
          setId: 'set-eng-sched',
          subjectId: 3,
          subjectName: 'English',
          setTitle: 'Grammar Pack 2',
          audience: 'both',
          title: 'Grammar Blitz',
          status: 'scheduled',
          startsAt: now.add(const Duration(hours: 4)),
          endsAt: now.add(const Duration(hours: 6)),
        ),
        _challenge(
          id: 'ch-draft-3',
          setId: 'set-phys-draft',
          subjectId: 1,
          subjectName: 'Physics',
          setTitle: 'Optics Bank',
          audience: 'natural',
          title: 'Optics Unreleased Round',
          status: 'draft',
          reviewPolicy: 'when_closed',
        ),
        _challenge(
          id: 'ch-expired-sched-4',
          setId: 'set-hist-past',
          subjectId: 2,
          // Deliberately omit subjectName to verify resolvedSubjectName lookup
          subjectName: null,
          setTitle: 'Modern History Set',
          audience: 'social',
          title: 'Ancient & Modern Mock',
          // Stored as scheduled in DB, but endsAt already passed -> time-aware closed!
          status: 'scheduled',
          startsAt: now.subtract(const Duration(days: 3)),
          endsAt: now.subtract(const Duration(days: 2)),
        ),
        _challenge(
          id: 'ch-arch-5',
          setId: 'set-eng-arch',
          subjectId: 3,
          subjectName: 'English',
          setTitle: 'Archive Vocabulary',
          audience: 'both',
          title: 'Old Semester Final',
          status: 'archived',
        ),
      ];
    });

    tearDown(() {
      ctrl.onClose();
    });

    test('default overview without active filters shows only Live and Scheduled', () {
      expect(ctrl.hasActiveFilters, isFalse);
      expect(
        ctrl.topChallenges.map((c) => c.id),
        equals(['ch-live-1', 'ch-sched-2']),
      );
    });

    test('searching when statusFilter is all returns matches across ALL statuses', () {
      ctrl.onSearch('Round');
      expect(ctrl.hasActiveFilters, isTrue);
      expect(ctrl.topChallenges.map((c) => c.id), equals(['ch-draft-3']));

      ctrl.onSearch('e'); // matches items in live, scheduled, draft, closed, archived
      expect(ctrl.topChallenges.length, equals(5));
    });

    test('supports full search by question set title, resolved subject, ID, status, stream, and tier', () {
      // Question set title match (draft)
      ctrl.onSearch('Optics Bank');
      expect(ctrl.topChallenges.map((c) => c.id), equals(['ch-draft-3']));

      // Subject resolved via subjects list when challenge.subjectName is null
      ctrl.onSearch('History');
      expect(ctrl.topChallenges.map((c) => c.id), equals(['ch-expired-sched-4']));

      // Time-aware status keyword search + multi-word token match
      ctrl.onSearch('history closed');
      expect(ctrl.topChallenges.map((c) => c.id), equals(['ch-expired-sched-4']));

      // Archived status & setId match
      ctrl.onSearch('archived vocabulary');
      expect(ctrl.topChallenges.map((c) => c.id), equals(['ch-arch-5']));

      // ID search
      ctrl.onSearch('ch-sched-2');
      expect(ctrl.topChallenges.map((c) => c.id), equals(['ch-sched-2']));

      // Tier & review policy match
      ctrl.onSearch('premium natural');
      expect(ctrl.topChallenges.map((c) => c.id), equals(['ch-live-1']));

      ctrl.onSearch('review when closed');
      expect(ctrl.topChallenges.map((c) => c.id), equals(['ch-draft-3']));
    });

    test('time-aware status filter accurately finds expired scheduled challenges under closed', () {
      ctrl.setStatusFilter('closed');
      expect(
        ctrl.topChallenges.map((c) => c.id),
        equals(['ch-expired-sched-4', 'ch-arch-5']),
      );

      ctrl.setStatusFilter('scheduled');
      expect(ctrl.topChallenges.map((c) => c.id), equals(['ch-sched-2']));

      ctrl.setStatusFilter('draft');
      expect(ctrl.topChallenges.map((c) => c.id), equals(['ch-draft-3']));
    });

    test('audienceFilter filters topChallenges and filteredSubjectsList accurately', () {
      ctrl.setAudienceFilter('social');
      expect(ctrl.hasActiveFilters, isTrue);
      expect(ctrl.topChallenges.map((c) => c.id), equals(['ch-expired-sched-4']));
      expect(ctrl.filteredSubjectsList.map((s) => s['name']), equals(['History']));

      ctrl.setAudienceFilter('natural');
      expect(
        ctrl.topChallenges.map((c) => c.id),
        equals(['ch-live-1', 'ch-draft-3']),
      );
      expect(ctrl.filteredSubjectsList.map((s) => s['name']), equals(['Physics']));
    });

    test('clearFilters restores clean overview', () {
      ctrl.onSearch('Optics');
      ctrl.setStatusFilter('draft');
      ctrl.setAudienceFilter('natural');
      ctrl.setSubjectFilter(1);

      expect(ctrl.hasActiveFilters, isTrue);

      ctrl.clearFilters();

      expect(ctrl.hasActiveFilters, isFalse);
      expect(ctrl.searchQuery.value, isEmpty);
      expect(ctrl.statusFilter.value, equals('all'));
      expect(ctrl.audienceFilter.value, equals('all'));
      expect(ctrl.selectedSubjectId.value, isNull);
      expect(
        ctrl.topChallenges.map((c) => c.id),
        equals(['ch-live-1', 'ch-sched-2']),
      );
    });
  });
}
