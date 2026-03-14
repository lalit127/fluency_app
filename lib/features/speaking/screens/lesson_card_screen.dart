import 'package:fluency_app/core/theme/app_theme.dart';
import 'package:fluency_app/models/lesson_model.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_animate/flutter_animate.dart';


class LessonCardScreen extends StatelessWidget {
  const LessonCardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final lesson = Get.arguments as LessonModel;

    return Scaffold(
      backgroundColor: AppTheme.bgDeep,
      body: Stack(
        children: [
          // Background glow
          Positioned(
            top: -50,
            left: -50,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppTheme.accentPurple.withOpacity(0.15),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                // Back button
                Align(
                  alignment: Alignment.topLeft,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_ios,
                        color: AppTheme.textSecondary),
                    onPressed: () => Get.back(),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Lesson icon
                        Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: AppTheme.primaryGradient,
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.accentPurple.withOpacity(0.4),
                                blurRadius: 25,
                                spreadRadius: 5,
                              )
                            ],
                          ),
                          child: Center(
                            child: Text(
                              lesson.typeIcon,
                              style: const TextStyle(fontSize: 48),
                            ),
                          ),
                        )
                            .animate()
                            .scale(duration: 600.ms, curve: Curves.elasticOut),
                        const SizedBox(height: 32),
                        // Lesson title
                        Text(
                          lesson.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ).animate().fadeIn(delay: 300.ms),
                        const SizedBox(height: 32),
                        // Info cards
                        Row(
                          children: [
                            _InfoCard(
                              icon: '⚡',
                              label: 'XP Reward',
                              value: '+${lesson.xp} XP',
                              color: AppTheme.accentCyan,
                            ),
                            const SizedBox(width: 12),
                            _InfoCard(
                              icon: '⏱️',
                              label: 'Est. Time',
                              value: '${lesson.estimatedMinutes} min',
                              color: AppTheme.accentOrange,
                            ),
                            const SizedBox(width: 12),
                            _InfoCard(
                              icon: '📊',
                              label: 'Level',
                              value: lesson.level,
                              color: AppTheme.accentPurple,
                            ),
                          ],
                        ).animate().fadeIn(delay: 400.ms),
                        const SizedBox(height: 16),
                        // Difficulty
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: glowDecoration(borderRadius: 14),
                          child: Row(
                            children: [
                              const Text('🎯',
                                  style: TextStyle(fontSize: 22)),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Difficulty',
                                    style: TextStyle(
                                      color: AppTheme.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                  Text(
                                    lesson.difficultyLabel,
                                    style: const TextStyle(
                                      color: AppTheme.textPrimary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ).animate().fadeIn(delay: 500.ms),
                        const SizedBox(height: 16),
                        // About this lesson
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: glowDecoration(borderRadius: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Text('📝', style: TextStyle(fontSize: 18)),
                                  SizedBox(width: 8),
                                  Text(
                                    'What you\'ll practice',
                                    style: TextStyle(
                                      color: AppTheme.textSecondary,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _getLessonDescription(lesson.type),
                                style: const TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 14,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ).animate().fadeIn(delay: 600.ms),
                        const Spacer(),
                        // Start button
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () {
                              Get.back();
                              Get.toNamed('/speaking', arguments: lesson);
                            },
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              backgroundColor: AppTheme.accentPurple,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(50),
                              ),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Start Lesson',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(width: 8),
                                Text('🚀', style: TextStyle(fontSize: 20)),
                              ],
                            ),
                          ),
                        ).animate().fadeIn(delay: 700.ms),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _getLessonDescription(String type) {
    switch (type) {
      case 'translate':
        return 'Translate sentences from your native language to English. AI will evaluate your pronunciation and grammar.';
      case 'learn':
        return 'Learn new grammar rules and vocabulary with AI explanations in your native language.';
      case 'fluency':
        return 'Practice speaking full sentences fluently. Focus on speed and natural pronunciation.';
      case 'conversation':
        return 'Have a real conversation with Nova AI on everyday topics to build confidence.';
      case 'interview':
        return 'Practice common job interview questions with AI feedback on your answers.';
      case 'office':
        return 'Learn professional workplace English — emails, meetings, and presentations.';
      default:
        return 'Practice English speaking with AI guidance and instant feedback.';
    }
  }
}

class _InfoCard extends StatelessWidget {
  final String icon;
  final String label;
  final String value;
  final Color color;

  const _InfoCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Text(icon, style: const TextStyle(fontSize: 22)),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
