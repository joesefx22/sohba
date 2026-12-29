import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sohba/core/data/local/local_prefs.dart';
import 'package:sohba/core/services/home_widget_service.dart';
import 'prayer_engine.dart';
import 'prayer_log.dart';
import 'prayer_repository.dart';

class PrayerProvider extends ChangeNotifier {
  final _repo = PrayerRepository();
  final _prefs = LocalPrefs.instance;

  DateTime _selectedDate = _dateOnly(DateTime.now());
  DateTime _lastKnownToday = _dateOnly(DateTime.now());
  DateTime _displayedWeekStart = _weekStartFor(_dateOnly(DateTime.now()));
  Map<PrayerName, PrayerStatus> _statuses = {};
  Map<PrayerName, PrayerStatus> _todayStatuses = {};
  final Map<DateTime, Map<PrayerName, PrayerStatus>> _weekSummaries = {};
  final Set<DateTime> _fetchedWeekStarts = {};

  bool _loading = false;
  bool _weekLoading = false;
  int _weekRequestToken = 0;
  Timer? _refreshTimer;

  DateTime get todayDate => PrayerEngine.currentPrayerDay(DateTime.now());
  DateTime get selectedDate => _selectedDate;
  DateTime get displayedWeekStart => _displayedWeekStart;
  List<DateTime> get displayedWeekDays =>
      List.generate(7, (i) => _displayedWeekStart.add(Duration(days: i)));

  /// Statuses for [selectedDate] (used by `PrayerPage`).
  Map<PrayerName, PrayerStatus> get statuses => Map.unmodifiable(_statuses);

  /// Always-live statuses for [todayDate] (used by `HomePage`).
  Map<PrayerName, PrayerStatus> get todayStatuses =>
      Map.unmodifiable(_todayStatuses.isEmpty ? _statuses : _todayStatuses);

  Map<DateTime, Map<PrayerName, PrayerStatus>> get weekSummaries =>
      Map.unmodifiable(_weekSummaries);

  bool get loading => _loading;
  bool get weekLoading => _weekLoading;

  bool get isViewingToday => _isSameDay(_selectedDate, todayDate);

  bool get canGoNextWeek =>
      _displayedWeekStart.isBefore(_weekStartFor(todayDate));

  bool get isSelectedDateEditable => isDateEditable(_selectedDate);

  /// Total hasanat for today's prayer day (used by `HomePage`).
  int get todayHasanat => PrayerEngine.totalHasanatForDay(todayStatuses);

  /// Total hasanat for the currently selected day on `PrayerPage`.
  int get selectedDayHasanat => PrayerEngine.totalHasanatForDay(_statuses);

  int get todayRecordedCount => _countRecorded(todayStatuses);
  int get selectedRecordedCount => _countRecorded(_statuses);

  bool isSameAsToday(DateTime date) => _isSameDay(date, todayDate);

  bool isFutureDate(DateTime date) => _dateOnly(date).isAfter(todayDate);

  bool isDateEditable(DateTime date) {
    final day = _dateOnly(date);
    if (day.isAfter(todayDate)) return false;
    return !DateTime.now().isAfter(PrayerEngine.deadlineForDay(day));
  }

  Map<PrayerName, PrayerStatus> statusesForDate(DateTime date) {
    final key = _dateOnly(date);
    if (_isSameDay(key, _selectedDate) && _statuses.isNotEmpty) {
      return _statuses;
    }
    if (_isSameDay(key, todayDate) && _todayStatuses.isNotEmpty) {
      return _todayStatuses;
    }
    final cached = _weekSummaries[key];
    if (cached != null) return cached;

    return PrayerEngine.computeStatuses(
      date: key,
      logged: const {},
      now: DateTime.now(),
    );
  }

  PrayerStatus statusFor(PrayerName prayer, {DateTime? date}) {
    final map = statusesForDate(date ?? _selectedDate);
    return map[prayer] ?? PrayerStatus.upcoming;
  }

  int recordedCountForDate(DateTime date) =>
      _countRecorded(statusesForDate(date));

