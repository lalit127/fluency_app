import 'dart:convert';
import 'package:fluency_app/core/constants/app_constants.dart';
import 'package:fluency_app/core/services/cache_service.dart';
import 'package:fluency_app/models/lesson_model.dart';
import 'package:fluency_app/models/user_model.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class UserController extends GetxController {
  static UserController get to => Get.find();

  final Rx<UserModel?> user = Rx<UserModel?>(null);
  final RxBool isLoading = false.obs;
  final RxList<LessonModel> lessons = <LessonModel>[].obs;
  final RxMap<String, bool> completedLessons = <String, bool>{}.obs;

  bool get isLoggedIn => user.value != null;
  bool get onboardingDone => user.value != null &&
      user.value!.nativeLanguage.isNotEmpty &&
      user.value!.englishLevel.isNotEmpty;

  @override
  void onInit() {
    super.onInit();
    loadUser();
  }

  Future<void> loadUser() async {
    isLoading.value = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString(AppConstants.keyUserId);
      if (userId != null) {
        final userJson = prefs.getString('user_data');
        if (userJson != null) {
          user.value = UserModel.fromJson(json.decode(userJson));
          await loadProgress();
          buildLessonTree();
        }
      }
    } catch (e) {
      debugPrint('Load user error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> saveUser(UserModel userModel) async {
    user.value = userModel;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.keyUserId, userModel.id);
    await prefs.setString('user_data', json.encode(userModel.toJson()));
    buildLessonTree();
  }

  Future<void> createUser({
    required String name,
    String email = '',
    String phone = '',
  }) async {
    final id = const Uuid().v4();
    final newUser = UserModel(
      id: id,
      name: name,
      email: email,
      phone: phone,
      nativeLanguage: '',
      nativeLangCode: '',
      occupation: '',
      englishLevel: '',
    );
    await saveUser(newUser);
  }

  Future<void> completeOnboarding({
    required String nativeLanguage,
    required String nativeLangCode,
    required String userType,
    required String occupation,
    required String englishLevel,
  }) async {
    if (user.value == null) {
      await createUser(name: 'Learner');
    }
    final updated = user.value!.copyWith(
      nativeLanguage: nativeLanguage,
      nativeLangCode: nativeLangCode,
      userType: userType,
      occupation: occupation,
      englishLevel: englishLevel,
    );
    await saveUser(updated);
    buildLessonTree();
  }

  void buildLessonTree() {
    final progressMap = <String, bool>{};
    for (final key in completedLessons.keys) {
      progressMap[key] = completedLessons[key] ?? false;
    }

    final allLessons = AppConstants.lessonCurriculum
        .map((map) => LessonModel.fromMap(map))
        .toList();

    // Unlock first lesson, rest based on completion
    for (int i = 0; i < allLessons.length; i++) {
      final lesson = allLessons[i];
      if (i == 0) {
        lesson.state = LessonState.unlocked;
      } else if (progressMap[allLessons[i - 1].id] == true) {
        lesson.state = LessonState.unlocked;
      }
      if (progressMap[lesson.id] == true) {
        lesson.state = LessonState.completed;
      }
    }

    lessons.value = allLessons;
  }

  Future<void> loadProgress() async {
    if (user.value == null) return;
    final progress = await CacheService.instance.getUserProgress(user.value!.id);
    final map = <String, bool>{};
    for (final p in progress) {
      if ((p['completed'] as int) == 1) {
        map[p['lesson_id'] as String] = true;
      }
    }
    completedLessons.value = map;
  }

  Future<void> markLessonComplete(String lessonId, int score, int xpEarned) async {
    if (user.value == null) return;

    await CacheService.instance.saveProgress(
      userId: user.value!.id,
      lessonId: lessonId,
      score: score,
      xpEarned: xpEarned,
      completed: true,
    );

    completedLessons[lessonId] = true;

    final updated = user.value!.copyWith(
      totalXp: user.value!.totalXp + xpEarned,
      lessonsCompleted: user.value!.lessonsCompleted + 1,
    );
    await saveUser(updated);
    buildLessonTree();
  }

  Future<void> addXp(int xp) async {
    if (user.value == null) return;
    final updated = user.value!.copyWith(totalXp: user.value!.totalXp + xp);
    await saveUser(updated);
  }

  Future<void> updateStreak() async {
    if (user.value == null) return;
    final now = DateTime.now();
    final last = user.value!.lastActiveDate;
    int newStreak = user.value!.streak;

    if (last == null) {
      newStreak = 1;
    } else {
      final diff = now.difference(last).inDays;
      if (diff == 1) {
        newStreak++;
      } else if (diff > 1) {
        newStreak = 1;
      }
    }

    final updated = user.value!.copyWith(
      streak: newStreak,
      lastActiveDate: now,
    );
    await saveUser(updated);
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    user.value = null;
    lessons.clear();
    completedLessons.clear();
  }

  String get displayName {
    if (user.value == null) return 'Learner';
    return user.value!.name.isNotEmpty ? user.value!.name : 'Learner';
  }

  String get levelBadge {
    final xp = user.value?.totalXp ?? 0;
    if (xp < 100) return '🌱 Beginner';
    if (xp < 300) return '🌿 Learner';
    if (xp < 600) return '🌳 Intermediate';
    if (xp < 1000) return '🚀 Advanced';
    return '⭐ Expert';
  }
}
