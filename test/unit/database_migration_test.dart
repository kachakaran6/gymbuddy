import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymbuddy/data/database/database.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

void main() {
  group('AppDatabase idempotent migration tests', () {
    test('upgrades from v4 when workout_sets already has rir without duplicate column error', () async {
      final rawDb = sql.sqlite3.openInMemory();
      rawDb.execute('''
        CREATE TABLE user_preferences (
          id INTEGER NOT NULL PRIMARY KEY,
          theme_mode TEXT NOT NULL DEFAULT 'system',
          accent_key TEXT NOT NULL DEFAULT 'indigo',
          weight_unit TEXT NOT NULL DEFAULT 'kg',
          onboarding_complete INTEGER NOT NULL DEFAULT 0,
          notification_permission_state TEXT NOT NULL DEFAULT 'unknown',
          review_last_requested_at INTEGER NULL,
          review_eligible_completed_workouts INTEGER NOT NULL DEFAULT 0,
          schema_version INTEGER NOT NULL DEFAULT 1
        );
        CREATE TABLE exercise_definitions (
          id TEXT NOT NULL PRIMARY KEY,
          name TEXT NOT NULL,
          category TEXT NOT NULL,
          is_custom INTEGER NOT NULL DEFAULT 0,
          is_favorite INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL DEFAULT 0
        );
        CREATE TABLE workouts (
          id TEXT NOT NULL PRIMARY KEY,
          attendance_date TEXT NULL,
          started_at INTEGER NOT NULL,
          ended_at INTEGER NULL,
          status TEXT NOT NULL,
          notes TEXT NULL,
          created_at INTEGER NOT NULL DEFAULT 0
        );
        CREATE TABLE workout_exercises (
          id TEXT NOT NULL PRIMARY KEY,
          workout_id TEXT NOT NULL,
          exercise_id TEXT NOT NULL,
          sort_order INTEGER NOT NULL
        );
        CREATE TABLE workout_sets (
          id TEXT NOT NULL PRIMARY KEY,
          workout_exercise_id TEXT NOT NULL,
          sort_order INTEGER NOT NULL,
          set_type TEXT NOT NULL DEFAULT 'normal',
          weight_kg REAL NULL,
          reps INTEGER NULL,
          duration_seconds INTEGER NULL,
          distance_meters REAL NULL,
          estimated_calories INTEGER NULL,
          rir INTEGER NULL,
          completed_at INTEGER NULL
        );
        PRAGMA user_version = 4;
      ''');

      final db = AppDatabase(NativeDatabase.opened(rawDb));
      addTearDown(() async => db.close());

      // Trigger migration by querying tables directly
      final prefsRows = await db.select(db.userPreferences).get();
      expect(prefsRows, isEmpty);

      final setsRows = await db.select(db.workoutSets).get();
      expect(setsRows, isEmpty);

      final workoutRows = await db.select(db.workouts).get();
      expect(workoutRows, isEmpty);

      final workoutSetsInfo =
          await db.customSelect('PRAGMA table_info("workout_sets")').get();
      final setColumns = workoutSetsInfo.map((r) => r.read<String>('name')).toSet();
      expect(setColumns, containsAll(['rir', 'rpe']));

      final workoutsInfo =
          await db.customSelect('PRAGMA table_info("workouts")').get();
      final workoutColumns = workoutsInfo.map((r) => r.read<String>('name')).toSet();
      expect(
        workoutColumns,
        containsAll(['paused_at', 'paused_seconds', 'total_duration_seconds']),
      );

      final versionRow = await db.customSelect('PRAGMA user_version').getSingle();
      expect(versionRow.read<int>('user_version'), 6);
    });
  });
}
