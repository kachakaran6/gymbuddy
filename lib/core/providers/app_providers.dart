import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/database/database.dart';
import '../../data/repositories/repositories.dart';
import '../notifications/notification_service.dart';
import '../../domain/models/models.dart';
import '../../domain/services/streak_calculator.dart';
import '../../data/services/backup_service.dart';
import '../../data/services/universal_import_service.dart';
import '../services/rest_alarm_service.dart';
import '../services/samyukt_registry_service.dart';
import '../services/app_metadata_service.dart';
import '../utils/date_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Singletons
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

final repositoryProvider = Provider<GymRepository>((ref) {
  return GymRepository(ref.watch(databaseProvider));
});

final gymRepositoryProvider = repositoryProvider;

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return LocalNotificationService();
});

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(ref.watch(databaseProvider));
});

final universalImportServiceProvider = Provider<UniversalImportService>((ref) {
  return UniversalImportService(ref.watch(databaseProvider));
});

// Preferences State
class PreferencesNotifier extends StateNotifier<UserPreferencesModel> {
  final GymRepository _repo;

  PreferencesNotifier(this._repo, {UserPreferencesModel? initial})
      : super(initial ?? const UserPreferencesModel(themeMode: 'dark', accentKey: 'copper')) {
    load();
  }

  Future<void> load() async {
    final prefs = await _repo.getUserPreferences();
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString('pref_theme_mode', prefs.themeMode);
      await sp.setString('pref_accent_key', prefs.accentKey);
      if (prefs.onboardingComplete) {
        await sp.setBool('onboarding_complete', true);
      }
      final spOnboarding = sp.getBool('onboarding_complete') ?? false;
      if (spOnboarding && !prefs.onboardingComplete) {
        final updated = prefs.copyWith(onboardingComplete: true);
        state = updated;
        await _repo.updateUserPreferences(updated);
        return;
      }
    } catch (_) {}
    if (state.onboardingComplete && !prefs.onboardingComplete) {
      state = prefs.copyWith(onboardingComplete: true);
    } else {
      state = prefs;
    }
  }

  Future<void> setThemeMode(String themeMode) async {
    state = state.copyWith(themeMode: themeMode);
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString('pref_theme_mode', themeMode);
    } catch (_) {}
    await _repo.updateUserPreferences(state);
  }

  Future<void> setAccentKey(String accentKey) async {
    state = state.copyWith(accentKey: accentKey);
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString('pref_accent_key', accentKey);
    } catch (_) {}
    await _repo.updateUserPreferences(state);
  }

  Future<void> setWeightUnit(String unit) async {
    state = state.copyWith(weightUnit: unit);
    await _repo.updateUserPreferences(state);
  }

  Future<void> setOnboardingComplete(bool complete) async {
    state = state.copyWith(onboardingComplete: complete);
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool('onboarding_complete', complete);
    } catch (_) {}
    await _repo.updateUserPreferences(state);
  }

  Future<void> setNotificationPermissionState(String permState) async {
    state = state.copyWith(notificationPermissionState: permState);
    await _repo.updateUserPreferences(state);
  }
}

final userPreferencesProvider =
    StateNotifierProvider<PreferencesNotifier, UserPreferencesModel>((ref) {
      return PreferencesNotifier(ref.watch(repositoryProvider));
    });

// User Name State
class UserNameNotifier extends StateNotifier<String> {
  UserNameNotifier() : super('') {
    load();
  }

  Future<void> load() async {
    try {
      final sp = await SharedPreferences.getInstance();
      state = sp.getString('user_name') ?? '';
    } catch (_) {}
  }

  Future<void> setUserName(String name) async {
    state = name;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString('user_name', name);
    } catch (_) {}
  }
}

final userNameProvider = StateNotifierProvider<UserNameNotifier, String>((ref) {
  return UserNameNotifier();
});

// Schedule State
class ScheduleNotifier extends StateNotifier<List<GymScheduleModel>> {
  final GymRepository _repo;

  ScheduleNotifier(this._repo) : super([]) {
    load();
  }

  Future<void> load() async {
    final schedules = await _repo.getGymSchedules();
    state = schedules;
  }

  Future<void> updateSchedules(List<GymScheduleModel> schedules) async {
    state = schedules;
    await _repo.saveGymSchedules(schedules);
  }
}

final gymScheduleProvider =
    StateNotifierProvider<ScheduleNotifier, List<GymScheduleModel>>((ref) {
      return ScheduleNotifier(ref.watch(repositoryProvider));
    });

// Reminder Offsets State
class OffsetsNotifier extends StateNotifier<List<ReminderOffsetModel>> {
  final GymRepository _repo;

  OffsetsNotifier(this._repo) : super([]) {
    load();
  }

  Future<void> load() async {
    final offsets = await _repo.getReminderOffsets();
    state = offsets;
  }

  Future<void> setPreset(List<int> offsets) async {
    await _repo.setReminderOffsetsPreset(offsets);
    await load();
  }
}

final reminderOffsetsProvider =
    StateNotifierProvider<OffsetsNotifier, List<ReminderOffsetModel>>((ref) {
      return OffsetsNotifier(ref.watch(repositoryProvider));
    });