  String? get _userId {
    try {
      return Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  // ══════════════════════════════════════════════════════════
  // Initial load & Refresh
  // ══════════════════════════════════════════════════════════
  Future<void> load({bool resetToToday = false}) async {
    _loading = true;
    notifyListeners();

    await _sweepMissed();

    final now = DateTime.now();
    final today = PrayerEngine.currentPrayerDay(now);
    _lastKnownToday = today;
    final todayWeekStart = _weekStartFor(today);

    if (_todayStatuses.isEmpty || resetToToday || _selectedDate.isAfter(today)) {
      _selectedDate = today;
      _displayedWeekStart = todayWeekStart;
    }

    // 1) Immediate local hydration so UI paints instantly (even offline).
    final todayLogs = await _repo.fetchForDate(today);
    _todayStatuses = _computeForLogs(today, todayLogs, now);
    _weekSummaries[today] = _todayStatuses;

    if (_isSameDay(_selectedDate, today)) {
      _statuses = _todayStatuses;
    } else {
      final selectedLogs = await _repo.fetchForDate(_selectedDate);
      _statuses = _computeForLogs(_selectedDate, selectedLogs, now);
      _weekSummaries[_selectedDate] = _statuses;
    }

    _loading = false;
    notifyListeners();
    _startAutoRefresh();
    unawaited(HomeWidgetService.updateFromLocal(today));

    // 2) Fetch the displayed 7-day week (and today's week if different) from
    // Supabase in a single query with offline fallback.
    await loadWeek(_displayedWeekStart, forceRemote: true);
    if (!_isSameDay(_displayedWeekStart, todayWeekStart)) {
      await _syncWeekSummaries(todayWeekStart, updateDisplayed: false);
    }
    unawaited(HomeWidgetService.updateFromLocal(todayDate));
  }

  // ══════════════════════════════════════════════════════════
  // Week Strip & Date Selection
  // ══════════════════════════════════════════════════════════
  Future<void> loadWeek(
    DateTime weekStart, {
    bool forceRemote = false,
  }) async {
    final normalizedStart = _weekStartFor(weekStart);
    final maxStart = _weekStartFor(todayDate);
    if (normalizedStart.isAfter(maxStart)) return;

    _displayedWeekStart = normalizedStart;
    await _syncWeekSummaries(
      normalizedStart,
      updateDisplayed: true,
      forceRemote: forceRemote,
    );
  }

  Future<void> _syncWeekSummaries(
    DateTime weekStart, {
    required bool updateDisplayed,
    bool forceRemote = false,
  }) async {
    final userId = _userId;
    final now = DateTime.now();
    final today = PrayerEngine.currentPrayerDay(now);
    final token = ++_weekRequestToken;

    if (userId != null) {
      // Instant local pass so dots render without waiting for network.
      final localGrouped = await _repo.getLocalWeekLogs(
        userId: userId,
        weekStart: weekStart,
      );
      _applyGroupedLogs(localGrouped, now: now, today: today);
      notifyListeners();
    }

    if (userId == null) return;
    if (!forceRemote && _fetchedWeekStarts.contains(weekStart)) return;

    if (updateDisplayed) {
      _weekLoading = true;
      notifyListeners();
    }

    try {
      final remoteGrouped = await _repo.fetchWeekLogs(
        userId: userId,
        weekStart: weekStart,
      );
      if (updateDisplayed && token != _weekRequestToken) return;

      _fetchedWeekStarts.add(weekStart);
      _applyGroupedLogs(remoteGrouped, now: DateTime.now(), today: todayDate);
    } catch (e) {
      debugPrint('PrayerProvider._syncWeekSummaries error: $e');
    } finally {
      if (updateDisplayed && token == _weekRequestToken) {
        _weekLoading = false;
      }
      notifyListeners();
    }
  }

  void _applyGroupedLogs(
    Map<DateTime, List<PrayerLog>> grouped, {
    required DateTime now,
    required DateTime today,
  }) {
    for (final entry in grouped.entries) {
      final day = _dateOnly(entry.key);
      final computed = _computeForLogs(day, entry.value, now);
      _weekSummaries[day] = computed;
      if (_isSameDay(day, today)) {
        _todayStatuses = computed;
      }
      if (_isSameDay(day, _selectedDate)) {
        _statuses = computed;
      }
    }
  }

  /// Selects a date up to [todayDate] and smoothly loads its prayer logs.
  Future<void> selectDate(DateTime date) async {
    final target = _dateOnly(date);
    final today = todayDate;
    if (target.isAfter(today)) return;

    _selectedDate = target;

    // Immediate switch from cached week summary or local store.
    final cached = _weekSummaries[target];
    if (cached != null) {
      _statuses = cached;
      notifyListeners();
    } else {
      final localLogs = await _repo.fetchForDate(target);
      final computed = _computeForLogs(target, localLogs, DateTime.now());
      _weekSummaries[target] = computed;
      _statuses = computed;
      notifyListeners();
    }

    final targetWeekStart = _weekStartFor(target);
    if (!_isSameDay(targetWeekStart, _displayedWeekStart) ||
        !_fetchedWeekStarts.contains(targetWeekStart)) {
      await loadWeek(targetWeekStart);
    }
  }

  /// Jumps directly back to today's prayer day & current week.
  Future<void> selectToday() async {
    final today = todayDate;
    final todayWeekStart = _weekStartFor(today);
    _displayedWeekStart = todayWeekStart;
    await selectDate(today);
  }

  /// Navigates forward or backward by whole weeks (never into future weeks).
  Future<void> shiftWeek(int weeksDelta) async {
    final today = todayDate;
    final currentWeekStart = _weekStartFor(today);
    final targetWeekStart = _displayedWeekStart.add(
      Duration(days: 7 * weeksDelta),
    );
    if (targetWeekStart.isAfter(currentWeekStart)) return;

    // Move selected date by the same delta, clamped to <= today.
    var nextSelected = _selectedDate.add(Duration(days: 7 * weeksDelta));
    if (nextSelected.isAfter(today)) {
      nextSelected = today;
    }

    _displayedWeekStart = targetWeekStart;
    await selectDate(nextSelected);
  }

  // ══════════════════════════════════════════════════════════
  // Record API — supports status selection, toggle-off & explicit targetDate
  // ══════════════════════════════════════════════════════════
  Future<bool> recordWithStatus(
    PrayerName prayer,
    PrayerStatus status, {
    DateTime? targetDate,
  }) async {
    final userId = _userId;
    if (userId == null) return false;

    if (status == PrayerStatus.upcoming) return false;

    final now = DateTime.now();
    final today = PrayerEngine.currentPrayerDay(now);
    final date = _dateOnly(targetDate ?? _selectedDate);

    if (date.isAfter(today) || now.isAfter(PrayerEngine.deadlineForDay(date))) {
      await load();
      return false;
    }

    final existingMap = statusesForDate(date);
    final current = existingMap[prayer];

    // Toggle off when tapping the active status again or clearing to pending.
    if (status == PrayerStatus.pending || current == status) {
      if (current == PrayerStatus.pending || current == PrayerStatus.upcoming) {
        return false;
      }
      final cleared = PrayerLog(
        id: PrayerLog.makeId(userId, date, prayer),
        userId: userId,
        date: date,
        prayer: prayer,
        status: PrayerStatus.pending,
        hasanat: 0,
        sayyiat: 0,
      );
      await _repo.save(cleared);
      _updateCachedStatus(date, prayer, PrayerStatus.pending, today: today);
      return true;
    }

    final (hasanat, sayyiat) = PrayerEngine.rewardsFor(status);
    final log = PrayerLog(
      id: PrayerLog.makeId(userId, date, prayer),
      userId: userId,
      date: date,
      prayer: prayer,
      status: status,
      hasanat: hasanat,
      sayyiat: sayyiat,
      recordedAt: now,
    );

    await _repo.save(log);
    _updateCachedStatus(date, prayer, status, today: today);
    return true;
  }

  void _updateCachedStatus(
    DateTime date,
    PrayerName prayer,
    PrayerStatus status, {
    required DateTime today,
  }) {
    final base = Map<PrayerName, PrayerStatus>.from(statusesForDate(date));
    base[prayer] = status;
    _weekSummaries[date] = base;

    if (_isSameDay(date, today)) {
      _todayStatuses = base;
    }
    if (_isSameDay(date, _selectedDate)) {
      _statuses = base;
    }
    notifyListeners();
  }

  /// Recent local + cached prayer logs for badge evaluation.
  Future<List<PrayerLog>> getRecentLogsForBadges({
    required String userId,
    int days = 60,
  }) {
    final today = todayDate;
    return _repo.getLogsInRange(
      userId: userId,
      from: today.subtract(Duration(days: days)),
      to: today,
    );
  }

  // Backward compatibility
  Future<bool> record(PrayerName prayer, {required bool congregation}) =>
      recordWithStatus(
        prayer,
        congregation ? PrayerStatus.congregation : PrayerStatus.individual,
      );

  Future<bool> recordPrayer(PrayerName prayer, {required bool congregation}) =>
      record(prayer, congregation: congregation);

  Future<bool> markRepented(PrayerName prayer) async => false;

  // ══════════════════════════════════════════════════════════
  // Sweep
  // ══════════════════════════════════════════════════════════
  Future<void> _sweepMissed() async {
    final userId = _userId;
    if (userId == null) return;

    final now = DateTime.now();
    final currentDay = PrayerEngine.currentPrayerDay(now);
    final lastSweepStr = await _prefs.getString('last_sweep_date');
    final lastSweep =
        lastSweepStr != null ? DateTime.parse(lastSweepStr) : currentDay;

    var d = lastSweep;
    while (d.isBefore(currentDay)) {
      final logs = await _repo.fetchForDate(d);
      final logged = {for (final l in logs) l.prayer: l.status};

      for (final prayer in PrayerName.values) {
        final s = logged[prayer];
        if (s == PrayerStatus.mosque ||
            s == PrayerStatus.congregation ||
            s == PrayerStatus.individual ||
            s == PrayerStatus.qada ||
            s == PrayerStatus.missed) {
          continue;
        }

        await _repo.save(PrayerLog(
          id: PrayerLog.makeId(userId, d, prayer),
          userId: userId,
          date: d,
          prayer: prayer,
          status: PrayerStatus.missed,
          sayyiat: 200,
        ));
      }
      d = d.add(const Duration(days: 1));
    }
    await _prefs.setString('last_sweep_date', currentDay.toIso8601String());
  }

  void _startAutoRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(minutes: 1), (_) async {
      final now = DateTime.now();
      final day = PrayerEngine.currentPrayerDay(now);
      final dayRolledOver = !_isSameDay(day, _lastKnownToday);
      final wasViewingPreviousToday = _isSameDay(_selectedDate, _lastKnownToday);

      if (dayRolledOver) {
        _lastKnownToday = day;
        await load(resetToToday: wasViewingPreviousToday);
        return;
      }

      final todayLogs = await _repo.fetchForDate(day);
      final updatedToday = _computeForLogs(day, todayLogs, now);
      _todayStatuses = updatedToday;
      _weekSummaries[day] = updatedToday;
      if (_isSameDay(_selectedDate, day)) {
        _statuses = updatedToday;
      }
      notifyListeners();
    });
  }

  static Map<PrayerName, PrayerStatus> _computeForLogs(
    DateTime date,
    List<PrayerLog> logs,
    DateTime now,
  ) {
    final logged = {for (final l in logs) l.prayer: l.status};
    return PrayerEngine.computeStatuses(date: date, logged: logged, now: now);
  }

  static int _countRecorded(Map<PrayerName, PrayerStatus> map) {
    var count = 0;
    for (final p in PrayerName.values) {
      if (map[p]?.isRecorded ?? false) count++;
    }
    return count;
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime _weekStartFor(DateTime d) {
    final normalized = _dateOnly(d);
    return normalized.subtract(Duration(days: normalized.weekday % 7));
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }
}
