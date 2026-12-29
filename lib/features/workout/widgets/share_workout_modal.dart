import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../domain/models/models.dart';

class ShareWorkoutModal extends StatefulWidget {
  final WorkoutSessionModel workout;
  final List<PersonalRecordModel> newPRs;
  final String weightUnit;

  const ShareWorkoutModal({
    super.key,
    required this.workout,
    this.newPRs = const [],
    required this.weightUnit,
  });

  static Future<void> show(
    BuildContext context, {
    required WorkoutSessionModel workout,
    List<PersonalRecordModel> newPRs = const [],
    required String weightUnit,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ShareWorkoutModal(
        workout: workout,
        newPRs: newPRs,
        weightUnit: weightUnit,
      ),
    );
  }

  @override
  State<ShareWorkoutModal> createState() => _ShareWorkoutModalState();
}

class _ShareWorkoutModalState extends State<ShareWorkoutModal> {
  final GlobalKey _cardKey = GlobalKey();
  bool _isSharing = false;

  String _formatBestSet(WorkoutExerciseModel ex) {
    final completedSets = ex.sets.where((s) => s.completedAt != null).toList();
    final setsToInspect = completedSets.isNotEmpty ? completedSets : ex.sets;
    if (setsToInspect.isEmpty) return '0 sets';

    WorkoutSetModel best = setsToInspect.first;
    double bestScore = -1;
    for (final s in setsToInspect) {
      final w = s.weightKg ?? 0;
      final r = s.reps ?? 0;
      final score = w > 0 ? w * (r > 0 ? r : 1) : r.toDouble();
      if (score > bestScore) {
        bestScore = score;
        best = s;
      }
    }

    final count = setsToInspect.length;
    final setLabel = '$count ${count == 1 ? 'set' : 'sets'}';
    final w = best.weightKg ?? 0;
    final r = best.reps ?? 0;

    if (w > 0 && r > 0) {
      return '$setLabel · Best ${GymDateUtils.formatWeight(w, widget.weightUnit)} × $r';
    } else if (w > 0) {
      return '$setLabel · Best ${GymDateUtils.formatWeight(w, widget.weightUnit)}';
    } else if (r > 0) {
      return '$setLabel · Best $r reps';
    }
    return setLabel;
  }

  Future<void> _shareAsImage() async {
    if (_isSharing) return;
    setState(() => _isSharing = true);
    HapticFeedback.mediumImpact();

    try {
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;

      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;

      final bytes = byteData.buffer.asUint8List();
      final tempDir = await getTemporaryDirectory();
      final file = File(
        '${tempDir.path}/gymbuddy_workout_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes);

      await Share.shareXFiles(
        [XFile(file.path)],
        text: _buildShareText(),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not share workout image: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  String _buildShareText() {
    final w = widget.workout;
    final dateStr = GymDateUtils.formatDate(w.startedAt);
    final duration = GymDateUtils.formatDuration(w.durationSeconds);
    final volume = GymDateUtils.formatWeight(w.totalVolumeKg, widget.weightUnit);
    final buffer = StringBuffer()
      ..writeln('💪 GymBuddy Workout Complete — $dateStr')
      ..writeln(
        '⏱ $duration  |  🏋️ $volume  |  🔢 ${w.totalCompletedSets} sets',
      );
    if (w.exercises.isNotEmpty) {
      buffer.writeln('');
      for (final ex in w.exercises) {
        final name = ex.exercise?.name ?? 'Exercise';
        buffer.writeln('• $name (${_formatBestSet(ex)})');
      }
    }
    if (widget.newPRs.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('🏆 ${widget.newPRs.length} New Personal Record(s)!');
    }
    return buffer.toString().trim();
  }

  Future<void> _shareAsText() async {
    HapticFeedback.lightImpact();
    await Share.share(_buildShareText());
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final w = widget.workout;
    final dateStr = GymDateUtils.formatDate(w.startedAt);
    final duration = GymDateUtils.formatDuration(w.durationSeconds);
    final volume = GymDateUtils.formatWeight(w.totalVolumeKg, widget.weightUnit);
    final estBurn =
        w.totalCompletedSets > 0 ? '~${w.totalCompletedSets * 25} kcal' : '0 kcal';

    return SafeArea(
      child: Container(
        margin: const EdgeInsets.only(top: 40),
        decoration: BoxDecoration(
          color: gc.pageBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: gc.border),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: gc.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Modal Title Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SHARE TODAY\'S WORKOUT',
                        style: AppTheme.s(
                          11,
                          weight: FontWeight.w800,
                          color: gc.accent,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Workout Summary Card',
                        style: AppTheme.d(20, weight: FontWeight.w700, color: gc.text),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: gc.textSecondary),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Capturable Share Card
              RepaintBoundary(
                key: _cardKey,
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF14161B), Color(0xFF0C0D10)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: gc.accent.withValues(alpha: 0.45),
                      width: 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: gc.accent.withValues(alpha: 0.16),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Brand + Date Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: gc.accent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(100),
                              border: Border.all(
                                color: gc.accent.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.fitness_center_rounded,
                                  size: 13,
                                  color: gc.accent,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'GYMBUDDY',
                                  style: AppTheme.d(
                                    11,
                                    weight: FontWeight.w800,
                                    color: gc.accent,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            dateStr,
                            style: const TextStyle(
                              color: Color(0xFF9CA3AF),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),

                      // Headline
                      const Text(
                        'WORKOUT COMPLETE',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.amber.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.bolt_rounded,
                                  size: 14,
                                  color: Colors.amber,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  w.totalCompletedSets > 0
                                      ? '+15 XP'
                                      : 'SESSION LOGGED',
                                  style: const TextStyle(
                                    color: Colors.amber,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (widget.newPRs.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(100),
                              ),
                              child: Text(
                                '🏆 ${widget.newPRs.length} NEW PR',
                                style: const TextStyle(
                                  color: Color(0xFF4ADE80),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),

                      const SizedBox(height: 18),

                      // 4-Stat Strip
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _StatCol(label: 'TIME', value: duration),
                            _StatCol(label: 'VOLUME', value: volume),
                            _StatCol(
                              label: 'SETS',
                              value: '${w.totalCompletedSets}',
                            ),
                            _StatCol(label: 'BURN', value: estBurn),
                          ],
                        ),
                      ),

                      if (w.exercises.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        const Text(
                          'EXERCISES',
                          style: TextStyle(
                            color: Color(0xFF9CA3AF),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...w.exercises.take(6).map((ex) {
                          final name = ex.exercise?.name ?? 'Exercise';
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 7),
                            child: Row(
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: gc.accent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _formatBestSet(ex),
                                  style: const TextStyle(
                                    color: Color(0xFF9CA3AF),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                        if (w.exercises.length > 6)
                          Text(
                            '+${w.exercises.length - 6} more exercises',
                            style: const TextStyle(
                              color: Color(0xFF9CA3AF),
                              fontSize: 11,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Share Action Buttons
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _isSharing ? null : _shareAsImage,
                      icon: _isSharing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.ios_share_rounded, size: 18),
                      label: Text(
                        _isSharing ? 'Preparing...' : 'Share Card Image',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _shareAsText,
                      icon: const Icon(Icons.text_snippet_outlined, size: 18),
                      label: const Text(
                        'Text',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCol extends StatelessWidget {
  final String label;
  final String value;

  const _StatCol({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF9CA3AF),
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