// Attendance & Streak State
class AttendanceState {
  final Map<String, AttendanceStatus> attendances;
  final StreakModel streak;

  const AttendanceState({required this.attendances, required this.streak});
}

class AttendanceNotifier extends StateNotifier<AttendanceState> {
  final GymRepository _repo;
  final NotificationService _notifService;

  AttendanceNotifier(this._repo, this._notifService)
    : super(
        const AttendanceState(
          attendances: {},
          streak: StreakModel(currentStreak: 0, longestStreak: 0),
        ),
      ) {
    load();
  }

  Future<void> load() async {
    final schedules = await _repo.getGymSchedules();
    await _repo.reconcileMissedDays(schedules);
    final attendances = await _repo.getAllAttendances();

    final activeDays = schedules
        .where((s) => s.enabled)
        .map((s) => s.weekday)
        .toSet();
    final streak = StreakCalculator.calculateStreak(
      attendances: attendances,
      gymDays: activeDays,
      today: DateTime.now(),
    );

    state = AttendanceState(attendances: attendances, streak: streak);
    _scheduleNotifications(
      activeDays,
      schedules,
      attendances,
      streak.currentStreak,
    );
  }

  Future<bool> checkInToday() async {
    final todayIso = GymDateUtils.todayIso();
    final success = await _repo.recordCheckIn(todayIso);

    final offsets = await _repo.getReminderOffsets();
    final offsetMins = offsets.map((o) => o.offsetMinutes).toList();
    await _notifService.cancelRemindersForDate(todayIso, offsetMins);

    await load();
    return success;
  }

  Future<void> _scheduleNotifications(
    Set<int> activeDays,
    List<GymScheduleModel> schedules,
    Map<String, AttendanceStatus> attendances,
    int currentStreak,
  ) async {
    final offsets = await _repo.getReminderOffsets();
    final offsetMins = offsets
        .where((o) => o.enabled)
        .map((o) => o.offsetMinutes)
        .toList();

    if (schedules.isEmpty) {
      return;
    }

    final sampleSchedule = schedules.firstWhere(
      (s) => s.enabled,
      orElse: () => schedules.first,
    );

    await _notifService.scheduleRemindersForSchedule(
      activeGymDays: activeDays,
      gymHour: sampleSchedule.gymHour,
      gymMinute: sampleSchedule.gymMinute,
      offsetMinutesList: offsetMins,
      attendances: attendances,
      currentStreak: currentStreak,
    );
  }
}

final attendanceProvider =
    StateNotifierProvider<AttendanceNotifier, AttendanceState>((ref) {
      return AttendanceNotifier(
        ref.watch(repositoryProvider),
        ref.watch(notificationServiceProvider),
      );
    });

// Active Workout State
class WorkoutNotifier extends StateNotifier<WorkoutSessionModel?> {
  final GymRepository _repo;

  WorkoutNotifier(this._repo) : super(null) {
    load();
  }

  Future<void> load() async {
    final active = await _repo.getActiveWorkout();
    state = active;
  }

  Future<void> startWorkout() async {
    final todayIso = GymDateUtils.todayIso();
    final session = await _repo.startWorkout(todayIso);
    state = session;
  }

  Future<void> repeatWorkout(WorkoutSessionModel sourceWorkout) async {
    final todayIso = GymDateUtils.todayIso();
    final session = await _repo.repeatWorkout(sourceWorkout, todayIso);
    state = session;
  }

  Future<void> addExercise(String exerciseId) async {
    if (state == null) return;
    await _repo.addExerciseToWorkout(state!.id, exerciseId);
    await load();
  }

  Future<void> addSet(String workoutExerciseId) async {
    if (state == null) return;
    await _repo.addSetToWorkoutExercise(workoutExerciseId);
    await load();
  }

  Future<void> updateSet(WorkoutSetModel setModel) async {
    await _repo.updateWorkoutSet(setModel);
    await load();
  }

  Future<void> deleteSet(String setId) async {
    await _repo.deleteWorkoutSet(setId);
    await load();
  }

  Future<void> deleteExercise(String workoutExerciseId) async {
    await _repo.deleteWorkoutExercise(workoutExerciseId);
    await load();
  }

  Future<WorkoutSessionModel?> pauseWorkout() async {
    if (state == null) return null;
    final updated = await _repo.pauseWorkout(state!.id);
    if (updated != null) state = updated;
    return state;
  }

  Future<WorkoutSessionModel?> resumeWorkout() async {
    if (state == null) return null;
    final updated = await _repo.resumeWorkout(state!.id);
    if (updated != null) state = updated;
    return state;
  }

  Future<WorkoutSessionModel?> togglePause() async {
    if (state == null) return null;
    if (state!.isPaused) {
      return await resumeWorkout();
    } else {
      return await pauseWorkout();
    }
  }

  Future<WorkoutSessionModel?> resetWorkoutTimer() async {
    if (state == null) return null;
    final updated = await _repo.resetWorkoutTimer(state!.id);
    if (updated != null) state = updated;
    return state;
  }

