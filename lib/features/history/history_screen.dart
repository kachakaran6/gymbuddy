import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/date_utils.dart';
import '../../domain/models/models.dart';
import '../../widgets/gym_widgets.dart';
import '../workout/widgets/share_workout_modal.dart';
import '../workout/workout_logger_screen.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workoutsAsync = ref.watch(completedWorkoutsProvider);
    final prefs = ref.watch(userPreferencesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Workout History'), centerTitle: true),
      body: workoutsAsync.when(
        data: (workouts) {
          if (workouts.isEmpty) {
            return const GymEmptyState(
              icon: Icons.history_rounded,
              title: 'No workouts yet',
              body:
                  'Your completed sessions will appear here.\nComplete a check-in and log your first workout.',
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.base,
              AppSpacing.base,
              AppSpacing.base,
              // Bottom padding for floating nav
              100,
            ),
            itemCount: workouts.length,
            itemBuilder: (context, index) {
              final workout = workouts[index];
              return _WorkoutHistoryCard(
                workout: workout,
                weightUnit: prefs.weightUnit,
                onRepeat: () async {
                  HapticFeedback.mediumImpact();
                  await ref
                      .read(activeWorkoutProvider.notifier)
                      .repeatWorkout(workout);
                  if (context.mounted) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const WorkoutLoggerScreen(),
                      ),
                    );
                  }
                },
                onShare: () {
                  HapticFeedback.lightImpact();
                  ShareWorkoutModal.show(
                    context,
                    workout: workout,
                    weightUnit: prefs.weightUnit,
                  );
                },
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error loading history: $e')),
      ),
    );
  }
}

class _WorkoutHistoryCard extends StatefulWidget {
  final WorkoutSessionModel workout;
  final String weightUnit;
  final VoidCallback onRepeat;
  final VoidCallback onShare;

  const _WorkoutHistoryCard({
    required this.workout,
    required this.weightUnit,
    required this.onRepeat,
    required this.onShare,
  });

  @override
  State<_WorkoutHistoryCard> createState() => _WorkoutHistoryCardState();
}

class _WorkoutHistoryCardState extends State<_WorkoutHistoryCard>
    with SingleTickerProviderStateMixin {
  bool _isExpanded = false;
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppDurations.normal,
    );
    _animation = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final workout = widget.workout;
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF161616) : Colors.white;
    final borderColor = isDark
        ? const Color(0xFF262626)
        : const Color(0xFFE5E5E5);

    final dateStr = GymDateUtils.formatDate(workout.startedAt);
    final timeStr = GymDateUtils.formatTimeOfDay(
      workout.startedAt.hour,
      workout.startedAt.minute,
    );
    final duration = GymDateUtils.formatDuration(workout.durationSeconds);
    final volume = GymDateUtils.formatWeight(
      workout.totalVolumeKg,
      widget.weightUnit,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        children: [
          // Header — always visible
          InkWell(
            onTap: _toggle,
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.base),
              child: Row(
                children: [
                  // Status icon
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: workout.isQuickLog
                          ? Colors.amber.withValues(alpha: 0.15)
                          : const Color(0xFF16A34A).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Icon(
                      workout.isQuickLog
                          ? Icons.bolt_rounded
                          : Icons.check_circle_rounded,
                      color: workout.isQuickLog
                          ? Colors.amber
                          : const Color(0xFF16A34A),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  // Date & stats
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dateStr,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          workout.isQuickLog
                              ? '$timeStr · Quick Log · ${workout.exercises.isNotEmpty ? (workout.exercises.first.exercise?.name ?? "Exercise") : "Quick Log"}'
                              : '$timeStr · $duration · ${workout.exercises.length} exercises',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Volume + expand
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        volume,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      AnimatedRotation(
                        turns: _isExpanded ? 0.5 : 0,
                        duration: AppDurations.normal,
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: theme.colorScheme.onSurfaceVariant,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Expandable detail
          SizeTransition(
            sizeFactor: _animation,
            child: Column(
              children: [
                Divider(
                  height: 1,
                  thickness: 1,
                  color: borderColor,
                  indent: AppSpacing.base,
                  endIndent: AppSpacing.base,
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.base),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ...workout.exercises.map((ex) {
                        final exName = ex.exercise?.name ?? 'Exercise';
                        final setsText =
                            '${ex.sets.length} set${ex.sets.length == 1 ? '' : 's'}';
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Row(
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  exName,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                setsText,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: widget.onShare,
                              icon: const Icon(Icons.share_rounded, size: 16),
                              label: const Text('Share'),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              onPressed: widget.onRepeat,
                              icon: const Icon(Icons.replay_rounded, size: 16),
                              label: const Text('Repeat Workout'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
