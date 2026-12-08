import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:m_admin/data/repositories/challenge_repository.dart';
import 'package:m_admin/features/challenges/models/challenge_model.dart';
import 'package:m_admin/utils/exceptions/exception_handler.dart';
import 'package:m_admin/utils/helpers/snackbar_helper.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ChallengesListController extends GetxController {
  static ChallengesListController get instance => Get.find();

  final _repo = ChallengeRepository();
  SupabaseClient get _sb => Supabase.instance.client;

  final isLoading = false.obs;
  final isRefreshing = false.obs;

  final challenges = <LeaderboardChallengeModel>[].obs;
  final subjects = <Map<String, dynamic>>[].obs;

  // Filter states
  final statusFilter = 'all'.obs; // 'all', 'draft', 'scheduled', 'live', 'closed', 'archived'
  final audienceFilter = 'all'.obs; // 'all', 'natural', 'social', 'both'
  final selectedSubjectId = RxnInt();
  final searchCtrl = TextEditingController();
  final searchQuery = ''.obs;

  RealtimeChannel? _realtimeChannel;

  // KPI Getters
  int get liveCount => challenges.where((c) => c.isLive).length;
  int get scheduledCount => challenges.where((c) => c.isScheduled).length;
  int get closedCount => challenges.where((c) => c.isClosed || c.isArchived).length;
  int get draftCount => challenges.where((c) => c.isDraft).length;

  // Top Section: Live & Scheduled on clean overview, or ALL matching challenges across every status when searching/filtering
  bool get hasActiveFilters =>
      searchQuery.value.trim().isNotEmpty ||
      statusFilter.value != 'all' ||
      audienceFilter.value != 'all' ||
      selectedSubjectId.value != null;

  List<LeaderboardChallengeModel> get topChallenges {
    final list = filteredChallenges;
    if (!hasActiveFilters) {
      return list.where((c) => c.isLive || c.isScheduled).toList();
    }
    return list;
  }

  /// Normalized time-aware lifecycle status key for display, filtering, and search.
  static String effectiveStatus(LeaderboardChallengeModel c) {
    if (c.isDraft) return 'draft';
    if (c.isLive) return 'live';
    if (c.isScheduled) return 'scheduled';
    if (c.isArchived) return 'archived';
    if (c.isClosed) return 'closed';
    return c.status.toLowerCase();
  }

  static bool matchesStatusFilter(
    LeaderboardChallengeModel c,
    String statusFilter,
  ) {
    final filter = statusFilter.trim().toLowerCase();
    if (filter.isEmpty || filter == 'all') return true;
    switch (filter) {
      case 'live':
        return c.isLive;
      case 'scheduled':
        return c.isScheduled;
      case 'draft':
        return c.isDraft;
      case 'closed':
        return c.isClosed || c.isArchived;
      case 'archived':
        return c.isArchived;
      default:
        return c.status.toLowerCase() == filter;
    }
  }

  static bool matchesAudienceFilter(
    LeaderboardChallengeModel c,
    String audienceFilter,
  ) {
    final filter = audienceFilter.trim().toLowerCase();
    if (filter.isEmpty || filter == 'all') return true;
    final actual = c.audience.toLowerCase();
    if (filter == 'both') {
      return actual == 'both' || actual == 'all';
    }
    return actual == filter;
  }

  /// Full challenge search across title, subject, question set, status, audience, IDs, policy, and tier.
  static bool matchesSearchQuery(
    LeaderboardChallengeModel c,
    String rawQuery, {
    String? resolvedSubjectName,
  }) {
    final trimmed = rawQuery.trim().toLowerCase();
    if (trimmed.isEmpty) return true;

    final tokens =
        trimmed.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    if (tokens.isEmpty) return true;

    final audienceLower = c.audience.toLowerCase();
    final audienceTerms = audienceLower == 'both' || audienceLower == 'all'
        ? 'both all natural social'
        : audienceLower;

    final statusKey = effectiveStatus(c);
    final statusTerms = c.isArchived ? 'archived closed' : statusKey;
    final corpus = [
      c.title,
      c.subjectName ?? '',
      resolvedSubjectName ?? '',
      c.setTitle ?? '',
      c.id,
      c.setId,
      statusTerms,
      c.status,
      audienceTerms,
      c.isPremium ? 'premium paid' : 'free',
      c.reviewPolicy,
      c.reviewPolicyLabel,
      '${c.questionCount}q',
      '${c.questionCount} questions',
      '${c.durationMinutes}m',
      '${c.durationMinutes} min',
    ].join(' ').toLowerCase();

    return tokens.every(corpus.contains);
  }

  bool matchesSubject(
    LeaderboardChallengeModel c,
    int subjectId, [
    String? targetName,
  ]) {
    final resolved =
        (targetName ?? _getSubjectNameById(subjectId))?.toLowerCase();
    return c.subjectId == subjectId ||
        (resolved != null && c.subjectName?.toLowerCase() == resolved);
  }

  String? _getSubjectNameById(int id) {
    final sub = subjects.firstWhereOrNull((s) {
      final sid = (s['id'] as num?)?.toInt() ?? int.tryParse(s['id']?.toString() ?? '') ?? 0;
      return sid == id;
    });
    return sub?['name']?.toString();
  }

  // Challenges belonging to a specific subject
  List<LeaderboardChallengeModel> challengesForSubject(int subjectId, {bool applyStatusFilter = true}) {
    final query = searchQuery.value.trim();
    final targetName = _getSubjectNameById(subjectId);

    return challenges.where((c) {
      if (!matchesSubject(c, subjectId, targetName)) return false;

      if (applyStatusFilter && !matchesStatusFilter(c, statusFilter.value)) {
        return false;
      }
      if (!matchesAudienceFilter(c, audienceFilter.value)) {
        return false;
      }
      if (query.isNotEmpty) {
        return matchesSearchQuery(
          c,
          query,
          resolvedSubjectName: _getSubjectNameById(c.subjectId) ?? targetName,
        );
      }
      return true;
    }).toList();
  }

  // Total challenge stats across all subjects
  Map<String, int> get allSubjectsStats {
    return {
      'total': challenges.length,
      'live': liveCount,
      'scheduled': scheduledCount,
      'draft': draftCount,
      'closed': closedCount,
    };
  }

  // Count challenges by status for a subject
  Map<String, int> getSubjectStats(int subjectId) {
    final targetName = _getSubjectNameById(subjectId)?.toLowerCase();
    final subChallenges = challenges.where((c) {
      return c.subjectId == subjectId ||
          (targetName != null && c.subjectName?.toLowerCase() == targetName) ||
          (c.subjectId == 0 && targetName != null && c.subjectName?.toLowerCase() == targetName);
    }).toList();

    return {
      'total': subChallenges.length,
      'live': subChallenges.where((c) => c.isLive).length,
      'scheduled': subChallenges.where((c) => c.isScheduled).length,
      'draft': subChallenges.where((c) => c.isDraft).length,
      'closed': subChallenges.where((c) => c.isClosed || c.isArchived).length,
    };
  }

  // Subjects filtered by selected dropdown, status, or search
  List<Map<String, dynamic>> get filteredSubjectsList {
    final query = searchQuery.value.trim().toLowerCase();
    var list = subjects.toList();
    if (selectedSubjectId.value != null) {
      list = list.where((s) {
        final sid = (s['id'] as num?)?.toInt() ?? int.tryParse(s['id']?.toString() ?? '') ?? 0;
        return sid == selectedSubjectId.value;
      }).toList();
    }
    // If status or audience filter is active, only show subjects with matching challenges
    if (statusFilter.value != 'all' || audienceFilter.value != 'all') {
      list = list.where((s) {
        final sid = (s['id'] as num?)?.toInt() ?? int.tryParse(s['id']?.toString() ?? '') ?? 0;
        return challengesForSubject(sid, applyStatusFilter: true).isNotEmpty;
      }).toList();
    }
    if (query.isNotEmpty) {
      final tokens =
          query.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
      list = list.where((s) {
        final sid = (s['id'] as num?)?.toInt() ?? int.tryParse(s['id']?.toString() ?? '') ?? 0;
        final name = (s['name']?.toString() ?? '').toLowerCase();
        final nameMatches = tokens.every(name.contains);
        final hasMatchingChallenges =
            challengesForSubject(sid, applyStatusFilter: true).isNotEmpty;
        return nameMatches || hasMatchingChallenges;
      }).toList();
    }
    return list;
  }

  List<LeaderboardChallengeModel> get filteredChallenges {
    final query = searchQuery.value.trim();
    final selectedId = selectedSubjectId.value;
    final selectedSubjectName =
        selectedId != null ? _getSubjectNameById(selectedId) : null;

    return challenges.where((c) {
      if (query.isNotEmpty &&
          !matchesSearchQuery(
            c,
            query,
            resolvedSubjectName: _getSubjectNameById(c.subjectId),
          )) {
        return false;
      }

      if (!matchesStatusFilter(c, statusFilter.value)) {
        return false;
      }

      if (!matchesAudienceFilter(c, audienceFilter.value)) {
        return false;
      }

      if (selectedId != null &&
          !matchesSubject(c, selectedId, selectedSubjectName)) {
        return false;
      }

      return true;
    }).toList();
  }

  @override
  void onInit() {
    super.onInit();
    loadAll();
    _subscribeRealtime();
  }

  @override
  void onClose() {
    searchCtrl.dispose();
    if (_realtimeChannel != null) {
      try { _sb.removeChannel(_realtimeChannel!); } catch (_) {}
    }
    super.onClose();
  }

  void _subscribeRealtime() {
    try {
      _realtimeChannel = _sb
          .channel('admin_challenge_realtime_sync')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'leaderboard_challenges',
            callback: (_) => loadChallenges(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'challenge_questions',
            callback: (_) => loadChallenges(),
          )
          .subscribe();
    } catch (_) {}
  }

  Future<void> loadAll({bool showLoading = true}) async {
    if (showLoading) isLoading.value = true;
    isRefreshing.value = true;
    try {
      await Future.wait([
        loadSubjects(),
        loadChallenges(),
      ]);
    } catch (e) {
      SnackbarHelper.error('Error', AppExceptionHandler.handle(e).message);
    } finally {
      if (showLoading) isLoading.value = false;
      isRefreshing.value = false;
    }
  }

  Future<void> loadSubjects() async {
    try {
      subjects.value = await _repo.fetchSubjects();
    } catch (_) {}
  }

  final page = 0.obs;
  final hasMore = false.obs;
  final isLoadingMore = false.obs;
  static const pageSize = 1000;

  Future<void> loadChallenges({bool reload = true}) async {
    try {
      if (reload) {
        page.value = 0;
      }
      final rows = await _repo.fetchChallenges();
      challenges.value = rows;
      hasMore.value = false;
    } catch (e) {
      try {
        SnackbarHelper.error('Error loading challenges', AppExceptionHandler.handle(e).message);
      } catch (_) {}
    }
  }

  Future<void> loadMoreChallenges() async {
    await loadChallenges(reload: false);
  }

  void onSearch(String q) {
    searchQuery.value = q;
  }

  void setStatusFilter(String status) {
    statusFilter.value = status;
  }

  void setAudienceFilter(String audience) {
    audienceFilter.value = audience;
  }

  void setSubjectFilter(int? subjectId) {
    selectedSubjectId.value = subjectId;
  }

  void clearFilters() {
    searchCtrl.clear();
    searchQuery.value = '';
    statusFilter.value = 'all';
    audienceFilter.value = 'all';
    selectedSubjectId.value = null;
  }

  Future<void> closeChallenge(String id) async {
    try {
      isLoading.value = true;
      await _repo.closeChallenge(id);
      await loadChallenges();
      SnackbarHelper.success('Challenge Closed', 'Challenge has been manually closed and removed from live.');
    } catch (e) {
      SnackbarHelper.error('Error', AppExceptionHandler.handle(e).message);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteChallenge(String id) async {
    try {
      await _repo.deleteChallenge(id);
      challenges.removeWhere((c) => c.id == id);
      SnackbarHelper.success('Deleted', 'Challenge deleted successfully');
    } catch (e) {
      SnackbarHelper.error('Error', AppExceptionHandler.handle(e).message);
    }
  }

  Future<void> publishChallenge(String id, {bool forceLive = false}) async {
    try {
      final ch = challenges.firstWhereOrNull((c) => c.id == id);
      if (ch != null && ch.questionCount == 0) {
        SnackbarHelper.warning(
          'Questions Required',
          'Please edit the challenge and add at least 1 question before publishing.',
        );
        return;
      }
      isLoading.value = true;
      final newStatus = await _repo.publishChallenge(id, forceLive: forceLive);
      await loadChallenges();
      SnackbarHelper.success('Published', 'Challenge status is now ${newStatus.toUpperCase()}');
    } catch (e) {
      SnackbarHelper.error('Error', AppExceptionHandler.handle(e).message);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> updateChallengeStatus(String id, String newStatus) async {
    try {
      await _repo.updateChallengeStatus(id, newStatus);
      await loadChallenges();
      SnackbarHelper.success('Updated', 'Challenge status set to $newStatus');
    } catch (e) {
      SnackbarHelper.error('Error', AppExceptionHandler.handle(e).message);
    }
  }
}