  Future<WorkoutSessionModel?> finishWorkout({
    String? notes,
    int? overrideDurationSeconds,
  }) async {
    if (state == null) return null;
    final finalized = await _repo.finishWorkout(
      state!.id,
      notes: notes,
      overrideDurationSeconds: overrideDurationSeconds,
    );
    state = null;
    return finalized;
  }

  Future<void> discardWorkout() async {
    if (state == null) return;
    await _repo.discardWorkout(state!.id);
    state = null;
  }
}

final activeWorkoutProvider =
    StateNotifierProvider<WorkoutNotifier, WorkoutSessionModel?>((ref) {
      return WorkoutNotifier(ref.watch(repositoryProvider));
    });

// Exercises Library State
final exerciseListProvider = FutureProvider<List<ExerciseModel>>((ref) async {
  final repo = ref.watch(repositoryProvider);
  return await repo.getExerciseDefinitions();
});

final completedWorkoutsProvider = FutureProvider<List<WorkoutSessionModel>>((
  ref,
) async {
  final repo = ref.watch(repositoryProvider);
  return await repo.getCompletedWorkouts();
});

// XP & Gamification State
final totalXpProvider = FutureProvider<int>((ref) async {
  final repo = ref.watch(repositoryProvider);
  return await repo.getTotalXp();
});

final achievementsProvider = FutureProvider<List<AchievementModel>>((
  ref,
) async {
  final repo = ref.watch(repositoryProvider);
  final attState = ref.watch(attendanceProvider);
  return await repo.getAchievements(attState.streak.currentStreak);
});

final templatesProvider = FutureProvider<List<WorkoutTemplateModel>>((
  ref,
) async {
  final repo = ref.watch(repositoryProvider);
  return await repo.getTemplates();
});

// Rest Timer State
class RestTimerState {
  final DateTime? startTime;
  final int initialDuration; // in seconds
  final int remainingSeconds;
  final bool isRunning;
  final bool isComplete;

  RestTimerState({
    this.startTime,
    this.initialDuration = 60,
    this.remainingSeconds = 60,
    this.isRunning = false,
    this.isComplete = false,
  });

  RestTimerState copyWith({
    DateTime? startTime,
    int? initialDuration,
    int? remainingSeconds,
    bool? isRunning,
    bool? isComplete,
  }) {
    return RestTimerState(
      startTime: startTime ?? this.startTime,
      initialDuration: initialDuration ?? this.initialDuration,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      isRunning: isRunning ?? this.isRunning,
      isComplete: isComplete ?? this.isComplete,
    );
  }
}

class RestTimerNotifier extends StateNotifier<RestTimerState> {
  RestTimerNotifier() : super(RestTimerState());
  Timer? _ticker;

  void startTimer(int seconds) {
    _ticker?.cancel();
    state = RestTimerState(
      startTime: DateTime.now(),
      initialDuration: seconds,
      remainingSeconds: seconds,
      isRunning: true,
      isComplete: false,
    );
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (state.remainingSeconds > 1) {
        state = state.copyWith(remainingSeconds: state.remainingSeconds - 1);
      } else {
        timer.cancel();
        _ticker = null;
        state = state.copyWith(
          remainingSeconds: 0,
          isRunning: false,
          isComplete: true,
        );
        RestAlarmService.instance.playAlarm();
      }
    });
  }

  void stopTimer() {
    _ticker?.cancel();
    _ticker = null;
    RestAlarmService.instance.stopAlarm();
    state = RestTimerState(
      isRunning: false,
      remainingSeconds: 0,
      isComplete: false,
    );
  }

  void addTime(int seconds) {
    final newRemaining = (state.remainingSeconds + seconds).clamp(0, 3600);
    state = state.copyWith(remainingSeconds: newRemaining, isComplete: false);
    if (!state.isRunning && newRemaining > 0) {
      startTimer(newRemaining);
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}

final restTimerProvider =
    StateNotifierProvider<RestTimerNotifier, RestTimerState>((ref) {
      return RestTimerNotifier();
    });

class ExercisePerformanceParams {
  final String exerciseId;
  final String weightUnit;

  ExercisePerformanceParams(this.exerciseId, this.weightUnit);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExercisePerformanceParams &&
          runtimeType == other.runtimeType &&
          exerciseId == other.exerciseId &&
          weightUnit == other.weightUnit;

  @override
  int get hashCode => exerciseId.hashCode ^ weightUnit.hashCode;
}

final previousPerformanceProvider =
    FutureProvider.family<String?, ExercisePerformanceParams>((
      ref,
      params,
    ) async {
      final repo = ref.watch(repositoryProvider);
      return await repo.getPreviousPerformance(
        params.exerciseId,
        params.weightUnit,
      );
    });

// Samyukt Ecosystem Providers
final samyuktRegistryServiceProvider = Provider<SamyuktRegistryService>((ref) {
  return SamyuktRegistryService();
});

final samyuktCatalogProvider =
    FutureProvider<RegistryResult>((ref) async {
  final service = ref.watch(samyuktRegistryServiceProvider);
  return await service.getApps();
});

final appMetadataProvider = FutureProvider<AppMetadata>((ref) async {
  return await AppMetadataService.getAppMetadata();
});
