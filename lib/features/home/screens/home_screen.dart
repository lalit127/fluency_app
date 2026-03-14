import 'package:fluency_app/features/auth/controllers/user_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/lesson_model.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final ctrl = UserController.to;
      final lessons = ctrl.lessons;
      final user = ctrl.user.value;

      // Group by section
      final Map<String, List<LessonModel>> grouped = {};
      for (final lesson in lessons) {
        grouped.putIfAbsent(lesson.section, () => []).add(lesson);
      }

      return Scaffold(
        backgroundColor: AppTheme.bgDeep,
        body: Stack(
          children: [
            CustomScrollView(
              slivers: [
                // Header
                SliverToBoxAdapter(
                  child: _HomeHeader(
                    name: ctrl.displayName,
                    streak: user?.streak ?? 0,
                    xp: user?.totalXp ?? 0,
                  ),
                ),
                // Skill tree sections
                ...grouped.entries.map((entry) {
                  final section = entry.key;
                  final sectionLessons = entry.value;
                  final week = sectionLessons.first.week;
                  return SliverToBoxAdapter(
                    child: Column(
                      children: [
                        _SectionHeader(section: section, week: week),
                        _LessonColumn(lessons: sectionLessons),
                      ],
                    ),
                  );
                }),
                const SliverToBoxAdapter(child: SizedBox(height: 100)),
              ],
            ),
            // Floating Nova avatar button
            Positioned(
              right: 16,
              bottom: 90,
              child: _FloatingNovaButton(),
            ),
          ],
        ),
      );
    });
  }
}

class _HomeHeader extends StatelessWidget {
  final String name;
  final int streak;
  final int xp;

  const _HomeHeader({
    required this.name,
    required this.streak,
    required this.xp,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 16,
        left: 20,
        right: 20,
        bottom: 16,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onTap: () => Get.toNamed('/profile'),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.bgCard,
                border: Border.all(color: AppTheme.borderColor),
              ),
              child: const Icon(Icons.person, color: AppTheme.textSecondary),
            ),
          ),
          // XP display
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.bgCard,
              borderRadius: BorderRadius.circular(50),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Row(
              children: [
                const Text('⚡', style: TextStyle(fontSize: 16)),
                const SizedBox(width: 4),
                Text(
                  '$xp XP',
                  style: const TextStyle(
                    color: AppTheme.accentCyan,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          // Streak
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.bgCard,
              borderRadius: BorderRadius.circular(50),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Row(
              children: [
                const Text('🔥', style: TextStyle(fontSize: 16)),
                const SizedBox(width: 4),
                Text(
                  '$streak',
                  style: const TextStyle(
                    color: AppTheme.accentOrange,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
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

class _SectionHeader extends StatelessWidget {
  final String section;
  final int week;

  const _SectionHeader({required this.section, required this.week});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                section,
                style: const TextStyle(
                  color: AppTheme.accentPurple,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1,
                ),
              ),
              Text(
                'Week $week',
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LessonColumn extends StatelessWidget {
  final List<LessonModel> lessons;

  const _LessonColumn({required this.lessons});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: lessons.asMap().entries.map((entry) {
        final i = entry.key;
        final lesson = entry.value;
        // Alternate left and right like Duolingo
        final isLeft = i % 2 == 0;
        return _LessonNode(
          lesson: lesson,
          alignLeft: isLeft,
          isFirst: i == 0,
          showConnector: i < lessons.length - 1,
        ).animate().fadeIn(delay: Duration(milliseconds: i * 100));
      }).toList(),
    );
  }
}

class _LessonNode extends StatelessWidget {
  final LessonModel lesson;
  final bool alignLeft;
  final bool isFirst;
  final bool showConnector;

  const _LessonNode({
    required this.lesson,
    required this.alignLeft,
    required this.isFirst,
    required this.showConnector,
  });

  @override
  Widget build(BuildContext context) {
    final isLocked = lesson.state == LessonState.locked;
    final isCompleted = lesson.state == LessonState.completed;
    final isUnlocked = lesson.state == LessonState.unlocked;

    Color borderColor;
    Color glowColor;
    Widget icon;

    if (isCompleted) {
      borderColor = AppTheme.accentGreen;
      glowColor = AppTheme.accentGreen;
      icon = const Icon(Icons.check, color: Colors.white, size: 28);
    } else if (isUnlocked) {
      borderColor = AppTheme.accentCyan;
      glowColor = AppTheme.accentCyan;
      icon = Text(lesson.typeIcon, style: const TextStyle(fontSize: 28));
    } else {
      borderColor = AppTheme.borderColor;
      glowColor = Colors.transparent;
      icon = const Icon(Icons.lock, color: AppTheme.textMuted, size: 24);
    }

    final nodeSize = isUnlocked ? 80.0 : 70.0;

    return SizedBox(
      height: 120,
      child: Stack(
        children: [
          // Curved connector line (simplified as a vertical line)
          if (showConnector)
            Center(
              child: Container(
                width: 2,
                height: 120,
                color: AppTheme.borderColor.withOpacity(0.4),
              ),
            ),
          // Node
          Align(
            alignment: alignLeft
                ? const Alignment(-0.3, 0)
                : const Alignment(0.3, 0),
            child: GestureDetector(
              onTap: isLocked
                  ? null
                  : () => Get.toNamed('/lesson', arguments: lesson),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // START badge for first unlocked
                  if (isUnlocked && isFirst)
                    Container(
                      margin: const EdgeInsets.only(bottom: 4),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(
                        border: Border.all(color: AppTheme.accentCyan, width: 2),
                        borderRadius: BorderRadius.circular(50),
                      ),
                      child: const Text(
                        'START',
                        style: TextStyle(
                          color: AppTheme.accentCyan,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  // Circle node
                  Container(
                    width: nodeSize,
                    height: nodeSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isCompleted
                          ? AppTheme.accentGreen.withOpacity(0.2)
                          : isUnlocked
                              ? AppTheme.bgCardLight
                              : AppTheme.bgCard,
                      border: Border.all(
                        color: borderColor,
                        width: isUnlocked ? 3 : 2,
                      ),
                      boxShadow: isUnlocked
                          ? [
                              BoxShadow(
                                color: glowColor.withOpacity(0.3),
                                blurRadius: 15,
                                spreadRadius: 2,
                              )
                            ]
                          : [],
                    ),
                    child: Center(child: icon),
                  ),
                ],
              ),
            ),
          ),
          // Lesson title
          Align(
            alignment: alignLeft
                ? const Alignment(0.6, 0.2)
                : const Alignment(-0.6, 0.2),
            child: SizedBox(
              width: 140,
              child: Text(
                lesson.title,
                style: TextStyle(
                  color: isLocked ? AppTheme.textMuted : AppTheme.textSecondary,
                  fontSize: 13,
                  height: 1.3,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingNovaButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Get.toNamed('/nova'),
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: AppTheme.purpleGradient,
          boxShadow: [
            BoxShadow(
              color: AppTheme.accentPurple.withOpacity(0.4),
              blurRadius: 15,
              spreadRadius: 3,
            )
          ],
        ),
        child: const Center(
          child: Text('🤖', style: TextStyle(fontSize: 32)),
        ),
      ),
    )
        .animate(onPlay: (c) => c.repeat())
        .shimmer(duration: 2000.ms, color: Colors.white12);
  }
}
